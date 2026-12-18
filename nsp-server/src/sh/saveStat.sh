#!/usr/bin/env bash
# saveStat.sh STATS_FILE DATA_FILE PREFIX: add one line to the global statistics.
#
# Gets experiments/globalStatistics.nsp from storage into STATS_FILE (or starts
# an empty one), appends PREFIX followed by the words of the last 24 lines of
# DATA_FILE, and stores the file again.

NSP_SH_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=nspStorage.sh
source "$NSP_SH_DIR/nspStorage.sh"

statsFile=$1
dataFile=$2
line=$3
statsKey='experiments/globalStatistics.nsp'

if ! nsp_storage_init; then
    echo "saveStat.sh: $NSP_STORAGE_ERROR" >&2
    exit 1
fi
nsp_storage_get "$statsKey" "$statsFile" 2> /dev/null || : > "$statsFile"
if [[ -f $dataFile ]]; then
    read -r -a words <<< "$(tail -n 24 -- "$dataFile" | tr '\n' ' ')"
    for word in "${words[@]}"; do
        line+="  $word"
    done
fi
printf '%s\n' "$line" >> "$statsFile"
nsp_storage_put "$statsFile" "$statsKey"
