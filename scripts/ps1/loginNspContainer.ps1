# loginNspContainer.ps1: open a shell in an NSP container.
param(
   [string] $container = '',
   [switch] $help
)
. "$PSScriptRoot\nspHost.ps1"

if ($help) {
   Write-Output "Usage: ./loginNspContainer.ps1 [-container CONTAINER]"
   Write-Output "Open a shell in an NSP container."
   Write-Output " -container CONTAINER: name or id of the container (default: the newest running NSP container)"
   Write-Output " -help: show this help message"
   exit 0
}
$container = Get-NspContainer $container
docker exec -it $container bash
exit $LASTEXITCODE
