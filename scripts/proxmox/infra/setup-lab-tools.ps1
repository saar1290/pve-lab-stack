function Write-Step  { param($msg) Write-Host "  $msg" -ForegroundColor Cyan }
function Write-Ok    { param($msg) Write-Host "  [OK] $msg" -ForegroundColor Green }
function Write-Warn  { param($msg) Write-Host "  [!!] $msg" -ForegroundColor Yellow }
function Write-Doing { param($msg) Write-Host "  --> $msg" -ForegroundColor DarkCyan }

$ConfirmPreference = 'None'
$PSDefaultParameterValues['*:Confirm'] = $false

Write-Host ""
Write-Host "========================================" -ForegroundColor DarkGray
Write-Host "   Lab Tools Setup" -ForegroundColor White
Write-Host "========================================" -ForegroundColor DarkGray
Write-Host ""

# -- Load tool versions from versions.json -----------------------------------
$versionsFile = Join-Path $PSScriptRoot "versions.json"
if (!(Test-Path $versionsFile)) {
    Write-Warn "versions.json not found at $versionsFile - built-in tool versions will be used where needed"
    $versions = @{ talosctl = "latest"; terraform = "latest"; packer = "1.15.4" }
} else {
    $versions = Get-Content $versionsFile | ConvertFrom-Json
    Write-Ok "Loaded versions from versions.json"
}

function Install-ChocoPackage {
    param(
        [Parameter(Mandatory = $true)][string]$PackageName,
        [Parameter(Mandatory = $true)][string]$DisplayName,
        [string]$Version = "latest"
    )

    Write-Step "Installing/upgrading $DisplayName..."

    $isInstalled = $null -ne (Get-Command $PackageName -ErrorAction SilentlyContinue)
    $action = if ($isInstalled) { "upgrade" } else { "install" }
    $args = @($action, $PackageName, '-y')

    if ($Version -and $Version -ne 'latest') {
        $args += @('--version', $Version)
        Write-Doing "$DisplayName $Version requested via versions.json..."
    }

    choco @args
    Write-Ok "$DisplayName ready."
}

function Install-HashiCorpBinary {
    param(
        [Parameter(Mandatory = $true)][string]$ToolName,
        [Parameter(Mandatory = $true)][string]$Version,
        [Parameter(Mandatory = $true)][string]$InstallDir
    )

    $binaryPath = Join-Path $InstallDir "$ToolName.exe"
    $zipPath = Join-Path $env:TEMP "${ToolName}_${Version}_windows_amd64.zip"
    $downloadUrl = "https://releases.hashicorp.com/$ToolName/$Version/${ToolName}_${Version}_windows_amd64.zip"

    if (!(Test-Path $InstallDir)) {
        New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null
    }

    $needsInstall = $true
    if (Test-Path $binaryPath) {
        $installedVersionOutput = & $binaryPath version 2>$null
        if ($installedVersionOutput -match [regex]::Escape($Version)) {
            Write-Ok "$ToolName $Version already installed."
            $needsInstall = $false
        } else {
            Write-Doing "Found different $ToolName version - reinstalling $Version..."
        }
    }

    if ($needsInstall) {
        Write-Doing "Downloading $ToolName $Version from HashiCorp releases..."
        curl.exe -L -o $zipPath $downloadUrl --progress-bar
        if ($LASTEXITCODE -ne 0) {
            Write-Warn "curl.exe failed (exit $LASTEXITCODE) while downloading $ToolName."
            exit 1
        }

        if (Test-Path $binaryPath) {
            Remove-Item $binaryPath -Force
        }

        Expand-Archive -Path $zipPath -DestinationPath $InstallDir -Force
        Remove-Item $zipPath -Force -ErrorAction SilentlyContinue
        Write-Ok "$ToolName $Version installed."
    }

    return $binaryPath
}

function Get-ChocoInstalledVersion {
    param(
        [Parameter(Mandatory = $true)][string]$PackageName
    )

    $output = choco list --limit-output --exact $PackageName 2>$null | Select-Object -First 1
    if ($output -match '^[^|]+\|(.+)$') {
        return $Matches[1]
    }

    return 'unknown'
}

