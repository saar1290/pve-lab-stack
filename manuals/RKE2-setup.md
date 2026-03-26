# ☸️ RKE2 & Kubernetes Ecosystem — Terraform Deployment Guide

This guide covers the two-stage Terraform workflow that provisions an HA RKE2 cluster on Proxmox and then deploys the full Kubernetes ecosystem on top of it.

> RKE2 node installation, cluster formation, and kube-vip setup are **fully automated** by cloud-init defined in `modules/infra/rke2.tf`. There is nothing to install manually.

---

## 📋 Prerequisites: Local Workstation Tools

Before running Terraform, set up your local Windows workstation with the required CLI tools and permanent PowerShell aliases by running the script below **once** from an elevated PowerShell session.

```powershell
# Run from the pve-lab-stack/ directory in an elevated (Administrator) PowerShell session
.\scripts\setup-kubectl-tools.ps1
```

The script will:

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

## 🏗️ Deployment Overview

The IaaC is split into two sequential Terraform stages to ensure the Kubernetes API is fully stable before Helm-based resources are applied.

| Stage | Directory | Provisions |
| :--- | :--- | :--- |
| **Stage 1 — Infra** | `infra/` | Root CA, Proxmox node TLS certs, Harbor VM + registry config, RKE2 VMs (cloud-init), kube-vip, kubeconfig fetch |
| **Stage 2 — Apps** | `apps/` | Proxmox CSI driver, cert-manager, NGINX Gateway Fabric, kube-vip cloud provider, ArgoCD, Vault |

Stage 2 reads outputs (CA cert, Harbor URL, endpoints) directly from the Stage 1 state file via `terraform_remote_state` — no manual value copying is required.

---

## 🚀 Stage 1: Infra

### What it does
1. Generates a root CA and writes `ssl/ca.crt` + `ssl/ca.key` to the repo root. The CA is imported into the Windows trusted root store automatically.
2. Issues TLS certificates for each Proxmox node (signed by the CA).
3. Provisions a Harbor VM and configures projects, proxy caches, and TLS.
4. Provisions three RKE2 nodes via cloud-init:
   - Installs the root CA so kubelet trusts Harbor's self-signed certificate.
   - Writes `/etc/rancher/rke2/registries.yaml` to route image pulls through Harbor.
   - Installs and starts `rke2-server` (node 1 initialises the cluster; nodes 2 & 3 join).
   - Deploys kube-vip on the first node for the HA control-plane VIP.
5. Fetches the kubeconfig from node 1 to `~/.kube/config.yaml` and rewrites the server address to the VIP (`rke2_vip`).
6. Applies topology labels to all three nodes.
7. Adds all relevant hostnames to the local `hosts` file (via `scripts/add-hosts.ps1`).

### Apply

```powershell
cd pve-lab-stack\infra
terraform init
terraform apply
```

> The apply will take several minutes. RKE2 node provisioning and the kubeconfig fetch happen at the end of the run.

---

## ⏳ Wait for RKE2 Post-Provisioning

After Stage 1 completes, RKE2's built-in components (CoreDNS, metrics-server, ingress-nginx, etc.) continue starting up in the background. Wait until all system pods are running before applying Stage 2.

Verify readiness:

```powershell
kubectl --kubeconfig "$env:USERPROFILE\.kube\config.yaml" get nodes
```

All three nodes should be in `Ready` state:

```
NAME         STATUS   ROLES                       AGE
rke2-node1   Ready    control-plane,etcd,master   ...
rke2-node2   Ready    control-plane,etcd,master   ...
rke2-node3   Ready    control-plane,etcd,master   ...
```

Then wait for system pods:

```powershell
kubectl --kubeconfig "$env:USERPROFILE\.kube\config.yaml" get pods -A
```

Wait until there are no pods in `Pending` or `CrashLoopBackOff` in the `kube-system` namespace before proceeding.

---

## 🚀 Stage 2: Apps

### What it does
1. Installs the **Proxmox CSI driver** so Kubernetes can provision persistent volumes from Ceph (`k8s-storage`).
2. Installs **cert-manager** and creates a `ClusterIssuer` backed by the root CA — all in-cluster TLS certificates are issued automatically.
3. Installs **kube-vip cloud provider** and **NGINX Gateway Fabric** for `LoadBalancer` services and Gateway API ingress.
4. Installs **ArgoCD** via Helm with a TLS-enabled `HTTPRoute` and a Gateway-aware ingress.
5. Installs **Vault** via Helm.

### Apply

```powershell
cd pve-lab-stack\apps
terraform init
terraform apply
```

---

## 🔑 Post-Deployment Access

### kubeconfig
The kubeconfig is placed at `~/.kube/config.yaml` by Stage 1.

```powershell
# Verify cluster access
kubectl get nodes
```

If `KUBECONFIG` is not set, point kubectl at the file explicitly:

```powershell
$env:KUBECONFIG = "$env:USERPROFILE\.kube\config.yaml"
```

Or add it permanently to your PowerShell profile:

```powershell
Add-Content $PROFILE "`n`$env:KUBECONFIG = `"`$env:USERPROFILE\.kube\config.yaml`""
```

### Key Endpoints

All hostnames are added to your local `hosts` file automatically by Stage 1.

| Service | URL | Notes |
| :--- | :--- | :--- |
| **Harbor** | `https://harbor.lab.local` | Credentials: `admin` / see infra output `harbor_admin_password` |
| **ArgoCD** | `https://argocd.lab.local` | Default username: `admin` |
| **Vault** | `https://vault.lab.local` | Requires manual unseal on first start |
| **Proxmox UI** | `https://pve-node1.lab.local:8006` | Browser will trust the cert after CA import |

### Retrieve Harbor admin password

```powershell
cd pve-lab-stack\infra
terraform output -raw harbor_admin_password
```

