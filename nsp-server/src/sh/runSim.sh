#!/usr/bin/env bash
# runSim.sh: run one simulation and store its model, results and statistics.
#
# Usage: runSim.sh --simulator genesis|pgenesis --modelName NAME [--option value ...]
#
# The options and the rules for their values are those of a queue line, checked
# by nspQueue.sh. The model is copied from the model store, its NSP variables
# are replaced by the values of this run, and the model, the results and a line
# of global statistics are written to the storage chosen in config.nsp
# (nspStorage.sh). The last line of output names the experiment: its key,
# experiments/<id>, or in s3 mode its S3 URI.
#
# Environment: NSP_WORK_DIR, the directory the simulation runs in (default
# /usr/local/nsp-server/simulationFolder, emptied at the start of every run);
# NSP_RESULTS_WAIT, seconds to wait after the simulator ends before the results
# are collected (default 120, the two pauses of NSP 1.0); NSP_GENESIS_DIR, the
# GENESIS installation, with genesis/ and pgenesis/bin (default
# /usr/local/genesis-2.4).

NSP_SH_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
NSP_GENESIS_DIR=${NSP_GENESIS_DIR:-/usr/local/genesis-2.4}
export PATH="$PATH:$NSP_SH_DIR:$NSP_GENESIS_DIR/genesis:$NSP_GENESIS_DIR/pgenesis/bin"
# shellcheck source=nspQueue.sh
source "$NSP_SH_DIR/nspQueue.sh"
# shellcheck source=nspStorage.sh
source "$NSP_SH_DIR/nspStorage.sh"
# shellcheck source=nspModel.sh
source "$NSP_SH_DIR/nspModel.sh"

usage() {
    cat << 'EOF'
Usage: runSim.sh --simulator genesis|pgenesis --modelName NAME [--option value ...]

Options, each at most once:
  --simulator               genesis or pgenesis (required)
  --modelName               a model in the model store (required)
  --simSuffix               suffix of the experiment name (default 00)
  --simDesc                 description of the experiment (default not-set)
  --simTimeStepInSec        time step in seconds (default 0.00005)
  --simTime                 simulated time in seconds (default 1)
  --columnDepth             depth of the columns (default 25)
  --synapticProbability     probability of a synapse, at most 1 (default 0.1)
  --retX, --retY            size of the retina (default 5 and 8)
  --parallelMode            0 runs nxgenesis, 1 runs pgenesis
                            (default 0 for genesis, 1 for pgenesis)
  --numNodes                number of PGENESIS nodes (default 1)
  --modelInput              input pattern (default 0)
  -h, --help                show this help

Example:
  runSim.sh --simulator genesis --modelName RetNet40 --simSuffix test-01 --simDesc RetNet40 --simTimeStepInSec 0.00005 --simTime 1 --columnDepth 3 --synapticProbability 0.1 --retX 5 --retY 8 --parallelMode 0 --numNodes 1 --modelInput A
EOF
}

case ${1:-} in
    -h | --help)
        usage
        exit 0
        ;;
esac

writeDebug.sh "runSim.sh started."
writeOutput.sh "The arguments passed in are: $*"

if ! nsp_queue_parse_args "$@"; then
    writeOutput.sh "runSim.sh: $NSP_QUEUE_ERROR"
    usage >&2
    exit 1
fi
if ! nsp_storage_init; then
    writeOutput.sh "runSim.sh: $NSP_STORAGE_ERROR"
    exit 1
fi

simulator=${NSP_QUEUE_VALUES[simulator]}
modelName=${NSP_QUEUE_VALUES[modelName]}
simSuffix=${NSP_QUEUE_VALUES[simSuffix]:-00}
simDesc=${NSP_QUEUE_VALUES[simDesc]:-not-set}
simTimeStepInSec=${NSP_QUEUE_VALUES[simTimeStepInSec]:-0.00005}
simTime=${NSP_QUEUE_VALUES[simTime]:-1}
columnDepth=${NSP_QUEUE_VALUES[columnDepth]:-25}
synapticProbability=${NSP_QUEUE_VALUES[synapticProbability]:-0.1}
retX=${NSP_QUEUE_VALUES[retX]:-5}
retY=${NSP_QUEUE_VALUES[retY]:-8}
if [[ $simulator == pgenesis ]]; then
    parallelMode=${NSP_QUEUE_VALUES[parallelMode]:-1}
else
    parallelMode=${NSP_QUEUE_VALUES[parallelMode]:-0}
fi
numNodes=${NSP_QUEUE_VALUES[numNodes]:-1}
modelInput=${NSP_QUEUE_VALUES[modelInput]:-0}
modelInputNumber=$(nsp_model_input_number "$modelInput")

workDir=${NSP_WORK_DIR:-/usr/local/nsp-server/simulationFolder}
resultsWait=${NSP_RESULTS_WAIT:-120}
if [[ ! $resultsWait =~ ^[0123456789]+$ ]]; then
    writeOutput.sh "runSim.sh: NSP_RESULTS_WAIT must be a number of seconds"
    exit 1
