# Proxmox LXC Template container for Harbor registry
# Unprivileged container with nesting enabled — sufficient for Docker CE
resource "proxmox_virtual_environment_container" "harbor_lxc" {
  description  = "Managed by Terraform"
  node_name    = var.pve_nodes[2]
  tags         = ["terraform", "ubuntu", "harbor"]
  unprivileged = true
  template    = true

  features {
    nesting = true
  }

  startup {
    order      = "1"
    up_delay   = "30"
    down_delay = "30"
  }

  cpu {
    cores = var.harbor_lxc_cpu_cores
  }

  memory {
    dedicated = var.harbor_lxc_memory
    swap      = 0
  }

  network_interface {
    name   = "eth0"
    bridge = "vmbr0"
  }

  disk {
    datastore_id = var.vm_datastore
    size         = var.harbor_lxc_disk_size
  }

  operating_system {
    template_file_id = proxmox_download_file.ubuntu_lxc_template.id
    type             = "ubuntu"
  }

  initialization {
    hostname = "harbor"

    ip_config {
      ipv4 {
        address = "${var.harbor_ip}/24"
        gateway = var.default_gateway
      }
    }

    user_account {
      keys = [trimspace(tls_private_key.harbor_ssh_key.public_key_openssh)]
    }
  }
}

# Install Docker and dependencies inside the Harbor LXC container
resource "null_resource" "harbor_docker_install" {
  triggers = {
    container_id = proxmox_virtual_environment_container.harbor_lxc.id
  }

  connection {
    type        = "ssh"
    user        = "root"
    host        = var.harbor_ip
    private_key = tls_private_key.harbor_ssh_key.private_key_pem
  }

  provisioner "remote-exec" {
    inline = [
      "apt-get update -qq",
      "apt-get install -y ca-certificates curl gnupg dos2unix openssl vim",
      "install -m 0755 -d /etc/apt/keyrings",
      "curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg",
      "chmod a+r /etc/apt/keyrings/docker.gpg",
      "echo 'deb [arch=amd64 signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu ${var.lxc_ubuntu_canonical_name} stable' > /etc/apt/sources.list.d/docker.list",
      "apt-get update -qq",
      "apt-get install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin",
      "systemctl enable --now docker"
    ]
  }

  depends_on = [proxmox_virtual_environment_container.harbor_lxc]
}

# Generate SSH key pair for Harbor VM access
resource "tls_private_key" "harbor_ssh_key" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

# Write the private key to a file for use in provisioning and later access
resource "local_file" "harbor_lxc_ssh_key" {
  content         = tls_private_key.harbor_ssh_key.private_key_pem
  filename        = "${local.ssh_keys_dir}/harbor_lxc_id_rsa.pem"
}