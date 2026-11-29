#!/usr/bin/env bash
# Adds the lab CA certificate to the Linux system trust store.
# Supports Debian/Ubuntu (update-ca-certificates) and Fedora/RHEL (update-ca-trust).
# Only the certificate is needed; the CA private key never leaves ssl/.
# Terraform runs this when host_os = "linux"; you can also run it by hand:
#   bash scripts/workstation/linux/import-ca.sh ssl/ca.crt
set -euo pipefail

cert="${1:?usage: import-ca.sh <path to ca.crt>}"
name="pve-lab-ca.crt"

if [ ! -f "$cert" ]; then
  echo "CA certificate not found: $cert" >&2
  exit 1
fi

if command -v update-ca-certificates >/dev/null 2>&1; then
  sudo install -m 0644 "$cert" "/usr/local/share/ca-certificates/$name"
  sudo update-ca-certificates
elif command -v update-ca-trust >/dev/null 2>&1; then
  sudo install -m 0644 "$cert" "/etc/pki/ca-trust/source/anchors/$name"
  sudo update-ca-trust
else
  echo "No supported trust store tool found (update-ca-certificates or update-ca-trust)." >&2
  exit 1
fi

echo "Imported $cert into the system trust store as $name."
