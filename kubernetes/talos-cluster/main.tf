module "talos_cluster" {
  source             = "../../modules/kubernetes/talos-cluster"
  cluster_name       = "talos-lab"
  github_username    = "saar1290"
  kubernetes_version = "v1.37.3" # https://github.com/kubernetes/kubernetes/releases/latest
  talos_version      = "v1.14.7" # https://github.com/talos-systems/talos/releases/latest
  api_server_address = "192.168.100.240"
  vip_range          = "192.168.100.210-192.168.100.230"
  vip_prefix         = "24"
  dns_servers        = ["192.168.100.53"]
  # find the key in the "# public key:" line of $env:APPDATA/sops/age/keys.txt (Windows) or ~/.config/sops/age/keys.txt (Linux)
  sops_age_public_key = "age12wnk7u6x0fmsnlmdjapk366d5dgnqqdhr4gxmwlmtrpqu4ut9eksh4kt5g"
  control_plane = {
    cores     = 4
    memory    = 4096
    disk_size = 20
    datastore = "local-lvm"
    vmtmpl_id = 110
    replicas  = 3
  }
  worker = {
    cores     = 4
    memory    = 6144
    disk_size = 20
    vmtmpl_id = 111
    replicas  = 3
  }
}