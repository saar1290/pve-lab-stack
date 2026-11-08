apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: global-gateway
  namespace: kube-system
  annotations:
    cert-manager.io/cluster-issuer: ca-issuer
spec:
  gatewayClassName: nginx
  infrastructure:
    annotations:
      metallb.io/loadBalancerIPs: "${ingress_ip}"
  listeners:
  - name: https
    hostname: "*.${domain}"
    protocol: HTTPS
    port: 443
    tls:
      mode: Terminate
      certificateRefs:
      - name: global-tls-cert
        group: ''
        kind: Secret
    allowedRoutes:
      namespaces:
        from: All