resource "proxmox_cloned_vm" "bootstrap_cluster_clone" {
  node_name = local.pve_bootstrap_node
  name      = "kind-bootstrap-cluster"

  clone = {
    source_vm_id = proxmox_virtual_environment_vm.bootstrap_cluster_vm_template.id  # Template VM ID
    full         = true # Perform full clone (not linked)
  }
}