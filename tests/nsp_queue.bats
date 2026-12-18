#!/usr/bin/env bats
# Tests for nsp-server/src/sh/nspQueue.sh, the queue line parser.

load test_helper

setup() {
    # shellcheck source=../nsp-server/src/sh/nspQueue.sh
    source "$REPO_ROOT/nsp-server/src/sh/nspQueue.sh"
    marker="$BATS_TEST_TMPDIR/marker"
}

# parse LINE: run the parser and keep its return code in rc.
parse() {
    rc=0
    nsp_queue_parse_line "$1" || rc=$?
}

# rejected_with TEXT: the last parse rejected the line with an error containing TEXT.
rejected_with() {
    if [[ $rc -ne 1 ]]; then
        echo "return code $rc, expected 1; error: $NSP_QUEUE_ERROR"
        return 1
    fi
    if [[ $NSP_QUEUE_ERROR != *"$1"* ]]; then
        echo "error was: $NSP_QUEUE_ERROR"
        return 1
    fi
    [ "${#NSP_QUEUE_ARGS[@]}" -eq 0 ]
}

@test "accepts the GENESIS sample line and keeps the option order" {
    parse "$GENESIS_LINE"
    [ "$rc" -eq 0 ]
    [ "${NSP_QUEUE_ARGS[*]}" = "$GENESIS_ARGS" ]
}

@test "accepts the PGENESIS sample line, which omits the retina options" {
    parse "$PGENESIS_LINE"
    [ "$rc" -eq 0 ]
    [ "${NSP_QUEUE_ARGS[*]}" = "$PGENESIS_ARGS" ]
}

@test "accepts a Windows line ending and a missing semicolon" {
    parse "${GENESIS_LINE%;}"$'\r'
    [ "$rc" -eq 0 ]
    [ "${NSP_QUEUE_ARGS[*]}" = "$GENESIS_ARGS" ]
}

@test "skips empty lines, blank lines and comments" {
    parse ""
    [ "$rc" -eq 2 ]
    parse $'   \t'
    [ "$rc" -eq 2 ]
    parse $'\r'
    [ "$rc" -eq 2 ]
    parse "# RetNet40, first series"
    [ "$rc" -eq 2 ]
}

@test "rejects a line that does not start with runSim.sh" {
    parse "rm -rf /"
    rejected_with "a queue line must start with runSim.sh"
    parse "/usr/local/nsp-server/src/sh/runSim.sh --simulator genesis --modelName RetNet40"
    rejected_with "a queue line must start with runSim.sh"
}

@test "rejects a second command chained with a semicolon, without running it" {
    parse "$BASE_LINE; touch $marker"
    rejected_with "--modelName may contain only"
    [ ! -e "$marker" ]
}

@test "rejects command substitution, without running it" {
    parse "$BASE_LINE --simDesc \$(touch $marker)"
    rejected_with "--simDesc may contain only"
    [ ! -e "$marker" ]
}

@test "rejects backticks, without running them" {
    parse "$BASE_LINE --simDesc \`touch $marker\`"
    rejected_with "--simDesc may contain only"
    [ ! -e "$marker" ]
}

@test "rejects a path in simSuffix" {
    parse "$BASE_LINE --simSuffix ../../etc"
    rejected_with "--simSuffix may contain only"
}

@test "rejects a glob and does not expand it" {
    parse "$BASE_LINE --simDesc *"
    rejected_with "--simDesc may contain only"
}

@test "rejects letters outside ASCII" {
    parse "$BASE_LINE --simDesc zażółć"
    rejected_with "--simDesc may contain only"
}

@test "accepts a 64-character simDesc and rejects a 65-character one" {
    parse "$BASE_LINE --simDesc $(printf 'a%.0s' {1..64})"
    [ "$rc" -eq 0 ]
    parse "$BASE_LINE --simDesc $(printf 'a%.0s' {1..65})"
    rejected_with "--simDesc may contain only"
}

@test "rejects an unknown option" {
    parse "$BASE_LINE --evil 1"
    rejected_with "unknown option --evil"
}

@test "rejects an option given twice" {
    parse "$BASE_LINE --simulator pgenesis"
    rejected_with "option --simulator is given more than once"
}

@test "rejects an option without a value" {
    parse "$BASE_LINE --modelInput"
    rejected_with "option --modelInput has no value"
}

@test "rejects a value where an option is expected" {
    parse "runSim.sh genesis"
    rejected_with "expected an option, found 'genesis'"
}

