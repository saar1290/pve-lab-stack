[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param (
    [ValidateNotNullOrEmpty()]
    [string[]]$NodeNames = @('pve-node-1', 'pve-node-2', 'pve-node-3'),

    [ValidateNotNullOrEmpty()]
    [string]$VmPath = 'D:\VMs\proxmox',

    [ValidateNotNullOrEmpty()]
    [string]$CephPath = 'E:\proxmox-ceph'
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0

if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Warning 'Administrator privileges are required. Requesting elevation in a new PowerShell window; press Enter there when finished.'

    $escapedScript = $PSCommandPath.Replace("'", "''")
    $escapedNames = @($NodeNames | ForEach-Object { "'" + $_.Replace("'", "''") + "'" }) -join ','
    $escapedVmPath = $VmPath.Replace("'", "''")
    $escapedCephPath = $CephPath.Replace("'", "''")
    $elevatedCommand = "& '$escapedScript' -NodeNames @($escapedNames) -VmPath '$escapedVmPath' -CephPath '$escapedCephPath'"
    if ($WhatIfPreference) {
        $elevatedCommand += ' -WhatIf'
    }
    if ($PSBoundParameters.ContainsKey('Confirm')) {
        if ($PSBoundParameters['Confirm']) {
            $elevatedCommand += ' -Confirm:$true'
        } else {
            $elevatedCommand += ' -Confirm:$false'
        }
    }
    $elevatedCommand = "`$ErrorActionPreference = 'Stop'; `$failed = `$false; try { $elevatedCommand; if (-not `$?) { throw 'Cleanup did not complete successfully.' } } catch { Write-Host (`$_ | Out-String) -ForegroundColor Red; `$failed = `$true } finally { [void](Read-Host 'Press Enter to close this window') }; if (`$failed) { exit 1 }"
    $encodedCommand = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($elevatedCommand))
    $process = Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList "-NoProfile -EncodedCommand $encodedCommand" -Wait -PassThru
    if ($process.ExitCode -ne 0) {
        throw "Elevated cleanup failed with exit code $($process.ExitCode). Check the elevated PowerShell window for details."
    }
    return
}

foreach ($command in @('Get-VM', 'Get-VMHardDiskDrive', 'Get-VMSnapshot', 'Get-VHD', 'Stop-VM', 'Remove-VM')) {
    if (-not (Get-Command $command -ErrorAction SilentlyContinue)) {
        throw "Hyper-V command '$command' is unavailable. Run this script on the Hyper-V host with the Hyper-V PowerShell module installed."
    }
}

foreach ($root in @($VmPath, $CephPath)) {
    if (-not [System.IO.Path]::IsPathRooted($root) -or $root -match '[*?]') {
        throw "Disk root must be an absolute path without wildcards: '$root'."
    }
}

$names = @($NodeNames | Sort-Object -Unique)
if ($names.Count -ne $NodeNames.Count) {
    throw 'NodeNames must not contain duplicate names.'
}
foreach ($name in $names) {
    if ($name -notmatch '^pve-node-[1-9][0-9]*$') {
        throw "Unexpected VM name '$name'. Only pve-node-<number> names are supported."
    }
}

$targets = @{}
$diskOwners = @{}
foreach ($name in $names) {
    $vmDir = Join-Path $VmPath $name
    $cephDir = Join-Path $CephPath $name
    $paths = @(
        (Join-Path $vmDir "$name.vhdx"),
        (Join-Path $vmDir "$name-waldb.vhdx"),
        (Join-Path $cephDir "$name-ceph.vhdx")
    )
    $targets[$name] = @($paths | ForEach-Object { [System.IO.Path]::GetFullPath($_) })
    foreach ($path in $targets[$name]) {
        if ($diskOwners.ContainsKey($path)) {
            throw "Disk path '$path' is assigned to more than one node."
        }
        $diskOwners[$path] = $name
    }
}

