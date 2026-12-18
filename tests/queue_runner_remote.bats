#!/usr/bin/env bats
# Tests for nsp-server/src/sh/runSimManagerS3Next.sh, the remote queue runner.
# The AWS CLI is replaced by tests/stubs/aws, which keeps "S3" in a directory.
# The tests use s3 mode with the bucket nsp-test, except where they say otherwise.

load test_helper

setup() {
    export NSP_TEST_CALLS="$BATS_TEST_TMPDIR/calls"
    export NSP_TEST_S3="$BATS_TEST_TMPDIR/s3"
    export NSP_TEST_AWS_CALLS="$BATS_TEST_TMPDIR/aws-calls"
    export NSP_DATA_DIR="$BATS_TEST_TMPDIR/data"
    export nsp_storage=s3 nsp_s3_bucket=nsp-test
    unset nsp_s3_prefix
    export PATH="$BATS_TEST_DIRNAME/stubs:$REPO_ROOT/nsp-server/src/sh:$PATH"
    requests="$NSP_TEST_S3/nsp-test/requests"
    mkdir -p "$requests" "$BATS_TEST_TMPDIR/work"
    cd "$BATS_TEST_TMPDIR/work"
    marker="$BATS_TEST_TMPDIR/marker"
}

@test "runs the first line, leaves the rest in S3 and records it in the history" {
    printf '%s\n' "$GENESIS_LINE" "$PGENESIS_LINE" > "$requests/remoteSimulationQueue.nsp"
    run runSimManagerS3Next.sh
    [ "$status" -eq 0 ]
    [ "$(cat "$NSP_TEST_CALLS")" = "$GENESIS_ARGS" ]
    [ "$(cat "$requests/remoteSimulationQueue.nsp")" = "$PGENESIS_LINE" ]
    [ "$(cat "$requests/remoteSimulationQueueHistory.nsp")" = "$HOSTNAME $GENESIS_LINE" ]
}

@test "records a rejected line in S3 and never runs it" {
    printf '%s\n' "$BASE_LINE --simDesc \$(touch $marker)" "$GENESIS_LINE" > "$requests/remoteSimulationQueue.nsp"
    run runSimManagerS3Next.sh
    [ "$status" -eq 0 ]
    [ ! -e "$marker" ]
    [ ! -e "$NSP_TEST_CALLS" ]
    grep -q -- '--simDesc may contain only' "$requests/remoteSimulationQueueRejected.nsp"
    [ "$(cat "$requests/remoteSimulationQueue.nsp")" = "$GENESIS_LINE" ]
}

@test "does nothing when the remote queue does not exist" {
    run runSimManagerS3Next.sh
    [ "$status" -eq 0 ]
    [[ $output == *"has an empty remote simulation queue"* ]]
    [ ! -e "$NSP_TEST_CALLS" ]
}

@test "uses the requests folder in the data directory in local mode" {
    export nsp_storage=local
    mkdir -p "$NSP_DATA_DIR/requests"
    printf '%s\n' "$GENESIS_LINE" "$PGENESIS_LINE" > "$NSP_DATA_DIR/requests/remoteSimulationQueue.nsp"
    run runSimManagerS3Next.sh
    [ "$status" -eq 0 ]
    [ "$(cat "$NSP_TEST_CALLS")" = "$GENESIS_ARGS" ]
    [ "$(cat "$NSP_DATA_DIR/requests/remoteSimulationQueue.nsp")" = "$PGENESIS_LINE" ]
    [ ! -e "$NSP_TEST_AWS_CALLS" ]
}

@test "stops when the storage settings are invalid" {
    unset nsp_s3_bucket
    printf '%s\n' "$GENESIS_LINE" > "$requests/remoteSimulationQueue.nsp"
    run runSimManagerS3Next.sh
    [ "$status" -eq 1 ]
    [[ $output == *"nsp_s3_bucket must be set when nsp_storage is s3"* ]]
    [ ! -e "$NSP_TEST_CALLS" ]
}
