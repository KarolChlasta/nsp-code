#!/usr/bin/env bash
# deleteNSPImages.sh: remove the NSP images from this computer.
source "$(dirname "${BASH_SOURCE[0]}")/nspHost.sh"

case ${1:-} in
    '') ;;
    -h | --help)
        echo "Usage: deleteNSPImages.sh"
        echo "Remove every karolchlasta/genesis-sim image from this computer."
        exit 0
        ;;
    *) echo "Usage: deleteNSPImages.sh" >&2; exit 1 ;;
esac

mapfile -t images < <(docker images --filter "reference=$NSP_IMAGE_REPO" -q | sort -u)
if (( ${#images[@]} == 0 )); then
    echo "No NSP images found."
    exit 0
fi
docker rmi "${images[@]}"
