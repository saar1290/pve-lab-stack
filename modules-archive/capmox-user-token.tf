# CAPMOX User and Token Resources
resource "proxmox_virtual_environment_user" "capmox" {
  comment         = "CAPI Proxmox Controller 🔁"
  email           = "capmox@pve"
  enabled         = true
  user_id         = "capmox@pve"

  depends_on = [
    proxmox_virtual_environment_vm.kind_bootstrap_vm
  ]
}

resource "proxmox_user_token" "capmox" {
  comment         = "CAPI Proxmox Controller Token 🔑"
  token_name      = "capi"
  user_id         = proxmox_virtual_environment_user.capmox.user_id
  privileges_separation = true
}

resource "proxmox_acl" "capmox_vm_admin_token_permissions" {
  user_id = proxmox_virtual_environment_user.capmox.user_id
  role_id = "PVEVMAdmin"
  
  path    = "/"
  propagate = true

  depends_on = [  
    proxmox_user_token.capmox
  ]
}

resource "proxmox_acl" "capmox_datastore_admin_token_permissions" {
  user_id = proxmox_virtual_environment_user.capmox.user_id
  role_id = "PVEDatastoreAdmin"
  
  path    = "/storage"
  propagate = true

  depends_on = [  
    proxmox_user_token.capmox
  ]
}