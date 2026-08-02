# resource "null_resource" "capi_install_cp_dns_watcher" {
# 	triggers = {
# 		cluster_name            = local.capi_cluster_name
# 		dns_server_ip           = var.dns_ip
# 		control_plane_dns_pattern = var.capi_control_plane_dns_pattern
# 		sync_interval_seconds   = var.capi_cp_dns_sync_interval_seconds
# 		dns_ssh_key_fingerprint = sha256(tls_private_key.dns_ssh_key.private_key_pem)
# 	}

# 	connection {
# 		type        = "ssh"
# 		user        = "ubuntu"
# 		host        = var.kind_cluster_ip
# 		private_key = tls_private_key.bootstrap_vm_ssh_key.private_key_pem
# 	}

# 	provisioner "file" {
# 		source      = "${path.module}/../../scripts/capi-dnsmasq-cp-watcher.sh"
# 		destination = "/tmp/capi-dnsmasq-cp-watcher.sh"
# 	}

# 	provisioner "file" {
# 		source      = "${path.module}/../../scripts/install-capi-dnsmasq-cp-watcher.sh"
# 		destination = "/tmp/install-capi-dnsmasq-cp-watcher.sh"
# 	}

# 	provisioner "file" {
# 		content = <<-EOF
# 			DNS_SSH_PRIVATE_KEY_B64='${base64encode(tls_private_key.dns_ssh_key.private_key_pem)}'
# 			DNS_SSH_KEY_PATH='/home/ubuntu/.ssh/dnsmasq-updater'
# 			DNS_SSH_USER='root'
# 			DNS_SERVER_IP='${var.dns_ip}'
# 			DNS_CONTROL_PLANE_RECORD_PATTERN='${var.capi_control_plane_dns_pattern}'
# 			WATCH_INTERVAL_SECONDS='${var.capi_cp_dns_sync_interval_seconds}'
# 			WORKLOAD_KUBECONFIG='/home/ubuntu/.kube/${local.capi_cluster_name}.config'
# 		EOF
# 		destination = "/tmp/capi-dns-watcher.env"
# 	}

# 	provisioner "remote-exec" {
# 		inline = [
# 			"set -euo pipefail",
# 			"dos2unix /tmp/capi-dns-watcher.env /tmp/capi-dnsmasq-cp-watcher.sh /tmp/install-capi-dnsmasq-cp-watcher.sh",
# 			"chmod +x /tmp/capi-dnsmasq-cp-watcher.sh /tmp/install-capi-dnsmasq-cp-watcher.sh",
# 			"sudo /tmp/install-capi-dnsmasq-cp-watcher.sh /tmp/capi-dns-watcher.env",
# 			"sudo systemctl is-active --quiet capi-dnsmasq-cp-watcher.service",
# 		]
# 	}

# 	depends_on = [
# 		null_resource.capi_pivot_to_workload,
# 		null_resource.dns_install,
# 	]
# }