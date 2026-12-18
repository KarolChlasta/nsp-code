#!/usr/bin/env bash
# start.sh: the entry point of the NSP container.
#
# In local mode (nsp_storage=local, the default) the container waits; the
# simulations are started in it by runSimLocally. In s3 mode it takes the
# simulations of the remote queue, one at a time, with runSimManagerS3.sh.

NSP_SH_DIR=/usr/local/nsp-server/src/sh
export PATH="$PATH:$NSP_SH_DIR"
# shellcheck source=src/sh/nspStorage.sh
source "$NSP_SH_DIR/nspStorage.sh"

if ! nsp_storage_init; then
    writeOutput.sh "start.sh: $NSP_STORAGE_ERROR"
    exit 1
fi
writeOutput.sh "NSP container started, storage: $NSP_STORAGE_MODE."

if [[ $NSP_STORAGE_MODE == s3 ]]; then
    exec runSimManagerS3.sh
fi

writeOutput.sh "Waiting for simulations from runSimLocally."
trap 'exit 0' TERM INT
while :; do
    sleep 3600 &
    wait $!
done
