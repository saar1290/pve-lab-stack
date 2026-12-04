template:
  spec:
    sourceNode: ${pve_source_node}
    templateID: ${cp_vmtmpl_id} # numeric VMID of the Talos VM template
    # Full clone onto local storage: etcd's disk writes stay off Ceph.
    # etcd replicates itself, and a lost node is replaced by the MachineHealthCheck.
    full: true
    storage: ${cp_datastore}
    checks:
      skipCloudInitStatus: true
    metadataSettings:
      providerIDInjection: true
    numCores: ${cp_cores}
    memoryMiB: ${cp_memory}
    disks:
      bootVolume:
        disk: scsi0
        sizeGb: ${cp_disk_size}
    network:
      networkDevices:
        - bridge: vmbr0
          model: virtio
          name: net0
          defaultIPv4: true
