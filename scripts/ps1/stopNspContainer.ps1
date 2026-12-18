# stopNspContainer.ps1: stop an NSP container and remove it.
param(
   [string] $container = '',
   [switch] $help
)
. "$PSScriptRoot\nspHost.ps1"

if ($help) {
   Write-Output "Usage: ./stopNspContainer.ps1 [-container CONTAINER]"
   Write-Output "Stop an NSP container and remove it."
   Write-Output " -container CONTAINER: name or id of the container (default: the newest running NSP container)"
   Write-Output " -help: show this help message"
   exit 0
}
$container = Get-NspContainer $container
docker stop $container | Out-Null
Assert-NspExit
# Containers started with --rm are removed when they stop.
docker rm $container 2>&1 | Out-Null
Write-Output "NSP container $container stopped and removed."
