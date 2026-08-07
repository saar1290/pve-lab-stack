# Generate CA certificate and private key and public key

# RSA key of size 4096 bits
resource "tls_private_key" "rsa-4096-ca" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

# Write private key to file
resource "tls_self_signed_cert" "ca_cert" {
  private_key_pem = tls_private_key.rsa-4096-ca.private_key_pem

  subject {
    common_name         = var.ca_common_name
    organization        = var.organization
    organizational_unit = var.organizational_unit
    country             = var.country
    province            = var.province
    locality            = var.locality
  }
  validity_period_hours = var.ca_validity_period_hours
  early_renewal_hours   = var.ca_early_renewal_hours
  is_ca_certificate     = true
  allowed_uses = [
    "cert_signing",
    "crl_signing",
    "digital_signature",
  ]
}

# Write certificate and private key to file
resource "local_file" "ca_cert_pem" {
  content  = tls_self_signed_cert.ca_cert.cert_pem
  filename = "${path.root}/../ssl/ca.crt"
}

resource "local_file" "ca_private_key_pem" {
  content  = tls_self_signed_cert.ca_cert.private_key_pem
  filename = trimspace("${path.root}/../ssl/ca.key")
}

# Import CA to Windows Trusted Root Certification Authorities store
resource "terraform_data" "import_ca_to_windows_trusted_root" {
  provisioner "local-exec" {
    command     = "Start-Process powershell -Verb RunAs -ArgumentList '-Command', 'certutil -addstore -f Root ${path.cwd}/../ssl/ca.crt'"
    interpreter = ["PowerShell"]
  }
}