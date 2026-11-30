output "vm_id" {
  description = "The Proxmox VM ID of the clone"
  value       = proxmox_cloned_vm.cloned_vm.id
}

output "ha_resource_id" {
  description = "The clone's HA resource ID (e.g. \"vm:103\"), or null when HA is off"
  value       = try(proxmox_haresource.vm[0].resource_id, null)
}
