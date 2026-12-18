#!/usr/bin/env bats
# Tests for the PowerShell host scripts in scripts/ps1, run with pwsh. Skipped
# when pwsh is not installed. docker and git are replaced by the stubs in
# tests/stubs/host, as in host_scripts.bats.

load test_helper

setup() {
    command -v pwsh > /dev/null || skip "pwsh is not installed"
    export REPO_ROOT
    export PATH="$BATS_TEST_DIRNAME/stubs/host:$PATH"
    export NSP_TEST_DOCKER_CALLS="$BATS_TEST_TMPDIR/docker-calls"
    export NSP_TEST_DOCKER_STDIN="$BATS_TEST_TMPDIR/docker-stdin"
    export NSP_TEST_GIT_CALLS="$BATS_TEST_TMPDIR/git-calls"
    export NSP_TEST_CONTAINER=nsp_genesis
    export NSP_CONFIG="$BATS_TEST_TMPDIR/config.nsp"
    export HOME="$BATS_TEST_TMPDIR/home"
    unset AWS_PROFILE AWS_REGION AWS_DEFAULT_REGION AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN
    mkdir -p "$HOME" "$BATS_TEST_TMPDIR/models"
    models="$BATS_TEST_TMPDIR/models"
    data="$BATS_TEST_TMPDIR/data"
    printf 'nsp_storage=local\nnsp_region=eu-west-1\n' > "$NSP_CONFIG"
    cd "$BATS_TEST_TMPDIR"
}

ps1() {
    local script=$1
    shift
    pwsh -NoProfile -NonInteractive -File "$REPO_ROOT/scripts/ps1/$script" "$@"
}

use_s3() {
    printf 'nsp_storage=s3\nnsp_s3_bucket=nsp-test\n' > "$NSP_CONFIG"
}

@test "every PowerShell script parses" {
    run pwsh -NoProfile -NonInteractive -Command '
        $failed = 0
        foreach ($file in Get-ChildItem (Join-Path $env:REPO_ROOT "scripts/ps1") -Filter *.ps1) {
            $errors = $null
            [System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref] $null, [ref] $errors) | Out-Null
            foreach ($e in $errors) { Write-Output "$($file.Name): $($e.Message)"; $failed = 1 }
        }
        exit $failed'
    [ "$status" -eq 0 ]
}

@test "startNspContainer.ps1 stops when config.nsp still holds AWS access keys" {
    printf 'nsp_aws_access_key_id=XXXXXXXXX\n' >> "$NSP_CONFIG"
    run ps1 startNspContainer.ps1 -models "$models" -data "$data"
    [ "$status" -eq 1 ]
    [[ $output == *"sets nsp_aws_access_key_id"* ]]
    [ ! -e "$NSP_TEST_DOCKER_CALLS" ]
}

@test "startNspContainer.ps1 runs image tag 2 detached, with the folders mounted and no ports" {
    run ps1 startNspContainer.ps1 -models "$models" -data "$data"
    [ "$status" -eq 0 ]
    [ "$(cat "$NSP_TEST_DOCKER_CALLS")" = "run -d --rm --name nsp_genesis --env-file $NSP_CONFIG -v $data:/nsp/data -v $models:/nsp/models:ro karolchlasta/genesis-sim:2" ]
}

@test "startNspContainer.ps1 in s3 mode shares ~/.aws and passes AWS variables by name only" {
    use_s3
    mkdir -p "$HOME/.aws"
    export AWS_PROFILE=nsp AWS_SECRET_ACCESS_KEY=secret-value
    run ps1 startNspContainer.ps1 -models "$BATS_TEST_TMPDIR/none" -data "$data"
    [ "$status" -eq 0 ]
    grep -q -- "-v $HOME/.aws:/home/nsp/.aws " "$NSP_TEST_DOCKER_CALLS"
    grep -q -- '-e AWS_PROFILE -e AWS_SECRET_ACCESS_KEY ' "$NSP_TEST_DOCKER_CALLS"
    ! grep -q 'secret-value' "$NSP_TEST_DOCKER_CALLS"
}

@test "startNspContainer.ps1 refuses a malformed tag" {
    run ps1 startNspContainer.ps1 -tag 'x;y' -models "$models" -data "$data"
    [ "$status" -eq 1 ]
    [ ! -e "$NSP_TEST_DOCKER_CALLS" ]
}

