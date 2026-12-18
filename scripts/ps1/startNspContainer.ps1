# startNspContainer.ps1: start an NSP container in the background.
param(
   [string] $tag = '',
   [switch] $u,
   [string] $envFile = '',
   [string] $models = '',
   [string] $data = '',
   [switch] $help
)
. "$PSScriptRoot\nspHost.ps1"

if ($help) {
   Write-Output "Usage: ./startNspContainer.ps1 [-tag TAG] [-u] [-envFile CONFIG] [-models MODELS_DIR] [-data DATA_DIR]"
   Write-Output "Start an NSP container in the background from the image karolchlasta/genesis-sim:TAG."
   Write-Output " -tag TAG: image tag (default: $NspDefaultTag)"
   Write-Output " -u: give the container a unique name instead of $NspContainerBase"
   Write-Output " -envFile CONFIG: configuration file (default: config.nsp in the repository root)"
   Write-Output " -models DIR: models, mounted read-only at /nsp/models (default: nsp-model in the repository root)"
   Write-Output " -data DIR: results, mounted at /nsp/data (default: nsp-data in the repository root)"
   Write-Output " -help: show this help message"
   Write-Output "In s3 mode the AWS configuration in ~\.aws is shared with the container, and"
   Write-Output "AWS_PROFILE, AWS_REGION, AWS_DEFAULT_REGION, AWS_ACCESS_KEY_ID,"
   Write-Output "AWS_SECRET_ACCESS_KEY and AWS_SESSION_TOKEN are passed on when they are set."
   exit 0
}
if (-not $tag) { $tag = $NspDefaultTag }
if (-not $models) { $models = $NspDefaultModelsDir }
if (-not $data) { $data = $NspDefaultDataDir }
$name = $NspContainerBase
if ($u) { $name = "${NspContainerBase}_$PID" }

Read-NspConfig $envFile
$storage = Get-NspStorageMode
$image = Get-NspImage $tag

New-Item -ItemType Directory -Force -Path $data | Out-Null
$data = (Resolve-Path -LiteralPath $data).Path
$dockerArgs = @('run', '-d', '--rm', '--name', $name, '--env-file', $NspConfigFile, '-v', "${data}:/nsp/data")
if (Test-Path -LiteralPath $models -PathType Container) {
   $models = (Resolve-Path -LiteralPath $models).Path
   $dockerArgs += @('-v', "${models}:/nsp/models:ro")
}
elseif ($storage -eq 'local') {
   Stop-Nsp "no models in $models. Run loadModels.ps1 first, or name a folder with -models."
}
if ($storage -eq 's3') {
   $aws = Join-Path $HOME '.aws'
   if (Test-Path -LiteralPath $aws -PathType Container) {
      $dockerArgs += @('-v', "${aws}:/home/nsp/.aws")
   }
   foreach ($variable in 'AWS_PROFILE', 'AWS_REGION', 'AWS_DEFAULT_REGION', 'AWS_ACCESS_KEY_ID', 'AWS_SECRET_ACCESS_KEY', 'AWS_SESSION_TOKEN') {
      if ([Environment]::GetEnvironmentVariable($variable)) { $dockerArgs += @('-e', $variable) }
   }
}
$dockerArgs += $image

Write-Output "Starting $name from $image, storage: $storage."
docker @dockerArgs | Out-Null
Assert-NspExit
Write-Output "Started $name. Its output: showNspContainerLogs.ps1 -container $name. To stop it: stopNspContainer.ps1 -container $name."
