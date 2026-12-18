#!/usr/bin/env bash
# stopNspContainer.sh: stop an NSP container and remove it.
source "$(dirname "${BASH_SOURCE[0]}")/nspHost.sh"

usage() {
    echo "Usage: stopNspContainer.sh [-c CONTAINER]"
    echo "Stop an NSP container and remove it."
    echo " -c, --container CONTAINER: name or id of the container (default: the newest running NSP container)"
    echo " -h, --help: show this help message"
}

container=
while (( $# > 0 )); do
    case $1 in
        -c | --container) nsp_need_value "$1" $#; container=$2; shift 2 ;;
        -h | --help) usage; exit 0 ;;
        *) usage >&2; exit 1 ;;
    esac
done

container=$(nsp_container "$container") || exit 1
docker stop "$container" > /dev/null || exit 1
# Containers started with --rm are removed when they stop.
docker rm "$container" > /dev/null 2>&1 || true
echo "NSP container $container stopped and removed."
