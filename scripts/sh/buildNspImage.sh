#!/usr/bin/env bash
# buildNspImage.sh: build the NSP image from this checkout.
source "$(dirname "${BASH_SOURCE[0]}")/nspHost.sh"

usage() {
    echo "Usage: buildNspImage.sh [-t TAG]"
    echo "Build the image karolchlasta/genesis-sim:TAG from nsp-server in this checkout."
    echo " -t, --tag TAG: image tag (default: local); run it with startNspContainer.sh -t TAG"
    echo " -h, --help: show this help message"
}

tag=local
while (( $# > 0 )); do
    case $1 in
        -t | --tag) nsp_need_value "$1" $#; tag=$2; shift 2 ;;
        -h | --help) usage; exit 0 ;;
        *) usage >&2; exit 1 ;;
    esac
done

image=$(nsp_image "$tag") || exit 1
docker build -t "$image" "$NSP_ROOT/nsp-server"
