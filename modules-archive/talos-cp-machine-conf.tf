# # ---------------------------------------------------------------------------
# # Per-node control-plane machine configuration.
# # Embeds the static IP so that after talosctl applies the config, the node
# # installs, reboots, and comes up on the known address — fully automated.
# # ---------------------------------------------------------------------------
# data "external" "talos_control_plane_guest_nic" {
#   count = length(var.talos_control_plane_names)

#   program = [
#     "ssh",
#     "-i",
#     var.pve_ssh_private_key_path,
#     "-o",
#     "StrictHostKeyChecking=no",
#     "root@${var.pve_ips[index(var.pve_nodes, proxmox_cloned_vm.control_plane[count.index].node_name)]}",
#     "bash",
#     "-lc",
#     "pvecli --output-format=json2 qemu agent ${proxmox_cloned_vm.control_plane[count.index].id} network-get-interfaces | jq -rc '{name: (first([.result[] | select(.name | test(\"^(ens|enp|eth)\")) | .name] // [\"eth0\"]))}'",
#   ]

#   depends_on = [proxmox_cloned_vm.control_plane]
# }

# data "talos_machine_configuration" "controlplane" {
#   count            = length(var.talos_control_plane_names)
#   cluster_name     = var.talos_cluster_name
#   cluster_endpoint = "https://${var.haproxy_ip}:6443"
#   machine_type     = "controlplane"
#   machine_secrets  = talos_machine_secrets.talos_secrets.machine_secrets

#   config_patches = concat([
#     # Add the HAProxy to the SAN certificate so that `talosctl --insecure` can connect to the API during bootstrap on the VIP IP.
#     yamlencode({
#       machine = {
#         certSANs = ["${var.haproxy_ip}"]
#       }
#     }),

#     # Must NOT set hostname or nameservers here: those fields trigger Talos conflict
#     # validators when HostnameConfig / ResolverConfig CRDs are also present.
#     yamlencode({
#       machine = {
#         install = { disk = var.talos_install_disk }
#       }
#     }),

#     # HostnameConfig CRD — static FQDN hostname.
#     # `auto = "off"` is REQUIRED alongside `hostname`: the validator rejects `hostname`
#     # unless auto is explicitly set to "off" (meaning "disable auto-generation").
#     yamlencode({
#       apiVersion = "v1alpha1"
#       kind       = "HostnameConfig"
#       auto       = "off"
#       hostname   = "${var.talos_control_plane_names[count.index]}.${var.domain}"
#     }),

#     # LinkConfig CRD — static IPv4 address and default route.
#     # Resolve guest NIC name from qemu-guest-agent by querying the VM from the
#     # PVE node over SSH, where pvecli and jq are available.
#     yamlencode({
#       apiVersion = "v1alpha1"
#       kind       = "LinkConfig"
#       name       = data.external.talos_control_plane_guest_nic[count.index].result.name
#       addresses  = [{ address = "${var.talos_control_plane_ips[count.index]}/24" }]
#       routes     = [{ gateway = var.default_gateway }]
#     }),

#     # ResolverConfig CRD — DNS nameservers.
#     yamlencode({
#       apiVersion  = "v1alpha1"
#       kind        = "ResolverConfig"
#       nameservers = var.talos_resolver_nameservers != null ? [for ns in var.talos_resolver_nameservers : { address = ns }] : []
#     }),

#     # Node labels for cluster bootstrapping and scheduling.
#     yamlencode({
#       machine = {
#         nodeLabels = {
#           "node-role.kubernetes.io/control-plane" = "true"
#           "topology.kubernetes.io/region"         = "${var.region}"
#           "topology.kubernetes.io/zone"           = var.pve_nodes[count.index % length(var.pve_nodes)]
#         }
#       }
#     }),

#     # Add trusted CA certs from the infra stage, so that the control plane can pull images from the private registry during bootstrap without additional config.
#     yamlencode({
#       apiVersion = "v1alpha1"
#       kind       = "RegistryTLSConfig"
#       name       = "${var.harbor_hostname}"
#       ca         = <<EOT
# ${tls_self_signed_cert.ca_cert.cert_pem}
#       EOT
#     }),

#     # Add Harbor authentication config to pull images from the private registry if authentication is enabled.
#     yamlencode({
#       apiVersion = "v1alpha1"
#       kind       = "RegistryAuthConfig"
#       name       = "${var.harbor_hostname}"
#       username   = "admin"
#       password   = "${random_password.admin_password.result}"
#     }),
#     ],

#     # Add registry mirror config to pull images from the private registry.
#     [for registry in var.remote_repositories[*] : yamlencode({
#       apiVersion = "v1alpha1"
#       kind       = "RegistryMirrorConfig"
#       name       = "${registry.name}"
#       endpoints = [{
#         url          = "https://${var.harbor_hostname}/v2/${registry.project_name}"
#         overridePath = true
#       }]
#     })]
#   )

#   depends_on = [proxmox_cloned_vm.control_plane]
# }

# # ---------------------------------------------------------------------------
# # Push the machine config to each node while it is in Talos maintenance mode.
# # The Talos provider connects to the maintenance-mode API (port 50000) on the
# # DHCP IP obtained from the guest agent above. The config contains the static
# # IP, so Talos installs to disk, reboots, and comes up on the known address.
# #
# # The DHCP IP is read by filtering loopback (127.x) from the ipv4_addresses
# # list reported by the guest agent. Index 1 is the first real NIC.
# # ---------------------------------------------------------------------------
# resource "talos_machine_configuration_apply" "controlplane" {
#   count = length(var.talos_control_plane_names)

#   client_configuration        = talos_machine_secrets.talos_secrets.client_configuration
#   machine_configuration_input = data.talos_machine_configuration.controlplane[count.index].machine_configuration

#   node = [for ip in flatten(proxmox_cloned_vm.control_plane[count.index].ipv4_addresses) : ip if !startswith(ip, "127.") && !startswith(ip, "169.") && (can(var.talos_control_plane_ips[count.index]))][0]

#   depends_on = [proxmox_cloned_vm.control_plane]
# }