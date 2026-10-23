nginxGateway:
  image:
    repository: "${harbor_hostname}/ghcr-proxy/nginx/nginx-gateway-fabric"
  productTelemetry:
    enable: false # optional, stops usage telemetry in a lab

nginx:
  image:
    repository: "${harbor_hostname}/ghcr-proxy/nginx/nginx-gateway-fabric/nginx"
  kind: daemonSet
  service:
    annotations:
      kube-vip.io/loadbalancerIPs: "${ingress_ip}"

