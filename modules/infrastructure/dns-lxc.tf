locals {
  # Build A record map from existing variables — single source of truth.
  dns_a_records = merge(
    {
      (var.harbor_hostname)      = var.harbor_ip
      (var.argocd_hostname)      = var.argocd_ip
      (var.argocd_grpc_hostname) = var.argocd_ip
      (var.management_hostname)  = var.management_ip
      (var.talos_hostname)       = var.talos_vip
      (var.vault_hostname)       = var.vault_ip
      (var.proxmox_host)         = var.pve_ips[0]
      ("ns1.${var.domain}")      = var.dns_ip
    },
    { for i, node in var.pve_nodes : node => var.pve_ips[i] }
  )
  # Encode as "host1=ip1,host2=ip2,..." for the install script argument.
  dns_records_arg = join(",", [for host, ip in local.dns_a_records : "${host}=${ip}"])
}

# LXC container for dnsmasq internal DNS server
resource "proxmox_virtual_environment_container" "dns_lxc" {
  description  = "DNS Server LXC Managed by Terraform"
  node_name    = try(var.pve_nodes[1], var.pve_nodes[0])
  tags         = ["lxc", "terraform", "ubuntu", "dns"]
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
    template_file_id = proxmox_download_file.ubuntu_lxc_image.id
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
      keys = [trimspace(local.proxmox_ssh_public_key)]
    }
  }
}

# Install dnsmasq and write A records derived from infrastructure variables
resource "terraform_data" "dns_install" {
  triggers_replace = {
    container_id = proxmox_virtual_environment_container.dns_lxc.id
    records      = local.dns_records_arg
    nameservers  = join(",", [for ip in var.nameservers : ip if ip != var.dns_ip])
    domain       = var.domain
    subnet       = var.subnet
  }

  connection {
    type        = "ssh"
    user        = "root"
    host        = var.dns_ip
    private_key = local.proxmox_ssh_private_key
  }

  provisioner "file" {
    source      = "${path.root}/../scripts/services/dns/install-dnsmasq.sh"
    destination = "/tmp/install-dnsmasq.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "chmod +x /tmp/install-dnsmasq.sh",
      "/tmp/install-dnsmasq.sh '${self.triggers_replace.records}' '${self.triggers_replace.nameservers}' '${var.domain}' '${var.subnet}'"
    ]
  }

  depends_on = [proxmox_virtual_environment_container.dns_lxc]
}