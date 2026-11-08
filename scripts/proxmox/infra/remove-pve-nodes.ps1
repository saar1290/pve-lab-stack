[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param (
    [ValidateNotNullOrEmpty()]
    [string[]]$NodeNames = @('pve-node-1', 'pve-node-2', 'pve-node-3'),

    [ValidateNotNullOrEmpty()]
    [string]$VmPath = 'D:\VMs\proxmox',

    [ValidateNotNullOrEmpty()]
    [string]$CephPath = 'E:\proxmox-ceph',

    [ValidateRange(1, 86400)]
    [int]$MergeTimeoutSeconds = 1800
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0

if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Warning 'Administrator privileges are required. Requesting elevation in a new PowerShell window; press Enter there when finished.'

    $escapedScript = $PSCommandPath.Replace("'", "''")
    $escapedNames = @($NodeNames | ForEach-Object { "'" + $_.Replace("'", "''") + "'" }) -join ','
    $escapedVmPath = $VmPath.Replace("'", "''")
    $escapedCephPath = $CephPath.Replace("'", "''")
    $elevatedCommand = "& '$escapedScript' -NodeNames @($escapedNames) -VmPath '$escapedVmPath' -CephPath '$escapedCephPath' -MergeTimeoutSeconds $MergeTimeoutSeconds"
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

foreach ($command in @('Get-VM', 'Get-VMHardDiskDrive', 'Get-VMSnapshot', 'Remove-VMSnapshot', 'Get-VHD', 'Stop-VM', 'Remove-VM')) {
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
        Write-Host "    Checkpoints to remove: $($targetSnapshots[$name].Count)"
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
}

if ($PSCmdlet.ShouldProcess(($names -join ', '), 'Permanently remove these VMs, their checkpoints, and their listed disk files')) {
    foreach ($name in $names) {
        if ($targetVms.ContainsKey($name)) {
            $vm = $targetVms[$name]
            if ($vm.State -ne 'Off') {
                Write-Host "Turning off $name..."
                Stop-VM -VM $vm -TurnOff -Force -ErrorAction Stop
            }
            $snapshots = @(Get-VMSnapshot -VM $vm -ErrorAction Stop)
            if ($snapshots.Count -gt 0) {
                Write-Host "Removing checkpoints for $name; Hyper-V will merge their disks..."
                Remove-VMSnapshot -VMSnapshot $snapshots -Confirm:$false -ErrorAction Stop
            }
            $mergeTimer = [Diagnostics.Stopwatch]::StartNew()
            $nextProgress = 0
            while ($true) {
                $vm = Get-VM -Id $vm.Id -ErrorAction Stop
                if ($vm.State -ne 'Off') {
                    throw "VM '$name' is not off. Stop it and retry."
                }
                if (@(Get-VMSnapshot -VM $vm -ErrorAction Stop).Count -gt 0) {
                    throw "VM '$name' still has checkpoints. Check Hyper-V and retry."
                }
                $pendingDisks = @()
                foreach ($drive in @(Get-VMHardDiskDrive -VM $vm -ErrorAction Stop)) {
                    if ([string]::IsNullOrWhiteSpace($drive.Path)) {
                        throw "VM '$name' has a non-file disk attached. Detach it and retry."
                    }
                    $disk = [System.IO.Path]::GetFullPath($drive.Path)
                    if ($targets[$name] -notcontains $disk) {
                        if (-not $checkpointDisks[$name].ContainsKey($disk)) {
                            throw "VM '$name' has an unexpected disk '$disk'. Check Hyper-V and retry."
                        }
                        $pendingDisks += $disk
                    }
                }
                if ($pendingDisks.Count -eq 0) {
                    break
                }
                if ($mergeTimer.Elapsed.TotalSeconds -ge $MergeTimeoutSeconds) {
                    throw "Timed out after $MergeTimeoutSeconds seconds waiting for Hyper-V to merge disks for '$name': $($pendingDisks -join ', '). Check Hyper-V and retry; the VM and disks have not been deleted."
                }
                if ($mergeTimer.Elapsed.TotalSeconds -ge $nextProgress) {
                    Write-Host "Waiting for Hyper-V to merge checkpoint disks for ${name}: $($pendingDisks -join ', ')"
                    $nextProgress = $mergeTimer.Elapsed.TotalSeconds + 15
                }
                Start-Sleep -Seconds ([Math]::Min(5, [Math]::Max(1, [Math]::Ceiling($MergeTimeoutSeconds - $mergeTimer.Elapsed.TotalSeconds))))
            }
            Write-Host "Removing VM $name..."
            Remove-VM -VM $vm -Force -ErrorAction Stop
        }
        foreach ($path in $targets[$name]) {
            if (Test-Path -LiteralPath $path -PathType Leaf -ErrorAction Stop) {
                Write-Host "Deleting $path..."
                Remove-Item -LiteralPath $path -Force -ErrorAction Stop
            }
        }
    }
    Write-Host 'PVE node cleanup completed.'
} else {
    Write-Host 'PVE node cleanup was not performed.'
}