Write-Host 'Checking Hyper-V VMs and disks before cleanup...'
$vms = @(Get-VM -ErrorAction Stop)
$targetVms = @{}
$targetSnapshots = @{}
$checkpointDisks = @{}
foreach ($vm in $vms) {
    $isTarget = $targets.ContainsKey($vm.Name)
    if ($isTarget) {
        $targetVms[$vm.Name] = $vm
        $checkpointDisks[$vm.Name] = @{}
    }

    $snapshots = @(Get-VMSnapshot -VM $vm -ErrorAction Stop)
    if ($isTarget) {
        $targetSnapshots[$vm.Name] = $snapshots
    }

    $drives = @(Get-VMHardDiskDrive -VM $vm -ErrorAction Stop)
    foreach ($snapshot in $snapshots) {
        $drives += @(Get-VMHardDiskDrive -VMSnapshot $snapshot -ErrorAction Stop)
    }

    foreach ($drive in $drives) {
        if ([string]::IsNullOrWhiteSpace($drive.Path)) {
            if ($isTarget) {
                throw "VM '$($vm.Name)' has a non-file disk attached. Detach it and retry."
            }
            continue
        }

        $disk = [System.IO.Path]::GetFullPath($drive.Path)
        $visited = @{}
        while ($disk) {
            if ($visited.ContainsKey($disk)) {
                throw "Circular VHD parent chain detected at '$disk'."
            }
            $visited[$disk] = $true
            if ($diskOwners.ContainsKey($disk) -and $diskOwners[$disk] -ne $vm.Name) {
                throw "Disk '$disk' is used by VM '$($vm.Name)' and cannot be deleted safely."
            }
            # A disk file can already be gone after an interrupted earlier run;
            # there is nothing left to protect or delete for it.
            if (-not (Test-Path -LiteralPath $disk -PathType Leaf)) {
                $disk = $null
                continue
            }
            $vhd = Get-VHD -Path $disk -ErrorAction Stop
            if ($vhd.ParentPath) {
                if ($isTarget -and [System.IO.Path]::GetExtension($disk) -ne '.avhdx') {
                    throw "VM '$($vm.Name)' has an unexpected differencing disk '$disk'. Remove it explicitly or detach it before retrying."
                }
                if ($isTarget) {
                    $checkpointDisks[$vm.Name][$disk] = $true
                }
                $disk = [System.IO.Path]::GetFullPath($vhd.ParentPath)
            } else {
                if ($isTarget -and $targets[$vm.Name] -notcontains $disk) {
                    throw "VM '$($vm.Name)' has an unexpected disk '$disk'. Remove it explicitly or detach it before retrying."
                }
                $disk = $null
            }
        }
    }
}

Write-Host 'The following Hyper-V VMs and disk files will be permanently deleted:'
foreach ($name in $names) {
    if ($targetVms.ContainsKey($name)) {
        Write-Host "  VM: $name"
        Write-Host "    Checkpoints to discard (not merged): $($targetSnapshots[$name].Count)"
    } else {
        Write-Host "  VM: $name (not present)"
    }
    foreach ($path in $targets[$name]) {
        if (Test-Path -LiteralPath $path -PathType Leaf -ErrorAction Stop) {
            Write-Host "    Disk: $path"
        } else {
            Write-Host "    Disk: $path (not present)"
        }
    }
    if ($checkpointDisks.ContainsKey($name)) {
        foreach ($path in $checkpointDisks[$name].Keys) {
            Write-Host "    Checkpoint disk: $path"
        }
    }
}

if ($PSCmdlet.ShouldProcess(($names -join ', '), 'Permanently remove these VMs, their checkpoints, and their listed disk files')) {
    foreach ($name in $names) {
        if ($targetVms.ContainsKey($name)) {
            $vm = $targetVms[$name]
            if ($vm.State -ne 'Off') {
                Write-Host "Turning off $name..."
                Stop-VM -VM $vm -TurnOff -Force -ErrorAction Stop
            }
        }

        # Delete the disk files BEFORE removing the VM. Removing a VM (or its
        # checkpoints) makes Hyper-V merge every .avhdx into its parent disk, which
        # is wasted time when the disks are deleted anyway. With the files gone,
        # Hyper-V has nothing to merge and only drops the configuration.
        # Checkpoint differencing disks first, then the base disks.
        $diskFiles = @()
        if ($checkpointDisks.ContainsKey($name)) {
            $diskFiles += @($checkpointDisks[$name].Keys)
        }
        # Leftover checkpoint disks of this node in its own folders (e.g. from an
        # interrupted earlier run, when the chain can no longer be followed).
        foreach ($nodeDir in @((Join-Path $VmPath $name), (Join-Path $CephPath $name))) {
            if (Test-Path -LiteralPath $nodeDir -PathType Container) {
                $diskFiles += @(Get-ChildItem -LiteralPath $nodeDir -Filter "$name*.avhdx" -File | ForEach-Object { $_.FullName })
            }
        }
        $diskFiles = @($diskFiles | Sort-Object -Unique)
        $diskFiles += $targets[$name]
        foreach ($path in $diskFiles) {
            if (Test-Path -LiteralPath $path -PathType Leaf -ErrorAction Stop) {
                Write-Host "Deleting $path..."
                # Right after a turn-off, the VM worker process can still hold the
                # disk open for a few seconds; retry while the file is in use.
                $deleteTimeoutSeconds = 60
                $deleteTimer = [Diagnostics.Stopwatch]::StartNew()
                while ($true) {
                    try {
                        Remove-Item -LiteralPath $path -Force -ErrorAction Stop
                        break
                    } catch [System.Management.Automation.ItemNotFoundException] {
                        # Already gone (e.g. removed while a retry was pending): that's the goal.
                        break
                    } catch [System.IO.IOException] {
                        if ($deleteTimer.Elapsed.TotalSeconds -ge $deleteTimeoutSeconds) {
                            throw "Could not delete '$path' after $deleteTimeoutSeconds seconds; it is still in use: $($_.Exception.Message)"
                        }
                        Start-Sleep -Seconds 2
                    }
                }
            }
        }

        if ($targetVms.ContainsKey($name)) {
            Write-Host "Removing VM $name..."
            Remove-VM -VM $targetVms[$name] -Force -ErrorAction Stop
        }
    }
    Write-Host 'PVE node cleanup completed.'
} else {
    Write-Host 'PVE node cleanup was not performed.'
}
