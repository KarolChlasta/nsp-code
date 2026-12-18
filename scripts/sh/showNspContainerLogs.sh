#!/usr/bin/env bash
# showNspContainerLogs.sh: show the output of an NSP container.
source "$(dirname "${BASH_SOURCE[0]}")/nspHost.sh"

usage() {
    echo "Usage: showNspContainerLogs.sh [-c CONTAINER]"
    echo "Show the output of an NSP container."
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
docker logs "$container"
