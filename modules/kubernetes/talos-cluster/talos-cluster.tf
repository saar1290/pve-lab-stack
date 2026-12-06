# Cluster API templates are immutable. Each one is rendered on its own and named
# after a hash of its content: a change produces a new name, and CAPI rolls the
# machines onto the new template instead of the webhook rejecting the edit.
locals {
  cp_machine_spec = templatefile("${path.module}/templates/cp-machine-spec.yaml.tpl", {
    cores           = var.control_plane.cores
    memory          = var.control_plane.memory
    datastore       = var.control_plane.datastore
    disk_size       = var.control_plane.disk_size
    pve_source_node = local.pve_source_node
    cp_vmtmpl_id    = var.control_plane.vmtmpl_id
  })

  worker_machine_spec = templatefile("${path.module}/templates/worker-machine-spec.yaml.tpl", {
    cores           = var.worker.cores
    memory          = var.worker.memory
    disk_size       = var.worker.disk_size
    pve_source_node = local.pve_source_node
    vmtmpl_id       = var.worker.vmtmpl_id
  })

  worker_config_spec = templatefile("${path.module}/templates/worker-config-spec.yaml.tpl", {
    talos_version   = var.talos_version
    region          = local.region
    harbor_hostname = local.harbor_hostname
    ca_certificate  = local.ca_certificate
  })

  cp_machine_tmpl_name     = "${var.cluster_name}-cp-${substr(sha256(local.cp_machine_spec), 0, 8)}"
  worker_machine_tmpl_name = "${var.cluster_name}-worker-${substr(sha256(local.worker_machine_spec), 0, 8)}"
  # The Harbor password is filled in by Argo CD Vault Plugin at sync time, so it
  # isn't in the rendered text: hash it in too, or a new password would hit the
  # immutable template again. nonsensitive() is safe here: only 8 hex characters
  # of the hash leave Terraform, and the password can't be recovered from them.
  worker_config_tmpl_name = "${var.cluster_name}-worker-${nonsensitive(substr(sha256("${local.worker_config_spec}${local.harbor_password}"), 0, 8))}"
}

# Control plane machine template on local storage
resource "local_file" "cp_machine_template" {
  content = templatefile("${path.module}/templates/proxmox_machine_template.yaml.tpl", {
    tmpl_name    = local.cp_machine_tmpl_name
    machine_spec = local.cp_machine_spec
  })

  filename = "${path.root}/../../kubernetes/gitops/talos-lab/cp-machine-template.yaml"
}

# Talos control plane configuration file
resource "local_file" "talos_control_plane" {
  content = templatefile("${path.module}/templates/talos-control-plane.yaml.tpl", {
    cluster_name       = var.cluster_name
    tmpl_name          = local.cp_machine_tmpl_name
    talos_version      = var.talos_version
    kubernetes_version = var.kubernetes_version
    replicas           = var.control_plane.replicas
    region             = local.region
    ca_certificate     = local.ca_certificate
    harbor_hostname    = local.harbor_hostname
    api_server_address = var.api_server_address
  })

  filename = "${path.root}/../../kubernetes/gitops/talos-lab/talos-control-plane.yaml"
}

# Control plane machine health check
resource "local_file" "cp_machine_health_check" {
  content = templatefile("${path.module}/templates/cp-machine-health-check.yaml.tpl", {
    cluster_name = var.cluster_name
  })
  filename = "${path.root}/../../kubernetes/gitops/talos-lab/cp-machine-health-check.yaml"
}

# Talos cluster configuration file
resource "local_file" "cluster" {
  content = templatefile("${path.module}/templates/cluster.yaml.tpl", {
    cluster_name = var.cluster_name
  })
  filename = "${path.root}/../../kubernetes/gitops/talos-lab/cluster.yaml"
}

# Proxmox cluster configuration file
resource "local_file" "proxmox_cluster" {
  content = templatefile("${path.module}/templates/proxmox-cluster.yaml.tpl", {
    cluster_name       = var.cluster_name
    api_server_address = var.api_server_address
    vip_range          = var.vip_range
    vip_prefix         = var.vip_prefix
    gateway            = local.gateway
    dns_servers        = var.dns_servers
    pve_nodes          = local.pve_nodes
  })
  filename = "${path.root}/../../kubernetes/gitops/talos-lab/proxmox-cluster.yaml"
}

