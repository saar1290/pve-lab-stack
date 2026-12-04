# Cluster API templates are immutable. Each one is rendered on its own and named
# after a hash of its content: a change produces a new name, and CAPI rolls the
# machines onto the new template instead of the webhook rejecting the edit.
locals {
  cp_machine_spec = templatefile("${path.module}/cp-machine-spec.yaml.tpl", {
    pve_source_node = local.pve_source_node
    cp_vmtmpl_id    = var.cp_vmtmpl_id
    cp_datastore    = var.cp_datastore
    cp_cores        = var.cp_cores
    cp_memory       = var.cp_memory
    cp_disk_size    = var.cp_disk_size
  })

  worker_machine_spec = templatefile("${path.module}/worker-machine-spec.yaml.tpl", {
    pve_source_node  = local.pve_source_node
    worker_vmtmpl_id = var.worker_vmtmpl_id
    worker_cores     = var.worker_cores
    worker_memory    = var.worker_memory
    worker_disk_size = var.worker_disk_size
  })

  worker_config_spec = templatefile("${path.module}/worker-config-spec.yaml.tpl", {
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

resource "local_file" "cluster_bundle" {
  content = templatefile("${path.module}/cluster-bundle.yaml.tpl", {
    cluster_name             = var.cluster_name
    gateway                  = local.gateway
    dns_servers              = var.dns_servers
    pve_nodes                = local.pve_nodes
    api_server_address       = var.api_server_address
    harbor_hostname          = local.harbor_hostname
    kubernetes_version       = var.kubernetes_version
    talos_version            = var.talos_version
    vip_range                = var.vip_range
    vip_prefix               = var.vip_prefix
    ca_certificate           = local.ca_certificate
    cp_replicas              = var.cp_replicas
    worker_replicas          = var.worker_replicas
    region                   = local.region
    cp_machine_spec          = local.cp_machine_spec
    worker_machine_spec      = local.worker_machine_spec
    worker_config_spec       = local.worker_config_spec
    cp_machine_tmpl_name     = local.cp_machine_tmpl_name
    worker_machine_tmpl_name = local.worker_machine_tmpl_name
    worker_config_tmpl_name  = local.worker_config_tmpl_name
  })
  filename = "${path.root}/../../kubernetes/gitops/talos-lab/cluster-bundle.yaml"
}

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
    local_file.cluster_bundle,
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
    local_file.cluster_bundle,
    terraform_data.encrypted_talos_lab_secrets,
    kubernetes_manifest.talos_argocd_project
  ]
}