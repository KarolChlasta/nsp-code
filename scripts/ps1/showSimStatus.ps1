# showSimStatus.ps1: show the progress of the current simulation.
param(
   [string] $container = '',
   [switch] $help
)
. "$PSScriptRoot\nspHost.ps1"

if ($help) {
   Write-Output "Usage: ./showSimStatus.ps1 [-container CONTAINER]"
   Write-Output "Show the progress of the current simulation."
   Write-Output " -container CONTAINER: name or id of the container (default: the newest running NSP container)"
   Write-Output " -help: show this help message"
   exit 0
}
$container = Get-NspContainer $container
docker exec $container showStat.sh
exit $LASTEXITCODE
