# Read by the Argo CD root to keep both kind VMs on different nodes.
output "ha_resource_id" {
  description = "The management VM's HA resource ID, or null when HA is off"
  value       = module.management_cluster_cloned_vm.ha_resource_id
}