function Get-WingetInstalledVersion {
    param(
        [Parameter(Mandatory = $true)][string]$PackageId
    )

    $output = winget list --id $PackageId --exact --accept-source-agreements 2>$null
    $pattern = [regex]::Escape($PackageId) + '\s+([^\s]+)\s+\S+$'
    $match = $output | Select-String -Pattern $pattern | Select-Object -First 1
    if ($match) {
        return ([regex]::Match($match.Line, $pattern)).Groups[1].Value
    }

    return 'unknown'
}

function Get-CommandInstalledVersion {
    param(
        [Parameter(Mandatory = $true)][string]$CommandPath,
        [Parameter(Mandatory = $true)][scriptblock]$Resolver
    )

    if (!(Test-Path $CommandPath)) {
        return 'unknown'
    }

    $resolved = & $Resolver
    if ($resolved) {
        return ($resolved | Select-Object -First 1).ToString().Trim()
    }

    return 'unknown'
}

# -- Ensure Chocolatey is available -----------------------------------------
Write-Step "Checking Chocolatey..."
if (!(Get-Command choco -ErrorAction SilentlyContinue)) {
    Write-Doing "Chocolatey not found - installing..."
    Set-ExecutionPolicy Bypass -Scope Process -Force
    [System.Net.ServicePointManager]::SecurityProtocol = (
        [System.Net.ServicePointManager]::SecurityProtocol -bor 3072)
    Invoke-Expression ((New-Object System.Net.WebClient).DownloadString(
        'https://community.chocolatey.org/install.ps1'))
    Write-Ok "Chocolatey installed."
} else {
    Write-Ok "Chocolatey is already installed."
}

# -- jq ---------------------------------------------------------------------
Write-Step "Installing/upgrading jq..."
choco install jq -y
Write-Ok "jq ready."

# -- base64 ------------------------------------------------------------------
Write-Step "Installing/upgrading base64..."
choco install base64 -y
Write-Ok "base64 ready."

# -- vault CLI ---------------------------------------------------------------
Write-Step "Installing/upgrading vault CLI..."
choco install vault -y
Write-Ok "vault ready."

# -- terraform ---------------------------------------------------------------
Write-Step "Installing/upgrading terraform..."
$terraformVersion = if ($versions.terraform) { $versions.terraform } else { 'latest' }
Install-ChocoPackage -PackageName "terraform" -DisplayName "terraform" -Version $terraformVersion
$terraformCommand = Get-Command terraform -ErrorAction SilentlyContinue
$terraformBin = if ($terraformCommand) { $terraformCommand.Source } else { 'terraform' }
Write-Ok "terraform ready."

# -- kubectl: install or upgrade ---------------------------------------------
Write-Step "Checking kubectl..."
if (Get-Command kubectl -ErrorAction SilentlyContinue) {
    Write-Doing "kubectl found - upgrading to the latest version..."
    choco upgrade kubectl -y
} else {
    Write-Doing "kubectl not found - installing..."
    choco install kubectl -y
}
Write-Ok "kubectl ready."

# -- kubens (standalone) -----------------------------------------------------
Write-Step "Installing/upgrading kubens..."
choco install kubens -y
Write-Ok "kubens ready."

# -- kubectx -----------------------------------------------------------------
Write-Step "Installing/upgrading kubectx..."
choco install kubectx -y
Write-Ok "kubectx ready."

