#!/usr/bin/env bash
# runSimLocally.sh: run a queue file of simulations in an NSP container.
source "$(dirname "${BASH_SOURCE[0]}")/nspHost.sh"

usage() {
    echo "Usage: runSimLocally.sh [-c CONTAINER] [-f QUEUE_FILE]"
    echo "Copy a queue file into an NSP container and run its simulations there, one at a time."
    echo " -c, --container CONTAINER: name or id of the container (default: the newest running NSP container)"
    echo " -f, --file QUEUE_FILE: the queue (default: nsp-queues/localNspQueue.nsp in the repository root)"
    echo " -h, --help: show this help message"
    echo "Each line of the queue is one runSim.sh command; lines that fail validation are skipped and recorded."
}

container=
file=$NSP_ROOT/nsp-queues/localNspQueue.nsp
while (( $# > 0 )); do
    case $1 in
        -c | --container) nsp_need_value "$1" $#; container=$2; shift 2 ;;
        -f | --file) nsp_need_value "$1" $#; file=$2; shift 2 ;;
        -h | --help) usage; exit 0 ;;
        *) usage >&2; exit 1 ;;
    esac
done

[[ -f $file ]] || nsp_fail "queue file $file not found"
container=$(nsp_container "$container") || exit 1
echo "Running the queue $file in $container."
docker exec -i -w /nsp/work "$container" tee localSimulationQueue.nsp > /dev/null < "$file" || exit 1
docker exec -w /nsp/work "$container" runSimLocally.sh
