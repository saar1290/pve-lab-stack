# Configure Proxmox Ceph CSI driver access
resource "proxmox_virtual_environment_role" "csi" {
  role_id = "Kubernetes-CSI"

  privileges = [
    "VM.Audit",
    "VM.Config.Disk",
    "Datastore.Allocate",
    "Datastore.AllocateSpace",
    "Datastore.Audit",
    "Sys.Audit",
  ]
}

resource "proxmox_virtual_environment_user" "kubernetes_csi" {
  user_id = "kubernetes-csi@pve"
  comment = "Service account for Proxmox CSI (on Talos)"
}

resource "proxmox_acl" "csi" {
  path      = "/"
  propagate = true
  role_id   = proxmox_virtual_environment_role.csi.role_id
  user_id   = proxmox_virtual_environment_user.kubernetes_csi.user_id
}

resource "proxmox_user_token" "csi" {
  user_id = proxmox_virtual_environment_user.kubernetes_csi.user_id

  token_name            = "csi"
  comment               = "Service account for Proxmox CSI (on Talos)"
  privileges_separation = false
}

# Label the Proxmox CSI namespce with pod security policies to allow the driver to run with the required permissions
resource "kubectl_manifest" "proxmox_csi_namespace" {
  yaml_body = <<YAML
apiVersion: v1
kind: Namespace
metadata:
  name: proxmox-csi
  labels:
    pod-security.kubernetes.io/enforce: privileged
YAML

  depends_on = [
    proxmox_user_token.csi,
    proxmox_acl.csi,
    proxmox_virtual_environment_user.kubernetes_csi,
    proxmox_virtual_environment_role.csi,
    helm_release.cert_manager
  ]
}

# Secret holding the lab CA certificate for proxmox-csi to verify the Proxmox API TLS cert
resource "kubectl_manifest" "proxmox_csi_ca_secret" {
  yaml_body = <<-YAML
    apiVersion: v1
    kind: Secret
    metadata:
      name: lab-ca
      namespace: proxmox-csi
    type: Opaque
    data:
      ca.crt: ${base64encode(trimspace(local.ca_cert_pem))}
  YAML

  depends_on = [kubectl_manifest.proxmox_csi_namespace]
}

# Deploy Proxmox CSI driver using Helm
resource "helm_release" "proxmox_csi" {
  chart      = "proxmox-csi-plugin"
  version    = var.proxmox_csi_version
  name       = "proxmox-csi"
  namespace  = "proxmox-csi"
  repository = "oci://${local.harbor_hostname}/ghcr-proxy/sergelogvinov/charts"
  values = [
    file("${path.module}/proxmox-csi/values.yaml")
  ]
  set = [
    {
      name  = "config.clusters[0].token_secret"
      value = split("=", proxmox_user_token.csi.value)[1]
    },
    {
      name  = "config.clusters[0].token_id"
      value = proxmox_user_token.csi.id
    },
    {
      name  = "config.clusters[0].url"
      value = format("https://%s:8006/api2/json", local.proxmox_host)
    },
    {
      name  = "config.clusters[0].region"
      value = local.region
    },
    {
      name  = "storageClass[0].storage"
      value = local.k8s_datastore
    }
  ]

  depends_on = [
    kubectl_manifest.proxmox_csi_namespace,
    kubectl_manifest.proxmox_csi_ca_secret,
  ]
}
