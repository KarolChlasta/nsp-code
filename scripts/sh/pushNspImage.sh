#!/usr/bin/env bash
# pushNspImage.sh: publish an NSP image to Docker Hub.
source "$(dirname "${BASH_SOURCE[0]}")/nspHost.sh"

usage() {
    echo "Usage: pushNspImage.sh -t TAG"
    echo "Publish the image karolchlasta/genesis-sim:TAG. The tag prod, the image of NSP 1.0, is never pushed."
    echo " -t, --tag TAG: image tag (required)"
    echo " -h, --help: show this help message"
}

tag=
while (( $# > 0 )); do
    case $1 in
        -t | --tag) nsp_need_value "$1" $#; tag=$2; shift 2 ;;
        -h | --help) usage; exit 0 ;;
        *) usage >&2; exit 1 ;;
    esac
done

[[ -n $tag ]] || { usage >&2; exit 1; }
[[ $tag != prod ]] || nsp_fail "the tag prod holds the image of NSP 1.0 and is never pushed"
image=$(nsp_image "$tag") || exit 1
docker push "$image"
