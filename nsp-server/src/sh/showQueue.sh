#!/usr/bin/env bash
# showQueue.sh [--remote]: print the local simulation queue, or with --remote the
# remote queue, requests/remoteSimulationQueue.nsp in storage (nspStorage.sh).
#
# The local queue is localSimulationQueue.nsp in the working directory, where
# runSimLocally.sh takes it from.

NSP_SH_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$NSP_SH_DIR/nspStorage.sh"

usage() {
    echo "Usage: showQueue.sh [--remote]"
    echo "Print the local simulation queue, or the remote queue with --remote."
}

remote=0
case ${1:-} in
    '') ;;
    --remote) remote=1 ;;
    -h | --help)
        usage
        exit 0
        ;;
    *)
        usage >&2
        exit 1
        ;;
esac

queue=localSimulationQueue.nsp
if (( remote )); then
    if ! nsp_storage_init; then
        echo "showQueue.sh: $NSP_STORAGE_ERROR" >&2
        exit 1
    fi
    queue=$(mktemp)
    trap 'rm -f "$queue"' EXIT
    nsp_storage_get requests/remoteSimulationQueue.nsp "$queue" 2> /dev/null || : > "$queue"
fi

if [[ -f $queue ]] && grep -q '[^[:space:]]' "$queue"; then
    cat "$queue"
else
    echo "Empty simulation queue."
fi
