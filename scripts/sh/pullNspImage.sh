#!/usr/bin/env bash
# pullNspImage.sh: download the NSP image.
source "$(dirname "${BASH_SOURCE[0]}")/nspHost.sh"

usage() {
    echo "Usage: pullNspImage.sh [-t TAG]"
    echo "Download the image karolchlasta/genesis-sim:TAG."
    echo " -t, --tag TAG: image tag (default: $NSP_DEFAULT_TAG; the image of NSP 1.0 is prod)"
    echo " -h, --help: show this help message"
}

tag=$NSP_DEFAULT_TAG
while (( $# > 0 )); do
    case $1 in
        -t | --tag) nsp_need_value "$1" $#; tag=$2; shift 2 ;;
        -h | --help) usage; exit 0 ;;
        *) usage >&2; exit 1 ;;
    esac
done

image=$(nsp_image "$tag") || exit 1
docker pull "$image"
