#!/usr/bin/env bash
# runSampleSim.sh: run the three sample simulations and show where their results are.
source "$(dirname "${BASH_SOURCE[0]}")/nspHost.sh"

usage() {
    echo "Usage: runSampleSim.sh [-c CONTAINER] [-d DATA_DIR]"
    echo "Run the three sample RetNet40 simulations in an NSP container, one after another,"
    echo "and show where their results are (in s3 mode, after copying them from S3)."
    echo " -c, --container CONTAINER: name or id of the container (default: the newest running NSP container)"
    echo " -d, --data DIR: the data folder of the container (default: nsp-data in the repository root)"
    echo " -h, --help: show this help message"
}

container=
data=$NSP_DEFAULT_DATA_DIR
while (( $# > 0 )); do
    case $1 in
        -c | --container) nsp_need_value "$1" $#; container=$2; shift 2 ;;
        -d | --data) nsp_need_value "$1" $#; data=$2; shift 2 ;;
        -h | --help) usage; exit 0 ;;
        *) usage >&2; exit 1 ;;
    esac
done

nsp_config_load
container=$(nsp_container "$container") || exit 1
here=$(dirname "${BASH_SOURCE[0]}")
log=$(mktemp)
trap 'rm -f "$log"' EXIT

n=0
for input in 0 A 1; do
    n=$(( n + 1 ))
    docker exec -w /nsp/work "$container" runSim.sh --simulator genesis --modelName RetNet40 \
        --simSuffix "Docker-sample-$n" --simDesc RetNet40 --simTimeStepInSec 0.00005 --simTime 1 \
        --columnDepth 25 --synapticProbability 0.1 --retX 5 --retY 8 --parallelMode 0 \
        --numNodes 1 --modelInput "$input" | tee "$log"
    experiment=$(tail -n 1 "$log")
    "$here/downloadSim.sh" -c "$container" -d "$data" -u "$experiment" || exit 1
done
