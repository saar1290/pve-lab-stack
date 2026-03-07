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

### 3. VM Hardware Specifications

> **Note:** The VMs are created by running `scripts/create-pve-nodes.ps1` in Phase 2, after you choose your installation method. The script attaches the correct ISO automatically depending on whether you chose AIS or the manual installer.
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

## � Phase 1.5: Generate SSH Key (Prerequisite for AIS)

Before generating the AIS ISOs, you need an SSH public key. The AIS answer files (`pve-ais/pve-node<N>.toml`) embed the public key under `root-ssh-keys` so that passwordless root access works from first boot — no manual key-copy step required after install.

**If you already have a key at `~/.ssh/id_ed25519.pub` (or `id_rsa.pub`), skip to the next step.**

### Windows (PowerShell)

```powershell copy
ssh-keygen -t ed25519 -C "your@email.com"
# Accept the default path. Optionally add a passphrase.

# Print the public key — you'll paste this into the .toml files
Get-Content "$env:USERPROFILE\.ssh\id_ed25519.pub"
```

### macOS & Linux

```bash copy
ssh-keygen -t ed25519 -C "your@email.com"
# Accept the default path. Optionally add a passphrase.

# Print the public key
cat ~/.ssh/id_ed25519.pub
```

### Update the answer files

Open each `pve-ais/pve-node<N>.toml` and replace (or add) the value under `root-ssh-keys` with your public key:

```toml
root-ssh-keys = [
    "ssh-ed25519 AAAA... your@email.com"
]
```

> The key is already present in the provided answer files with an example value. Replace it with your own before running `generate-ais-image.sh`.

---

## �💿 Phase 2: Proxmox VE Installation

There are two ways to install Proxmox VE on the nodes. **Option A (AIS)** is the recommended automated path — it uses a pre-generated answer-file ISO that installs without any user interaction. **Option B** covers the standard graphical installer if you prefer a manual setup.

---

### Option A: Automated Install (AIS) — Recommended

The Proxmox Auto Install Assistant (`proxmox-auto-install-assistant`) injects an answer file into the OEM ISO so the installer runs fully unattended. The per-node answer files live in `pve-ais/` and the generation script in `scripts/generate-ais-image.sh`.

#### Step 1 — Generate the AIS ISOs (run once from WSL or Linux)

```bash
# From the pve-lab-stack/ directory
bash scripts/generate-ais-image.sh
```

The script will:
1. Install `proxmox-auto-install-assistant` from the Proxmox apt repo (if not already present).
2. Download the OEM ISO to `pve-ais-image/` (if not already present).
3. Produce one ISO per node: `pve-ais-image/pve-node1_<version>.iso`, `pve-node2_…`, `pve-node3_…`.

#### Step 2 — Create the Hyper-V VMs

Now run the PowerShell script. It will create each VM and automatically attach the per-node AIS ISO from `pve-ais-image/`. If no AIS ISO is found for a node it falls back to the OEM ISO.

Open PowerShell as an **Administrator** from the `pve-lab-stack/` directory:
```powershell
.\scripts\create-pve-nodes.ps1
```

> Before running, verify the path variables at the top of the script (`$vmPath`, `$vmCephPath`, `$aisImageDir`, `$switchName`) match your environment.

#### Step 3 — Boot and wait

Start each VM. The installer runs silently with the settings from the answer file:

| Node | FQDN | IP |
|:---|:---|:---|
| pve-node1 | `pve-node1.lab.local` | `10.0.0.100` |
| pve-node2 | `pve-node2.lab.local` | `10.0.0.101` |
| pve-node3 | `pve-node3.lab.local` | `10.0.0.102` |

The node will reboot automatically when done. Access the Web UI at `https://10.0.0.10<N>:8006`.

> **Customising the answer files:** Edit `pve-ais/pve-node<N>.toml` before running the generation script. Re-run the script after any change to rebuild the ISOs.

---

### Option B: Manual Graphical Install

