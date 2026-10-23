apiVersion: v1
kind: Secret
metadata:
  name: ca-key-pair
  namespace: cert-manager
type: Opaque
data:
  tls.crt: ${tls_crt}
  tls.key: ${tls_key}
