#! /bin/bash

# First on boot script for the AIS lab.
LOG="/var/log/ais-first-boot.log"
exec > >(tee -a "$LOG") 2>&1
echo "=== AIS first-boot script started: $(date) ==="

# APT sources setup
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
# Ensure the Proxmox kernel meta-package is present so apt keeps delivering current kernels
apt-get install -y proxmox-default-kernel

echo "Repository configuration complete."

# NTP / Chrony setup
# Ceph monitors require clocks within 50ms of each other. Without reliable NTP,
# clock skew on mon nodes causes HEALTH_WARN (and eventually HEALTH_ERR).
echo "=== Configuring chrony NTP: $(date) ==="
apt-get install -y chrony

# Hyper-V exposes a time-sync integration service that can fight with chrony.
# Disable it so chrony is the sole time source.
VMBUS_UTIL_PATH=$(find /sys/bus/vmbus/drivers/hv_util -maxdepth 1 -name '*' -type l 2>/dev/null | head -1)
if [ -n "$VMBUS_UTIL_PATH" ]; then
    echo "Disabling Hyper-V time-sync integration service..."
    echo "$VMBUS_UTIL_PATH" > /sys/bus/vmbus/drivers/hv_util/unbind 2>/dev/null || true
fi

# Persist the Hyper-V time-sync disable across reboots via udev
cat > /etc/udev/rules.d/99-disable-hyperv-timesync.rules <<'EOF'
# Disable Hyper-V time-sync so chrony is the sole NTP authority
ACTION=="add", SUBSYSTEM=="clocksource", KERNEL=="Hyper-V", \
  RUN+="/bin/sh -c 'echo %k > /sys/bus/vmbus/drivers/hv_util/unbind'"
EOF
udevadm control --reload-rules

systemctl enable chrony
systemctl restart chrony

# Step the clock immediately (safe on first boot, no services depend on it yet)
chronyc makestep
echo "Chrony status:"
chronyc tracking

echo "NTP configuration complete."

# OSD performance tuning
# This section applies performance tuning for Ceph OSDs, which is relevant for the AIS lab as it includes Ceph storage.

# Apply immediately to the OSD data disk
echo "none" > /sys/block/sdb/queue/scheduler

# Verify
cat /sys/block/sdb/queue/scheduler
# Expected output: [none] mq-deadline

# Make persistent across reboots via a udev rule (covers all non-rotational disks)
echo 'ACTION=="add|change", KERNEL=="sd[a-z]", ATTR{queue/rotational}=="0", ATTR{queue/scheduler}="none"' \
  > /etc/udev/rules.d/60-ssd-scheduler.rules
udevadm control --reload-rules

# Create WAL+DB partitions on /dev/sdc for Ceph BlueStore
# /dev/sdc is the dedicated WAL/DB disk created by create-pve-nodes.ps1
WAL_DB_DISK="/dev/sdc"

echo "=== WAL/DB partition setup: $(date) ==="
echo "Disk layout at start:"
lsblk

# Wait up to 60 seconds for the disk to appear (udev may be slow on first boot)
echo "Waiting for $WAL_DB_DISK to appear..."
for i in $(seq 1 60); do
    [ -b "$WAL_DB_DISK" ] && break
    sleep 1
done

if [ ! -b "$WAL_DB_DISK" ]; then
    echo "ERROR: $WAL_DB_DISK not found after 60 seconds. Skipping WAL/DB partition creation."
else
    echo "$WAL_DB_DISK found. Current state:"
    lsblk "$WAL_DB_DISK"

    # Only partition if at least 2 partitions don't already exist
    PART_COUNT=$(lsblk -n -o NAME "$WAL_DB_DISK" | grep -c "├\|└" || sfdisk -l "$WAL_DB_DISK" 2>/dev/null | grep -cE "^${WAL_DB_DISK}[0-9]")
    if [ "$PART_COUNT" -ge 2 ]; then
        echo "$WAL_DB_DISK already has $PART_COUNT partition(s). Skipping."
    else
        echo "Creating WAL+DB partitions on $WAL_DB_DISK using sfdisk..."
        wipefs -a "$WAL_DB_DISK"

        # sfdisk accepts a simple partition script (sizes in sectors, 1 sector = 512 bytes)
        # WAL: 4 GiB = 8388608 sectors; DB: 40 GiB = 83886080 sectors
        sfdisk "$WAL_DB_DISK" <<'SFDISK'
label: gpt
start=2048,    size=8388608,  name="wal"
start=8390656, size=83886080, name="db"
SFDISK

        # Force kernel to re-read the partition table
        sync
        blockdev --rereadpt "$WAL_DB_DISK" 2>/dev/null || true
        udevadm trigger --subsystem-match=block
        udevadm settle --timeout=10

        sleep 2
        echo "Partition result:"
        lsblk "$WAL_DB_DISK"
        sfdisk -l "$WAL_DB_DISK"
    fi
fi
echo "=== AIS first-boot partition script complete: $(date) ==="

RUNNING_KERNEL=$(uname -r)
NEWEST_KERNEL=$(dpkg-query -W -f='${Package}\n' 'proxmox-kernel-[0-9]*-pve-signed' 2>/dev/null \
    | sed -e 's/^proxmox-kernel-//' -e 's/-signed$//' | sort -V | tail -1)
echo "Running kernel: $RUNNING_KERNEL, newest installed: ${NEWEST_KERNEL:-none}"
if [ -n "$NEWEST_KERNEL" ] && [ "$NEWEST_KERNEL" != "$RUNNING_KERNEL" ]; then
    echo "Rebooting into $NEWEST_KERNEL..."
    systemctl reboot
fi

