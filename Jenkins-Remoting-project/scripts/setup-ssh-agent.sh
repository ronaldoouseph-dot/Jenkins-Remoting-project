#!/usr/bin/env bash
# ==============================================================================
# Jenkins Remoting Project - SSH Agent User Setup Script (VM2)
# Targets: Ubuntu 22.04 LTS
# Description: Creates a dedicated 'jenkins' user, sets up SSH directories,
#              configures permissions, and optionally grants Docker privileges.
# ==============================================================================

set -euo pipefail

# Output colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m' # No Color

echo -e "${BLUE}=== Starting Jenkins User & SSH Setup on Agent (VM2) ===${NC}"

# Check if run as root
if [ "$EUID" -ne 0 ]; then
  echo -e "${RED}Error: Please run this script as root or with sudo.${NC}"
  exit 1
fi

# 1. Create jenkins system user if not exists
if id "jenkins" &>/dev/null; then
  echo -e "${GREEN}User 'jenkins' already exists.${NC}"
else
  echo -e "${BLUE}Creating dedicated system user 'jenkins'...${NC}"
  useradd -m -d /home/jenkins -s /bin/bash jenkins
  echo -e "${GREEN}User 'jenkins' created successfully.${NC}"
fi

# 2. Set up SSH directory
echo -e "${BLUE}Setting up SSH directories and permissions...${NC}"
SSH_DIR="/home/jenkins/.ssh"
AUTH_KEYS="$SSH_DIR/authorized_keys"

mkdir -p "$SSH_DIR"
touch "$AUTH_KEYS"

# Set ownership to jenkins
chown -R jenkins:jenkins "$SSH_DIR"

# Set strict permissions
chmod 700 "$SSH_DIR"
chmod 600 "$AUTH_KEYS"

echo -e "${GREEN}SSH directory permissions secured:${NC}"
ls -la /home/jenkins/ | grep "\.ssh"
ls -la "$SSH_DIR"

# 3. Add to docker group if docker exists
if getent group docker > /dev/null; then
  echo -e "${BLUE}Adding user 'jenkins' to 'docker' group...${NC}"
  usermod -aG docker jenkins
  echo -e "${GREEN}User 'jenkins' added to the docker group. They can now run Docker commands!${NC}"
else
  echo -e "${BLUE}Docker group not found. Skipping docker group assignment.${NC}"
fi

# 4. Display instructions
echo -e "${GREEN}======================================================================${NC}"
echo -e "${GREEN}Jenkins Agent User Setup completed!${NC}"
echo -e "${GREEN}======================================================================${NC}"
echo -e "Next steps:"
echo -e "1. On the Jenkins Controller (VM1), switch to the 'jenkins' user or run:"
echo -e "   ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa"
echo -e "2. Copy the public key content from VM1 (~/.ssh/id_rsa.pub) and append it"
echo -e "   to VM2's authorized_keys file: /home/jenkins/.ssh/authorized_keys"
echo -e "3. Test connectivity from VM1: ssh -i ~/.ssh/id_rsa jenkins@<VM2-IP>"
echo -e "======================================================================"
