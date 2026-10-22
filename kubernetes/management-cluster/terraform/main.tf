module "management_cluster_cloned_vm" {
  source         = "../../../modules/kubernetes/pve-vm-full-clone"
  name           = "kind-management-cluster"
  description    = "Kind management cluster VM for CAPMOX lab environment"
  template_vm_id = 102
}