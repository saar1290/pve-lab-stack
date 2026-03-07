#! /bin/bash

# This script generates an image for the AIS lab. It is based on the Ubuntu 22.04 image and includes the necessary packages and configurations for the lab.
# The script should be run from the root of the pve-lab-stack repository.

version="9.1-1"
oem_iso_url="https://enterprise.proxmox.com/iso/proxmox-ve_$version.iso"
ais_answer_file_dir="./pve-ais"
ais_image_dir="./pve-ais-image"

# Install necessary packages
# Check if signing key already exists
if [ -f /usr/share/keyrings/proxmox-release-bookworm.gpg ]; then
    echo "Proxmox signing key already exists. Skipping download and installation of the key. 🔑"
else
    # 1. Install prerequisites for adding the Proxmox repository and key
    echo "Installing prerequisites for Proxmox repository and key... 🛠️"
    sudo apt-get install -y wget gnupg
    echo "Proxmox signing key not found. Downloading and installing the key... 🔑"
    # 2. Download and install the Proxmox signing key (binary format)
    wget -qO- "https://enterprise.proxmox.com/debian/proxmox-release-bookworm.gpg" | sudo gpg --dearmor -o /usr/share/keyrings/proxmox-release-bookworm.gpg
    # 3. Add the Proxmox repository to the sources list
    echo "deb [signed-by=/usr/share/keyrings/proxmox-release-bookworm.gpg] http://enterprise.proxmox.com/debian/pve bookworm pve-enterprise" | sudo tee /etc/apt/sources.list.d/proxmox.list
    # 4. Update the package list and install the Proxmox Auto Install Assistant
    sudo apt-get update
    sudo apt-get install -y proxmox-auto-install-assistant
fi

download_oem_iso() {
    # Check if the AIS image directory exists, if not create it
    if [ ! -d "$ais_image_dir" ]; then
        echo "Creating AIS image directory at $ais_image_dir... 📁"
        mkdir -p "$ais_image_dir"
    fi
    # Check if the OEM ISO already exists before downloading
    if [ ! -f "$ais_image_dir/proxmox-ve_$version.iso" ]; then
        echo "Downloading OEM ISO from $oem_iso_url 📥"
        wget -O "$ais_image_dir/proxmox-ve_$version.iso" "$oem_iso_url"
    else
        echo "OEM ISO already exists at $ais_image_dir/proxmox-ve_$version.iso. Skipping download 📂"
    fi
}

# Generate the AIS images using the answer files
# Download the OEM ISO if it doesn't exist
generate_ais_image() {
    local answer_file="$1"
    local output_iso="$2"

    echo "Generating AIS image for answer file: $answer_file ⚙️"
    proxmox-auto-install-assistant prepare-iso "$ais_image_dir/proxmox-ve_$version.iso" --fetch-from iso --answer-file "$answer_file" --output "$output_iso" --on-first-boot ./scripts/ais-first-on-boot.sh
}

# Download the OEM ISO if it doesn't exist
download_oem_iso

# Loop through all the answer files in the specified directory and generate an AIS image for each one
for answer_file in "$ais_answer_file_dir"/pve-node*.toml; do
    output_iso="$ais_image_dir/$(basename "${answer_file%.toml}_$version.iso")"
    generate_ais_image "$answer_file" "$output_iso"
done
