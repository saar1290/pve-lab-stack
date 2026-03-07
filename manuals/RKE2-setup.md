# 🚀 High-Availability RKE2 & Rancher on Proxmox

This guide details how to deploy a high-availability RKE2 Kubernetes cluster and then install the Rancher management UI directly onto it, ensuring the entire platform is resilient.

---

## 📋 Prerequisites: Local Workstation Tools

Before starting, set up your local Windows workstation with the required CLI tools and permanent PowerShell aliases by running the script below **once** from an elevated PowerShell session.

```powershell
# Run from an elevated (Administrator) PowerShell session
.\setup-kubectl-tools.ps1
```

The script (`setup-kubectl-tools.ps1` at the root of this repo) will:

| Action | Detail |
| :--- | :--- |
| Install / upgrade **kubectl** | via Chocolatey |
| Install / upgrade **kubens** | via Chocolatey |
| Install / upgrade **kubectx** | via Chocolatey |
| Add **kubectl shell completion** | appended to `$PROFILE` once |
| Set permanent alias `k`  | → `kubectl` |
| Set permanent alias `kn` | → `kubens` |
| Set permanent alias `kx` | → `kubectx` |

After the script finishes, reload your profile or open a new terminal:

```powershell
. $PROFILE
```

---

## ☸️ Phase 1: VM Blueprint
Create the following VMs in your Proxmox cluster. The disks for these VMs should be on the `k8s-vm-disks` shared storage.

| VM Role | Qty | vCPU | RAM | Disk | CPU Type | Notes |
| :--- | :-: | :-: | :--- | :--- | :--- | :--- |
| **RKE2 Node** | 3 | 4 | 16 GB | 60 GB | `Host` | These nodes will form the HA cluster. |
| **Harbor VM** | 1 | 4 | 16 GB | 100 GB | `Host` | Standalone Harbor instance for container registry. |

⚠️ **CRITICAL:** For the **RKE2 Node** VMs, the CPU type in Proxmox **MUST** be set to "**host**". This passes through the host CPU's features, which is essential for nested virtualization and performance.

---

## 🛠️ Phase 2: Build the High-Availability RKE2 Cluster
We will manually initialize a 3-node RKE2 cluster. This process involves setting up the first node, then joining the other two.

### 1. Configure the First Node
SSH into your **first** RKE2 node VM (e.g., `rke2-node-1`).

```bash
# 1. Create the RKE2 config directory
sudo mkdir -p /etc/rancher/rke2

# 2. Create the config.yaml file.
# This tells the node it's the first server in a new cluster.
sudo tee /etc/rancher/rke2/config.yaml > /dev/null <<EOF
token: my-super-secret-token-string
tls-san:
  - rke2-node-1
  - rke2-node-2
  - rke2-node-3
EOF

# 3. Install and start RKE2
curl -sfL https://get.rke2.io | sh -
sudo systemctl enable rke2-server.service
sudo systemctl start rke2-server.service
```

### 2. Configure the Second and Third Nodes
SSH into your **second** and **third** RKE2 node VMs.

**Note:** Replace `IP_OF_FIRST_NODE` with the actual IP address of your first RKE2 node.

```bash
# Run this on the 2nd and 3rd nodes

# 1. Create the RKE2 config directory
sudo mkdir -p /etc/rancher/rke2

# 2. Create the config.yaml file.
# This tells the node to join the first server.
sudo tee /etc/rancher/rke2/config.yaml > /dev/null <<EOF
server: https://IP_OF_FIRST_NODE:9345
token: my-super-secret-token-string
EOF

# 3. Install and start RKE2
curl -sfL https://get.rke2.io | sh -
sudo systemctl enable rke2-server.service
sudo systemctl start rke2-server.service
```

### 3. Verify Cluster and Setup Kubectl
Go back to your **first** RKE2 node.

```bash
# 1. Create a kubeconfig for your user
mkdir -p ~/.kube
sudo cp /etc/rancher/rke2/rke2.yaml ~/.kube/config
sudo chown $(id -u):$(id -g) ~/.kube/config

# 2. Add kubectl to your path
export PATH=$PATH:/var/lib/rancher/rke2/bin
echo 'export PATH=$PATH:/var/lib/rancher/rke2/bin' >> ~/.bashrc

# 3. Check the cluster status
# It may take a few minutes for all nodes to appear and become Ready.
kubectl get nodes -o wide
```
You should see all three of your nodes in a `Ready` state. You now have a high-availability RKE2 cluster.

---

## 🚀 Phase 3: Install Rancher with High Availability
Now we will install the Rancher UI onto our HA cluster. This requires a load balancer, which we'll set up first.

### 1. Install Helm
From your first RKE2 node (where you have `kubectl` access), install Helm.
```bash
curl -fsSL -o get_helm.sh https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3
chmod 700 get_helm.sh
./get_helm.sh
```

