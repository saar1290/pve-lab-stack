resource "harbor_registry" "docker_proxy" {
  for_each      = { for repo in var.remote_repositories : repo.project_name => repo }
  provider_name = each.value.provider
  name          = each.value.project_name
  endpoint_url  = each.value.endpoint

  depends_on = [terraform_data.set_harbor_admin_password]
}