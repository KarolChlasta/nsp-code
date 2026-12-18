#!/usr/bin/env bats
# Tests for the host scripts in scripts/sh. docker and git are replaced by the
# stubs in tests/stubs/host, which record their calls; the configuration and
# the model and data folders are temporary.

load test_helper

setup() {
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
    sh="$REPO_ROOT/scripts/sh"
    printf 'nsp_storage=local\nnsp_region=eu-west-1\n' > "$NSP_CONFIG"
    cd "$BATS_TEST_TMPDIR"
}

use_s3() {
    printf 'nsp_storage=s3\nnsp_s3_bucket=nsp-test\n' > "$NSP_CONFIG"
}

@test "the scripts stop when config.nsp still holds AWS access keys" {
    printf 'nsp_aws_access_key_id=XXXXXXXXX\nnsp_aws_secret_access_key=YYYYYYYYY\n' >> "$NSP_CONFIG"
    for script in startNspContainer.sh loadModels.sh runSampleSim.sh "downloadSim.sh -u experiments/x" runSimRemotely.sh; do
        run $sh/$script
        [ "$status" -eq 1 ]
        [[ $output == *"sets nsp_aws_access_key_id"* ]]
    done
    [ ! -e "$NSP_TEST_DOCKER_CALLS" ]
    [ ! -e "$NSP_TEST_GIT_CALLS" ]
}

@test "the scripts stop when config.nsp is missing" {
    rm "$NSP_CONFIG"
    run "$sh/startNspContainer.sh" -m "$models" -d "$data"
    [ "$status" -eq 1 ]
    [[ $output == *"Copy config.nsp.example to config.nsp"* ]]
}

@test "config.nsp is read as data, never run" {
    printf 'nsp_storage=local\nnsp_scientist_name=$(touch %s/marker)\n' "$BATS_TEST_TMPDIR" > "$NSP_CONFIG"
    run "$sh/startNspContainer.sh" -m "$models" -d "$data"
    [ "$status" -eq 0 ]
    [ ! -e "$BATS_TEST_TMPDIR/marker" ]
}

@test "startNspContainer runs image tag 2 detached, with the folders mounted and no ports" {
    run "$sh/startNspContainer.sh" -m "$models" -d "$data"
    [ "$status" -eq 0 ]
    [ -d "$data" ]
    [ "$(cat "$NSP_TEST_DOCKER_CALLS")" = "run -d --rm --name nsp_genesis --env-file $NSP_CONFIG -v $data:/nsp/data -v $models:/nsp/models:ro karolchlasta/genesis-sim:2" ]
}

@test "startNspContainer takes a tag and a unique name" {
    run "$sh/startNspContainer.sh" -t local -u -m "$models" -d "$data"
    [ "$status" -eq 0 ]
    grep -q -- '--name nsp_genesis_[0123456789]* ' "$NSP_TEST_DOCKER_CALLS"
    grep -q 'karolchlasta/genesis-sim:local$' "$NSP_TEST_DOCKER_CALLS"
}

@test "startNspContainer refuses a malformed tag" {
    run "$sh/startNspContainer.sh" -t 'x;y' -m "$models" -d "$data"
    [ "$status" -eq 1 ]
    [ ! -e "$NSP_TEST_DOCKER_CALLS" ]
}

@test "startNspContainer needs the models in local mode" {
    run "$sh/startNspContainer.sh" -m "$BATS_TEST_TMPDIR/none" -d "$data"
    [ "$status" -eq 1 ]
    [[ $output == *"loadModels.sh"* ]]
}

@test "startNspContainer in s3 mode shares ~/.aws and passes AWS variables by name only" {
    use_s3
    mkdir -p "$HOME/.aws"
    export AWS_PROFILE=nsp AWS_SECRET_ACCESS_KEY=secret-value
    run "$sh/startNspContainer.sh" -m "$BATS_TEST_TMPDIR/none" -d "$data"
    [ "$status" -eq 0 ]
    grep -q -- "-v $HOME/.aws:/home/nsp/.aws " "$NSP_TEST_DOCKER_CALLS"
    grep -q -- '-e AWS_PROFILE -e AWS_SECRET_ACCESS_KEY ' "$NSP_TEST_DOCKER_CALLS"
    ! grep -q 'secret-value' "$NSP_TEST_DOCKER_CALLS"
    ! grep -q '/nsp/models' "$NSP_TEST_DOCKER_CALLS"
}

