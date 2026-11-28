apiVersion: v1
kind: Secret
metadata:
  name: ca-key-pair
  namespace: cert-manager
type: Opaque
data:
  tls.crt: "${tls_crt}"
  tls.key: "<path:../../secrets/cert-manager.enc.yaml#tls_key>"