### 2. Install MetalLB (Load Balancer)
MetalLB will provide a LoadBalancer IP address for the Rancher UI, making it accessible from your network.
```bash
# 1. Install MetalLB from its official manifest
kubectl apply -f https://raw.githubusercontent.com/metallb/metallb/v0.14.5/config/manifests/metallb-native.yaml

# 2. Wait for it to be ready
kubectl rollout status deployment -n metallb-system controller

# 3. Create a file named metallb-pool.yaml
tee metallb-pool.yaml > /dev/null <<EOF
apiVersion: metallb.io/v1beta1
kind: IPAddressPool
metadata:
  name: main-pool
  namespace: metallb-system
spec:
  addresses:
  - 10.0.0.240-10.0.0.250
---
apiVersion: metallb.io/v1beta1
kind: L2Advertisement
metadata:
  name: main-l2
  namespace: metallb-system
EOF

# 4. Apply the configuration
kubectl apply -f metallb-pool.yaml
```

### 3. Install Rancher via Helm
Now, use Helm to install the Rancher server. It will automatically request an IP from MetalLB.

```bash
# 1. Add the Rancher Helm repository
helm repo add rancher-latest https://releases.rancher.com/server-charts/latest

# 2. Create a namespace for Rancher
kubectl create namespace cattle-system

# 3. Install Rancher
# It will be exposed on a LoadBalancer IP from the MetalLB range.
helm install rancher rancher-latest/rancher \
  --namespace cattle-system \
  --set hostname=rancher.lab.local \
  --set replicas=3 \
  --set bootstrapPassword=admin
```

### 4. Access the HA Rancher UI
1.  Find the **External IP** assigned to Rancher by MetalLB.
    ```bash
    kubectl get svc -n cattle-system rancher
    ```
2.  Add a DNS entry to your local machine's `hosts` file to resolve `rancher.lab.local` to that External IP.
    -   On Windows: `C:\Windows\System32\drivers\etc\hosts`
    -   On Linux/macOS: `/etc/hosts`
    -   Example: `10.0.0.240 rancher.lab.local`
3.  Open a browser and navigate to `https://rancher.lab.local`.
4.  You will see a security warning. Proceed past it.
5.  Log in with the username `admin` and the password `admin`.

The Rancher UI is now running in a high-availability configuration on your RKE2 cluster.

---

## 🌐 Phase 4: Kubernetes Networking (Gateway API)
With Rancher and MetalLB running, you can now set up the Gateway API to manage traffic for your applications.

```bash
# 1. Apply the Gateway API CRDs (Custom Resource Definitions)
kubectl apply -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.1.0/standard-install.yaml

# 2. Install a Gateway Controller (e.g., Istio, Contour, NGINX Gateway Fabric)
# For simplicity, we'll use the built-in GKE controller as an example.
kubectl apply -f https://github.com/kubernetes-sigs/gke-gateway-controller/releases/download/v0.3.1/gke-gateway-controller.yaml

# 3. Create a Gateway resource to request a LoadBalancer IP from MetalLB
kubectl apply -f - <<EOF
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: main-gateway
spec:
  gatewayClassName: gke-l7-global-external-managed
  listeners:
  - name: http
    protocol: HTTP
    port: 80
    allowedRoutes:
      namespaces:
        from: Same
EOF
```
Wait a minute for the Gateway to be assigned an external IP from MetalLB:
`kubectl get gateway main-gateway`

---

## 🚀 Phase 5: Deploying a Workload
Let's deploy a sample application to confirm everything is working end-to-end.

### 1. Create the Deployment and Service
Create a file `hello-app.yaml`:
```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: hello-kubernetes
spec:
  replicas: 3
  selector:
    matchLabels:
      app: hello-kubernetes
  template:
    metadata:
      labels:
        app: hello-kubernetes
    spec:
      containers:
      - name: hello-kubernetes
        image: paulbouwer/hello-kubernetes:1.10
        ports:
        - containerPort: 8080
---
apiVersion: v1
kind: Service
metadata:
  name: hello-kubernetes-svc
spec:
  type: ClusterIP
  selector:
    app: hello-kubernetes
  ports:
    - port: 80
      targetPort: 8080
```

### 2. Create the HTTPRoute
Create a file `hello-route.yaml`. This connects our service to the Gateway.
```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: hello-route
spec:
  parentRefs:
  - name: main-gateway
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /
    backendRefs:
    - name: hello-kubernetes-svc
      port: 80
```

### 3. Apply and Verify
```bash
# Deploy the application and service
kubectl apply -f hello-app.yaml

# Create the HTTPRoute to expose the application
kubectl apply -f hello-route.yaml

# Find your Gateway IP
GATEWAY_IP=$(kubectl get gateway main-gateway -o jsonpath='{.status.addresses[0].value}')

# Test the application
curl http://$GATEWAY_IP
```
You should see a "Hello Kubernetes!" message.

---

## 🎉 Conclusion
Congratulations! You have successfully deployed a fully high-availability RKE2 cluster with an HA Rancher management plane. This setup provides a powerful and resilient platform for advanced Kubernetes experimentation.
