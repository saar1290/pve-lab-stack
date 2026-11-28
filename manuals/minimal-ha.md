<div align="center">

[⬅️ Overview](../README.md) &nbsp;·&nbsp; **Sizing: HA** &nbsp;·&nbsp; [Sizing: single node](minimal-single-node.md) &nbsp;·&nbsp; [Guide 1: Proxmox ➡️](PVE-setup.md)

# 🏢 Minimal spec: HA

</div>

> [!IMPORTANT]
> This is the smallest HA footprint for this project. There is no smaller HA tier; below these numbers, expect failures.

**Topology:** 3 Proxmox nodes, each running Ceph (MON, MGR, one OSD). Talos runs 3 control planes + 3 workers. At the recommended size, it survives losing one node, one control plane or one worker.

## 🖥️ Per Proxmox node (set on each of the 3)

| Resource | Minimum | Recommended |
|---|---|---|
| vCPU | 12 | 16 |
| RAM | 24 GB | 36 GB (survives one node loss) |
| OS disk | 64 GB | 64 GB |
| Ceph OSD disk | 300 GB | 300 GB |
| **Total for all 3 nodes** | **36 vCPU, 72 GB RAM, 1,092 GB disk** | **48 vCPU, 108 GB RAM, 1,092 GB disk** |

> [!TIP]
> **Your Windows host needs at least the 3-node total** (36 vCPU, 72 GB RAM, about 1.1 TB disk), plus what Windows itself uses.

## 📦 Guests (cluster-wide)

| VM / LXC | vCPU | RAM | Disk |
|---|---|---|---|
| Management VM (CAPI, CAPMOX, CABPT, CACPPT) | 2 | 3 GB | 15 GB |
| Argo CD VM (dedicated kind cluster) | 4 | 6 GB | 20 GB |
| Talos control plane × 3 | 4 each | 6 GB each | 25 GB each |
| Talos worker × 3 | 2 each | 4 GB each | 25 GB each |
| DNS LXC | 1 | 0.5 GB | 2 GB |
| Harbor (registry) LXC | 2 | 4 GB | 40 GB |
| **Total** | **27** | **43.5 GB** | **227 GB** |

At the minimum size, that leaves 9 vCPU and 28.5 GB RAM across the 3 nodes for Proxmox and Ceph themselves (21 vCPU and 64.5 GB at the recommended size). On Ceph, the guests plus 20 GB of CephFS take 741 GB of the 900 GB raw, leaving about 159 GB raw, which is about 53 GB of usable space at pool size 3. Proxmox itself lives on the 64 GB OS disks.

> [!NOTE]
> These are sizing targets. The current code uses different values (for example dnsmasq instead of BIND, and larger Talos disks). See [Guide 1, Step 0](PVE-setup.md#-step-0--check-the-plan).

<details>
<summary><b>💡 Notes</b></summary>

- **Ceph:** 3 MONs, pool size 3 / min_size 2, host failure domain. Guests use about 247 GB logical (227 GB guests + 20 GB CephFS for ISOs and snippets). That's 741 GB raw across three 300 GB OSDs, about 82% full: tight but OK. Ceph warns at 85%, so add disk before adding guests.
- **Node loss:** you need the recommended 36 GB per node to survive one node going down. At 24 GB, guests wait for the node to come back.
- **Placement:** never put two Talos control planes on the same node.
- **Talos control plane:** 6 GB each. If Argo CD syncs cause memory pressure, raise to 8 GB each (+6 GB cluster total).
- **Hyper-V:** nested virtualization and MAC address spoofing on each Proxmox VM.
- **Harbor:** needs nesting and keyctl enabled.

</details>
