# pullNspImage.ps1: download the NSP image.
param(
   [string] $tag = '',
   [switch] $help
)
. "$PSScriptRoot\nspHost.ps1"

if ($help) {
   Write-Output "Usage: ./pullNspImage.ps1 [-tag TAG]"
   Write-Output "Download the image karolchlasta/genesis-sim:TAG."
   Write-Output " -tag TAG: image tag (default: $NspDefaultTag; the image of NSP 1.0 is prod)"
   Write-Output " -help: show this help message"
   exit 0
}
if (-not $tag) { $tag = $NspDefaultTag }
$image = Get-NspImage $tag
docker pull $image
exit $LASTEXITCODE
