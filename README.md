# 🖥️ pve-lab-stack

A fully automated, production-grade home lab built on **Proxmox VE** with a **Talos Linux** Kubernetes cluster — provisioned end-to-end with Terraform.

> **Hardware target:** Intel Ultra 9 285K | 96 GB RAM | 5 GbE | Host CIDR: `10.0.0.0/24`
> **Hypervisor:** Hyper-V → Proxmox VE 9.1.1 → Talos Kubernetes

---

## 🏗️ Architecture Overview

```
Hyper-V (Windows host)
  └── Proxmox VE cluster (3 nodes, Ceph shared storage)
        ├── LXC: Harbor         — container registry + proxy caches
        ├── LXC: HAProxy        — Talos control-plane load balancer
        ├── LXC: dnsmasq        — internal DNS (lab.local)
        ├── VM: talos-node1/2/3 — Kubernetes control plane (HA)
        └── VM: talos-worker1/2/3 — Kubernetes workers
              ├── cert-manager  — automated TLS (internal CA)
              ├── kube-vip      — LoadBalancer IP pool
              ├── NGINX Gateway Fabric — Gateway API ingress
              ├── Proxmox CSI   — persistent volumes from Ceph
              ├── ArgoCD        — GitOps CD
              └── Vault         — secrets management (auto-init + unseal)
```

---

## 📁 Repository Structure

```
pve-lab-stack/
├── infra/                  # Stage 1 — Proxmox + Talos cluster
├── k8s-ecosystem/          # Stage 2 — Kubernetes ecosystem
├── modules/
│   ├── infra/              # Infra Terraform module
│   └── k8s-ecosystem/      # K8s ecosystem Terraform module
├── manuals/
│   ├── PVE-setup.md        # Proxmox VE setup guide
│   ├── PVE-manual-install.md
│   └── Talos-K8s-setup.md  # Talos + K8s ecosystem deployment guide
├── scripts/
│   ├── setup-lab-tools.ps1 # Install all required local tools
│   ├── add-hosts.ps1       # Hosts file management (run by Terraform)
│   ├── create-pve-nodes.ps1
│   └── generate-ais-image.sh
├── pve-ais/                # Proxmox Auto Install answer files
├── pve-ais-image/
└── ssl/                    # Generated CA certs (git-ignored)
```

---

## 🚀 Deployment

The lab is provisioned in two sequential Terraform stages.

### Prerequisites

Install all required local tools (run once, elevated PowerShell):

```powershell
.\scripts\setup-lab-tools.ps1
```

Installs: `kubectl`, `kubens`, `kubectx`, `kubecolor`, `jq`, `base64`, `vault`, `talosctl`

### Stage 1 — Infra

Provisions: Root CA, Harbor LXC, HAProxy LXC, dnsmasq LXC, Talos VMs, cluster bootstrap, kubeconfig fetch.

```powershell
cd infra
terraform init
terraform apply
```

### Stage 2 — K8s Ecosystem

Provisions: Proxmox CSI, cert-manager, kube-vip, NGINX Gateway Fabric, ArgoCD, Vault (auto-init + unseal).

```powershell
cd k8s-ecosystem
terraform init
terraform apply
```

Run `terraform output` after apply for endpoints and credential retrieval commands.

> See [manuals/PVE-setup.md](manuals/PVE-setup.md) for the full Proxmox setup guide and [manuals/Talos-K8s-setup.md](manuals/Talos-K8s-setup.md) for the complete Terraform deployment guide.

---

## 🌐 Key Endpoints

| Service | URL |
| :--- | :--- |
| **Proxmox UI** | `https://pve-node1.lab.local:8006` |
| **Harbor** | `https://harbor.lab.local` |
| **ArgoCD** | `https://argocd.lab.local` |
| **Vault** | `https://vault.lab.local` |

All hostnames are added to the local `hosts` file automatically by Stage 1 Terraform.

---

## 🔧 Local Network Layout

| Host | IP |
| :--- | :--- |
| pve-node1 | `10.0.0.100` |
| pve-node2 | `10.0.0.101` |
| pve-node3 | `10.0.0.102` |
| Harbor LXC | `10.0.0.50` |
| HAProxy LXC | `10.0.0.70` |
| dnsmasq LXC | `10.0.0.53` |
| talos-node1/2/3 | `10.0.0.60–62` |
| talos-worker1/2/3 | `10.0.0.63–65` |
| Ingress (Gateway) | `10.0.0.200` |