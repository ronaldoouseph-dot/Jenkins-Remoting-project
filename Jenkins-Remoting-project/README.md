# Jenkins Remoting Project: Distributed Builds over SSH
> A complete, production-grade guide demonstrating Jenkins distributed architecture using a Controller and Remote Agent on Ubuntu 22.04 LTS.

---

## 1. Project Overview

This project demonstrates the setup, configuration, and execution of a **Jenkins Distributed Build Architecture** using a central **Jenkins Controller** and a **Remote Jenkins Agent (Worker)** connected securely over SSH.

In traditional setups, the Jenkins Controller acts as both the orchestrator and the execution engine. This pattern causes issues such as resource exhaustion, security risks (running arbitrary code on the controller), and inability to compile code on different target OS environments. 

### Objectives
- **Demonstrate Distributed Execution**: Configure Jenkins to distribute build tasks to an external worker.
- **Implement Secure Remoting**: Establish secure, passwordless SSH communication between the Controller and Agent.
- **Ensure Build Isolation**: Ensure builds run on designated environments with appropriate compilers without touching the Controller.
- **Implement Pipeline as Code**: Deploy a declarative Jenkins pipeline targeting specific worker nodes.

### Architecture & Communication Flow
- **Jenkins Controller (VM1)**: Coordinates builds, provides the Web UI, schedules jobs, manages credentials, and monitors build logs.
- **Jenkins Agent (VM2)**: Executes actual build jobs using `agent.jar` launched over SSH, returning the console log stream back to the controller.

```
                  +-----------------------------------+
                  |        USER (Web Browser)         |
                  +-----------------------------------+
                                    │
                                    │ (HTTP Port 8080)
                                    ▼
                  +-----------------------------------+
                  |        JENKINS CONTROLLER         |
                  |          (VM1 - Master)           |
                  +-----------------------------------+
                                    │
                                    │ (SSH Port 22 - Initiates Connection)
                                    ▼
                  +-----------------------------------+
                  |         REMOTE JENKINS AGENT      |
                  |          (VM2 - Worker)           |
                  +-----------------------------------+
                                    │
                       (Spawns agent.jar & runs build)
                                    ▼
                  +-----------------------------------+
                  |          BUILD EXECUTION          |
                  |       (Java, Git, Docker)         |
                  +-----------------------------------+
                                    │
                        (Returns console logs in real-time)
                                    ▼
                  +-----------------------------------+
                  |        USER (Web Console)         |
                  +-----------------------------------+
```

### Features
- **Node Isolation**: Agent processes run inside a dedicated user space (`jenkins`) with restricted privileges.
- **Label-Based Scheduling**: Build jobs use labels (`linux`, `docker`) to dynamic-route execution to corresponding agents.
- **Automated Provisioning**: Includes helper bash scripts to deploy dependencies non-interactively on Ubuntu.
- **Pipeline Integration**: End-to-end demo using Freestyle and Declarative Pipeline Jobs.

---

## 2. Project Folder Structure

This repository is structured as a clean, self-contained DevOps project ready for GitHub portfolio display and college submission.

```text
Jenkins-Remoting-project/
├── README.md               # Complete project documentation and guide
├── Jenkinsfile             # Declarative Jenkins pipeline running on the remote agent
└── scripts/
    ├── install-controller.sh  # Script to provision Jenkins Controller (VM1)
    ├── install-agent.sh       # Script to provision Jenkins Agent (VM2)
    └── setup-ssh-agent.sh     # Script to configure the 'jenkins' SSH environment on VM2
```

---

## 3. Prerequisites

Before starting, prepare two virtual machines (local VirtualBox VMs, AWS EC2 instances, Azure VMs, or digital ocean droplets) running Ubuntu 22.04 LTS.

### VM Specifications & Network Mapping
| Component | Role | Suggested Specs | Ports to Open (Firewall) |
| :--- | :--- | :--- | :--- |
| **VM 1** | Jenkins Controller | 2 vCPUs, 4GB RAM, 20GB HDD | **8080/tcp** (Web UI), **22/tcp** (Inbound SSH management) |
| **VM 2** | Remote Agent | 1 vCPU, 2GB RAM, 20GB HDD | **22/tcp** (Inbound SSH from VM1) |

> [!IMPORTANT]
> The Controller VM needs to be able to reach the Agent VM on Port 22 (SSH). Ensure both VMs are on the same network or configured with security groups allowing this traffic.

---

## 4. Step-by-Step Installation

### VM1: Jenkins Controller Installation

