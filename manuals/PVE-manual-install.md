# 📋 Proxmox VE — Manual Install Supplement

This guide covers all steps that apply **only to the graphical (manual) installer path**.

If you are using the automated **AIS path**, refer to [PVE-setup.md](./PVE-setup.md) instead — you can skip this file entirely.

Follow each step in order. Each section ends with a **➡️ Rejoin** note pointing you back to the right place in the main guide.

---

## Step 1 — Create the Hyper-V VMs

Open PowerShell as an **Administrator** from the `pve-lab-stack/` directory:

```powershell
.\scripts\create-pve-nodes.ps1
```

Because no AIS ISOs exist yet, the script will fall back to the OEM ISO (`$oemImagePath`) for all three nodes.

Before running, verify these variables at the top of `scripts/create-pve-nodes.ps1`:
- `$proxmoxVersion` (must match the OEM/AIS ISO version you prepared).
- `$vmGeneration`:
  - `2` for Gen2 UEFI path.
  - `1` for compatibility on hosts where Proxmox 9.2 installer ISO is not detected on Gen2.
- Paths and switch names: `$vmPath`, `$vmCephPath`, `$oemImagePath`, `$switchName`.

➡️ **Continue with Step 2 below.**

---

## Step 2 — Run the Graphical Installer

Boot each VM from the attached OEM ISO and follow the on-screen wizard.

**Network config to enter for each node:**

| Field | pve-node1 | pve-node2 | pve-node3 |
|:---|:---|:---|:---|
| **Hostname** | `pve-node1.lab.local` | `pve-node2.lab.local` | `pve-node3.lab.local` |
| **IP Address** | `10.0.0.100/24` | `10.0.0.101/24` | `10.0.0.102/24` |
| **Gateway** | `10.0.0.138` | `10.0.0.138` | `10.0.0.138` |
| **DNS** | `10.0.0.138` | `10.0.0.138` | `10.0.0.138` |

Complete the wizard and reboot. Access the Web UI at `https://10.0.0.10<N>:8006`.

➡️ **Continue with Step 3 below.**

---

## Step 3 — Configure SSH Access

Copy your SSH public key to each node so you can log in without a password.

### For Windows Hosts

Open PowerShell on your Windows machine.

**1. Generate SSH Key** (skip if you already have one):

```powershell copy
ssh-keygen -t rsa -b 4096
```

Accept the default file location and optionally add a passphrase.

**2. Copy Public Key to each Proxmox node:**

This command appends your public key to the `authorized_keys` file on the node. You will be prompted for the node's root password.

```powershell copy
$key = Get-Content "$env:USERPROFILE\.ssh\id_rsa.pub"
ssh root@pve-node1 "mkdir -p ~/.ssh && echo `"$key`" >> ~/.ssh/authorized_keys && chmod 700 ~/.ssh && chmod 600 ~/.ssh/authorized_keys"
```

*Repeat for `pve-node2` and `pve-node3`.*

### For macOS & Linux Hosts

Open a terminal. You will be prompted for the root password for each node.

```bash copy
ssh-copy-id root@pve-node1
ssh-copy-id root@pve-node2
ssh-copy-id root@pve-node3
```

### Verify Access

```bash copy
ssh root@pve-node<#>
```

➡️ **Rejoin the main guide at [Phase 2.1: Configure Local Hosts File](./PVE-setup.md#-phase-21-configure-local-hosts-file).**

---

## Step 4 — System & Repository Configuration

After a manual installation, switch from the enterprise repositories to the non-subscription ones to avoid errors and keep your system up-to-date.

### Run Repository Setup Script

Run these steps on **each** Proxmox node.

**1. Copy the script to the node**

From your host machine (replace `pve-node<#>` with the node name):

```bash
scp scripts/setup-apt-sources.sh root@pve-node<#>:/root/
```

**2. Connect to the node and run the script**

```bash
ssh root@pve-node<#>
chmod +x /root/setup-apt-sources.sh
/root/setup-apt-sources.sh
```

