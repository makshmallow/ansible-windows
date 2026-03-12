# Ansible Windows Docker Test Environment
![PowerShell](https://img.shields.io/badge/PowerShell-7.4-blue) ![Docker](https://img.shields.io/badge/Docker-27.0-blue) ![Windows](https://img.shields.io/badge/Windows-11-00CC6A)

A complete Docker-based testing environment for Ansible with support for multiple operating systems.

## Features

- Isolated Docker network for testing
- Master control node with Ansible pre-installed
- Multi-OS server node support (Ubuntu, CentOS, Debian, Alpine)
- Automatic SSH key generation and configuration
- PowerShell utility scripts for easy management
- Dynamic inventory management

## Prerequisites

- Docker Desktop or Docker Engine
- PowerShell 7+ (for Windows)
- SSH client (for key generation)

## Quick Start

### 1. Initial Setup

Run the setup script to create the environment:

#### All images

```powershell
.\scripts\setup.ps1
```

This will:
- Create a Docker network (`ansible-network`)
- Generate SSH keys automatically
- Build master and server node images
- Start the master container

#### Build only specific OS images

```powershell
.\scripts\setup.ps1 -BuildOS ubuntu,debian
 ```

#### Skip all node images (only master)

```powershell
.\scripts\setup.ps1 -SkipNodes
 ```

#### Build specific OS with force rebuild

```powershell
.\scripts\setup.ps1 -BuildOS ubuntu -Force
 ```

This will:
- Create a Docker network (`ansible-network`)
- Generate SSH keys automatically
- Build master and server node images
- Start the master container

### 2. Add Server Nodes

Add server containers with your preferred OS:

```powershell
# Add a single Ubuntu server (default)
.\scripts\add-server.ps1 -Name web1

# Add multiple servers
.\scripts\add-server.ps1 -Name web -Count 3

# Add servers with different OS
.\scripts\add-server.ps1 -Name db -OS centos
.\scripts\add-server.ps1 -Name app -OS debian
.\scripts\add-server.ps1 -Name cache -OS alpine
```

### 3. Test Connection

Test connectivity to all nodes:

```powershell
.\scripts\ansible.ps1 all -m ping
```

### 4. Run Ansible Commands

Use the wrapper scripts to run Ansible commands:

```powershell
# Run ad-hoc commands
.\scripts\ansible.ps1 all -m shell -a "uptime"
.\scripts\ansible.ps1 all -m setup

# Run playbooks
.\scripts\ansible-playbook.ps1 playbooks/example.yml
```

### 5. Remove Servers

Remove server containers:

```powershell
# Remove a specific container
.\scripts\remove-server.ps1 -Name web1

# Remove multiple containers (by pattern)
.\scripts\remove-server.ps1 -Name web
```

## Directory Structure

```
ansible_test/
├── docker/
│   ├── Dockerfile.master          # Master node image
│   ├── Dockerfile.node.ubuntu     # Ubuntu server image
│   ├── Dockerfile.node.debian     # Debian server image
│   ├── Dockerfile.node.centos     # CentOS/Rocky Linux server image
│   ├── Dockerfile.node.alpine     # Alpine server image
│   └── ssh/                        # SSH keys (auto-generated)
├── ansible/
│   ├── ansible.cfg                 # Ansible configuration
│   ├── inventory/
│   │   └── hosts.ini               # Dynamic inventory (auto-managed)
│   └── playbooks/                  # Your Ansible playbooks
└── scripts/
    ├── setup.ps1                   # Initial setup script
    ├── ansible.ps1                 # Ansible command wrapper
    ├── ansible-playbook.ps1        # Ansible-playbook wrapper
    ├── add-server.ps1              # Add server containers
    └── remove-server.ps1           # Remove server containers
```

## Supported Operating Systems

- **Ubuntu** (default) - `ubuntu:22.04`
- **CentOS/Rocky Linux** - `rockylinux:8`
- **Debian** - `debian:11`
- **Alpine** - `alpine:latest`

## Scripts Reference

### setup.ps1

Initial environment setup. Run this first.

```powershell
.\scripts\setup.ps1 [-Force]
```

- `-Force`: Regenerate SSH keys even if they exist

### add-server.ps1

Add new server containers.

```powershell
.\scripts\add-server.ps1 -Name <name> [-OS <os>] [-Count <number>]
```

- `-Name`: Container name prefix (required)
- `-OS`: Operating system (ubuntu, centos, debian, alpine). Default: ubuntu
- `-Count`: Number of containers to create. Default: 1

### remove-server.ps1

Remove server containers.

```powershell
.\scripts\remove-server.ps1 -Name <name>
```

- `-Name`: Container name or pattern to match

### ansible.ps1

Wrapper for `ansible` command.

```powershell
.\scripts\ansible.ps1 <ansible-arguments>
```

Example:
```powershell
.\scripts\ansible.ps1 all -m ping
.\scripts\ansible.ps1 web -m shell -a "df -h"
```

### ansible-playbook.ps1

Wrapper for `ansible-playbook` command.

```powershell
.\scripts\ansible-playbook.ps1 <playbook-arguments>
```

Example:
```powershell
.\scripts\ansible-playbook.ps1 playbooks/install.yml
.\scripts\ansible-playbook.ps1 playbooks/configure.yml -v
```

## Container Management

### View Running Containers

```powershell
docker ps --filter "network=ansible-network"
```

### Access Master Container Shell

```powershell
docker exec -it ansible-master /bin/bash
```

### Access Server Container Shell

```powershell
docker exec -it <container-name> /bin/bash
# or /bin/sh for Alpine
```

### View Container Logs

```powershell
docker logs ansible-master
docker logs <container-name>
```

## Network Information

- **Network Name**: `ansible-network`
- **Subnet**: `172.20.0.0/16`
- **Master Container**: `ansible-master`
- **SSH Port Mapping**: Host port 2222 → Container port 22 (master only)

## Troubleshooting

### Master container not running

```powershell
docker start ansible-master
```

### SSH connection issues

Regenerate SSH keys:

```powershell
.\scripts\setup.ps1 -Force
```

### Container can't connect to network

Ensure the network exists:

```powershell
docker network ls | Select-String "ansible-network"
```

If missing, run setup again:

```powershell
.\scripts\setup.ps1
```

### Inventory not updating

Check the inventory file:

```powershell
Get-Content ansible/inventory/hosts.ini
```

Manually verify container IPs:

```powershell
docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' <container-name>
```

## Notes

- SSH keys are automatically generated and shared between all containers
- Host key checking is disabled for testing convenience
- The `ansible/` directory is mounted into the master container at `/ansible`
- Server containers are automatically added to the inventory file
- All containers use root user with key-based authentication

## License

This is a testing environment setup. Use as needed for development and testing purposes.




