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
*   Ensure you have downloaded the Proxmox VE ISO.
*   Open the `scripts/create-pve-nodes.ps1` file.
*   Update the `$vmPath`, `$vmCephPath`, `$isoPath`, and `$switchName` variables at the top of the script to match your environment.

**Run the script:**
Open PowerShell as an Administrator and execute the script:
```powershell
.\scripts\create-pve-nodes.ps1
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
*   **Hostname:** `pve-node1.lab.local`
*   **IP Address:** `10.0.0.100`
*   **Gateway:** `10.0.0.138`
*   **DNS Server:** `10.0.0.138`

Complete installation and access the Web UI at: `https://10.0.0.100:8006`

---

## � Phase 2.1: Configure Local Hosts File
Before setting up SSH, it's highly recommended to add the Proxmox nodes to your local machine's `hosts` file. This allows you to connect using friendly names (like `pve-node1`) instead of IP addresses.

### For Windows Hosts
Open PowerShell as an **Administrator** and run the following commands to append the entries:
```powershell
$hostsPath = "$env:windir\System32\drivers\etc\hosts"
Add-Content -Path $hostsPath -Value "10.0.0.100`tpve-node1"
Add-Content -Path $hostsPath -Value "10.0.0.101`tpve-node2"
Add-Content -Path $hostsPath -Value "10.0.0.102`tpve-node3"
```

### For macOS & Linux Hosts
Open a terminal and use `sudo` to append the entries to your `/etc/hosts` file:
```bash
echo "10.0.0.100 pve-node1" | sudo tee -a /etc/hosts
echo "10.0.0.101 pve-node2" | sudo tee -a /etc/hosts
echo "10.0.0.102 pve-node3" | sudo tee -a /etc/hosts
```

---

## 📸 Phase 2.2: Configure Host SSH Access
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
ssh root@pve-node1 "mkdir -p ~/.ssh && echo `"$key`" >> ~/.ssh/authorized_keys && chmod 700 ~/.ssh && chmod 600 ~/.ssh/authorized_keys"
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
ssh-copy-id root@pve-node1
ssh-copy-id root@pve-node2
ssh-copy-id root@pve-node3
```

### Verify Access
You should now be able to SSH into the Proxmox node from your host machine without a password.
```bash copy
ssh root@pve-node<#>
```

---

## ⚙️ Phase 2.3: System & Repository Configuration
After installation, it's crucial to switch from the enterprise repositories to the non-subscription ones to avoid errors and keep your system up-to-date.

### Run Repository Setup Script
Instead of running commands one-by-one, use the provided script to handle the repository changes. Run these steps on each Proxmox node.

**1. Copy the Script to the Node**
From your host machine, copy the `setup-apt-sources.sh` script to the Proxmox node using `scp` (replace `pve-node<#>` with node name):
```bash
scp scripts/setup-apt-sources.sh root@pve-node<#>:/root/
```

**2. Connect to the Node and Run the Script**
SSH into the node, make the script executable, and run it:
```bash
ssh root@pve-node<#>
chmod +x /root/setup-apt-sources.sh
/root/setup-apt-sources.sh
```

---

## 🛠️ Phase 2.4: Cluster Formation & Optimization
*   **Create Cluster:** Node 1 UI > `Datacenter` > `Cluster` > `Create Cluster` (Name: `PROX-LAB`).
*   **Join Cluster:** Copy `Join Information` from Node 1. On Node 2 & 3 UI > `Join Cluster` > Paste Info.

### (Optional) Maximize Network Speed (Jumbo Frames / MTU 9000)
If you have a 5Gbps or 10Gbps network end-to-end, enabling Jumbo Frames will massively improve throughput and reduce CPU overhead. **This strictly requires that your physical network switch and cables support Jumbo Frames.**

**1. Windows Host Setup (Physical NIC & Hyper-V vSwitch):**
1. Right-click your physical Network Adapter in Windows (`ncpa.cpl`) > **Properties** > **Configure** > **Advanced**.
2. Find **Jumbo Packet** (or Jumbo Frame) and set the value to **9014 Bytes** (or 9000). Click OK. *(Your connection will briefly drop).*
3. Open an Elevated PowerShell (Run as Administrator) and apply it to the Hyper-V virtual switch:
   ```powershell
   Set-NetIPInterface -InterfaceAlias "vEthernet (Proxmox)" -AddressFamily IPv4 -NlMtuBytes 9000
   ```

**2. Proxmox Node Setup:**
For **each** Proxmox Node in your cluster:
1. Open the Proxmox Web UI, select the node, and go to **Network**.
2. Double-click the physical interface (e.g., `eth0` or `enp0s18`), change **MTU** to `9000`, and click OK.
3. Double-click the bridge `vmbr0`, change **MTU** to `9000`, and click OK.
4. Click **Apply Configuration** at the top.

*You can verify this is working from your Windows side by pinging a Proxmox node with an unfragmented 8972-byte packet: `ping 10.0.0.100 -f -l 8972`*

---

## 🤖 Phase 2.5: Configure Terraform API Access (Optional)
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

**5. Set Terraform Environment Variable:**
To use the token, set it as a persistent environment variable. This is more secure than hardcoding it in your `.tf` files.

**On Windows (PowerShell):**
Open a new PowerShell terminal and run the following command, replacing the example token with your own. This sets the variable permanently for your user account.
```powershell copy
[System.Environment]::SetEnvironmentVariable("PROXMOX_VE_API_TOKEN", "terraform@pve!terraform-token=2a1b3c4d-5e6f-7a8b-9c0d-1e2f3a4b5c6d", "User")
```
**IMPORTANT:** You must **restart your terminal or VS Code** for this change to take effect.

To verify the variable was set, open a **new** PowerShell terminal and run:
```powershell copy
echo $env:PROXMOX_VE_API_TOKEN
```
You should see your token printed to the console.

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

##  Phase 3: Proxmox Shared Storage (Ceph)
Ceph provides a resilient, distributed storage backend directly within Proxmox, ideal for live migrations and high availability.

### 1. Install Ceph
From the Proxmox UI on **one node**:
1.  Go to `Datacenter` -> `Ceph`.
2.  Click `Install Ceph`. Choose the `Squid` version.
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
    -   A new `shared-fs` filesystem will be created, and an MDS will be started on the current node.

2.  **Add CephFS Storage to Proxmox:**
    -   Navigate to `Datacenter` -> `Storage` -> `Add: CephFS`.
    -   **ID:** `shared-fs` (A friendly name)
    -   **Ceph FS:** `shared-fs`
    -   **Content:** Select all content types (`Backup`, `ISO image`, `Container template`, `Snippets`, `Import`).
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