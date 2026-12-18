#!/usr/bin/env bash
# loadModels.sh: get the NSP models, and in s3 mode upload them to S3.
source "$(dirname "${BASH_SOURCE[0]}")/nspHost.sh"

repository=https://github.com/KarolChlasta/nsp-model.git

usage() {
    echo "Usage: loadModels.sh [-m MODELS_DIR] [-c CONTAINER]"
    echo "Clone nsp-model into MODELS_DIR, or update the clone there. In s3 mode, also upload"
    echo "the models to S3 through a running NSP container that has MODELS_DIR mounted."
    echo " -m, --models DIR: the folder for the models (default: nsp-model in the repository root)"
    echo " -c, --container CONTAINER: name or id of the container, for s3 mode (default: the newest running NSP container)"
    echo " -h, --help: show this help message"
}

models=$NSP_DEFAULT_MODELS_DIR
container=
while (( $# > 0 )); do
    case $1 in
        -m | --models) nsp_need_value "$1" $#; models=$2; shift 2 ;;
        -c | --container) nsp_need_value "$1" $#; container=$2; shift 2 ;;
        -h | --help) usage; exit 0 ;;
        *) usage >&2; exit 1 ;;
    esac
done

nsp_config_load
storage=$(nsp_storage_mode) || exit 1
if [[ -d $models/.git ]]; then
    git -C "$models" pull --ff-only || exit 1
elif [[ -e $models ]]; then
    nsp_fail "$models exists and is not a clone of nsp-model; name another folder with -m"
else
    git clone --recursive "$repository" "$models" || exit 1
fi

if [[ $storage == s3 ]]; then
    container=$(nsp_container "$container") || exit 1
    docker exec -w /nsp/models "$container" uploadModelsS3.sh
else
    echo "The models are in $models; startNspContainer.sh mounts them at /nsp/models."
fi
