<div align="center">

[⬅️ Overview](../README.md) &nbsp;·&nbsp; [Sizing: HA](minimal-ha.md) &nbsp;·&nbsp; **Sizing: single node** &nbsp;·&nbsp; [Guide 1: Proxmox ➡️](PVE-setup.md)

# 🏠 Minimal spec: single node (non-HA)

</div>

> [!IMPORTANT]
> This is the smallest footprint for this project. There is no smaller tier; below these numbers, expect failures.

> [!WARNING]
> **No failover, no data redundancy.** One Proxmox node, one Ceph OSD (pool size 1), one Talos control plane. If a disk, the node or the control plane fails, you wipe and redeploy from Packer and Terraform.
>
> The current code builds the HA layout (Ceph pool size 3). This tier needs code changes before it works.

**Topology:** 1 Proxmox node running everything. Talos runs 1 control plane + 1 worker.

## 🖥️ Proxmox node

| Resource | Minimum |
|---|---|
| vCPU | 18 |
| RAM | 32 GB |
| OS disk | 64 GB |
| Ceph OSD disk | 300 GB |

## 📦 Guests

| VM / LXC | vCPU | RAM | Disk |
|---|---|---|---|
| Management VM (CAPI, CAPMOX, CABPT, CACPPT) | 2 | 3 GB | 20 GB |
| Argo CD VM (dedicated kind cluster) | 4 | 6 GB | 25 GB |
| Talos control plane | 4 | 8 GB | 25 GB |
| Talos worker | 2 | 4 GB | 30 GB |
| DNS LXC | 1 | 0.5 GB | 2 GB |
| Harbor (registry) LXC | 2 | 4 GB | 50 GB |

<details>
<summary><b>💡 Notes</b></summary>

- **Ceph:** one OSD with pool size 1. Guests use about 152 GB of the 300 GB OSD, about 51% full.
- **Talos control plane:** 8 GB, because it ran out of memory at 4 GB under Argo CD sync load.
- **Hyper-V:** nested virtualization and MAC address spoofing on the Proxmox VM.
- **Harbor:** needs nesting and keyctl enabled. It can be stopped between rebuilds, but must be running at bootstrap.
- **Bootstrap order:** Harbor and DNS before the Kubernetes clusters.
- **Upgrade path:** moving to HA later means two more Proxmox nodes plus the [HA spec](minimal-ha.md).

</details>
