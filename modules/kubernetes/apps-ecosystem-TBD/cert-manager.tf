# Provision cert-manager using Helm
resource "helm_release" "cert_manager" {
  name             = "cert-manager"
  repository       = "https://charts.jetstack.io"
  chart            = "cert-manager"
  version          = var.cert_manager_version
  namespace        = "cert-manager"
  timeout          = 600
  create_namespace = true
  values = [
    file("${path.module}/cert-manager/values.yaml")
  ]
  set = [
    {
      name  = "installCRDs"
      value = "true"
    },
    {
      name  = "global.imageRegistry"
      value = "${local.harbor_hostname}/quay-proxy"
    }
  ]

  depends_on = [
    kubectl_manifest.global_gateway
  ]
}

# Generate private key for cert-manager subCA
resource "tls_private_key" "rsa-4096-cert-manager" {
  algorithm = "RSA"
  rsa_bits  = 4096
  depends_on = [
    helm_release.cert_manager,
  ]
}

# Request certificate for cert-manager subCA
resource "tls_cert_request" "csr_cert_manager" {
  private_key_pem = tls_private_key.rsa-4096-cert-manager.private_key_pem

  subject {
    common_name         = "cert-manager-ca"
    organization        = local.organization
    organizational_unit = local.organizational_unit
    country             = local.country
    province            = local.province
    locality            = local.locality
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

# Create a Kubernetes secret to store the cert-manager CA certificate and private key
resource "kubernetes_secret_v1" "cert_manager_ca_secret" {
  metadata {
    name      = "ca-secret"
    namespace = "cert-manager"
  }
  data = {
    "tls.crt" = tls_locally_signed_cert.cert_manager_ca_cert.cert_pem
    "tls.key" = tls_private_key.rsa-4096-cert-manager.private_key_pem
  }
  type = "Opaque"
}

# Create a cert-manager Cluster Issuer using the CA secret
resource "kubectl_manifest" "cert_manager_cluster_issuer" {
  yaml_body = <<YAML
apiVersion: cert-manager.io/v1
kind: ClusterIssuer
metadata:
  name: ca-issuer
  namespace: cert-manager
spec:
  ca:
    secretName: ${kubernetes_secret_v1.cert_manager_ca_secret.metadata[0].name}
YAML
  depends_on = [
    helm_release.cert_manager,
    kubernetes_secret_v1.cert_manager_ca_secret
  ]
}