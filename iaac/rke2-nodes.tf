# Proxmox VE VM resource for RKE2 node
resource "proxmox_virtual_environment_vm" "rke2_node" {
  count       = length(var.rke2_node_names)
  name        = var.rke2_node_names[count.index]
  description = "Managed by Terraform"
  tags        = ["terraform", "ubuntu", "rke2"]
  node_name   = var.pve_nodes[count.index] # specify the node for VM creation, can be changed to other nodes in the cluster if needed

  # if agent is not enabled, the VM may not be able to shutdown properly, and may need to be forced off
  stop_on_destroy = true

  boot_order = [
    "scsi0"
  ]

  agent {
    enabled = true
  }

  startup {
    order      = "2"
    up_delay   = "30"
    down_delay = "30"
  }

  cpu {
    cores = 4
    type  = "host"
  }

  memory {
    dedicated = 12288
  }

  network_device {
    enabled = true
    bridge  = "vmbr0"
    model   = "virtio"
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
        address = "${var.rke2_node_ips[count.index]}/24"
        gateway = var.default_gateway
      }
    }

    datastore_id      = var.cloud_init_datastore
    user_data_file_id = proxmox_virtual_environment_file.rke2_node_cloud_init_userdata[count.index].id
  }

  depends_on = [
    proxmox_virtual_environment_vm.harbor_vm,
    null_resource.harbor_daemon_setup,
    null_resource.set_harbor_admin_password,
    null_resource.harbor_health_check,
    harbor_project.project,
    harbor_project.proxy_project,
    harbor_registry.docker_proxy
  ]
}

# Cloud-init user data file for RKE2 node provisioning
resource "proxmox_virtual_environment_file" "rke2_node_cloud_init_userdata" {
  count        = length(var.rke2_node_names)
  content_type = "snippets"
  datastore_id = var.image_datastore
  node_name    = var.pve_nodes[count.index] # specify the node for file download, can be changed to other nodes in the cluster if needed

  source_raw {
    data = <<-EOF
    #cloud-config
    users:
      - default
      - name: rke2
        groups: sudo
        shell: /bin/bash
        sudo: ALL=(ALL) NOPASSWD:ALL
        ssh_authorized_keys:
            - ${trimspace(tls_private_key.rke2_node_ssh_key.public_key_openssh)}
    hostname: ${var.rke2_node_names[count.index]}.${var.domain}
    timezone: "Asia/Jerusalem"
    package_update: true
    package_upgrade: true
    packages:
      - qemu-guest-agent
      - nfs-common
      - open-iscsi
      - ceph-common
      - curl
      - apt-transport-https
      - ca-certificates
      - gnupg
      - lsb-release
      - dos2unix
    runcmd:
      - systemctl enable qemu-guest-agent
      - systemctl start qemu-guest-agent
      - curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.29/deb/Release.key | gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
      - echo 'deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.29/deb/ /' | tee /etc/apt/sources.list.d/kubernetes.list
      - apt-get update
      - apt-get install -y kubectl
      - curl -sfL https://get.rke2.io | sh -
      # RKE2 service is installed but NOT started here. 
      # HA Clusters must be bootstrapped sequentially (Node 1 first, then Node 2 & 3 join it).
    EOF

    file_name = "rke2-node-${count.index + 1}-cloud-init.yaml"
  }

  depends_on = [proxmox_virtual_environment_download_file.ubuntu_qcow2_img]
}

# Generate SSH key pair for RKE2 node access
resource "tls_private_key" "rke2_node_ssh_key" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

# Write the private key to a file for use in provisioning and later access
resource "local_file" "rke2_node_ssh_key" {
  content  = tls_private_key.rke2_node_ssh_key.private_key_pem
  filename = "${local.ssh_keys_dir}/rke2_node_ssh_key.pem"
}

# Set hostname entries for Harbor and RKE2 nodes in the host machine's /etc/hosts file to allow access to Harbor and RKE2 nodes using their hostnames from the host machine
resource "null_resource" "rke2_set_hostnames" {
  count = length(var.rke2_node_names)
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
      user        = "rke2"
      host        = var.rke2_node_ips[count.index]
      private_key = local_file.rke2_node_ssh_key.content
    }
  }

  provisioner "remote-exec" {
    connection {
      type        = "ssh"
      user        = "rke2"
      host        = var.rke2_node_ips[count.index]
      private_key = local_file.rke2_node_ssh_key.content
    }
    inline = [
      "chmod +x /tmp/set-hostnames.sh",
      "dos2unix /tmp/set-hostnames.sh",
      "/tmp/set-hostnames.sh ${var.harbor_hostname} ${var.harbor_ip} ${self.triggers.rke2_node1_name} ${self.triggers.rke2_node1_ip} ${self.triggers.rke2_node2_name} ${self.triggers.rke2_node2_ip} ${self.triggers.rke2_node3_name} ${self.triggers.rke2_node3_ip} ${self.triggers.domain}"
    ]
  }
  depends_on = [proxmox_virtual_environment_vm.rke2_node]
}