#! /bin/bash

# This script generates an image for the AIS lab. It is based on the Ubuntu 22.04 image and includes the necessary packages and configurations for the lab.
# The script should be run from the root of the pve-lab-stack repository.

version="${1}"
iso_base_url="${PVE_ISO_BASE_URL:-http://download.proxmox.com/iso}"
oem_iso_url="$iso_base_url/proxmox-ve_$version.iso"
oem_iso_sha_url="$iso_base_url/SHA256SUMS"
ais_answer_file_dir="$(pwd)/pve-ais"
ais_image_dir="$(pwd)/pve-ais-image"
oem_iso_path="$ais_image_dir/proxmox-ve_$version.iso"
sha_file_path="$ais_image_dir/SHA256SUMS"

disable_enterprise_repos() {
    local changed=0

    if [ -f /etc/apt/sources.list.d/proxmox.list ] && grep -q "enterprise.proxmox.com" /etc/apt/sources.list.d/proxmox.list; then
        echo "Disabling enterprise entries in /etc/apt/sources.list.d/proxmox.list"
        sudo sed -i 's|^deb .*enterprise\.proxmox\.com|# disabled-by-generate-ais-image: &|g' /etc/apt/sources.list.d/proxmox.list
        changed=1
    fi

    if [ -f /etc/apt/sources.list.d/pve-enterprise.list ] && grep -q "^[^#].*enterprise.proxmox.com" /etc/apt/sources.list.d/pve-enterprise.list; then
        echo "Disabling /etc/apt/sources.list.d/pve-enterprise.list"
        sudo sed -i 's|^deb |# disabled-by-generate-ais-image: deb |g' /etc/apt/sources.list.d/pve-enterprise.list
        changed=1
    fi

    if [ -f /etc/apt/sources.list.d/pve-enterprise.sources ] && grep -qi "enterprise.proxmox.com" /etc/apt/sources.list.d/pve-enterprise.sources; then
        echo "Disabling /etc/apt/sources.list.d/pve-enterprise.sources"
        sudo mv /etc/apt/sources.list.d/pve-enterprise.sources /etc/apt/sources.list.d/pve-enterprise.sources.disabled
        changed=1
    fi

    if [ "$changed" -eq 1 ]; then
        echo "Enterprise repositories disabled for this host."
    fi
}

validate_oem_iso() {
    local iso_name="proxmox-ve_$version.iso"

    if [ ! -f "$oem_iso_path" ]; then
        return 1
    fi

    if [ ! -f "$sha_file_path" ]; then
        return 1
    fi

    echo "Validating ISO checksum for $iso_name..."
    (
        cd "$ais_image_dir"
        sha256sum -c SHA256SUMS 2>/dev/null | grep -F "$iso_name: OK" >/dev/null
    )
}

download_oem_iso() {
    # Check if the AIS image directory exists, if not create it
    if [ ! -d "$ais_image_dir" ]; then
        echo "Creating AIS image directory at $ais_image_dir... 📁"
        mkdir -p "$ais_image_dir"
    fi
    echo "Downloading SHA256SUMS from $oem_iso_sha_url 📥"
    wget -q -O "$sha_file_path" "$oem_iso_sha_url"

    # Check if the OEM ISO already exists and is valid before downloading
    if validate_oem_iso; then
        echo "OEM ISO checksum is valid at $oem_iso_path. Skipping download 📂"
        return
    fi

    echo "Downloading OEM ISO from $oem_iso_url 📥"
    wget -O "$oem_iso_path" "$oem_iso_url"

    if ! validate_oem_iso; then
        echo "ERROR: ISO checksum validation failed for $oem_iso_path" >&2
        exit 1
    fi
}

# Generate the AIS images using the answer files
# Download the OEM ISO if it doesn't exist
generate_ais_image() {
    local answer_file="$1"
    local output_iso="$2"

    echo "Generating AIS image for answer file: $answer_file ⚙️"
    proxmox-auto-install-assistant prepare-iso "$oem_iso_path" --fetch-from iso --answer-file "$answer_file" --output "$output_iso" --on-first-boot ./scripts/proxmox/infra/ais-first-on-boot.sh
}

prerequisites() {
    echo "Installing prerequisites... 🛠️"
    sudo apt-get update
    sudo apt-get install -y wget gnupg ca-certificates

    if [ ! -f /usr/share/keyrings/proxmox-release-bookworm.gpg ]; then
        echo "Proxmox signing key not found. Downloading and installing the key... 🔑"
        wget -qO- "https://enterprise.proxmox.com/debian/proxmox-release-bookworm.gpg" | sudo gpg --dearmor -o /usr/share/keyrings/proxmox-release-bookworm.gpg
    else
        echo "Proxmox signing key already exists. 🔑"
    fi

    if [ ! -f /etc/apt/sources.list.d/proxmox.list ]; then
        echo "Adding Proxmox no-subscription repository entry..."
        echo "deb [signed-by=/usr/share/keyrings/proxmox-release-bookworm.gpg] http://download.proxmox.com/debian/pve bookworm pve-no-subscription" | sudo tee /etc/apt/sources.list.d/proxmox.list >/dev/null
    fi

    if ! dpkg -s proxmox-auto-install-assistant >/dev/null 2>&1; then
        echo "Installing proxmox-auto-install-assistant..."
        sudo apt-get update
        sudo apt-get install -y proxmox-auto-install-assistant
    else
        echo "proxmox-auto-install-assistant already installed."
    fi
}

if [ -z "$version" ]; then
    echo "Usage: $0 <Proxmox version>"
    echo "Example: $0 9.1-1"
    exit 1
fi

# Install necessary packages
# Check if signing key already exists
disable_enterprise_repos
prerequisites

# Download the OEM ISO if it doesn't exist
download_oem_iso

# Loop through all the answer files in the specified directory and generate an AIS image for each one
for answer_file in "$ais_answer_file_dir"/pve-node*.toml; do
    output_iso="$ais_image_dir/$(basename "${answer_file%.toml}_$version.iso")"
    generate_ais_image "$answer_file" "$output_iso"
done
