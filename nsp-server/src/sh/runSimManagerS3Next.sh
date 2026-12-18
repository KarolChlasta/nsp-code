#!/usr/bin/env bash
# runSimManagerS3Next.sh: take the next simulation off the remote queue and run it.
#
# The remote queue is requests/remoteSimulationQueue.nsp in the storage chosen
# in config.nsp (nspStorage.sh): the configured bucket in s3 mode, the data
# directory in local mode. Unless a simulation is already running, get the
# queue, store it back without its first line, record that line in the remote
# history, and run it. The line is parsed and validated by nspQueue.sh; it is never passed to a
# shell. A rejected line is recorded, with its history line number and the
# reason, in the remote rejections file.

NSP_SH_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
export PATH="$PATH:$NSP_SH_DIR"
# shellcheck source=nspQueue.sh
source "$NSP_SH_DIR/nspQueue.sh"
# shellcheck source=nspStorage.sh
source "$NSP_SH_DIR/nspStorage.sh"

queueFile='remoteSimulationQueue.nsp'
restFile='remoteSimulationQueueTmp.nsp'
historyFile='remoteSimulationQueueHistory.nsp'
rejectedFile='remoteSimulationQueueRejected.nsp'

if ! nsp_storage_init; then
    writeOutput.sh "runSimManagerS3Next.sh: $NSP_STORAGE_ERROR"
    exit 1
fi

# ps rather than pgrep, so that finished (defunct) processes are skipped.
# shellcheck disable=SC2009
if ps -fe | grep -v grep | grep -v defunct | grep -q 'runSim\.sh'; then
    writeOutput.sh "$(date) The simulation engine is already running."
    exit 0
fi

writeOutput.sh 'Get simulation from remote simulation queue.'
rm -f "$queueFile"
if ! nsp_storage_get "requests/$queueFile" "$queueFile" 2> /dev/null || [[ ! -s $queueFile ]]; then
    writeOutput.sh "NSP container $HOSTNAME has an empty remote simulation queue."
    exit 0
fi

nextExp=
IFS= read -r nextExp < "$queueFile" || true
nextExp=${nextExp%$'\r'}
tail -n +2 "$queueFile" > "$restFile"
writeOutput.sh 'Update the remote simulation queue.'
nsp_storage_put "$restFile" "requests/$queueFile"

nsp_storage_get "requests/$historyFile" "$historyFile" 2> /dev/null || : > "$historyFile"
printf '%s %s\n' "$HOSTNAME" "$nextExp" >> "$historyFile"
nsp_storage_put "$historyFile" "requests/$historyFile"
entry=$(wc -l < "$historyFile")

status=0
nsp_queue_parse_line "$nextExp" || status=$?
case $status in
    0)
        writeOutput.sh 'Next simulation to run.'
        printf '%s\n' "$nextExp"
        runSim.sh "${NSP_QUEUE_ARGS[@]}"
        ;;
    1)
        writeOutput.sh "History line $entry rejected: $NSP_QUEUE_ERROR"
        nsp_storage_get "requests/$rejectedFile" "$rejectedFile" 2> /dev/null || : > "$rejectedFile"
        printf '%s history line %d: %s: %s\n' "$HOSTNAME" "$entry" "$NSP_QUEUE_ERROR" "$nextExp" >> "$rejectedFile"
        nsp_storage_put "$rejectedFile" "requests/$rejectedFile"
        ;;
esac
