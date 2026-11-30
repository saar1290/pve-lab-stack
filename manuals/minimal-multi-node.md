<div align="center">

[⬅️ Overview](../README.md) &nbsp;·&nbsp; **Sizing: multi-node** &nbsp;·&nbsp; [Sizing: single node](minimal-single-node.md) &nbsp;·&nbsp; [Guide 1: Proxmox ➡️](PVE-setup.md)

# 🏢 Minimal spec: multi-node

</div>

> [!IMPORTANT]
> This is the smallest multi-node footprint for this project. There is no smaller multi-node tier; below these numbers, expect failures.

**Topology:** 3 Proxmox nodes, each running Ceph (MON, MGR, one OSD). Talos runs 3 control planes + 3 workers.

## ⚖️ Multi-node means load spread, not resiliency

All 3 Proxmox nodes are VMs on **one Windows host**. They share its CPU, RAM, power and usually its physical disks, so the host is a single point of failure for the whole lab.

| ✅ What multi-node gives you | ❌ What it doesn't |
|---|---|
| Guests and pods spread across 3 Proxmox nodes and 3 Talos workers | Surviving a host crash, reboot, Windows update or power loss |
| A real multi-node cluster to learn on: Ceph, etcd quorum, scheduling, anti-affinity | Data protection: Ceph's 3 copies sit on the same host, often on the same physical disk |
| Rolling maintenance: reboot or upgrade one Proxmox or Talos node at a time (at the recommended size) | Disaster recovery: that is your Git repo plus Packer and Terraform, not the cluster |

