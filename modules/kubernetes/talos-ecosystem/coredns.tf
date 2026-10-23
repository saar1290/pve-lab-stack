resource "local_file" "coredns_patch" {
  content  = templatefile("${path.module}/coredns/patch.yaml.tpl", {
    domain = local.domain
    dns_ip = local.dns_ip
  })
  filename = "${path.root}/../../kubernetes/gitops/coredns/patch.yaml"
}