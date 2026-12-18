#!/usr/bin/env bash
# runSimRemotely.sh: store a queue file as the remote queue in S3.
source "$(dirname "${BASH_SOURCE[0]}")/nspHost.sh"

usage() {
    echo "Usage: runSimRemotely.sh [-c CONTAINER] [-f QUEUE_FILE]"
    echo "Check every line of a queue file and store it as the remote queue in S3, where the"
    echo "NSP containers in the cloud take their simulations from. Needs nsp_storage=s3."
    echo " -c, --container CONTAINER: name or id of the container (default: the newest running NSP container)"
    echo " -f, --file QUEUE_FILE: the queue (default: nsp-queues/remoteNspQueue.nsp in the repository root)"
    echo " -h, --help: show this help message"
}

container=
file=$NSP_ROOT/nsp-queues/remoteNspQueue.nsp
while (( $# > 0 )); do
    case $1 in
        -c | --container) nsp_need_value "$1" $#; container=$2; shift 2 ;;
        -f | --file) nsp_need_value "$1" $#; file=$2; shift 2 ;;
        -h | --help) usage; exit 0 ;;
        *) usage >&2; exit 1 ;;
    esac
done

nsp_config_load
nsp_require_s3
[[ -f $file ]] || nsp_fail "queue file $file not found"
container=$(nsp_container "$container") || exit 1
docker exec -i "$container" putRemoteQueue.sh < "$file"
