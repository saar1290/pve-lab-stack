locals {
  capi_cluster_name = "${var.talos_cluster_name}-capi"
}

# ---------------------------------------------------------------------------
# CAPI design replacement notes:
# This bootstrap/apply/pivot workflow supersedes direct Terraform lifecycle
# ownership of Talos cluster nodes and bootstrap operations previously handled
# by the following resources:
# - proxmox_cloned_vm.control_plane
# - proxmox_cloned_vm.talos_worker_clone
# - talos_machine_configuration_apply.controlplane
# - talos_machine_configuration_apply.worker
# - talos_machine_bootstrap.talos_cluster_bootstrap
# (talos_machine_secrets.talos_secrets remains a shared prerequisite)
# ---------------------------------------------------------------------------

# Initialize CAPI controllers (core + CAPMOX + Talos bootstrap/control-plane providers)
# inside the kind bootstrap VM.
resource "null_resource" "capi_clusterctl_init" {
  triggers = {
    bootstrap_vm_id    = proxmox_virtual_environment_vm.kind_bootstrap_vm.id
    clusterctl_version = var.clusterctl_version
    talos_version      = var.talos_version
  }

  connection {
    type        = "ssh"
    user        = "ubuntu"
    host        = var.kind_cluster_ip
    private_key = tls_private_key.bootstrap_vm_ssh_key.private_key_pem
  }

  provisioner "file" {
    source      = "${path.module}/../../scripts/capi-clusterctl-init.sh"
    destination = "/tmp/capi-clusterctl-init.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "cloud-init status --wait",
      "chmod +x /tmp/capi-clusterctl-init.sh",
      "dos2unix /tmp/capi-clusterctl-init.sh",
      "/tmp/capi-clusterctl-init.sh",
    ]
  }

  depends_on = [
    proxmox_virtual_environment_vm.kind_bootstrap_vm,
    proxmox_acl.capmox_vm_admin_token_permissions,
    proxmox_acl.capmox_datastore_admin_token_permissions,
  ]
}

