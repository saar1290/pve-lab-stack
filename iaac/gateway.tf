# Install Gateway API CRDs
resource "null_resource" "gateway_api_crds" {
  provisioner "local-exec" {
    interpreter = ["PowerShell", "-Command"]
    command     = "kubectl apply -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.0.0/standard-install.yaml"
  }

  depends_on = [
    null_resource.rke2_kubeconfig,
    null_resource.kubeconfig_update,
    null_resource.rke2_cluster_health_check
  ]
}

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

resource "kubectl_manifest" "kube_vip_ip_pool" {
  yaml_body  = <<YAML
apiVersion: v1
kind: ConfigMap
metadata:
  name: kubevip
  namespace: kube-system
data:
  range-global: "${var.lb_ip_range}"
YAML
  depends_on = [null_resource.gateway_api_crds]
}

resource "kubectl_manifest" "kube_vip_cloud_controller_deployment" {
  yaml_body = <<YAML
apiVersion: apps/v1
kind: Deployment
metadata:
  name: kube-vip-cloud-provider
  namespace: kube-system
  labels:
    app: kube-vip-cloud-provider
spec:
  replicas: 1
  selector:
    matchLabels:
      app: kube-vip-cloud-provider
  strategy:
    type: RollingUpdate
  template:
    metadata:
      labels:
        app: kube-vip-cloud-provider
    spec:
      serviceAccountName: kube-vip-cloud-controller
      containers:
        - name: kube-vip-cloud-provider
          image: ghcr.io/kube-vip/kube-vip-cloud-provider:${var.kube_vip_cloud_provider_version}
          imagePullPolicy: Always
          command:
            - /kube-vip-cloud-provider
            - --leader-elect-resource-name=kube-vip-cloud-provider
      tolerations:
        - effect: NoSchedule
          key: node-role.kubernetes.io/control-plane
          operator: Exists
YAML
  depends_on = [
    kubectl_manifest.kube_vip_cloud_controller_sa,
    kubectl_manifest.kube_vip_cloud_controller_role,
    kubectl_manifest.kube_vip_cloud_controller_rb,
    kubectl_manifest.kube_vip_ip_pool,
  ]
}

# kube-vip DaemonSet — acts as the kube-vip.io/kube-vip Gateway API controller.
# The static pod only manages control-plane VIP + existing LB services.
# This DaemonSet watches Gateway objects and creates the backing LoadBalancer Service,
# which the cloud provider then assigns an IP to from the lb_ip_range pool.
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

resource "kubectl_manifest" "kube_vip_ds" {
  yaml_body = <<YAML
apiVersion: apps/v1
kind: DaemonSet
metadata:
  name: kube-vip-lb
  namespace: kube-system
  labels:
    app: kube-vip-lb
spec:
  selector:
    matchLabels:
      app: kube-vip-lb
  template:
    metadata:
      labels:
        app: kube-vip-lb
    spec:
      serviceAccountName: kube-vip
      hostNetwork: true
      containers:
        - name: kube-vip-lb
          image: ghcr.io/kube-vip/kube-vip:${var.kube_vip_version}
          args:
            - manager
          env:
            - name: vip_arp
              value: "true"
            - name: vip_interface
              value: "eth0"
            - name: svc_enable
              value: "true"
            - name: svc_election
              value: "true"
            - name: enable_gateway
              value: "true"
          securityContext:
            capabilities:
              add:
                - NET_ADMIN
                - NET_RAW
      tolerations:
        - effect: NoSchedule
          key: node-role.kubernetes.io/control-plane
          operator: Exists
        - effect: NoSchedule
          key: node-role.kubernetes.io/master
          operator: Exists
YAML
  depends_on = [
    kubectl_manifest.kube_vip_ds_sa,
    kubectl_manifest.kube_vip_ds_cr,
    kubectl_manifest.kube_vip_ds_crb,
    kubectl_manifest.kube_vip_ip_pool,
    kubectl_manifest.kube_vip_cloud_controller_deployment,
  ]
}

resource "null_resource" "wait_kube_vip_ds" {
  provisioner "local-exec" {
    interpreter = ["PowerShell", "-Command"]
    command     = "kubectl rollout status daemonset/kube-vip-lb -n kube-system --timeout=120s"
  }
  depends_on = [kubectl_manifest.kube_vip_ds]
}

# Register kube-vip GatewayClass
resource "kubectl_manifest" "kube_vip_gateway_class" {
  yaml_body  = <<YAML
apiVersion: gateway.networking.k8s.io/v1
kind: GatewayClass
metadata:
  name: kube-vip
spec:
  controllerName: kube-vip.io/kube-vip
YAML
  depends_on = [null_resource.wait_kube_vip_ds]
}

# Explicit LoadBalancer Service that the cloud controller assigns an IP to.
# kube-vip DaemonSet programs the ARP for that IP; the Gateway status is then updated.
resource "kubectl_manifest" "global_gateway_svc" {
  yaml_body  = <<YAML
apiVersion: v1
kind: Service
metadata:
  name: global-gateway
  namespace: kube-system
  labels:
    app: global-gateway
spec:
  type: LoadBalancer
  ports:
    - name: https
      port: 443
      protocol: TCP
      targetPort: 443
  selector:
    app: kube-vip-lb
YAML
  depends_on = [null_resource.wait_kube_vip_ds]
}

# Provisioning Gateway
resource "kubectl_manifest" "global_gateway" {
  yaml_body = <<YAML
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: global-gateway
  namespace: kube-system
  annotations:
    cert-manager.io/cluster-issuer: ca-issuer
spec:
  gatewayClassName: kube-vip
  addresses:
  - type: IPAddress
    value: "${var.ingress_ip}"
  listeners:
  - name: https
    hostname: "*.${var.domain}"
    protocol: HTTPS
    port: 443
    tls:
      mode: Terminate
      certificateRefs:
      - name: global-tls-cert
        kind: Secret
    allowedRoutes:
      namespaces:
        from: All
YAML
  depends_on = [
    kubectl_manifest.kube_vip_gateway_class,
    kubectl_manifest.global_gateway_svc,
  ]
}