apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: global-gateway
  namespace: kube-system
  annotations:
    cert-manager.io/cluster-issuer: ca-issuer
spec:
  gatewayClassName: nginx
  # NGF v2.8 has no nginx.service.annotations Helm value; infrastructure annotations
  # are propagated to the generated data-plane Service, where kube-vip reads the IP.
  infrastructure:
    annotations:
      kube-vip.io/loadbalancerIPs: "${ingress_ip}"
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