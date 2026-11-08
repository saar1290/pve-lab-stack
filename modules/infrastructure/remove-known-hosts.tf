resource "terraform_data" "delete_known_hosts" {
  input = {
    ssh_path = pathexpand("~/.ssh/known_hosts")
  }

  provisioner "local-exec" {
    when        = destroy
    interpreter = ["PowerShell", "-Command"]
    command     = "if (Test-Path \"$HOME/.ssh/known_hosts\") { Remove-Item \"$HOME/.ssh/known_hosts\" -Force }"
  }

  depends_on = [
    terraform_data.join_node_2,
    terraform_data.join_node_3
  ]
}