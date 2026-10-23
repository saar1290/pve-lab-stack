apiVersion: v1
kind: Secret
metadata:
  name: lab-ca
  namespace: proxmox-csi
type: Opaque
data:
  ca.crt: ${lab_ca}