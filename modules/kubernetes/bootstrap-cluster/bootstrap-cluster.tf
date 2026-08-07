resource "proxmox_cloned_vm" "bootstrap_cluster_clone" {
  node_name       = local.pve_bootstrap_node
  name            = "kind-bootstrap-cluster"
  description     = "Kind bootstrap cluster VM for CAPMOX lab environment"
  stop_on_destroy = true
  started         = true

  clone = {
    source_vm_id = var.bootstrap_cluster_template_vm_id # Template VM ID
    full         = true                                 # Perform full clone (not linked)
  }
}