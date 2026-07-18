#!/usr/bin/env bash
# ==============================================================================
# Jenkins Remoting Project - Controller Installation Script (VM1)
# Targets: Ubuntu 22.04 LTS
# Description: Automates the setup of Java 17 JDK, Git, Jenkins LTS, and UFW firewall.
# ==============================================================================

set -euo pipefail

# Output colors
RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}=== Starting Jenkins Controller Installation (VM1) ===${NC}"

# Update package indices
echo -e "${BLUE}1. Updating system package cache...${NC}"
sudo apt-get update -y && sudo apt-get upgrade -y

# Install OpenJDK 17 and Git
echo -e "${BLUE}2. Installing Java 17 JDK and Git...${NC}"
sudo apt-get install -y openjdk-17-jdk git curl gnupg2 apt-transport-https

# Verify Java Installation
echo -e "${GREEN}Verifying Java version...${NC}"
java -version

# Add Jenkins Repository
echo -e "${BLUE}3. Adding Jenkins Debian LTS Repository...${NC}"
# Download Jenkins GPG key
sudo mkdir -p /usr/share/keyrings
curl -fsSL https://pkg.jenkins.io/debian-stable/jenkins.io-2023.key | sudo tee \
  /usr/share/keyrings/jenkins-keyring.asc > /dev/null

# Add Jenkins stable repository to sources list
echo "deb [signed-by=/usr/share/keyrings/jenkins-keyring.asc] https://pkg.jenkins.io/debian-stable binary/" | sudo tee \
  /etc/apt/sources.list.d/jenkins.list > /dev/null

# Install Jenkins
echo -e "${BLUE}4. Installing Jenkins LTS...${NC}"
sudo apt-get update -y
sudo apt-get install -y jenkins

# Enable and Start Jenkins Service
echo -e "${BLUE}5. Starting and enabling Jenkins Service...${NC}"
sudo systemctl daemon-reload
sudo systemctl enable jenkins
sudo systemctl start jenkins

# Configure Firewall
echo -e "${BLUE}6. Configuring UFW Firewall...${NC}"
# Allow SSH (Port 22) and Jenkins (Port 8080)
sudo ufw allow 22/tcp
sudo ufw allow 8080/tcp
# Enable UFW non-interactively
sudo ufw --force enable

# Display initial administrator password
echo -e "${GREEN}======================================================================${NC}"
echo -e "${GREEN}Jenkins Controller Installation completed successfully!${NC}"
echo -e "${GREEN}======================================================================${NC}"
echo -e "Jenkins Status: $(sudo systemctl is-active jenkins)"
echo -e "You can access Jenkins Web UI at: http://<VM1-IP>:8080"
echo -e ""
echo -e "To unlock Jenkins, use the following Initial Admin Password:"
echo -e "${RED}$(sudo cat /var/lib/jenkins/secrets/initialAdminPassword)${NC}"
echo -e "======================================================================"
