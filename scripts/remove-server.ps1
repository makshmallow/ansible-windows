# Remove Server Container Script
# Stops and removes server containers and updates the inventory file

param(
    [Parameter(Mandatory=$true)]
    [string]$Name
)

$ErrorActionPreference = "Stop"

$MasterContainerName = "ansible-master"
$InventoryFile = "ansible/inventory/hosts.ini"

# Check if master container is running (just to verify environment is set up)
$containerStatus = docker ps --filter "name=$MasterContainerName" --format "{{.Names}}"
if ($containerStatus -ne $MasterContainerName) {
    Write-Host "Warning: Master container '$MasterContainerName' is not running" -ForegroundColor Yellow
}

Write-Host "Removing server container(s) matching: $Name" -ForegroundColor Cyan
Write-Host ""

# Find containers matching the name pattern
$containers = docker ps -a --filter "name=$Name" --format "{{.Names}}"

if (-not $containers) {
    Write-Host "No containers found matching '$Name'" -ForegroundColor Yellow
    exit 0
}

$removedContainers = @()

foreach ($container in $containers) {
    # Don't remove the master container
    if ($container -eq $MasterContainerName) {
        Write-Host "Skipping master container: $container" -ForegroundColor Yellow
        continue
    }
    
    Write-Host "Removing container: $container" -ForegroundColor Yellow
    
    # Stop and remove container
    docker stop $container 2>$null | Out-Null
    docker rm $container 2>$null | Out-Null
    
    if ($LASTEXITCODE -eq 0) {
        Write-Host "  Container removed: $container" -ForegroundColor Green
        $removedContainers += $container
    } else {
        Write-Host "  Warning: Failed to remove container: $container" -ForegroundColor Yellow
    }
}

if ($removedContainers.Count -eq 0) {
    Write-Host "No containers were removed" -ForegroundColor Yellow
    exit 0
}

# Update inventory file
Write-Host ""
Write-Host "Updating inventory file..." -ForegroundColor Yellow

# Read current inventory
$inventoryContent = Get-Content $InventoryFile -Raw

# Remove entries for removed containers
foreach ($container in $removedContainers) {
    # Remove lines containing the container name
    $lines = $inventoryContent -split "`r?`n"
    $filteredLines = $lines | Where-Object { $_ -notmatch $container }
    $inventoryContent = $filteredLines -join "`n"
}

# Clean up extra blank lines
$inventoryContent = $inventoryContent -replace "(`r?`n){3,}", "`r`n`r`n"

# Ensure file ends with newline
if (-not $inventoryContent.EndsWith("`n")) {
    $inventoryContent += "`n"
}

# Write updated inventory
Set-Content -Path $InventoryFile -Value $inventoryContent -NoNewline

Write-Host "Inventory file updated" -ForegroundColor Green

Write-Host ""
Write-Host "=== Summary ===" -ForegroundColor Cyan
Write-Host "Removed containers:" -ForegroundColor White
foreach ($container in $removedContainers) {
    Write-Host "  - $container" -ForegroundColor White
}
Write-Host ""




