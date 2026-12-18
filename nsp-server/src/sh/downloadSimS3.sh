#!/usr/bin/env bash
# downloadSimS3.sh -u EXPERIMENT: copy an experiment from storage into ./<id>.
#
# EXPERIMENT is the experiment's id, its key experiments/<id>, or in s3 mode its
# S3 URI, as runSim.sh prints them.

NSP_SH_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=nspStorage.sh
source "$NSP_SH_DIR/nspStorage.sh"

usage() {
    echo "Usage: downloadSimS3.sh -u EXPERIMENT"
    echo "Copy an experiment from storage into a folder named after it."
    echo " -u, --uri EXPERIMENT: the id, experiments/<id>, or the S3 URI that runSim.sh printed"
    echo " -h, --help: show this help message"
}

experiment=
while (( $# > 0 )); do
    case $1 in
        -u | --uri)
            if (( $# < 2 )); then
                echo "downloadSimS3.sh: $1 needs an experiment" >&2
                exit 1
            fi
            experiment=$2
            shift 2
            ;;
        -h | --help)
            usage
            exit 0
            ;;
        *)
            echo "downloadSimS3.sh: unknown argument $1" >&2
            exit 1
            ;;
    esac
done
if [[ -z $experiment ]]; then
    usage >&2
    exit 1
fi
if ! nsp_storage_init; then
    echo "downloadSimS3.sh: $NSP_STORAGE_ERROR" >&2
    exit 1
fi

experiment=${experiment%/}
if [[ $experiment == s3://* ]]; then
    experimentsRoot=$(nsp_storage_location experiments)
    if [[ $NSP_STORAGE_MODE != s3 || $experiment != "$experimentsRoot"/* ]]; then
        echo "downloadSimS3.sh: $experiment is not in the configured storage" >&2
        exit 1
    fi
fi
id=${experiment##*/}
if [[ ! $id =~ ^[0123456789]{4}-[0123456789]{2}-[0123456789]{2}-[0123456789]{6}_[ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._-]+$ ]]; then
    echo "downloadSimS3.sh: '$id' is not an experiment id" >&2
    exit 1
fi
if ! nsp_storage_get_folder "experiments/$id" "$id"; then
    echo "downloadSimS3.sh: experiment $id is not in storage" >&2
    exit 1
fi
echo "$id"
