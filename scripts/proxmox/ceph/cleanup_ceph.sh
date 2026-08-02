#!/bin/bash

set -euo pipefail

ACTION=${1:-}

if [ -z "$ACTION" ]; then
  echo "Usage: $0 <node|filesystem|storage> ..." >&2
  exit 1
fi

case "$ACTION" in
  node)
    NODE_NAME=${2:-$(hostname)}
    NODE_IP=${3:-}

    echo "Cleaning Ceph services on ${NODE_NAME} ${NODE_IP:+(${NODE_IP})}"
    pveceph purge --crash --logs || true
    ceph-volume lvm zap /dev/sdb --destroy || true
    wipefs -a /dev/sdc || true
    rm -rf "/var/lib/ceph/mon/ceph-${NODE_NAME}" || true
    rm -rf "/var/lib/ceph/mgr/ceph-${NODE_NAME}" || true
    rm -rf "/var/lib/ceph/mds/ceph-${NODE_NAME}" || true
    ;;
  filesystem)
    FS_NAME=${2:-}

    if [ -z "$FS_NAME" ]; then
      echo "Usage: $0 filesystem <fs_name>" >&2
      exit 1
    fi

    echo "Destroying CephFS ${FS_NAME}"
    umount "/mnt/pve/${FS_NAME}" || true
    if ceph fs ls 2>/dev/null | grep -qw "$FS_NAME"; then
      pveceph fs destroy "$FS_NAME" --remove-storages --remove-pools
    fi
    ;;
  storage)
    STORAGE_NAME=${2:-}

    if [ -z "$STORAGE_NAME" ]; then
      echo "Usage: $0 storage <storage_name>" >&2
      exit 1
    fi

    echo "Removing CephFS storage ${STORAGE_NAME}"
    if pvesm status 2>/dev/null | grep -qw "$STORAGE_NAME"; then
      pvesm remove "$STORAGE_NAME" || true
    fi
    ;;
  *)
    echo "Usage: $0 <node|filesystem|storage> ..." >&2
    exit 1
    ;;
esac