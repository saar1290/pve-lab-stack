# Minimal Spec: HA

> This is the smallest supported HA footprint for this project. There is no smaller HA tier. Anything below these numbers is expected to fail.

**Topology:** 3 Proxmox nodes, each running Ceph (MON, MGR, one OSD). Talos is 3 control planes + 3 workers. Survives one node, control plane, or worker loss at the recommended size.

## Proxmox node (set these on each of the 3 nodes)

| Resource | Minimum | Recommended |
|---|---|---|
| vCPU | 12 | 16 |
| RAM | 24 GB | 36 GB (survives one node loss) |
| OS disk | 64 GB | 64 GB |
| Ceph OSD disk | 300 GB | 300 GB |

**Cluster total:** 36–48 vCPU, 72–108 GB RAM, 1.1 TB disk.

## Guests (cluster-wide)

| VM / LXC | vCPU | RAM | Disk |
|---|---|---|---|
| Mgmt VM (CAPI, CAPMOX, cabpt, cacppt) | 2 | 3 GB | 15 GB |
| ArgoCD VM (dedicated kind cluster) | 4 | 6 GB | 20 GB |
| Talos control plane x3 | 4 each | 6 GB each | 25 GB each |
| Talos worker x3 | 2 each | 4 GB each | 25 GB each |
| BIND (DNS) LXC | 1 | 0.5 GB | 2 GB |
| Harbor (registry) LXC | 2 | 4 GB | 40 GB |

## Notes

- **Ceph:** 3 MONs, pool size=3 with min_size=2, host failure domain. Guests use about 247 GB logical (227 GB guests + 20 GB CephFS for ISOs and snippets), which is 741 GB raw across three 300 GB OSDs, about 82% full. That's tight but acceptable for current hardware. Ceph warns at 85%, so watch it, and add disk before adding guests.
- **Node loss:** the recommended 36 GB per node is needed to survive one node going down. At the 24 GB minimum, guests wait for the node to return.
- **Placement:** never put two Talos control planes on the same node.
- **Talos control plane:** 6 GB each. If ArgoCD syncs cause memory pressure, raise to 8 GB each (+6 GB cluster total).
- **Hyper-V:** nested virtualization and MAC address spoofing on each Proxmox VM.
- **Harbor:** needs nesting and keyctl enabled.
