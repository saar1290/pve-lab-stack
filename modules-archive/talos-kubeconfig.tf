# # ---------------------------------------------------------------------------
# # Fetch kubeconfig once the cluster is up.
# # ---------------------------------------------------------------------------
# resource "talos_cluster_kubeconfig" "talos_cluster_kubeconfig" {
#   client_configuration = talos_machine_secrets.talos_secrets.client_configuration
#   node                 = var.talos_control_plane_ips[0]
#   endpoint             = var.haproxy_ip

#   depends_on = [talos_machine_bootstrap.talos_cluster_bootstrap]
# }

# # ---------------------------------------------------------------------------
# # Save the kubeconfig to a local file for user convenience.
# # ---------------------------------------------------------------------------
# resource "local_file" "talos_cluster_kubeconfig_file" {
#   content  = talos_cluster_kubeconfig.talos_cluster_kubeconfig.kubeconfig_raw
#   filename = pathexpand("~/.kube/config.yaml")
# }