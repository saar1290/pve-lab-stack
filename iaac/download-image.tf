# Download Ubuntu cloud image in QCOW2 format for VMs provisioning
resource "proxmox_virtual_environment_download_file" "ubuntu_qcow2_img" {
  content_type = "import"
  datastore_id = var.image_datastore
  node_name    = var.pve_nodes[0] # specify the node for file download, can be changed to other nodes in the cluster if needed
  url          = var.ubuntu_img_url
  # need to rename the file to *.qcow2 to indicate the actual file format for import
  file_name = replace(basename(var.ubuntu_img_url), ".img", ".qcow2")
  overwrite = false # ensure the image is updated if the URL points to a new version, can be set to false for faster provisioning after the initial download
}