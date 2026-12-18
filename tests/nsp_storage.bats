#!/usr/bin/env bats
# Tests for nsp-server/src/sh/nspStorage.sh, the storage layer. Local mode uses
# temporary directories; s3 mode uses tests/stubs/aws, which keeps "S3" in a
# directory and records its calls.

load test_helper

setup() {
    # shellcheck source=../nsp-server/src/sh/nspStorage.sh
    source "$REPO_ROOT/nsp-server/src/sh/nspStorage.sh"
    unset nsp_storage nsp_s3_bucket nsp_s3_prefix nsp_region nsp_aws_profile
    unset AWS_REGION AWS_DEFAULT_REGION AWS_PROFILE
    export PATH="$BATS_TEST_DIRNAME/stubs:$PATH"
    export NSP_TEST_S3="$BATS_TEST_TMPDIR/s3"
    export NSP_TEST_AWS_CALLS="$BATS_TEST_TMPDIR/aws-calls"
    export NSP_DATA_DIR="$BATS_TEST_TMPDIR/data"
    export NSP_MODELS_DIR="$REPO_ROOT/tests/fixtures/models"
    mkdir -p "$BATS_TEST_TMPDIR/work"
    cd "$BATS_TEST_TMPDIR/work"
    echo "sample" > sample.txt
}

# init: run nsp_storage_init and keep its return code in rc.
init() {
    rc=0
    nsp_storage_init || rc=$?
}

# use_s3 BUCKET [PREFIX]: switch to s3 mode.
use_s3() {
    nsp_storage=s3
    nsp_s3_bucket=$1
    nsp_s3_prefix=${2:-}
    nsp_storage_init
}

@test "uses local storage under NSP_DATA_DIR by default" {
    init
    [ "$rc" -eq 0 ]
    [ "$NSP_STORAGE_MODE" = local ]
    [ "$(nsp_storage_location experiments/E1)" = "$NSP_DATA_DIR/experiments/E1" ]
}

@test "rejects an unknown storage mode" {
    nsp_storage=ftp
    init
    [ "$rc" -eq 1 ]
    [ "$NSP_STORAGE_ERROR" = "nsp_storage must be local or s3, not 'ftp'" ]
}

@test "requires a valid bucket name in s3 mode" {
    nsp_storage=s3
    init
    [ "$rc" -eq 1 ]
    [ "$NSP_STORAGE_ERROR" = "nsp_s3_bucket must be set when nsp_storage is s3" ]
    for bucket in Nsp_Bucket ab a..b -nsp nsp- "nsp bucket"; do
        nsp_s3_bucket=$bucket
        init
        [ "$rc" -eq 1 ]
        [[ $NSP_STORAGE_ERROR == "nsp_s3_bucket '$bucket' is not a valid bucket name" ]]
    done
    nsp_s3_bucket=my-nsp.bucket-1
    init
    [ "$rc" -eq 0 ]
    [ "$(nsp_storage_location experiments/E1)" = "s3://my-nsp.bucket-1/experiments/E1" ]
}

@test "places keys under the prefix and drops one trailing slash" {
    use_s3 my-nsp-bucket lab/nsp/
    [ "$(nsp_storage_location experiments/E1)" = "s3://my-nsp-bucket/lab/nsp/experiments/E1" ]
    for prefix in ../lab /lab lab//nsp "lab nsp"; do
        nsp_s3_prefix=$prefix
        init
        [ "$rc" -eq 1 ]
        [[ $NSP_STORAGE_ERROR == "nsp_s3_prefix '$prefix' may contain only"* ]]
    done
}

@test "exports the region and profile only where the AWS variables are not set" {
    nsp_region=eu-central-1
    nsp_aws_profile=nsp-user
    use_s3 my-nsp-bucket
    [ "$AWS_DEFAULT_REGION" = eu-central-1 ]
    [ "$AWS_PROFILE" = nsp-user ]
    unset AWS_DEFAULT_REGION
    export AWS_REGION=us-east-1 AWS_PROFILE=other
    use_s3 my-nsp-bucket
    [ -z "${AWS_DEFAULT_REGION:-}" ]
    [ "$AWS_PROFILE" = other ]
}

