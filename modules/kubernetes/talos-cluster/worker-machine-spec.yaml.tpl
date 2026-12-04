template:
  spec:
    sourceNode: ${pve_source_node}
    templateID: ${worker_vmtmpl_id} # numeric VMID of the Talos VM template
    checks:
      skipCloudInitStatus: true
    metadataSettings:
      providerIDInjection: true
    numCores: ${worker_cores}
    memoryMiB: ${worker_memory}
    disks:
      bootVolume:
        disk: scsi0
        sizeGb: ${worker_disk_size}
    network:
      networkDevices:
        - bridge: vmbr0
          model: virtio
          name: net0
          defaultIPv4: true
