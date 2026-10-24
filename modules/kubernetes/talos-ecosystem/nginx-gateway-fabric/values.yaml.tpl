nginxGateway:
  image:
    repository: "${harbor_hostname}/ghcr-proxy/nginx/nginx-gateway-fabric"
  productTelemetry:
    enable: false # optional, stops usage telemetry in a lab

nginx:
  service:
    externalTrafficPolicy: Cluster
    loadBalancerIP: "${ingress_ip}"
  image:
    repository: "${harbor_hostname}/ghcr-proxy/nginx/nginx-gateway-fabric/nginx"

