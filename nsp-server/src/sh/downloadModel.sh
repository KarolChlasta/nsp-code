#!/usr/bin/env bash
# downloadModel.sh MODEL DIRECTORY: copy the files of MODEL from the model store into DIRECTORY.

NSP_SH_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=nspStorage.sh
source "$NSP_SH_DIR/nspStorage.sh"

if (( $# != 2 )); then
    echo "Usage: downloadModel.sh MODEL DIRECTORY" >&2
    exit 1
fi
if ! nsp_storage_init || ! nsp_model_get "$1" "$2"; then
    echo "downloadModel.sh: $NSP_STORAGE_ERROR" >&2
    exit 1
fi