@test "rejects keys that would leave the storage root" {
    init
    for key in ../etc/passwd experiments/../../etc /etc experiments/ "a b" ""; do
        rc=0
        nsp_storage_location "$key" || rc=$?
        [ "$rc" -eq 1 ]
        [ "$NSP_STORAGE_ERROR" = "'$key' is not a valid storage key" ]
        rc=0
        nsp_storage_put sample.txt "$key" || rc=$?
        [ "$rc" -eq 1 ]
    done
    [ ! -e "$BATS_TEST_TMPDIR/etc" ]
}

@test "local: puts, gets and lists objects without calling the AWS CLI" {
    init
    nsp_storage_put sample.txt experiments/E1/results/E1.out
    nsp_storage_put sample.txt experiments/globalStatistics.nsp
    [ "$(cat "$NSP_DATA_DIR/experiments/E1/results/E1.out")" = sample ]
    [ "$(nsp_storage_list experiments)" = "$(printf '%s\n' E1 globalStatistics.nsp)" ]
    [ "$(nsp_storage_list_folders experiments)" = E1 ]
    [ -z "$(nsp_storage_list requests)" ]
    nsp_storage_get experiments/E1/results/E1.out copy.txt
    [ "$(cat copy.txt)" = sample ]
    run nsp_storage_get experiments/E2/results/E2.out copy.txt
    [ "$status" -eq 1 ]
    [ ! -e "$NSP_TEST_AWS_CALLS" ]
}

@test "local: copies a folder and reports a missing one" {
    init
    nsp_storage_put sample.txt experiments/E1/results/E1.out
    nsp_storage_put sample.txt experiments/E1/model/TestNet.g
    nsp_storage_get_folder experiments/E1 E1
    [ -f E1/results/E1.out ]
    [ -f E1/model/TestNet.g ]
    run nsp_storage_get_folder experiments/E2 E2
    [ "$status" -eq 1 ]
}

@test "local: lists and copies the models in NSP_MODELS_DIR" {
    init
    [ "$(nsp_model_list)" = TestNet ]
    nsp_model_get TestNet model
    [ -f model/TestNet.g ]
    [ -f model/functions.g ]
    rc=0
    nsp_model_get RetNet40 model || rc=$?
    [ "$rc" -eq 1 ]
    [[ $NSP_STORAGE_ERROR == "model RetNet40 is not in the model store"* ]]
    rc=0
    nsp_model_get ../TestNet model || rc=$?
    [ "$rc" -eq 1 ]
    rc=0
    nsp_model_put_all "$NSP_MODELS_DIR" || rc=$?
    [ "$rc" -eq 1 ]
    [[ $NSP_STORAGE_ERROR == "models are uploaded only in s3 mode"* ]]
}

@test "s3: keeps objects under the bucket and prefix" {
    use_s3 nsp-test lab
    nsp_storage_put sample.txt requests/remoteSimulationQueue.nsp
    [ "$(cat "$NSP_TEST_S3/nsp-test/lab/requests/remoteSimulationQueue.nsp")" = sample ]
    [ "$(nsp_storage_list requests)" = remoteSimulationQueue.nsp ]
    [ -z "$(nsp_storage_list_folders experiments)" ]
    nsp_storage_get requests/remoteSimulationQueue.nsp copy.txt
    [ "$(cat copy.txt)" = sample ]
    run nsp_storage_get requests/missing.nsp copy.txt
    [ "$status" -eq 1 ]
}

@test "s3: uploads, lists and copies models and folders" {
    use_s3 nsp-test
    nsp_model_put_all "$NSP_MODELS_DIR"
    [ -f "$NSP_TEST_S3/nsp-test/models/genesis/TestNet/TestNet.g" ]
    [ ! -e "$NSP_TEST_S3/nsp-test/models/genesis/README.md" ]
    [ "$(nsp_model_list)" = TestNet ]
    nsp_model_get TestNet model
    [ -f model/TestNet.g ]
    [ -f model/functions.g ]
    nsp_storage_put sample.txt experiments/E1/results/E1.out
    nsp_storage_get_folder experiments/E1 E1
    [ -f E1/results/E1.out ]
    run nsp_storage_get_folder experiments/E2 E2
    [ "$status" -eq 1 ]
}

@test "s3: uses only aws s3 cp and aws s3 ls" {
    use_s3 nsp-test
    nsp_storage_put sample.txt requests/q.nsp
    nsp_storage_list requests > /dev/null
    nsp_storage_get requests/q.nsp copy.txt
    [ -s "$NSP_TEST_AWS_CALLS" ]
    run grep -v -E '^s3 (cp|ls) ' "$NSP_TEST_AWS_CALLS"
    [ "$status" -eq 1 ]
}
