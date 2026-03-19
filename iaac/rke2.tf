# Proxmox VE VM resource for RKE2 node
resource "proxmox_virtual_environment_vm" "rke2_node" {
  count       = length(var.rke2_node_names)
  name        = var.rke2_node_names[count.index]
  description = "Managed by Terraform"
  tags        = ["terraform", "ubuntu", "rke2"]
  node_name   = var.pve_nodes[count.index] # specify the node for VM creation, can be changed to other nodes in the cluster if needed

  # if agent is not enabled, the VM may not be able to shutdown properly, and may need to be forced off
  stop_on_destroy = true

  boot_order = [
    "scsi0"
  ]

  agent {
    enabled = true
  }

  startup {
    order      = "2"
    up_delay   = "30"
    down_delay = "30"
  }

  cpu {
    cores = 4
    type  = "host"
  }

  memory {
    dedicated = 12288
  }

  network_device {
    enabled = true
    model   = "virtio"
    queues  = 4
  }

  disk {
    datastore_id = var.vm_datastore
    import_from  = proxmox_virtual_environment_download_file.ubuntu_qcow2_img.id
    interface    = "scsi0"
    ssd          = true
    size         = 100
  }

  machine = "q35"
  bios    = "ovmf"

  efi_disk {
    datastore_id      = var.vm_datastore
    type              = "4m"
    pre_enrolled_keys = true
  }

  initialization {
    interface = "scsi1"

    ip_config {
      ipv4 {
        address = "${var.rke2_node_ips[count.index]}/24"
        gateway = var.default_gateway
      }
    }

    datastore_id      = var.vm_datastore
    user_data_file_id = proxmox_virtual_environment_file.rke2_node_cloud_init_userdata[count.index].id
  }

  depends_on = [
    proxmox_virtual_environment_vm.harbor_vm,
    null_resource.harbor_daemon_setup,
    null_resource.set_harbor_admin_password,
    null_resource.harbor_health_check,
    harbor_project.project,
    harbor_project.proxy_project,
    harbor_registry.docker_proxy
  ]
}

# Cloud-init user data file for RKE2 node provisioning
resource "proxmox_virtual_environment_file" "rke2_node_cloud_init_userdata" {
  count        = length(var.rke2_node_names)
  content_type = "snippets"
  datastore_id = var.cloud_init_datastore
  node_name    = var.pve_nodes[count.index] # specify the node for file download, can be changed to other nodes in the cluster if needed

  source_raw {
    data = <<-EOF
    #cloud-config
    users:
      - default
      - name: rke2
        groups: sudo
        shell: /bin/bash
        sudo: ALL=(ALL) NOPASSWD:ALL
        ssh_authorized_keys:
          - ${trimspace(tls_private_key.rke2_node_ssh_key.public_key_openssh)}
    hostname: ${var.rke2_node_names[count.index]}.${var.domain}
    timezone: "Asia/Jerusalem"
    package_update: true
    package_upgrade: true
    packages:
      - qemu-guest-agent
      - nfs-common
      - open-iscsi
      - ceph-common
      - curl
      - apt-transport-https
      - ca-certificates
      - gnupg
      - lsb-release
      - dos2unix
    write_files:
      - path: /etc/rancher/rke2/config.yaml
        permissions: '0644'
        content: |
          ${count.index == 0 ? "cluster-init: true" : format("server: https://%s:9345", var.rke2_vip)}
          token: ${random_password.rke2_token.result}
          tls-san:
            - ${var.rke2_vip}
            - ${var.rke2_node_names[count.index]}.${var.domain}
          write-kubeconfig-mode: "0644"
          node-label:
            - "topology.kubernetes.io/region=${var.region}"
            - "topology.kubernetes.io/zone=${var.pve_nodes[count.index]}"
      - path: ${count.index == 0 ? "/var/lib/rancher/rke2/agent/pod-manifests/kube-vip.yaml" : "/etc/kube-vip-static-pod.yaml"}
        permissions: '0644'
        content: |
          apiVersion: v1
          kind: Pod
          metadata:
            name: kube-vip
            namespace: kube-system
          spec:
            containers:
            - name: kube-vip
              image: ghcr.io/kube-vip/kube-vip:${var.kube_vip_version}
              args:
              - manager
              env:
              - name: vip_arp
                value: "true"
              - name: vip_leaderelection
                value: "true"
              - name: port
                value: "6443"
              - name: address
                value: ${var.rke2_vip}
              - name: vip_interface
                value: eth0
              - name: vip_cidr
                value: "32"
              - name: cp_enable
                value: "true"
              - name: cp_namespace
                value: kube-system
              - name: vip_ddns
                value: "false"
              - name: svc_enable
                value: "false"
              # Lease tuning: longer durations prevent rate-limiter context deadline exceeded
              # under API server load during multi-node bootstrap.
              - name: vip_leaseduration
                value: "30"
              - name: vip_renewdeadline
                value: "20"
              - name: vip_retryperiod
                value: "3"
              securityContext:
                capabilities:
                  add:
                  - NET_ADMIN
                  - NET_RAW
                  - SYS_TIME
              volumeMounts:
              - mountPath: /etc/kubernetes/admin.conf
                name: kubeconfig
            hostAliases:
            - ip: "127.0.0.1"
              hostnames:
              - "kubernetes"
            hostNetwork: true
            volumes:
            - hostPath:
                path: /etc/rancher/rke2/rke2.yaml
              name: kubeconfig
      - path: /etc/kube-vip-rbac.yaml
        permissions: '0644'
        content: |
          apiVersion: rbac.authorization.k8s.io/v1
          kind: ClusterRole
          metadata:
            name: system:kube-vip-role
          rules:
            - apiGroups: ["coordination.k8s.io"]
              resources: ["leases"]
              verbs: ["get", "create", "update", "list", "watch"]
            - apiGroups: [""]
              resources: ["services", "services/status", "nodes", "endpoints"]
              verbs: ["get", "list", "watch", "update", "patch"]
          ---
          apiVersion: rbac.authorization.k8s.io/v1
          kind: ClusterRoleBinding
          metadata:
            name: system:kube-vip-binding
          roleRef:
            apiGroup: rbac.authorization.k8s.io
            kind: ClusterRole
            name: system:kube-vip-role
          subjects:
            - kind: ServiceAccount
              name: default
              namespace: kube-system
    runcmd:
      - systemctl enable qemu-guest-agent
      - systemctl start qemu-guest-agent
      - curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.29/deb/Release.key | gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
      - echo 'deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.29/deb/ /' | tee /etc/apt/sources.list.d/kubernetes.list
      - apt-get update
      - apt-get install -y kubectl
      - curl -sfL https://get.rke2.io | sh -
      - mkdir -p /var/lib/rancher/rke2/agent/kubelet/plugins_registry
      - systemctl enable rke2-server
      - systemctl start rke2-server
      - |
        until /var/lib/rancher/rke2/bin/kubectl --kubeconfig /etc/rancher/rke2/rke2.yaml get nodes 2>/dev/null; do sleep 5; done
        if [ "${count.index}" = "0" ]; then
          /var/lib/rancher/rke2/bin/kubectl --kubeconfig /etc/rancher/rke2/rke2.yaml apply -f /etc/kube-vip-rbac.yaml
        else
          mkdir -p /var/lib/rancher/rke2/agent/pod-manifests
          cp /etc/kube-vip-static-pod.yaml /var/lib/rancher/rke2/agent/pod-manifests/kube-vip.yaml
        fi
    EOF

    file_name = "rke2-node-${count.index + 1}-cloud-init.yaml"
  }

  depends_on = [
    proxmox_virtual_environment_download_file.ubuntu_qcow2_img,
    proxmox_virtual_environment_vm.harbor_vm,
    null_resource.harbor_daemon_setup,
    harbor_project.project,
    harbor_project.proxy_project
  ]
}

