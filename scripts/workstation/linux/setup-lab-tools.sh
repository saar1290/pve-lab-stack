#!/usr/bin/env bash
# Installs the workstation tools on Linux (counterpart of windows/setup-lab-tools.ps1):
# jq, base64, grep, sops, age, terraform, packer, kubectl, kubens, kubectx,
# kubecolor, talosctl and kubeconfig-merge.
#   bash scripts/workstation/linux/setup-lab-tools.sh
# - Run it as your normal user; it uses sudo for the system installs.
# - Binaries go to /usr/local/bin. Re-run it any time to upgrade.
# - Creates your SOPS age key if missing; never overwrites an existing one.
# - Adds a managed block to ~/.bashrc (aliases, completion, KUBECONFIG, TALOSCONFIG).
# Supports Debian/Ubuntu (apt) and Fedora/RHEL (dnf), on amd64 and arm64.
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
versions_file="$script_dir/../versions.json"
bin_dir="/usr/local/bin"

step() { printf '\033[36m  %s\033[0m\n' "$*"; }
ok()   { printf '\033[32m  [OK] %s\033[0m\n' "$*"; }
warn() { printf '\033[33m  [!!] %s\033[0m\n' "$*" >&2; }

if [ "$(id -u)" -eq 0 ]; then
  warn "Run this as your normal user, not root: it sets up your ~/.bashrc and SOPS key, and uses sudo where needed."
  exit 1
fi

case "$(uname -m)" in
  x86_64 | amd64)  arch="amd64"; kubectx_arch="x86_64" ;;
  aarch64 | arm64) arch="arm64"; kubectx_arch="arm64" ;;
  *) warn "Unsupported CPU architecture: $(uname -m)"; exit 1 ;;
esac

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

echo
echo "========================================"
echo "   Lab Tools Setup (Linux)"
echo "========================================"
echo

# -- Base packages (jq, base64 from coreutils, grep, and what the installs need)
step "Installing base packages..."
if command -v apt-get >/dev/null 2>&1; then
  sudo apt-get update -qq
  sudo apt-get install -y -qq curl ca-certificates jq unzip tar grep coreutils bash-completion
elif command -v dnf >/dev/null 2>&1; then
  sudo dnf install -y -q curl ca-certificates jq unzip tar grep coreutils bash-completion
else
  warn "Neither apt-get nor dnf found. Install curl, jq, unzip, tar, grep and coreutils, then re-run."
  exit 1
fi
ok "jq, base64, grep ready."

# -- Helpers -----------------------------------------------------------------
# Tag of the latest GitHub release, read from the redirect (no API rate limit).
latest_tag() {
  curl -fsSLI -o /dev/null -w '%{url_effective}' "https://github.com/$1/releases/latest" | sed 's#.*/tag/##'
}
download() { curl -fsSL --retry 3 -o "$2" "$1"; }
install_bin() { sudo install -m 0755 "$1" "$bin_dir/$2"; }

# HashiCorp tools: latest version from the checkpoint API, zip from releases.hashicorp.com.
install_hashicorp() {
  local name="$1" version
  version="$(curl -fsSL "https://checkpoint-api.hashicorp.com/v1/check/$name" | jq -r .current_version)"
  download "https://releases.hashicorp.com/$name/$version/${name}_${version}_linux_${arch}.zip" "$tmp/$name.zip"
  unzip -o -q "$tmp/$name.zip" "$name" -d "$tmp"
  install_bin "$tmp/$name" "$name"
  ok "$name $version ready."
}

# -- sops --------------------------------------------------------------------
step "Installing sops..."
tag="$(latest_tag getsops/sops)"
download "https://github.com/getsops/sops/releases/download/$tag/sops-$tag.linux.$arch" "$tmp/sops"
install_bin "$tmp/sops" sops
ok "sops $tag ready."

# -- age (encryption backend for sops) ---------------------------------------
step "Installing age..."
tag="$(latest_tag FiloSottile/age)"
download "https://github.com/FiloSottile/age/releases/download/$tag/age-$tag-linux-$arch.tar.gz" "$tmp/age.tar.gz"
tar -xzf "$tmp/age.tar.gz" -C "$tmp"
install_bin "$tmp/age/age" age
install_bin "$tmp/age/age-keygen" age-keygen
ok "age $tag ready."

# -- age key for sops (never overwrites an existing key) ---------------------
# sops looks for age keys at $XDG_CONFIG_HOME/sops/age/keys.txt (default ~/.config/...).
# This private key decrypts every secret in the repo: back it up, never commit it.
step "Checking sops age key..."
age_key_file="${XDG_CONFIG_HOME:-$HOME/.config}/sops/age/keys.txt"
if [ ! -f "$age_key_file" ]; then
  mkdir -p "$(dirname "$age_key_file")"
  (umask 077 && age-keygen -o "$age_key_file")
  ok "age key created at $age_key_file - BACK IT UP."
