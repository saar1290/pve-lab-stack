resource "harbor_registry" "docker_proxy" {
  for_each      = { for repo in var.remote_repositories : repo.provider => repo }
  provider_name = each.value.provider
  name          = "${each.value.provider}-proxy"
  endpoint_url  = each.value.endpoint

  depends_on = [null_resource.set_harbor_admin_password]
}