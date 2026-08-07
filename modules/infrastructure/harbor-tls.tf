# Generate self-signed certificate for Harbor
# RSA key of size 4096 bits
resource "tls_private_key" "rsa-4096-harbor" {
  algorithm = "RSA"
  rsa_bits  = 4096
  depends_on = [
    terraform_data.harbor_docker_install
  ]
}

# Request self-signed certificate for Harbor
resource "tls_cert_request" "csr_harbor" {
  private_key_pem = tls_private_key.rsa-4096-harbor.private_key_pem
  subject {
    common_name         = var.harbor_hostname
    organization        = var.organization
    organizational_unit = var.organizational_unit
    country             = var.country
    province            = var.province
    locality            = var.locality
  }

  dns_names = [
    var.domain,
    var.harbor_hostname,
    trimsuffix(var.harbor_hostname, ".${var.domain}")
  ]
}

# Signed certificate for Harbor using the CA
resource "tls_locally_signed_cert" "harbor_cert" {
  cert_request_pem   = tls_cert_request.csr_harbor.cert_request_pem
  ca_private_key_pem = tls_self_signed_cert.ca_cert.private_key_pem
  ca_cert_pem        = tls_self_signed_cert.ca_cert.cert_pem

  validity_period_hours = 8760 # 1 year

  allowed_uses = [
    "key_encipherment",
    "digital_signature",
    "server_auth",
  ]
  early_renewal_hours = 168
  is_ca_certificate   = false
}

# Write certificate and private key to file
resource "terraform_data" "write_harbor_certificates_files" {
  triggers_replace = {
    harbor_cert      = tls_locally_signed_cert.harbor_cert.cert_pem
    harbor_key       = sensitive(trimspace(tls_private_key.rsa-4096-harbor.private_key_pem))
    docker_certs_dir = local.docker_certs_dir
  }

  connection {
    type        = "ssh"
    user        = "root"
    host        = var.harbor_ip
    private_key = local.proxmox_ssh_private_key
  }

  provisioner "remote-exec" {
    inline = [
      "sudo mkdir -p ${self.triggers_replace.docker_certs_dir}",
      "echo '${self.triggers_replace.harbor_key}' | sudo tee ${self.triggers_replace.docker_certs_dir}/${var.harbor_hostname}.key",
      "echo '${self.triggers_replace.harbor_cert}' | sudo tee ${self.triggers_replace.docker_certs_dir}/${var.harbor_hostname}.crt"
    ]
  }
}