# Generate and apply the initial Proxmox/Talos CAPI cluster manifests.
# This is the handoff point where CAPI starts managing Talos machine lifecycle.
resource "null_resource" "capi_apply_cluster_manifests" {
  triggers = {
    cluster_name          = local.capi_cluster_name
    talos_version         = var.talos_version
    autoscaler_enabled    = var.talos_worker_autoscaling_enabled
    kubernetes_version    = var.kubernetes_version
    cp_replicas           = length(var.talos_control_plane_names)
    worker_replicas       = length(var.talos_worker_names)
    worker_min_replicas   = var.talos_worker_machine_min_count
    worker_max_replicas   = var.talos_worker_machine_max_count
    proxmox_user_id       = proxmox_virtual_environment_user.capmox.user_id
    proxmox_token_id      = proxmox_user_token.capmox.id
    proxmox_token_value   = proxmox_user_token.capmox.value
    cp_template_vm_id     = proxmox_virtual_environment_vm.talos_control_plane_vm_template.vm_id
    worker_template_vm_id = proxmox_virtual_environment_vm.talos_worker_vm_template.vm_id
    patch_config_signature = sha256(join("|", [
      var.talos_install_disk,
      var.region,
      var.harbor_hostname,
      var.talos_resolver_nameservers != null ? join(",", var.talos_resolver_nameservers) : "",
      join(",", [for r in var.remote_repositories : "${r.name}|${r.project_name}"]),
      random_password.admin_password.result,
      tls_self_signed_cert.ca_cert.cert_pem,
    ]))
  }

  connection {
    type        = "ssh"
    user        = "ubuntu"
    host        = var.kind_cluster_ip
    private_key = tls_private_key.bootstrap_vm_ssh_key.private_key_pem
  }

  provisioner "file" {
    content     = <<-EOF
			export KUBECONFIG=/home/ubuntu/.kube/config
			export CLUSTER_NAME='${local.capi_cluster_name}'
			export KUBERNETES_VERSION='${var.kubernetes_version}'
			export TALOS_VERSION='${var.talos_version}'
			export CONTROL_PLANE_MACHINE_COUNT='${length(var.talos_control_plane_names)}'
			export WORKER_MACHINE_COUNT='${length(var.talos_worker_names)}'
			export CONTROL_PLANE_ENDPOINT_IP='${var.haproxy_ip}'
			export PROXMOX_URL='https://${var.proxmox_host}:8006/api2/json'
			export PROXMOX_ENDPOINT='https://${var.proxmox_host}:8006/api2/json'
			export PROXMOX_USERNAME='${proxmox_virtual_environment_user.capmox.user_id}'
			export PROXMOX_TOKEN='${proxmox_user_token.capmox.id}'
			export PROXMOX_SECRET='${proxmox_user_token.capmox.value}'
			export PROXMOX_TOKEN_COMBINED='${proxmox_user_token.capmox.id}=${proxmox_user_token.capmox.value}'
			export PROXMOX_SOURCE_NODE='${var.pve_nodes[0]}'
			export PROXMOX_ALLOWED_NODES='${join(",", var.pve_nodes)}'
			export PROXMOX_NODE='${var.pve_nodes[0]}'
			export PROXMOX_TEMPLATE_CP='${proxmox_virtual_environment_vm.talos_control_plane_vm_template.vm_id}'
			export PROXMOX_TEMPLATE_WORKER='${proxmox_virtual_environment_vm.talos_worker_vm_template.vm_id}'
			export CONTROL_PLANE_CPU_CORES='${var.talos_control_plane_cpu_cores}'
			export CONTROL_PLANE_MEMORY_MIB='${var.talos_control_plane_memory}'
			export CONTROL_PLANE_DISK_GIB='${var.talos_control_plane_disk_size}'
			export CONTROL_PLANE_DISK_STORAGE_CLASS='${var.vm_datastore}'
			export AUTOSCALER_ENABLED='${var.talos_worker_autoscaling_enabled}'
			export WORKER_CPU_CORES='${var.talos_worker_cpu_cores}'
			export WORKER_MEMORY_MIB='${var.talos_worker_memory}'
			export WORKER_DISK_GIB='${var.talos_worker_disk_size}'
			export WORKER_DISK_STORAGE_CLASS='${var.vm_datastore}'
			export WORKER_MACHINE_MIN_COUNT='${var.talos_worker_machine_min_count}'
			export WORKER_MACHINE_MAX_COUNT='${var.talos_worker_machine_max_count}'
			export PROXMOX_IPV4_RANGE_START='${var.capmox_ipv4_range_start}'
			export PROXMOX_IPV4_RANGE_END='${var.capmox_ipv4_range_end}'
			export PROXMOX_IPV4_PREFIX='${var.capmox_ipv4_prefix}'
			export PROXMOX_IPV4_GATEWAY='${var.default_gateway}'
			export CAPMOX_IPV4_RANGE_START='${var.capmox_ipv4_range_start}'
			export CAPMOX_IPV4_RANGE_END='${var.capmox_ipv4_range_end}'
			export CAPMOX_IPV4_PREFIX='${var.capmox_ipv4_prefix}'
			export CAPMOX_IPV4_GATEWAY='${var.default_gateway}'
			export TALOS_INSTALL_DISK='${var.talos_install_disk}'
			export REGION='${var.region}'
			export HARBOR_HOSTNAME='${var.harbor_hostname}'
			export HARBOR_ADMIN_USERNAME='admin'
			export HARBOR_ADMIN_PASSWORD='${random_password.admin_password.result}'
			export HARBOR_CA_CERT_FILE='/tmp/harbor-ca.crt'
			export TALOS_RESOLVER_NAMESERVERS_CSV='${var.talos_resolver_nameservers != null ? join(",", var.talos_resolver_nameservers) : ""}'
			export REMOTE_REPOSITORIES_MAP='${join(",", [for r in var.remote_repositories : "${r.name}|${r.project_name}"])}'
			export BOOT_VOLUME_DEVICE='scsi0'
			export BRIDGE='vmbr0'
			export DNS_SERVERS='${var.talos_resolver_nameservers != null && length(var.talos_resolver_nameservers) > 0 ? join(",", var.talos_resolver_nameservers) : "1.1.1.1,8.8.8.8"}'
			export GATEWAY='${var.default_gateway}'
			export IP_PREFIX='${var.capmox_ipv4_prefix}'
			export NODE_IP_RANGES='${var.capmox_ipv4_range_start}-${var.capmox_ipv4_range_end}'
			export PROXMOX_SOURCENODE='${var.pve_nodes[0]}'
			export TEMPLATE_VMID='${proxmox_virtual_environment_vm.talos_control_plane_vm_template.vm_id}'
			export VM_SSH_KEYS='${trimspace(tls_private_key.bootstrap_vm_ssh_key.public_key_openssh)}'
		EOF
    destination = "/tmp/capi-env.sh"
  }

  provisioner "file" {
    content     = tls_self_signed_cert.ca_cert.cert_pem
    destination = "/tmp/harbor-ca.crt"
  }

  provisioner "file" {
    source      = "${path.module}/../../scripts/capi-apply-cluster-manifests.sh"
    destination = "/tmp/capi-apply-cluster-manifests.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "chmod +x /tmp/capi-apply-cluster-manifests.sh",
      "dos2unix /tmp/capi-env.sh /tmp/capi-apply-cluster-manifests.sh",
      "/tmp/capi-apply-cluster-manifests.sh",
    ]
  }

  depends_on = [
    null_resource.capi_clusterctl_init,
    proxmox_virtual_environment_vm.talos_control_plane_vm_template,
    proxmox_virtual_environment_vm.talos_worker_vm_template,
  ]
}

# resource "null_resource" "capi_export_kubeconfig_to_windows" {
# 	triggers = {
# 		cluster_name    = local.capi_cluster_name
# 		bootstrap_vm_ip = var.kind_cluster_ip
# 		pivot_marker    = null_resource.capi_pivot_to_workload.id
# 	}

# 	provisioner "local-exec" {
# 		interpreter = ["PowerShell", "-Command"]
# 		command     = <<-EOCMD
# 			$ErrorActionPreference = 'Stop'
# 			$kubeDir = Join-Path $HOME '.kube'
# 			New-Item -ItemType Directory -Force -Path $kubeDir | Out-Null
# 			$target = Join-Path $kubeDir 'config.yaml'
# 			ssh -i "${local_file.bootstrap_vm_ssh_key.filename}" -o StrictHostKeyChecking=no ubuntu@${var.kind_cluster_ip} "cat /home/ubuntu/.kube/${local.capi_cluster_name}.config" | Set-Content -Path $target -Encoding ascii
# 		EOCMD
# 	}

# 	depends_on = [
# 		null_resource.capi_install_cp_dns_watcher,
# 	]
# }

