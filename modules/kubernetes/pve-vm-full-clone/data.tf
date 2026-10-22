data "terraform_remote_state" "infra" {
  backend = "local"

  config = {
    path = "${path.root}/../../../infrastructure/terraform.tfstate"
  }
}