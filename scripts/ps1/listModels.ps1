# listModels.ps1: list the models in the model store.
param(
   [string] $container = '',
   [switch] $help
)
. "$PSScriptRoot\nspHost.ps1"

if ($help) {
   Write-Output "Usage: ./listModels.ps1 [-container CONTAINER]"
   Write-Output "List the models in the model store."
   Write-Output " -container CONTAINER: name or id of the container (default: the newest running NSP container)"
   Write-Output " -help: show this help message"
   exit 0
}
$container = Get-NspContainer $container
docker exec $container listModels.sh
exit $LASTEXITCODE
