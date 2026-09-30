# Download Ubuntu LXC template for Harbor container
resource "proxmox_download_file" "ubuntu_lxc_image" {
  content_type = "vztmpl"
  datastore_id = var.image_datastore
  node_name    = var.pve_nodes[0]
  url          = "http://download.proxmox.com/images/system/ubuntu-${var.lxc_ubuntu_canonical_version}-standard_${var.lxc_ubuntu_canonical_version}-${var.lxc_ubuntu_canonical_version == "24.04" ? "2" : "1"}_amd64.tar.zst"

  depends_on = [
    terraform_data.create_cluster,
    terraform_data.join_cluster,
    terraform_data.install_ceph,
    terraform_data.create_cephfs,
    terraform_data.configure_ceph,
    terraform_data.cephfs_shared_storage
  ]
}