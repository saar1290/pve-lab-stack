output "harbor_lxc_admin_username" {
  value = module.infra.harbor_lxc_admin_username
}

output "harbor_admin" {
  value = module.infra.harbor_admin
}

output "harbor_admin_password" {
  value = nonsensitive(module.infra.harbor_admin_password)
}

output "harbor_url" {
  value = module.infra.harbor_url
}

output "harbor_lxc_ip" {
  value = module.infra.harbor_lxc_ip
}

output "harbor_hostname" {
  value = module.infra.harbor_hostname
}

output "domain" {
  value = module.infra.domain
}
