#!/usr/bin/env bash
# Smoke test of the NSP image, in local mode: a short RetNet40 run with GENESIS
# and a short 2neurons run with PGENESIS on three processes (the number the
# model sets), with the models of nsp-model at a pinned commit. Needs Docker
# and git.
#
# Usage: tests/smoke/run.sh [IMAGE]    (default karolchlasta/genesis-sim:2-dev)
set -euo pipefail

image=${1:-karolchlasta/genesis-sim:2-dev}
model_repo=https://github.com/KarolChlasta/nsp-model.git
model_commit=b4ae07316ba8040b6a1664b3ba8bab119d749020

work=$(mktemp -d)
cleanup() {
    # The container writes as uid 1000, which may not be the caller's uid: open
    # up what it wrote so that the caller can remove it.
    if [[ -d $work/data ]]; then
        docker run --rm -v "$work/data:/nsp/data" --entrypoint chmod "$image" \
            -R a+rwX /nsp/data > /dev/null 2>&1 || true
    fi
    rm -rf "$work"
}
trap cleanup EXIT
git clone -q "$model_repo" "$work/models"
git -C "$work/models" checkout -q "$model_commit"
mkdir -m 777 "$work/data"

failures=0
fail() {
    echo "FAIL: $*"
    failures=$((failures + 1))
}

# run_sim NAME ARGS...: run one simulation and check what it leaves in storage.
run_sim() {
    local name=$1 out experiment dir
    shift
    echo "== $name"
    if ! out=$(docker run --rm -e NSP_RESULTS_WAIT=0 \
        -v "$work/models:/nsp/models:ro" -v "$work/data:/nsp/data" \
        --entrypoint runSim.sh "$image" "$@" 2>&1); then
        printf '%s\n' "$out" | tail -n 20
        fail "$name: runSim.sh failed"
        return
    fi
    experiment=$(printf '%s\n' "$out" | tail -n 1)
    dir="$work/data/$experiment"
    if [[ $experiment != experiments/* || ! -d $dir/results ]]; then
        fail "$name: no experiment folder, last line '$experiment'"
        return
    fi
    ls "$dir/results"
    compgen -G "$dir/results/*.out" > /dev/null || fail "$name: no .out file"
    if grep -h -- '\*\* Error' "$dir"/results/*.out "$dir"/results/*.err 2> /dev/null; then
        fail "$name: the simulator reported an error"
    fi
    grep -q "time = " "$dir"/results/*.out || fail "$name: the simulation did not run to its end"
    grep -q 'Simulation finished with exit status 0' <<< "$out" \
        || fail "$name: the simulator did not exit with status 0"
    if grep -h -e 'not found' -e 'exiting improperly' "$dir"/results/*.err 2> /dev/null; then
        fail "$name: unexpected messages from the simulator"
    fi
}

run_sim RetNet40 --simulator genesis --modelName RetNet40 --simSuffix smoke-genesis \
    --simDesc smoke --simTime 0.05 --columnDepth 3 --parallelMode 0 --modelInput A
compgen -G "$work/data/experiments/*smoke-genesis/results/*.dat" > /dev/null \
    || fail "RetNet40: no .dat file"

run_sim 2neurons --simulator pgenesis --modelName 2neurons --simSuffix smoke-pgenesis \
    --simDesc smoke --simTime 0.05 --parallelMode 1 --numNodes 3
pout=$(ls "$work"/data/experiments/*smoke-pgenesis/results/2neurons.out 2> /dev/null || true)
if [[ -z $pout ]] || ! grep -q 'totalnodes = 3' "$pout" || grep -q 'PEs are running' "$pout"; then
    fail "2neurons: PGENESIS did not run on three processes"
fi

[[ -s $work/data/experiments/globalStatistics.nsp ]] || fail "no global statistics"

if (( failures > 0 )); then
    echo "$failures check(s) failed"
    exit 1
fi
echo "Smoke test passed with $image."
