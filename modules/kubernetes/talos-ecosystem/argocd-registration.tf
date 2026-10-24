resource "kubernetes_service_account_v1" "argocd_manager" {
  provider = kubernetes.talos
  metadata {
    name      = "argocd-manager"
    namespace = "kube-system"
  }
  automount_service_account_token = true
}

resource "kubernetes_secret_v1" "argocd_manager" {
  provider = kubernetes.talos
  metadata {
    name      = "argocd-manager"
    namespace = "kube-system"
    annotations = {
      "kubernetes.io/service-account.name" = kubernetes_service_account_v1.argocd_manager.metadata.0.name
    }
  }

  type                           = "kubernetes.io/service-account-token"
  wait_for_service_account_token = true
}

resource "kubernetes_cluster_role_v1" "argocd_manager" {
  provider = kubernetes.talos
  metadata {
    name = "argocd-manager-role"
  }

  rule {
    api_groups = ["*"]
    resources  = ["*"]
    verbs      = ["*"]
  }

  rule {
    non_resource_urls = ["*"]
    verbs             = ["*"]
  }
}

resource "kubernetes_cluster_role_binding_v1" "argocd_manager" {
  provider = kubernetes.talos
  metadata {
    name = "argocd-manager-role-binding"
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "ClusterRole"
    name      = kubernetes_cluster_role_v1.argocd_manager.metadata.0.name
  }

  subject {
    kind      = "ServiceAccount"
    name      = kubernetes_service_account_v1.argocd_manager.metadata.0.name
    namespace = kubernetes_service_account_v1.argocd_manager.metadata.0.namespace
  }
}

data "kubernetes_secret_v1" "argocd_manager" {
  provider = kubernetes.talos
  metadata {
    name      = kubernetes_secret_v1.argocd_manager.metadata.0.name
    namespace = kubernetes_service_account_v1.argocd_manager.metadata.0.namespace
  }
}

resource "argocd_cluster" "talos" {
  server = format("https://%s:6443", local.endpoint)
  name   = local.talos_cluster

  config {
    bearer_token = data.kubernetes_secret_v1.argocd_manager.data["token"]
    tls_client_config {
      ca_data = data.kubernetes_secret_v1.argocd_manager.data["ca.crt"]
    }
  }
}
