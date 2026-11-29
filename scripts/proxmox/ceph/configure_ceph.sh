#!/bin/bash

NODE_NAME=$1
NODE_IP=$2
BOOTSTRAP_NODE=$3
CEPH_NETWORK=$4
WAL_PARTITION_SIZE=$5
DB_PARTITION_SIZE=$6
OSD_DISK=${7:-/dev/sdb}    # Whole disk for the Ceph OSD data
WAL_DB_DISK=${8:-/dev/sdc} # Disk for the WAL and DB partitions

CEPH_LOCK_DIR=/etc/pve/priv/configure_ceph.lock

acquire_ceph_lock() {
    local attempt=1
    local max_attempts=120

    while ! mkdir "$CEPH_LOCK_DIR" 2>/dev/null; do
        if [ "$attempt" -ge "$max_attempts" ]; then
            echo "Timed out waiting for Ceph bootstrap lock at $CEPH_LOCK_DIR on $NODE_NAME" >&2
            return 1
        fi

        echo "Waiting for Ceph bootstrap lock on $NODE_NAME... ($attempt/$max_attempts)"
        sleep 5
        attempt=$((attempt + 1))
    done

    trap 'rmdir "$CEPH_LOCK_DIR" 2>/dev/null || true' EXIT
}

initialize_ceph() {
    if [ ! -f /etc/pve/ceph.conf ]; then
        echo "Initializing Ceph configuration on $NODE_NAME..."
        pveceph init --network "$CEPH_NETWORK" --cluster-network "$CEPH_NETWORK" --size 3 --min_size 2
    else
        echo "Ceph configuration already exists on $NODE_NAME"
    fi
}

create_monitor() {
    if [ ! -d "/var/lib/ceph/mon/ceph-$NODE_NAME" ]; then
        echo "Creating monitor on $NODE_NAME..."
        pveceph mon create --monid "$NODE_NAME" --mon-address "$NODE_IP"
    else
        echo "Monitor already exists on $NODE_NAME"
    fi
}

create_manager() {
    if [ ! -d "/var/lib/ceph/mgr/ceph-$NODE_NAME" ]; then
        echo "Creating manager on $NODE_NAME..."
        pveceph mgr create --id "$NODE_NAME"
    else
        echo "Manager already exists on $NODE_NAME"
    fi
}

create_metadata_server() {    
    if [ ! -d "/var/lib/ceph/mds/ceph-$NODE_NAME" ]; then
        echo "Creating metadata server on $NODE_NAME..."
        pveceph mds create --name "$NODE_NAME"
    else
        echo "Metadata server already exists on $NODE_NAME"
    fi
}

# Partition of a disk by GPT name, whatever the device naming
# (sdc1, nvme1n1p1, or a /dev/disk/by-id/...-part1 path).
partition_by_label() {
    lsblk -lnpo NAME,PARTLABEL "$1" | awk -v label="$2" '$2 == label { print $1; exit }'
}

has_partitions() {
    lsblk -lnpo TYPE "$1" | grep -qx part
}

check_disks() {
    for disk in "$OSD_DISK" "$WAL_DB_DISK"; do
        if [ ! -b "$disk" ]; then
            echo "Ceph disk $disk is missing on $NODE_NAME. Check osd_disk / wal_db_disk in pve_nodes." >&2
            exit 1
        fi
        # Never touch a disk with a mounted filesystem or swap (for example the OS disk).
        if lsblk -lnpo MOUNTPOINT "$disk" | grep -q .; then
            echo "Refusing to use $disk on $NODE_NAME: it has mounted filesystems or swap (is it the OS disk?)." >&2
            exit 1
        fi
    done
    if [ "$(readlink -f "$OSD_DISK")" = "$(readlink -f "$WAL_DB_DISK")" ]; then
        echo "osd_disk and wal_db_disk point to the same device on $NODE_NAME." >&2
        exit 1
    fi
}

create_wal_db_partitions() {
    WAL_PART=$(partition_by_label "$WAL_DB_DISK" wal)
    DB_PART=$(partition_by_label "$WAL_DB_DISK" db)
    if [ -n "$WAL_PART" ] && [ -n "$DB_PART" ]; then
        echo "WAL/DB partitions already exist on $WAL_DB_DISK ($NODE_NAME)"
    elif has_partitions "$WAL_DB_DISK"; then
        echo "Refusing to repartition $WAL_DB_DISK on $NODE_NAME: it has partitions that aren't the lab's wal/db." >&2
        echo "If it really is the WAL/DB disk, wipe it first: wipefs -a $WAL_DB_DISK" >&2
        exit 1
    else
        echo "Partitioning WAL/DB disk $WAL_DB_DISK on $NODE_NAME..."
        wipefs -a "$WAL_DB_DISK"
        sfdisk "$WAL_DB_DISK" <<PARTITIONS
label: gpt
size=$WAL_PARTITION_SIZE, name="wal", type=L
size=$DB_PARTITION_SIZE, name="db", type=L
PARTITIONS
        blockdev --rereadpt "$WAL_DB_DISK" || true
        udevadm settle
        WAL_PART=$(partition_by_label "$WAL_DB_DISK" wal)
        DB_PART=$(partition_by_label "$WAL_DB_DISK" db)
        if [ -z "$WAL_PART" ] || [ -z "$DB_PART" ]; then
            echo "WAL/DB partitions did not appear on $WAL_DB_DISK ($NODE_NAME)." >&2
            exit 1
        fi
    fi

    # Set the I/O scheduler to "none" for SSDs
    echo 'ACTION=="add|change", KERNEL=="sd[a-z]", ATTR{queue/rotational}=="0", ATTR{queue/scheduler}="none"' >/etc/udev/rules.d/60-ssd-scheduler.rules
    udevadm control --reload-rules
    OSD_SCHEDULER="/sys/block/$(basename "$(readlink -f "$OSD_DISK")")/queue/scheduler"
    if [ -w "$OSD_SCHEDULER" ]; then
        echo none >"$OSD_SCHEDULER" || true
    fi
}

create_osd() {
    acquire_ceph_lock
    if ! ceph-volume lvm list "$OSD_DISK" 2>/dev/null | grep -q 'osd id'; then
        # Only zap a disk that is empty or holds leftovers of a Ceph OSD (LVM).
        if has_partitions "$OSD_DISK" || lsblk -lnpo FSTYPE "$OSD_DISK" | grep -vxE '|LVM2_member|ceph_bluestore' | grep -q .; then
            echo "Refusing to zap $OSD_DISK on $NODE_NAME: it holds partitions or filesystems that aren't a Ceph OSD." >&2
            echo "If it really is the OSD disk, wipe it first: wipefs -a $OSD_DISK" >&2
            exit 1
        fi
        echo "Creating OSD on $OSD_DISK ($NODE_NAME)..."
        ceph-volume lvm zap "$OSD_DISK" --destroy || true
        pveceph osd create "$OSD_DISK" --db_dev "$DB_PART" --wal_dev "$WAL_PART" --crush-device-class ssd
    else
        echo "OSD already provisioned on $OSD_DISK for $NODE_NAME"
    fi
}

ceph_init() {
    initialize_ceph
    create_monitor
    create_manager
    create_metadata_server
    check_disks
    create_wal_db_partitions
    create_osd
}

ceph_init
