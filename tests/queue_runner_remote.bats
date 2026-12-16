#!/usr/bin/env bats
# Tests for nsp-server/src/sh/runSimManagerS3Next.sh, the remote queue runner.
# The AWS CLI is replaced by tests/stubs/aws, which keeps "S3" in a directory.

load test_helper

setup() {
    export NSP_TEST_CALLS="$BATS_TEST_TMPDIR/calls"
    export NSP_TEST_S3="$BATS_TEST_TMPDIR/s3"
    export PATH="$BATS_TEST_DIRNAME/stubs:$REPO_ROOT/nsp-server/src/sh:$PATH"
    requests="$NSP_TEST_S3/nsp-project/requests"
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
