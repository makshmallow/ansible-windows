# Ansible Docker Test Environment Setup Script
# This script sets up the complete Ansible testing environment

param(
    [switch]$Force = $false,
    [string[]]$BuildOS = @(),
    [switch]$SkipNodes = $false
)

$ErrorActionPreference = "Stop"

# Configuration
$NetworkName = "ansible-network"
$NetworkSubnet = "172.20.0.0/16"
$MasterContainerName = "ansible-master"
$MasterImageName = "ansible-master:latest"
$SshKeyDir = "docker/ssh"
$SshPrivateKey = "$SshKeyDir/ansible_key"
$SshPublicKey = "$SshKeyDir/ansible_key.pub"

Write-Host "=== Ansible Docker Test Environment Setup ===" -ForegroundColor Cyan
Write-Host ""

# Check if Docker is running
Write-Host "Checking Docker..." -ForegroundColor Yellow
try {
    docker info | Out-Null
    Write-Host "Docker is running" -ForegroundColor Green
} catch {
    Write-Host "Error: Docker is not running or not accessible" -ForegroundColor Red
    exit 1
}

# Create SSH key directory
Write-Host "Creating SSH key directory..." -ForegroundColor Yellow
if (-not (Test-Path $SshKeyDir)) {
    New-Item -ItemType Directory -Path $SshKeyDir -Force | Out-Null
    Write-Host "Created directory: $SshKeyDir" -ForegroundColor Green
}

# Generate SSH keys if they don't exist
Write-Host "Checking SSH keys..." -ForegroundColor Yellow
if (-not (Test-Path $SshPrivateKey) -or -not (Test-Path $SshPublicKey) -or $Force) {
    if ($Force -and (Test-Path $SshPrivateKey)) {
        Write-Host "Removing existing SSH keys (force mode)..." -ForegroundColor Yellow
        Remove-Item $SshPrivateKey -Force -ErrorAction SilentlyContinue
        Remove-Item $SshPublicKey -Force -ErrorAction SilentlyContinue
    }
    
    Write-Host "Generating SSH key pair..." -ForegroundColor Yellow
    ssh-keygen -t rsa -b 4096 -f $SshPrivateKey -N '""' -C "ansible-docker-test"
    
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Error: Failed to generate SSH keys" -ForegroundColor Red
        exit 1
    }
    Write-Host "SSH keys generated successfully" -ForegroundColor Green
} else {
    Write-Host "SSH keys already exist, skipping generation" -ForegroundColor Green
}

# Create Docker network
Write-Host "Creating Docker network..." -ForegroundColor Yellow
$networkExists = docker network ls --filter "name=$NetworkName" --format "{{.Name}}"
if ($networkExists -eq $NetworkName) {
    Write-Host "Network '$NetworkName' already exists" -ForegroundColor Green
} else {
    docker network create --subnet=$NetworkSubnet $NetworkName
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Error: Failed to create Docker network" -ForegroundColor Red
        exit 1
    }
    Write-Host "Network '$NetworkName' created successfully" -ForegroundColor Green
}

# Build master image
Write-Host "Building master node image..." -ForegroundColor Yellow
docker build -f docker/Dockerfile.master -t $MasterImageName .
if ($LASTEXITCODE -ne 0) {
    Write-Host "Error: Failed to build master image" -ForegroundColor Red
    exit 1
}
Write-Host "Master image built successfully" -ForegroundColor Green

# Build node images for each OS
Write-Host "Building server node images..." -ForegroundColor Yellow
$nodeImages = @(
    @{OS="ubuntu"; Dockerfile="docker/Dockerfile.node.ubuntu"},
    @{OS="debian"; Dockerfile="docker/Dockerfile.node.debian"},
    @{OS="centos"; Dockerfile="docker/Dockerfile.node.centos"},
    @{OS="alpine"; Dockerfile="docker/Dockerfile.node.alpine"}
)

# Determine which images to build
$imagesToBuild = @()
if ($SkipNodes) {
    Write-Host "Skipping all node images (SkipNodes specified)" -ForegroundColor Yellow
} elseif ($BuildOS.Count -eq 0) {
    Write-Host "No OS specified, building all node images..." -ForegroundColor Yellow
    $imagesToBuild = $nodeImages
} else {
    Write-Host "Building specified OS images: $($BuildOS -join ', ')" -ForegroundColor Yellow
    foreach ($os in $BuildOS) {
        $nodeImage = $nodeImages | Where-Object { $_.OS -eq $os.ToLower() }
        if ($nodeImage) {
            $imagesToBuild += $nodeImage
        } else {
            Write-Host "  Warning: Unknown OS '$os', skipping" -ForegroundColor Yellow
        }
    }
}

foreach ($nodeImage in $imagesToBuild) {
    Write-Host "  Building ansible-node:$($nodeImage.OS)..." -ForegroundColor Yellow
    docker build -f $nodeImage.Dockerfile -t "ansible-node:$($nodeImage.OS)" .
    if ($LASTEXITCODE -ne 0) {
        Write-Host "  Warning: Failed to build $($nodeImage.OS) image" -ForegroundColor Yellow
    } else {
        Write-Host "  ansible-node:$($nodeImage.OS) built successfully" -ForegroundColor Green
    }
}

# Check if master container already exists
Write-Host "Checking for existing master container..." -ForegroundColor Yellow
$existingContainer = docker ps -a --filter "name=$MasterContainerName" --format "{{.Names}}"
if ($existingContainer -eq $MasterContainerName) {
    Write-Host "Removing existing master container..." -ForegroundColor Yellow
    docker stop $MasterContainerName 2>$null | Out-Null
    docker rm $MasterContainerName 2>$null | Out-Null
}

# Start master container
Write-Host "Starting master container..." -ForegroundColor Yellow
$ansiblePath = (Resolve-Path "ansible").Path
docker run -d `
    --name $MasterContainerName `
    --network $NetworkName `
    -v "${ansiblePath}:/ansible" `
    -v "${PWD}/${SshKeyDir}:/ansible/../docker/ssh:ro" `
    -p 2222:22 `
    $MasterImageName

if ($LASTEXITCODE -ne 0) {
    Write-Host "Error: Failed to start master container" -ForegroundColor Red
    exit 1
}
Write-Host "Master container started successfully" -ForegroundColor Green

# Wait a moment for SSH to start
Start-Sleep -Seconds 2

# Get master container IP
$masterIP = docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' $MasterContainerName
Write-Host "Master container IP: $masterIP" -ForegroundColor Cyan

Write-Host ""
Write-Host "=== Setup Complete ===" -ForegroundColor Green
Write-Host ""
Write-Host "Master container: $MasterContainerName" -ForegroundColor Cyan
Write-Host "Network: $NetworkName" -ForegroundColor Cyan
Write-Host ""
Write-Host "Usage examples:" -ForegroundColor Yellow
Write-Host "  Build all images: .\scripts\setup.ps1" -ForegroundColor White
Write-Host "  Build specific OS: .\scripts\setup.ps1 -BuildOS ubuntu,debian" -ForegroundColor White
Write-Host "  Skip node images: .\scripts\setup.ps1 -SkipNodes" -ForegroundColor White
Write-Host "  Force rebuild: .\scripts\setup.ps1 -Force" -ForegroundColor White
Write-Host ""
Write-Host "Next steps:" -ForegroundColor Yellow
Write-Host "  1. Add server nodes: .\scripts\add-server.ps1 -Name web -OS ubuntu" -ForegroundColor White
Write-Host "  2. Test connection: .\scripts\ansible.ps1 all -m ping" -ForegroundColor White
Write-Host ""