> [!NOTE]
> Ceph's `host` failure domain and the Talos control-plane spread protect against losing **one Proxmox VM**, not the machine underneath. Treat the lab as disposable and rebuild it from code.
>
> On **three real Proxmox machines** every node is its own failure domain, so the same code gives you real HA. See [Real Proxmox machines](PVE-setup.md#-real-proxmox-machines).

## 🖥️ Per Proxmox node (set on each of the 3)

Set these in [`create-pve-nodes.ps1`](../scripts/hyper-v/create-pve-nodes.ps1):

| Resource | Script variable | Minimum | Recommended |
|---|---|---|---|
| vCPU | `$vmProcessorCount` | `12` | `16` |
| RAM | `$vmMemory` | `24GB` | `32GB` (room to drain one node) |
| OS disk | `$vmOSDiskSize` | `64GB` | `64GB` |
| Ceph OSD disk | `$vmCephDiskSize` | `250GB` | `250GB` |
| WAL/DB disk | `$vmWalDbDiskSize` | `48GB` | `48GB` |
| **Total for all 3 nodes** | | **36 vCPU, 72 GB RAM, 1,086 GB disk** | **48 vCPU, 96 GB RAM, 1,086 GB disk** |

> [!TIP]
> **Your Windows host needs at least the 3-node total** (36 vCPU, 72 GB RAM, about 1.1 TB disk), plus what Windows itself uses. The VHDX files are dynamic, so they only take the space Proxmox and Ceph actually write.

## 📦 Guests (cluster-wide)

| VM / LXC | vCPU | RAM | Disk |
|---|---|---|---|
| Management VM (CAPI, CAPMOX, CABPT, CACPPT) | 2 | 3 GB | 15 GB |
| Argo CD VM (dedicated kind cluster) | 4 | 4 GB | 20 GB |
| Talos control plane × 3 | 4 each | 6 GB each | 15 GB each |
| Talos worker × 3 | 2 each | 3 GB each | 20 GB each |
| DNS LXC | 1 | 0.25 GB | 3 GB |
| Harbor (registry) LXC | 2 | 3 GB | 30 GB |
| **Total** | **27** | **37.25 GB** | **173 GB** |

At the minimum size, that leaves 9 vCPU and 34.75 GB RAM across the 3 nodes for Proxmox and Ceph themselves, which need about 7 GB per node (21 vCPU and 58.75 GB at the recommended size).

On Ceph, every OSD holds a full copy (3 OSDs, pool size 3). The guests plus about 10 GB of CephFS take **183 GB per OSD, 73% of 250 GB**, even if every guest disk is completely full. That leaves 67 GB free, and 29 GB before Ceph's 85% warning.

### ✏️ Where to set them

| Guest | File | Set |
|---|---|---|
| Management VM | [`kubernetes/packer/managment-cluster/variables.pkrvars.hcl`](../kubernetes/packer/managment-cluster/variables.pkrvars.hcl) | `cpu_cores = 2`<br/>`memory_mb = 3072`<br/>`disk_size = "15G"` |
| Argo CD VM | [`kubernetes/packer/argocd-cluster/variables.pkrvars.hcl`](../kubernetes/packer/argocd-cluster/variables.pkrvars.hcl) | `cpu_cores = 4`<br/>`memory_mb = 4096`<br/>`disk_size = "20G"` |
| Talos control plane | [`kubernetes/talos-cluster/main.tf`](../kubernetes/talos-cluster/main.tf) | `cp_replicas = 3`<br/>`cp_cores = 4`<br/>`cp_memory = 6144`<br/>`cp_disk_size = 15` |
| Talos worker | [`kubernetes/talos-cluster/main.tf`](../kubernetes/talos-cluster/main.tf) | `worker_replicas = 3`<br/>`worker_cores = 2`<br/>`worker_memory = 3072`<br/>`worker_disk_size = 20` |
| DNS LXC | [`infrastructure/main.tf`](../infrastructure/main.tf) | `dns_lxc_cpu_cores = 1`<br/>`dns_lxc_memory = 256`<br/>`dns_lxc_disk_size = 3` |
| Harbor LXC | [`infrastructure/main.tf`](../infrastructure/main.tf) | `harbor_lxc_cpu_cores = 2`<br/>`harbor_lxc_memory = 3072`<br/>`harbor_lxc_disk_size = 30` |

Memory values are in MiB and disk sizes in GB. The management and Argo CD VMs are clones of their Packer templates, so change their size **before** `packer build`. The code's defaults are larger; see [Guide 1, Step 0](PVE-setup.md#-step-0--check-the-plan).

<details>
<summary><b>💡 Why these disk sizes</b></summary>

Each size is what the guest needs plus about 50% headroom:

- **Management VM, 15 GB:** Ubuntu, Docker and one kind node with the CAPI, CAPMOX and Talos provider images use about 8–10 GB.
- **Argo CD VM, 20 GB:** the same base plus cert-manager, NGINX Gateway Fabric and Argo CD images, about 10–12 GB.
- **Talos control plane, 15 GB:** Talos needs at least 10 GB. etcd and the control-plane images use a few GB of that.
- **Talos worker, 20 GB:** the ecosystem images (MetalLB, cert-manager, NGINX Gateway Fabric, Proxmox CSI, Flannel) plus room for your own workloads.
- **DNS LXC, 3 GB:** an Ubuntu LXC with dnsmasq uses about 1 GB.
- **Harbor LXC, 30 GB:** Harbor itself uses about 6–8 GB. The rest caches the images the lab pulls through it.
- **CephFS, about 10 GB:** ISOs, LXC templates and the Talos image.

Ceph only stores what guests actually write, so real use is usually well below 183 GB. If you add workloads, check with `ceph df` and grow the OSD disks before Ceph reaches 85%.

</details>

<details>
<summary><b>💡 Why these RAM sizes</b></summary>

Each size is what the guest uses plus about 25–50% headroom:

- **Management VM, 3 GB:** a kind node (etcd, API server) plus the CAPI, CAPMOX and Talos providers use about 2 GB.
- **Argo CD VM, 4 GB:** a kind node plus cert-manager, NGINX Gateway Fabric and Argo CD (with the SOPS plugin) use about 2.5–3 GB.
- **Talos control plane, 6 GB:** etcd and the control plane. It ran out of memory at 4 GB under Argo CD sync load, so don't go lower.
- **Talos worker, 3 GB:** the ecosystem pods use about 1 GB, spread over 3 workers, which leaves room for your own workloads.
- **DNS LXC, 256 MB:** dnsmasq needs a few MB; this is also the code's default.
- **Harbor LXC, 3 GB:** Harbor's services (core, registry, database, Redis, job service, portal) use about 1.5–2 GB.
- **Proxmox and Ceph, about 7 GB per node:** Proxmox about 1.5 GB, Ceph MON and MGR about 1.5 GB, and the OSD up to 4 GB (Ceph's default `osd_memory_target`).

**Placement at the minimum size:** each node runs one control plane and one worker (9 GB) plus at most two of the other guests. The busiest node then needs about 13.25 + 7 = 20.25 GB of its 24 GB.

**Draining one node at the recommended size:** when you take a node down for maintenance, its guests move to the other two, so the busiest remaining node needs about 21 + 7 = 28 GB of its 32 GB.

</details>

<details>
<summary><b>💡 Notes</b></summary>

- **Ceph:** 3 MONs, pool size 3 / min_size 2, `host` failure domain. Here a "host" is a Proxmox VM, so the 3 copies spread the load across 3 OSDs but don't protect against the physical disk or the Windows host failing.
- **Physical disks:** if all the OSD VHDX files sit on one physical drive, every Ceph write hits that drive 3 times. Put them on separate drives if you can; it spreads the I/O, not the risk.
- **Maintenance:** you need the recommended 32 GB per node to drain one node and keep everything running. At 24 GB, guests on that node wait until it's back.
- **Proxmox HA:** DNS, Harbor and the management and Argo CD VMs are HA resources (`enable_ha`, on by default; only active with Ceph and more than one node). If a node goes down, Proxmox restarts them on the other nodes, spread by CPU and memory use (`crs = static`); DNS and Harbor always land on different nodes. Talos VMs aren't HA resources: Cluster API replaces them itself. As with maintenance, the other nodes need the recommended 32 GB to take the extra guests.
- **Placement:** never put two Talos control planes on the same node, so etcd keeps quorum while one node is in maintenance.
- **Talos control plane:** 6 GB each. If Argo CD syncs cause memory pressure, raise to 8 GB each (+6 GB cluster total).
- **Ceph OSD memory:** Ceph's default `osd_memory_target` is 4 GB. Lowering it to 2 GB (the smallest Ceph supports well) would free about 2 GB per node, but needs a change in [`configure_ceph.sh`](../scripts/proxmox/ceph/configure_ceph.sh).
- **Hyper-V:** nested virtualization and MAC address spoofing on each Proxmox VM.
- **Harbor:** needs nesting and keyctl enabled.

</details>
