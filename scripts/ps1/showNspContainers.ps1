# showNspContainers.ps1: list the NSP containers.
param(
   [switch] $help
)
. "$PSScriptRoot\nspHost.ps1"

if ($help) {
   Write-Output "Usage: ./showNspContainers.ps1"
   Write-Output "List the running and the stopped NSP containers."
   exit 0
}
Write-Output "Running containers:"
docker ps --filter "name=$NspContainerBase"
Write-Output "Stopped containers:"
docker ps --filter "name=$NspContainerBase" --filter status=exited
