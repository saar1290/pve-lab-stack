# -------------------------
# Management Cluster Packer
# -------------------------

# Variable definitions
variable "proxmox_api_url" {
  type        = string
  description = "Proxmox API URL"
}

variable "proxmox_node" {
  type        = string
  description = "Proxmox node name"
}

variable "pve_nodes" {
  type        = list(string)
  description = "Comma-separated list of Proxmox VE nodes for the Talos cluster"
}

variable "proxmox_user" {
  type        = string
  description = "Proxmox API user"
}

variable "proxmox_password" {
  type        = string
  description = "Proxmox API password"
  sensitive   = true
}

variable "vm_datastore" {
  type        = string
  description = "Proxmox storage pool for VM disks (VM datastore)"
}

variable "image_datastore" {
  type        = string
  description = "Proxmox storage pool for ISO images"
}

variable "vm_id" {
  type        = number
  description = "VM ID for the management cluster VM"
}

variable "cpu_cores" {
  type        = number
  description = "Number of CPU cores for the management cluster VM"
}

variable "memory_mb" {
  type        = number
  description = "Memory size in MB for the management cluster VM"
}

variable "disk_size" {
  type        = string
  description = "Disk size for the management cluster VM (e.g., '20G')"
}

variable "ubuntu_canonical_version" {
  type        = string
  description = "Canonical version of the Ubuntu cloud image to use (e.g., '22.04.3')"
}

variable "timezone" {
  type        = string
  description = "Timezone to set on the management cluster VM (e.g., 'Asia/Jerusalem')"
}

variable "locale" {
  type        = string
  description = "Locale to set on the management cluster VM (e.g., 'en_US.UTF-8')"
}

variable "keyboard_layout" {
  type        = string
  description = "Keyboard layout to set on the management cluster VM (e.g., 'us')"
}

variable "kind_version" {
  type        = string
  description = "Version of kind to install on the management cluster VM"
}

variable "helm_version" {
  type        = string
  description = "Version of Helm to install on the management cluster VM"
}

variable "argocd_cli_version" {
  type        = string
  description = "Version of the Argo CD CLI to install on the management cluster VM"
}

variable "argocd_helm_version" {
  type        = string
  description = "Version of the Argo CD Helm chart to install on the management cluster VM"
}

variable "kubeconfig_merge_version" {
  type        = string
  description = "Version of the kubeconfig-merge tool to install on the management cluster VM"
}

variable "ssh_public_key_file" {
  type        = string
  description = "Path to the SSH public key file injected into the management cluster VM"
}

variable "ssh_private_key_file" {
  type        = string
  description = "Path to the SSH private key file used by Packer to connect to the management cluster VM"
}

variable "ip_address" {
  type        = string
  description = "Static IP address to assign to the management cluster VM"
}

variable "gateway" {
  type        = string
  description = "Gateway IP address for the management cluster VM"
}

variable "dns" {
  type        = string
  description = "DNS server IP address for the management cluster VM"
}

variable "dns_search_domain" {
  type        = string
  description = "Optional DNS search domain for the management cluster VM"
  default     = ""
}

variable "packer_host_ip" {
  type        = string
  description = "IP address of the host running Packer, used for serving cloud-init files"
}

variable "harbor_hostname" {
  type        = string
  description = "Hostname of the Harbor registry for Helm charts"
}

variable "gateway_api_version" {
  type        = string
  description = "Version of the Gateway API to deploy"
}

variable "github_user" {
  type        = string
  description = "GitHub username for accessing private repositories"
}

variable "github_app_id" {
  type        = string
  description = "GitHub App ID for accessing private repositories"
}

variable "github_installation_id" {
  type        = string
  description = "GitHub App installation ID for accessing private repositories"
}

locals {
  tags = "packer;kind-${replace(var.kind_version, ".", "-")};argocd-cluster;kubernetes;ubuntu-${replace(var.ubuntu_canonical_version, ".", "-")}"
  installer_network_config = base64encode(jsonencode({
    version = 2
    ethernets = {
      default = {
        match     = { name = "e*" }
        dhcp4     = false
        addresses = ["${var.ip_address}/24"]
        routes    = [{ to = "default", via = var.gateway }]
        nameservers = {
          search    = ["${var.dns_search_domain}"]
          addresses = ["${var.dns}"]
        }
      }
    }
  }))
}

