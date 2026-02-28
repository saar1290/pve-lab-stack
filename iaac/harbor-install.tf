# Download Harbor installer
resource "null_resource" "harbor_download" {
  triggers = {
    harbor_version          = var.harbor_version
    harbor_installation_dir = local.harbor_installation_dir
  }
  provisioner "file" {
    source      = "${path.root}/scripts/download-harbor.sh"
    destination = "/tmp/download-harbor.sh"

    connection {
      type        = "ssh"
      user        = "harbor"
      host        = var.harbor_ip
      private_key = local_file.harbor_vm_ssh_key.content
    }
  }
  provisioner "remote-exec" {
    connection {
      type        = "ssh"
      user        = "harbor"
      host        = var.harbor_ip
      private_key = local_file.harbor_vm_ssh_key.content
    }
    inline = [
      "chmod +x /tmp/download-harbor.sh",
      "dos2unix /tmp/download-harbor.sh",
      "/tmp/download-harbor.sh ${self.triggers.harbor_version} ${self.triggers.harbor_installation_dir}"
    ]
  }
  lifecycle {
    replace_triggered_by = [random_password.admin_password]
  }
  depends_on = [null_resource.write_harbor_certificates_files]
}

# Install Harbor
resource "null_resource" "harbor_install" {
  triggers = {
    harbor_hostname         = var.harbor_hostname
    docker_certs_dir        = local.docker_certs_dir
    harbor_data_location    = local.harbor_data_location
    harbor_installation_dir = local.harbor_installation_dir
  }

  provisioner "file" {
    source      = "${path.root}/scripts/install-harbor.sh"
    destination = "/tmp/install-harbor.sh"

    connection {
      type        = "ssh"
      user        = "harbor"
      host        = var.harbor_ip
      private_key = local_file.harbor_vm_ssh_key.content
    }
  }

  provisioner "remote-exec" {
    connection {
      type        = "ssh"
      user        = "harbor"
      host        = var.harbor_ip
      private_key = local_file.harbor_vm_ssh_key.content
    }
    inline = [
      "chmod +x /tmp/install-harbor.sh",
      "dos2unix /tmp/install-harbor.sh",
      "sudo /tmp/install-harbor.sh ${self.triggers.harbor_hostname} ${self.triggers.harbor_installation_dir} ${self.triggers.harbor_data_location} ${self.triggers.docker_certs_dir} ${local.ssl_certs_dir}"
    ]
  }

  lifecycle {
    replace_triggered_by = [random_password.admin_password]
  }

  depends_on = [null_resource.harbor_download]
}

# Set hostname entries for Harbor and RKE2 nodes in the host machine's /etc/hosts file to allow access to Harbor and RKE2 nodes using their hostnames from the host machine
resource "null_resource" "harbor_set_hostnames" {
  triggers = {
    harbor_hostname = var.harbor_hostname
    harbor_ip       = var.harbor_ip
    rke2_node1_name = var.rke2_node_names[0]
    rke2_node1_ip   = var.rke2_node_ips[0]
    rke2_node2_name = var.rke2_node_names[1]
    rke2_node2_ip   = var.rke2_node_ips[1]
    rke2_node3_name = var.rke2_node_names[2]
    rke2_node3_ip   = var.rke2_node_ips[2]
    domain          = var.domain
  }

  provisioner "file" {
    source      = "${path.root}/scripts/set-hostnames.sh"
    destination = "/tmp/set-hostnames.sh"

    connection {
      type        = "ssh"
      user        = "harbor"
      host        = var.harbor_ip
      private_key = local_file.harbor_vm_ssh_key.content
    }
  }

  provisioner "remote-exec" {
    connection {
      type        = "ssh"
      user        = "harbor"
      host        = var.harbor_ip
      private_key = local_file.harbor_vm_ssh_key.content
    }
    inline = [
      "chmod +x /tmp/set-hostnames.sh",
      "dos2unix /tmp/set-hostnames.sh",
      "/tmp/set-hostnames.sh ${var.harbor_hostname} ${var.harbor_ip} ${self.triggers.rke2_node1_name} ${self.triggers.rke2_node1_ip} ${self.triggers.rke2_node2_name} ${self.triggers.rke2_node2_ip} ${self.triggers.rke2_node3_name} ${self.triggers.rke2_node3_ip} ${self.triggers.domain}"
    ]
  }
  depends_on = [null_resource.harbor_install]
}

