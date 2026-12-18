#!/usr/bin/env bash
# listSim.sh: list the latest experiments and whether each has results.
source "$(dirname "${BASH_SOURCE[0]}")/nspHost.sh"

usage() {
    echo "Usage: listSim.sh [-c CONTAINER] [-n NUMBER]"
    echo "List the latest experiments in storage."
    echo " -c, --container CONTAINER: name or id of the container (default: the newest running NSP container)"
    echo " -n NUMBER: how many experiments to list (default: 10)"
    echo " -h, --help: show this help message"
}

container=
n=10
while (( $# > 0 )); do
    case $1 in
        -c | --container) nsp_need_value "$1" $#; container=$2; shift 2 ;;
        -n) nsp_need_value "$1" $#; n=$2; shift 2 ;;
        -h | --help) usage; exit 0 ;;
        *) usage >&2; exit 1 ;;
    esac
done

nsp_check_count "$n" -n
container=$(nsp_container "$container") || exit 1
docker exec "$container" listSim.sh -n "$n"