fi
if [[ $workDir != /* || -z ${workDir//\//} || $workDir/ == */./* || $workDir/ == */../* ]]; then
    writeOutput.sh "runSim.sh: NSP_WORK_DIR must be an absolute path other than /, without . or .. parts"
    exit 1
fi

experimentId=$(date '+%Y-%m-%d-%H%M%S')
if [[ $simulator == pgenesis ]]; then
    experimentId+="_${modelName}_${simTime}s_${simSuffix}"
else
    experimentId+="_${modelName}_${retX}x${retY}_${columnDepth}_${modelInput}_${simTime}_${simSuffix}"
fi
experiment="experiments/$experimentId"

rm -rf -- "$workDir"
if ! mkdir -p -- "$workDir" || ! cd -- "$workDir"; then
    writeOutput.sh "runSim.sh: cannot use the work directory $workDir"
    exit 1
fi

startDate=$(date +"%Y-%m-%d %H:%M:%S")
{
    echo "Scientist: ${nsp_scientist_name:-} ${nsp_scientist_surname:-}"
    echo ""
    echo "Email: ${nsp_scientist_email:-}"
    echo ""
    echo "Date of Starting Experiment: $startDate"
    echo ""
    echo "Project Information:"
    echo "${nsp_project_info:-}"
    echo "Parameters:"
    echo "1. simulator = $simulator"
    echo "2. modelName = $modelName"
    echo "3. simSuffix = $simSuffix"
    echo "4. simDesc = $simDesc"
    echo "5. simTimeStepInSec = $simTimeStepInSec"
    echo "6. simTime = $simTime"
    echo "7. columnDepth = $columnDepth"
    echo "8. synapticProbability = $synapticProbability"
    echo "9. retX = $retX"
    echo "10. retY = $retY"
    echo "11. parallelMode = $parallelMode"
    echo "12. numNodes = $numNodes"
    echo "13. modelInput = $modelInput ($modelInputNumber)"
    showSystemInfo.sh
} | tee simulationInfo.out

writeOutput.sh "Get model $modelName from the model store."
if ! nsp_model_get "$modelName" .; then
    writeOutput.sh "runSim.sh: $NSP_STORAGE_ERROR"
    exit 1
fi
if [[ ! -f $modelName.g ]]; then
    writeOutput.sh "runSim.sh: model $modelName has no file $modelName.g"
    exit 1
fi
mv -- "$modelName.g" "$modelName.g.org"
nsp_substitute_variables "$modelName.g.org" "$modelName.g" \
    modelName="$modelName" simSuffix="$simSuffix" simDesc="$simDesc" \
    simTimeStepInSec="$simTimeStepInSec" simulationTimeStepInSec="$simTimeStepInSec" \
    simTime="$simTime" simulationTime="$simTime" columnDepth="$columnDepth" \
    synapticProbability="$synapticProbability" retX="$retX" retY="$retY" \
    parallelMode="$parallelMode" numNodes="$numNodes" modelInput="$modelInputNumber"

writeOutput.sh "Store the model with the experiment, $experiment."
for f in *; do
    if [[ -f $f ]]; then
        nsp_storage_put "$f" "$experiment/model/$f"
    fi
done

date >> simulationInfo.out
if [[ $parallelMode == 0 ]]; then
    writeOutput.sh "nxgenesis started."
    nxgenesis -batch -notty "$modelName.g" > "$modelName.out" 2> "$modelName.err"
else
    writeOutput.sh "pgenesis started."
    pgenesis -nodes "$numNodes" -nox -batch -notty "$modelName.g" > "$modelName.out" 2> "$modelName.err"
fi
simStatus=$?
writeOutput.sh "Simulation finished with exit status $simStatus."
endDate=$(date +"%Y-%m-%d %H:%M:%S")
echo "End Time: $endDate" >> simulationInfo.out
calculatePeriod.sh --start-date "$startDate" --end-date "$endDate" >> simulationInfo.out

if (( resultsWait > 0 )); then
    writeOutput.sh "Waiting ${resultsWait}s for the result files."
    sleep "$resultsWait"
fi
shopt -s nullglob
for f in *.out *.sts *.err *.dat; do
    nsp_storage_put "$f" "$experiment/results/$f"
done
shopt -u nullglob
writeOutput.sh "Results stored in $experiment/results."

writeOutput.sh "Save global statistics."
saveStat.sh "$workDir/globalStatistics.nsp" "$workDir/$modelName.out" \
    " $experimentId $simSuffix $simDesc $simTimeStepInSec $simTime $columnDepth $synapticProbability $retX $retY $parallelMode $numNodes $modelInput"

writeDebug.sh "runSim.sh finished."
writeOutput.sh "Experiment finished: $experiment"
# Other scripts read the last line: keep it the experiment's key or S3 URI.
if [[ $NSP_STORAGE_MODE == s3 ]]; then
    writeOutput.sh "Experiment finished and is accessible via uri:"
    nsp_storage_location "$experiment"
else
    printf '%s\n' "$experiment"
fi
exit "$simStatus"