# Resource definition for the Proxmox ISO builder
source "proxmox-iso" "argocd-cluster" {
  # Proxmox API connection details
  proxmox_url              = var.proxmox_api_url
  username                 = var.proxmox_user
  password                 = "${var.proxmox_password}"
  insecure_skip_tls_verify = true
  task_timeout             = "30m"

  # VM configuration
  node                 = var.proxmox_node
  vm_name              = "kind-argocd-cluster"
  vm_id                = var.vm_id
  template_name        = "kind-argocd-cluster"
  template_description = "Kind ArgoCD cluster VM template generated by Packer on ${timestamp()}"
  tags                 = local.tags

  # VM hardware configuration
  memory          = "${var.memory_mb}"
  cores           = "${var.cpu_cores}"
  cpu_type        = "host"
  bios            = "ovmf"
  machine         = "q35"
  onboot          = true
  scsi_controller = "virtio-scsi-pci"
  qemu_agent      = true

  # VM Cloud-Init configuration
  cloud_init              = true
  cloud_init_storage_pool = "${var.vm_datastore}"

  # ISO Disk configuration
  boot_iso {
    type             = "scsi"
    iso_url          = "https://releases.ubuntu.com/${var.ubuntu_canonical_version}/ubuntu-${var.ubuntu_canonical_version}-live-server-amd64.iso"
    iso_checksum     = "file:https://releases.ubuntu.com/${var.ubuntu_canonical_version}/SHA256SUMS"
    iso_download_pve = true
    unmount          = true
    iso_storage_pool = "${var.image_datastore}"
    iso_target_path  = "ubuntu-${var.ubuntu_canonical_version}-live-server-amd64.iso"
  }

  disks {
    disk_size    = "${var.disk_size}"
    storage_pool = "${var.vm_datastore}"
    type         = "scsi"
    ssd          = true
  }

  efi_config {
    efi_storage_pool  = "${var.vm_datastore}"
    efi_type          = "4m"
    pre_enrolled_keys = false
  }

  network_adapters {
    model         = "virtio"
    bridge        = "vmbr0"
    packet_queues = "${var.cpu_cores}"
    firewall      = false
  }

  # HTTP Configuration for serving cloud-init files
  # HTTP server configuration for cloud-init
  http_content = {
    "/user-data" = templatefile("${path.root}/http/user-data", {
      # Argo CD cluster configuration
      ssh_public_key_file              = file("${pathexpand(var.ssh_public_key_file)}")
      ca_cert                          = base64encode(file("${path.root}/../../../ssl/ca.crt"))
      ca_key                           = base64encode(file("${path.root}/../../../ssl/ca.key"))
      kind_cluster_yaml                = base64encode(file("${path.root}/../../kind/argocd-cluster.yaml"))
      cluster_issuer_yaml              = base64encode(file("${path.root}/../../argocd-cluster/ecosystem/cert-manager/cluster-issuer.yaml"))
      gateway_api_manifest             = base64encode(file("${path.root}/../../argocd-cluster/ecosystem/gateway-api/gateway.yaml"))
      argocd_values_yaml               = base64encode(file("${path.root}/../../argocd-cluster/argocd/values.yaml"))
      nginx_gateway_fabric_values_yaml = base64encode(file("${path.root}/../../argocd-cluster/ecosystem/nginx-gateway-fabric/values.yaml"))
      management_cluster_kubeconfig    = base64encode(file(pathexpand("~/.kube/management-cluster.yaml")))
      gateway_api_version              = var.gateway_api_version
      kind_version                     = var.kind_version
      helm_version                     = var.helm_version
      argocd_cli_version               = var.argocd_cli_version
      kubeconfig_merge_version         = var.kubeconfig_merge_version
      argocd_helm_version              = var.argocd_helm_version
      timezone                         = var.timezone
      locale                           = var.locale
      keyboard_layout                  = var.keyboard_layout
      ip_address                       = var.ip_address
      gateway                          = var.gateway
      dns                              = var.dns
      dns_search_domain                = var.dns_search_domain
      harbor_hostname                  = var.harbor_hostname
      github_user                      = var.github_user
      github_app_id                    = var.github_app_id
      github_installation_id           = var.github_installation_id
      github_private_key               = base64encode(file("${path.root}/../../../ssl/github-app-private-key.pem"))
    })
    "/meta-data" = "" # This fulfills the mandatory blank meta-data file rule natively!
  }

  # HTTP server bind address configuration
  http_bind_address = var.packer_host_ip
  # HTTP server port configuration
  http_port_min = 8336
  http_port_max = 8336

  # PACKER Boot Commands
  # Allow QEMU time to release each key before typing the next one.
  boot_wait         = "10s"
  boot_key_interval = "250ms"
  boot_command = [
    # Interrupt boot
    "<wait>",
    "e<wait>",
    # Navigate to the end of the linux line in grub
    "<down><down><down><end>",
    # Add autoinstall kernel parameters
    # ds=nocloud-net sets the datasource URL
    " autoinstall network-config=${local.installer_network_config} ds=nocloud-net\\;s=http://{{ .HTTPIP }}:{{ .HTTPPort }}/<wait>",
    # Boot with the modified command
    "<f10>",
    # Wait for the installer to start and load the config
    "<wait5m>"
  ]
  boot = "order=scsi0"

  # SSH configuration for Packer to connect to the VM
  ssh_username         = "ubuntu"
  ssh_private_key_file = pathexpand(var.ssh_private_key_file)
  ssh_timeout          = "20m"
}

build {
  name    = "argocd-cluster"
  sources = ["source.proxmox-iso.argocd-cluster"]
  # 1. wait for cloud-init (cluster + Argo CD are built by user-data) and prepare the kubeconfig
  provisioner "shell" {
    inline = [
      "while [ ! -f /var/lib/cloud/instance/boot-finished ]; do echo 'Waiting for cloud-init...'; sleep 5; done",
      "kubectl wait --for=condition=Ready node --all --timeout=300s",
      "kind get kubeconfig --name argocd > /tmp/argocd-cluster",
      "chmod 600 /tmp/argocd-cluster"
    ]
  }

  # 2. pull it to your machine
  provisioner "file" {
    direction   = "download"
    source      = "/tmp/argocd-cluster"
    destination = pathexpand("~/.kube/argocd-cluster.yaml")
  }

  # 3. cleanup (your existing step), including removing the temp copy
  provisioner "shell" {
    inline = [
      "rm -f /tmp/argocd-cluster",
      "sudo rm -f /etc/cloud/cloud.cfg.d/subiquity-disable-cloudinit-networking.cfg",
      "sudo rm -f /etc/netplan/00-installer-config.yaml",
      "sudo cloud-init clean --logs",
      "sudo sync"
    ]
  }
}