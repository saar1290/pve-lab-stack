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