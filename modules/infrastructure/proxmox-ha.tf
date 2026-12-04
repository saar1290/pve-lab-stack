# Proxmox HA for the lab's long-lived guests.
#
# Only active when HA makes sense: more than one node, and Ceph so every node
# sees the guest disks (local.ha_enabled). Talos VMs are left out on purpose:
# Cluster API (CAPMOX) owns them and replaces failed machines itself.
#
# DNS and Harbor are registered here. The management and Argo CD VMs are
# registered by the pve-vm-full-clone module, because they're created later,
# by the Kubernetes roots.

# Spread HA guests by their CPU and memory use instead of only counting them,
# and re-check placement when a guest starts. This is what spreads a failed
# node's guests over the surviving nodes.
resource "proxmox_cluster_options" "ha" {
  count = local.ha_enabled ? 1 : 0

  crs_ha                    = "static" # Use static HA placement for guests
  crs_ha_rebalance_on_start = true     # Re-check placement when a guest starts
  crs_ha_auto_rebalance     = true     # PVE 9.2+: migrate HA guests when nodes become unbalanced

  # Proxmox always returns the cluster's keyboard layout. Without it here the
  # provider fails with "inconsistent result after apply" (.keyboard null -> "en-us").
  keyboard = "en-us"

  depends_on = [
    terraform_data.create_cluster,
    terraform_data.join_node_2,
    terraform_data.join_node_3,
  ]
}

resource "proxmox_haresource" "dns_lxc" {
  count          = local.ha_enabled ? 1 : 0
  resource_id    = "ct:${proxmox_virtual_environment_container.dns_lxc.vm_id}"
  state          = "started"
  comment        = "DNS (dnsmasq) - managed by Terraform"
  auto_rebalance = true # PVE 9.2+: may be moved by automatic rebalancing

  depends_on = [
    # The whole cluster is formed and Ceph storage is ready ...
    terraform_data.create_cluster,
    terraform_data.join_node_2,
    terraform_data.join_node_3,
    terraform_data.configure_ceph,
    proxmox_storage_rbd.vm_datastore,
    proxmox_cluster_options.ha,
    # ... and the container is fully provisioned, so HA never restarts it mid-install.
    terraform_data.dns_install,
  ]
}

resource "proxmox_haresource" "harbor_lxc" {
  count          = local.ha_enabled ? 1 : 0
  resource_id    = "ct:${proxmox_virtual_environment_container.harbor_lxc.vm_id}"
  state          = "started"
  comment        = "Harbor registry - managed by Terraform"
  auto_rebalance = true # PVE 9.2+: may be moved by automatic rebalancing

  depends_on = [
    terraform_data.create_cluster,
    terraform_data.join_node_2,
    terraform_data.join_node_3,
    terraform_data.configure_ceph,
    proxmox_storage_rbd.vm_datastore,
    proxmox_cluster_options.ha,
    terraform_data.harbor_daemon_setup,
    terraform_data.set_harbor_admin_password,
  ]
}

# Keep DNS and Harbor on different nodes, so one node failure never takes out both.
resource "proxmox_harule" "dns_harbor_apart" {
  count     = local.ha_enabled ? 1 : 0
  rule      = "dns-harbor-apart"
  type      = "resource-affinity"
  affinity  = "negative"
  comment   = "Keep DNS and Harbor on different nodes - managed by Terraform"
  resources = local.ha_resources
}
