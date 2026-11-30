resource "proxmox_cloned_vm" "cloned_vm" {
  node_name                            = local.pve_bootstrap_node
  name                                 = var.name
  description                          = var.description
  stop_on_destroy                      = true
  started                              = true
  purge_on_destroy                     = true
  delete_unreferenced_disks_on_destroy = true # clone's disk isn't in a `disk` block, so it must be purged explicitly

  clone = {
    source_vm_id = var.template_vm_id # Template VM ID
    full         = true               # Perform full clone (not linked)
  }

  # node_name is only the initial placement; Proxmox HA (CRS) moves the
  # VM afterwards, so don't let Terraform move/replace it back.
  lifecycle {
    ignore_changes = [node_name]
  }
}