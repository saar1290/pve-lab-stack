# 🚀 Ultimate Proxmox VE 9.1.1 & RKE2 Lab Guide
### High-Performance Nested Cluster: VMware Workstation ➔ Proxmox ➔ Kubernetes
**Optimized for:** Intel Ultra 9 285K | 96GB RAM | 5GbE Networking | Host CIDR: 10.0.0.0/24

---

## 🏗️ Phase 1: Hyper-V Preparation
Nested virtualization with Hyper-V requires specific settings to ensure Proxmox can run its own VMs with near-native performance. This guide uses PowerShell for a fast and repeatable setup.

### 1. Enable Hyper-V on Windows
First, ensure the Hyper-V role is enabled on your Windows machine.

Open PowerShell as an **Administrator** and run the following command:
```powershell
Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V -All
```
You will be prompted to restart your computer to complete the installation.

### 2. Create an External Virtual Switch
For the Proxmox nodes to be accessible on your local network, you need to create a virtual switch connected to your physical network adapter.

1.  **Find your network adapter name:** Run `Get-NetAdapter` to list your network adapters. Identify the one connected to your main network (e.g., "Ethernet", "Wi-Fi").
2.  **Create the switch:** Replace `"YOUR_ADAPTER_NAME"` with the name you found.

```powershell
New-VMSwitch -Name "ExternalSwitch" -NetAdapterName "YOUR_ADAPTER_NAME" -AllowManagementOS $true
```

### 3. Create Proxmox Node VMs via PowerShell
This script will create three identical VMs, attach the Proxmox ISO, and enable the necessary virtualization features.

**Before running:**
*   Create a folder for your VMs (e.g., `C:\VMs`).
*   Download the Proxmox VE ISO and place it in a known location (e.g., `C:\ISOs\proxmox-ve.iso`).
*   Update the `$vmPath`, `$isoPath`, and `$switchName` variables in the script if they differ from your setup.

```powershell
# --- VM Configuration ---
$vmPath = "D:\VMs\proxmox" # Update with the actual path where you want to store your VMs
$vmCephPath = "E:\proxmox-ceph" # Update with the actual path for Ceph storage
$isoPath = "D:\VMs\proxmox-ve_9.1-1.iso" # Update with the actual path to your Proxmox ISO
$switchName = "Proxmox"
$vmMemory = 16GB
$vmOSDiskSize = 250GB
$vmCephDiskSize = 310GB
$vmProcessorCount = 16

# --- Check for Hyper-V Module ---
if (-not (Get-Module -ListAvailable -Name Hyper-V)) {
    Write-Error "Hyper-V module is not available. Please ensure Hyper-V is installed and enabled on this machine."
    exit
}

# --- Run as Administrator Check ---
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Warning "This script requires Administrator privileges. Attempting to elevate..."
    Start-Process powershell.exe -Verb RunAs -ArgumentList "-File `"$PSCommandPath`""
    exit
}