# -- kubecolor (not in Chocolatey; use winget) --------------------------------
Write-Step "Installing/upgrading kubecolor..."
$kubecolorInstalled = winget list --id Kubecolor.kubecolor --exact --accept-source-agreements 2>$null | Select-String -Pattern 'Kubecolor\.kubecolor|Kubecolor\.kubecolor'.Replace('\','')
if ($kubecolorInstalled) {
    winget upgrade --id Kubecolor.kubecolor --exact --silent --accept-package-agreements --accept-source-agreements --disable-interactivity
} else {
    winget install --id Kubecolor.kubecolor --exact --silent --accept-package-agreements --accept-source-agreements --disable-interactivity
}
Write-Ok "kubecolor ready."

# -- PowerShell profile: create if missing -----------------------------------
Write-Step "Checking PowerShell profile..."
if (!(Test-Path -Path $PROFILE)) {
    New-Item -Type File -Path $PROFILE -Force | Out-Null
    Write-Ok "Created PowerShell profile at $PROFILE"
} else {
    Write-Ok "Profile exists: $PROFILE"
}

# -- kubectl completion (idempotent) -----------------------------------------
Write-Step "Configuring kubectl shell completion..."
if (!(Select-String -Path $PROFILE -Pattern 'kubectl completion' -Quiet)) {
    Write-Doing "Adding kubectl completion to profile..."
    kubectl completion powershell | Add-Content -Path $PROFILE
    Write-Ok "kubectl completion added."
} else {
    Write-Ok "kubectl completion already present in profile."
}

# -- Permanent aliases (idempotent) ------------------------------------------
Write-Step "Configuring aliases..."
$aliasMap = @{
    'k'  = 'kubecolor'
    'kn' = 'kubens'
    'kx' = 'kubectx'
}

foreach ($alias in $aliasMap.GetEnumerator()) {
    $line = "Set-Alias -Name $($alias.Key) -Value $($alias.Value)"
    if (!(Select-String -Path $PROFILE -Pattern "Set-Alias.*\b$($alias.Key)\b" -Quiet)) {
        Add-Content -Path $PROFILE -Value $line
        Write-Ok "Added alias: $($alias.Key) -> $($alias.Value)"
    } else {
        Write-Warn "Alias '$($alias.Key)' already present in profile."
    }
}

# -- Permanent KUBECONFIG env variable (idempotent) -------------------------
Write-Step "Configuring KUBECONFIG environment variable..."
$kubeconfigPath = "$HOME\.kube\config.yaml"
$currentKubeconfig = [System.Environment]::GetEnvironmentVariable('KUBECONFIG', 'User')
if ($currentKubeconfig -ne $kubeconfigPath) {
    [System.Environment]::SetEnvironmentVariable('KUBECONFIG', $kubeconfigPath, 'User')
    Write-Ok "KUBECONFIG set to $kubeconfigPath (User scope, permanent)."
} else {
    Write-Ok "KUBECONFIG already set to $kubeconfigPath."
}

# -- Completion for aliases (idempotent) -------------------------------------
# kubectl completion powershell stores its scriptblock in $__kubectlCompleterBlock;
# register the same block for the 'k' alias so tab-completion works identically.
Write-Step "Configuring completion for aliases..."
if (!(Select-String -Path $PROFILE -Pattern '__kubectlCompleterBlock' -Quiet)) {
    Write-Doing "Adding alias completion to profile..."
    $completionLines = @(
        '',
        '# kubectl completion for aliases',
        'Register-ArgumentCompleter -Native -CommandName @(''k'') -ScriptBlock $__kubectlCompleterBlock'
    )
    $completionLines | Add-Content -Path $PROFILE
    Write-Ok "Alias completion added."
} else {
    Write-Ok "Alias completion already present in profile."
}

# -- talosctl ----------------------------------------------------------------
Write-Step "Installing talosctl..."
$talosVersion = $versions.talosctl
$talosDir     = "$env:ProgramData\talosctl"
$talosBin     = "$talosDir\talosctl.exe"

if (!(Test-Path $talosDir)) {
    New-Item -ItemType Directory -Path $talosDir -Force | Out-Null
}

$needsInstall = $true
if (Test-Path $talosBin) {
    $existing = & $talosBin version --client 2>&1 | Select-String -Pattern 'Tag:\s*(v[\d.]+)'
    if ($existing -and $existing.Matches[0].Groups[1].Value -eq $talosVersion) {
        Write-Ok "talosctl $talosVersion already installed."
        $needsInstall = $false
    } else {
        Write-Doing "Found different version - reinstalling talosctl $talosVersion..."
    }
}

if ($needsInstall) {
    $url = "https://github.com/siderolabs/talos/releases/download/$talosVersion/talosctl-windows-amd64.exe"
    Write-Doing "Downloading talosctl $talosVersion from GitHub..."
    # Use curl.exe instead of Invoke-WebRequest - IWR can silently produce a
    # corrupted/partial file when a TLS decryption error occurs mid-stream.
    curl.exe -L -o $talosBin $url --progress-bar
    if ($LASTEXITCODE -ne 0) {
        Write-Warn "curl.exe failed (exit $LASTEXITCODE) - download may be incomplete."
        exit 1
    }
    Write-Ok "talosctl $talosVersion downloaded."
}

# Add talosctl dir to user PATH if not already present
$userPath = [System.Environment]::GetEnvironmentVariable('PATH', 'User')
if ($userPath -notlike "*$talosDir*") {
    [System.Environment]::SetEnvironmentVariable('PATH', "$userPath;$talosDir", 'User')
    $env:PATH += ";$talosDir"
    Write-Ok "Added $talosDir to user PATH."
} else {
    Write-Ok "$talosDir already in PATH."
}
Write-Ok "talosctl ready."

# -- packer ------------------------------------------------------------------
Write-Step "Installing packer..."
$packerVersion = if ($versions.packer -and $versions.packer -ne 'latest') { $versions.packer } else { '1.15.4' }
$hashicorpBinDir = "$env:LOCALAPPDATA\HashiCorp\bin"
$packerBin = Install-HashiCorpBinary -ToolName "packer" -Version $packerVersion -InstallDir $hashicorpBinDir

if ($userPath -notlike "*$hashicorpBinDir*") {
    [System.Environment]::SetEnvironmentVariable('PATH', "$userPath;$hashicorpBinDir", 'User')
    $env:PATH += ";$hashicorpBinDir"
    $userPath = [System.Environment]::GetEnvironmentVariable('PATH', 'User')
    Write-Ok "Added $hashicorpBinDir to user PATH."
} else {
    Write-Ok "$hashicorpBinDir already in PATH."
}
Write-Ok "packer ready."

$jqInstalledVersion = Get-ChocoInstalledVersion -PackageName 'jq'
$base64InstalledVersion = Get-ChocoInstalledVersion -PackageName 'base64'
$vaultInstalledVersion = Get-ChocoInstalledVersion -PackageName 'vault'
$kubectlInstalledVersion = Get-ChocoInstalledVersion -PackageName 'kubectl'
$kubensInstalledVersion = Get-ChocoInstalledVersion -PackageName 'kubens'
$kubectxInstalledVersion = Get-ChocoInstalledVersion -PackageName 'kubectx'
$kubecolorInstalledVersion = Get-WingetInstalledVersion -PackageId 'Kubecolor.kubecolor'
$terraformInstalledVersion = Get-ChocoInstalledVersion -PackageName 'terraform'
$talosInstalledVersion = Get-CommandInstalledVersion -CommandPath $talosBin -Resolver { (& $talosBin version --client 2>&1 | Select-String -Pattern 'Tag:\s*(v[\d.]+)' | Select-Object -First 1).Matches[0].Groups[1].Value }
$packerInstalledVersion = Get-CommandInstalledVersion -CommandPath $packerBin -Resolver { & $packerBin version 2>$null | Select-Object -First 1 }

Write-Host ""
Write-Host "========================================" -ForegroundColor DarkGray
Write-Host " All done! " -ForegroundColor Green -NoNewline
Write-Host "Restart your shell or run " -ForegroundColor Gray -NoNewline
Write-Host ". `$PROFILE" -ForegroundColor Yellow
Write-Host ""
Write-Host "  Aliases  : " -ForegroundColor DarkGray -NoNewline
Write-Host "k" -ForegroundColor Cyan -NoNewline
Write-Host "=kubecolor  " -ForegroundColor Gray -NoNewline
Write-Host "kn" -ForegroundColor Cyan -NoNewline
Write-Host "=kubens  " -ForegroundColor Gray -NoNewline
Write-Host "kx" -ForegroundColor Cyan -NoNewline
Write-Host "=kubectx" -ForegroundColor Gray
Write-Host "  jq       : $jqInstalledVersion" -ForegroundColor DarkGray
Write-Host "  base64   : $base64InstalledVersion" -ForegroundColor DarkGray
Write-Host "  vault    : $vaultInstalledVersion" -ForegroundColor DarkGray
Write-Host "  kubectl  : $kubectlInstalledVersion" -ForegroundColor DarkGray
Write-Host "  kubens   : $kubensInstalledVersion" -ForegroundColor DarkGray
Write-Host "  kubectx  : $kubectxInstalledVersion" -ForegroundColor DarkGray
Write-Host "  kubecolor: $kubecolorInstalledVersion" -ForegroundColor DarkGray
Write-Host "  terraform: $terraformInstalledVersion -> $terraformBin" -ForegroundColor DarkGray
Write-Host "  talosctl : $talosInstalledVersion -> $talosBin" -ForegroundColor DarkGray
Write-Host "  packer   : $packerInstalledVersion -> $packerBin" -ForegroundColor DarkGray
Write-Host "  Completion: k <TAB> works just like kubectl <TAB>" -ForegroundColor DarkGray
Write-Host "  Colors   : k/kubectl output is colorized via kubecolor" -ForegroundColor DarkGray
Write-Host "========================================" -ForegroundColor DarkGray
Write-Host ""

