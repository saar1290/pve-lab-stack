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
  cp_vmtmpl_id       = 110
  cp_replicas        = 3
  cp_cores           = 4
  cp_memory          = 4096 # 4GB
  cp_datastore       = "local-lvm"
  cp_disk_size       = 20
  worker_vmtmpl_id   = 111
  worker_replicas    = 3
  worker_cores       = 4
  worker_memory      = 6144 # 6GB
  worker_disk_size   = 20
}