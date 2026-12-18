#!/usr/bin/env bats
# Tests for nsp-server/src/sh/runSim.sh with the simulators replaced by the
# stubs in tests/stubs and the model TestNet from tests/fixtures/models.

load test_helper

setup() {
    unset nsp_storage nsp_s3_bucket nsp_s3_prefix nsp_region nsp_aws_profile
    export PATH="$BATS_TEST_DIRNAME/stubs:$PATH"
    export NSP_TEST_CALLS="$BATS_TEST_TMPDIR/calls"
    export NSP_TEST_S3="$BATS_TEST_TMPDIR/s3"
    export NSP_DATA_DIR="$BATS_TEST_TMPDIR/data"
    export NSP_MODELS_DIR="$REPO_ROOT/tests/fixtures/models"
    export NSP_WORK_DIR="$BATS_TEST_TMPDIR/work"
    export NSP_RESULTS_WAIT=0
    runSim="$REPO_ROOT/nsp-server/src/sh/runSim.sh"
    marker="$BATS_TEST_TMPDIR/marker"
    cd "$BATS_TEST_TMPDIR"
}

# experiment_dir: the local folder of the only experiment.
experiment_dir() {
    local dirs=("$NSP_DATA_DIR"/experiments/*/)
    [ "${#dirs[@]}" -eq 1 ]
    printf '%s\n' "${dirs[0]%/}"
}

@test "runs nxgenesis and stores the model, results and statistics locally" {
    run "$runSim" --simulator genesis --modelName TestNet --simSuffix t1 --simDesc test-run \
        --simTimeStepInSec 0.0001 --simTime 2 --columnDepth 3 --synapticProbability 0.2 \
        --retX 4 --retY 6 --parallelMode 0 --numNodes 1 --modelInput A
    [ "$status" -eq 0 ]
    dir=$(experiment_dir)
    id=${dir##*/}
    [[ $id =~ ^[0123456789]{4}-[0123456789]{2}-[0123456789]{2}-[0123456789]{6}_TestNet_4x6_3_A_2_t1$ ]]
    [ "${lines[-1]}" = "experiments/$id" ]
    [ "$(cat "$NSP_TEST_CALLS")" = "nxgenesis -batch -notty TestNet.g" ]
    [ -f "$dir/model/TestNet.g" ]
    [ -f "$dir/model/TestNet.g.org" ]
    [ -f "$dir/model/functions.g" ]
    [ -f "$dir/results/TestNet.out" ]
    [ -f "$dir/results/TestNet.err" ]
    [ -f "$dir/results/TestNet-0-column.dat" ]
    [ -f "$dir/results/simulationInfo.out" ]
    grep -q '^13. modelInput = A (12)$' "$dir/results/simulationInfo.out"
    stats=$(cat "$NSP_DATA_DIR/experiments/globalStatistics.nsp")
    [ "$stats" = " $id t1 test-run 0.0001 2 3 0.2 4 6 0 1 A  0.5  -0.065  1.0  -0.064" ]
}

@test "puts every NSP variable into the main model file only" {
    run "$runSim" --simulator genesis --modelName TestNet --simSuffix t2 --simDesc test-run \
        --simTimeStepInSec 0.0001 --simTime 2 --columnDepth 3 --synapticProbability 0.2 \
        --retX 4 --retY 6 --parallelMode 0 --numNodes 1 --modelInput P
    [ "$status" -eq 0 ]
    model="$(experiment_dir)/model"
    expected=$(cat << 'END'
// TestNet: every NSP variable appears once, and one name that is not an NSP variable.
str modelName = "TestNet"
str simSuffix = "t2"
str simDesc = "test-run"
float simTimeStepInSec = 0.0001
float simulationTimeStepInSec = 0.0001
float simTime = 2
float simulationTime = 2
int columnDepth = 3
float synapticProbability = 0.2
int retX = 4
int retY = 6
int parallelMode = 0
int numNodes = 1
int modelInput = 10
str other = "$notAnNspVariable$"
END
)
    [ "$(cat "$model/TestNet.g")" = "$expected" ]
    cmp "$model/TestNet.g.org" "$NSP_MODELS_DIR/TestNet/TestNet.g"
    cmp "$model/functions.g" "$NSP_MODELS_DIR/TestNet/functions.g"
}

