<div align="center">

[⬅️ Overview](../README.md) &nbsp;·&nbsp; [Sizing: HA](minimal-ha.md) &nbsp;·&nbsp; **Sizing: single node** &nbsp;·&nbsp; [Guide 1: Proxmox ➡️](PVE-setup.md)

# 🏠 Minimal spec: single node (non-HA)

</div>

> [!IMPORTANT]
> This is the smallest footprint for this project. There is no smaller tier; below these numbers, expect failures.

> [!WARNING]
> **No failover, no data redundancy.** One Proxmox node, no Ceph, one Talos control plane. If the disk, the node or the control plane fails, you wipe and redeploy from Packer and Terraform.

**Topology:** 1 Proxmox node running everything on its local storage. Talos runs 1 control plane + 1 worker.

## 🔀 Switching from the HA defaults

Single-node mode **requires `ceph_enabled = false`**. Guests then use the node's local storage instead of Ceph.

| File | Change |
|---|---|
| [`scripts/proxmox/infra/create-pve-nodes.ps1`](../scripts/proxmox/infra/create-pve-nodes.ps1) | `$VMCount = 1` |
| `pve-ais/` | Only `pve-node-1.toml` |
| [`infrastructure/main.tf`](../infrastructure/main.tf) | One entry in `pve_nodes`<br/>`ceph_enabled = false`<br/>`vm_datastore = "local-lvm"`<br/>`image_datastore = "local"` |
| Both Packer `variables.pkrvars.hcl` ([management](../kubernetes/packer/managment-cluster/variables.pkrvars.hcl), [Argo CD](../kubernetes/packer/argocd-cluster/variables.pkrvars.hcl)) | `vm_datastore = "local-lvm"`<br/>`image_datastore = "local"` |
| [`kubernetes/talos-cluster/main.tf`](../kubernetes/talos-cluster/main.tf) | `cp_replicas = 1`, `worker_replicas = 1` |

> [!NOTE]
> `image_datastore` receives ISOs, LXC templates (`vztmpl`) and the Talos image (`import`). If the `local` storage doesn't allow all of them, enable them on the node:
> ```sh
> pvesm set local --content iso,vztmpl,backup,import,snippets
> ```

## 🖥️ Proxmox node

| Resource | Minimum |
|---|---|
| vCPU | 18 |
| RAM | 32 GB |
| OS disk (also holds the guests) | 250 GB (the VM script's default) |

> [!TIP]
> **Your Windows host needs at least** 18 vCPU, 32 GB RAM and 250 GB disk for the Proxmox VM, plus what Windows itself uses.

## 📦 Guests

| VM / LXC | vCPU | RAM | Disk |
|---|---|---|---|
| Management VM (CAPI, CAPMOX, CABPT, CACPPT) | 2 | 3 GB | 20 GB |
| Argo CD VM (dedicated kind cluster) | 4 | 6 GB | 25 GB |
| Talos control plane | 4 | 8 GB | 25 GB |
| Talos worker | 2 | 4 GB | 30 GB |
| DNS LXC | 1 | 0.5 GB | 2 GB |
| Harbor (registry) LXC | 2 | 4 GB | 50 GB |
| **Total** | **15** | **25.5 GB** | **152 GB** |

That leaves 3 vCPU, 6.5 GB RAM and about 100 GB disk on the node for Proxmox itself and images.
<details>
<summary><b>💡 Notes</b></summary>

- **Storage:** guests use about 152 GB on `local-lvm`, so the 250 GB OS disk leaves room for the Proxmox system and images.
- **Talos control plane:** 8 GB, because it ran out of memory at 4 GB under Argo CD sync load.
- **Hyper-V:** nested virtualization and MAC address spoofing on the Proxmox VM.
- **Harbor:** needs nesting and keyctl enabled. It can be stopped between rebuilds, but must be running at bootstrap.
- **Bootstrap order:** Harbor and DNS before the Kubernetes clusters.
- **Upgrade path:** moving to HA later means two more Proxmox nodes, Ceph enabled, plus the [HA spec](minimal-ha.md).

</details>
