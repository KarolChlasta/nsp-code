#!/usr/bin/env bash
# runSimLocally.sh: run the simulations in the local queue, one at a time.
#
# The queue, localSimulationQueue.nsp in the working directory, holds one
# runSim.sh command per line. Each line is taken off the queue, recorded in the
# history, parsed and validated by nspQueue.sh, and runSim.sh is started with the
# validated arguments. No line is ever passed to a shell. A rejected line is
# recorded, with its line number and the reason, in the rejections file.

NSP_SH_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
export PATH="$PATH:$NSP_SH_DIR"
# shellcheck source=nspQueue.sh
source "$NSP_SH_DIR/nspQueue.sh"

queueFile='localSimulationQueue.nsp'
historyFile='historyOfExperiments.txt'
rejectedFile='rejectedExperiments.txt'
pause=${NSP_QUEUE_PAUSE:-5}

usage() {
    echo "Usage: runSimLocally.sh"
    echo "Run the simulations listed in $queueFile, one per line, in order."
    echo "Lines that fail validation are recorded in $rejectedFile and skipped."
    echo ""
    echo "Sample lines:"
    echo "runSim.sh --simulator genesis --modelName RetNet40 --simSuffix Docker-test --simDesc RetNet40 --simTimeStepInSec 0.00005 --simTime 1 --columnDepth 3 --synapticProbability 0.1 --retX 5 --retY 8 --parallelMode 0 --numNodes 1 --modelInput 0"
    echo "runSim.sh --simulator pgenesis --modelName 2neurons --simSuffix Docker-small-test --simDesc 2neurons --simTimeStepInSec 0.00005 --simTime 1 --parallelMode 1 --numNodes 3"
}

simulation_running() {
    # ps rather than pgrep, so that finished (defunct) processes are skipped.
    # shellcheck disable=SC2009
    ps -fe | grep -v grep | grep -v defunct | grep -q 'runSim\.sh'
}

case ${1:-} in
    -h | --help)
        usage
        exit 0
        ;;
esac

writeDebug.sh "runSimLocally.sh started."
writeOutput.sh "Reading the local simulation queue."
touch "$queueFile"
if [[ ! -s $queueFile ]]; then
    writeOutput.sh "The local simulation queue is empty."
    usage
fi

lineNo=0
while [[ -s $queueFile ]]; do
    if simulation_running; then
        writeOutput.sh "$(date) A simulation is already running."
    else
        nextExp=
        IFS= read -r nextExp < "$queueFile" || true
        nextExp=${nextExp%$'\r'}
        tail -n +2 "$queueFile" > "$queueFile.tmp"
        mv "$queueFile.tmp" "$queueFile"
        lineNo=$(( lineNo + 1 ))
        printf '%s\n' "$nextExp" >> "$historyFile"

        status=0
        nsp_queue_parse_line "$nextExp" || status=$?
        case $status in
            0)
                writeOutput.sh "Next simulation to run."
                runSim.sh "${NSP_QUEUE_ARGS[@]}"
                ;;
            1)
                printf 'line %d: %s: %s\n' "$lineNo" "$NSP_QUEUE_ERROR" "$nextExp" >> "$rejectedFile"
                writeOutput.sh "Line $lineNo rejected: $NSP_QUEUE_ERROR"
                ;;
        esac
    fi
    if [[ -s $queueFile ]]; then
        writeOutput.sh "Sleep for ${pause}s. Press Ctrl-C to finish."
        sleep "$pause"
    fi
done
writeDebug.sh "runSimLocally.sh finished."
