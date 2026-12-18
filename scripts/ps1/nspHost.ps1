# nspHost.ps1: settings and helpers shared by the NSP PowerShell scripts.
# Dot-source it after the param block: . "$PSScriptRoot\nspHost.ps1"
#
# The scripts work from any folder: $NspRoot, the root of the repository, is
# found from the location of this file. By default the configuration is
# config.nsp in $NspRoot (the variable NSP_CONFIG overrides it), the models are
# in nsp-model and the results in nsp-data there.

$NspRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
$NspScript = 'nsp'
if ($MyInvocation.PSCommandPath) { $NspScript = Split-Path -Leaf $MyInvocation.PSCommandPath }
$NspImageRepo = 'karolchlasta/genesis-sim'
$NspContainerBase = 'nsp_genesis'
$NspDefaultTag = '2'
$NspDefaultModelsDir = Join-Path $NspRoot 'nsp-model'
$NspDefaultDataDir = Join-Path $NspRoot 'nsp-data'

# Stop-Nsp MESSAGE: print MESSAGE, prefixed with the script name, and exit 1.
function Stop-Nsp([string] $Message) {
    [Console]::Error.WriteLine("${NspScript}: $Message")
    exit 1
}

# Assert-NspExit: exit with the status of the last native command if it failed.
function Assert-NspExit {
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

# Read-NspConfig [FILE]: read the configuration into $NspConfig and set
# $NspConfigFile to its full path. The file is read as KEY=VALUE lines, the
# format of docker run --env-file; it is never run. Stops if the file is missing
# or still holds the AWS access key settings of NSP 1.0.
function Read-NspConfig([string] $File) {
    if (-not $File) {
        if ($env:NSP_CONFIG) { $File = $env:NSP_CONFIG } else { $File = Join-Path $NspRoot 'config.nsp' }
    }
    if (-not (Test-Path -LiteralPath $File -PathType Leaf)) {
        Stop-Nsp "$File not found. Copy config.nsp.example to config.nsp in $NspRoot and edit it."
    }
    $script:NspConfigFile = (Resolve-Path -LiteralPath $File).Path
    $script:NspConfig = @{}
    foreach ($line in Get-Content -LiteralPath $File) {
        if ($line.StartsWith('#') -or -not $line.Contains('=')) { continue }
        $i = $line.IndexOf('=')
        $key = $line.Substring(0, $i)
        if ($key -eq 'nsp_aws_access_key_id' -or $key -eq 'nsp_aws_secret_access_key') {
            Stop-Nsp "$File sets $key. NSP 2.0 takes AWS credentials from an AWS profile (nsp_aws_profile) or the standard AWS credential chain, not from config.nsp. Remove the nsp_aws_access_key_id and nsp_aws_secret_access_key lines; config.nsp.example shows the settings."
        }
        $script:NspConfig[$key] = $line.Substring($i + 1)
    }
}

# Get-NspSetting KEY [DEFAULT]: the value of KEY, or DEFAULT when it is not set or empty.
function Get-NspSetting([string] $Key, [string] $Default = '') {
    $value = $script:NspConfig[$Key]
    if ($value) { return $value }
    return $Default
}

# Get-NspStorageMode: local or s3, from nsp_storage.
function Get-NspStorageMode {
    $mode = Get-NspSetting 'nsp_storage' 'local'
    if ($mode -cne 'local' -and $mode -cne 's3') {
        Stop-Nsp "nsp_storage in $NspConfigFile must be local or s3, not '$mode'"
    }
    return $mode
}

# Assert-NspS3: stop unless the configuration chooses s3 storage.
function Assert-NspS3 {
    if ((Get-NspStorageMode) -ne 's3') {
        Stop-Nsp "this needs nsp_storage=s3 and nsp_s3_bucket in $NspConfigFile"
    }
}

# Get-NspImage TAG: the image name for TAG.
function Get-NspImage([string] $Tag) {
    if ($Tag -cnotmatch '^[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}$') {
        Stop-Nsp "'$Tag' is not a valid image tag"
    }
    return "${NspImageRepo}:$Tag"
}

# Get-NspContainer [NAME]: NAME, or the newest running NSP container.
function Get-NspContainer([string] $Name) {
    if (-not $Name) {
        $Name = docker ps -q --filter "name=$NspContainerBase" --filter status=running | Select-Object -First 1
    }
    if (-not $Name) {
        Stop-Nsp 'no NSP container is running. Start one with startNspContainer.ps1.'
    }
    return $Name
}

# Get-NspExperimentId EXPERIMENT: the id of an experiment given as its id, as
# experiments/<id> or as an S3 URI, as runSim.sh prints them.
function Get-NspExperimentId([string] $Experiment) {
    $id = $Experiment.TrimEnd('/')
    $id = $id.Substring($id.LastIndexOf('/') + 1)
    if ($id -cnotmatch '^[A-Za-z0-9_.-]{1,255}$' -or $id -eq '.' -or $id -eq '..') {
        Stop-Nsp "'$Experiment' does not name an experiment"
    }
    return $id
}
