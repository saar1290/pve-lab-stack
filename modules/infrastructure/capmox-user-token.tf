resource "proxmox_virtual_environment_user" "capmox" {
  user_id = "capmox@pve"
  comment = "Service account for Cluster API (CAPMOX)"
  enabled = true

  depends_on = [
    tls_self_signed_cert.ca_cert,
    tls_locally_signed_cert.proxmox_cert,
    tls_private_key.rsa-4096-proxmox,
    local_file.proxmox_key_pem,
    local_file.proxmox_cert_pem,
    terraform_data.import_ca_to_windows_trusted_root,
    terraform_data.create_cluster,
    terraform_data.join_node_2,
    terraform_data.join_node_3
  ]
}

# CAPMOX discovers and creates VMs through the Proxmox API. The propagated
# node audit grant permits the node status lookup used before provisioning.
resource "proxmox_acl" "capmox_vm_admin" {
  path      = "/"
  role_id   = "PVEVMAdmin"
  user_id   = proxmox_virtual_environment_user.capmox.user_id
  propagate = true
}

resource "proxmox_acl" "capmox_node_audit" {
  path      = "/nodes"
  role_id   = "PVESysAdmin"
  user_id   = proxmox_virtual_environment_user.capmox.user_id
  propagate = true
}

# CAPMOX clones the source template and allocates the clone's disks on the
# configured Proxmox storage, which requires datastore permissions.
resource "proxmox_acl" "capmox_datastore_admin" {
  path      = "/storage"
  role_id   = "PVEDatastoreAdmin"
  user_id   = proxmox_virtual_environment_user.capmox.user_id
  propagate = true
}

# CAPMOX must be allowed to attach the clone to vmbr0, which belongs to the
# localnetwork SDN zone.
resource "proxmox_acl" "capmox_sdn_user" {
  path      = "/sdn/zones/localnetwork"
  role_id   = "PVESDNUser"
  user_id   = proxmox_virtual_environment_user.capmox.user_id
  propagate = true
}

# 2. The API token tied to that user
resource "proxmox_user_token" "capmox" {
  user_id    = proxmox_virtual_environment_user.capmox.user_id
  token_name = "capi"
  comment    = "Token for CAPMOX user"

  # privileges_separation = false means the token inherits the user's full ACLs
  # (matches the `-privsep 0` flag from the pveum CLI example earlier)
  privileges_separation = false
}

# Generate the local clusterctl configuration file using the CAPMOX user token
resource "local_file" "clusterctl" {
  filename = "${path.root}/../kubernetes/management-cluster/capmox/clusterctl.yaml"
  content  = <<EOF
PROXMOX_URL: "https://${var.proxmox_host}:8006"
PROXMOX_TOKEN: ${proxmox_user_token.capmox.id}
PROXMOX_SECRET: ${trimprefix(trimprefix(proxmox_user_token.capmox.value, proxmox_user_token.capmox.id), "=")}
PROXMOX_SOURCENODE: ${try(local.pve_nodes[1], local.pve_nodes[0])}
EOF

  depends_on = [
    proxmox_user_token.capmox
  ]
}