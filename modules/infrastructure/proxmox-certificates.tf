resource "proxmox_virtual_environment_certificate" "bootstrap_node_proxmox_cert" {
  certificate = tls_locally_signed_cert.proxmox_cert.cert_pem
  node_name   = var.pve_nodes[0]
  private_key = sensitive(trimspace(tls_private_key.rsa-4096-proxmox.private_key_pem))
  overwrite   = true

  depends_on = [
    terraform_data.create_cluster,
    terraform_data.bootstrap_cluster_destroy,
  ]
}

resource "proxmox_virtual_environment_certificate" "node_proxmox_cert" {
  count       = length(var.pve_nodes) - 1
  certificate = tls_locally_signed_cert.proxmox_cert.cert_pem
  node_name   = var.pve_nodes[count.index + 1]
  private_key = sensitive(trimspace(tls_private_key.rsa-4096-proxmox.private_key_pem))
  overwrite   = true

  depends_on = [
    terraform_data.join_cluster,
    terraform_data.bootstrap_cluster_destroy,
    terraform_data.node_cluster_destroy
  ]
}

resource "tls_private_key" "rsa-4096-proxmox" {
  algorithm  = "RSA"
  rsa_bits   = 4096
  depends_on = [
    terraform_data.import_ca_to_windows_trusted_root,
    terraform_data.window_set_hosts  
  ]
}

# Request certificate for Proxmox VE nodes
resource "tls_cert_request" "csr_proxmox_virtual_environment_certificate" {
  private_key_pem = tls_private_key.rsa-4096-proxmox.private_key_pem
  subject {
    common_name         = var.proxmox_host
    organization        = var.organization
    organizational_unit = var.organizational_unit
    country             = var.country
    province            = var.province
    locality            = var.locality
  }

  dns_names = concat(local.nodes_san_dns_names, [var.proxmox_host])
}

# Signed certificate for Proxmox VE using the root CA
resource "tls_locally_signed_cert" "proxmox_cert" {
  cert_request_pem   = tls_cert_request.csr_proxmox_virtual_environment_certificate.cert_request_pem
  ca_private_key_pem = tls_self_signed_cert.ca_cert.private_key_pem
  ca_cert_pem        = tls_self_signed_cert.ca_cert.cert_pem

  validity_period_hours = 26280 # 3 years
  early_renewal_hours   = 168
  is_ca_certificate     = false

  allowed_uses = [
    "key_encipherment",
    "digital_signature",
    "server_auth",
  ]
}

# Write the certificate and private key to files
resource "local_file" "proxmox_cert_pem" {
  content  = tls_locally_signed_cert.proxmox_cert.cert_pem
  filename = "${path.root}/../ssl/proxmox.crt"
}

resource "local_file" "proxmox_key_pem" {
  content  = tls_private_key.rsa-4096-proxmox.private_key_pem
  filename = "${path.root}/../ssl/proxmox.key"
}