# Worker machine template on ceph storage
resource "local_file" "worker_machine_template" {
  content = templatefile("${path.module}/templates/proxmox_machine_template.yaml.tpl", {
    tmpl_name    = local.worker_machine_tmpl_name
    machine_spec = local.worker_machine_spec
  })

  filename = "${path.root}/../../kubernetes/gitops/talos-lab/worker-machine-template.yaml"
}

# Worker talos config template
resource "local_file" "worker_config_template" {
  content = templatefile("${path.module}/templates/talos-config-template.yaml.tpl", {
    config_tmpl_name = local.worker_config_tmpl_name
    config_spec      = local.worker_config_spec
  })

  filename = "${path.root}/../../kubernetes/gitops/talos-lab/worker-config-template.yaml"
}

# Worker machine deployment
resource "local_file" "worker_machine_deployment" {
  content = templatefile("${path.module}/templates/machine-deployment.yaml.tpl", {
    cluster_name             = var.cluster_name
    replicas                 = var.worker.replicas
    kubernetes_version       = var.kubernetes_version
    worker_config_tmpl_name  = local.worker_config_tmpl_name
    worker_machine_tmpl_name = local.worker_machine_tmpl_name
  })

  filename = "${path.root}/../../kubernetes/gitops/talos-lab/machine-deployment.yaml"
}

resource "local_file" "worker_machine_health_check" {
  content = templatefile("${path.module}/templates/worker-machine-health-check.yaml.tpl", {
    cluster_name = var.cluster_name
  })

  filename = "${path.root}/../../kubernetes/gitops/talos-lab/worker-machine-health-check.yaml"
}

# SOPS configuration file
resource "local_file" "sops_config" {
  content  = <<-YAML
creation_rules:
  # [\\/] matches both separators: sops sees backslash paths on Windows.
  - path_regex: kubernetes[\\/]gitops[\\/]secrets[\\/].*\.enc\.yaml$
    age: ${var.sops_age_public_key}
YAML
  filename = "${path.root}/../../.sops.yaml"
}

resource "local_sensitive_file" "talos_lab_secrets" {
  content         = "harbor_password: ${jsonencode(local.harbor_password)}\n"
  filename        = "${local.ssl_certs_dir}/talos-lab.dec.yaml"
  file_permission = "0600"
}

resource "terraform_data" "encrypted_talos_lab_secrets" {
  triggers_replace = {
    secrets_hash = sha256(local_sensitive_file.talos_lab_secrets.content)
    sops_config  = sha256(local_file.sops_config.content)
  }

  provisioner "local-exec" {
    command = "sops encrypt --filename-override ${local.secrets_enc_file} --output ${local.secrets_enc_file} ${local_sensitive_file.talos_lab_secrets.filename}"
  }

  depends_on = [
    local_file.sops_config
  ]
}

resource "kubernetes_manifest" "talos_argocd_project" {
  manifest = yamldecode(<<-YAML
apiVersion: argoproj.io/v1alpha1
kind: AppProject
metadata:
  name: talos
  namespace: argocd
spec:
  sourceRepos:
    - "https://github.com/${var.github_username}/pve-lab-stack"
  destinations:
    - namespace: 'talos-system'
      name: 'management-cluster'
  clusterResourceWhitelist:
    - group: '*'
      kind: '*'
  namespaceResourceWhitelist:
    - group: '*'
      kind: '*'
YAML
  )

  depends_on = [
    local_file.cluster,
    local_sensitive_file.talos_lab_secrets,
    terraform_data.encrypted_talos_lab_secrets
  ]
}

resource "kubernetes_manifest" "talos_argocd_application" {
  manifest = yamldecode(<<-YAML
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: talos-lab
  namespace: argocd
spec:
  project: talos
  source:
    repoURL: "https://github.com/${var.github_username}/pve-lab-stack"
    path: "kubernetes/gitops/talos-lab"
    targetRevision: HEAD
  destination:
    name: "management-cluster"
    namespace: "talos-system"
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
    syncOptions:
      - CreateNamespace=true
YAML
  )

  depends_on = [
    local_file.cluster,
    terraform_data.encrypted_talos_lab_secrets,
    kubernetes_manifest.talos_argocd_project
  ]
}