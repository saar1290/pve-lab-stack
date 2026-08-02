param (
    [Parameter(Mandatory=$true)]
    [string]$PROXMoxHost,
    [Parameter(Mandatory=$true)]
    [string]$PVENodes,
    [Parameter(Mandatory=$true)]
    [string]$PVEIPs,
    [Parameter(Mandatory=$true)]
    [string]$HarborHostname,
    [Parameter(Mandatory=$true)]
    [string]$HarborIP,
    [Parameter(Mandatory=$true)]
    [AllowEmptyString()]
    [string]$TalosNodes,
    [Parameter(Mandatory=$true)]
    [AllowEmptyString()]
    [string]$TalosIPs,
    [Parameter(Mandatory=$true)]
    [string]$ArgoCDHostname,
    [Parameter(Mandatory=$true)]
    [string]$ArgoCDGrpcHostname,
    [Parameter(Mandatory=$true)]
    [string]$VaultHostname,
    [Parameter(Mandatory=$true)]
    [string]$IngressIP,
    [Parameter(Mandatory=$true)]
    [string]$Domain
)

# Add Hosts to the local hosts file

$hostsFile = "C:\Windows\System32\drivers\etc\hosts"

# Split comma-separated strings into arrays
$PVENodesList = $PVENodes -split ','
$PVEIPsList   = $PVEIPs   -split ','
$TalosNodesList = $TalosNodes -split ','
$TalosIPsList   = $TalosIPs   -split ','

# --- Run as Administrator Check ---
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Warning "This script requires Administrator privileges. Attempting to elevate..."
    Start-Process powershell.exe -Verb RunAs -ArgumentList "-File `"$PSCommandPath`" -PROXMoxHost `"$PROXMoxHost`" -PVENodes `"$PVENodes`" -PVEIPs `"$PVEIPs`" -HarborHostname `"$HarborHostname`" -HarborIP `"$HarborIP`" -TalosNodes `"$TalosNodes`" -TalosIPs `"$TalosIPs`" -ArgoCDHostname `"$ArgoCDHostname`" -ArgoCDGrpcHostname `"$ArgoCDGrpcHostname`" -VaultHostname `"$VaultHostname`" -IngressIP `"$IngressIP`" -Domain `"$Domain`""
    Write-Host "Script is running with elevated privileges. Please re-run the script if it does not automatically restart."
    exit
}

function Add-HostEntry([string]$ip, [string]$hostname) {
    $entry = "$ip`t$hostname"
    $hostsContent = Get-Content -Path $hostsFile -Raw
    if ($hostsContent -match [regex]::Escape($hostname)) {
        Write-Host "Entry for '$hostname' already exists, skipping."
        return
    }
    try {
        Add-Content -Path $hostsFile -Value $entry -ErrorAction Stop
        Write-Host "Successfully added '$entry' to the hosts file."
    }
    catch {
        Write-Error "Failed to add entry '$entry' to hosts file: $_"
    }
}

# --- Add Host Entries ---
if ($PROXMoxHost) {
    Add-HostEntry $PVEIPsList[0] $PROXMoxHost
}

for ($i = 0; $i -lt $PVENodesList.Count; $i++) {
    Add-HostEntry $PVEIPsList[$i] "$($PVENodesList[$i]).$Domain"
}

if ($HarborHostname -and $HarborIP) {
    Add-HostEntry $HarborIP $HarborHostname
}

if (-not [string]::IsNullOrWhiteSpace($TalosNodes) -and -not [string]::IsNullOrWhiteSpace($TalosIPs)) {
    if ($TalosNodesList.Count -ne $TalosIPsList.Count) {
        Write-Warning "TalosNodes count ($($TalosNodesList.Count)) does not match TalosIPs count ($($TalosIPsList.Count)). Using minimum count."
    }

    $talosCount = [Math]::Min($TalosNodesList.Count, $TalosIPsList.Count)
    for ($i = 0; $i -lt $talosCount; $i++) {
        if (-not [string]::IsNullOrWhiteSpace($TalosNodesList[$i]) -and -not [string]::IsNullOrWhiteSpace($TalosIPsList[$i])) {
            Add-HostEntry $TalosIPsList[$i] "$($TalosNodesList[$i]).$Domain"
        }
    }
}

if ($ArgoCDHostname -and $IngressIP) {
    Add-HostEntry $IngressIP $ArgoCDHostname
}

if ($ArgoCDGrpcHostname -and $IngressIP) {
    Add-HostEntry $IngressIP $ArgoCDGrpcHostname
}

if ($VaultHostname -and $IngressIP) {
    Add-HostEntry $IngressIP $VaultHostname
}
