# showNspQueue.ps1: show the local queue of an NSP container, or the remote queue.
param(
   [switch] $local,
   [switch] $remote,
   [string] $container = '',
   [switch] $help
)
. "$PSScriptRoot\nspHost.ps1"

if ($help) {
   Write-Output "Usage: ./showNspQueue.ps1 [-local | -remote] [-container CONTAINER]"
   Write-Output "Show the local queue of an NSP container (default), or the remote queue in S3."
   Write-Output " -local: the local queue of the container"
   Write-Output " -remote: the remote queue in S3; needs nsp_storage=s3"
   Write-Output " -container CONTAINER: name or id of the container (default: the newest running NSP container)"
   Write-Output " -help: show this help message"
   exit 0
}
if ($remote) {
   Read-NspConfig
   Assert-NspS3
   $container = Get-NspContainer $container
   docker exec $container showQueue.sh --remote
}
else {
   $container = Get-NspContainer $container
   docker exec -w /nsp/work $container showQueue.sh
}
exit $LASTEXITCODE
