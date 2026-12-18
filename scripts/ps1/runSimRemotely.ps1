# runSimRemotely.ps1: store a queue file as the remote queue in S3.
param(
   [string] $container = '',
   [string] $filePath = '',
   [switch] $help
)
. "$PSScriptRoot\nspHost.ps1"

if ($help) {
   Write-Output "Usage: ./runSimRemotely.ps1 [-container CONTAINER] [-filePath QUEUE_FILE]"
   Write-Output "Check every line of a queue file and store it as the remote queue in S3, where the"
   Write-Output "NSP containers in the cloud take their simulations from. Needs nsp_storage=s3."
   Write-Output " -container CONTAINER: name or id of the container (default: the newest running NSP container)"
   Write-Output " -filePath QUEUE_FILE: the queue (default: nsp-queues\remoteNspQueue.nsp in the repository root)"
   Write-Output " -help: show this help message"
   exit 0
}
if (-not $filePath) { $filePath = Join-Path $NspRoot 'nsp-queues\remoteNspQueue.nsp' }
Read-NspConfig
Assert-NspS3
if (-not (Test-Path -LiteralPath $filePath -PathType Leaf)) { Stop-Nsp "queue file $filePath not found" }
$container = Get-NspContainer $container
Get-Content -LiteralPath $filePath | docker exec -i $container putRemoteQueue.sh
exit $LASTEXITCODE
