# runSimLocally.ps1: run a queue file of simulations in an NSP container.
param(
   [string] $container = '',
   [string] $filePath = '',
   [switch] $help
)
. "$PSScriptRoot\nspHost.ps1"

if ($help) {
   Write-Output "Usage: ./runSimLocally.ps1 [-container CONTAINER] [-filePath QUEUE_FILE]"
   Write-Output "Copy a queue file into an NSP container and run its simulations there, one at a time."
   Write-Output " -container CONTAINER: name or id of the container (default: the newest running NSP container)"
   Write-Output " -filePath QUEUE_FILE: the queue (default: nsp-queues\localNspQueue.nsp in the repository root)"
   Write-Output " -help: show this help message"
   Write-Output "Each line of the queue is one runSim.sh command; lines that fail validation are skipped and recorded."
   exit 0
}
if (-not $filePath) { $filePath = Join-Path $NspRoot 'nsp-queues\localNspQueue.nsp' }
if (-not (Test-Path -LiteralPath $filePath -PathType Leaf)) { Stop-Nsp "queue file $filePath not found" }
$container = Get-NspContainer $container
Write-Output "Running the queue $filePath in $container."
Get-Content -LiteralPath $filePath | docker exec -i -w /nsp/work $container tee localSimulationQueue.nsp | Out-Null
Assert-NspExit
docker exec -w /nsp/work $container runSimLocally.sh
exit $LASTEXITCODE
