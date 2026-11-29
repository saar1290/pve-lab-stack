function Write-Step  { param($msg) Write-Host "  $msg" -ForegroundColor Cyan }
function Write-Ok    { param($msg) Write-Host "  [OK] $msg" -ForegroundColor Green }
function Write-Warn  { param($msg) Write-Host "  [!!] $msg" -ForegroundColor Yellow }
function Write-Doing { param($msg) Write-Host "  --> $msg" -ForegroundColor DarkCyan }

# -- Re-launch elevated if needed (choco requires admin rights) --------------
$currentPrincipal = New-Object Security.Principal.WindowsPrincipal(
    [Security.Principal.WindowsIdentity]::GetCurrent())
if (!$currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "  Not running elevated - relaunching as Administrator..." -ForegroundColor Yellow
    Start-Process powershell -Verb RunAs -ArgumentList @(
        "-NoExit", "-ExecutionPolicy", "Bypass", "-File", "`"$PSCommandPath`""
    )
    exit
}

Write-Host ""
Write-Host "========================================" -ForegroundColor DarkGray
Write-Host "   Lab Tools Setup" -ForegroundColor White
Write-Host "========================================" -ForegroundColor DarkGray
Write-Host ""

# -- Load tool versions from versions.json -----------------------------------
$versionsFile = Join-Path $PSScriptRoot "..\versions.json"   # shared with linux/setup-lab-tools.sh
$versions = Get-Content $versionsFile -ErrorAction Stop | ConvertFrom-Json
Write-Ok "Loaded versions from versions.json"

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
Write-Step "Checking jq..."
if (Get-Command jq -ErrorAction SilentlyContinue) {
    Write-Doing "jq found - upgrading to the latest version..."
    choco upgrade jq -y --force
} else {
    Write-Doing "jq not found - installing..."
    choco install jq -y --force
}
Write-Ok "jq ready."

# -- base64 ------------------------------------------------------------------
Write-Step "Checking base64..."
if (Get-Command base64 -ErrorAction SilentlyContinue) {
    Write-Doing "base64 found - upgrading to the latest version..."
    choco upgrade base64 -y --force
} else {
    Write-Doing "base64 not found - installing..."
    choco install base64 -y --force
}
Write-Ok "base64 ready."

# -- grep (GNU grep for Windows; used by the manuals' check commands) --------
Write-Step "Checking grep..."
if (Get-Command grep -ErrorAction SilentlyContinue) {
    Write-Doing "grep found - upgrading to the latest version..."
    choco upgrade grep -y --force
} else {
    Write-Doing "grep not found - installing..."
    choco install grep -y --force
}
Write-Ok "grep ready."

# -- sops: install or upgrade ------------------------------------------------
Write-Step "Checking sops..."
if (Get-Command sops -ErrorAction SilentlyContinue) {
    Write-Doing "sops found - upgrading to the latest version..."
    choco upgrade sops -y --force
} else {
    Write-Doing "sops not found - installing..."
    choco install sops -y --force
}
Write-Ok "sops ready."

# -- age (encryption backend for sops): install or upgrade -------------------
# Chocolatey package id is "age.portable"; it provides age.exe and age-keygen.exe.
Write-Step "Checking age..."
if (Get-Command age -ErrorAction SilentlyContinue) {
    Write-Doing "age found - upgrading to the latest version..."
    choco upgrade age.portable -y --force
} else {
    Write-Doing "age not found - installing..."
    choco install age.portable -y --force
}
Write-Ok "age ready."

# -- age key for sops (idempotent; never overwrites an existing key) ---------
# sops looks for age keys at %AppData%\sops\age\keys.txt by default on Windows.
# This private key decrypts every secret in the repo: back it up, never commit it.
Write-Step "Checking sops age key..."
$ageKeyDir  = Join-Path $env:APPDATA "sops\age"
$ageKeyFile = Join-Path $ageKeyDir "keys.txt"
if (!(Test-Path $ageKeyFile)) {
    Write-Doing "No age key found - generating one..."
    New-Item -ItemType Directory -Path $ageKeyDir -Force | Out-Null
    # choco shims may not be on PATH in this session yet; refresh before calling.
    $env:PATH = [System.Environment]::GetEnvironmentVariable('PATH', 'Machine') + ';' +
                [System.Environment]::GetEnvironmentVariable('PATH', 'User')
    age-keygen -o $ageKeyFile
    if ($LASTEXITCODE -ne 0) {
        Write-Warn "age-keygen failed (exit $LASTEXITCODE)."
        exit 1
    }
    Write-Ok "age key created at $ageKeyFile - BACK IT UP."
} else {
    Write-Ok "age key already exists at $ageKeyFile (left untouched)."
}
$agePublicKey = (Select-String -Path $ageKeyFile -Pattern '^# public key: (age1\S+)').Matches[0].Groups[1].Value

# -- terraform: install or upgrade --------------------------------------------
Write-Step "Checking terraform..."
if (Get-Command terraform -ErrorAction SilentlyContinue) {
    Write-Doing "terraform found - upgrading to the latest version..."
    choco upgrade terraform -y --force
} else {
    Write-Doing "terraform not found - installing..."
    choco install terraform -y --force
}
Write-Ok "terraform ready."

# -- packer: install or upgrade ----------------------------------------------
Write-Step "Checking packer..."
if (Get-Command packer -ErrorAction SilentlyContinue) {
    Write-Doing "packer found - upgrading to the latest version..."
    choco upgrade packer -y --force
} else {
    Write-Doing "packer not found - installing..."
    choco install packer -y --force
}
Write-Ok "packer ready."

# -- kubectl: install or upgrade ---------------------------------------------
# Chocolatey community package id for kubectl is "kubernetes-cli" ("kubectl" is not a valid id).
Write-Step "Checking kubectl..."
# Stop any running kubectl.exe first - shimgen can't replace a locked binary during upgrade.
Get-Process kubectl -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
if (Get-Command kubectl -ErrorAction SilentlyContinue) {
    Write-Doing "kubectl found - upgrading to the latest version..."
    choco upgrade kubernetes-cli -y --force
} else {
    Write-Doing "kubectl not found - installing..."
    choco install kubernetes-cli -y --force
}
Write-Ok "kubectl ready."

# -- kubens (standalone) -----------------------------------------------------
Write-Step "Checking kubens..."
if (Get-Command kubens -ErrorAction SilentlyContinue) {
    Write-Doing "kubens found - upgrading to the latest version..."
    choco upgrade kubens -y --force
} else {
    Write-Doing "kubens not found - installing..."
    choco install kubens -y --force
}
Write-Ok "kubens ready."

# -- kubectx -----------------------------------------------------------------
Write-Step "Checking kubectx..."
if (Get-Command kubectx -ErrorAction SilentlyContinue) {
    Write-Doing "kubectx found - upgrading to the latest version..."
    choco upgrade kubectx -y --force
} else {
    Write-Doing "kubectx not found - installing..."
    choco install kubectx -y --force
}
Write-Ok "kubectx ready."

# -- kubecolor (not in Chocolatey; use winget) --------------------------------
Write-Step "Installing/upgrading kubecolor..."
winget install Kubecolor.kubecolor --accept-package-agreements --accept-source-agreements --force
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

# -- Permanent TALOSCONFIG env variable (idempotent) -------------------------
# talosctl's built-in default is ~\.talos\config - ours is fetched as "talosconfig", so it must be pointed to explicitly.
Write-Step "Configuring TALOSCONFIG environment variable..."
$talosconfigPath = "$HOME\.talos\talosconfig"
$currentTalosconfig = [System.Environment]::GetEnvironmentVariable('TALOSCONFIG', 'User')
if ($currentTalosconfig -ne $talosconfigPath) {
    [System.Environment]::SetEnvironmentVariable('TALOSCONFIG', $talosconfigPath, 'User')
    Write-Ok "TALOSCONFIG set to $talosconfigPath (User scope, permanent)."
} else {
    Write-Ok "TALOSCONFIG already set to $talosconfigPath."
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
    $existing = $null
    try {
        $existing = & $talosBin version --client 2>$null | Select-String -Pattern 'Tag:\s*(v[\d.]+)'
    } catch {
        $existing = $null
    }
    if ($existing -and $existing.Matches[0].Groups[1].Value -eq $talosVersion) {
        Write-Ok "talosctl $talosVersion already installed."
        $needsInstall = $false
    } else {
        Write-Doing "Found different version or corrupt binary - reinstalling talosctl $talosVersion..."
        Remove-Item $talosBin -Force -ErrorAction SilentlyContinue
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

# -- kubeconfig-merge --------------------------------------------------------
# Not in Chocolatey/winget; always fetch the latest release binary.
Write-Step "Installing/upgrading kubeconfig-merge..."
$kcmDir = "$env:ProgramData\kubeconfig-merge"
$kcmBin = "$kcmDir\kubeconfig-merge.exe"
$kcmTmp = "$kcmBin.download"

if (!(Test-Path $kcmDir)) {
    New-Item -ItemType Directory -Path $kcmDir -Force | Out-Null
}

$kcmUrl = "https://github.com/btungut/kubeconfig-merge/releases/latest/download/kubeconfig-merge_windows_amd64.exe"
Write-Doing "Downloading kubeconfig-merge (latest) from GitHub..."
curl.exe -fL -o $kcmTmp $kcmUrl --progress-bar
if ($LASTEXITCODE -ne 0) {
    Remove-Item $kcmTmp -Force -ErrorAction SilentlyContinue
    Write-Warn "curl.exe failed (exit $LASTEXITCODE) - kubeconfig-merge download failed."
    exit 1
}
Get-Process kubeconfig-merge -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Move-Item $kcmTmp $kcmBin -Force
Write-Ok "kubeconfig-merge downloaded."

$userPath = [System.Environment]::GetEnvironmentVariable('PATH', 'User')
if ($userPath -notlike "*$kcmDir*") {
    [System.Environment]::SetEnvironmentVariable('PATH', "$userPath;$kcmDir", 'User')
    $env:PATH += ";$kcmDir"
    Write-Ok "Added $kcmDir to user PATH."
} else {
    Write-Ok "$kcmDir already in PATH."
}
Write-Ok "kubeconfig-merge ready."

Write-Host ""
Write-Host "========================================" -ForegroundColor DarkGray
Write-Host " All done! " -ForegroundColor Green -NoNewline
Write-Host "Restart your shell or run " -ForegroundColor Gray -NoNewline
Write-Host ". `$PROFILE" -ForegroundColor Yellow
Write-Host ""
Write-Host "  Tools installed:" -ForegroundColor DarkGray
Write-Host "    jq         : $(& jq --version 2>&1)" -ForegroundColor DarkGray
Write-Host "    base64     : ready" -ForegroundColor DarkGray
Write-Host "    grep       : $(& grep --version 2>&1 | Select-Object -First 1)" -ForegroundColor DarkGray
Write-Host "    sops       : $(& sops --version 2>&1 | Select-Object -First 1)" -ForegroundColor DarkGray
Write-Host "    age        : $(& age --version 2>&1)" -ForegroundColor DarkGray
Write-Host "    terraform  : $(& terraform --version 2>&1 | Select-Object -First 1)" -ForegroundColor DarkGray
Write-Host "    packer     : $(& packer --version 2>&1)" -ForegroundColor DarkGray
Write-Host "    kubectl    : $(& kubectl version --client 2>&1 | Select-Object -First 1)" -ForegroundColor DarkGray
Write-Host "    kubens     : ready" -ForegroundColor DarkGray
Write-Host "    kubectx    : ready" -ForegroundColor DarkGray
Write-Host "    kubecolor  : ready" -ForegroundColor DarkGray
Write-Host "    talosctl   : $talosVersion -> $talosBin" -ForegroundColor DarkGray
Write-Host "    kubeconfig-merge: $kcmBin" -ForegroundColor DarkGray
Write-Host ""
Write-Host "  Aliases  : " -ForegroundColor DarkGray -NoNewline
Write-Host "k" -ForegroundColor Cyan -NoNewline
Write-Host "=kubecolor  " -ForegroundColor Gray -NoNewline
Write-Host "kn" -ForegroundColor Cyan -NoNewline
Write-Host "=kubens  " -ForegroundColor Gray -NoNewline
Write-Host "kx" -ForegroundColor Cyan -NoNewline
Write-Host "=kubectx" -ForegroundColor Gray
Write-Host "  KUBECONFIG : $kubeconfigPath" -ForegroundColor DarkGray
Write-Host "  TALOSCONFIG: $talosconfigPath" -ForegroundColor DarkGray
Write-Host "  SOPS key   : $ageKeyFile (back it up, never commit)" -ForegroundColor DarkGray
Write-Host "  age pubkey : $agePublicKey  (use in .sops.yaml)" -ForegroundColor DarkGray
Write-Host "  Completion: k <TAB> works just like kubectl <TAB>" -ForegroundColor DarkGray
Write-Host "  Colors   : k/kubectl output is colorized via kubecolor" -ForegroundColor DarkGray
Write-Host "========================================" -ForegroundColor DarkGray
Write-Host ""