# ---------------------------------------------------------------------------
# Temporary bootstrap VM for a lightweight kind / CAPI management cluster.
# Keep this as a VM rather than an LXC so the bootstrap environment has the
# most predictable kernel, cgroup, and networking behavior.
# ---------------------------------------------------------------------------

resource "proxmox_download_file" "bootstrap_ubuntu_image" {
  content_type = "import"
  datastore_id = var.image_datastore
  node_name    = var.pve_nodes[0]
  url          = "https://cloud-images.ubuntu.com/${var.vm_ubuntu_canonical_name}/current/${var.vm_ubuntu_canonical_name}-server-cloudimg-amd64.img"
  file_name    = "bootstrap-kind-ubuntu-amd64.qcow2"

  depends_on = [
    null_resource.harbor_cleanup_repos
  ]
}

resource "proxmox_virtual_environment_file" "kind_bootstrap_user_data" {
  content_type = "snippets"
  datastore_id = var.image_datastore
  node_name    = var.pve_nodes[0]

  source_raw {
    file_name = "kind-bootstrap-user-data.yaml"
    data      = <<-EOF
		#cloud-config
		package_update: true
		packages:
		  - ca-certificates
		  - curl
		  - apt-transport-https
		  - dos2unix
		  - gnupg
		  - lsb-release
		  - qemu-guest-agent
		users:
		  - default
		  - name: ubuntu
		    groups: [adm, sudo]
		    shell: /bin/bash
		    sudo: ALL=(ALL) NOPASSWD:ALL
		    ssh_authorized_keys:
		      - ${trimspace(tls_private_key.bootstrap_vm_ssh_key.public_key_openssh)}
		ssh_pwauth: false
		disable_root: false
		write_files:
		  - path: /usr/local/bin/install-kind-bootstrap.sh
		    permissions: '0755'
		    content: |
		      #!/usr/bin/env bash
		      set -euo pipefail

		      if systemctl is-active --quiet docker; then
		        exit 0
		      fi

		      export DEBIAN_FRONTEND=noninteractive
		      apt-get update -qq
		      install -m 0755 -d /etc/apt/keyrings
		      curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
		      chmod a+r /etc/apt/keyrings/docker.gpg
		      echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu ${var.vm_ubuntu_canonical_name} stable" > /etc/apt/sources.list.d/docker.list
		      apt-get update -qq
		      apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
		      systemctl enable --now docker

		      KIND_VERSION="${var.kind_version}"
		      CLUSTERCTL_VERSION="${var.clusterctl_version}"
		      curl -Lo /usr/local/bin/kind "https://kind.sigs.k8s.io/dl/$${KIND_VERSION}/kind-linux-amd64"
		      chmod +x /usr/local/bin/kind
		      curl -Lo /usr/local/bin/kubectl "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
		      chmod +x /usr/local/bin/kubectl
		      curl -Lo /usr/local/bin/clusterctl "https://github.com/kubernetes-sigs/cluster-api/releases/download/$${CLUSTERCTL_VERSION}/clusterctl-linux-amd64"
		      chmod +x /usr/local/bin/clusterctl

		      export CLUSTER_TOPOLOGY=true
		      printf '%s\n' \
		        'kind: Cluster' \
		        'apiVersion: kind.x-k8s.io/v1alpha4' \
		        'name: bootstrap' \
		        'nodes:' \
		        '  - role: control-plane' \
		        > /root/kind-bootstrap.yaml

		      kind create cluster --config /root/kind-bootstrap.yaml
		      clusterctl version
		      mkdir -p /home/ubuntu/.kube
		      kind get kubeconfig --name bootstrap > /home/ubuntu/.kube/config
		      chown -R ubuntu:ubuntu /home/ubuntu/.kube
		runcmd:
		  - [systemctl, enable, --now, qemu-guest-agent]
		  - [bash, /usr/local/bin/install-kind-bootstrap.sh]
		EOF
  }
}

resource "proxmox_virtual_environment_vm" "kind_bootstrap_vm" {
  name        = var.bootstrap_vm_name
  description = "Temporary bootstrap VM for kind / CAPI management"
  node_name   = var.pve_nodes[0]
  tags        = ["terraform", "kind", "bootstrap", "capi"]

  stop_on_destroy = true

  agent {
    enabled = true
  }

  startup {
    order      = "1"
    up_delay   = "30"
    down_delay = "30"
  }

  cpu {
    cores = var.bootstrap_vm_cpu_cores
    type  = "host"
  }

  memory {
    dedicated = var.bootstrap_vm_memory
  }

  network_device {
    model  = "virtio"
    queues = var.bootstrap_vm_cpu_cores
  }

  disk {
    datastore_id = var.vm_datastore
    import_from  = proxmox_download_file.bootstrap_ubuntu_image.id
    interface    = "scsi0"
    ssd          = true
    size         = var.bootstrap_vm_disk_size
  }

  machine = "q35"
  bios    = "ovmf"

  boot_order = ["scsi0"]

  efi_disk {
    datastore_id = var.vm_datastore
    type         = "4m"
  }

  initialization {
    interface         = "ide2"
    datastore_id      = var.vm_datastore
    user_data_file_id = proxmox_virtual_environment_file.kind_bootstrap_user_data.id

    ip_config {
      ipv4 {
        address = "${var.kind_cluster_ip}/24"
        gateway = var.default_gateway
      }
    }
  }

  lifecycle {
    replace_triggered_by = [
      tls_private_key.bootstrap_vm_ssh_key.private_key_pem,
    ]
  }
}

# Generate a new SSH key pair for the bootstrap VM and save the private key to a local file with restricted permissions
resource "tls_private_key" "bootstrap_vm_ssh_key" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

# Write the private key to a local file with restricted permissions for use in Terraform provisioners and for manual SSH access if needed
resource "local_file" "bootstrap_vm_ssh_key" {
  content         = tls_private_key.bootstrap_vm_ssh_key.private_key_pem
  filename        = "${local.ssh_keys_dir}/bootstrap_vm_id_rsa.pem"
  file_permission = "0600"
}