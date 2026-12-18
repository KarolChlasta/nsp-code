#!/usr/bin/env bash
# showStat.sh: show the progress of the current simulation, the last line of
# each of its .dat files in NSP_WORK_DIR (default /nsp/work/simulation).

workDir=${NSP_WORK_DIR:-/nsp/work/simulation}
cd -- "$workDir" 2> /dev/null || { echo "No simulation folder at $workDir."; exit 0; }
shopt -s nullglob
files=(*.dat)
if (( ${#files[@]} == 0 )); then
    echo "No result files yet."
    exit 0
fi
echo "Progress of the current simulation:"
for f in "${files[@]}"; do
    printf '%s: %s\n' "$f" "$(tail -n 1 -- "$f")"
done
