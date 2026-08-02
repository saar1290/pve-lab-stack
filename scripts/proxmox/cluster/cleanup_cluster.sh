#!/bin/bash

echo "Cleaning up Proxmox cluster configuration on this node..."
systemctl stop pve-cluster corosync
pmxcfs -l
if [ -d /etc/corosync ]; then
  find /etc/corosync -mindepth 1 ! -name 'uidgid.d' -exec rm -f {} +
fi
if [ -f /etc/pve/corosync.conf ]; then
  rm /etc/pve/corosync.conf
fi
killall pmxcfs
systemctl start pve-cluster