# Generate SSH key pair for RKE2 node access
resource "tls_private_key" "rke2_node_ssh_key" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

# Write the private key to a file for use in provisioning and later access
resource "local_file" "rke2_node_ssh_key" {
  content  = tls_private_key.rke2_node_ssh_key.private_key_pem
  filename = "${local.ssh_keys_dir}/rke2_node_ssh_key.pem"
}

# Generate cluster join token for RKE2 nodes
resource "random_password" "rke2_token" {
  length  = 32
  special = false
}

# Waiting for the RKE2 server to be ready then fetch the kubeconfig file from the first node to the local machine, this is needed for later provisioning steps that require access to the cluster, such as deploying kube-vip and other cluster components, and also for user access to the cluster after provisioning
resource "null_resource" "rke2_kubeconfig" {
  provisioner "local-exec" {
    interpreter = ["PowerShell", "-Command"]
    command     = "sleep 120; scp -o StrictHostKeyChecking=no -i ${local.ssh_keys_dir}/rke2_node_ssh_key.pem rke2@${var.rke2_node_ips[0]}:/etc/rancher/rke2/rke2.yaml ${pathexpand("~/.kube/config")}"
  }
  depends_on = [proxmox_virtual_environment_vm.rke2_node]
}

# Replace the cluster API server address in the kubeconfig file with the VIP for HA access
resource "null_resource" "kubeconfig_update" {
  provisioner "local-exec" {
    interpreter = ["PowerShell", "-Command"]
    command     = "(Get-Content ${pathexpand("~/.kube/config")}) -replace 'server: https://.*:6443', 'server: https://${var.rke2_vip}:6443' | Set-Content ${pathexpand("~/.kube/config.yaml")}"
  }
  depends_on = [null_resource.rke2_kubeconfig]
}

# Apply topology labels to already-running nodes (cloud-init node-label only applies at first join).
# Zone = the Proxmox node the VM runs on; region = cluster-wide label for the CSI driver.
resource "null_resource" "rke2_topology_labels" {
  count = length(var.rke2_node_names)
  provisioner "local-exec" {
    interpreter = ["PowerShell", "-Command"]
    command     = "kubectl label node ${var.rke2_node_names[count.index]} topology.kubernetes.io/region=${var.region} topology.kubernetes.io/zone=${var.pve_nodes[count.index]} --overwrite"
  }
  depends_on = [
    null_resource.kubeconfig_update,
    null_resource.rke2_cluster_health_check,
  ]
}