#!/usr/bin/env bats
# Tests for the scripts that list and copy models, experiments and queue files:
# downloadModel.sh, listModels.sh, listRequests.sh, listSim.sh,
# downloadSimS3.sh and uploadModelsS3.sh.

load test_helper

E1=2026-12-01-101500_TestNet_5x8_25_0_1_a
E2=2026-12-02-101500_TestNet_5x8_25_0_1_b
E3=2026-12-03-101500_TestNet_1s_c

setup() {
    unset nsp_storage nsp_s3_bucket nsp_s3_prefix nsp_region nsp_aws_profile
    export PATH="$BATS_TEST_DIRNAME/stubs:$REPO_ROOT/nsp-server/src/sh:$PATH"
    export NSP_TEST_S3="$BATS_TEST_TMPDIR/s3"
    export NSP_DATA_DIR="$BATS_TEST_TMPDIR/data"
    export NSP_MODELS_DIR="$REPO_ROOT/tests/fixtures/models"
    mkdir -p "$BATS_TEST_TMPDIR/work"
    cd "$BATS_TEST_TMPDIR/work"
}

# make_experiments ROOT: three experiments, of which E3 has no results yet,
# and the global statistics file, under ROOT/experiments.
make_experiments() {
    local root=$1
    mkdir -p "$root/experiments/$E1/results" "$root/experiments/$E2/results" "$root/experiments/$E3/model"
    echo out > "$root/experiments/$E1/results/TestNet.out"
    echo out > "$root/experiments/$E2/results/TestNet.out"
    echo g > "$root/experiments/$E3/model/TestNet.g"
    echo stats > "$root/experiments/globalStatistics.nsp"
}

@test "listModels.sh lists the model folders" {
    run listModels.sh
    [ "$status" -eq 0 ]
    [ "$output" = TestNet ]
}

@test "downloadModel.sh copies a model and fails for an unknown one" {
    run downloadModel.sh TestNet model
    [ "$status" -eq 0 ]
    [ -f model/TestNet.g ]
    run downloadModel.sh RetNet40 model
    [ "$status" -eq 1 ]
    [[ $output == *"model RetNet40 is not in the model store"* ]]
}

@test "listSim.sh lists the last experiments, oldest first, with their state" {
    make_experiments "$NSP_DATA_DIR"
    run listSim.sh
    [ "$status" -eq 0 ]
    [ "$output" = "$(printf '%s\n' "$E1: finished" "$E2: finished" "$E3: not completed")" ]
    run listSim.sh -n 1
    [ "$output" = "$E3: not completed" ]
    run listSim.sh -n x
    [ "$status" -eq 1 ]
}

@test "listRequests.sh lists the files in requests" {
    mkdir -p "$NSP_DATA_DIR/requests"
    echo q > "$NSP_DATA_DIR/requests/remoteSimulationQueue.nsp"
    run listRequests.sh
    [ "$status" -eq 0 ]
    [ "$output" = remoteSimulationQueue.nsp ]
}

@test "downloadSimS3.sh copies an experiment given by id or by key" {
    make_experiments "$NSP_DATA_DIR"
    run downloadSimS3.sh -u "$E1"
    [ "$status" -eq 0 ]
    [ -f "$E1/results/TestNet.out" ]
    run downloadSimS3.sh -u "experiments/$E2/"
    [ "$status" -eq 0 ]
    [ -f "$E2/results/TestNet.out" ]
}

@test "downloadSimS3.sh refuses anything that is not an experiment id" {
    make_experiments "$NSP_DATA_DIR"
    for bad in .. ../../etc "experiments/$E1/../.." globalStatistics.nsp "$E1 x"; do
        run downloadSimS3.sh -u "$bad"
        [ "$status" -eq 1 ]
    done
    run downloadSimS3.sh -u 2026-12-09-101500_TestNet_5x8_25_0_1_none
    [ "$status" -eq 1 ]
    [[ $output == *"is not in storage"* ]]
}

@test "uploadModelsS3.sh refuses to run in local mode" {
    cd "$NSP_MODELS_DIR"
    run uploadModelsS3.sh
    [ "$status" -eq 1 ]
    [[ $output == *"models are uploaded only in s3 mode"* ]]
}

@test "s3 mode: models are uploaded, listed and copied from the bucket" {
    export nsp_storage=s3 nsp_s3_bucket=nsp-test
    (cd "$NSP_MODELS_DIR" && uploadModelsS3.sh)
    [ -f "$NSP_TEST_S3/nsp-test/models/genesis/TestNet/TestNet.g" ]
    [ ! -e "$NSP_TEST_S3/nsp-test/models/genesis/README.md" ]
    run listModels.sh
    [ "$output" = TestNet ]
    run downloadModel.sh TestNet model
    [ "$status" -eq 0 ]
    [ -f model/functions.g ]
}

@test "s3 mode: experiments are listed and copied, by S3 URI too" {
    export nsp_storage=s3 nsp_s3_bucket=nsp-test nsp_s3_prefix=lab
    make_experiments "$NSP_TEST_S3/nsp-test/lab"
    run listSim.sh -n 2
    [ "$output" = "$(printf '%s\n' "$E2: finished" "$E3: not completed")" ]
    run downloadSimS3.sh -u "s3://nsp-test/lab/experiments/$E1/"
    [ "$status" -eq 0 ]
    [ -f "$E1/results/TestNet.out" ]
    run downloadSimS3.sh -u "s3://other-bucket/experiments/$E2"
    [ "$status" -eq 1 ]
    [[ $output == *"is not in the configured storage"* ]]
}

@test "listSim.sh and downloadSimS3.sh stop when an option has no value" {
    run timeout 10 listSim.sh -n
    [ "$status" -eq 1 ]
    [[ $output == *"-n needs a positive number"* ]]
    run timeout 10 downloadSimS3.sh -u
    [ "$status" -eq 1 ]
    [[ $output == *"-u needs an experiment"* ]]
}
