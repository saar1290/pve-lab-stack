# Proxmox LXC Template container for Harbor registry
# Unprivileged container with nesting enabled — sufficient for Docker CE
resource "proxmox_virtual_environment_container" "harbor_lxc" {
  description   = "Harbor Container Registry LXC Managed by Terraform"
  node_name     = try(local.pve_nodes[1], local.pve_nodes[0])
  tags          = ["lxc", "terraform", "ubuntu-${replace(var.lxc_ubuntu_canonical_version, ".", "-")}", "harbor-${replace(var.harbor_version, ".", "-")}"]
  unprivileged  = true
  start_on_boot = true
  started       = true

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
    template_file_id = proxmox_download_file.ubuntu_lxc_image.id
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

    dns {
      servers = var.nameservers
      domain  = var.domain
    }

    user_account {
      keys = [trimspace(local.proxmox_ssh_public_key)]
    }
  }

  # node_name is only the initial placement; Proxmox HA (CRS) moves the
  # container afterwards, so don't let Terraform move/replace it back.
  lifecycle {
    ignore_changes = [node_name]
  }

  depends_on = [
    proxmox_virtual_environment_container.dns_lxc,
    terraform_data.dns_install
  ]
}

# Install Docker and dependencies inside the Harbor LXC container
resource "terraform_data" "harbor_docker_install" {
  triggers_replace = {
    container_id = proxmox_virtual_environment_container.harbor_lxc.id
  }

  connection {
    type        = "ssh"
    user        = "root"
    host        = var.harbor_ip
    private_key = local.proxmox_ssh_private_key
  }

  provisioner "file" {
    source      = "${path.root}/../scripts/services/dependencies/install-docker.sh"
    destination = "/tmp/install-docker.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "chmod +x /tmp/install-docker.sh",
      "dos2unix /tmp/install-docker.sh",
      "/tmp/install-docker.sh"
    ]
  }

  depends_on = [proxmox_virtual_environment_container.harbor_lxc]
}