# --- VM Configuration ---
$vmPath = "D:\VMs\proxmox" # Update with the actual path where you want to store your VMs
$vmCephPath = "E:\proxmox-ceph" # Update with the actual path for Ceph storage
$isoPath = "D:\VMs\proxmox-ve_9.1-1.iso" # Update with the actual path to your Proxmox ISO
$switchName = "Proxmox"
$vmMemory = 16GB
$vmOSDiskSize = 250GB
$vmCephDiskSize = 310GB
$vmProcessorCount = 16

# --- Check for Hyper-V Module ---
if (-not (Get-Module -ListAvailable -Name Hyper-V)) {
    Write-Error "Hyper-V module is not available. Please ensure Hyper-V is installed and enabled on this machine."
    exit
}

# --- Run as Administrator Check ---
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Warning "This script requires Administrator privileges. Attempting to elevate..."
    Start-Process powershell.exe -Verb RunAs -ArgumentList "-File `"$PSCommandPath`""
    exit
}

# --- Create VMs in a Loop ---
1..3 | ForEach-Object {
    $nodeNumber = $_
    $vmName = "pve-node$nodeNumber"
    
    Write-Host "--- Creating VM: $vmName ---"

    # 1. Create the VM
    New-VM -Name $vmName -MemoryStartupBytes $vmMemory -Path $vmPath -Generation 2
    
    # 2. Set Processor Count
    Set-VMProcessor -VMName $vmName -Count $vmProcessorCount
    
    # 3. Add a new Hard Drive
    # Create directories for VM disks if they don't exist
    if (-not (Test-Path "$vmPath\$vmName")) {
        New-Item -ItemType Directory -Path "$vmPath\$vmName" | Out-Null
        write-host "Created directory for $vmName at $vmPath\$vmName"
    }
    if (-not (Test-Path "$vmCephPath\$vmName")) {
        New-Item -ItemType Directory -Path "$vmCephPath\$vmName" | Out-Null
        write-host "Created directory for $vmName at $vmCephPath\$vmName"
    }
    $osDiskPath = "$vmPath\$vmName\$vmName.vhdx"
    $cephDiskPath = "$vmCephPath\$vmName\$vmName-ceph.vhdx"
    New-VHD -Path $osDiskPath -SizeBytes $vmOSDiskSize
    Add-VMHardDiskDrive -VMName $vmName -Path $osDiskPath -ControllerType SCSI

    New-VHD -Path $cephDiskPath -SizeBytes $vmCephDiskSize 
    Add-VMHardDiskDrive -VMName $vmName -Path $cephDiskPath -ControllerType SCSI
    Set-VMFirmware -VMName $vmName -EnableSecureBoot Off

    # 4. Attach the Proxmox ISO
    Set-VMDvdDrive -VMName $vmName -Path $isoPath
    
    # 5. Connect to the Virtual Switch
    Connect-VMNetworkAdapter -VMName $vmName -SwitchName $switchName
    
    # 6. MANDATORY: Expose virtualization extensions for nested KVM
    Write-Host "Enabling nested virtualization for $vmName..."
    Set-VMProcessor -VMName $vmName -ExposeVirtualizationExtensions $true
    
    Write-Host "$vmName created successfully."
}

Write-Host "--- All VMs have been created. ---"