# Health check for Harbor
resource "null_resource" "harbor_health_check" {
  triggers = {
    harbor_hostname = var.harbor_hostname
    admin_password  = local.default_admin_password
  }

  provisioner "file" {
    source      = "${path.root}/scripts/harbor-health-check.sh"
    destination = "/tmp/harbor-health-check.sh"

    connection {
      type        = "ssh"
      user        = "harbor"
      host        = var.harbor_ip
      private_key = local_file.harbor_vm_ssh_key.content
    }
  }

  provisioner "remote-exec" {
    connection {
      type        = "ssh"
      user        = "harbor"
      host        = var.harbor_ip
      private_key = local_file.harbor_vm_ssh_key.content
    }
    inline = [
      "chmod +x /tmp/harbor-health-check.sh",
      "dos2unix /tmp/harbor-health-check.sh",
      "sudo /tmp/harbor-health-check.sh ${self.triggers.harbor_hostname} ${self.triggers.admin_password}"
    ]
  }
  depends_on = [null_resource.harbor_set_hostnames]
}

# Generate random password for Harbor admin user
resource "random_password" "admin_password" {
  length  = 16
  special = false  # Using no special characters to ensure bash/curl never break it
  upper   = true
  lower   = true
  numeric = true

  keepers = {
    harbor_version = var.harbor_version
  }
}

# Set Harbor admin password
resource "null_resource" "set_harbor_admin_password" {
  triggers = {
    harbor_hostname    = var.harbor_hostname
    new_admin_password = random_password.admin_password.result
    admin_password     = local.default_admin_password
  }

  provisioner "file" {
    source      = "${path.root}/scripts/set-harbor-admin-password.sh"
    destination = "/tmp/set-harbor-admin-password.sh"

    connection {
      type        = "ssh"
      user        = "harbor"
      host        = var.harbor_ip
      private_key = local_file.harbor_vm_ssh_key.content
    }
  }

  provisioner "remote-exec" {
    connection {
      type        = "ssh"
      user        = "harbor"
      host        = var.harbor_ip
      private_key = local_file.harbor_vm_ssh_key.content
    }
    inline = [
      "chmod +x /tmp/set-harbor-admin-password.sh",
      "dos2unix /tmp/set-harbor-admin-password.sh",
      "/tmp/set-harbor-admin-password.sh ${self.triggers.harbor_hostname} ${self.triggers.new_admin_password} ${self.triggers.admin_password}"
    ]
  }

  lifecycle {
    replace_triggered_by = [random_password.admin_password]
  }

  depends_on = [null_resource.harbor_health_check]
}

resource "null_resource" "harbor_daemon_setup" {
  triggers = {
    harbor_installation_dir = local.harbor_installation_dir
  }

  provisioner "file" {
    source      = "${path.root}/scripts/install-harbor-service.sh"
    destination = "/tmp/install-harbor-service.sh"

    connection {
      type        = "ssh"
      user        = "harbor"
      host        = var.harbor_ip
      private_key = local_file.harbor_vm_ssh_key.content
    }
  }

  provisioner "remote-exec" {
    connection {
      type        = "ssh"
      user        = "harbor"
      host        = var.harbor_ip
      private_key = local_file.harbor_vm_ssh_key.content
    }

    inline = [
      "chmod +x /tmp/install-harbor-service.sh",
      "dos2unix /tmp/install-harbor-service.sh",
      "sudo /tmp/install-harbor-service.sh ${self.triggers.harbor_installation_dir}"
    ]
  }

  depends_on = [null_resource.set_harbor_admin_password]
}