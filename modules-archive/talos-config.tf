# # Talos client configuration
# data "talos_client_configuration" "talos_client_config" {
#   cluster_name         = "${var.talos_cluster_name}"
#   client_configuration = talos_machine_secrets.talos_secrets.client_configuration
#   nodes                = [for ip in var.talos_control_plane_ips[*] : "${ip}"]
# }

# resource "local_file" "talos_client_config" {
#   filename = pathexpand("~/.talos/config")
#   content  = data.talos_client_configuration.talos_client_config.talos_config
#   depends_on = [ local_file.talos_cluster_kubeconfig_file ]
# }