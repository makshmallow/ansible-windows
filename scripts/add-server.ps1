# Add Server Container Script
# Creates new server containers and updates the inventory file

param(
    [Parameter(Mandatory=$true)]
    [string]$Name,
    
    [Parameter()]
    [ValidateSet("ubuntu", "centos", "debian", "alpine")]
    [string]$OS = "ubuntu",
    
    [Parameter()]
    [int]$Count = 1
)

$ErrorActionPreference = "Stop"

$NetworkName = "ansible-network"
$MasterContainerName = "ansible-master"
$InventoryFile = "ansible/inventory/hosts.ini"

# Check if master container is running
$containerStatus = docker ps --filter "name=$MasterContainerName" --format "{{.Names}}"
if ($containerStatus -ne $MasterContainerName) {
    Write-Host "Error: Master container '$MasterContainerName' is not running" -ForegroundColor Red
    Write-Host "Run .\scripts\setup.ps1 first to start the environment" -ForegroundColor Yellow
    exit 1
}

# Check if network exists
$networkExists = docker network ls --filter "name=$NetworkName" --format "{{.Name}}"
if ($networkExists -ne $NetworkName) {
    Write-Host "Error: Network '$NetworkName' does not exist" -ForegroundColor Red
    Write-Host "Run .\scripts\setup.ps1 first to create the network" -ForegroundColor Yellow
    exit 1
}

# Check if node image exists
$imageName = "ansible-node:$OS"
$imageExists = docker images --format "{{.Repository}}:{{.Tag}}" | Select-String -Pattern "^$imageName$"
if (-not $imageExists) {
    Write-Host "Error: Image '$imageName' does not exist" -ForegroundColor Red
    Write-Host "Run .\scripts\setup.ps1 first to build the images" -ForegroundColor Yellow
    exit 1
}

Write-Host "Adding $Count server container(s) with OS: $OS" -ForegroundColor Cyan
Write-Host ""

$createdContainers = @()

for ($i = 1; $i -le $Count; $i++) {
    $containerName = if ($Count -eq 1) { $Name } else { "${Name}-$i" }
    
    # Check if container already exists
    $existingContainer = docker ps -a --filter "name=^${containerName}$" --format "{{.Names}}"
    if ($existingContainer -eq $containerName) {
        Write-Host "Container '$containerName' already exists, skipping..." -ForegroundColor Yellow
        continue
    }
    
    Write-Host "Creating container: $containerName" -ForegroundColor Yellow
    
    # Start container
    docker run -d `
        --name $containerName `
        --network $NetworkName `
        $imageName
    
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Error: Failed to create container '$containerName'" -ForegroundColor Red
        continue
    }
    
    # Wait a moment for SSH to start
    Start-Sleep -Seconds 2
    
    # Get container IP
    $containerIP = docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' $containerName
    
    Write-Host "  Container created: $containerName (IP: $containerIP)" -ForegroundColor Green
    
    $createdContainers += @{
        Name = $containerName
        IP = $containerIP
        OS = $OS
    }
}

if ($createdContainers.Count -eq 0) {
    Write-Host "No containers were created" -ForegroundColor Yellow
    exit 0
}

# Update inventory file
Write-Host ""
Write-Host "Updating inventory file..." -ForegroundColor Yellow

# Read current inventory
$inventoryContent = Get-Content $InventoryFile -Raw

# Remove existing entries for these containers (if any)
foreach ($container in $createdContainers) {
    $pattern = "(?m)^.*$($container.Name).*$"
    $inventoryContent = $inventoryContent -replace $pattern, ""
}

# Add new entries
$newEntries = ""
foreach ($container in $createdContainers) {
    $newEntries += "$($container.Name) ansible_host=$($container.IP) ansible_connection=ssh`n"
}

# Find the [servers] section and add entries
if ($inventoryContent -match '(\[servers\])') {
    $inventoryContent = $inventoryContent -replace '(\[servers\])', "`$1`n$newEntries"
} else {
    # Add [servers] section if it doesn't exist
    $inventoryContent += "`n[servers]`n$newEntries"
}

# Clean up extra blank lines
$inventoryContent = $inventoryContent -replace "(`r?`n){3,}", "`r`n`r`n"

# Write updated inventory
Set-Content -Path $InventoryFile -Value $inventoryContent -NoNewline

Write-Host "Inventory file updated" -ForegroundColor Green

Write-Host ""
Write-Host "=== Summary ===" -ForegroundColor Cyan
foreach ($container in $createdContainers) {
    Write-Host "  $($container.Name) - $($container.IP) ($($container.OS))" -ForegroundColor White
}
Write-Host ""
Write-Host "Test connection with: .\scripts\ansible.ps1 all -m ping" -ForegroundColor Yellow