# --- Create VMs in a Loop ---
1..3 | ForEach-Object {
    $nodeNumber = $_
    $vmName = "pve-node$nodeNumber"
    
    # Check if the VM already exists
    if (Get-VM -Name $vmName -ErrorAction SilentlyContinue) {
        Write-Host "--- VM '$vmName' already exists. Skipping creation. ---"
        return # Skips to the next item in the ForEach-Object loop
    }

    # 1. Create the VM
    if (-not (Get-VM -Name $vmName -ErrorAction SilentlyContinue)) {
        Write-Host "--- Creating VM: $vmName ---"
        New-VM -Name $vmName -MemoryStartupBytes $vmMemory -Path $vmPath -Generation 2
    } else {
        Write-Host "VM '$vmName' already exists. Skipping creation."
    }
    
    # 2. Set Processor Count
    if ((Get-VMProcessor -VMName $vmName).Count -ne $vmProcessorCount) {
        Set-VMProcessor -VMName $vmName -Count $vmProcessorCount
    } else {
        Write-Host "VM '$vmName' already has the correct processor count. Skipping."
    }
    
    # 3. Add new Hard Drives
    # Create directories for VM disks if they don't exist
    if (-not (Test-Path "$vmPath\$vmName")) {
        New-Item -ItemType Directory -Path "$vmPath\$vmName" | Out-Null
        Write-Host "Created directory for $vmName at $vmPath\$vmName"
    }
    if (-not (Test-Path "$vmCephPath\$vmName")) {
        New-Item -ItemType Directory -Path "$vmCephPath\$vmName" | Out-Null
        Write-Host "Created directory for $vmName at $vmCephPath\$vmName"
    }

    $osDiskPath = "$vmPath\$vmName\$vmName.vhdx"
    $cephDiskPath = "$vmCephPath\$vmName\$vmName-ceph.vhdx"

    # Create and attach OS disk if it doesn't exist
    if (-not (Test-Path $osDiskPath)) {
        Write-Host "Creating OS disk for $vmName..."
        New-VHD -Path $osDiskPath -SizeBytes $vmOSDiskSize
        Add-VMHardDiskDrive -VMName $vmName -Path $osDiskPath -ControllerType SCSI
    } else {
        Write-Host "OS disk for $vmName already exists. Attaching."
        Add-VMHardDiskDrive -VMName $vmName -Path $osDiskPath -ControllerType SCSI
    }

    # Create and attach Ceph disk if it doesn't exist
    if (-not (Test-Path $cephDiskPath)) {
        Write-Host "Creating Ceph disk for $vmName..."
        New-VHD -Path $cephDiskPath -SizeBytes $vmCephDiskSize 
        Add-VMHardDiskDrive -VMName $vmName -Path $cephDiskPath -ControllerType SCSI
    } else {
        Write-Host "Ceph disk for $vmName already exists. Attaching."
        Add-VMHardDiskDrive -VMName $vmName -Path $cephDiskPath -ControllerType SCSI
    }

    if ((Get-VMFirmware -VMName $vmName).EnableSecureBoot) {
        Write-Host "Disabling Secure Boot for $vmName..."
        Set-VMFirmware -VMName $vmName -EnableSecureBoot Off
    } else {
        Write-Host "Secure Boot is already disabled for $vmName. Skipping."
    }

    # 4. Attach the Proxmox ISO to the SCSI controller
    if (Get-VMDvdDrive -VMName $vmName -ErrorAction SilentlyContinue) {
        Write-Host "DVD drive already exists for $vmName. Updating ISO path."
    } else {
        Write-Host "Adding DVD drive for $vmName..."
        Add-VMDvdDrive -VMName $vmName -Path $isoPath -ControllerNumber 0 -ControllerLocation 1
    }
    
    # 5. Connect to the Virtual Switch
    if ((Get-VMNetworkAdapter -VMName $vmName).SwitchName -ne $switchName) {
        Connect-VMNetworkAdapter -VMName $vmName -SwitchName $switchName
    } else {
        Write-Host "VM '$vmName' is already connected to the correct switch. Skipping."
    }
    
    # 6. MANDATORY: Expose virtualization extensions for nested KVM
    if (-not (Get-VMProcessor -VMName $vmName).ExposeVirtualizationExtensions) {
        Write-Host "Enabling nested virtualization for $vmName..."
        Set-VMProcessor -VMName $vmName -ExposeVirtualizationExtensions $true
        Write-Host "$vmName created successfully."
    } else {
        Write-Host "Nested virtualization is already enabled for $vmName. Skipping."
    }
    
}

Write-Host "--- All VMs have been created. ---"
```

### 4. VM Hardware Specifications
The script creates VMs with the following recommended settings:

| Component | Setting | Reason |
| :--- | :--- | :--- |
| **Generation** | 2 | Modern firmware (UEFI) and features. |
| **Processors** | 16 Cores | Optimal for Ultra 9 P-core allocation. |
| **Virtualization** | **ExposeVirtualizationExtensions** | **MANDATORY** for nested KVM in Proxmox. |
| **Memory** | 16 GB | Sufficient for a capable home lab cluster. |
| **Network** | ExternalSwitch | Direct access to your 10.0.0.0/24 network. |
| **Disk** | 250 GB | High-performance dynamic VHDX. |
| **Secure Boot** | Off | Required for Proxmox installer. |

---

## 💿 Phase 2: Proxmox VE 9.1.1 Installation
Boot the VM from the `proxmox-ve_9.1-1.iso`.
**Network Config:**
*   **Interface:** `ens3` (vmxnet3)
*   **Hostname:** `pve-node1.lab.local`
*   **IP Address:** `10.0.0.100`
*   **Gateway:** `10.0.0.138`
*   **DNS Server:** `10.0.0.138`

Complete installation and access the Web UI at: `https://10.0.0.100:8006`

