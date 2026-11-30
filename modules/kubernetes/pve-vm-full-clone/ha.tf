# Register the cloned VM with Proxmox HA, so it restarts on another node if
# its node fails. Created right after the clone (the VM must exist first), and
# removed before the VM on destroy. Off unless the infrastructure root reports
# ha_enabled (enable_ha, Ceph and more than one node).
resource "proxmox_haresource" "vm" {
  count          = local.ha_enabled ? 1 : 0
  resource_id    = "vm:${proxmox_cloned_vm.cloned_vm.id}"
  state          = "started"
  comment        = "${var.name} - managed by Terraform"
  auto_rebalance = true # PVE 9.2+: may be moved by automatic rebalancing
}

# Optionally keep this VM on a different node than other HA guests
# (var.ha_apart_from), so one node failure never takes out all of them.
resource "proxmox_harule" "apart" {
  count     = local.ha_enabled && length(var.ha_apart_from) > 0 ? 1 : 0
  rule      = "${var.name}-apart"
  type      = "resource-affinity"
  affinity  = "negative"
  comment   = "Keep ${var.name} away from ${join(", ", var.ha_apart_from)} - managed by Terraform"
  resources = concat(proxmox_haresource.vm[*].resource_id, var.ha_apart_from)
}
