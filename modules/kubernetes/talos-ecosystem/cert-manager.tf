resource "local_file" "cert_manager_values" {
  content = templatefile("${path.module}/cert-manager/values.yaml.tpl", {
    harbor_hostname = local.harbor_hostname
  })
  filename = "${path.root}/../../kubernetes/gitops/ecosystem/cert-manager/values.yaml"
}

resource "tls_private_key" "rsa-4096-cert-manager" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

# Request certificate for cert-manager subCA
resource "tls_cert_request" "csr_cert_manager" {
  private_key_pem = tls_private_key.rsa-4096-cert-manager.private_key_pem

  subject {
    common_name         = "cert-manager-ca"
    organization        = var.organization
    organizational_unit = var.organizational_unit
    country             = var.country
    province            = var.province
    locality            = var.locality
  }
}

# Signed subCA certificates for cert-manager using the CA
resource "tls_locally_signed_cert" "cert_manager_ca_cert" {
  cert_request_pem   = tls_cert_request.csr_cert_manager.cert_request_pem
  ca_private_key_pem = file("${local.ssl_certs_dir}/ca.key")
  ca_cert_pem        = file("${local.ssl_certs_dir}/ca.crt")

  allowed_uses = [
    "cert_signing"
  ]
  validity_period_hours = 43800 # 5 years
  early_renewal_hours   = 168
  is_ca_certificate     = true
}

resource "local_file" "cert_manager_public_key" {
  content = templatefile("${path.module}/cert-manager/ca-key-pair.yaml.tpl", { 
    tls_crt = base64encode(tls_locally_signed_cert.cert_manager_ca_cert.cert_pem)
  })
  filename = "${path.root}/../../kubernetes/gitops/ecosystem/cert-manager/ca-key-pair.yaml"
}

resource "local_sensitive_file" "cert_manager_private_key" {
  content         = "tls_key: ${base64encode(trimspace(tls_private_key.rsa-4096-cert-manager.private_key_pem))}\n"
  filename        = "${local.ssl_certs_dir}/cert-manager.dec.yaml"
  file_permission = "0600"
}

resource "terraform_data" "encrypted_cert_manager_private_key" {
  triggers_replace = {
    key_hash = sha256(tls_private_key.rsa-4096-cert-manager.private_key_pem)
  }

  provisioner "local-exec" {
    command = "sops encrypt --filename-override ${local.private_key_enc_file} --output ${local.private_key_enc_file} ${local_sensitive_file.cert_manager_private_key.filename}"
  }
}

resource "kubectl_manifest" "cert_manager_argocd_application" {
  provider  = kubectl.argocd
  yaml_body = <<-YAML
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: cert-manager
  namespace: argocd
  annotations:
    argocd.argoproj.io/sync-wave: "1"
spec:
  project: ecosystem
  sources:
    - repoURL: "https://charts.jetstack.io"
      chart: cert-manager
      targetRevision: ${var.cert_manager_version}
      helm:
        valueFiles:
        - "$values/kubernetes/gitops/ecosystem/cert-manager/values.yaml"
    - repoURL: "https://github.com/${local.github_username}/pve-lab-stack"
      targetRevision: HEAD
      ref: values
    - repoURL: "https://github.com/${local.github_username}/pve-lab-stack"
      path: "kubernetes/gitops/ecosystem/cert-manager"
      targetRevision: HEAD
  destination:
    name: "${local.cluster_name}"
    namespace: cert-manager
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
    syncOptions:
      - CreateNamespace=true
YAML

  depends_on = [
    local_file.cert_manager_values,
    local_file.cert_manager_public_key,
    local_sensitive_file.cert_manager_private_key,
    terraform_data.encrypted_cert_manager_private_key
  ]
}