@test "requires --simulator and --modelName" {
    parse "runSim.sh --simulator genesis"
    rejected_with "required option --modelName is missing"
    parse "runSim.sh --modelName RetNet40"
    rejected_with "required option --simulator is missing"
}

@test "accepts only genesis and pgenesis as the simulator" {
    parse "runSim.sh --simulator nest --modelName RetNet40"
    rejected_with "--simulator must be genesis or pgenesis"
}

@test "checks the model against NSP_KNOWN_MODELS when it is set" {
    NSP_KNOWN_MODELS="RetNet40 2neurons"
    parse "runSim.sh --simulator genesis --modelName RetNet784"
    rejected_with "--modelName RetNet784 is not in the model store"
    parse "$BASE_LINE"
    [ "$rc" -eq 0 ]
}

@test "accepts positive decimal numbers, including an exponent" {
    parse "$BASE_LINE --simTimeStepInSec 5e-05 --simTime 1.5 --synapticProbability .25"
    [ "$rc" -eq 0 ]
}

@test "rejects zero, negative and malformed numbers" {
    parse "$BASE_LINE --simTimeStepInSec 0"
    rejected_with "--simTimeStepInSec must be a positive decimal number"
    parse "$BASE_LINE --simTime -1"
    rejected_with "--simTime must be a positive decimal number"
    parse "$BASE_LINE --simTime 1,5"
    rejected_with "--simTime must be a positive decimal number"
}

@test "accepts a synaptic probability of 1 and rejects more" {
    parse "$BASE_LINE --synapticProbability 1"
    [ "$rc" -eq 0 ]
    parse "$BASE_LINE --synapticProbability 1.5"
    rejected_with "--synapticProbability must be at most 1"
}

@test "checks the integer options and their upper bounds" {
    parse "$BASE_LINE --columnDepth 300 --retX 28 --retY 28 --numNodes 3"
    [ "$rc" -eq 0 ]
    parse "$BASE_LINE --columnDepth 0"
    rejected_with "--columnDepth must be a positive integer"
    parse "$BASE_LINE --columnDepth 07"
    rejected_with "--columnDepth must be a positive integer"
    parse "$BASE_LINE --columnDepth 7--synapticProbability"
    rejected_with "--columnDepth must be a positive integer"
    parse "$BASE_LINE --columnDepth 1001"
    rejected_with "--columnDepth must be at most 1000"
    parse "$BASE_LINE --retY 1025"
    rejected_with "--retY must be at most 1024"
    parse "$BASE_LINE --numNodes 257"
    rejected_with "--numNodes must be at most 256"
}

@test "accepts only 0 and 1 as the parallel mode" {
    parse "$BASE_LINE --parallelMode 2"
    rejected_with "--parallelMode must be 0 or 1"
}

@test "accepts pattern names as the model input" {
    parse "$BASE_LINE --modelInput A"
    [ "$rc" -eq 0 ]
    parse "$BASE_LINE --modelInput A;B"
    rejected_with "--modelInput may contain only"
}

@test "keeps the value of each option given, by name" {
    parse "$GENESIS_LINE"
    [ "$rc" -eq 0 ]
    [ "${#NSP_QUEUE_VALUES[@]}" -eq 13 ]
    [ "${NSP_QUEUE_VALUES[modelName]}" = RetNet40 ]
    [ "${NSP_QUEUE_VALUES[simTimeStepInSec]}" = 0.00005 ]
    [ "${NSP_QUEUE_VALUES[modelInput]}" = 0 ]
    parse "$PGENESIS_LINE"
    [ "${#NSP_QUEUE_VALUES[@]}" -eq 8 ]
    [ -z "${NSP_QUEUE_VALUES[retX]+set}" ]
}

@test "validates runSim.sh arguments given as an array by the same rules" {
    nsp_queue_parse_args --simulator genesis --modelName RetNet40 --simDesc first-run
    [ "${NSP_QUEUE_VALUES[simDesc]}" = first-run ]
    [ "${NSP_QUEUE_ARGS[*]}" = "--simulator genesis --modelName RetNet40 --simDesc first-run" ]
    rc=0
    nsp_queue_parse_args --simulator genesis --modelName RetNet40 --simDesc "two words" || rc=$?
    rejected_with "--simDesc may contain only"
    [ "${#NSP_QUEUE_VALUES[@]}" -eq 0 ]
    rc=0
    nsp_queue_parse_args --simulator genesis || rc=$?
    rejected_with "required option --modelName is missing"
}
