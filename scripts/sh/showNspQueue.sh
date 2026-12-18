#!/usr/bin/env bash
# showNspQueue.sh: show the local queue of an NSP container, or the remote queue.
source "$(dirname "${BASH_SOURCE[0]}")/nspHost.sh"

usage() {
    echo "Usage: showNspQueue.sh [-l | -r] [-c CONTAINER]"
    echo "Show the local queue of an NSP container (default), or the remote queue in S3."
    echo " -l, --local: the local queue of the container"
    echo " -r, --remote: the remote queue in S3; needs nsp_storage=s3"
    echo " -c, --container CONTAINER: name or id of the container (default: the newest running NSP container)"
    echo " -h, --help: show this help message"
}

container=
remote=0
while (( $# > 0 )); do
    case $1 in
        -l | --local) remote=0; shift ;;
        -r | --remote) remote=1; shift ;;
        -c | --container) nsp_need_value "$1" $#; container=$2; shift 2 ;;
        -h | --help) usage; exit 0 ;;
        *) usage >&2; exit 1 ;;
    esac
done

if (( remote )); then
    nsp_config_load
    nsp_require_s3
    container=$(nsp_container "$container") || exit 1
    docker exec "$container" showQueue.sh --remote
else
    container=$(nsp_container "$container") || exit 1
    docker exec -w /nsp/work "$container" showQueue.sh
fi
