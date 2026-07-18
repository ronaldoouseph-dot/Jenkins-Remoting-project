#!/usr/bin/env bash
# ==============================================================================
# Jenkins Remoting Project - Agent Installation Script (VM2)
# Targets: Ubuntu 22.04 LTS
# Description: Automates the setup of Java 17 JDK, Git, Docker CE, OpenSSH-Server,
#              and UFW firewall.
# ==============================================================================

set -euo pipefail

# Output colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}=== Starting Jenkins Agent Installation (VM2) ===${NC}"

# Update package indices
echo -e "${BLUE}1. Updating system package cache...${NC}"
sudo apt-get update -y && sudo apt-get upgrade -y

# Install OpenJDK 17, Git, OpenSSH Server, and dependencies
echo -e "${BLUE}2. Installing Java 17 JDK, Git, OpenSSH Server...${NC}"
sudo apt-get install -y openjdk-17-jdk git openssh-server curl gnupg2 apt-transport-https ca-certificates lsb-release

# Verify Java and Git installations
echo -e "${GREEN}Verifying installed packages:${NC}"
java -version
git --version
ssh -V

# Install Docker CE (Optional, but included to support containerized builds/pipelines)
echo -e "${BLUE}3. Installing Docker (Optional/Recommended)...${NC}"
sudo mkdir -p /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg --yes

echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
  $(lsb_release -cs) stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

sudo apt-get update -y
sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# Start and enable Docker
echo -e "${BLUE}4. Enabling and starting Docker Service...${NC}"
sudo systemctl enable docker
sudo systemctl start docker
docker --version

# Enable and start SSH service
echo -e "${BLUE}5. Ensuring OpenSSH Server is running...${NC}"
sudo systemctl enable ssh
sudo systemctl start ssh
echo -e "SSH service status: $(sudo systemctl is-active ssh)"

# Configure Firewall
echo -e "${BLUE}6. Configuring UFW Firewall...${NC}"
sudo ufw allow 22/tcp
sudo ufw --force enable

echo -e "${GREEN}======================================================================${NC}"
echo -e "${GREEN}Jenkins Remote Agent VM Installation completed successfully!${NC}"
echo -e "${GREEN}======================================================================${NC}"
echo -e "You can now configure the jenkins user and setup SSH keys."
echo -e "======================================================================"
