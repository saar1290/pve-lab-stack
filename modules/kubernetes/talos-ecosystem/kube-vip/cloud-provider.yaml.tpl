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
          image: "${harbor_hostname}/ghcr-proxy/kube-vip/kube-vip-cloud-provider:${kube_vip_cloud_provider_version}"
          imagePullPolicy: Always
          command:
            - /kube-vip-cloud-provider
            - --leader-elect-resource-name=kube-vip-cloud-provider
      tolerations:
        - effect: NoSchedule
          operator: Exists
      nodeSelector:
        node-role.kubernetes.io/control-plane: ""