@test "stopNspContainer stops the newest NSP container" {
    run "$sh/stopNspContainer.sh"
    [ "$status" -eq 0 ]
    grep -q '^stop nsp_genesis$' "$NSP_TEST_DOCKER_CALLS"
}

@test "the scripts say so when no NSP container is running" {
    unset NSP_TEST_CONTAINER
    run "$sh/showSimStatus.sh"
    [ "$status" -eq 1 ]
    [[ $output == *"no NSP container is running"* ]]
}

@test "runSimLocally passes the queue on standard input and starts the local runner" {
    printf '%s\n' "$GENESIS_LINE" > queue.nsp
    run "$sh/runSimLocally.sh" -f queue.nsp
    [ "$status" -eq 0 ]
    [ "$(cat "$NSP_TEST_DOCKER_STDIN")" = "$GENESIS_LINE" ]
    grep -q '^exec -i -w /nsp/work nsp_genesis tee localSimulationQueue.nsp$' "$NSP_TEST_DOCKER_CALLS"
    grep -q '^exec -w /nsp/work nsp_genesis runSimLocally.sh$' "$NSP_TEST_DOCKER_CALLS"
}

@test "runSimLocally needs an existing queue file" {
    run "$sh/runSimLocally.sh" -f missing.nsp
    [ "$status" -eq 1 ]
    [ ! -e "$NSP_TEST_DOCKER_CALLS" ]
}

@test "runSimRemotely checks and stores the queue through the container in s3 mode" {
    use_s3
    printf '%s\n' "$GENESIS_LINE" > queue.nsp
    run "$sh/runSimRemotely.sh" -f queue.nsp
    [ "$status" -eq 0 ]
    [ "$(cat "$NSP_TEST_DOCKER_STDIN")" = "$GENESIS_LINE" ]
    grep -q '^exec -i nsp_genesis putRemoteQueue.sh$' "$NSP_TEST_DOCKER_CALLS"
}

@test "runSimRemotely and showNspQueue --remote need s3 mode" {
    printf '%s\n' "$GENESIS_LINE" > queue.nsp
    run "$sh/runSimRemotely.sh" -f queue.nsp
    [ "$status" -eq 1 ]
    [[ $output == *"nsp_storage=s3"* ]]
    run "$sh/showNspQueue.sh" --remote
    [ "$status" -eq 1 ]
}

@test "showNspQueue shows the local queue, or the remote one in s3 mode" {
    run "$sh/showNspQueue.sh"
    [ "$status" -eq 0 ]
    grep -q '^exec -w /nsp/work nsp_genesis showQueue.sh$' "$NSP_TEST_DOCKER_CALLS"
    use_s3
    run "$sh/showNspQueue.sh" -r
    [ "$status" -eq 0 ]
    grep -q '^exec nsp_genesis showQueue.sh --remote$' "$NSP_TEST_DOCKER_CALLS"
}

@test "listSim passes the number as one argument and refuses anything else" {
    run "$sh/listSim.sh" -n 5
    [ "$status" -eq 0 ]
    grep -q '^exec nsp_genesis listSim.sh -n 5$' "$NSP_TEST_DOCKER_CALLS"
    run "$sh/listSim.sh" -n '5; rm -rf /'
    [ "$status" -eq 1 ]
    [ "$(wc -l < "$NSP_TEST_DOCKER_CALLS")" -eq 2 ]
}

@test "downloadSim in local mode points to the experiment in the data folder" {
    mkdir -p "$data/experiments/2026-12-18-120000_RetNet40_x"
    run "$sh/downloadSim.sh" -d "$data" -u experiments/2026-12-18-120000_RetNet40_x
    [ "$status" -eq 0 ]
    [[ $output == *"$data/experiments/2026-12-18-120000_RetNet40_x"* ]]
    [ ! -e "$NSP_TEST_DOCKER_CALLS" ]
}

@test "downloadSim in s3 mode copies the experiment into the data folder through the container" {
    use_s3
    run "$sh/downloadSim.sh" -d "$data" -u s3://nsp-test/experiments/2026-12-18-120000_RetNet40_x/
    [ "$status" -eq 0 ]
    grep -q '^exec -w /nsp/data/experiments nsp_genesis downloadSimS3.sh -u s3://nsp-test/experiments/2026-12-18-120000_RetNet40_x/$' "$NSP_TEST_DOCKER_CALLS"
    [[ $output == *"$data/experiments/2026-12-18-120000_RetNet40_x"* ]]
}

