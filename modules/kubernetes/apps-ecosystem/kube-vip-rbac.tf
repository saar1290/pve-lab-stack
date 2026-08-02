# kube-vip cloud controller — manages LB IP pool and implements the kube-vip.io/kube-vip Gateway controller
resource "kubectl_manifest" "kube_vip_cloud_controller_sa" {
  yaml_body  = <<YAML
apiVersion: v1
kind: ServiceAccount
metadata:
  name: kube-vip-cloud-controller
  namespace: kube-system
YAML
  depends_on = [null_resource.gateway_api_crds]
}

resource "kubectl_manifest" "kube_vip_cloud_controller_role" {
  yaml_body  = <<YAML
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: system:kube-vip-cloud-controller-role
rules:
  - apiGroups: ["coordination.k8s.io"]
    resources: ["leases"]
    verbs: ["get", "create", "update", "list", "watch"]
  - apiGroups: [""]
    resources: ["configmaps", "endpoints", "events", "services", "services/status", "serviceaccounts", "nodes"]
    verbs: ["get", "list", "watch", "create", "update", "patch"]
  - apiGroups: ["gateway.networking.k8s.io"]
    resources: ["gateways", "gateways/status"]
    verbs: ["get", "list", "watch", "update", "patch"]
YAML
  depends_on = [kubectl_manifest.kube_vip_cloud_controller_sa]
}

resource "kubectl_manifest" "kube_vip_cloud_controller_rb" {
  yaml_body  = <<YAML
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: system:kube-vip-cloud-controller-binding
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: system:kube-vip-cloud-controller-role
subjects:
  - kind: ServiceAccount
    name: kube-vip-cloud-controller
    namespace: kube-system
YAML
  depends_on = [kubectl_manifest.kube_vip_cloud_controller_role]
}

# kube-vip DaemonSet — ARP-announces LoadBalancer Service IPs assigned by the cloud provider.
# TLS termination and HTTPRoute processing is handled by nginx-gateway-fabric.
resource "kubectl_manifest" "kube_vip_ds_sa" {
  yaml_body  = <<YAML
apiVersion: v1
kind: ServiceAccount
metadata:
  name: kube-vip
  namespace: kube-system
YAML
  depends_on = [null_resource.gateway_api_crds]
}

resource "kubectl_manifest" "kube_vip_ds_cr" {
  yaml_body  = <<YAML
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: system:kube-vip-ds-role
rules:
  - apiGroups: ["coordination.k8s.io"]
    resources: ["leases"]
    verbs: ["get", "create", "update", "list", "watch"]
  - apiGroups: [""]
    resources: ["services", "services/status", "nodes", "endpoints", "events", "configmaps"]
    verbs: ["get", "list", "watch", "create", "update", "patch"]
  - apiGroups: ["gateway.networking.k8s.io"]
    resources: ["gateways", "gateways/status", "gatewayclasses", "gatewayclasses/status"]
    verbs: ["get", "list", "watch", "update", "patch"]
  - apiGroups: ["discovery.k8s.io"]
    resources: ["endpointslices"]
    verbs: ["get", "list", "watch", "create", "update", "patch"]
YAML
  depends_on = [kubectl_manifest.kube_vip_ds_sa]
}

resource "kubectl_manifest" "kube_vip_ds_crb" {
  yaml_body  = <<YAML
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: system:kube-vip-ds-binding
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: system:kube-vip-ds-role
subjects:
  - kind: ServiceAccount
    name: kube-vip
    namespace: kube-system
YAML
  depends_on = [kubectl_manifest.kube_vip_ds_cr]
}