Run the script [install-controller.sh](file:///c:/Users/acer/OneDrive/Desktop/Jenkins-Remoting-project/scripts/install-controller.sh) or execute the commands below.

```bash
# 1. Update system package cache
sudo apt-get update -y && sudo apt-get upgrade -y
```
**Expected Output:**
```text
Hit:1 http://archive.ubuntu.com/ubuntu jammy InRelease
Get:2 http://security.ubuntu.com/ubuntu jammy-security InRelease [110 kB]
Fetched 110 kB in 1s (120 kB/s)
Reading package lists... Done
```

```bash
# 2. Install Java 17 LTS JDK and Git
sudo apt-get install -y openjdk-17-jdk git curl gnupg2 apt-transport-https
```
**Expected Output:**
```text
Reading package lists... Done
Building dependency tree... Done
The following additional packages will be installed:
  openjdk-17-jre openjdk-17-jre-headless...
...
Setting up openjdk-17-jdk:amd64 (17.0.x)...
```

```bash
# 3. Add Jenkins LTS repository keys and repository source
sudo mkdir -p /usr/share/keyrings
curl -fsSL https://pkg.jenkins.io/debian-stable/jenkins.io-2023.key | sudo tee \
  /usr/share/keyrings/jenkins-keyring.asc > /dev/null

echo "deb [signed-by=/usr/share/keyrings/jenkins-keyring.asc] https://pkg.jenkins.io/debian-stable binary/" | sudo tee \
  /etc/apt/sources.list.d/jenkins.list > /dev/null
```
**Expected Output:**
*(No output command terminates silently, creating /etc/apt/sources.list.d/jenkins.list)*

```bash
# 4. Install Jenkins Package
sudo apt-get update -y && sudo apt-get install -y jenkins
```
**Expected Output:**
```text
Get:1 https://pkg.jenkins.io/debian-stable binary/ InRelease [3405 B]
Fetched 3405 B in 0s (15 kB/s)
Reading package lists... Done
Installing jenkins...
Setting up jenkins (2.xxx.x)...
Created symlink /etc/systemd/system/multi-user.target.wants/jenkins.service → /lib/systemd/system/jenkins.service.
```

```bash
# 5. Enable and Start Jenkins
sudo systemctl daemon-reload
sudo systemctl enable jenkins
sudo systemctl start jenkins
sudo systemctl status jenkins
```
**Expected Output:**
```text
● jenkins.service - Jenkins Continuous Integration Server
     Loaded: loaded (/lib/systemd/system/jenkins.service; enabled; vendor preset: enabled)
     Active: active (running) since Sat 2026-07-18 22:50:00 UTC; 5s ago
   Main PID: 12345 (java)
```

```bash
# 6. Configure UFW Firewall
sudo ufw allow 8080/tcp
sudo ufw allow 22/tcp
sudo ufw --force enable
sudo ufw status
```
**Expected Output:**
```text
Firewall is active and enabled on system startup
To                         Action      From
--                         ------      ----
8080/tcp                   ALLOW       Anywhere
22/tcp                     ALLOW       Anywhere
```

---

### VM2: Jenkins Remote Agent Installation

Run the script [install-agent.sh](file:///c:/Users/acer/OneDrive/Desktop/Jenkins-Remoting-project/scripts/install-agent.sh) or execute the commands below.

```bash
# 1. Update system package cache and install dependencies
sudo apt-get update -y && sudo apt-get install -y openjdk-17-jdk git openssh-server curl
```
**Expected Output:**
```text
Reading package lists... Done
openjdk-17-jdk is already the newest version.
git is already the newest version.
openssh-server is already the newest version.
```

```bash
# 2. Verify OpenSSH server is active
sudo systemctl status ssh
```
**Expected Output:**
```text
● ssh.service - OpenBSD Secure Shell server
     Loaded: loaded (/lib/systemd/system/ssh.service; enabled; vendor preset: enabled)
     Active: active (running) since Sat 2026-07-18 22:45:00 UTC; 10min ago
```

```bash
# 3. Configure UFW Firewall on Agent
sudo ufw allow 22/tcp
sudo ufw --force enable
```

---

## 5. SSH Configuration & Passwordless Setup

Jenkins uses SSH key-based authentication to connect to the agent, authenticate as the `jenkins` user, copy the required agent jar file, and launch the agent process.

### Step 1: Create Dedicated User on VM2 (Agent)
Run [setup-ssh-agent.sh](file:///c:/Users/acer/OneDrive/Desktop/Jenkins-Remoting-project/scripts/setup-ssh-agent.sh) on VM2 or execute:
```bash
# Create dedicated user 'jenkins'
sudo useradd -m -d /home/jenkins -s /bin/bash jenkins

# Setup SSH directory
sudo mkdir -p /home/jenkins/.ssh
sudo touch /home/jenkins/.ssh/authorized_keys

# Set Ownership & Permissions
sudo chown -R jenkins:jenkins /home/jenkins/.ssh
sudo chmod 700 /home/jenkins/.ssh
sudo chmod 600 /home/jenkins/.ssh/authorized_keys
```

### Step 2: Generate Keypair on VM1 (Controller)
Log in to VM1 (Controller) and switch to the `jenkins` user context to ensure Jenkins can read the keys, or generate them in a secure path:
```bash
# Switch to jenkins user on VM1
sudo su - jenkins

# Generate RSA SSH Key Pair (press Enter for defaults, do not enter a passphrase)
ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa
```
**Expected Output:**
```text
Generating public/private rsa key pair.
Enter file in which to save the key (/var/lib/jenkins/.ssh/id_rsa): 
Created directory '/var/lib/jenkins/.ssh'.
Enter passphrase (empty for no passphrase): 
Enter same passphrase again: 
Your identification has been saved in /var/lib/jenkins/.ssh/id_rsa
Your public key has been saved in /var/lib/jenkins/.ssh/id_rsa.pub
```
> [!NOTE]
> *No Passphrase* is critical! Jenkins needs to read the private key programmatically without prompting for user password inputs.

### Step 3: Copy Public Key to VM2 (Agent)
Display the generated public key on VM1:
```bash
cat ~/.ssh/id_rsa.pub
```
**Expected Output:**
```text
ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQ... jenkins@vm1-controller
```
Copy this output string. On VM2, append it to `/home/jenkins/.ssh/authorized_keys`:
```bash
# On VM2 (Agent):
sudo nano /home/jenkins/.ssh/authorized_keys
# Paste the copied public key, save, and exit.
```

### Step 4: Test Passwordless Connectivity
On VM1 (Controller) as the `jenkins` user, test connection to the agent:
```bash
ssh -i ~/.ssh/id_rsa jenkins@<VM2_IP_ADDRESS>
```
**Expected Output:**
```text
The authenticity of host '192.168.1.50 (192.168.1.50)' can't be established.
ED25519 key fingerprint is SHA256:abcd1234...
Are you sure you want to continue connecting (yes/no/[fingerprint])? yes
Warning: Permanently added '192.168.1.50' (ED25519) to the list of known hosts.
Welcome to Ubuntu 22.04 LTS...
jenkins@vm2-agent:~$ exit
```
If you log in successfully without being prompted for a password, your SSH setup is correct.

> **Screenshot Capture Guideline 1:** Capture your terminal window showing the successful passwordless login from VM1 to VM2 using the `ssh` command.

---

## 6. Jenkins Configuration (First-Time Setup)

### Step 1: Unlock Jenkins
1. Open your browser and navigate to `http://<VM1-IP>:8080`.
2. Retrieve the initial admin password from VM1:
   ```bash
   sudo cat /var/lib/jenkins/secrets/initialAdminPassword
   ```
3. Paste the password into the Web UI text box and click **Continue**.

> **Screenshot Capture Guideline 2:** Capture the "Unlock Jenkins" screen with the administrator password entered.

### Step 2: Install Plugins & Create Admin User
1. Select **Install Suggested Plugins**. Wait for installation to complete.
2. In the **Create First Admin User** page, fill in user details:
   - Username: `admin`
   - Password: `<Choose Secure Password>`
   - Full Name: `Jenkins Admin`
   - E-mail: `admin@example.com`
3. Click **Save and Finish**, then **Start using Jenkins**.

> **Screenshot Capture Guideline 3:** Capture the completed "Create First Admin User" configuration screen before clicking continue.

### Step 3: Add SSH Credentials in Jenkins
To configure Jenkins to launch agent JVM over SSH, we must store the private key inside the Jenkins credential manager.
1. Go to **Dashboard** -> **Manage Jenkins** -> **Credentials** -> **System** -> **Global credentials (unrestricted)**.
2. Click **Add Credentials**.
3. Configure the credential settings:
   - **Kind**: `SSH Username with private key`
   - **Scope**: `Global`
   - **ID**: `agent-ssh-key` (Make note of this ID)
   - **Description**: `SSH Private Key for Remote Agent login`
   - **Username**: `jenkins`
   - **Private Key**: Select **Enter directly** -> Click **Add** -> Paste the contents of the private key (`/var/lib/jenkins/.ssh/id_rsa` from VM1).
   - **Passphrase**: Leave empty.
4. Click **Create**.

> **Screenshot Capture Guideline 4:** Capture the "Add Credentials" modal showing the selected kind `SSH Username with private key` and the pasted private key.

---

## 7. Jenkins Remote Agent Configuration

Now we will register VM2 as a permanent worker node in Jenkins.

### Step 1: Create Node in UI
1. Go to **Dashboard** -> **Manage Jenkins** -> **Nodes**.
2. Click **New Node**.
3. Enter Details:
   - **Node name**: `Remote-Agent-Linux`
   - **Type**: Select **Permanent Agent**
4. Click **Create**.

### Step 2: Configure Node Properties
Configure the fields exactly as follows:

| Field | Configuration Value | Explanation |
| :--- | :--- | :--- |
| **Description** | `Ubuntu 22.04 Remote worker node` | Basic details about the node's purpose. |
| **Number of executors** | `2` | Maximum concurrent build jobs allowed on this agent. |
| **Remote root directory**| `/home/jenkins/agent` | The workspace directory on VM2 where builds execute. |
| **Labels** | `linux` | Label name. Used in pipeline and freestyle jobs to target this node. |
| **Usage** | `Only build jobs with label expressions matching this node` | Restricts the node to run only explicit jobs. |
| **Launch method** | `Launch agents via SSH` | The launcher protocol. |
| **Host** | `<VM2_IP_ADDRESS>` | The private or public IP of VM2. |
| **Credentials** | Select `jenkins (SSH Private Key...)` | The credential created in Step 6.3. |
| **Host Key Verification**| `Non-verifying Verification Strategy` | Skips host key check. (For production, use *Known hosts file*). |
| **Availability** | `Keep this agent online as much as possible` | Ensures the agent stays active. |

> **Screenshot Capture Guideline 5:** Capture the configuration page of the `Remote-Agent-Linux` node highlighting "Remote root directory", "Labels", and "Launch method".

### Step 3: Launch and Verify Agent
1. Click **Save**.
2. Go back to the **Nodes** page. Click on the node `Remote-Agent-Linux`.
3. Click **Log** to monitor connection logs.
4. Once connected, you will see:
   ```text
   [07/18/26 22:55:00] [SSH] Opening SSH connection to 192.168.1.50:22.
   [07/18/26 22:55:01] [SSH] Authentication successful.
   Checking Java version in path...
   Java version 17.0.x found.
   Copying agent.jar...
   Agent successfully connected and online.
   ```
5. Return to the **Nodes** dashboard. The red cross mark next to the computer icon will disappear, indicating the agent is online.

> **Screenshot Capture Guideline 6:** Capture the Nodes dashboard table showing `Remote-Agent-Linux` online with active executors.

---

## 8. Creating Jobs

### 8.1 Freestyle Project (Restricted to Agent)

Let's verify agent remoting by executing a Freestyle Job configured to run exclusively on our remote agent.

1. Go to **Dashboard** -> **New Item**.
2. Name the project `Freestyle-Remote-Test`, select **Freestyle project**, and click **OK**.
3. Under **General**, check the box **Restrict where this project can be run**.
4. In **Label Expression**, enter `linux`. (You should see a validation message: *"Label linux matches 1 node"*).
5. Scroll down to **Build Steps** -> Click **Add build step** -> **Execute shell**.
6. Enter the following test commands:
   ```bash
   echo "Running on node:"
   hostname
   whoami
   pwd
   java -version
   ```
7. Click **Save**.
8. Click **Build Now**.
9. Once the build completes, click on Build `#1` -> **Console Output**.

#### Expected Console Output:
```text
Started by user Admin
Running as SYSTEM
Building remotely on Remote-Agent-Linux (linux) in workspace /home/jenkins/agent/workspace/Freestyle-Remote-Test
[Freestyle-Remote-Test] $ /bin/sh -xe /tmp/jenkins8976523412353.sh
+ echo Running on node:
Running on node:
+ hostname
vm2-agent
+ whoami
jenkins
+ pwd
/home/jenkins/agent/workspace/Freestyle-Remote-Test
+ java -version
openjdk version "17.0.x" 202x-xx-xx
OpenJDK Runtime Environment (build 17.0.x+x)
OpenJDK 64-Bit Server VM (build 17.0.x+x, mixed mode, sharing)
Finished: SUCCESS
```
Verify that the `hostname` matches **VM2 (Agent)** and NOT VM1, and the `whoami` executes as the restricted system user **`jenkins`**.

> **Screenshot Capture Guideline 7:** Capture the Freestyle Job "Console Output" showing the text "Building remotely on Remote-Agent-Linux" and the matching outputs.

---

### 8.2 Declarative Pipeline Job

Now, run a Declarative Pipeline using the Jenkinsfile in the root of the workspace.

1. Go to **Dashboard** -> **New Item**.
2. Name the project `Pipeline-Remote-Demo`, select **Pipeline**, and click **OK**.
3. Scroll down to the **Pipeline** section:
   - **Definition**: `Pipeline script` (or select *Pipeline script from SCM* if loading directly from Git).
   - Enter the following pipeline code:
   ```groovy
   pipeline {
       agent { label 'linux' }

       stages {
           stage('System Information') {
               steps {
                   sh 'hostname'
                   sh 'whoami'
                   sh 'pwd'
                   sh 'java -version'
                   sh 'git --version'
                   sh 'docker --version || true'
                   sh 'uptime'
               }
           }

           stage('Workspace') {
               steps {
                   sh 'ls -la'
               }
           }

           stage('Success') {
               steps {
                   echo 'Remote Build Successful'
               }
           }
       }
   }
   ```
4. Click **Save**.
5. Click **Build Now**.
6. Once completed, review the execution via the **Stage View** and click on **Console Output**.

#### Expected Console Output:
```text
Started by user Admin
[Pipeline] Start of Pipeline
[Pipeline] node
Running on Remote-Agent-Linux in /home/jenkins/agent/workspace/Pipeline-Remote-Demo
[Pipeline] {
[Pipeline] stage
[Pipeline] { (System Information)
[Pipeline] sh
+ hostname
vm2-agent
+ whoami
jenkins
+ pwd
/home/jenkins/agent/workspace/Pipeline-Remote-Demo
+ java -version
openjdk version "17.0.x"
...
+ git --version
git version 2.34.1
+ docker --version
Docker version 24.0.5, build ced0996
+ uptime
 22:58:12 up 15 min,  0 users,  load average: 0.00, 0.02, 0.05
[Pipeline] }
[Pipeline] stage
[Pipeline] { (Workspace)
[Pipeline] sh
+ ls -la
total 12
drwxr-xr-x 2 jenkins jenkins 4096 Jul 18 22:58 .
drwxr-xr-x 4 jenkins jenkins 4096 Jul 18 22:58 ..
[Pipeline] }
[Pipeline] stage
[Pipeline] { (Success)
[Pipeline] echo
Remote Build Successful
[Pipeline] }
[Pipeline] }
[Pipeline] // node
[Pipeline] End of Pipeline
Finished: SUCCESS
```

> **Screenshot Capture Guideline 8:** Capture the Pipeline's Stage View showing green successful blocks for "System Information", "Workspace", and "Success".

---

## 9. Comprehensive Explanations

### Command Reference

#### VM1 & VM2 Packages Installation
* `openjdk-17-jdk`: Installs Java SE Development Kit version 17. The Jenkins Agent launcher requires Java on the agent machine to boot the Java executable agent framework (`agent.jar`).
* `jenkins`: Installs the core Jenkins automation package, setting up default web directories and generating service handlers.
* `git`: Version control engine required on both hosts so Jenkins can fetch repositories.
* `openssh-server`: Enables the remote machine to listen for incoming SSH handshakes.

#### System Configurations
* `sudo systemctl enable jenkins`: Configures systemd to automatically trigger the Jenkins daemon upon OS startup.
* `sudo ufw allow 8080/tcp`: Allows the VM firewall to pass browser HTTP traffic to the Jenkins web port (8080).
* `useradd -m -d /home/jenkins -s /bin/bash jenkins`: Creates a dedicated Linux user account for the agent. Using the default root user inside build jobs poses security risks.
* `ssh-keygen -t rsa -b 4096`: Generates a public/private key-pair using RSA encryption with a 4096-bit key length.
* `chmod 700 /home/jenkins/.ssh` and `chmod 600 /home/jenkins/.ssh/authorized_keys`: Modifies file system permissions. Under SSH protocol specifications, a connection will fail if private key configurations are writable by other system accounts.

---

### Jenkins UI Settings Reference

* **Executors**: Controls concurrency. An executor represents a slot for a build thread. If set to 2, the agent can execute up to two jobs simultaneously.
* **Remote root directory**: Defines the agent's work subdirectory. When jobs execute, Jenkins clones source repositories, creates workspaces, and installs testing tools under this directory on the remote machine.
* **Labels**: Free-form string descriptors (e.g., `linux`, `docker`, `maven`). Jobs request matching environments using labels.
* **Usage**: Defines scheduling behavior.
  - *Use this node as much as possible*: Allows general jobs with no specific agent tags to execute on the agent.
  - *Only build jobs with label expressions matching this node*: Restricts execution to jobs that explicitly target the node's labels.
* **Host Key Verification Strategy**:
  - *Non-verifying Verification Strategy*: Instructs Jenkins not to match the remote host's signature fingerprint against the `known_hosts` file. Ideal for initial development setups but susceptible to middle-man intrusions.
  - *Known hosts file Verification Strategy*: Validates the remote signature against the controller's `/var/lib/jenkins/.ssh/known_hosts` directory. Highly secure.

---

## 10. Troubleshooting Common Issues

### Issue 1: SSH Authentication Failed
* **Symptom**: Connection log shows: `Authentication failed: Permission denied (publickey,password)`
* **Root Cause**: The private key configured in the Jenkins Credential Manager does not match the public key in VM2's `/home/jenkins/.ssh/authorized_keys` file.
* **Resolution**:
  1. Print the private key on VM1: `sudo cat /var/lib/jenkins/.ssh/id_rsa` and verify it matches the contents of the credential entry.
  2. Print the public key on VM1: `sudo cat /var/lib/jenkins/.ssh/id_rsa.pub` and ensure its exact text is appended as a single line in `/home/jenkins/.ssh/authorized_keys` on VM2.
  3. Ensure permissions are correct on VM2:
     ```bash
     chmod 700 /home/jenkins/.ssh
     chmod 600 /home/jenkins/.ssh/authorized_keys
     chown -R jenkins:jenkins /home/jenkins/.ssh
     ```

### Issue 2: Host Key Verification Failed
* **Symptom**: Node log reports: `Key exchange failed: Host key verification failed. Connection closed.`
* **Root Cause**: The Host Key Verification Strategy is set to "Known hosts file", but VM2's signature has not been added to VM1's `known_hosts` file.
* **Resolution**:
  1. In the Node Configuration page, change **Host Key Verification Strategy** to **Non-verifying Verification Strategy**.
  2. Alternatively, log into VM1 as `jenkins` and manually run `ssh -o StrictHostKeyChecking=accept-new jenkins@<VM2-IP>` to populate the `/var/lib/jenkins/.ssh/known_hosts` file.

### Issue 3: Java Not Found
* **Symptom**: Log reports: `Java not found in path. Please configure Java installation or system path variables.`
* **Root Cause**: Java 17 is missing or located in a custom path not exposed to SSH shells on VM2.
* **Resolution**:
  1. Log into VM2 and verify Java: `java -version`.
  2. If installed, find the binary location: `which java` (usually `/usr/bin/java`).
  3. In Jenkins Node settings, click **Advanced** under SSH Launch options.
  4. Fill in the **JavaPath** parameter with the absolute path (e.g., `/usr/bin/java`).

### Issue 4: Agent Offline / Connection Timeout
* **Symptom**: Connection times out during launch attempts.
* **Root Cause**: Firewall is blocking TCP port 22 on VM2, or VMs are on different networks.
* **Resolution**:
  1. Run `telnet <VM2-IP> 22` from VM1 to verify raw connectivity.
  2. On VM2, verify firewall status: `sudo ufw status`. If active, make sure port 22 is allowed: `sudo ufw allow 22/tcp`.

### Issue 5: Port 8080 Already in Use
* **Symptom**: Jenkins service fails to start on VM1, logs show `java.io.IOException: Failed to bind to 0.0.0.0:8080`.
* **Root Cause**: Another service (like Tomcat, Nginx, or an existing service instance) is occupying Port 8080.
* **Resolution**:
  1. Find the process using 8080: `sudo lsof -i :8080` or `sudo netstat -tulnp | grep 8080`.
  2. Kill the process, or edit the Jenkins configuration port:
     - On Ubuntu 22.04, edit `/lib/systemd/system/jenkins.service`:
       Change `Environment="JENKINS_PORT=8080"` to `Environment="JENKINS_PORT=9090"`.
     - Reload systemctl configurations and restart:
       ```bash
       sudo systemctl daemon-reload
       sudo systemctl restart jenkins
       ```

### Issue 6: Permission Denied during Git Clone or Docker builds on Agent
* **Symptom**: Pipeline fails at Git checkout or Docker execution steps on the Agent.
* **Root Cause**: User `jenkins` lacks local permissions.
* **Resolution**:
  1. For Git: Ensure `/home/jenkins/agent` is owned by `jenkins`:
     ```bash
     sudo chown -R jenkins:jenkins /home/jenkins/agent
     ```
  2. For Docker: Ensure the user `jenkins` belongs to the `docker` group:
     ```bash
     sudo usermod -aG docker jenkins
     ```
     Restart the agent process from the Jenkins UI so it picks up the new group membership.

---

## 11. Security Hardening & Best Practices

In a production environment, securing your build agents is critical to prevent lateral movement (attackers escaping a build sandbox and compromising your infrastructure).

```text
  +-------------------------------------------------------------------------------+
  |                          PRODUCTION HARDENING ARCHITECTURE                    |
  |                                                                               |
  |  +--------------------+                   +--------------------------------+  |
  |  |  Jenkins Controller|                   |       Remote Agent VM          |  |
  |  |   - No Executers   |  SSH (Port 22)    |  - Restricted 'jenkins' user   |  |
  |  |   - UI Management  |==================>|  - Docker workspace sandbox    |  |
  |  |   - Credentials    |                   |  - Strict UFW Rules (22 only)  |  |
  |  +--------------------+                   +--------------------------------+  |
  |                                                                               |
  +-------------------------------------------------------------------------------+
```

1. **Agent Node Isolation**: Never configure build executors on the Jenkins Controller. Set the controller's number of executors to `0`. This ensures the controller only performs scheduling and credentials storage, preventing execution of rogue pipeline scripts on the control plane.
2. **Principle of Least Privilege**:
   - Do not run agent operations using `root` or users with broad `sudo` access.
   - Run builds under the restricted `jenkins` user account.
3. **SSH Protocol Hardening**:
   - Enable key-based logins only; disable password authentication in VM2's `/etc/ssh/sshd_config` by setting `PasswordAuthentication no`.
   - Restrict SSH source IPs so the agent only accepts connections originating from the controller's IP address.
4. **Firewall Access Controls**:
   - The Controller's port `8080` should be restricted behind a VPN or reverse proxy (e.g., Nginx with SSL certificates).
   - The Agent's port `22` should only accept inbound connections from VM1's IP.
5. **Credential Rotation**: Setup key rotations periodically for the SSH keys used for agent connections.
6. **Package Patching**: Set up automatic OS updates on both VMs (`unattended-upgrades` package) to ensure security patches are regularly applied.

---

## 12. Advanced Architectural Improvements

To scale this architecture in a real-world enterprise pipeline, consider these improvements:

* **Dynamic Docker Agents**: Instead of keeping a VM agent running 24/7, integrate Jenkins with the **Docker Plugin** or **Kubernetes Plugin**. When a build starts, Jenkins spawns a lightweight container containerizing the build environment, runs the build steps, and destroys the container afterwards. This reduces VM computing costs to zero when idle.
* **Parallel Build Executors**: Configure multiple agents with specific labels (`maven`, `node`, `python`). Use the `parallel` syntax in Jenkinsfiles to run unit tests, security scans, and static analysis concurrently across multiple agents.
* **Pipeline as Code**: Keep all build configurations in a central source repo (`Jenkinsfile`) rather than configuring Freestyle jobs. This ensures history auditing, code review, and backup capabilities.
* **Shared Libraries**: Build reusable pipeline functions in groovy-based shared repositories to enforce compliance, artifact uploads, and slack messaging across development teams.

---

## 13. DevOps Interview Q&A

### Q1: What is Jenkins Remoting, and how does it work?
**Answer**: Jenkins Remoting is the communication subsystem that enables a Controller and Agents to talk to each other. When utilizing SSH launcher, the Controller initiates an SSH handshake with the Agent, authenticates using keys or passwords, transfers the `agent.jar` binary file, and boots it using the Agent's Java runtime. Once running, the Controller and Agent communicate bi-directionally over this multiplexed SSH socket to launch build processes, capture terminal outputs, and monitor system resources.

### Q2: Why should we avoid running build executors on the Jenkins Controller?
**Answer**: Running build jobs on the Controller poses serious stability and security risks. 
1. **Stability**: Resource-heavy builds (e.g., compiling large C++ applications or running memory-intensive integration tests) can exhaust CPU and RAM, causing the entire Jenkins UI and scheduling engine to crash.
2. **Security**: Build scripts run with the same permissions as the Jenkins service itself. An unauthorized user could write a pipeline script that reads the credentials storage or accesses system directories on the host, compromising the entire CI/CD network.

### Q3: What is the purpose of Labels in Jenkins agent configurations?
**Answer**: Labels are tags assigned to nodes (e.g., `linux`, `windows`, `docker`, `jdk17`). They allow developers to decouple pipelines from hardcoded server IPs. In a Jenkinsfile, specifying `agent { label 'jdk17' }` tells the Jenkins scheduler to route the build to any online agent that has the `jdk17` label assigned to it.

### Q4: Explain the difference between "Known hosts file" and "Non-verifying" Host Key Verification Strategies.
**Answer**: 
- **Non-verifying Verification Strategy**: Skips validation of the remote server's host key. This makes setup simple, but is vulnerable to Man-in-the-Middle (MitM) attacks where an attacker redirects connection traffic to a rogue server.
- **Known hosts file Verification Strategy**: The Controller verifies the Agent's signature against its `/var/lib/jenkins/.ssh/known_hosts` directory. If the agent's signature does not match the stored key, the connection is refused, protecting key integrity.

### Q5: What is the `agent.jar` and how does it get onto the remote agent machine?
**Answer**: The `agent.jar` is the execution client program developed by Jenkins. When using the SSH Launcher, the Controller automatically uploads the `agent.jar` from its own system files onto the remote host directory (configured as *Remote root directory*) via SFTP/SCP. It then executes the command `java -jar agent.jar` to run the agent process.

### Q6: Can a Jenkins agent connect back to the Controller instead of the Controller initiating the SSH connection?
**Answer**: Yes. This is called an **Inbound Agent** (formerly JNLP Agent). In this architecture, the agent machine runs a background daemon that initiates a connection to the Controller over TCP (typically port 50000). This is useful when the agent is located behind a strict NAT or firewall that prohibits inbound SSH connections.

### Q7: What occurs if a Remote Agent goes offline mid-build?
**Answer**: The active build stage immediately fails with an error (e.g., `Agent communication error`). Jenkins marks the build run status as `FAILURE` (or `ABORTED` depending on the failure state) and releases the executors back to the scheduler queue. If the job is configured with retry parameters, Jenkins will attempt to run it again once a matching agent becomes available.

### Q8: How does Jenkins manage workspaces on remote agents?
**Answer**: When a job starts, Jenkins creates a workspace directory under the configured *Remote root directory* on the Agent machine (e.g., `/home/jenkins/agent/workspace/<job-name>`). It clones the source code and executes commands directly in that workspace. The workspace is kept on the agent between builds to cache build dependencies, unless configured otherwise.

### Q9: How can you run Docker commands inside a Jenkins Pipeline executing on a Remote Agent?
**Answer**: 
1. Install Docker on the Agent VM.
2. Add the agent's OS execution user (e.g., `jenkins`) to the system's `docker` group: `sudo usermod -aG docker jenkins`.
3. Restart the agent connection so the process inherits the group permissions. This allows the pipeline to run commands like `docker build` and `docker run` without needing `sudo`.

### Q10: How do you configure environment variables on specific agent nodes?
**Answer**: Navigate to **Manage Jenkins** -> **Nodes** -> Select the Agent -> **Configure**. Scroll to the **Node Properties** section, check **Environment variables**, and add key-value pairs (e.g., `JAVA_HOME` or custom tool paths). These variables will override the global settings when jobs run on this node.

### Q11: What is the purpose of the SSH Agent Plugin in Jenkins?
**Answer**: The SSH Agent Plugin allows Jenkins to share SSH keys securely with build steps. If your build needs to copy artifacts to a target production server via SCP, the SSH Agent plugin exposes the private credentials in the environment during execution, allowing authentication without writing keys to disk.

### Q12: How can we prevent workspaces from filling up the disk on Agent machines?
**Answer**: 
1. Configure the **Workspace Cleanup Plugin** inside your Jenkinsfile pipelines (`cleanWs()`).
2. Use Jenkins **Discard Old Builds** settings to purge history.
3. Configure a cron script on the Agent to periodically run `docker system prune -af` and clean directories.

### Q13: How can you dynamically scale Jenkins agents in a Kubernetes environment?
**Answer**: By installing the **Kubernetes Plugin** on the Controller. Instead of static VMs, the Controller uses the Kubernetes API to spawn a pod (containing the agent client container and compilation container templates) for each build queue. Once the build stages finish, the pod is destroyed, freeing up cluster resources.

### Q14: How does Jenkins handle secret protection on agents?
**Answer**: Secrets are stored encrypted on the Controller. When a build referencing credentials runs on an Agent, the Controller sends the secrets securely over the SSH channel. Jenkins masks these secrets in the build's console output logs (replacing them with `****`).

### Q15: Why is Java required on the Remote Agent machine?
**Answer**: The execution framework client (`agent.jar`) is a Java archive. It runs JVM threads that communicate with the Controller, handle process controls, and monitor system resources. Therefore, a compatible Java Runtime Environment (JRE) must be installed on the Agent VM.

---

## 14. College Viva / Oral Exam Q&A

### Q1: What is the objective of this project?
**Answer**: The objective of this project is to demonstrate distributed task execution in CI/CD. By separating the Jenkins Controller from the build Agent using SSH, we show how to scale builds, run tasks on different OS environments, and keep the master server secure.

### Q2: What port does the Jenkins Web UI run on by default?
**Answer**: By default, Jenkins runs on port **8080**. We open this port on the Controller's firewall so developers can access the management dashboard.

### Q3: Why did we use SSH keys instead of usernames and passwords in this setup?
**Answer**: SSH keys provide passwordless authentication. This allows Jenkins to connect, transfer files, and launch the agent automatically without requiring manual input. Key-based authentication is also more secure than passwords, as it is resistant to brute-force attacks.

### Q4: What does the label 'linux' do in our pipeline?
**Answer**: The label `linux` acts as a selector. It tells the Jenkins scheduler to run this job only on nodes that have been assigned the `linux` label (in this case, VM2), bypassing the Controller or Windows agents.

### Q5: What is the purpose of the SSH authorized_keys file?
**Answer**: The `authorized_keys` file on VM2 holds the public keys of authorized clients. When the Controller attempts to connect, it signs the challenge using its private key. VM2 verifies this signature against the public key in `authorized_keys` to allow access.

### Q6: What is a Declarative Pipeline?
**Answer**: A Declarative Pipeline is a way to define your CI/CD workflows using code (written in a file called a `Jenkinsfile`). It uses a structured syntax (`pipeline`, `stages`, `steps`) that is easy to read, configure, and version-control alongside your application code.

### Q7: Why do we create a separate user account named 'jenkins' on the Agent VM?
**Answer**: Creating a dedicated `jenkins` user limits the access privileges of build jobs. If a build script contains a destructive command (like `rm -rf /`), it can only affect files owned by the `jenkins` user, protecting the host operating system.

### Q8: How can you check if the SSH connection between the two VMs is working?
**Answer**: By running `ssh -i <private-key> jenkins@<Agent-IP>` from the Controller terminal. If it logs into the Agent VM shell without prompting for a password, the connection is working.

### Q9: What does the command `systemctl status jenkins` do?
**Answer**: It checks the status of the Jenkins service daemon. It shows whether Jenkins is running, stopped, or has failed, and displays the most recent log outputs.

### Q10: How does this project reflect industry practices?
**Answer**: In professional software development, controllers are dedicated to orchestrating workflows, while builds run on isolated worker nodes (or containers). This project demonstrates that architecture, showing how to secure, configure, and automate a distributed build pipeline.
