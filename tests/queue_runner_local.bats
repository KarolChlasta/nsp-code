#!/usr/bin/env bats
# Tests for nsp-server/src/sh/runSimLocally.sh, the local queue runner.

load test_helper

setup() {
    export NSP_TEST_CALLS="$BATS_TEST_TMPDIR/calls"
    export NSP_QUEUE_PAUSE=0
    export PATH="$BATS_TEST_DIRNAME/stubs:$REPO_ROOT/nsp-server/src/sh:$PATH"
    marker="$BATS_TEST_TMPDIR/marker"
    mkdir -p "$BATS_TEST_TMPDIR/work"
    cd "$BATS_TEST_TMPDIR/work"
}

@test "runs every valid line with its validated arguments, in order" {
    printf '%s\n' "$GENESIS_LINE" "$PGENESIS_LINE" > localSimulationQueue.nsp
    run runSimLocally.sh
    [ "$status" -eq 0 ]
    [ "$(cat "$NSP_TEST_CALLS")" = "$(printf '%s\n' "$GENESIS_ARGS" "$PGENESIS_ARGS")" ]
    [ ! -s localSimulationQueue.nsp ]
    [ "$(wc -l < historyOfExperiments.txt)" -eq 2 ]
}

@test "records a rejected line, never runs it, and goes on with the next one" {
    printf '%s\n' "$BASE_LINE --simDesc \$(touch $marker)" "$GENESIS_LINE" > localSimulationQueue.nsp
    run runSimLocally.sh
    [ "$status" -eq 0 ]
    [ ! -e "$marker" ]
    [ "$(cat "$NSP_TEST_CALLS")" = "$GENESIS_ARGS" ]
    grep -q -- '^line 1: --simDesc may contain only' rejectedExperiments.txt
}

@test "runs the sample queue shipped in nsp-queues, which has Windows line endings" {
    cp "$REPO_ROOT/nsp-queues/localNspQueue.nsp" localSimulationQueue.nsp
    run runSimLocally.sh
    [ "$status" -eq 0 ]
    [ "$(wc -l < "$NSP_TEST_CALLS")" -eq 4 ]
    [ ! -e rejectedExperiments.txt ]
    [ "$(grep -c $'\r' historyOfExperiments.txt)" -eq 0 ]
}

@test "reports an empty queue and runs nothing" {
    run runSimLocally.sh
    [ "$status" -eq 0 ]
    [[ $output == *"The local simulation queue is empty."* ]]
    [ ! -e "$NSP_TEST_CALLS" ]
}
