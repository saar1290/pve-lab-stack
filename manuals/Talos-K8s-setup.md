# ☸️ Talos & Kubernetes Ecosystem — Terraform Deployment Guide

This guide covers the two-stage Terraform workflow that provisions a Talos-based HA Kubernetes cluster on Proxmox and then deploys the full Kubernetes ecosystem on top of it.

> Talos node provisioning, cluster bootstrap, and kubeconfig generation are **fully automated** by the infra Terraform module. There is nothing to install on the nodes manually.

---

## 📋 Prerequisites: Local Workstation Tools

Before running Terraform, install all required CLI tools by running the setup script **once** from an elevated PowerShell session:

```powershell
# Run from the pve-lab-stack/ directory in an elevated (Administrator) PowerShell session
.\scripts\setup-lab-tools.ps1
```

The script installs and configures:

| Tool | Method | Purpose |
| :--- | :--- | :--- |
| **kubectl** | Chocolatey | Kubernetes CLI |
| **kubens** | Chocolatey | Fast namespace switching |
| **kubectx** | Chocolatey | Fast context switching |
| **kubecolor** | winget | Colorized kubectl output |
| **jq** | Chocolatey | JSON processing (needed for credential retrieval) |
| **base64** | Chocolatey | Base64 decoding |
| **talosctl** | GitHub release | Talos cluster management CLI |
| **kubectl completion** | profile | Tab-completion for kubectl |
| Alias `k` | profile | → `kubecolor` |
| Alias `kn` | profile | → `kubens` |
| Alias `kx` | profile | → `kubectx` |
| `KUBECONFIG` | env var | → `~/.kube/config.yaml` |

After the script finishes, reload your profile or open a new terminal:

```powershell
. $PROFILE
```

---

## 🏗️ Deployment Overview

The IaaC is split into two sequential Terraform stages. Stage 2 reads outputs directly from the Stage 1 state file via `terraform_remote_state` — no manual value copying is required.

| Stage | Directory | Provisions |
| :--- | :--- | :--- |
| **Stage 1 — Infra** | `infra/` | Root CA, Harbor registry (LXC), HAProxy LB (LXC), dnsmasq DNS (LXC), Talos control-plane VMs, Talos worker VMs, kubeconfig fetch |
| **Stage 2 — K8s Ecosystem** | `k8s-ecosystem/` | Proxmox CSI driver, cert-manager, kube-vip cloud provider, NGINX Gateway Fabric, ArgoCD, Vault (auto-init + unseal job) |

---

## 🚀 Stage 1: Infra

### What it does

1. **Root CA** — Generates a root CA and writes `ssl/ca.crt` + `ssl/ca.key` to the repo. The CA is imported into the Windows trusted root store automatically.
2. **Harbor** — Provisions an LXC container running Harbor at `harbor.lab.local` (`10.0.0.50`). Configures proxy caches for DockerHub, Quay, GHCR, MCR, ECR, and `registry.k8s.io` so all cluster image pulls are routed through the local registry.
3. **HAProxy** — Provisions an LXC container at `10.0.0.70` that load-balances the Talos control-plane API (`6443`) across the three control-plane nodes.
4. **dnsmasq** — Provisions an LXC container at `10.0.0.53` for internal DNS resolution of all `lab.local` hostnames.
5. **Talos VMs** — Creates six VMs on Proxmox:

   | Name | Role | IP |
   | :--- | :--- | :--- |
   | `talos-node1` | Control Plane | `10.0.0.60` |
   | `talos-node2` | Control Plane | `10.0.0.61` |
   | `talos-node3` | Control Plane | `10.0.0.62` |
   | `talos-worker1` | Worker | `10.0.0.63` |
   | `talos-worker2` | Worker | `10.0.0.64` |
   | `talos-worker3` | Worker | `10.0.0.65` |

6. **Cluster bootstrap** — Bootstraps the Talos cluster via `talosctl`, waits for all nodes to join, and fetches the kubeconfig to `~/.kube/config.yaml`.

### Apply

```powershell
cd pve-lab-stack\infra
terraform init
terraform apply
```

> The apply will take several minutes. Talos VM provisioning and kubeconfig fetch happen at the end of the run.

---

## ⏳ Wait for Talos Post-Provisioning

