# Adds the lab CA certificate to the Windows "Trusted Root Certification
# Authorities" store of the local machine. Only the certificate is needed;
# the CA private key never leaves ssl/.
# Terraform runs this when host_os = "windows"; you can also run it by hand:
#   .\scripts\workstation\windows\import-ca.ps1 -CertPath .\ssl\ca.crt
param (
    [Parameter(Mandatory = $true)]
    [string]$CertPath
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $CertPath -PathType Leaf)) {
    throw "CA certificate not found: $CertPath"
}
$CertPath = (Resolve-Path -LiteralPath $CertPath).Path

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host 'Administrator rights are needed to change the machine trust store. Approve the elevation prompt.'
    $process = Start-Process -FilePath 'powershell.exe' -Verb RunAs -Wait -PassThru -ArgumentList @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass',
        '-File', "`"$PSCommandPath`"",
        '-CertPath', "`"$CertPath`""
    )
    if ($process.ExitCode -ne 0) {
        throw "Importing the CA failed in the elevated window (exit code $($process.ExitCode))."
    }
    Write-Host "Imported $CertPath into the Trusted Root store."
    return
}

certutil -addstore -f Root $CertPath
if ($LASTEXITCODE -ne 0) {
    exit $LASTEXITCODE
}
