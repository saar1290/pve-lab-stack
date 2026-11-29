resource "terraform_data" "install_ceph" {
  count = var.ceph_enabled ? length(local.pve_nodes) : 0

  # Re-run when the cluster is recreated (e.g. nodes reinstalled with the same IPs); pveceph install is idempotent
  triggers_replace = {
    cluster_id = terraform_data.create_cluster.id
  }

  connection {
    type        = "ssh"
    user        = "root"
    host        = local.pve_ips[count.index]
    private_key = local.proxmox_ssh_private_key
  }

  provisioner "remote-exec" {
    inline = [
      "HOSTNAME=$(hostname)",
      "echo \"Installing Ceph packages on $HOSTNAME via pveceph...\"",
      "echo y | pveceph install --version squid --repository no-subscription",
      "ceph -v"
    ]
  }

  depends_on = [
    proxmox_virtual_environment_certificate.bootstrap_node_proxmox_cert,
    local_file.proxmox_key_pem,
    local_file.proxmox_cert_pem,
    terraform_data.create_cluster,
    terraform_data.join_node_2,
    terraform_data.join_node_3,
  ]
}

resource "terraform_data" "configure_ceph" {
  count = var.ceph_enabled ? length(local.pve_nodes) : 0

  triggers_replace = {
    proxmox_ssh_key    = local.proxmox_ssh_private_key
    node_name          = local.pve_nodes[count.index]
    node_ip            = local.pve_ips[count.index]
    bootstrap_node     = local.pve_nodes[0]
    ceph_network_cidr  = "${local.pve_ips[0]}${regex("/[0-9]+", var.subnet)}"
    wal_partition_size = var.ceph_wal_partition_size
    db_partition_size  = var.ceph_db_partition_size
    osd_disk           = var.pve_nodes[count.index].osd_disk
    wal_db_disk        = var.pve_nodes[count.index].wal_db_disk
  }

  connection {
    type        = "ssh"
    user        = "root"
    host        = self.triggers_replace.node_ip
    private_key = self.triggers_replace.proxmox_ssh_key
  }

  provisioner "file" {
    source      = "${path.root}/../scripts/proxmox/ceph/configure_ceph.sh"
    destination = "/tmp/configure_ceph.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "chmod +x /tmp/configure_ceph.sh",
      "/tmp/configure_ceph.sh ${self.triggers_replace.node_name} ${self.triggers_replace.node_ip} ${self.triggers_replace.bootstrap_node} ${self.triggers_replace.ceph_network_cidr} ${self.triggers_replace.wal_partition_size} ${self.triggers_replace.db_partition_size} '${self.triggers_replace.osd_disk}' '${self.triggers_replace.wal_db_disk}'"
    ]
  }

  depends_on = [
    terraform_data.install_ceph
  ]
}

resource "proxmox_ceph_pool" "vm_datastore" {
  count     = var.ceph_enabled ? 1 : 0
  node_name = local.pve_nodes[0]
  name      = var.vm_datastore

  force_destroy = true

  application       = "rbd"
  size              = 3
  min_size          = 2
  pg_autoscale_mode = "warn"
  pg_num            = 32

  depends_on = [
    terraform_data.configure_ceph
  ]
}

resource "proxmox_storage_rbd" "vm_datastore" {
  count   = var.ceph_enabled ? 1 : 0
  id      = var.vm_datastore
  pool    = proxmox_ceph_pool.vm_datastore[0].name
  content = ["images", "rootdir"]

  depends_on = [
    proxmox_ceph_pool.vm_datastore
  ]
}

resource "terraform_data" "create_cephfs" {
  count = var.ceph_enabled ? 1 : 0

  triggers_replace = {
    proxmox_ssh_key = local.proxmox_ssh_private_key
    bootstrap_node  = local.pve_nodes[0]
    pve_ips         = local.pve_ips[0]
    image_datastore = var.image_datastore
  }

  connection {
    type        = "ssh"
    user        = "root"
    host        = self.triggers_replace.pve_ips
    private_key = self.triggers_replace.proxmox_ssh_key
  }

  provisioner "remote-exec" {
    inline = [
      "echo 'Initializing CephFS on bootstrap node ${self.triggers_replace.bootstrap_node}...'",
      "if ! ceph fs ls 2>/dev/null | grep -qw ${self.triggers_replace.image_datastore}; then pveceph fs create --name ${self.triggers_replace.image_datastore}; else echo 'CephFS ${self.triggers_replace.image_datastore} already exists'; fi"
    ]
  }

  depends_on = [
    proxmox_ceph_pool.vm_datastore
  ]
}

resource "terraform_data" "cephfs_shared_storage" {
  count = var.ceph_enabled ? 1 : 0

  triggers_replace = {
    proxmox_ssh_key = local.proxmox_ssh_private_key
    bootstrap_node  = local.pve_nodes[0]
    pve_ips         = local.pve_ips[0]
    image_datastore = var.image_datastore
  }

  connection {
    type        = "ssh"
    user        = "root"
    host        = self.triggers_replace.pve_ips
    private_key = self.triggers_replace.proxmox_ssh_key
  }

  provisioner "remote-exec" {
    inline = [
      "echo 'Creating CephFS shared storage on bootstrap node ${self.triggers_replace.bootstrap_node}...'",
      "echo 'Waiting for 10 seconds to allow the CephFS to stabilize...'",
      "sleep 10",
      "if ! pvesm status | grep -qw ${self.triggers_replace.image_datastore}; then pvesm add cephfs ${self.triggers_replace.image_datastore} --fs-name ${self.triggers_replace.image_datastore} --content iso,vztmpl,backup,snippets,import --path /mnt/pve/${self.triggers_replace.image_datastore}; else echo 'CephFS shared storage ${self.triggers_replace.image_datastore} already exists'; fi"
    ]
  }

  depends_on = [
    terraform_data.create_cephfs
  ]
}