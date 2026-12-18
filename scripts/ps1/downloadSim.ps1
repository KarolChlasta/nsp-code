# downloadSim.ps1: get the files of an experiment into the data folder.
param(
   [string] $uri = '',
   [string] $container = '',
   [string] $data = '',
   [switch] $help
)
. "$PSScriptRoot\nspHost.ps1"

if ($help -or -not $uri) {
   Write-Output "Usage: ./downloadSim.ps1 -uri EXPERIMENT [-container CONTAINER] [-data DATA_DIR]"
   Write-Output "Show where the files of an experiment are. In s3 mode, copy them from S3 first."
   Write-Output " -uri EXPERIMENT: the experiment as runSim.sh printed it: experiments/<id>, its S3 URI, or its id"
   Write-Output " -container CONTAINER: name or id of the container, for s3 mode (default: the newest running NSP container)"
   Write-Output " -data DIR: the data folder of the container (default: nsp-data in the repository root)"
   Write-Output " -help: show this help message"
   if ($help) { exit 0 } else { exit 1 }
}
if (-not $data) { $data = $NspDefaultDataDir }
Read-NspConfig
$id = Get-NspExperimentId $uri
$folder = Join-Path (Join-Path $data 'experiments') $id
if ((Get-NspStorageMode) -eq 's3') {
   $container = Get-NspContainer $container
   docker exec $container mkdir -p /nsp/data/experiments
   Assert-NspExit
   docker exec -w /nsp/data/experiments $container downloadSimS3.sh -u $uri
   Assert-NspExit
}
elseif (-not (Test-Path -LiteralPath $folder -PathType Container)) {
   Stop-Nsp "experiment $id not found in $(Join-Path $data 'experiments')"
}
Write-Output "Experiment files: $folder"
