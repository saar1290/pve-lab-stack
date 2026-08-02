# # Talos Worker Nodes - Proxmox Cloned VM Resource
# # This resource defines a Proxmox VM that is cloned from a template. It inherits most
# # settings from the template and is distributed across PVE nodes in round-robin fashion.
# resource "proxmox_cloned_vm" "talos_worker_clone" {
#   count     = length(var.talos_worker_names)
#   node_name = var.pve_nodes[count.index % length(var.pve_nodes)]
#   name      = var.talos_worker_names[count.index]

#   clone = {
#     source_vm_id = proxmox_virtual_environment_vm.talos_worker_vm_template.id  # Template VM ID
#     full         = true # Perform full clone (not linked)
#   }
# }