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

# Ceph disks (OSD data and WAL/DB) are NOT touched here. Terraform partitions the
# WAL/DB disk and tunes the OSD disk in configure_ceph.sh, using the disks set per
# node in pve_nodes (osd_disk, wal_db_disk). Wiping a fixed device such as /dev/sdc
# on first boot would be unsafe on real machines, where it may hold data.
echo "=== AIS first-boot disk step skipped (Terraform handles Ceph disks): $(date) ==="

RUNNING_KERNEL=$(uname -r)
NEWEST_KERNEL=$(dpkg-query -W -f='${Package}\n' 'proxmox-kernel-[0-9]*-pve-signed' 2>/dev/null \
    | sed -e 's/^proxmox-kernel-//' -e 's/-signed$//' | sort -V | tail -1)
echo "Running kernel: $RUNNING_KERNEL, newest installed: ${NEWEST_KERNEL:-none}"
if [ -n "$NEWEST_KERNEL" ] && [ "$NEWEST_KERNEL" != "$RUNNING_KERNEL" ]; then
    echo "Rebooting into $NEWEST_KERNEL..."
    systemctl reboot
fi