➡️ **Rejoin the main guide at [Phase 2.4: Cluster Formation](./PVE-setup.md#️-phase-24-cluster-formation--optimization).**

---

## Step 5 — I/O Scheduler *(before creating Ceph OSDs)*

Ceph performance on SSDs is heavily affected by the Linux I/O scheduler. The default `mq-deadline` adds unnecessary latency. Set it to `none` (no-op) on the OSD data disk on every node **before** creating OSDs.

Run this on **each** Proxmox node shell:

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

➡️ **Continue with Step 7 below.**

---

## Step 6 — WAL/DB Partitioning *(before creating Ceph OSDs)*

Create the WAL and DB partitions on `/dev/sdc` — the dedicated 48 GiB WAL/DB disk that `create-pve-nodes.ps1` already added to each VM.

Run on **each** node shell:

```bash
# Confirm the disk is present and empty
lsblk /dev/sdc

# Create a 4 GiB WAL partition and a 40 GiB DB partition
wipefs -a /dev/sdc
sfdisk /dev/sdc <<'EOF'
label: gpt
start=2048,    size=8388608,  name="wal"
start=8390656, size=83886080, name="db"
EOF

# Force kernel to re-read the partition table
blockdev --rereadpt /dev/sdc
udevadm settle

# Verify — expect sdc1 (~4G) and sdc2 (~40G)
lsblk /dev/sdc
```

➡️ **Continue with Step 7 below.**

---

## Step 7 — Proxmox Shared Storage (Ceph)

Use this step only if you want to manage Ceph manually from the Proxmox UI before or alongside the Talos/Kubernetes workflow.

Ceph provides a resilient, distributed storage backend directly within Proxmox, ideal for live migrations and high availability.

### 7.1. Install Ceph

> ⚠️ **Important:** The `Datacenter -> Ceph` wizard only installs Ceph on the node you are currently logged into. You must repeat the install step individually on each node.

**On each node (pve-node1, pve-node2, pve-node3):**
1.  In the left tree, select the **node** (not Datacenter).
2.  Go to `Node` -> `Ceph`.
3.  Click `Install Ceph`.
4.  In the installation wizard:
  - **Version:** Choose `Squid`.
  - **Repository:** Select `No-Subscription` (not Enterprise).
5.  Wait for the installation to complete, then repeat on the next node.

#### Post-install Network Configuration (first node only)

After Ceph is installed on **pve-node1**, the wizard continues to network configuration. Fill in the following:

| Field | Value |
|:---|:---|
| **Public Network (CIDR)** | Select `10.0.0.0/24` from the dropdown (this is the pve-node1 NIC CIDR) |
| **Cluster Network (CIDR)** | Select the same `10.0.0.0/24` from the dropdown (or a dedicated cluster network if you have one) |

> This step auto-populates the `public network` and `cluster network` settings in `/etc/ceph/ceph.conf` across all clustered nodes, so you don't have to configure it manually on each one.

### 7.2. Create Monitors and Managers
1.  In the `Ceph` tab for each node, create a `Monitor`.
2.  In the `Ceph` tab for each node, create a `Manager`.
3.  Your Ceph status should eventually show `HEALTH_OK`.

### 7.3. Create OSDs (Object Storage Daemons)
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

#### 7.3.1. Attach and Prepare the OSD Disk
For each of the three Proxmox nodes:
1.  **Attach a new disk** to the VM in your hypervisor. Set its type to **SCSI**. Do not partition or format it.
2.  In the VM's BIOS/UEFI settings, ensure the **OS disk is the primary boot device**, not the new empty SCSI disk.
3.  Power on the VM.
4.  In the Proxmox Web UI, navigate to the `Node` -> `Disks` tab. The new disk appears as an unused device (`/dev/sdb`).

#### 7.3.2. Create the OSD with WAL + DB on the dedicated WAL/DB disk

The `create-pve-nodes.ps1` script already creates a dedicated **48 GiB WAL/DB disk** (`/dev/sdc`) on each VM alongside the OS disk (`/dev/sda`) and Ceph data disk (`/dev/sdb`). You just need to partition it before creating the OSD.

**Step 1 — Create WAL and DB partitions on `/dev/sdc`**

You already completed the scheduler and partitioning prerequisites in Steps 5 and 6.

**Step 2 — Create the OSD via the GUI**

1. In the left tree, select the **node**.
2. Go to `Node` → `Ceph` → `OSD` → click **Create OSD**.
3. In the dialog:
   - **OSD Disk:** select `/dev/sdb` (the QLC SSD data disk)
   - **DB Disk:** select `/dev/sdc2` (the DB partition just created)
   - **WAL Disk:** select `/dev/sdc1` (the WAL partition just created)
4. Click **Create**.

Repeat Steps 1 and 2 on each node.

> **💡 Why separate WAL + DB disks?**
> BlueStore splits OSD metadata into two latency-sensitive components:
> - **WAL (Write-Ahead Log):** Crash-consistency journal for small random writes — needs very low latency, tiny capacity (~1 GiB).
> - **DB (RocksDB metadata store):** Stores object placement, checksums, and allocation maps — every read and write touches it. Ideal size is ~4% of OSD capacity.
>
> On QLC SSDs (e.g., Samsung 860/870 QVO), co-locating WAL+DB with the data causes severe write contention. Placing them on `/dev/sda` (the faster NVMe OS disk) avoids this.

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

#### 7.3.3. Tune BlueStore Cache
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

#### 7.3.4. Verify OSD Performance
After creating OSDs, check commit latency. Values above 50ms indicate a storage performance problem:
```bash
ceph osd perf
# Look at the 'commit_latency_ms' column — should be < 20ms ideally
```

You can also run a quick raw disk benchmark directly on the OSD data path:
```bash
# Install fio if not present
apt-get install -y fio

# Replace /var/lib/ceph/osd/ceph-0 with your OSD mount path
fio --rw=write --ioengine=sync --fdatasync=1 \
  --directory=/var/lib/ceph/osd/ceph-0 \
  --size=100m --bs=2300 --name=etcd-ceph-test
```

> **Reading the output — where to look:**
>
> Ignore the `write: IOPS=...` and `BW=...` lines — those are raw throughput, not the relevant metric.
>
> The number that matters is under **`fsync/fdatasync/sync_file_range` → `sync`**:
> ```
> sync (nsec): avg=73.42
> 99.99th = 6688 nsec ≈ 0.007 ms   ← this is what Ceph and etcd actually wait on
> ```
> | Result | Meaning |
> |:---|:---|
> | `avg sync < 2 ms` | Ideal — NVMe or fast SSD |
> | `avg sync 2–10 ms` | Acceptable for a lab |
> | `avg sync > 10 ms` | Problem — Ceph and etcd will see timeouts |

### 7.4. Create Ceph Pool

Before creating a pool, it's important to determine the correct number of Placement Groups (PGs). This is a critical setting for Ceph's performance and data distribution.

#### 7.4.1. Calculate Placement Groups (PGs)
The official formula for a starting number of PGs is:

`(Total Number of OSDs * 100) / Replica Size`

The result should then be rounded up to the nearest power of 2 (e.g., 16, 32, 64, 128, 256).

**For your 3-OSD lab cluster:**
*   `(3 OSDs * 100) / 3 replicas = 100`
*   The nearest power of 2 greater than or equal to 100 is **128**.

However, for very small clusters (fewer than 5 OSDs), the official Ceph documentation recommends starting with a lower value like **32** or **64** to conserve resources. We will use **32** for this lab setup. As you add more OSDs in the future, you can increase this value.

#### 7.4.2. Create the Pool
1.  **Navigate:** Go to a `Node` -> `Ceph` -> `Pools` and click `Create`.
2.  **Fill in the details:**
  -   **Name:** `k8s-storage`
  -   **Placement Groups:** `32` (our calculated value for a small lab)
  -   **Size:** `3` / **Min. Size:** `2`
  -   Click `Create`.

#### 7.4.3. Add the Pool as RBD Storage
RBD stands for **RADOS Block Device**. This is the service within Ceph that provides reliable, distributed, and high-performance block storage volumes—essentially, virtual hard disks. By adding your Ceph pool as an RBD storage provider in Proxmox, you are making it available as a backend where you can create and store VM and container disk images.

1.  **Navigate:** Go to `Datacenter` -> `Storage` and click `Add: RBD`.
2.  **Fill in the details:**
  -   **ID:** `k8s-vm-disks` (a friendly name for this storage in Proxmox)
  -   **Pool:** `k8s-storage`
  -   **Content:** `Disk image`
  -   Click `Add`.

### 7.5. Create CephFS
CephFS provides a POSIX-compliant filesystem that can be mounted by multiple hosts simultaneously. This is useful for shared storage that isn't block-based, like for container shared volumes or general file storage.

1.  **Create Metadata Servers (MDS):**
  CephFS requires at least one Metadata Server.
  -   Navigate to a `Node` -> `Ceph` -> `CephFS`.
  -   Click `Create`.
  -   A new `shared-fs` filesystem will be created, and an MDS will be started on the current node.

2.  **Add CephFS Storage to Proxmox:**
  -   Navigate to `Datacenter` -> `Storage` -> `Add: CephFS`.
  -   **ID:** `shared-fs` (a friendly name)
  -   **Ceph FS:** `shared-fs`
  -   **Content:** Select all content types (`Backup`, `ISO image`, `Container template`, `Snippets`, `Import`).
  -   Click `Add`.

➡️ **Rejoin the main guide at [Phase 2.5: Terraform Provider Credentials](./PVE-setup.md#-phase-25-terraform-provider-credentials).**
