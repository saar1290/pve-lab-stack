# --- VM Configuration ---
$vmPath = "D:\VMs\proxmox" # Update with the actual path where you want to store your VMs
$vmCephPath = "E:\proxmox-ceph" # Update with the actual path for Ceph storage
$oemImagePath = "D:\VMs\proxmox-ve_9.1-1.iso" # Update with the actual path where you have the Proxmox VE ISO
$aisImageDir = Join-Path $PSScriptRoot "..\pve-ais-image" # Dir containing per-node AIS ISOs (pve-node<N>_<version>.iso)
$switchName = "Proxmox"
$vmMemory = 16GB
$vmProcessorCount = 16
$vmOSDiskSize = 250GB
$vmCephDiskSize = 260GB
$vmWalDbDiskSize = 48GB  # Disk for Ceph WAL + DB partitions (WAL: 4 GiB, DB: 40 GiB)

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

    # Resolve AIS ISO for this node (pve-node<N>_<version>.iso), fall back to OEM ISO
    $aisIso = Get-ChildItem -Path $aisImageDir -Filter "${vmName}_*.iso" -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1
    if ($aisIso) {
        Write-Host "Found AIS ISO for ${vmName}: $($aisIso.Name)" -ForegroundColor Gray
        $isoPath = $aisIso.FullName
    } elseif (Test-Path $oemImagePath) {
        Write-Warning "No AIS ISO found for '$vmName'. Falling back to OEM ISO: $oemImagePath"
        $isoPath = $oemImagePath
    } else {
        Write-Warning "No AIS ISO found for '$vmName' and OEM ISO not found at '$oemImagePath'. Skipping ISO attachment."
        $isoPath = $null
    }

    Write-Host "--------------------------------------------------" -ForegroundColor Cyan
    Write-Host "--- Processing VM: $vmName" -ForegroundColor Cyan
    Write-Host "--------------------------------------------------" -ForegroundColor Cyan

    # 1. Create the VM
    if (Get-VM -Name $vmName -ErrorAction SilentlyContinue) {
        Write-Host "VM '$vmName' already exists. Skipping creation." -ForegroundColor Yellow
    } else {
        Write-Host "Creating VM: $vmName..." -ForegroundColor Gray
        New-VM -Name $vmName -MemoryStartupBytes $vmMemory -Path $vmPath -Generation 2
    }
    
    # 2. Set Processor Count
    $vmProc = Get-VMProcessor -VMName $vmName
    if ($vmProc.Count -ne $vmProcessorCount) {
        Write-Host "Setting processor count to $vmProcessorCount..." -ForegroundColor Gray
        Set-VMProcessor -VMName $vmName -Count $vmProcessorCount
    } else {
        Write-Host "Processor count is already correct. Skipping." -ForegroundColor Yellow
    }
    
    # 3. Add new Hard Drives
    # Create directories for VM disks if they don't exist
    if (-not (Test-Path "$vmPath\$vmName")) {
        New-Item -ItemType Directory -Path "$vmPath\$vmName" | Out-Null
        Write-Host "Created directory for $vmName at $vmPath\$vmName" -ForegroundColor Gray
    }
    if (-not (Test-Path "$vmCephPath\$vmName")) {
        New-Item -ItemType Directory -Path "$vmCephPath\$vmName" | Out-Null
        Write-Host "Created directory for $vmName at $vmCephPath\$vmName" -ForegroundColor Gray
    }

    $osDiskPath    = "$vmPath\$vmName\$vmName.vhdx"
    $cephDiskPath  = "$vmCephPath\$vmName\$vmName-ceph.vhdx"
    $walDbDiskPath = "$vmPath\$vmName\$vmName-waldb.vhdx"

    # Create and attach OS disk if it doesn't exist
    $existingOsDisk = Get-VMHardDiskDrive -VMName $vmName -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $osDiskPath }
    if (-not $existingOsDisk) {
        if (-not (Test-Path $osDiskPath)) {
            Write-Host "Creating and attaching OS disk..." -ForegroundColor Gray
            New-VHD -Path $osDiskPath -SizeBytes $vmOSDiskSize
        } else {
            Write-Host "Attaching existing OS disk..." -ForegroundColor Gray
        }
        Add-VMHardDiskDrive -VMName $vmName -Path $osDiskPath -ControllerType SCSI
    } else {
        Write-Host "OS disk is already attached. Skipping." -ForegroundColor Yellow
    }

    # Create and attach Ceph disk if it doesn't exist
    $existingCephDisk = Get-VMHardDiskDrive -VMName $vmName -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $cephDiskPath }
    if (-not $existingCephDisk) {
        if (-not (Test-Path $cephDiskPath)) {
            Write-Host "Creating and attaching Ceph disk..." -ForegroundColor Gray
            New-VHD -Path $cephDiskPath -SizeBytes $vmCephDiskSize 
        } else {
            Write-Host "Attaching existing Ceph disk..." -ForegroundColor Gray
        }
        Add-VMHardDiskDrive -VMName $vmName -Path $cephDiskPath -ControllerType SCSI
    } else {
        Write-Host "Ceph disk is already attached. Skipping." -ForegroundColor Yellow
    }

    # Create and attach WAL/DB disk if it doesn't exist (used for Ceph BlueStore WAL + DB partitions)
    $existingWalDbDisk = Get-VMHardDiskDrive -VMName $vmName -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $walDbDiskPath }
    if (-not $existingWalDbDisk) {
        if (-not (Test-Path $walDbDiskPath)) {
            Write-Host "Creating and attaching WAL/DB disk..." -ForegroundColor Gray
            New-VHD -Path $walDbDiskPath -SizeBytes $vmWalDbDiskSize
        } else {
            Write-Host "Attaching existing WAL/DB disk..." -ForegroundColor Gray
        }
        Add-VMHardDiskDrive -VMName $vmName -Path $walDbDiskPath -ControllerType SCSI
    } else {
        Write-Host "WAL/DB disk is already attached. Skipping." -ForegroundColor Yellow
    }

    $vmFirmware = Get-VMFirmware -VMName $vmName
    if ($vmFirmware.SecureBoot -eq "On") {
        Write-Host "Disabling Secure Boot..." -ForegroundColor Gray
        Set-VMFirmware -VMName $vmName -EnableSecureBoot Off
    } else {
        Write-Host "Secure Boot is already disabled. Skipping." -ForegroundColor Yellow
    }

    # 4. Attach the AIS ISO to the SCSI controller
    $dvdDrive = Get-VMDvdDrive -VMName $vmName -ErrorAction SilentlyContinue
    if ($isoPath) {
        if ($dvdDrive.Path -ne $isoPath) {
            Write-Host "Attaching AIS ISO: $(Split-Path $isoPath -Leaf)..." -ForegroundColor Gray
            if ($dvdDrive) {
                Remove-VMDvdDrive -VMDvdDrive $dvdDrive
            }
            Add-VMDvdDrive -VMName $vmName -Path $isoPath
        } else {
            Write-Host "AIS ISO is already attached. Skipping." -ForegroundColor Yellow
        }
    } else {
        Write-Host "Skipping ISO attachment (no AIS ISO found for $vmName)." -ForegroundColor Yellow
    }

    # Set DVD as first boot device
    $vmFirmware = Get-VMFirmware -VMName $vmName
    $firstBootDevice = $vmFirmware.BootOrder | Select-Object -First 1
    $dvdAsBootDevice = Get-VMDvdDrive -VMName $vmName
    if ($firstBootDevice.BootType -ne $dvdAsBootDevice.BootType) {
        Write-Host "Setting DVD drive as first boot device..." -ForegroundColor Gray
        Set-VMFirmware -VMName $vmName -FirstBootDevice $dvdAsBootDevice
    } else {
        Write-Host "DVD drive is already the first boot device. Skipping." -ForegroundColor Yellow
    }
    
    # 5. Connect to the Virtual Switch and Enable MAC Spoofing
    $vmAdapter = Get-VMNetworkAdapter -VMName $vmName
    if ($vmAdapter.SwitchName -ne $switchName) {
        Write-Host "Connecting to virtual switch '$switchName'..." -ForegroundColor Gray
        Connect-VMNetworkAdapter -VMName $vmName -SwitchName $switchName
    } else {
        Write-Host "Already connected to the correct switch. Skipping." -ForegroundColor Yellow
    }

    # Enable MAC Address Spoofing (Required for nested VMs to communicate)
    $vmAdapter = Get-VMNetworkAdapter -VMName $vmName # Refresh adapter object
    if ($vmAdapter.MacAddressSpoofing -ne "On") {
        Write-Host "Enabling MAC Address Spoofing..." -ForegroundColor Gray
        Set-VMNetworkAdapter -VMName $vmName -MacAddressSpoofing On
    } else {
        Write-Host "MAC Address Spoofing is already enabled. Skipping." -ForegroundColor Yellow
    }
    
    # 6. MANDATORY: Expose virtualization extensions for nested KVM
    $vmProc = Get-VMProcessor -VMName $vmName
    if (-not $vmProc.ExposeVirtualizationExtensions) {
        Write-Host "Enabling nested virtualization..." -ForegroundColor Gray
        Set-VMProcessor -VMName $vmName -ExposeVirtualizationExtensions $true
    } else {
        Write-Host "Nested virtualization is already enabled. Skipping." -ForegroundColor Yellow
    }
    
    Write-Host "$vmName configured successfully." -ForegroundColor Green
}

Write-Host "--- All VM configurations are complete. ---" -ForegroundColor Green