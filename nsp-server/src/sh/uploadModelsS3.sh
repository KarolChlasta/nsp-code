#!/usr/bin/env bash
# uploadModelsS3.sh: upload the models in the current folder, such as a clone of
# nsp-model, to the model store in S3. Files named *.md and hidden files are skipped.

NSP_SH_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=nspStorage.sh
source "$NSP_SH_DIR/nspStorage.sh"

if ! nsp_storage_init || ! nsp_model_put_all .; then
    echo "uploadModelsS3.sh: $NSP_STORAGE_ERROR" >&2
    exit 1
fi
