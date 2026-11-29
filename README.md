<div align="center">

# 🧪 pve-lab-stack

**A full Proxmox + Kubernetes lab, built from code: on one Windows machine with Hyper-V, or on three bare-metal Proxmox machines.**

Proxmox VE (Hyper-V or bare metal) · Ceph · Harbor · Cluster API · Argo CD · Talos · SOPS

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
    subgraph HV["🪟 Hyper-V on one Windows machine, or 🔩 3 bare-metal machines"]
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

## 🏗️ Where it runs

Two separate choices: where **Proxmox** runs, and which **workstation** you run the tools from. Any combination works.

| Proxmox runs on | What's different |
|---|---|
| 🪟 **Hyper-V lab** (the defaults) | Three Proxmox VMs on one Windows machine, created by `create-pve-nodes.ps1`. Load spread, not HA. |
| 🔩 **Bare metal** | Three real Proxmox machines, installed from USB. Real HA. Skip the Hyper-V scripts and follow [Real Proxmox machines](manuals/PVE-setup.md#-real-proxmox-machines). |

| Your workstation | Tool setup | `host_os` in `infrastructure/main.tf` |
|---|---|---|
| Windows | `scripts/workstation/windows/setup-lab-tools.ps1` | `"windows"` |
| Linux (Debian/Ubuntu or Fedora/RHEL) | `scripts/workstation/linux/setup-lab-tools.sh` | `"linux"` |

> [!NOTE]
> **`host_os` only describes your workstation**, the machine that runs Terraform. It picks how that machine trusts the lab CA and cleans up `~/.ssh/known_hosts`. It has nothing to do with Hyper-V or bare metal: a Linux laptop driving the Hyper-V lab, or a Windows PC driving bare metal, both work.

## 🚀 Quick start

| # | Stage | Where | Guide |
|:-:|---|---|---|
| 0 | Pick a size and install the tools | Workstation | [Sizing](#-sizing) · [Tools](manuals/PVE-setup.md#-step-1--tools-and-network) |
| 1 | Install Proxmox and build the infrastructure | Workstation + WSL or Linux (ISO build) | [Proxmox guide](manuals/PVE-setup.md) |
| 2 | Set up SOPS secrets | Workstation | [Secrets guide](manuals/secrets-sops.md) |
| 3 | Build the management and Argo CD clusters | Workstation | [Kubernetes guide](manuals/Talos-K8s-setup.md#-part-a--management-and-argo-cd) |
| 4 | Deploy Talos and its ecosystem | Workstation | [Kubernetes guide](manuals/Talos-K8s-setup.md#-part-b--talos-and-ecosystem) |

> [!TIP]
> Each guide starts with a short checklist and keeps the long explanations folded away under **"Why?"** sections. Read them when something doesn't behave as expected.

### 🧰 Before you start

- [ ] **Hyper-V lab:** Windows with **Hyper-V** and hardware virtualization enabled, plus a Debian-compatible **WSL** distribution (for building the Proxmox installer ISOs)
- [ ] **Or real machines:** three Proxmox-capable machines with two empty Ceph disks each, a USB stick per machine, and a Windows (with WSL) or Debian-based Linux workstation ([how](manuals/PVE-setup.md#-real-proxmox-machines))
- [ ] A **GitHub fork** of this repo named `pve-lab-stack`, plus a GitHub App with read access to it
- [ ] Enough RAM and disk for your chosen [size](#-sizing)

## 📏 Sizing

| | Single node | Multi-node |
|---|---|---|
| Proxmox nodes | 1 | 3 |
| Storage | Local (`ceph_enabled = false`) | Ceph |
| Talos | 1 control plane + 1 worker | 3 control planes + 3 workers |
| Load spread across nodes | ❌ | ✅ |
| Rolling node maintenance | ❌ | ✅ (at recommended size) |
| Survives losing a machine | ❌ | Hyper-V lab ❌ (one host) · bare metal ✅ |
| **Hyper-V host needs (minimum)** | **18 vCPU · 26 GB RAM · 220 GB disk** | **36 vCPU · 72 GB RAM · 1.1 TB disk** |
| **Bare metal needs (minimum)** | 1 machine with the node spec | 3 machines, each with the per-node spec + 2 empty Ceph disks |
| Details | [single-node spec](manuals/minimal-single-node.md) | [multi-node spec](manuals/minimal-multi-node.md) |

> [!NOTE]
> **In the Hyper-V lab, multi-node isn't HA.** Every Proxmox node is a VM on the same Windows host, so the host is still a single point of failure. Multi-node spreads the load and lets you take one node down at a time; your real recovery plan is rebuilding from this repo. [More](manuals/minimal-multi-node.md#%EF%B8%8F-multi-node-means-load-spread-not-resiliency)
>
> On **three bare-metal Proxmox machines** the same code gives you real HA. Skip the Hyper-V scripts and follow [Real Proxmox machines](manuals/PVE-setup.md#-real-proxmox-machines).

> [!IMPORTANT]
> The defaults build the **multi-node layout**. A single node needs **`ceph_enabled = false`** plus the root settings listed on the [single-node page](manuals/minimal-single-node.md#-switching-from-the-multi-node-defaults).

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
| `pve-ais/`, `scripts/proxmox/infra/` | Proxmox answer files, installer ISO builder and first-boot script |
| `scripts/hyper-v/` | Hyper-V lab only, run on the Windows host: create and remove the Proxmox VMs (skip on bare metal) |
| `scripts/workstation/windows/` | Run on a Windows workstation: tool setup (`setup-lab-tools.ps1`), hosts file, CA import |
| `scripts/workstation/linux/` | Run on a Linux workstation: tool setup (`setup-lab-tools.sh`), hosts file, CA import |
| `scripts/workstation/versions.json` | Pinned tool versions shared by both setup scripts |
| `scripts/proxmox/`, `scripts/services/` | Run on the Proxmox nodes and the LXCs (Ceph, cluster, DNS, Harbor) |
| `infrastructure/`, `modules/infrastructure/` | Proxmox cluster, Ceph, DNS, Harbor, CA, Talos templates |
| `kubernetes/packer/` | Management and Argo CD VM templates |
| `kubernetes/management-cluster/terraform/`, `kubernetes/argocd-cluster/terraform/` | Clone and start the two kind VMs |
| `kubernetes/argocd-cluster/argocd/` | Argo CD Helm values, including the SOPS plugin sidecar |
| `kubernetes/talos-cluster/` | Talos cluster bundle, `.sops.yaml` and the Argo CD app |
| `kubernetes/talos-ecoysytem/` | Ecosystem apps and Talos registration (the spelling is intentional) |
| `kubernetes/gitops/` | What Argo CD reads; `secrets/` holds the encrypted files |
| `manuals/` | These guides |

</details>
