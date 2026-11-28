<div align="center">

# 🧪 pve-lab-stack

**A full Proxmox + Kubernetes lab on one Windows machine, built from code.**

Proxmox VE on Hyper-V · Ceph · Harbor · Cluster API · Argo CD · Talos · SOPS

![Proxmox](https://img.shields.io/badge/Proxmox_VE-9-E57000?logo=proxmox&logoColor=white)
![Terraform](https://img.shields.io/badge/Terraform-IaC-7B42BC?logo=terraform&logoColor=white)
![Talos](https://img.shields.io/badge/Talos-Linux-FF7300)
![Argo CD](https://img.shields.io/badge/Argo_CD-GitOps-EF7B4D?logo=argo&logoColor=white)
![SOPS](https://img.shields.io/badge/SOPS-age-2E7D32)

</div>

---

## ✨ What you get

```mermaid
flowchart LR
    subgraph HV["🪟 Windows + Hyper-V"]
        subgraph PVE["Proxmox cluster (3 nodes, Ceph)"]
            DNS["dnsmasq<br/>DNS"]
            HAR["Harbor<br/>registry"]
            MGMT["Management VM<br/>kind + Cluster API"]
            ARGO["Argo CD VM<br/>kind + Argo CD"]
            TALOS["Talos cluster<br/>3 CP + 3 workers"]
        end
    end
    GIT[("GitHub repo<br/>manifests + encrypted secrets")]
    GIT -- "reads" --> ARGO
    ARGO -- "deploys cluster definition" --> MGMT
    MGMT -- "creates VMs" --> TALOS
    ARGO -- "deploys ecosystem" --> TALOS
```

Argo CD reads everything from GitHub. Passwords and keys are stored there **encrypted with SOPS** and decrypted only inside Argo CD.

## 🚀 Quick start

| # | Stage | Where | Guide |
|:-:|---|---|---|
| 0 | Pick a size and install the tools | Windows | [Sizing](#-sizing) · [Tools](manuals/PVE-setup.md#-step-1--tools-and-network) |
| 1 | Install Proxmox and build the infrastructure | Windows + WSL | [Proxmox guide](manuals/PVE-setup.md) |
| 2 | Set up SOPS secrets | Windows | [Secrets guide](manuals/secrets-sops.md) |
| 3 | Build the management and Argo CD clusters | Windows | [Kubernetes guide](manuals/Talos-K8s-setup.md#-part-a--management-and-argo-cd) |
| 4 | Deploy Talos and its ecosystem | Windows | [Kubernetes guide](manuals/Talos-K8s-setup.md#-part-b--talos-and-ecosystem) |

> [!TIP]
> Each guide starts with a short checklist and keeps the long explanations folded away under **"Why?"** sections. Read them when something doesn't behave as expected.

### 🧰 Before you start

- [ ] Windows with **Hyper-V** and hardware virtualization enabled
- [ ] A Debian-compatible **WSL** distribution (for building the Proxmox installer ISOs)
- [ ] A **GitHub fork** of this repo named `pve-lab-stack`, plus a GitHub App with read access to it
- [ ] Enough RAM and disk for your chosen [size](#-sizing)

## 📏 Sizing

| | Single node | HA |
|---|---|---|
| Proxmox nodes | 1 | 3 |
| Storage | Local (`ceph_enabled = false`) | Ceph |
| Talos | 1 control plane + 1 worker | 3 control planes + 3 workers |
| Survives a node failure | ❌ | ✅ (at recommended size) |
| **Windows host needs (minimum)** | **18 vCPU · 32 GB RAM · 250 GB disk** | **36 vCPU · 72 GB RAM · 1.1 TB disk** |
| Details | [single-node spec](manuals/minimal-single-node.md) | [HA spec](manuals/minimal-ha.md) |

> [!IMPORTANT]
> The defaults build the **HA layout**. A single node needs **`ceph_enabled = false`** plus the root settings listed on the [single-node page](manuals/minimal-single-node.md#-switching-from-the-ha-defaults).

## 🔐 Secrets in one minute

| ✅ Safe to commit | ⛔ Never commit |
|---|---|
| `kubernetes/gitops/secrets/*.enc.yaml` (encrypted) | `ssl/`, `ssh/`, your age private key |
| `.sops.yaml` (public key only) | Terraform state and saved plans |
| Generated manifests with `<path:...>` placeholders | `*.dec.yaml`, Packer `credentials.pkr.hcl` |
|  | kubeconfigs, talosconfig, node answer files (`pve-node-*.toml`) |

The full picture is in the [secrets guide](manuals/secrets-sops.md).

<details>
<summary><b>🗺️ Repository map</b></summary>

| Path | What it does |
|---|---|
| `pve-ais/`, `scripts/proxmox/infra/` | Automated Proxmox install and Hyper-V VM creation |
| `infrastructure/`, `modules/infrastructure/` | Proxmox cluster, Ceph, DNS, Harbor, CA, Talos templates |
| `scripts/services/setup-lab-tools.ps1` | Installs workstation tools (Terraform, kubectl, talosctl, sops, age, ...) |
| `kubernetes/packer/` | Management and Argo CD VM templates |
| `kubernetes/management-cluster/terraform/`, `kubernetes/argocd-cluster/terraform/` | Clone and start the two kind VMs |
| `kubernetes/argocd-cluster/argocd/` | Argo CD Helm values, including the SOPS plugin sidecar |
| `kubernetes/talos-cluster/` | Talos cluster bundle, `.sops.yaml` and the Argo CD app |
| `kubernetes/talos-ecoysytem/` | Ecosystem apps and Talos registration (the spelling is intentional) |
| `kubernetes/gitops/` | What Argo CD reads; `secrets/` holds the encrypted files |
| `manuals/` | These guides and `post-provisioning-commands.yml` |

</details>
