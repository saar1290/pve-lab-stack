# On destroy, remove the lab hosts from ~/.ssh/known_hosts so a rebuilt lab
# (new host keys, same addresses) doesn't trip SSH host key checks.
# Only the lab entries are removed; the rest of known_hosts is kept.
resource "terraform_data" "delete_known_hosts" {
  input = {
    host_os = var.host_os
    hosts = join(" ", distinct(concat(
      local.pve_ips,
      local.nodes_san_dns_names,
      [var.proxmox_host, var.dns_ip, var.harbor_ip, var.harbor_hostname, var.management_ip, var.argocd_ip]
    )))
  }

  provisioner "local-exec" {
    when        = destroy
    interpreter = self.input.host_os == "windows" ? ["PowerShell", "-NoProfile", "-Command"] : ["/bin/sh", "-c"]
    command = (self.input.host_os == "windows"
      ? "foreach ($h in '${self.input.hosts}'.Split(' ')) { ssh-keygen -R $h *> $null }; exit 0"
      : "for h in ${self.input.hosts}; do ssh-keygen -R \"$h\" >/dev/null 2>&1 || true; done"
    )
  }

  depends_on = [
    terraform_data.join_node_2,
    terraform_data.join_node_3
  ]
}
