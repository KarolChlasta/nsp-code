#!/usr/bin/env bash
# listRequests.sh: list the files in requests/, where the remote queue and its history are kept.

NSP_SH_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=nspStorage.sh
source "$NSP_SH_DIR/nspStorage.sh"

if ! nsp_storage_init; then
    echo "listRequests.sh: $NSP_STORAGE_ERROR" >&2
    exit 1
fi
nsp_storage_list requests
