# resource "null_resource" "capi_pivot_to_workload" {
# 	triggers = {
# 		cluster_name        = local.capi_cluster_name
# 		proxmox_token_id    = proxmox_user_token.capmox.id
# 		proxmox_token_value = proxmox_user_token.capmox.value
# 	}

# 	connection {
# 		type        = "ssh"
# 		user        = "ubuntu"
# 		host        = var.kind_cluster_ip
# 		private_key = tls_private_key.bootstrap_vm_ssh_key.private_key_pem
# 	}

# 	provisioner "file" {
# 		content = <<-EOF
# 			export BOOTSTRAP_KUBECONFIG=/home/ubuntu/.kube/config
# 			export CLUSTER_NAME='${local.capi_cluster_name}'
# 			export WORKLOAD_KUBECONFIG='/home/ubuntu/.kube/${local.capi_cluster_name}.config'
# 			export PROXMOX_TOKEN_COMBINED='${proxmox_user_token.capmox.id}=${proxmox_user_token.capmox.value}'
# 		EOF
# 		destination = "/tmp/capi-pivot-env.sh"
# 	}

# 	provisioner "file" {
# 		source      = "${path.module}/../../scripts/capi-pivot-to-workload.sh"
# 		destination = "/tmp/capi-pivot-to-workload.sh"
# 	}

# 	provisioner "remote-exec" {
# 		inline = [
# 			"chmod +x /tmp/capi-pivot-to-workload.sh",
#             "dos2unix /tmp/capi-pivot-env.sh /tmp/capi-pivot-to-workload.sh",
# 			"/tmp/capi-pivot-to-workload.sh",
# 		]
# 	}

# 	depends_on = [
# 		null_resource.capi_apply_cluster_manifests,
# 	]
# }