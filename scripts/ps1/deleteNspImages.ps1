# deleteNspImages.ps1: remove the NSP images from this computer.
param(
   [switch] $help
)
. "$PSScriptRoot\nspHost.ps1"

if ($help) {
   Write-Output "Usage: ./deleteNspImages.ps1"
   Write-Output "Remove every karolchlasta/genesis-sim image from this computer."
   exit 0
}
$images = @(docker images --filter "reference=$NspImageRepo" -q | Sort-Object -Unique)
if ($images.Count -eq 0) {
   Write-Output "No NSP images found."
   exit 0
}
docker rmi @images
exit $LASTEXITCODE
