# showNspContainerLogs.ps1: show the output of an NSP container.
param(
   [string] $container = '',
   [switch] $help
)
. "$PSScriptRoot\nspHost.ps1"

if ($help) {
   Write-Output "Usage: ./showNspContainerLogs.ps1 [-container CONTAINER]"
   Write-Output "Show the output of an NSP container."
   Write-Output " -container CONTAINER: name or id of the container (default: the newest running NSP container)"
   Write-Output " -help: show this help message"
   exit 0
}
$container = Get-NspContainer $container
docker logs $container
exit $LASTEXITCODE
