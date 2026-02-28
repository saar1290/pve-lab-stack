# Proxmox VE VM resource for Harbor registry
resource "proxmox_virtual_environment_vm" "harbor_vm" {
  name        = local.harbor_vm_name
  description = "Managed by Terraform"
  tags        = ["terraform", "ubuntu", "harbor"]
  node_name   = var.pve_node # specify the node for VM creation, can be changed to other nodes in the cluster if needed

  # if agent is not enabled, the VM may not be able to shutdown properly, and may need to be forced off
  stop_on_destroy = true

  boot_order = [
    "scsi0"
  ]

  agent {
    enabled = true
  }

  startup {
    order      = "1"
    up_delay   = "30"
    down_delay = "30"
  }

  cpu {
    cores = 4
    type  = "host"
  }

  memory {
    dedicated = 6144
  }

  network_device {
    enabled = true
    bridge  = "vmbr0"
  }

  disk {
    datastore_id = var.vm_datastore
    import_from  = proxmox_virtual_environment_download_file.ubuntu_qcow2_img.id
    interface    = "scsi0"
    ssd          = true
    size         = 100
  }

  machine = "q35"
  bios    = "ovmf"

  efi_disk {
    datastore_id      = var.vm_datastore
    type              = "4m"
    pre_enrolled_keys = true
  }

  initialization {
    interface = "scsi1"

    ip_config {
      ipv4 {
        address = "${var.harbor_ip}/24"
        gateway = var.default_gateway
      }
    }

    datastore_id      = var.cloud_init_datastore
    user_data_file_id = proxmox_virtual_environment_file.harbor_vm_cloud_init_userdata.id
  }
}

# Download Ubuntu cloud image in QCOW2 format for Harbor VM provisioning
resource "proxmox_virtual_environment_download_file" "ubuntu_qcow2_img" {
  content_type = "import"
  datastore_id = var.image_datastore
  node_name    = var.pve_node
  url          = var.ubuntu_img_url
  # need to rename the file to *.qcow2 to indicate the actual file format for import
  file_name = replace(basename(var.ubuntu_img_url), ".img", ".qcow2")
  overwrite = false
}

# Cloud-init user data for Harbor VM provisioning
resource "proxmox_virtual_environment_file" "harbor_vm_cloud_init_userdata" {
  content_type = "snippets"
  datastore_id = var.image_datastore
  node_name    = var.pve_node

  source_raw {
    data = <<-EOF
    #cloud-config
    users:
      - default
      - name: harbor
        shell: /bin/bash
        groups: sudo
        sudo: ALL=(ALL) NOPASSWD:ALL
        ssh_authorized_keys:
          - ${trimspace(tls_private_key.harbor_ssh_key.public_key_openssh)}
    hostname: harbor.${var.domain}
    timezone: "Asia/Jerusalem"
    apt:
      sources:
        docker.list:
          source: "deb [arch=amd64] https://download.docker.com/linux/ubuntu $RELEASE stable"
          keyid: 9DC858229FC7DD38854AE2D88D81803C0EBFCD88
    package_update: true
    package_upgrade: true
    packages:
      - qemu-guest-agent
      - dos2unix
      - docker-ce
      - docker-ce-cli
      - containerd.io
      - docker-compose-plugin
      - ca-certificates
      - openssl
      - vim
      - curl
    runcmd:
      - systemctl enable qemu-guest-agent
      - systemctl start qemu-guest-agent
      - curl -L "https://github.com/docker/compose/releases/download/1.29.2/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
      - chmod +x /usr/local/bin/docker-compose
      - ln -s /usr/local/bin/docker-compose /usr/bin/docker-compose
      - usermod -aG docker harbor
  EOF

    file_name = "harbor_vm_cloud_init_userdata.yaml"
  }
  depends_on = [proxmox_virtual_environment_download_file.ubuntu_qcow2_img]
}

# Generate SSH key pair for Harbor VM access
resource "tls_private_key" "harbor_ssh_key" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

# Write the private key to a file for use in provisioning and later access
resource "local_file" "harbor_vm_ssh_key" {
  content  = tls_private_key.harbor_ssh_key.private_key_pem
  filename = "${local.ssh_keys_dir}/harbor_vm_ssh_key.pem"
}




# Harbor Projects and Registries
# resource "harbor_project" "project" {
#   for_each      = { for project in var.harbor_projects : project => project }
#   name          = each.value
#   force_destroy = true
#   depends_on    = [null_resource.set_harbor_admin_password]
# }


# resource "harbor_project" "proxy_project" {
#   for_each    = { for repo in var.remote_repositories : repo.provider => repo }
#   name        = each.value.project_name
#   registry_id = tonumber(element(split("/", harbor_registry.docker_proxy[each.key].id), length(split("/", harbor_registry.docker_proxy[each.key].id)) - 1))

#   depends_on = [harbor_registry.docker_proxy]
# }

# resource "harbor_registry" "docker_proxy" {
#   for_each      = { for repo in var.remote_repositories : repo.provider => repo }
#   provider_name = each.value.provider
#   name          = "${each.value.provider}-proxy"
#   endpoint_url  = each.value.endpoint

#   depends_on = [null_resource.set_harbor_admin_password]
# }