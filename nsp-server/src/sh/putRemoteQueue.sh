#!/usr/bin/env bash
# putRemoteQueue.sh: store the queue read from standard input as the remote
# queue, requests/remoteSimulationQueue.nsp in storage (nspStorage.sh).
#
# Every line is checked by nspQueue.sh first. The queue is stored only if every
# line passes and it holds at least one simulation; otherwise each rejected line
# is reported with its number and the reason, and nothing is stored. Carriage
# returns at the ends of lines are removed.

NSP_SH_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$NSP_SH_DIR/nspStorage.sh"
# shellcheck source=nspQueue.sh
source "$NSP_SH_DIR/nspQueue.sh"

key=requests/remoteSimulationQueue.nsp

case ${1:-} in
    '') ;;
    -h | --help)
        echo "Usage: putRemoteQueue.sh < QUEUE_FILE"
        echo "Check every line of the queue and store it as the remote queue."
        exit 0
        ;;
    *)
        echo "Usage: putRemoteQueue.sh < QUEUE_FILE" >&2
        exit 1
        ;;
esac

if ! nsp_storage_init; then
    echo "putRemoteQueue.sh: $NSP_STORAGE_ERROR" >&2
    exit 1
fi

queue=$(mktemp)
trap 'rm -f "$queue"' EXIT

lineNo=0
simulations=0
rejected=0
while IFS= read -r line || [[ -n $line ]]; do
    line=${line%$'\r'}
    lineNo=$(( lineNo + 1 ))
    printf '%s\n' "$line" >> "$queue"
    status=0
    nsp_queue_parse_line "$line" || status=$?
    case $status in
        0) simulations=$(( simulations + 1 )) ;;
        1)
            echo "line $lineNo: $NSP_QUEUE_ERROR" >&2
            rejected=$(( rejected + 1 ))
            ;;
    esac
done

if (( rejected > 0 )); then
    echo "putRemoteQueue.sh: $rejected line(s) rejected; the queue was not stored." >&2
    exit 1
fi
if (( simulations == 0 )); then
    echo "putRemoteQueue.sh: the queue holds no simulations; it was not stored." >&2
    exit 1
fi
nsp_storage_put "$queue" "$key" || exit 1
echo "Queue stored in $(nsp_storage_location "$key")"
