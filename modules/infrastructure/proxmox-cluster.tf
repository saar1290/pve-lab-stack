resource "terraform_data" "create_cluster" {
  triggers_replace = {
    cluster_name      = var.region
    bootstrap_node_ip = local.pve_ips[0]
    private_key       = local.proxmox_ssh_private_key
  }

  connection {
    type        = "ssh"
    user        = "root"
    host        = self.triggers_replace.bootstrap_node_ip
    private_key = self.triggers_replace.private_key
    agent       = false
  }

  provisioner "file" {
    source      = "${path.root}/../scripts/proxmox/cluster/create_cluster.sh"
    destination = "/tmp/create_cluster.sh"
  }

  provisioner "file" {
    source      = "${path.root}/../scripts/proxmox/cluster/cleanup_cluster.sh"
    destination = "/tmp/cleanup_cluster.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "chmod +x /tmp/create_cluster.sh",
      "chmod +x /tmp/cleanup_cluster.sh",
      "/tmp/create_cluster.sh ${self.triggers_replace.cluster_name} ${self.triggers_replace.bootstrap_node_ip}"
    ]
  }

  depends_on = [
    tls_self_signed_cert.ca_cert,
    tls_locally_signed_cert.proxmox_cert,
    tls_private_key.rsa-4096-proxmox,
    local_file.proxmox_key_pem,
    local_file.proxmox_cert_pem,
    terraform_data.import_ca_to_windows_trusted_root
  ]
}

resource "terraform_data" "bootstrap_cluster_destroy" {
  input = {
    cluster_name        = var.region
    private_key         = local.proxmox_ssh_private_key
    bootstrap_node_name = local.pve_nodes[0]
    bootstrap_node_ip   = local.pve_ips[0]
  }

  connection {
    type        = "ssh"
    user        = "root"
    host        = self.output.bootstrap_node_ip
    private_key = self.output.private_key
    agent       = false
  }

  provisioner "file" {
    when        = destroy
    source      = "${path.root}/../scripts/proxmox/cluster/cleanup_cluster.sh"
    destination = "/tmp/cleanup_cluster.sh"
  }

  provisioner "file" {
    when        = destroy
    source      = "${path.root}/../scripts/proxmox/cluster/delete_cluster.sh"
    destination = "/tmp/delete_cluster.sh"
  }

  provisioner "remote-exec" {
    when = destroy
    inline = [
      "chmod +x /tmp/delete_cluster.sh",
      "/tmp/delete_cluster.sh \"${self.output.bootstrap_node_name}\" \"${self.output.bootstrap_node_ip}\""
    ]
  }

  depends_on = [
    tls_self_signed_cert.ca_cert,
    tls_locally_signed_cert.proxmox_cert,
    tls_private_key.rsa-4096-proxmox,
    local_file.proxmox_key_pem,
    local_file.proxmox_cert_pem,
    terraform_data.import_ca_to_windows_trusted_root,
    terraform_data.create_cluster
  ]
}

resource "terraform_data" "join_node_2" {
  count = length(local.pve_ips) >= 2 ? 1 : 0

  connection {
    type        = "ssh"
    user        = "root"
    host        = local.pve_ips[1]
    private_key = local.proxmox_ssh_private_key
    agent       = false
  }

  provisioner "file" {
    source      = pathexpand("${var.pve_ssh_private_key_path}")
    destination = ".ssh/id_ed25519"
  }

  provisioner "file" {
    source      = "${path.root}/../scripts/proxmox/cluster/join_cluster.sh"
    destination = "/tmp/join_cluster.sh"
  }

  provisioner "file" {
    source      = "${path.root}/../scripts/proxmox/cluster/cleanup_cluster.sh"
    destination = "/tmp/cleanup_cluster.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "chmod 0600 .ssh/id_ed25519",
      "chmod +x /tmp/join_cluster.sh",
      "chmod +x /tmp/cleanup_cluster.sh",
      "/tmp/cleanup_cluster.sh",
      "/tmp/join_cluster.sh \"${local.pve_ips[0]}\" \"${var.region}\" \"${var.proxmox_root_password}\""
    ]
  }

  depends_on = [
    tls_self_signed_cert.ca_cert,
    tls_locally_signed_cert.proxmox_cert,
    tls_private_key.rsa-4096-proxmox,
    local_file.proxmox_key_pem,
    local_file.proxmox_cert_pem,
    terraform_data.import_ca_to_windows_trusted_root,
    terraform_data.create_cluster,
    proxmox_virtual_environment_certificate.bootstrap_node_proxmox_cert,
  ]
}

