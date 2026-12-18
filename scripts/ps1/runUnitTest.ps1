# runUnitTest.ps1: test an NSP image with short GENESIS and PGENESIS simulations.
param(
   [string] $tag = '',
   [switch] $help
)
. "$PSScriptRoot\nspHost.ps1"

if ($help) {
   Write-Output "Usage: ./runUnitTest.ps1 [-tag TAG]"
   Write-Output "Run tests/smoke/run.sh against karolchlasta/genesis-sim:TAG: RetNet40 on GENESIS"
   Write-Output "and 2neurons on PGENESIS on three processes. Needs Docker, git and bash (for"
   Write-Output "example from Git for Windows)."
   Write-Output " -tag TAG: image tag (default: $NspDefaultTag)"
   Write-Output " -help: show this help message"
   exit 0
}
if (-not $tag) { $tag = $NspDefaultTag }
$image = Get-NspImage $tag
if (-not (Get-Command bash -ErrorAction SilentlyContinue)) {
   Stop-Nsp 'bash not found; the smoke test is a bash script (Git for Windows provides bash)'
}
bash (Join-Path $NspRoot 'tests/smoke/run.sh') $image
exit $LASTEXITCODE