@test "runSimLocally.ps1 passes the queue on standard input and starts the local runner" {
    printf '%s\n' "$GENESIS_LINE" > queue.nsp
    run ps1 runSimLocally.ps1 -filePath queue.nsp
    [ "$status" -eq 0 ]
    [ "$(tr -d '\r' < "$NSP_TEST_DOCKER_STDIN")" = "$GENESIS_LINE" ]
    grep -q '^exec -i -w /nsp/work nsp_genesis tee localSimulationQueue.nsp$' "$NSP_TEST_DOCKER_CALLS"
    grep -q '^exec -w /nsp/work nsp_genesis runSimLocally.sh$' "$NSP_TEST_DOCKER_CALLS"
}

@test "runSimRemotely.ps1 needs s3 mode, then stores the queue through the container" {
    printf '%s\n' "$GENESIS_LINE" > queue.nsp
    run ps1 runSimRemotely.ps1 -filePath queue.nsp
    [ "$status" -eq 1 ]
    use_s3
    run ps1 runSimRemotely.ps1 -filePath queue.nsp
    [ "$status" -eq 0 ]
    grep -q '^exec -i nsp_genesis putRemoteQueue.sh$' "$NSP_TEST_DOCKER_CALLS"
}

@test "showNspQueue.ps1 shows the local queue, or the remote one in s3 mode" {
    run ps1 showNspQueue.ps1
    [ "$status" -eq 0 ]
    grep -q '^exec -w /nsp/work nsp_genesis showQueue.sh$' "$NSP_TEST_DOCKER_CALLS"
    use_s3
    run ps1 showNspQueue.ps1 -remote
    [ "$status" -eq 0 ]
    grep -q '^exec nsp_genesis showQueue.sh --remote$' "$NSP_TEST_DOCKER_CALLS"
}

@test "listSim.ps1 passes the number as one argument and refuses anything else" {
    run ps1 listSim.ps1 -n 5
    [ "$status" -eq 0 ]
    grep -q '^exec nsp_genesis listSim.sh -n 5$' "$NSP_TEST_DOCKER_CALLS"
    run ps1 listSim.ps1 -n '5; rm -rf /'
    [ "$status" -eq 1 ]
}

@test "the PowerShell scripts say so when no NSP container is running" {
    unset NSP_TEST_CONTAINER
    run ps1 showSimStatus.ps1
    [ "$status" -eq 1 ]
    [[ $output == *"no NSP container is running"* ]]
}

@test "downloadSim.ps1 points to a local experiment and copies an S3 one through the container" {
    mkdir -p "$data/experiments/2026-12-18-120000_RetNet40_x"
    run ps1 downloadSim.ps1 -data "$data" -uri experiments/2026-12-18-120000_RetNet40_x
    [ "$status" -eq 0 ]
    [[ $output == *"$data/experiments/2026-12-18-120000_RetNet40_x"* ]]
    use_s3
    run ps1 downloadSim.ps1 -data "$data" -uri s3://nsp-test/experiments/2026-12-18-120000_RetNet40_y/
    [ "$status" -eq 0 ]
    grep -q '^exec -w /nsp/data/experiments nsp_genesis downloadSimS3.sh -u s3://nsp-test/experiments/2026-12-18-120000_RetNet40_y/$' "$NSP_TEST_DOCKER_CALLS"
}

@test "runSampleSim.ps1 runs the three sample simulations" {
    mkdir -p "$data/experiments/2026-12-18-120000_RetNet40_Docker-sample-1" \
        "$data/experiments/2026-12-18-120000_RetNet40_Docker-sample-2" \
        "$data/experiments/2026-12-18-120000_RetNet40_Docker-sample-3"
    run ps1 runSampleSim.ps1 -data "$data"
    [ "$status" -eq 0 ]
    [ "$(grep -c '^exec -w /nsp/work nsp_genesis runSim.sh --simulator genesis --modelName RetNet40 ' "$NSP_TEST_DOCKER_CALLS")" -eq 3 ]
    grep -q -- '--modelInput A$' "$NSP_TEST_DOCKER_CALLS"
}

@test "loadModels.ps1 clones nsp-model over HTTPS without a user name" {
    run ps1 loadModels.ps1 -models "$BATS_TEST_TMPDIR/nsp-model"
    [ "$status" -eq 0 ]
    [ "$(cat "$NSP_TEST_GIT_CALLS")" = "clone --recursive https://github.com/KarolChlasta/nsp-model.git $BATS_TEST_TMPDIR/nsp-model" ]
}

@test "pullNspImage.ps1 pulls tag 2 by default" {
    run ps1 pullNspImage.ps1
    [ "$status" -eq 0 ]
    [ "$(cat "$NSP_TEST_DOCKER_CALLS")" = "pull karolchlasta/genesis-sim:2" ]
}