resource "terraform_data" "join_node_3" {
  count = length(local.pve_ips) >= 3 ? 1 : 0

  connection {
    type        = "ssh"
    user        = "root"
    host        = local.pve_ips[2]
    private_key = local.proxmox_ssh_private_key
    agent       = false
  }

  provisioner "file" {
    source      = pathexpand("${var.pve_ssh_private_key_path}")
    destination = ".ssh/id_ed25519"
  }

  provisioner "file" {
    source      = "${path.root}/../scripts/proxmox/cluster/join_cluster.sh"
    destination = "/tmp/join_cluster.sh"
  }

  provisioner "file" {
    source      = "${path.root}/../scripts/proxmox/cluster/cleanup_cluster.sh"
    destination = "/tmp/cleanup_cluster.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "chmod 0600 .ssh/id_ed25519",
      "chmod +x /tmp/join_cluster.sh",
      "chmod +x /tmp/cleanup_cluster.sh",
      "/tmp/cleanup_cluster.sh",
      "/tmp/join_cluster.sh \"${local.pve_ips[0]}\" \"${var.region}\" \"${var.proxmox_root_password}\""
    ]
  }

  depends_on = [
    tls_self_signed_cert.ca_cert,
    tls_locally_signed_cert.proxmox_cert,
    tls_private_key.rsa-4096-proxmox,
    local_file.proxmox_key_pem,
    local_file.proxmox_cert_pem,
    terraform_data.import_ca_to_windows_trusted_root,
    terraform_data.create_cluster,
    proxmox_virtual_environment_certificate.bootstrap_node_proxmox_cert,
    terraform_data.join_node_2
  ]
}

resource "terraform_data" "node_cluster_destroy" {
  count = length(local.pve_ips) - 1

  input = {
    host                = local.pve_ips[count.index + 1]
    private_key         = local.proxmox_ssh_private_key
    bootstrap_node_name = local.pve_nodes[0]
    bootstrap_node_ip   = local.pve_ips[0]
  }

  connection {
    type        = "ssh"
    user        = "root"
    host        = self.output.host
    private_key = self.output.private_key
    agent       = false
  }

  provisioner "file" {
    when        = destroy
    source      = "${path.root}/../scripts/proxmox/cluster/delete_cluster.sh"
    destination = "/tmp/delete_cluster.sh"
  }

  provisioner "file" {
    when        = destroy
    source      = "${path.root}/../scripts/proxmox/cluster/cleanup_cluster.sh"
    destination = "/tmp/cleanup_cluster.sh"
  }

  provisioner "remote-exec" {
    when = destroy
    inline = [
      "chmod +x /tmp/delete_cluster.sh",
      "/tmp/delete_cluster.sh \"${self.output.bootstrap_node_name}\" \"${self.output.bootstrap_node_ip}\""
    ]

    connection {
      type        = "ssh"
      user        = "root"
      host        = self.output.host
      private_key = self.output.private_key
      agent       = false
    }
  }

  depends_on = [
    tls_self_signed_cert.ca_cert,
    tls_locally_signed_cert.proxmox_cert,
    tls_private_key.rsa-4096-proxmox,
    local_file.proxmox_key_pem,
    local_file.proxmox_cert_pem,
    terraform_data.import_ca_to_windows_trusted_root,
    terraform_data.create_cluster,
    terraform_data.join_node_2,
    terraform_data.join_node_3
  ]
}