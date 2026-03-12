# Ansible Playbook Command Wrapper
# Executes ansible-playbook commands in the master container

param(
    [Parameter(ValueFromRemainingArguments=$true)]
    [string[]]$Arguments
)

$MasterContainerName = "ansible-master"

# Check if master container is running
$containerStatus = docker ps --filter "name=$MasterContainerName" --format "{{.Names}}"
if ($containerStatus -ne $MasterContainerName) {
    Write-Host "Error: Master container '$MasterContainerName' is not running" -ForegroundColor Red
    Write-Host "Run .\scripts\setup.ps1 first to start the environment" -ForegroundColor Yellow
    exit 1
}

# Execute ansible-playbook command in the master container
docker exec -it $MasterContainerName ansible-playbook $Arguments

exit $LASTEXITCODE




