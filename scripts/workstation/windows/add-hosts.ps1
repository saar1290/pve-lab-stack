# Adds the lab names to the Windows hosts file (add-hosts.sh is the Linux/macOS
# counterpart). Run it once before
# `terraform apply` in infrastructure/. The defaults match infrastructure/main.tf;
# if you change addresses or names there, change them here too (or pass them).
param (
    [string]$PROXMoxHost        = 'prox.lab.local',
    [string]$PVENodes           = 'pve-node-1,pve-node-2,pve-node-3',
    [string]$PVEIPs             = '192.168.100.100,192.168.100.101,192.168.100.102',
    [string]$HarborHostname     = 'harbor.lab.local',
    [string]$HarborIP           = '192.168.100.104',
    [string]$DnsHostname        = 'dns.lab.local',
    [string]$DnsIP              = '192.168.100.53',
    [string]$ArgoCDHostname     = 'argocd.lab.local',
    [string]$ArgoCDGrpcHostname = 'argocd-grpc.lab.local',
    [string]$ArgoCDIP           = '192.168.100.107',
    [string]$Domain             = 'lab.local',
    [string]$ManagementHostname = 'management.lab.local',
    [string]$ManagementIP       = '192.168.100.106',
    [string]$TalosVIP           = '192.168.100.240',
    [string]$TalosHostname      = 'talos.lab.local'
)

# Add Hosts to the local hosts file

$hostsFile = "C:\Windows\System32\drivers\etc\hosts"

# One-time backup so entries can always be recovered if something goes wrong.
$hostsBackup = "$hostsFile.bak"
if (!(Test-Path $hostsBackup)) {
    Copy-Item -Path $hostsFile -Destination $hostsBackup
    Write-Host "Backed up hosts file to $hostsBackup"
}

# Split comma-separated strings into arrays
$PVENodesList = $PVENodes -split ','
$PVEIPsList   = $PVEIPs   -split ','

# --- Run as Administrator Check ---
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Warning "This script requires Administrator privileges. Attempting to elevate..."
    Start-Process powershell.exe -Verb RunAs -ArgumentList "-File `"$PSCommandPath`" -PROXMoxHost `"$PROXMoxHost`" -PVENodes `"$PVENodes`" -PVEIPs `"$PVEIPs`" -HarborHostname `"$HarborHostname`" -HarborIP `"$HarborIP`" -DnsHostname `"$DnsHostname`" -DnsIP `"$DnsIP`" -ArgoCDHostname `"$ArgoCDHostname`" -ArgoCDGrpcHostname `"$ArgoCDGrpcHostname`" -ManagementHostname `"$ManagementHostname`" -ManagementIP `"$ManagementIP`" -ArgoCDIP `"$ArgoCDIP`" -TalosVIP `"$TalosVIP`" -TalosHostname `"$TalosHostname`" -Domain `"$Domain`""
    Write-Host "Script is running with elevated privileges. Please re-run the script if it does not automatically restart."
    exit
}

function Add-HostEntry([string]$ip, [string]$hostname) {
    $pattern = "^\s*\S+\s+$([regex]::Escape($hostname))\s*$"

    $matchIndex = -1
    for ($i = 0; $i -lt $script:hostsLines.Count; $i++) {
        if ($script:hostsLines[$i] -match $pattern) {
            $matchIndex = $i
            break
        }
    }

    $entry = "$ip`t$hostname"
    if ($matchIndex -ge 0) {
        if ($script:hostsLines[$matchIndex] -eq $entry) {
            Write-Host "Entry for '$hostname' already up to date, skipping."
            return
        }
        Write-Host "Replacing existing entry for '$hostname' with '$entry'."
        $script:hostsLines[$matchIndex] = $entry
    } else {
        Write-Host "Adding missing entry '$entry'."
        $script:hostsLines += $entry
    }
    $script:hostsChanged = $true
}

# --- Look up the current hosts file once; every entry below is added/replaced ---
# in-memory and written back in a single pass. Lines that are not explicitly
# targeted by Add-HostEntry (e.g. localhost, comments) are never touched.
$hostsRaw            = Get-Content -Path $hostsFile -Raw
$hostsEol            = if ($hostsRaw -match "`r`n") { "`r`n" } else { "`n" }
$script:hostsLines   = @($hostsRaw -split "`r?`n")
$script:hostsChanged = $false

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

if ($DnsHostname -and $DnsIP) {
    Add-HostEntry $DnsIP $DnsHostname
}

if ($ArgoCDHostname -and $ArgoCDIP) {
    Add-HostEntry $ArgoCDIP $ArgoCDHostname
}

if ($ArgoCDGrpcHostname -and $ArgoCDIP) {
    Add-HostEntry $ArgoCDIP $ArgoCDGrpcHostname
}

if ($ManagementHostname -and $ManagementIP) {
    Add-HostEntry $ManagementIP $ManagementHostname
}

if ($TalosHostname -and $TalosVIP) {
    Add-HostEntry $TalosVIP $TalosHostname
}

# --- Write back only if something actually changed ---
if ($script:hostsChanged) {
    try {
        Set-Content -Path $hostsFile -Value ($script:hostsLines -join $hostsEol) -NoNewline -ErrorAction Stop
        Write-Host "Hosts file updated successfully."
    }
    catch {
        Write-Error "Failed to write hosts file: $_"
    }
} else {
    Write-Host "No changes needed - hosts file already up to date."
}
