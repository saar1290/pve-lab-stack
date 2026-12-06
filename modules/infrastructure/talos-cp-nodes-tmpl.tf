# Spread the Talos control plane VM templates across all Proxmox nodes specified in local.pve_nodes if local-lvm is used for storage, otherwise create a single template in ceph storage
resource "proxmox_virtual_environment_vm" "talos_control_plane_vm_template" {
  count       = var.cp_datastore == "local-lvm" ? length(local.pve_nodes) : 1 

  name        = "talos-control-plane-template-pve-node-${count.index}"
  vm_id       = var.cp_datastore == "local-lvm" ? 110 + count.index : 110
  description = "Managed by Terraform"
  node_name   = local.pve_nodes[count.index]
  tags        = ["terraform", "talos-${var.talos_version}", "control-plane", "kubernetes"]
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
    datastore_id = var.cp_datastore # placing the control plane disk on the specified datastore
    import_from  = proxmox_download_file.talos_nocloud_image.id
    interface    = "scsi0"
    ssd          = true
    size         = var.talos_control_plane_disk_size
  }

  machine = "q35"
  bios    = "ovmf"

  efi_disk {
    datastore_id      = var.cp_datastore # placing the EFI disk on the specified datastore
    type              = "4m"
    pre_enrolled_keys = false
  }
}