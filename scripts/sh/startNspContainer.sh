#!/usr/bin/env bash
# startNspContainer.sh: start an NSP container in the background.
source "$(dirname "${BASH_SOURCE[0]}")/nspHost.sh"

usage() {
    cat <<USAGE
Usage: startNspContainer.sh [-t TAG] [-u] [-e CONFIG] [-m MODELS_DIR] [-d DATA_DIR]
Start an NSP container in the background from the image karolchlasta/genesis-sim:TAG.
 -t, --tag TAG          image tag (default: $NSP_DEFAULT_TAG)
 -u, --unique           give the container a unique name instead of $NSP_CONTAINER_BASE
 -e, --env-file CONFIG  configuration file (default: config.nsp in the repository root)
 -m, --models DIR       models, mounted read-only at /nsp/models (default: nsp-model in the repository root)
 -d, --data DIR         results, mounted at /nsp/data (default: nsp-data in the repository root)
 -h, --help             show this help message
In s3 mode the AWS configuration in ~/.aws is shared with the container, and
AWS_PROFILE, AWS_REGION, AWS_DEFAULT_REGION, AWS_ACCESS_KEY_ID,
AWS_SECRET_ACCESS_KEY and AWS_SESSION_TOKEN are passed on when they are set.
USAGE
}

tag=$NSP_DEFAULT_TAG
name=$NSP_CONTAINER_BASE
config=
models=$NSP_DEFAULT_MODELS_DIR
data=$NSP_DEFAULT_DATA_DIR
while (( $# > 0 )); do
    case $1 in
        -t | --tag) nsp_need_value "$1" $#; tag=$2; shift 2 ;;
        -u | --unique) name=${NSP_CONTAINER_BASE}_$$; shift ;;
        -e | --env-file) nsp_need_value "$1" $#; config=$2; shift 2 ;;
        -m | --models) nsp_need_value "$1" $#; models=$2; shift 2 ;;
        -d | --data) nsp_need_value "$1" $#; data=$2; shift 2 ;;
        -h | --help) usage; exit 0 ;;
        *) usage >&2; exit 1 ;;
    esac
done

nsp_config_load "$config"
storage=$(nsp_storage_mode) || exit 1
image=$(nsp_image "$tag") || exit 1

args=(run -d --rm --name "$name" --env-file "$NSP_CONFIG_FILE")
mkdir -p "$data" || exit 1
data=$(cd "$data" && pwd)
args+=(-v "$data:/nsp/data")
if [[ -d $models ]]; then
    models=$(cd "$models" && pwd)
    args+=(-v "$models:/nsp/models:ro")
elif [[ $storage == local ]]; then
    nsp_fail "no models in $models. Run loadModels.sh first, or name a folder with -m."
fi
if [[ $storage == s3 ]]; then
    if [[ -d $HOME/.aws ]]; then
        args+=(-v "$HOME/.aws:/home/nsp/.aws")
    fi
    for variable in AWS_PROFILE AWS_REGION AWS_DEFAULT_REGION AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN; do
        if [[ -n ${!variable:-} ]]; then
            args+=(-e "$variable")
        fi
    done
fi
args+=("$image")

if [[ $(uname -s) == Linux && $(id -u) != 1000 ]]; then
    echo "Note: the container runs as uid 1000, which must be able to write to $data."
fi
echo "Starting $name from $image, storage: $storage."
docker "${args[@]}" > /dev/null || exit 1
echo "Started $name. Its output: showNspContainerLogs.sh -c $name. To stop it: stopNspContainer.sh -c $name."
