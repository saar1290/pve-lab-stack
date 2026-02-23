resource "proxmox_virtual_environment_vm" "harbor_vm" {
  name        = local.harbor_vm_name
  description = "Managed by Terraform"
  tags        = ["terraform", "ubuntu", "harbor"]
  node_name = local.pve_nodes[1] # specify the node for VM creation, can be changed to other nodes in the cluster if needed

  # if agent is not enabled, the VM may not be able to shutdown properly, and may need to be forced off
  stop_on_destroy = true

  startup {
    order      = "1"
    up_delay   = "30"
    down_delay = "30"
  }

  cpu {
    cores        = 4
  }

  memory {
    dedicated = 6144
  }

  disk {
    datastore_id = "local-lvm"
    import_from  = proxmox_virtual_environment_download_file.latest_ubuntu_24_noble_qcow2_img.id
    interface    = "scsi0"
    size         = 100
  }

  initialization {
    datastore_id = "local-lvm"
    user_data_file_id = proxmox_virtual_environment_file.harbor_vm_cloud_init_userdata.id
  }
}

resource "proxmox_virtual_environment_download_file" "latest_ubuntu_24_noble_qcow2_img" {
  content_type = "import"
  datastore_id = "shared-fs"
  node_name    = "pve-node2"
  url = "https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img"
  # need to rename the file to *.qcow2 to indicate the actual file format for import
  file_name = "noble-server-cloudimg-amd64.qcow2"
}

resource "proxmox_virtual_environment_file" "harbor_vm_cloud_init_userdata" {
  content_type = "snippets"
  datastore_id = "shared-fs"
  node_name    = "pve-node2"

  source_raw {
    data = <<-EOF
    #cloud-config
    apt:
    sources:
      docker.list:
      source: "deb [arch=amd64] https://download.docker.com/linux/ubuntu $RELEASE stable"
      keyid: 9DC858229FC7DD38854AE2D88D81803C0EBFCD88

    package_update: true
    package_upgrade: true

    packages:
    - docker-ce
    - docker-ce-cli
    - containerd.io
    - docker-compose-plugin
    - ca-certificates
    - openssl
    - vim
    - curl

    runcmd:
    - curl -L "https://github.com/docker/compose/releases/download/1.29.2/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
    - chmod +x /usr/local/bin/docker-compose
    - ln -s /usr/local/bin/docker-compose /usr/bin/docker-compose

    users:
    - name: harbor-admin
      gecos: Harbor Admin User
      groups: users,admin,wheel,docker
      sudo: "ALL=(ALL) NOPASSWD:ALL"
      shell: /bin/bash
      lock_passwd: true
      ssh_authorized_keys:
        - ${trimspace(tls_private_key.harbor_ssh_key.public_key_openssh)}
    EOF

    file_name = "harbor_vm_cloud_init_userdata.yaml"
  }
  depends_on = [ proxmox_virtual_environment_download_file.latest_ubuntu_24_noble_qcow2_img ]
}

resource "random_password" "harbor_vm_password" {
  length           = 16
  override_special = "_%@"
  special          = true
}

resource "tls_private_key" "harbor_ssh_key" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

output "harbor_password" {
  value     = random_password.harbor_vm_password.result
  sensitive = true
}