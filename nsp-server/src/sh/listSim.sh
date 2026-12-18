#!/usr/bin/env bash
# listSim.sh [-n NUMBER]: list the last experiments and whether each has results.

NSP_SH_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=nspStorage.sh
source "$NSP_SH_DIR/nspStorage.sh"

n=10
while (( $# > 0 )); do
    case $1 in
        -n)
            if (( $# < 2 )); then
                echo "listSim.sh: -n needs a positive number" >&2
                exit 1
            fi
            n=$2
            shift 2
            ;;
        -h | --help)
            echo "Usage: listSim.sh [-n NUMBER]"
            echo "List the last NUMBER experiments (default 10), oldest first, as finished or not completed."
            exit 0
            ;;
        *)
            echo "listSim.sh: unknown argument $1" >&2
            exit 1
            ;;
    esac
done
if [[ ! $n =~ ^[123456789][0123456789]*$ ]]; then
    echo "listSim.sh: -n needs a positive number" >&2
    exit 1
fi
if ! nsp_storage_init; then
    echo "listSim.sh: $NSP_STORAGE_ERROR" >&2
    exit 1
fi

nsp_storage_list_folders experiments | tail -n "$n" | while IFS= read -r id; do
    if nsp_storage_list_folders "experiments/$id" | grep -qx results; then
        echo "$id: finished"
    else
        echo "$id: not completed"
    fi
done
