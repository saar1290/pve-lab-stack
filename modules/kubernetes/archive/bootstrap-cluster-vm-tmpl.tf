resource "proxmox_virtual_environment_vm" "bootstrap_cluster_vm_template" {
  name        = "kind-bootstrap-cluster-tmpl"
  description = "Bootstrap VM for kind / CAPI management"
  node_name   = local.pve_bootstrap_node
  tags        = ["terraform", "kind", "bootstrap", "kubernetes", "management", "capi"]
  template    = true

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
    cores = var.bootstrap_cluster_cpu_cores
    type  = "host"
  }

  memory {
    dedicated = var.bootstrap_cluster_memory_mb
  }

  network_device {
    model  = "virtio"
    queues = var.bootstrap_cluster_cpu_cores
  }

  disk {
    datastore_id = local.vm_datastore
    import_from  = proxmox_download_file.bootstrap_ubuntu_image.id
    interface    = "scsi0"
    ssd          = true
    size         = var.bootstrap_cluster_disk_size
  }

  machine = "q35"
  bios    = "ovmf"

  boot_order = ["scsi0"]

  efi_disk {
    datastore_id = local.vm_datastore
    type         = "4m"
  }

  initialization {
    interface         = "ide2"
    datastore_id      = local.vm_datastore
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