config:
  clusters:
  - insecure: false
    url: https://${proxmox_host}:8006/api2/json
    region: ${region}
    storage: ${k8s_datastore}

storageClass:
  - name: proxmox-csi
    reclaimPolicy: Delete
    fstype: ext4
    ssd: true
    cache: none          # Ceph RBD: bypass host page cache for consistent writes
    mountOptions:
      - discard          # enables thin-provisioning reclaim on RBD volumes
    annotations:
      storageclass.kubernetes.io/is-default-class: "true"

node:
  # Talos uses a non-standard kubelet directory
  kubeletDir: /var/lib/kubelet

# Mount lab CA at /etc/ssl/certs/ca-certificates.crt.
# /etc/ssl/certs/ doesn't exist in the distroless image so subPath fails.
# Mounting the secret as a directory at /etc/ssl/ lets the runtime create the
# mountpoint, and items.path places the file at certs/ca-certificates.crt.
extraVolumes:
  - name: lab-ca
    secret:
      secretName: lab-ca
      items:
        - key: ca.crt
          path: certs/ca-certificates.crt

extraVolumeMounts:
  - name: lab-ca
    mountPath: /etc/ssl
    readOnly: true
