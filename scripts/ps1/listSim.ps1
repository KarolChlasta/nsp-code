# listSim.ps1: list the latest experiments and whether each has results.
param(
   [string] $container = '',
   [string] $n = '10',
   [switch] $help
)
. "$PSScriptRoot\nspHost.ps1"

if ($help) {
   Write-Output "Usage: ./listSim.ps1 [-container CONTAINER] [-n NUMBER]"
   Write-Output "List the latest experiments in storage."
   Write-Output " -container CONTAINER: name or id of the container (default: the newest running NSP container)"
   Write-Output " -n NUMBER: how many experiments to list (default: 10)"
   Write-Output " -help: show this help message"
   exit 0
}
if ($n -cnotmatch '^[0-9]{1,6}$') { Stop-Nsp "-n needs a whole number, not '$n'" }
$container = Get-NspContainer $container
docker exec $container listSim.sh -n $n
exit $LASTEXITCODE
