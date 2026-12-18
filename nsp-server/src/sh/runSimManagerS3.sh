#!/usr/bin/env bash
# runSimManagerS3.sh: run the simulations of the remote queue, one at a time.
#
# Every NSP_QUEUE_INTERVAL seconds (default 180) it calls runSimManagerS3Next.sh,
# which takes the next line of the remote queue and runs it.

NSP_SH_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
export PATH="$PATH:$NSP_SH_DIR"

interval=${NSP_QUEUE_INTERVAL:-180}
if [[ ! $interval =~ ^[0123456789]+$ ]]; then
    writeOutput.sh "runSimManagerS3.sh: NSP_QUEUE_INTERVAL must be a number of seconds"
    exit 1
fi

writeOutput.sh "Running the NSP simulation manager on the remote queue."
trap 'exit 0' TERM INT
while :; do
    runSimManagerS3Next.sh
    writeOutput.sh "Checking the remote queue again in ${interval}s."
    sleep "$interval" &
    wait $!
done
