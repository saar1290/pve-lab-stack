# ---------------------------------------------------------------------------
# Download the Talos metal qcow2 image built with the schematic above.
# The schematic ID is computed by Image Factory from the extension set.
# ---------------------------------------------------------------------------
resource "proxmox_download_file" "talos_nocloud_image" {
  content_type = "import"
  datastore_id = var.image_datastore
  node_name    = local.pve_nodes[0]
  url          = "https://factory.talos.dev/image/${talos_image_factory_schematic.talos_image_factory_schematic.id}/${var.talos_version}/nocloud-amd64.qcow2"
  file_name    = "talos-${var.talos_version}-nocloud-amd64.qcow2"

  depends_on = [
    terraform_data.cephfs_shared_storage
  ]
}
