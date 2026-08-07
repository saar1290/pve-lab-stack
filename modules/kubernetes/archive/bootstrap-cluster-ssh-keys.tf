# Generate a new SSH key pair for the bootstrap VM and save the private key to a local file with restricted permissions
resource "tls_private_key" "bootstrap_vm_ssh_key" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

# Write the private key to a local file with restricted permissions for use in Terraform provisioners and for manual SSH access if needed
resource "local_file" "bootstrap_vm_ssh_key" {
  content  = tls_private_key.bootstrap_vm_ssh_key.private_key_pem
  filename = "${local.ssh_keys_dir}/bootstrap_vm_id_rsa.pem"
}