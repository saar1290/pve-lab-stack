resource "proxmox_download_file" "bootstrap_ubuntu_image" {
  content_type = "import"
  datastore_id = local.image_datastore
  node_name    = local.pve_bootstrap_node
  url          = "https://cloud-images.ubuntu.com/${var.vm_ubuntu_canonical_name}/current/${var.vm_ubuntu_canonical_name}-server-cloudimg-amd64.img"
  file_name    = "bootstrap-kind-ubuntu-amd64.qcow2"
}