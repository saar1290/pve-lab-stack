# Download Ubuntu LXC template for Harbor container
resource "proxmox_virtual_environment_download_file" "ubuntu_lxc_template" {
  content_type = "vztmpl"
  datastore_id = var.image_datastore
  node_name    = var.pve_nodes[0]
  url          = "http://download.proxmox.com/images/system/ubuntu-24.04-standard_24.04-2_amd64.tar.zst"
}