---

## ⚙️ Phase 2.1: System & Repository Configuration
After installation, it's crucial to switch from the enterprise repositories to the non-subscription ones to avoid errors and keep your system up-to-date.

### Create and Run Repository Setup Script
Instead of running commands one-by-one, create a single script to handle the repository changes. Run these steps on each Proxmox node.

**1. Create the Script File**
Use `nano` or your preferred editor to create a new script file and paste the following content into it.

`nano /root/setup_repos.sh`
```bash copy
#!/bin/bash
#
# This script configures APT repositories for Proxmox VE and Ceph.
# It removes the enterprise repositories and adds the non-subscription ones
# using the modern .sources format.
#

# --- Configuration ---
PVE_ENTERPRISE_SOURCES="/etc/apt/sources.list.d/pve-enterprise.sources"
CEPH_ENTERPRISE_SOURCES="/etc/apt/sources.list.d/ceph.sources"

PVE_NO_SUB_SOURCES="/etc/apt/sources.list.d/proxmox.sources"
CEPH_NO_SUB_SOURCES="/etc/apt/sources.list.d/ceph.sources"

# Detect the Debian release codename (e.g., trixie)
SUITE=$(grep "VERSION_CODENAME=" /etc/os-release | cut -d'=' -f2)
if [ -z "$SUITE" ]; then
    echo "Error: Could not detect Debian release codename."
    exit 1
fi

echo "Detected Debian release: $SUITE"

# --- PVE Repositories ---
echo "Configuring PVE repositories..."
# Remove enterprise repo to avoid conflicts
if [ -f "$PVE_ENTERPRISE_SOURCES" ]; then
    echo "Disabling PVE enterprise repository..."
    rm -f "$PVE_ENTERPRISE_SOURCES"
fi

# Create the non-subscription repository file for PVE
cat > "$PVE_NO_SUB_SOURCES" <<EOF
Types: deb
URIs: http://download.proxmox.com/debian/pve
Suites: $SUITE
Components: pve-no-subscription
Signed-By: /usr/share/keyrings/proxmox-archive-keyring.gpg
EOF

# --- Ceph Repositories ---
echo "Configuring Ceph repositories..."
# Remove enterprise ceph repo to avoid conflicts
if [ -f "$CEPH_ENTERPRISE_SOURCES" ]; then
    echo "Disabling Ceph enterprise repository..."
    rm -f "$CEPH_ENTERPRISE_SOURCES"
fi

# Create the non-subscription repository file for Ceph Squid
cat > "$CEPH_NO_SUB_SOURCES" <<EOF
Types: deb
URIs: http://download.proxmox.com/debian/ceph-squid
Suites: $SUITE
Components: no-subscription
Signed-By: /usr/share/keyrings/proxmox-archive-keyring.gpg
EOF

# --- Finalization ---
echo "Updating package lists and upgrading the system..."
apt-get update && apt-get dist-upgrade -y

echo "Repository configuration complete."
```

**2. Make the Script Executable**
```bash
chmod +x /root/setup_repos.sh
```

**3. Run the Script**
```bash
/root/setup_repos.sh
```
---
## 📸 Phase 2.3: Configure Host SSH Access
To manage your Proxmox nodes from your main computer, set up SSH key authentication for passwordless login.

### For Windows Hosts
Open PowerShell on your Windows machine.

**1. Generate SSH Key:**
If you don't already have one, generate a new SSH key.
```powershell copy
ssh-keygen -t rsa -b 4096
```
Accept the default file location and optionally add a passphrase.

