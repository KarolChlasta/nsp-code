#!/usr/bin/env bash
# listModels.sh: list the models in the model store.

NSP_SH_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=nspStorage.sh
source "$NSP_SH_DIR/nspStorage.sh"

if ! nsp_storage_init; then
    echo "listModels.sh: $NSP_STORAGE_ERROR" >&2
    exit 1
fi
nsp_model_list
