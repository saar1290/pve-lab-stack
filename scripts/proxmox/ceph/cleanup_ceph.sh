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
    OSD_DISK=${4:-/dev/sdb}
    WAL_DB_DISK=${5:-/dev/sdc}

    echo "Cleaning Ceph services on ${NODE_NAME} ${NODE_IP:+(${NODE_IP})}"
    pveceph purge --crash --logs || true
    ceph-volume lvm zap "$OSD_DISK" --destroy || true
    wipefs -a "$WAL_DB_DISK" || true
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
    filesystems=$(ceph fs ls)
    exists=false
    while IFS= read -r line; do
      if [[ -z "$line" || "$line" == "No filesystems enabled" ]]; then
        continue
      elif [[ "$line" =~ ^name:[[:space:]]+([^,]+),[[:space:]]+metadata[[:space:]]+pool: ]]; then
        if [[ "${BASH_REMATCH[1]}" == "$FS_NAME" ]]; then
          exists=true
        fi
      else
        echo "Error: Unexpected output from ceph fs ls: $line" >&2
        exit 1
      fi
    done <<< "$filesystems"
    if [ "$exists" = true ]; then
      pveceph fs destroy "$FS_NAME" --remove-storages --remove-pools
    else
      echo "CephFS ${FS_NAME} is already absent"
    fi
    ;;
  storage)
    STORAGE_NAME=${2:-}

    if [ -z "$STORAGE_NAME" ]; then
      echo "Usage: $0 storage <storage_name>" >&2
      exit 1
    fi

    echo "Removing CephFS storage ${STORAGE_NAME}"
    storage_status=$(pvesm status)
    if printf '%s\n' "$storage_status" | awk -v name="$STORAGE_NAME" '$1 == name { found = 1 } END { exit !found }'; then
      pvesm remove "$STORAGE_NAME"
    else
      echo "CephFS storage ${STORAGE_NAME} is already absent"
    fi
    ;;
  *)
    echo "Usage: $0 <node|filesystem|storage> ..." >&2
    exit 1
    ;;
esac