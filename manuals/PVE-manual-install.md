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

> Before running, verify the path variables at the top of the script (`$vmPath`, `$vmCephPath`, `$oemImagePath`, `$switchName`) match your environment.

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

➡️ **Rejoin the main guide at [Phase 3.3: Create the OSD](./PVE-setup.md#33-create-the-osd-with-wal--db-on-the-dedicated-waldb-disk).**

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

➡️ **Rejoin the main guide at [Phase 3.3 Step 2: Create the OSD via the GUI](./PVE-setup.md#step-2--create-the-osd-via-the-gui).**
