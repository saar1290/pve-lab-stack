#!/bin/bash

NODE_NAME=$1
NODE_IP=$2
BOOTSTRAP_NODE=$3
CEPH_NETWORK=$4
WAL_PARTITION_SIZE=$5
DB_PARTITION_SIZE=$6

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

create_wal_db_partitions() {
    # Check if the WAL and DB partitions already exist and create them if they don't
    if [ ! -b /dev/sdc1 ] || [ ! -b /dev/sdc2 ]; then
        echo "Partitioning WAL/DB disk on $NODE_NAME..."
        wipefs -a /dev/sdc
        sfdisk /dev/sdc <<PARTITIONS
label: gpt
size=$WAL_PARTITION_SIZE, name="wal", type=L
size=$DB_PARTITION_SIZE, name="db", type=L
PARTITIONS
        blockdev --rereadpt /dev/sdc || true
        udevadm settle
    else
        echo "WAL/DB partitions already exist on $NODE_NAME"
    fi
    # Set the I/O scheduler to "none" for SSDs
    echo 'ACTION=="add|change", KERNEL=="sd[a-z]", ATTR{queue/rotational}=="0", ATTR{queue/scheduler}="none"' >/etc/udev/rules.d/60-ssd-scheduler.rules
    udevadm control --reload-rules
    if [ -w /sys/block/sdb/queue/scheduler ]; then
        echo none >/sys/block/sdb/queue/scheduler || true
    fi
}

create_osd() {
    acquire_ceph_lock
    if ! ceph-volume lvm list /dev/sdb 2>/dev/null | grep -q 'osd id'; then
        echo "Creating OSD on $NODE_NAME..."
        ceph-volume lvm zap /dev/sdb --destroy || true
        pveceph osd create /dev/sdb --db_dev /dev/sdc2 --wal_dev /dev/sdc1 --crush-device-class ssd
    else
        echo "OSD already provisioned on /dev/sdb for $NODE_NAME"
    fi
}

ceph_init() {
    initialize_ceph
    create_monitor
    create_manager
    create_metadata_server
    if [ ! -b /dev/sdb ] || [ ! -b /dev/sdc ]; then
        echo "Expected Ceph data disks /dev/sdb and /dev/sdc are missing on $NODE_NAME" >&2
        exit 1
    else
        create_wal_db_partitions 
    fi
    create_osd
}

ceph_init
