# # Talos Control Plane Nodes - Proxmox Cloned VM Resource
# # This resource defines a Proxmox VM that is cloned from a template. It inherits most
# resource "proxmox_cloned_vm" "control_plane" {
#   count       = length(var.talos_control_plane_names)
#   node_name = var.pve_nodes[count.index % length(var.pve_nodes)]
#   name      = var.talos_control_plane_names[count.index]
  
#   clone = {
#     source_vm_id = proxmox_virtual_environment_vm.talos_control_plane_vm_template.id  # Template VM ID
#     full         = true # Perform full clone (not linked)
#   }  
# }