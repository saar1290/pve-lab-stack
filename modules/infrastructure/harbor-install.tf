# Download Harbor installer
resource "terraform_data" "harbor_download" {
  triggers_replace = {
    harbor_version          = var.harbor_version
    harbor_installation_dir = local.harbor_installation_dir
  }

  connection {
    type        = "ssh"
    user        = "root"
    host        = var.harbor_ip
    private_key = local.proxmox_ssh_private_key
  }

  provisioner "file" {
    source      = "${path.root}/../scripts/services/harbor/download-harbor.sh"
    destination = "/tmp/download-harbor.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "chmod +x /tmp/download-harbor.sh",
      "dos2unix /tmp/download-harbor.sh",
      "/tmp/download-harbor.sh ${self.triggers_replace.harbor_version} ${self.triggers_replace.harbor_installation_dir}"
    ]
  }

  lifecycle {
    replace_triggered_by = [random_password.admin_password]
  }

  depends_on = [terraform_data.write_harbor_certificates_files]
}

# Install Harbor
resource "terraform_data" "harbor_install" {
  triggers_replace = {
    harbor_hostname         = var.harbor_hostname
    docker_certs_dir        = local.docker_certs_dir
    harbor_data_location    = local.harbor_data_location
    harbor_installation_dir = local.harbor_installation_dir
    ssl_certs_dir           = local.ssl_certs_dir
    default_admin_password  = local.default_admin_password
  }

  connection {
    type        = "ssh"
    user        = "root"
    host        = var.harbor_ip
    private_key = local.proxmox_ssh_private_key
  }

  provisioner "file" {
    source      = "${path.root}/../scripts/services/harbor/install-harbor.sh"
    destination = "/tmp/install-harbor.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "chmod +x /tmp/install-harbor.sh",
      "dos2unix /tmp/install-harbor.sh",
      "sudo /tmp/install-harbor.sh ${self.triggers_replace.harbor_hostname} ${self.triggers_replace.harbor_installation_dir} ${self.triggers_replace.harbor_data_location} ${self.triggers_replace.docker_certs_dir} ${self.triggers_replace.ssl_certs_dir} ${self.triggers_replace.default_admin_password}"
    ]
  }

  lifecycle {
    replace_triggered_by = [random_password.admin_password]
  }

  depends_on = [terraform_data.harbor_download]
}

# Health check for Harbor
resource "terraform_data" "harbor_health_check" {
  triggers_replace = {
    harbor_hostname = var.harbor_hostname
    admin_password  = local.default_admin_password
  }

  connection {
    type        = "ssh"
    user        = "root"
    host        = var.harbor_ip
    private_key = local.proxmox_ssh_private_key
  }

  provisioner "file" {
    source      = "${path.root}/../scripts/services/harbor/harbor-health-check.sh"
    destination = "/tmp/harbor-health-check.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "chmod +x /tmp/harbor-health-check.sh",
      "dos2unix /tmp/harbor-health-check.sh",
      "sudo /tmp/harbor-health-check.sh ${self.triggers_replace.harbor_hostname} ${self.triggers_replace.admin_password}"
    ]
  }

  depends_on = [terraform_data.harbor_install]
}

# Generate random password for Harbor admin user
resource "random_password" "admin_password" {
  length           = 16
  special          = false
  override_special = "@#%+=-" # bash/JSON-safe chars to meet Harbor v2.14+ password policy
  upper            = true
  lower            = true
  numeric          = true

  keepers = {
    harbor_ip       = var.harbor_ip
    harbor_hostname = var.harbor_hostname
  }
}

# Set Harbor admin password
resource "terraform_data" "set_harbor_admin_password" {
  triggers_replace = {
    harbor_hostname    = var.harbor_hostname
    new_admin_password = nonsensitive(random_password.admin_password.result)
    admin_password     = nonsensitive(local.default_admin_password)
  }

  connection {
    type        = "ssh"
    user        = "root"
    host        = var.harbor_ip
    private_key = local.proxmox_ssh_private_key
  }

  provisioner "file" {
    source      = "${path.root}/../scripts/services/harbor/set-harbor-admin-password.sh"
    destination = "/tmp/set-harbor-admin-password.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "chmod +x /tmp/set-harbor-admin-password.sh",
      "dos2unix /tmp/set-harbor-admin-password.sh",
      "/tmp/set-harbor-admin-password.sh ${self.triggers_replace.harbor_hostname} ${self.triggers_replace.new_admin_password} ${self.triggers_replace.admin_password}"
    ]
  }

  lifecycle {
    replace_triggered_by = [random_password.admin_password]
  }

  depends_on = [terraform_data.harbor_health_check]
}

resource "terraform_data" "harbor_daemon_setup" {
  triggers_replace = {
    harbor_installation_dir = local.harbor_installation_dir
  }

  connection {
    type        = "ssh"
    user        = "root"
    host        = var.harbor_ip
    private_key = local.proxmox_ssh_private_key
  }

  provisioner "file" {
    source      = "${path.root}/../scripts/services/harbor/install-harbor-service.sh"
    destination = "/tmp/install-harbor-service.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "chmod +x /tmp/install-harbor-service.sh",
      "dos2unix /tmp/install-harbor-service.sh",
      "sudo /tmp/install-harbor-service.sh ${self.triggers_replace.harbor_installation_dir}"
    ]
  }

  depends_on = [terraform_data.set_harbor_admin_password]
}