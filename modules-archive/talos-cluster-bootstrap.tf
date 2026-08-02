# # ---------------------------------------------------------------------------
# # Bootstrap etcd on the first control-plane node.
# # Targets the static IP (the DHCP address is released after reboot).
# # Waits for all nodes to have their config applied first.
# # ---------------------------------------------------------------------------
# resource "talos_machine_bootstrap" "talos_cluster_bootstrap" {
#   client_configuration = talos_machine_secrets.talos_secrets.client_configuration
#   node                 = var.talos_control_plane_ips[0]
#   endpoint             = var.talos_control_plane_ips[0]

#   depends_on = [talos_machine_configuration_apply.controlplane]
# }