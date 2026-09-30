#! /bin/bash

LXC_UBUNTU_CANONICAL_NAME=$(grep DISTRIB_CODENAME /etc/lsb-release | cut -d '=' -f 2)
apt-get update -qq
apt-get install -y ca-certificates curl gnupg dos2unix openssl vim
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
chmod a+r /etc/apt/keyrings/docker.gpg
echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu ${LXC_UBUNTU_CANONICAL_NAME} stable" > /etc/apt/sources.list.d/docker.list
apt-get update -qq
apt-get install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin
systemctl enable --now docker