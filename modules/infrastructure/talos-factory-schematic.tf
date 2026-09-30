# ---------------------------------------------------------------------------
# Image factory schematic — adds the qemu-guest-agent extension.
# The guest agent is what allows Proxmox (and bpg/proxmox provider) to read
# the DHCP IP assigned in maintenance mode without manual console lookup.
# ---------------------------------------------------------------------------
resource "talos_image_factory_schematic" "talos_image_factory_schematic" {
  schematic = yamlencode({
    customization = {
      systemExtensions = {
        officialExtensions = ["siderolabs/qemu-guest-agent"]
      }
      bootloader = "sd-boot"
    }
  })
  depends_on = [
    terraform_data.create_cluster,
    proxmox_virtual_environment_certificate.bootstrap_node_proxmox_cert,
    proxmox_virtual_environment_user.capmox
  ]
}