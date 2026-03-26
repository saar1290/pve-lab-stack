# Download Talos Qcow2 image
resource "proxmox_virtual_environment_download_file" "talos_qcow2_image" {
  content_type = "import"
  datastore_id = var.image_datastore
  node_name    = var.pve_nodes[0]
  url          = "https://factory.talos.dev/image/376567988ad370138ad8b2698212367b8edcb69b5fd68c80be1f2ec7d603b4ba/${var.talos_version}/metal-amd64.qcow2"
}

# Proxmox VM for Talos control plane
resource "proxmox_virtual_environment_vm" "talos_control_plane_vm" {
  count       = var.talos_control_plane_count
  description = "Managed by Terraform"
  node_name   = var.pve_nodes[count.index % length(var.pve_nodes)]
  tags        = ["terraform", "talos", "control-plane"]

  cpu {
    cores = var.talos_control_plane_cpu_cores
    type  = "host"
  }

  memory {
    dedicated = var.talos_control_plane_memory
  }

  network_device {
    model  = "virtio"
    queues = var.talos_control_plane_cpu_cores
  }

  disk {
    datastore_id = var.vm_datastore
    import_from  = proxmox_virtual_environment_download_file.talos_qcow2_image.id
    interface    = "scsi0"
    ssd          = true
    size         = var.talos_control_plane_disk_size
  }

  machine = "q35"
  bios    = "ovmf"

  efi_disk {
    datastore_id      = var.vm_datastore
    type              = "4m"
    pre_enrolled_keys = false
  }

  initialization {
    datastore_id = var.vm_datastore

    ip_config {
      ipv4 {
        address = "${var.talos_control_plane_ips[count.index]}/24"
        gateway = var.default_gateway
      }
    }
  }

  depends_on = [null_resource.haproxy_install]
}
