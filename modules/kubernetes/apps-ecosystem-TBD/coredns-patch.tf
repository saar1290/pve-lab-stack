# Patch CoreDNS to forward internal lab.local queries to the dnsmasq LXC.
# This makes all Kubernetes pods able to resolve internal hostnames
# (harbor.lab.local, argocd.lab.local, prox.lab.local, etc.)
resource "kubectl_manifest" "coredns_configmap" {
  yaml_body = <<-YAML
    apiVersion: v1
    kind: ConfigMap
    metadata:
      name: coredns
      namespace: kube-system
    data:
      Corefile: |
        .:53 {
            errors
            health {
               lameduck 5s
            }
            ready
            kubernetes cluster.local in-addr.arpa ip6.arpa {
               pods insecure
               fallthrough in-addr.arpa ip6.arpa
               ttl 30
            }
            prometheus :9153
            forward . 8.8.8.8 8.8.4.4
            cache 30
            loop
            reload
            loadbalance
        }
        lab.local:53 {
            errors
            forward . ${local.dns_ip}
            cache 30
        }
  YAML

  force_conflicts   = true
  server_side_apply = true
}
