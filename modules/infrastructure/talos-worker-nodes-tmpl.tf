resource "proxmox_virtual_environment_vm" "talos_worker_vm_template" {
  name        = "talos-worker-template"
  vm_id       = 111
  description = "Managed by Terraform"
  node_name   = var.pve_nodes[0]
  tags        = ["terraform", "talos-${var.talos_version}", "worker", "kubernetes"]
  template    = true

  # Proxmox serialises disk-import with a per-storage CFS lock.
  # 1800s (30 min) covers three sequential import + boot cycles.
  timeout_create = 1800

  agent {
    enabled = true
    wait_for_ip {
      ipv4 = true
    }
  }

  network_device {
    model = "virtio"
  }

  cpu {
    type = "host"
  }

  disk {
    datastore_id = var.vm_datastore
    import_from  = proxmox_download_file.talos_nocloud_image.id
    interface    = "scsi0"
    ssd          = true
    size         = var.talos_worker_disk_size
  }

  machine = "q35"
  bios    = "ovmf"

  efi_disk {
    datastore_id      = var.vm_datastore
    type              = "4m"
    pre_enrolled_keys = false
  }

  lifecycle {
    ignore_changes = [ipv4_addresses, ipv6_addresses, network_interface_names]
  }

  depends_on = [
    proxmox_virtual_environment_vm.talos_control_plane_vm_template
  ]
}