**2. Copy Public Key to Proxmox Node:**
This command appends your public key to the `authorized_keys` file on the Proxmox node. You will be prompted for the node's root password.
```powershell copy
$key = Get-Content "$env:USERPROFILE\.ssh\id_rsa.pub"
ssh root@pve-node1.lab.local "mkdir -p ~/.ssh && echo `"$key`" >> ~/.ssh/authorized_keys && chmod 700 ~/.ssh && chmod 600 ~/.ssh/authorized_keys"
```
*Repeat this for `pve-node2.lab.local` and `pve-node3.lab.local` once they are created.*

### For macOS & Linux Hosts
Open a terminal on your local machine.

**1. Generate SSH Key:**
If you don't have one, generate a new key.
```bash copy
ssh-keygen -t rsa -b 4096
```
Accept the default file location and optionally add a passphrase.

**2. Copy Public Key using `ssh-copy-id`:**
This is the easiest method. You will be prompted for the root password for each node.
```bash copy
ssh-copy-id root@pve-node1.lab.local
# After creating the other nodes, run:
# ssh-copy-id root@pve-node2.lab.local
# ssh-copy-id root@pve-node3.lab.local
```

### Verify Access
You should now be able to SSH into the Proxmox node from your host machine without a password.
```bash copy
ssh root@pve-node1.lab.local
```

---

## 🤖 Phase 2.4: Configure Terraform API Access (Optional)
For managing your Proxmox environment through Infrastructure as Code (IaC), you can use Terraform. This requires setting up an API token for secure, password-less authentication.

**Run these commands on `pve-node1` to create a dedicated user, role, and API token for Terraform:**

**1. Create a dedicated user for Terraform:**
This user will be used exclusively by Terraform to interact with the Proxmox API.
```bash copy
pveum user add terraform@pve --comment "Terraform user for IaC"
```

**2. Create a role with specific permissions:**
Instead of using the highly permissive `Administrator` role, create a custom role with only the necessary privileges for managing VMs.
```bash copy
pveum role add Terraform -privs "Realm.AllocateUser, VM.PowerMgmt, VM.GuestAgent.Unrestricted, Sys.Console, Sys.Audit, Sys.AccessNetwork, VM.Config.Cloudinit, VM.Replicate, Pool.Allocate, SDN.Audit, Realm.Allocate, SDN.Use, Mapping.Modify, VM.Config.Memory, VM.GuestAgent.FileSystemMgmt, VM.Allocate, SDN.Allocate, VM.Console, VM.Clone, VM.Backup, Datastore.AllocateTemplate, VM.Snapshot, VM.Config.Network, Sys.Incoming, Sys.Modify, VM.Snapshot.Rollback, VM.Config.Disk, Datastore.Allocate, VM.Config.CPU, VM.Config.CDROM, Group.Allocate, Datastore.Audit, VM.Migrate, VM.GuestAgent.FileWrite, Mapping.Use, Datastore.AllocateSpace, Sys.Syslog, VM.Config.Options, Pool.Audit, User.Modify, VM.Config.HWType, VM.Audit, Sys.PowerMgmt, VM.GuestAgent.Audit, Mapping.Audit, VM.GuestAgent.FileRead, Permissions.Modify"
```

**3. Assign the role to the user at the root level:**
Apply the newly created role to the `terraform@pve` user, giving it permissions across the entire datacenter.
```bash copy
pveum aclmod / -user terraform@pve -role Terraform
```

**4. Generate the API Token:**
Create a new API token named `terraform-token` for the user. The `--privsep=0` flag disables privilege separation, which is often required for Terraform.
```bash copy
pveum user token add terraform@pve terraform-token --privsep=0
```

**⚠️ IMPORTANT: Copy Your Token!**
The command output will contain the full Token ID and the secret. **This is the only time the secret will be displayed.** Copy it immediately and store it in a secure location like a password manager.

The output will look like this:
```
┌───────────────┬──────────────────────────────────────────────────┐
│ key           │ value                                            │
├───────────────┼──────────────────────────────────────────────────┤
│ full-token-id │ terraform@pve!terraform-token                    │
├───────────────┼──────────────────────────────────────────────────┤
│ secret        │ 2a1b3c4d-5e6f-7a8b-9c0d-1e2f3a4b5c6d             │
└───────────────┴──────────────────────────────────────────────────┘
```
Your API token for Terraform is the `full-token-id` and `secret` combined, like this:
`terraform@pve!terraform-token=2a1b3c4d-5e6f-7a8b-9c0d-1e2f3a4b5c6d`

**5. Configure Terraform Provider:**
To use the token, set it as an environment variable in your terminal before running `terraform plan` or `terraform apply`. This is more secure than hardcoding it in your `.tf` files.

**On Windows (PowerShell):**
```powershell copy
$env:PROXMOX_VE_API_TOKEN="terraform@pve!terraform-token=2a1b3c4d-5e6f-7a8b-9c0d-1e2f3a4b5c6d"
```

**On macOS & Linux:**
```bash copy
export PROXMOX_VE_API_TOKEN="terraform@pve!terraform-token=2a1b3c4d-5e6f-7a8b-9c0d-1e2f3a4b5c6d"
```

Your Terraform provider configuration in a `main.tf` or `provider.tf` file can then be as simple as this:
```terraform
provider "proxmox" {
  endpoint  = "https://${var.proxmox_host}:8006/"
  ssh {
    agent = false
    username = "root"
    private_key = file("~/.ssh/id_ed25519")
    node {
      address = "10.0.0.100"
      port = 22
      name = "pve-node1"
    }
  }
}
```
Terraform will automatically pick up the token from the environment variable.

---

## 🛠️ Phase 3: Cluster Formation & Optimization
*   **Create Cluster:** Node 1 UI > `Datacenter` > `Cluster` > `Create Cluster` (Name: `PROX-LAB`).
*   **Join Cluster:** Copy `Join Information` from Node 1. On Node 2 & 3 UI > `Join Cluster` > Paste Info.

---

##  Phase 4: Proxmox Shared Storage (Ceph)
Ceph provides a resilient, distributed storage backend directly within Proxmox, ideal for live migrations and high availability.

### 1. Install Ceph
From the Proxmox UI on **one node**:
1.  Go to `Datacenter` -> `Ceph`.
2.  Click `Install Ceph`. Choose the `Reef` version.
3.  Wait for the installation to complete across all nodes.

### 2. Create Monitors and Managers
1.  In the `Ceph` tab for each node, create a `Monitor`.
2.  In the `Ceph` tab for each node, create a `Manager`.
3.  Your Ceph status should eventually show `HEALTH_OK`.

### 3. Create OSDs (Object Storage Daemons)
The Proxmox GUI is designed to take a whole, empty disk and automatically partition and manage it as an OSD. The following steps reflect this simplified, standard workflow.

For each of the three Proxmox nodes:
1.  **Attach a new disk** to the VM in your hypervisor (e.g., VMware Workstation). Set its type to **SCSI**. Do not partition or format it.
2.  In the VM's BIOS/UEFI settings, ensure the **OS disk is the primary boot device**, not the new empty SCSI disk.
3.  Power on the VM.
4.  In the Proxmox Web UI, navigate to the `Node` -> `Disks` tab. You should see the new disk appear as an unused device (e.g., `/dev/sdb`).
5.  Go to the `Node` -> `Ceph` -> `OSD` tab.
6.  Click `Create: OSD`. The new, empty disk should now be available in the "Disk" dropdown menu.
7.  Select the disk and click `Create`.
8.  Repeat for all three nodes.

### 4. Create Ceph Pool

Before creating a pool, it's important to determine the correct number of Placement Groups (PGs). This is a critical setting for Ceph's performance and data distribution.

#### 4.1. Calculate Placement Groups (PGs)
The official formula for a starting number of PGs is:

`(Total Number of OSDs * 100) / Replica Size`

The result should then be rounded up to the nearest power of 2 (e.g., 16, 32, 64, 128, 256).

**For your 3-OSD lab cluster:**
*   `(3 OSDs * 100) / 3 replicas = 100`
*   The nearest power of 2 greater than or equal to 100 is **128**.

However, for very small clusters (fewer than 5 OSDs), the official Ceph documentation recommends starting with a lower value like **32** or **64** to conserve resources. We will use **32** for this lab setup. As you add more OSDs in the future, you can increase this value.

#### 4.2. Create the Pool
1.  **Navigate:** Go to a `Node` -> `Ceph` -> `Pools` and click `Create`.
2.  **Fill in the details:**
    -   **Name:** `k8s-storage`
    -   **Placement Groups:** `32` (Our calculated value for a small lab)
    -   **Size:** `3` / **Min. Size:** `2`
    -   Click `Create`.

#### 4.3. Add the Pool as RBD Storage
RBD stands for **RADOS Block Device**. This is the service within Ceph that provides reliable, distributed, and high-performance block storage volumes—essentially, virtual hard disks. By adding your Ceph pool as an RBD storage provider in Proxmox, you are making it available as a backend where you can create and store VM and container disk images.

1.  **Navigate:** Go to `Datacenter` -> `Storage` and click `Add: RBD`.
2.  **Fill in the details:**
    -   **ID:** `k8s-vm-disks` (A friendly name for this storage in Proxmox)
    -   **Pool:** `k8s-storage`
    -   **Content:** `Disk image`
    -   Click `Add`.

### 5. Create CephFS
CephFS provides a POSIX-compliant filesystem that can be mounted by multiple hosts simultaneously. This is useful for shared storage that isn't block-based, like for container shared volumes or general file storage.

1.  **Create Metadata Servers (MDS):**
    CephFS requires at least one Metadata Server.
    -   Navigate to a `Node` -> `Ceph` -> `CephFS`.
    -   Click `Create`.
    -   A new `pve-fs` filesystem will be created, and an MDS will be started on the current node.

2.  **Add CephFS Storage to Proxmox:**
    -   Navigate to `Datacenter` -> `Storage` -> `Add: CephFS`.
    -   **ID:** `shared-fs` (A friendly name)
    -   **Ceph FS:** `pve-fs`
    -   **Content:** Select all content types (`Disk image`, `ISO image`, `Container template`, `VZDump backup file`, `Container`).
    -   Click `Add`.

---

## Next Steps: Kubernetes Setup
With the Proxmox VE cluster and Ceph shared storage fully configured, the infrastructure is now ready for a Kubernetes deployment.

Please proceed to the [RKE2 & Kubernetes on Proxmox Guide](./RKE2-setup.md) for detailed instructions on deploying RKE2, configuring networking with MetalLB, and launching your first application.

---

## 🧹 Phase 4: pve Cluster Cleanup
If you need to reset or troubleshoot a broken pve cluster, these commands will force-remove the cluster configuration from a node, allowing it to be re-initialized.

**Run these commands on the node you want to remove from the cluster:**
```bash copy
systemctl stop pve-cluster corosync
pmxcfs -l
rm /etc/corosync/*
rm /etc/pve/corosync.conf
killall pmxcfs
systemctl start pve-cluster
```

---

## 🩺 Appendix A: Ceph Troubleshooting

### Problem: `HEALTH_WARN` with "pgs inactive"
After creating your first pool, it's common to see a health warning like `Reduced data availability: XXX pgs inactive`. This happens because the pool requires a minimum number of OSDs to be active (defined by `min_size`, default is 2), and there aren't enough OSDs available yet to meet this requirement.

**Run these diagnostic commands on a Proxmox node shell:**

```bash copy
# 1. Check the overall Ceph status
ceph status

# 2. Verify that your OSDs are up and in the cluster
# You should see one OSD for each of your nodes, and the status should be "up".
ceph osd tree

# 3. Check the replica size of your pool
# The 'size' is the total number of replicas (e.g., 3).
# The 'min_size' is the minimum required to allow I/O (e.g., 2).
ceph osd pool get k8s-storage size
ceph osd pool get k8s-storage min_size
```

### Solution: Adjust Pool Size for Your Cluster
If you only have one or two OSDs running, you must tell the pool it's okay to run with fewer replicas.

**⚠️ WARNING:** Reducing the replica count lowers data redundancy. This is acceptable for a temporary lab setup but not for production.

```bash
# --- If you have only ONE OSD running ---
# This allows the cluster to become active with a single copy of the data.
ceph osd pool set k8s-storage size 1
ceph osd pool set k8s-storage min_size 1

# --- If you have only TWO OSDs running ---
# This allows the cluster to become active with two copies of the data.
ceph osd pool set k8s-storage size 2
ceph osd pool set k8s-storage min_size 1 # min_size must be less than size
```

After running the appropriate command, the Ceph status should transition from `HEALTH_WARN` to `HEALTH_OK` within a minute or two as the placement groups become active. Once you add more OSDs to the cluster, you should set the size back to 3.

```bash
# Set back to default after adding a third OSD
ceph osd pool set k8s-storage size 3
ceph osd pool set k8s-storage min_size 2
```