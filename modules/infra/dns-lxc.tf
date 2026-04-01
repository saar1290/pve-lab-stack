locals {
  # Build A record map from existing variables — single source of truth.
  dns_a_records = merge(
    {
      (var.harbor_hostname)      = var.harbor_ip
      (var.argocd_hostname)      = var.ingress_ip
      (var.argocd_grpc_hostname) = var.ingress_ip
      (var.vault_hostname)       = var.ingress_ip
      (var.proxmox_host)         = var.pve_ips[0]
    },
    { for i, node in var.pve_nodes : node => var.pve_ips[i] }
  )
  # Encode as "host1=ip1,host2=ip2,..." for the install script argument.
  dns_records_arg = join(",", [for host, ip in local.dns_a_records : "${host}=${ip}"])
}

# LXC container for dnsmasq internal DNS server
resource "proxmox_virtual_environment_container" "dns_lxc" {
  description  = "Managed by Terraform"
  node_name    = var.pve_nodes[0]
  tags         = ["terraform", "ubuntu", "dns"]
  unprivileged = true

  features {
    nesting = true
  }

  startup {
    order      = "1"
    up_delay   = "15"
    down_delay = "15"
  }

  cpu {
    cores = var.dns_lxc_cpu_cores
  }

  memory {
    dedicated = var.dns_lxc_memory
    swap      = 0
  }

  network_interface {
    name   = "eth0"
    bridge = "vmbr0"
  }

  disk {
    datastore_id = var.vm_datastore
    size         = var.dns_lxc_disk_size
  }

  operating_system {
    template_file_id = proxmox_virtual_environment_download_file.ubuntu_lxc_template.id
    type             = "ubuntu"
  }

  initialization {
    hostname = "dns"

    ip_config {
      ipv4 {
        address = "${var.dns_ip}/24"
        gateway = var.default_gateway
      }
    }

    user_account {
      keys = [trimspace(tls_private_key.dns_ssh_key.public_key_openssh)]
    }
  }
}

# Install dnsmasq and write A records derived from infrastructure variables
resource "null_resource" "dns_install" {
  triggers = {
    container_id = proxmox_virtual_environment_container.dns_lxc.id
    records      = local.dns_records_arg
  }

  provisioner "file" {
    source      = "${path.root}/../scripts/install-dnsmasq.sh"
    destination = "/tmp/install-dnsmasq.sh"

    connection {
      type        = "ssh"
      user        = "root"
      host        = var.dns_ip
      private_key = tls_private_key.dns_ssh_key.private_key_pem
    }
  }

  provisioner "remote-exec" {
    connection {
      type        = "ssh"
      user        = "root"
      host        = var.dns_ip
      private_key = tls_private_key.dns_ssh_key.private_key_pem
    }

    inline = [
      "chmod +x /tmp/install-dnsmasq.sh",
      "dos2unix /tmp/install-dnsmasq.sh 2>/dev/null || sed -i 's/\\r//' /tmp/install-dnsmasq.sh",
      "/tmp/install-dnsmasq.sh '${local.dns_records_arg}' '${join(",", [for ip in var.talos_resolver_nameservers : ip if ip != var.dns_ip])}'" 
    ]
  }

  depends_on = [proxmox_virtual_environment_container.dns_lxc]
}

# SSH key pair for DNS LXC access
resource "tls_private_key" "dns_ssh_key" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

resource "local_sensitive_file" "dns_ssh_private_key" {
  content         = tls_private_key.dns_ssh_key.private_key_pem
  filename        = "${local.ssh_keys_dir}/dns_id_rsa"
  file_permission = "0600"
}