@test "downloadSim refuses a name that leaves the experiments folder" {
    run "$sh/downloadSim.sh" -d "$data" -u experiments/..
    [ "$status" -eq 1 ]
}

@test "runSampleSim runs the three sample simulations without a shell in between" {
    mkdir -p "$data/experiments/2026-12-18-120000_RetNet40_Docker-sample-1" \
        "$data/experiments/2026-12-18-120000_RetNet40_Docker-sample-2" \
        "$data/experiments/2026-12-18-120000_RetNet40_Docker-sample-3"
    run "$sh/runSampleSim.sh" -d "$data"
    [ "$status" -eq 0 ]
    [ "$(grep -c '^exec -w /nsp/work nsp_genesis runSim.sh --simulator genesis --modelName RetNet40 ' "$NSP_TEST_DOCKER_CALLS")" -eq 3 ]
    ! grep -q 'bash -c' "$NSP_TEST_DOCKER_CALLS"
    [[ $output == *"$data/experiments/2026-12-18-120000_RetNet40_Docker-sample-3"* ]]
}

@test "loadModels clones nsp-model over HTTPS without a user name" {
    run "$sh/loadModels.sh" -m "$BATS_TEST_TMPDIR/nsp-model"
    [ "$status" -eq 0 ]
    [ "$(cat "$NSP_TEST_GIT_CALLS")" = "clone --recursive https://github.com/KarolChlasta/nsp-model.git $BATS_TEST_TMPDIR/nsp-model" ]
    [ ! -e "$NSP_TEST_DOCKER_CALLS" ]
}

@test "loadModels updates an existing clone and uploads the models in s3 mode" {
    use_s3
    mkdir -p "$BATS_TEST_TMPDIR/nsp-model/.git"
    run "$sh/loadModels.sh" -m "$BATS_TEST_TMPDIR/nsp-model"
    [ "$status" -eq 0 ]
    [ "$(cat "$NSP_TEST_GIT_CALLS")" = "-C $BATS_TEST_TMPDIR/nsp-model pull --ff-only" ]
    grep -q '^exec -w /nsp/models nsp_genesis uploadModelsS3.sh$' "$NSP_TEST_DOCKER_CALLS"
}

@test "loadModels leaves a folder that is not a clone alone" {
    mkdir -p "$BATS_TEST_TMPDIR/nsp-model"
    touch "$BATS_TEST_TMPDIR/nsp-model/keep"
    run "$sh/loadModels.sh" -m "$BATS_TEST_TMPDIR/nsp-model"
    [ "$status" -eq 1 ]
    [ -e "$BATS_TEST_TMPDIR/nsp-model/keep" ]
    [ ! -e "$NSP_TEST_GIT_CALLS" ]
}

@test "pushNspImage needs a tag and refuses prod" {
    run "$sh/pushNspImage.sh"
    [ "$status" -eq 1 ]
    run "$sh/pushNspImage.sh" -t prod
    [ "$status" -eq 1 ]
    [ ! -e "$NSP_TEST_DOCKER_CALLS" ]
    run "$sh/pushNspImage.sh" -t 2-dev
    [ "$status" -eq 0 ]
    [ "$(cat "$NSP_TEST_DOCKER_CALLS")" = "push karolchlasta/genesis-sim:2-dev" ]
}

@test "pullNspImage pulls tag 2 by default" {
    run "$sh/pullNspImage.sh"
    [ "$status" -eq 0 ]
    [ "$(cat "$NSP_TEST_DOCKER_CALLS")" = "pull karolchlasta/genesis-sim:2" ]
}

@test "buildNspImage builds the image from this checkout" {
    run "$sh/buildNspImage.sh"
    [ "$status" -eq 0 ]
    [ "$(cat "$NSP_TEST_DOCKER_CALLS")" = "build -t karolchlasta/genesis-sim:local $REPO_ROOT/nsp-server" ]
}

@test "deleteNSPImages removes the NSP images it finds" {
    export NSP_TEST_IMAGES="aaa bbb"
    run "$sh/deleteNSPImages.sh"
    [ "$status" -eq 0 ]
    grep -q '^rmi aaa bbb$' "$NSP_TEST_DOCKER_CALLS"
}

@test "the scripts refuse unknown options" {
    run "$sh/startNspContainer.sh" --bogus
    [ "$status" -eq 1 ]
    run "$sh/listSim.sh" -n
    [ "$status" -eq 1 ]
}
