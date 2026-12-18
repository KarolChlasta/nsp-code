# loadModels.ps1: get the NSP models, and in s3 mode upload them to S3.
param(
   [string] $models = '',
   [string] $container = '',
   [switch] $help
)
. "$PSScriptRoot\nspHost.ps1"

$repository = 'https://github.com/KarolChlasta/nsp-model.git'

if ($help) {
   Write-Output "Usage: ./loadModels.ps1 [-models MODELS_DIR] [-container CONTAINER]"
   Write-Output "Clone nsp-model into MODELS_DIR, or update the clone there. In s3 mode, also upload"
   Write-Output "the models to S3 through a running NSP container that has MODELS_DIR mounted."
   Write-Output " -models DIR: the folder for the models (default: nsp-model in the repository root)"
   Write-Output " -container CONTAINER: name or id of the container, for s3 mode (default: the newest running NSP container)"
   Write-Output " -help: show this help message"
   exit 0
}
if (-not $models) { $models = $NspDefaultModelsDir }
Read-NspConfig
$storage = Get-NspStorageMode
if (Test-Path -LiteralPath (Join-Path $models '.git') -PathType Container) {
   git -C $models pull --ff-only
   Assert-NspExit
}
elseif (Test-Path -LiteralPath $models) {
   Stop-Nsp "$models exists and is not a clone of nsp-model; name another folder with -models"
}
else {
   git clone --recursive $repository $models
   Assert-NspExit
}
if ($storage -eq 's3') {
   $container = Get-NspContainer $container
   docker exec -w /nsp/models $container uploadModelsS3.sh
   exit $LASTEXITCODE
}
Write-Output "The models are in $models; startNspContainer.ps1 mounts them at /nsp/models."
