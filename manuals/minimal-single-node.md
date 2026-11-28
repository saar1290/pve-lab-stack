# Minimal Spec: Single Node (non-HA)

> This is the smallest supported footprint for this project. There is no smaller tier. Anything below these numbers is expected to fail.
>
> **Trade-off:** no failover and no data redundancy. One Proxmox node, one Ceph OSD (pool size=1), one Talos control plane. A disk, node, or control plane failure means wipe and redeploy from Packer and Terraform.

**Topology:** 1 Proxmox node running everything. Talos is 1 control plane + 1 worker.

## Proxmox node (set this)

| Resource | Minimum |
|---|---|
| vCPU | 18 |
| RAM | 32 GB |
| OS disk | 64 GB |
| Ceph OSD disk | 300 GB |

## Guests

| VM / LXC | vCPU | RAM | Disk |
|---|---|---|---|
| Mgmt VM (CAPI, CAPMOX, cabpt, cacppt) | 2 | 3 GB | 20 GB |
| ArgoCD VM (dedicated kind cluster) | 4 | 6 GB | 25 GB |
| Talos control plane | 4 | 8 GB | 25 GB |
| Talos worker | 2 | 4 GB | 30 GB |
| BIND (DNS) LXC | 1 | 0.5 GB | 2 GB |
| Harbor (registry) LXC | 2 | 4 GB | 50 GB |

## Notes

- **Ceph:** one OSD with pool size=1. Guests use about 152 GB of the 300 GB OSD, about 51% full.
- **Talos control plane:** 8 GB, since it OOMed at 4 GB under ArgoCD sync load.
- **Hyper-V:** nested virtualization and MAC address spoofing on the Proxmox VM.
- **Harbor:** needs nesting and keyctl enabled. It can be stopped between rebuilds, but must be up at bootstrap.
- **Bootstrap order:** Harbor and BIND before the Talos clusters.
- **Upgrade path:** going to HA later means two more Proxmox nodes plus the HA spec.
