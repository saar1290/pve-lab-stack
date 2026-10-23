data "terraform_remote_state" "talos_cluster" {
  backend = "local"
  config = {
    path = "../../../kubernetes/talos-cluster/terraform.tfstate"
  }
}

data "terraform_remote_state" "infra" {
  backend = "local"
  config = {
    path = "../../../infrastructure/terraform.tfstate"
  }
}