<div align="center">

[⬅️ Overview](../README.md) &nbsp;·&nbsp; [Sizing: multi-node](minimal-multi-node.md) &nbsp;·&nbsp; **Sizing: single node** &nbsp;·&nbsp; [Guide 1: Proxmox ➡️](PVE-setup.md)

# 🏠 Minimal spec: single node

</div>

> [!IMPORTANT]
> This is the smallest footprint for this project. There is no smaller tier; below these numbers, expect failures.

> [!WARNING]
> **No load spread, no rolling maintenance.** One Proxmox node, no Ceph, one Talos control plane. Rebooting or upgrading the node stops everything. If it breaks, you wipe and redeploy from Packer and Terraform. (Multi-node doesn't protect against a host failure either; see [why](minimal-multi-node.md#%EF%B8%8F-multi-node-means-load-spread-not-resiliency).)

**Topology:** 1 Proxmox node running everything on its local storage. Talos runs 1 control plane + 1 worker.

## 🔀 Switching from the multi-node defaults

Single-node mode **requires `ceph_enabled = false`**. Guests then use the node's local storage instead of Ceph.

| File | Change |
|---|---|
| [`scripts/hyper-v/create-pve-nodes.ps1`](../scripts/hyper-v/create-pve-nodes.ps1) | `$VMCount = 1` and the node values below |
| `pve-ais/` | Only `pve-node-1.toml` |
| [`infrastructure/main.tf`](../infrastructure/main.tf) | One entry in `pve_nodes`<br/>`ceph_enabled = false`<br/>`vm_datastore = "local-lvm"`<br/>`image_datastore = "local"` |
| Both Packer `variables.pkrvars.hcl` ([management](../kubernetes/packer/managment-cluster/variables.pkrvars.hcl), [Argo CD](../kubernetes/packer/argocd-cluster/variables.pkrvars.hcl)) | `vm_datastore = "local-lvm"`<br/>`image_datastore = "local"` |
| [`kubernetes/talos-cluster/main.tf`](../kubernetes/talos-cluster/main.tf) | `cp_replicas = 1`, `worker_replicas = 1` and the guest values below |

> [!NOTE]
> `image_datastore` receives ISOs, LXC templates (`vztmpl`) and the Talos image (`import`). If the `local` storage doesn't allow all of them, enable them on the node:
> ```sh
> pvesm set local --content iso,vztmpl,backup,import,snippets
> ```

## 🖥️ Proxmox node

Set these in [`create-pve-nodes.ps1`](../scripts/hyper-v/create-pve-nodes.ps1):

| Resource | Script variable | Minimum |
|---|---|---|
| vCPU | `$vmProcessorCount` | `18` |
| RAM | `$vmMemory` | `26GB` |
| OS disk (also holds the guests) | `$vmOSDiskSize` | `220GB` |
| Ceph OSD disk | `$vmCephDiskSize` | not used (leave as is) |
| WAL/DB disk | `$vmWalDbDiskSize` | not used (leave as is) |

The script always creates the Ceph and WAL/DB disks. With Ceph disabled, nothing writes to them beyond a partition table, and since they're dynamic VHDX files they stay a few MB on the host.

> [!TIP]
> **Your Windows host needs at least** 18 vCPU, 26 GB RAM and 220 GB disk for the Proxmox VM, plus what Windows itself uses.

## 📦 Guests

| VM / LXC | vCPU | RAM | Disk |
|---|---|---|---|
| Management VM (CAPI, CAPMOX, CABPT, CACPPT) | 2 | 3 GB | 15 GB |
| Argo CD VM (dedicated kind cluster) | 4 | 4 GB | 20 GB |
| Talos control plane | 4 | 6 GB | 15 GB |
| Talos worker | 2 | 4 GB | 20 GB |
| DNS LXC | 1 | 0.25 GB | 3 GB |
| Harbor (registry) LXC | 2 | 3 GB | 30 GB |
| **Total** | **15** | **20.25 GB** | **103 GB** |

That leaves 3 vCPU and 5.75 GB RAM on the node: about 2 GB for Proxmox itself and almost 4 GB of headroom. On the 220 GB OS disk, the installer gives about 141 GB to `local-lvm`, so the guests fill **73%** even when every guest disk is full, leaving about 38 GB free. The roughly 55 GB root volume (`local`) holds Proxmox and the images.

### ✏️ Where to set them

| Guest | File | Set |
|---|---|---|
| Management VM | [`kubernetes/packer/managment-cluster/variables.pkrvars.hcl`](../kubernetes/packer/managment-cluster/variables.pkrvars.hcl) | `cpu_cores = 2`<br/>`memory_mb = 3072`<br/>`disk_size = "15G"` |
| Argo CD VM | [`kubernetes/packer/argocd-cluster/variables.pkrvars.hcl`](../kubernetes/packer/argocd-cluster/variables.pkrvars.hcl) | `cpu_cores = 4`<br/>`memory_mb = 4096`<br/>`disk_size = "20G"` |
| Talos control plane | [`kubernetes/talos-cluster/main.tf`](../kubernetes/talos-cluster/main.tf) | `cp_replicas = 1`<br/>`cp_cores = 4`<br/>`cp_memory = 6144`<br/>`cp_disk_size = 15` |
| Talos worker | [`kubernetes/talos-cluster/main.tf`](../kubernetes/talos-cluster/main.tf) | `worker_replicas = 1`<br/>`worker_cores = 2`<br/>`worker_memory = 4096`<br/>`worker_disk_size = 20` |
| DNS LXC | [`infrastructure/main.tf`](../infrastructure/main.tf) | `dns_lxc_cpu_cores = 1`<br/>`dns_lxc_memory = 256`<br/>`dns_lxc_disk_size = 3` |
| Harbor LXC | [`infrastructure/main.tf`](../infrastructure/main.tf) | `harbor_lxc_cpu_cores = 2`<br/>`harbor_lxc_memory = 3072`<br/>`harbor_lxc_disk_size = 30` |

Memory values are in MiB and disk sizes in GB. The management and Argo CD VMs are clones of their Packer templates, so change their size **before** `packer build`.

<details>
<summary><b>💡 Why these disk sizes</b></summary>

The guest disks are the same as in the [multi-node spec](minimal-multi-node.md): what each guest needs plus about 50% headroom.

The OS disk is split by the Proxmox installer: root gets a quarter (about 55 GB), swap 8 GB, 16 GB stays free in the volume group, and the rest (about 141 GB) becomes `local-lvm`. `local-lvm` is thin, so real use is usually well below 103 GB. Check it with `pvesm status`.

</details>

<details>
<summary><b>💡 Why these RAM sizes</b></summary>

The same as in the [multi-node spec](minimal-multi-node.md), except the single worker keeps 4 GB: it runs all the ecosystem pods on its own. Without Ceph, Proxmox itself needs only about 2 GB.

</details>

<details>
<summary><b>💡 Notes</b></summary>

- **Talos control plane:** 6 GB. It ran out of memory at 4 GB under Argo CD sync load, so don't go lower; raise it to 8 GB if Argo CD syncs cause memory pressure.
- **Hyper-V:** nested virtualization and MAC address spoofing on the Proxmox VM.
- **Harbor:** needs nesting and keyctl enabled. It can be stopped between rebuilds, but must be running at bootstrap.
- **Bootstrap order:** Harbor and DNS before the Kubernetes clusters.
- **Upgrade path:** moving to multi-node later means two more Proxmox nodes, Ceph enabled, plus the [multi-node spec](minimal-multi-node.md).

</details>
