# Proxmox and Talos lab

This lab runs Proxmox VE on nested Hyper-V VMs, with Ceph, dnsmasq and Harbor.
Two Packer-built VMs run separate kind clusters: one for Cluster API/CAPMOX
management and one for Argo CD. Argo CD deploys a Talos workload cluster and
its ecosystem.

## Start here

1. Choose a capacity reference: [single node](manuals/minimal-single-node.md)
   or [HA](manuals/minimal-ha.md). These are sizing targets, not settings
   automatically applied by the code. See the compatibility warnings in the
   Proxmox guide before choosing a topology.
2. Follow [Proxmox and infrastructure setup](manuals/PVE-setup.md).
3. Follow [management, Argo CD and Talos setup](manuals/Talos-K8s-setup.md).

The guides use the automated installer; the old graphical installation
supplement is no longer part of the setup path. The current workflow has
unresolved GitOps credential and configuration handoffs: observe the stop
points in the guides before publishing manifests or applying later stages.
A GitHub App with access to the GitOps repository is required before building
the Argo CD VM; the Kubernetes guide explains how to prepare it.

## Repository map

| Path | Purpose |
|---|---|
| `pve-ais/`, `scripts/proxmox/infra/` | Automated Proxmox installation and Hyper-V setup |
| `infrastructure/`, `modules/infrastructure/` | Proxmox cluster, Ceph, DNS, Harbor, CA and Talos templates |
| `kubernetes/packer/` | Management and Argo CD VM templates |
| `kubernetes/management-cluster/terraform/`, `kubernetes/argocd-cluster/terraform/` | Clone and start the kind-cluster VMs |
| `kubernetes/talos-cluster/` | Generate the Talos bundle and Argo CD application |
| `kubernetes/talos-ecoysytem/` | Register Talos and create ecosystem applications (directory spelling is intentional) |
| `kubernetes/post-provisioning-commands.yml` | Original ordered workstation handoff commands, explained in the Kubernetes guide |

Terraform state, generated manifests, kubeconfigs, Packer inputs and `ssl/`
can contain passwords, tokens and private keys. See the
[GitOps security checklist](manuals/Talos-K8s-setup.md#before-starting-gitops-and-credential-stop-points)
before committing or pushing. Restrict access and back up secrets securely;
base64 and private repositories are not secret-management systems.
