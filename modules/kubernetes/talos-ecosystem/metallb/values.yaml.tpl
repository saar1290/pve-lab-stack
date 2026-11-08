controller:
  image:
    repository: "${harbor_hostname}/quay-proxy/metallb/controller"

speaker:
  image:
    repository: "${harbor_hostname}/quay-proxy/metallb/speaker"

networkpolicies:
  enabled: true