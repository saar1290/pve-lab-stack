data "terraform_remote_state" "talos_cluster" {
  backend = "local"
  config = {
    path = "${path.root}/../talos-cluster/terraform.tfstate"
  }
}

data "terraform_remote_state" "infra" {
  backend = "local"
  config = {
    path = "${path.root}/../../infrastructure/terraform.tfstate"
  }
}