#!/bin/bash

set -e

# Inputs arguments
HARBOR_HOSTNAME=$1
HARBOR_INSTALLATION_DIR=$2
HARBOR_DATA=$3
DOCKER_CERTS_DIR=$4
SSL_CERTS_DIR=$5
ADMIN_PASSWORD=$6

# Environment variables
HARBOR_CONFIG="${HARBOR_INSTALLATION_DIR}/harbor.yml"
HARBOR_TMPL="${HARBOR_INSTALLATION_DIR}/harbor.yml.tmpl"
HARBOR_CERT="$DOCKER_CERTS_DIR/${HARBOR_HOSTNAME}.crt"
HARBOR_KEY="$DOCKER_CERTS_DIR/${HARBOR_HOSTNAME}.key"
HARBOR_CERT_DIR="${HARBOR_DATA}/certs"

# # Run Harbor installation script
echo "Configuring Harbor installation 🛠️"
cp $HARBOR_TMPL $HARBOR_CONFIG
sed -i "s|hostname: .*|hostname: ${HARBOR_HOSTNAME}|g" $HARBOR_CONFIG
sed -i "s|certificate: .*|certificate: ${HARBOR_CERT_DIR}/${HARBOR_HOSTNAME}.crt|g" $HARBOR_CONFIG
sed -i "s|private_key: .*|private_key: ${HARBOR_CERT_DIR}/${HARBOR_HOSTNAME}.key|g" $HARBOR_CONFIG
sed -i "s|# external_url: .*|external_url: https://${HARBOR_HOSTNAME}|g" $HARBOR_CONFIG
sed -i "s|data_volume: .*|data_volume: ${HARBOR_DATA}|g" $HARBOR_CONFIG
sed -i "s|harbor_admin_password: .*|harbor_admin_password: ${ADMIN_PASSWORD}|g" $HARBOR_CONFIG
echo "Setting up certificates for Harbor 🔐"
mkdir -p $HARBOR_CERT_DIR
cp $HARBOR_CERT $HARBOR_CERT_DIR/${HARBOR_HOSTNAME}.crt
cp $HARBOR_KEY $HARBOR_CERT_DIR/${HARBOR_HOSTNAME}.key
openssl x509 -inform PEM -in $HARBOR_CERT -out $DOCKER_CERTS_DIR/${HARBOR_HOSTNAME}.cert
echo "Restarting Docker to apply changes 🔄"
sudo systemctl restart docker
echo "Installing Harbor 🏗️"
sudo $HARBOR_INSTALLATION_DIR/prepare
chmod +x $HARBOR_INSTALLATION_DIR/install.sh 
sudo $HARBOR_INSTALLATION_DIR/install.sh --with-trivy
echo "Harbor installation completed successfully ✅"