else
  ok "age key already exists at $age_key_file (left untouched)."
fi
age_public_key="$(age-keygen -y "$age_key_file")"

# -- terraform and packer ----------------------------------------------------
step "Installing terraform..."
install_hashicorp terraform
step "Installing packer..."
install_hashicorp packer

# -- kubectl -----------------------------------------------------------------
step "Installing kubectl..."
kubectl_version="$(curl -fsSL https://dl.k8s.io/release/stable.txt)"
download "https://dl.k8s.io/release/$kubectl_version/bin/linux/$arch/kubectl" "$tmp/kubectl"
install_bin "$tmp/kubectl" kubectl
ok "kubectl $kubectl_version ready."

# -- kubectx and kubens ------------------------------------------------------
step "Installing kubectx and kubens..."
tag="$(latest_tag ahmetb/kubectx)"
for tool in kubectx kubens; do
  download "https://github.com/ahmetb/kubectx/releases/download/$tag/${tool}_${tag}_linux_${kubectx_arch}.tar.gz" "$tmp/$tool.tar.gz"
  tar -xzf "$tmp/$tool.tar.gz" -C "$tmp" "$tool"
  install_bin "$tmp/$tool" "$tool"
done
ok "kubectx and kubens $tag ready."

# -- kubecolor ---------------------------------------------------------------
step "Installing kubecolor..."
tag="$(latest_tag kubecolor/kubecolor)"
download "https://github.com/kubecolor/kubecolor/releases/download/$tag/kubecolor_${tag#v}_linux_${arch}.tar.gz" "$tmp/kubecolor.tar.gz"
tar -xzf "$tmp/kubecolor.tar.gz" -C "$tmp" kubecolor
install_bin "$tmp/kubecolor" kubecolor
ok "kubecolor $tag ready."

# -- talosctl (pinned in versions.json, same as on Windows) ------------------
step "Installing talosctl..."
talos_version="$(jq -r .talosctl "$versions_file")"
download "https://github.com/siderolabs/talos/releases/download/$talos_version/talosctl-linux-$arch" "$tmp/talosctl"
install_bin "$tmp/talosctl" talosctl
ok "talosctl $talos_version ready."

# -- kubeconfig-merge (always the latest release) ----------------------------
step "Installing kubeconfig-merge..."
download "https://github.com/btungut/kubeconfig-merge/releases/latest/download/kubeconfig-merge_linux_$arch" "$tmp/kubeconfig-merge"
install_bin "$tmp/kubeconfig-merge" kubeconfig-merge
ok "kubeconfig-merge ready."

# -- ~/.bashrc block (replaced on every run, so it stays idempotent) ---------
step "Configuring ~/.bashrc..."
profile="$HOME/.bashrc"
begin_marker="# >>> pve-lab-stack >>>"
end_marker="# <<< pve-lab-stack <<<"
touch "$profile"
awk -v b="$begin_marker" -v e="$end_marker" '$0 == b { skip = 1 } !skip { print } $0 == e { skip = 0 }' "$profile" > "$tmp/bashrc"
cat >> "$tmp/bashrc" <<'EOF'
# >>> pve-lab-stack >>>
# Managed by scripts/workstation/linux/setup-lab-tools.sh; re-running it replaces this block.
export KUBECONFIG="$HOME/.kube/config.yaml"
export TALOSCONFIG="$HOME/.talos/talosconfig"
alias k=kubecolor
alias kn=kubens
alias kx=kubectx
if command -v kubectl >/dev/null 2>&1; then
  source <(kubectl completion bash)
  complete -o default -F __start_kubectl k
fi
# <<< pve-lab-stack <<<
EOF
cp "$tmp/bashrc" "$profile"
ok "~/.bashrc updated."

echo
echo "========================================"
echo " All done! Open a new shell or run: source ~/.bashrc"
echo
echo "  Tools installed:"
echo "    jq         : $(jq --version)"
echo "    grep       : $(grep --version | head -n 1)"
echo "    sops       : $(sops --version 2>&1 | head -n 1)"
echo "    age        : $(age --version)"
echo "    terraform  : $(terraform version | head -n 1)"
echo "    packer     : $(packer version | head -n 1)"
echo "    kubectl    : $kubectl_version"
echo "    talosctl   : $talos_version"
echo "    kubectx, kubens, kubecolor, kubeconfig-merge: ready"
echo
echo "  Aliases    : k=kubecolor  kn=kubens  kx=kubectx"
echo "  KUBECONFIG : $HOME/.kube/config.yaml"
echo "  TALOSCONFIG: $HOME/.talos/talosconfig"
echo "  SOPS key   : $age_key_file (back it up, never commit)"
echo "  age pubkey : $age_public_key  (use in .sops.yaml)"
echo "========================================"
echo
