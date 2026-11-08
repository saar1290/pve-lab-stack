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

resource "local_file" "proxmox_csi_values" {
  content = templatefile("${path.module}/proxmox-csi/values.yaml.tpl", {
    proxmox_host  = local.proxmox_host
    k8s_datastore = local.k8s_datastore
    region        = local.region
  })
  filename = "${path.root}/../../kubernetes/gitops/ecosystem/proxmox-csi/values.yaml"
}

resource "local_file" "proxmox_csi_lab_ca" {
  content = templatefile("${path.module}/proxmox-csi/lab-ca.yaml.tpl", {
    lab_ca = base64encode(file("${local.ssl_certs_dir}/ca.crt"))
  })
  filename = "${path.root}/../../kubernetes/gitops/ecosystem/proxmox-csi/lab-ca.yaml"
}

# kubectl_manifest (not kubernetes_manifest): the token is unknown at plan time and the
# Application CRD may not exist yet, both of which kubernetes_manifest rejects.
resource "kubectl_manifest" "proxmox_csi_argocd_application" {
  provider         = kubectl.argocd
  sensitive_fields = ["spec.sources"]
  yaml_body        = <<-YAML
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: proxmox-csi
  namespace: argocd
  annotations:
    argocd.argoproj.io/sync-wave: "2"
spec:
  project: ecosystem
  sources:
    - repoURL: "ghcr.io/sergelogvinov/charts"
      chart: proxmox-csi-plugin
      targetRevision: ${var.proxmox_csi_version}
      helm:
        valueFiles:
        - "$values/kubernetes/gitops/ecosystem/proxmox-csi/values.yaml"
        parameters:
        - name: config.clusters[0].token_secret
          value: "${split("=", proxmox_user_token.csi.value)[1]}"
        - name: config.clusters[0].token_id
          value: "${proxmox_user_token.csi.id}"
    - repoURL: "https://github.com/${local.github_username}/pve-lab-stack"
      targetRevision: HEAD
      ref: values
    - repoURL: "https://github.com/${local.github_username}/pve-lab-stack"
      path: "kubernetes/gitops/ecosystem/proxmox-csi"
      targetRevision: HEAD
  destination:
    name: "${local.talos_cluster}"
    namespace: "proxmox-csi"
  syncPolicy:
    managedNamespaceMetadata:
      labels:
        pod-security.kubernetes.io/enforce: privileged
    automated:
      prune: true
      selfHeal: true
    syncOptions:
      - CreateNamespace=true
YAML

  depends_on = [
    proxmox_user_token.csi,
    proxmox_acl.csi,
    proxmox_virtual_environment_user.kubernetes_csi,
    proxmox_virtual_environment_role.csi,
    local_file.proxmox_csi_values,
    local_file.proxmox_csi_lab_ca,
  ]
}