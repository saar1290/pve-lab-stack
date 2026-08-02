# Harbor Projects and Registries
resource "harbor_project" "project" {
  for_each      = { for project in var.harbor_projects : project => project }
  name          = each.value
  force_destroy = true
  depends_on    = [null_resource.set_harbor_admin_password]
}

resource "harbor_project" "proxy_project" {
  for_each    = { for repo in var.remote_repositories : repo.project_name => repo }
  name        = each.value.project_name
  public      = true
  registry_id = tonumber(element(split("/", harbor_registry.docker_proxy[each.key].id), length(split("/", harbor_registry.docker_proxy[each.key].id)) - 1))

  depends_on = [harbor_registry.docker_proxy]
}

# Cleanup all repositories inside every Harbor project before they are destroyed.
# Must run before harbor_project resources are destroyed to avoid non-empty-project errors.
resource "null_resource" "harbor_cleanup_repos" {
  triggers = {
    harbor_hostname = var.harbor_hostname
    harbor_ip       = var.harbor_ip
    admin_password  = nonsensitive(random_password.admin_password.result)
    private_key     = nonsensitive(tls_private_key.harbor_ssh_key.private_key_pem)
  }

  connection {
    type        = "ssh"
    user        = "root"
    host        = self.triggers.harbor_ip
    private_key = self.triggers.private_key
  }

  provisioner "file" {
    source      = "${path.root}/../scripts/harbor-cleanup-repos.sh"
    destination = "/tmp/harbor-cleanup-repos.sh"
  }

  provisioner "remote-exec" {
    when = destroy
    inline = [
      "dos2unix /tmp/harbor-cleanup-repos.sh",
      "chmod +x /tmp/harbor-cleanup-repos.sh",
      "/tmp/harbor-cleanup-repos.sh ${self.triggers.harbor_hostname} ${self.triggers.admin_password}"
    ]
  }

  depends_on = [harbor_project.project, harbor_project.proxy_project]
}