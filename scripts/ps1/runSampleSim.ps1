# runSampleSim.ps1: run the three sample simulations and show where their results are.
param(
   [string] $container = '',
   [string] $data = '',
   [switch] $help
)
. "$PSScriptRoot\nspHost.ps1"

if ($help) {
   Write-Output "Usage: ./runSampleSim.ps1 [-container CONTAINER] [-data DATA_DIR]"
   Write-Output "Run the three sample RetNet40 simulations in an NSP container, one after another,"
   Write-Output "and show where their results are (in s3 mode, after copying them from S3)."
   Write-Output " -container CONTAINER: name or id of the container (default: the newest running NSP container)"
   Write-Output " -data DIR: the data folder of the container (default: nsp-data in the repository root)"
   Write-Output " -help: show this help message"
   exit 0
}
if (-not $data) { $data = $NspDefaultDataDir }
Read-NspConfig
$container = Get-NspContainer $container
$n = 0
foreach ($pattern in '0', 'A', '1') {
   $n += 1
   $output = docker exec -w /nsp/work $container runSim.sh --simulator genesis --modelName RetNet40 `
      --simSuffix "Docker-sample-$n" --simDesc RetNet40 --simTimeStepInSec 0.00005 --simTime 1 `
      --columnDepth 25 --synapticProbability 0.1 --retX 5 --retY 8 --parallelMode 0 `
      --numNodes 1 --modelInput $pattern
   $output | Write-Output
   $experiment = $output | Select-Object -Last 1
   & "$PSScriptRoot\downloadSim.ps1" -container $container -data $data -uri $experiment
   Assert-NspExit
}
