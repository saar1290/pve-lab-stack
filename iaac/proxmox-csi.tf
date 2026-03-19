# Configure Proxmox Ceph CSI driver access
resource "proxmox_virtual_environment_role" "csi" {
  role_id = "Kubernetes-CSI"

  privileges = [
    "VM.Audit",
    "VM.Config.Disk",
    "Datastore.Allocate",
    "Datastore.AllocateSpace",
    "Datastore.Audit",
  ]

  depends_on = [  
    proxmox_virtual_environment_certificate.proxmox_cert
  ]
}

resource "proxmox_virtual_environment_user" "kubernetes" {
  acl {
    path      = "/"
    propagate = true
    role_id   = proxmox_virtual_environment_role.csi.role_id
  }

  comment = "Kubernetes"
  user_id = "kubernetes-csi@pve"
}

resource "proxmox_virtual_environment_user_token" "csi" {
  comment    = "Kubernetes CSI"
  token_name = "csi"
  user_id    = proxmox_virtual_environment_user.kubernetes.user_id
}

resource "proxmox_virtual_environment_acl" "csi" {
  token_id = proxmox_virtual_environment_user_token.csi.id
  role_id  = proxmox_virtual_environment_role.csi.role_id

  path      = "/"
  propagate = true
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
    proxmox_virtual_environment_vm.rke2_node,
    null_resource.kubeconfig_update,
    null_resource.rke2_kubeconfig,
    null_resource.rke2_cluster_health_check,
    proxmox_virtual_environment_user_token.csi,
    proxmox_virtual_environment_acl.csi,
    proxmox_virtual_environment_user.kubernetes,
    proxmox_virtual_environment_role.csi,
    helm_release.cert_manager
  ]
}

# Deploy Proxmox CSI driver using Helm
resource "helm_release" "proxmox_csi" {
  chart            = "proxmox-csi-plugin"
  name             = "proxmox-csi"
  namespace        = "proxmox-csi"
  repository       = "oci://ghcr.io/sergelogvinov/charts"
  values = [
    file("${path.module}/proxmox-csi/values.yaml")
  ]
  set = [
    {
      name  = "config.clusters[0].token_secret"
      value = proxmox_virtual_environment_user_token.csi.value
    },
    {
      name  = "config.clusters[0].token_id"
      value = proxmox_virtual_environment_user_token.csi.id
    },
    {
      name  = "config.clusters[0].url"
      value = format("https://%s:8006/api2/json", var.proxmox_host)
    },
    {
      name  = "config.clusters[0].region"
      value = var.region
    },
    {
      name  = "storageClass[0].storage"
      value = var.k8s_datastore
    },

  ]

  depends_on = [
    kubectl_manifest.proxmox_csi_namespace
  ]
}
