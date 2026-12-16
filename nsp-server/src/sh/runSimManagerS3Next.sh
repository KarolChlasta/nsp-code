#!/usr/bin/env bash
# runSimManagerS3Next.sh: take the next simulation off the remote queue in S3 and run it.
#
# Unless a simulation is already running, download the remote queue, upload it
# back without its first line, record that line in the remote history, and run
# it. The line is parsed and validated by nspQueue.sh; it is never passed to a
# shell. A rejected line is recorded, with its history line number and the
# reason, in the remote rejections file.

NSP_SH_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
export PATH="$PATH:$NSP_SH_DIR"
# shellcheck source=nspQueue.sh
source "$NSP_SH_DIR/nspQueue.sh"

requests='s3://nsp-project/requests'
queueFile='remoteSimulationQueue.nsp'
restFile='remoteSimulationQueueTmp.nsp'
historyFile='remoteSimulationQueueHistory.nsp'
rejectedFile='remoteSimulationQueueRejected.nsp'

if ps -fe | grep -v grep | grep -v defunct | grep -q 'runSim\.sh'; then
    writeOutput.sh "$(date) The simulation engine is already running."
    exit 0
fi

writeOutput.sh 'Get simulation from remote simulation queue.'
rm -f "$queueFile"
if ! aws s3 cp "$requests/$queueFile" . || [[ ! -s $queueFile ]]; then
    writeOutput.sh "NSP container $HOSTNAME has an empty remote simulation queue."
    exit 0
fi

nextExp=
IFS= read -r nextExp < "$queueFile" || true
nextExp=${nextExp%$'\r'}
tail -n +2 "$queueFile" > "$restFile"
writeOutput.sh 'Update list of experiments in s3.'
aws s3 cp "$restFile" "$requests/$queueFile"

aws s3 cp "$requests/$historyFile" "$historyFile" || : > "$historyFile"
printf '%s %s\n' "$HOSTNAME" "$nextExp" >> "$historyFile"
aws s3 cp "$historyFile" "$requests/$historyFile"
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
        aws s3 cp "$requests/$rejectedFile" "$rejectedFile" || : > "$rejectedFile"
        printf '%s history line %d: %s: %s\n' "$HOSTNAME" "$entry" "$NSP_QUEUE_ERROR" "$nextExp" >> "$rejectedFile"
        aws s3 cp "$rejectedFile" "$requests/$rejectedFile"
        ;;
esac
