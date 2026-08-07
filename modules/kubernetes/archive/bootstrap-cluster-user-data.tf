# ---------------------------------------------------------------------------
# Bootstrap VM for a lightweight kind / CAPI management cluster.
# Keep this as a VM rather than an LXC so the bootstrap environment has the
# most predictable kernel, cgroup, and networking behavior.
# ---------------------------------------------------------------------------

resource "proxmox_virtual_environment_file" "kind_bootstrap_user_data" {
  content_type = "snippets"
  datastore_id = local.image_datastore
  node_name    = local.pve_bootstrap_node

  source_raw {
    file_name = "kind-bootstrap-user-data.yaml"
    data      = <<-EOF
		#cloud-config
		package_update: true
		packages:
		  - ca-certificates
		  - curl
		  - apt-transport-https
		  - dos2unix
		  - gnupg
		  - lsb-release
		  - qemu-guest-agent
		users:
		  - default
		  - name: ubuntu
		    groups: [adm, sudo, docker]
		    shell: /bin/bash
		    sudo: ALL=(ALL) NOPASSWD:ALL
		    ssh_authorized_keys:
		      - ${trimspace(tls_private_key.bootstrap_vm_ssh_key.public_key_openssh)}
		disable_root: false
		write_files:
		  - path: /usr/local/bin/install-kind-bootstrap.sh
		    permissions: '0755'
		    content: |
		      #!/usr/bin/env bash
		      set -euo pipefail

		      if systemctl is-active --quiet docker; then
		        exit 0
		      fi

		      export DEBIAN_FRONTEND=noninteractive
		      apt-get update -qq
		      install -m 0755 -d /etc/apt/keyrings
		      curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
		      chmod a+r /etc/apt/keyrings/docker.gpg
		      echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu ${var.vm_ubuntu_canonical_name} stable" > /etc/apt/sources.list.d/docker.list
		      apt-get update -qq
		      apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
		      systemctl enable --now docker

		      KIND_VERSION="${var.kind_version}"
		      CLUSTERCTL_VERSION="${var.clusterctl_version}"
			  HELM_VERSION="${var.helm_version}"
		      curl -Lo /usr/local/bin/kind "https://kind.sigs.k8s.io/dl/$${KIND_VERSION}/kind-linux-amd64"
		      chmod +x /usr/local/bin/kind
		      curl -Lo /usr/local/bin/kubectl "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
		      chmod +x /usr/local/bin/kubectl
		      curl -Lo /usr/local/bin/clusterctl "https://github.com/kubernetes-sigs/cluster-api/releases/download/$${CLUSTERCTL_VERSION}/clusterctl-linux-amd64"
		      chmod +x /usr/local/bin/clusterctl
			  curl -fsSL -o /tmp/helm.tar.gz "https://get.helm.sh/helm-$${HELM_VERSION}-linux-amd64.tar.gz"
			  tar -C /tmp -xzf /tmp/helm.tar.gz
			  install -m 0755 /tmp/linux-amd64/helm /usr/local/bin/helm
			  rm -rf /tmp/linux-amd64 /tmp/helm.tar.gz

		      export CLUSTER_TOPOLOGY=true
		      printf '%s\n' \
		        'kind: Cluster' \
		        'apiVersion: kind.x-k8s.io/v1alpha4' \
		        'name: bootstrap' \
		        'nodes:' \
		        '  - role: control-plane' \
		        > /root/kind-bootstrap.yaml

		      kind create cluster --config /root/kind-bootstrap.yaml
		      clusterctl version
		      mkdir -p /home/ubuntu/.kube
		      kind get kubeconfig --name bootstrap > /home/ubuntu/.kube/config
		      chown -R ubuntu:ubuntu /home/ubuntu/.kube
		runcmd:
		  - [systemctl, enable, --now, qemu-guest-agent]
		  - [bash, /usr/local/bin/install-kind-bootstrap.sh]
		EOF
  }
}