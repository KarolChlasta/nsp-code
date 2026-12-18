#!/usr/bin/env bats
# Tests for nsp-server/src/sh/showQueue.sh and putRemoteQueue.sh, which show the
# queues and store a remote queue for the host scripts. The AWS CLI is replaced
# by tests/stubs/aws, which keeps "S3" in a directory.

load test_helper

setup() {
    export NSP_TEST_S3="$BATS_TEST_TMPDIR/s3"
    export NSP_DATA_DIR="$BATS_TEST_TMPDIR/data"
    export nsp_storage=local
    unset nsp_s3_bucket nsp_s3_prefix
    export PATH="$BATS_TEST_DIRNAME/stubs:$REPO_ROOT/nsp-server/src/sh:$PATH"
    mkdir -p "$BATS_TEST_TMPDIR/work" "$NSP_DATA_DIR"
    cd "$BATS_TEST_TMPDIR/work"
    marker="$BATS_TEST_TMPDIR/marker"
}

@test "showQueue.sh prints the local queue" {
    printf '%s\n' "$GENESIS_LINE" "$PGENESIS_LINE" > localSimulationQueue.nsp
    run showQueue.sh
    [ "$status" -eq 0 ]
    [ "$output" = "$(printf '%s\n%s' "$GENESIS_LINE" "$PGENESIS_LINE")" ]
}

@test "showQueue.sh says when the local queue is empty or missing" {
    run showQueue.sh
    [ "$status" -eq 0 ]
    [ "$output" = "Empty simulation queue." ]
    printf '\n' > localSimulationQueue.nsp
    run showQueue.sh
    [ "$output" = "Empty simulation queue." ]
}

@test "showQueue.sh --remote prints the remote queue from S3" {
    export nsp_storage=s3 nsp_s3_bucket=nsp-test
    mkdir -p "$NSP_TEST_S3/nsp-test/requests"
    printf '%s\n' "$GENESIS_LINE" > "$NSP_TEST_S3/nsp-test/requests/remoteSimulationQueue.nsp"
    run showQueue.sh --remote
    [ "$status" -eq 0 ]
    [ "$output" = "$GENESIS_LINE" ]
}

@test "showQueue.sh --remote says when there is no remote queue" {
    export nsp_storage=s3 nsp_s3_bucket=nsp-test
    run showQueue.sh --remote
    [ "$status" -eq 0 ]
    [ "$output" = "Empty simulation queue." ]
}

@test "showQueue.sh rejects an unknown option" {
    run showQueue.sh --both
    [ "$status" -eq 1 ]
}

@test "putRemoteQueue.sh stores a valid queue in S3 without carriage returns" {
    export nsp_storage=s3 nsp_s3_bucket=nsp-test
    run putRemoteQueue.sh < <(printf '%s\r\n# a comment\r\n\r\n%s\r\n' "$GENESIS_LINE" "$PGENESIS_LINE")
    [ "$status" -eq 0 ]
    [ "${lines[-1]}" = "Queue stored in s3://nsp-test/requests/remoteSimulationQueue.nsp" ]
    [ "$(cat "$NSP_TEST_S3/nsp-test/requests/remoteSimulationQueue.nsp")" = "$(printf '%s\n# a comment\n\n%s' "$GENESIS_LINE" "$PGENESIS_LINE")" ]
}

@test "putRemoteQueue.sh stores nothing when a line is rejected, and names the line" {
    export nsp_storage=s3 nsp_s3_bucket=nsp-test
    run putRemoteQueue.sh < <(printf '%s\n%s\n' "$GENESIS_LINE" "$BASE_LINE --simDesc \$(touch $marker)")
    [ "$status" -eq 1 ]
    [[ $output == *"line 2: --simDesc may contain only"* ]]
    [ ! -e "$NSP_TEST_S3/nsp-test/requests/remoteSimulationQueue.nsp" ]
    [ ! -e "$marker" ]
}

@test "putRemoteQueue.sh refuses a queue with no simulations" {
    export nsp_storage=s3 nsp_s3_bucket=nsp-test
    run putRemoteQueue.sh < <(printf '# nothing\n\n')
    [ "$status" -eq 1 ]
    [[ $output == *"no simulations"* ]]
    [ ! -e "$NSP_TEST_S3/nsp-test/requests/remoteSimulationQueue.nsp" ]
}

@test "putRemoteQueue.sh stores the queue under the data directory in local mode" {
    run putRemoteQueue.sh < <(printf '%s\n' "$GENESIS_LINE")
    [ "$status" -eq 0 ]
    [ "$(cat "$NSP_DATA_DIR/requests/remoteSimulationQueue.nsp")" = "$GENESIS_LINE" ]
}
