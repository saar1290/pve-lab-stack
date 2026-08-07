module "bootstrap_cluster" {
  source = "../../modules/kubernetes/bootstrap-cluster"

  bootstrap_cluster_template_vm_id = 103
}