# ---------------------------------------------------------------------------
# Talos worker VMs.
# agent.enabled = true instructs Proxmox to query the qemu-guest-agent for
# network info. wait_for_ip.ipv4 = true makes the provider block until an
# IPv4 address is reported — guaranteeing ipv4_addresses is populated before
# talos_machine_configuration_apply tries to read it.
# ---------------------------------------------------------------------------
resource "proxmox_virtual_environment_vm" "talos_worker_vm" {
  count       = length(var.talos_worker_names)
  name        = var.talos_worker_names[count.index]
  description = "Managed by Terraform"
  node_name   = var.pve_nodes[count.index % length(var.pve_nodes)]
  tags        = ["terraform", "talos", "worker", "kubernetes"]

  # Proxmox serialises disk-import with a per-storage CFS lock.
  # 1800s (30 min) covers three sequential import + boot cycles.
  timeout_create = 1800

  agent {
    enabled = true
    wait_for_ip {
      ipv4 = true
    }
  }

  cpu {
    cores = var.talos_worker_cpu_cores
    type  = "host"
  }

  memory {
    dedicated = var.talos_worker_memory
  }

  network_device {
    model  = "virtio"
    queues = var.talos_worker_cpu_cores
  }

  disk {
    datastore_id = var.vm_datastore
    import_from  = proxmox_virtual_environment_download_file.talos_qcow2_image.id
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

  depends_on = [talos_machine_bootstrap.talos_cluster_bootstrap]
}