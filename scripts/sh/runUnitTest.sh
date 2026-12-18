#!/usr/bin/env bash
# runUnitTest.sh: test an NSP image with short GENESIS and PGENESIS simulations.
source "$(dirname "${BASH_SOURCE[0]}")/nspHost.sh"

usage() {
    echo "Usage: runUnitTest.sh [-t TAG]"
    echo "Run tests/smoke/run.sh against karolchlasta/genesis-sim:TAG: RetNet40 on GENESIS"
    echo "and 2neurons on PGENESIS on three processes. Needs Docker and git."
    echo " -t, --tag TAG: image tag (default: $NSP_DEFAULT_TAG)"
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
exec "$NSP_ROOT/tests/smoke/run.sh" "$image"
