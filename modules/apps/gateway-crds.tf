# Install Gateway API CRDs
resource "null_resource" "gateway_api_crds" {
  triggers = {
    version = "v1.2.0"
  }

  provisioner "local-exec" {
    interpreter = ["PowerShell", "-Command"]
    command     = "kubectl apply -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.2.0/standard-install.yaml"
  }
}