@test "uses the defaults of NSP 1.0 for options not given" {
    run "$runSim" --simulator genesis --modelName TestNet
    [ "$status" -eq 0 ]
    dir=$(experiment_dir)
    [[ ${dir##*/} == *_TestNet_5x8_25_0_1_00 ]]
    grep -q '^float simTimeStepInSec = 0.00005$' "$dir/model/TestNet.g"
    grep -q '^float synapticProbability = 0.1$' "$dir/model/TestNet.g"
    grep -q '^str simDesc = "not-set"$' "$dir/model/TestNet.g"
}

@test "runs pgenesis with the number of nodes for the pgenesis simulator" {
    run "$runSim" --simulator pgenesis --modelName TestNet --simSuffix t3 --simTime 1 --numNodes 3
    [ "$status" -eq 0 ]
    [ "$(cat "$NSP_TEST_CALLS")" = "pgenesis -nodes 3 -nox -batch -notty TestNet.g" ]
    [[ $(experiment_dir) == *_TestNet_1s_t3 ]]
}

@test "returns the exit status of the simulator and still stores the results" {
    export NSP_TEST_SIM_STATUS=3
    run "$runSim" --simulator genesis --modelName TestNet
    [ "$status" -eq 3 ]
    [ -f "$(experiment_dir)/results/TestNet.err" ]
}

@test "rejects invalid arguments before anything runs" {
    run "$runSim" --simulator genesis --modelName TestNet --simDesc "\$(touch $marker)"
    [ "$status" -eq 1 ]
    [[ $output == *"--simDesc may contain only"* ]]
    [ ! -e "$marker" ]
    [ ! -e "$NSP_TEST_CALLS" ]
    [ ! -e "$NSP_DATA_DIR" ]
}

@test "stops when the model is not in the model store" {
    run "$runSim" --simulator genesis --modelName RetNet40
    [ "$status" -eq 1 ]
    [[ $output == *"model RetNet40 is not in the model store"* ]]
    [ ! -e "$NSP_TEST_CALLS" ]
}

@test "stores everything in the configured bucket and prints the S3 URI in s3 mode" {
    export nsp_storage=s3 nsp_s3_bucket=nsp-test nsp_s3_prefix=lab
    mkdir -p "$NSP_TEST_S3/nsp-test/lab/models/genesis"
    cp -R "$NSP_MODELS_DIR/TestNet" "$NSP_TEST_S3/nsp-test/lab/models/genesis/"
    run "$runSim" --simulator genesis --modelName TestNet --simSuffix t4
    [ "$status" -eq 0 ]
    uri=${lines[-1]}
    [[ $uri == s3://nsp-test/lab/experiments/*_TestNet_5x8_25_0_1_t4 ]]
    dir="$NSP_TEST_S3/${uri#s3://}"
    [ -f "$dir/model/TestNet.g" ]
    [ -f "$dir/results/TestNet.out" ]
    [ -s "$NSP_TEST_S3/nsp-test/lab/experiments/globalStatistics.nsp" ]
    [ ! -e "$NSP_DATA_DIR" ]
}

@test "refuses a work directory that is relative or has . or .. parts" {
    for dir in relative/work "$BATS_TEST_TMPDIR/work/.." "$BATS_TEST_TMPDIR/./work" "$BATS_TEST_TMPDIR/work/."; do
        export NSP_WORK_DIR=$dir
        run "$runSim" --simulator genesis --modelName TestNet
        [ "$status" -eq 1 ]
        [[ $output == *"NSP_WORK_DIR must be an absolute path"* ]]
    done
    [ ! -e "$NSP_TEST_CALLS" ]
    [ ! -e "$NSP_DATA_DIR" ]
}

@test "finds the simulators in the GENESIS installation named by NSP_GENESIS_DIR" {
    mkdir -p "$BATS_TEST_TMPDIR/bin" "$BATS_TEST_TMPDIR/genesis/genesis"
    cp "$BATS_TEST_DIRNAME/stubs/showSystemInfo.sh" "$BATS_TEST_TMPDIR/bin/"
    cp "$BATS_TEST_DIRNAME/stubs/nxgenesis" "$BATS_TEST_TMPDIR/genesis/genesis/"
    export PATH="$BATS_TEST_TMPDIR/bin:${PATH#"$BATS_TEST_DIRNAME/stubs:"}"
    export NSP_GENESIS_DIR="$BATS_TEST_TMPDIR/genesis"
    run "$runSim" --simulator genesis --modelName TestNet
    [ "$status" -eq 0 ]
    [ "$(cat "$NSP_TEST_CALLS")" = "nxgenesis -batch -notty TestNet.g" ]
}
