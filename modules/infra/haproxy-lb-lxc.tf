# Proxmox LXC container for HAProxy load balancer
resource "proxmox_virtual_environment_container" "haproxy_lxc" {
  description  = "Managed by Terraform"
  node_name    = var.pve_nodes[0]
  tags         = ["terraform", "ubuntu", "haproxy"]
  unprivileged = true

  features {
    nesting = true
  }

  startup {
    order      = "1"
    up_delay   = "30"
    down_delay = "30"
  }

  cpu {
    cores = var.haproxy_lxc_cpu_cores
  }

  memory {
    dedicated = var.haproxy_lxc_memory
    swap      = 0
  }

  network_interface {
    name   = "eth0"
    bridge = "vmbr0"
  }

  disk {
    datastore_id = var.vm_datastore
    size         = var.haproxy_lxc_disk_size
  }

  operating_system {
    template_file_id = proxmox_virtual_environment_download_file.ubuntu_lxc_template.id
    type             = "ubuntu"
  }

  initialization {
    hostname = "haproxy"

    ip_config {
      ipv4 {
        address = "${var.haproxy_ip}/24"
        gateway = var.default_gateway
      }
    }

    user_account {
      keys = [trimspace(tls_private_key.haproxy_ssh_key.public_key_openssh)]
    }
  }
}

# Install HAProxy and configure it to load-balance the Talos control plane API
resource "null_resource" "haproxy_install" {
  triggers = {
    container_id = proxmox_virtual_environment_container.haproxy_lxc.id
    backend_ips  = join(",", var.talos_control_plane_ips)
  }

  provisioner "file" {
    source      = "${path.root}/../scripts/install-haproxy.sh"
    destination = "/tmp/install-haproxy.sh"

    connection {
      type        = "ssh"
      user        = "root"
      host        = var.haproxy_ip
      private_key = tls_private_key.haproxy_ssh_key.private_key_pem
    }
  }

  provisioner "remote-exec" {
    connection {
      type        = "ssh"
      user        = "root"
      host        = var.haproxy_ip
      private_key = tls_private_key.haproxy_ssh_key.private_key_pem
    }
    inline = [
      "chmod +x /tmp/install-haproxy.sh",
      "dos2unix /tmp/install-haproxy.sh",
      "/tmp/install-haproxy.sh '${join(",", var.talos_control_plane_ips)}'"
    ]
  }

  depends_on = [proxmox_virtual_environment_container.haproxy_lxc]
}

# Generate SSH key pair for HAProxy VM access
resource "tls_private_key" "haproxy_ssh_key" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

# Write the private key to a file for use in provisioning and later access
resource "local_file" "haproxy_lxc_ssh_key" {
  content  = tls_private_key.haproxy_ssh_key.private_key_pem
  filename = "${local.ssh_keys_dir}/haproxy_lxc_ssh_key.pem"
}