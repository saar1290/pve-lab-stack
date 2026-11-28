variable "proxmox_root_password" {
  description = "The root password for the Proxmox VE cluster."
  type        = string
  sensitive   = true
}