After Stage 1 completes, Talos continues initialising its built-in components in the background. Wait until all nodes are `Ready` and system pods are healthy before applying Stage 2.

```powershell
# All nodes should show Ready
kubectl get nodes

# Expected output:
# NAME            STATUS   ROLES                  AGE
# talos-node1     Ready    control-plane,master   ...
# talos-node2     Ready    control-plane,master   ...
# talos-node3     Ready    control-plane,master   ...
# talos-worker1   Ready    <none>                 ...
# talos-worker2   Ready    <none>                 ...
# talos-worker3   Ready    <none>                 ...

# Ensure no Pending or CrashLoopBackOff pods in kube-system
kubectl get pods -n kube-system
```

---

## 🚀 Stage 2: K8s Ecosystem

### What it does

1. **Proxmox CSI driver** — Enables Kubernetes to provision persistent volumes from the Ceph `k8s-storage` pool.
2. **cert-manager** — Installed with a `ClusterIssuer` backed by the root CA — all in-cluster TLS certificates are issued automatically.
3. **kube-vip cloud provider** — Manages `LoadBalancer` service IP allocation from the range `10.0.0.200–10.0.0.210`.
4. **NGINX Gateway Fabric** — Gateway API ingress, anchored at `10.0.0.200`.
5. **ArgoCD** — Deployed via Helm with TLS-enabled `HTTPRoute` through the Gateway. Images are pulled from Harbor proxy caches.
6. **Vault** — Deployed via Helm. A Kubernetes Job (`vault-initializer`) runs automatically after the Helm release to:
   - Wait for the `vault-0` pod to become ready.
   - Run `vault operator init` and store the output (unseal keys + root token) in the `vault-init-output` secret in the `vault` namespace.
   - Unseal all three Vault pods (`vault-0`, `vault-1`, `vault-2`).

### Apply

```powershell
cd pve-lab-stack\k8s-ecosystem
terraform init
terraform apply
```

After apply, run `terraform output` to see all key access details:

```powershell
terraform output
```

---

## 🔑 Post-Deployment Access

### kubeconfig

The kubeconfig is placed at `~/.kube/config.yaml` by Stage 1. The `setup-lab-tools.ps1` script sets `KUBECONFIG` permanently, so `kubectl` and the `k` alias work out of the box.

```powershell
kubectl get nodes
# or using the alias:
k get nodes
```

---

### Key Endpoints

All hostnames are resolved by the in-cluster dnsmasq DNS and added to your local `hosts` file automatically by Stage 1.

| Service | URL | Notes |
| :--- | :--- | :--- |
| **Harbor** | `https://harbor.lab.local` | See Harbor password below |
| **ArgoCD** | `https://argocd.lab.local` | Username: `admin` — see password below |
| **Vault** | `https://vault.lab.local` | Use root token on first login |
| **Proxmox UI** | `https://pve-node1.lab.local:8006` | Browser trusts cert after CA import |

---

### Retrieve Credentials

#### Harbor admin password

```powershell
cd pve-lab-stack\infra
terraform output -raw harbor_admin_password
```

#### ArgoCD admin password

```powershell
kubectl get secret argocd-initial-admin-secret -n argocd `
  -o jsonpath='{.data.password}' | base64 -d
```

#### Vault root token

The `vault-initializer` Job stores the full `vault operator init` output in a Kubernetes Secret. Retrieve the root token with:

```powershell
kubectl get secret vault-init-output -n vault -o json `
  | jq -r '.data."init.json"' | base64 -d | jq -r '.root_token'
```

To also view all unseal keys:

```powershell
kubectl get secret vault-init-output -n vault -o json `
  | jq -r '.data."init.json"' | base64 -d | jq '.unseal_keys_b64'
```

---

## 🩺 Useful Diagnostics

### Watch the Vault initializer job

```powershell
# Follow the init job logs in real time
kubectl logs -n vault -l job-name=vault-initializer -f

# Check Vault pod status
kubectl get pods -n vault

# Verify Vault is unsealed
kubectl exec -n vault vault-0 -- vault status
```

### Check ArgoCD sync status

```powershell
kubectl get applications -n argocd
```

### Verify Gateway and routes

```powershell
kubectl get gateway,httproute -A
```

### Check CSI driver

```powershell
kubectl get pods -n csi-proxmox
kubectl get storageclass
```
