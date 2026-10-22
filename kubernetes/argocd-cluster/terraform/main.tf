module "argocd_cluster_cloned_vm" {
  source         = "../../../modules/kubernetes/pve-vm-full-clone"
  name           = "kind-argocd-cluster"
  description    = "Kind ArgoCD cluster VM for CAPMOX lab environment"
  template_vm_id = 104
}