#### Step 1 — Create the Hyper-V VMs

Open PowerShell as an **Administrator** from the `pve-lab-stack/` directory:
```powershell
.\scripts\create-pve-nodes.ps1
```

Because no AIS ISOs exist yet, the script will fall back to the OEM ISO (`$oemImagePath`) for all three nodes.

> Before running, verify the path variables at the top of the script (`$vmPath`, `$vmCephPath`, `$oemImagePath`, `$switchName`) match your environment.

#### Step 2 — Run the graphical installer

Boot each VM from the attached OEM ISO and follow the on-screen wizard.

**Network config to enter for each node:**

| Field | pve-node1 | pve-node2 | pve-node3 |
|:---|:---|:---|:---|
| **Hostname** | `pve-node1.lab.local` | `pve-node2.lab.local` | `pve-node3.lab.local` |
| **IP Address** | `10.0.0.100/24` | `10.0.0.101/24` | `10.0.0.102/24` |
| **Gateway** | `10.0.0.138` | `10.0.0.138` | `10.0.0.138` |
| **DNS** | `10.0.0.138` | `10.0.0.138` | `10.0.0.138` |

Complete the wizard and reboot. Access the Web UI at `https://10.0.0.10<N>:8006`.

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

> **AIS users:** Your SSH public key was already embedded in the answer files during Phase 1.5, so root access works from first boot. Skip straight to [Verify Access](#verify-access) to confirm, then continue.
>
> **Manual install users:** Follow the steps below to copy your public key to each node after installation.

### For Windows Hosts (Manual install only)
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

### For macOS & Linux Hosts (Manual install only)
Open a terminal on your local machine. You will be prompted for the root password for each node.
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

## ⚙️ Phase 2.3: System & Repository Configuration *(Manual install only)*

> **AIS users:** The first-boot script embedded in your AIS ISO already handles repository configuration automatically. Skip this phase.

After a manual installation, switch from the enterprise repositories to the non-subscription ones to avoid errors and keep your system up-to-date.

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
The Proxmox GUI is designed to take a whole, empty disk and automatically partition and manage it as an OSD.

> **💡 Disk Layout in This Lab**
>
> Hyper-V presents all disks as SCSI regardless of the physical disk type. The actual disk assignment in this setup is:
>
> | Device | Physical type | Role |
> |:---|:---|:---|
> | `/dev/sda` | NVMe SSD (PVE OS disk) | WAL + DB (fast metadata) |
> | `/dev/sdb` | QLC SSD (Samsung 860 QVO) | OSD data disk |
>
> The PVE OS disk (`/dev/sda`) is NVMe under the hood and is the fastest device available — ideal for hosting the WAL and DB. We carve out a small partition from its free space for this purpose.

#### 3.1. Attach and Prepare the OSD Disk
For each of the three Proxmox nodes:
1.  **Attach a new disk** to the VM in your hypervisor (e.g., VMware Workstation). Set its type to **SCSI**. Do not partition or format it.
2.  In the VM's BIOS/UEFI settings, ensure the **OS disk is the primary boot device**, not the new empty SCSI disk.
3.  Power on the VM.
4.  In the Proxmox Web UI, navigate to the `Node` -> `Disks` tab. The new disk appears as an unused device (`/dev/sdb`).

#### 3.2. Set the I/O Scheduler *(Manual install only)*

> **AIS users:** The first-boot script already configures the I/O scheduler and all OSD performance tuning automatically. Skip to [3.3](#33-create-the-osd-with-wal--db-on-the-nvme-pve-disk).

Ceph performance on SSDs is heavily affected by the Linux I/O scheduler. The default `mq-deadline` adds unnecessary latency. Set it to `none` (no-op) on the OSD data disk on every node **before** creating OSDs.

Run this on each Proxmox node shell:
```bash
# Apply immediately to the OSD data disk
echo "none" > /sys/block/sdb/queue/scheduler

# Verify
cat /sys/block/sdb/queue/scheduler
# Expected output: [none] mq-deadline

# Make persistent across reboots via a udev rule (covers all non-rotational disks)
echo 'ACTION=="add|change", KERNEL=="sd[a-z]", ATTR{queue/rotational}=="0", ATTR{queue/scheduler}="none"' \
  > /etc/udev/rules.d/60-ssd-scheduler.rules
udevadm control --reload-rules
```

#### 3.3. Create the OSD with WAL + DB on the NVMe (PVE) Disk
**Do not use the GUI for this step** — the GUI does not expose WAL/DB device options. Use `pveceph` from the shell so WAL and DB are placed on `/dev/sda` (the NVMe PVE disk) for maximum performance.

> **💡 WAL and DB — What they are:**
> BlueStore (Ceph's storage backend) splits OSD metadata into two latency-sensitive components:
> - **WAL (Write-Ahead Log):** A crash-consistency journal for small random writes. Needs very low latency, very small capacity (~1 GiB is enough).
> - **DB (RocksDB metadata store):** Stores all object placement, checksums, and allocation maps. Every read and write touches it first. Ideal size is ~4% of OSD capacity (e.g., ~30–40 GiB for a 1 TB OSD).
>
> On QLC SSDs (e.g., Samsung 860/870 QVO), co-locating WAL+DB with the data causes severe contention because the constant tiny random writes of WAL/DB compete with data I/O on the same slow QLC cells.

Run on each Proxmox node shell:
```bash
# /dev/sdb  = OSD data disk (QLC SSD, Samsung 860 QVO)
# /dev/sda  = WAL+DB device (NVMe PVE OS disk — presented as SCSI by Hyper-V)
pveceph osd create /dev/sdb \
  --db-dev /dev/sda \
  --db-dev-size 30 \
  --wal-dev /dev/sda \
  --wal-dev-size 1
```

> ⚠️ `pveceph` will create partitions on `/dev/sda` in the free space after the OS partition. It will **not** touch the existing PVE OS partitions. Verify free space first with `lsblk -f /dev/sda`.

After creating all three OSDs, set the correct **device class** so Ceph knows the OSD data disks are `ssd` (not `hdd`). Ceph auto-detects this for NVMe but may misclassify SCSI-presented SSDs:

```bash
# Run once from any node after all OSDs are up
# List OSDs and their current class
ceph osd tree

# If class shows 'hdd' instead of 'ssd', fix it:
ceph osd crush rm-device-class osd.<id>
ceph osd crush set-device-class ssd osd.<id>

# Verify
ceph osd tree
# The 'CLASS' column should show 'ssd' for all OSD disks
```

Repeat for all three nodes.

#### 3.5. Tune BlueStore Cache
Increase the RAM BlueStore allocates for its metadata cache. The default is too low for SSDs. Run on each node **after** OSDs are created:

```bash
ceph config set osd bluestore_cache_size_ssd 3221225472   # 3 GiB per OSD
ceph config set osd bluestore_cache_meta_ratio 0.4
ceph config set osd bluestore_cache_kv_ratio 0.4

# Restart OSDs to apply (one at a time to avoid data unavailability)
systemctl restart ceph-osd@<osd-id>
```

To find your OSD IDs:
```bash
ceph osd ls
```

#### 3.6. Verify OSD Performance
After creating OSDs, check commit latency. Values above 50ms indicate a storage performance problem:
```bash
ceph osd perf
# Look at the 'commit_latency_ms' column — should be < 20ms ideally
```

You can also run a quick raw disk benchmark directly on the OSD data path:
```bash
# Replace /var/lib/ceph/osd/ceph-0 with your OSD mount path
fio --rw=write --ioengine=sync --fdatasync=1 \
    --directory=/var/lib/ceph/osd/ceph-0 \
    --size=100m --bs=2300 --name=etcd-ceph-test
# Results > 10ms mean Ceph and etcd WILL experience latency issues
# Results < 2ms are ideal
```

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