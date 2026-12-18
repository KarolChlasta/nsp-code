#!/usr/bin/env bash
# downloadSim.sh: get the files of an experiment into the data folder.
source "$(dirname "${BASH_SOURCE[0]}")/nspHost.sh"

usage() {
    echo "Usage: downloadSim.sh -u EXPERIMENT [-c CONTAINER] [-d DATA_DIR]"
    echo "Show where the files of an experiment are. In s3 mode, copy them from S3 first."
    echo " -u, --uri EXPERIMENT: the experiment as runSim.sh printed it: experiments/<id>, its S3 URI, or its id"
    echo " -c, --container CONTAINER: name or id of the container, for s3 mode (default: the newest running NSP container)"
    echo " -d, --data DIR: the data folder of the container (default: nsp-data in the repository root)"
    echo " -h, --help: show this help message"
}

experiment=
container=
data=$NSP_DEFAULT_DATA_DIR
while (( $# > 0 )); do
    case $1 in
        -u | --uri) nsp_need_value "$1" $#; experiment=$2; shift 2 ;;
        -c | --container) nsp_need_value "$1" $#; container=$2; shift 2 ;;
        -d | --data) nsp_need_value "$1" $#; data=$2; shift 2 ;;
        -h | --help) usage; exit 0 ;;
        *) usage >&2; exit 1 ;;
    esac
done

nsp_config_load
[[ -n $experiment ]] || { usage >&2; exit 1; }
id=$(nsp_experiment_id "$experiment") || exit 1
storage=$(nsp_storage_mode) || exit 1

if [[ $storage == s3 ]]; then
    container=$(nsp_container "$container") || exit 1
    docker exec "$container" mkdir -p /nsp/data/experiments || exit 1
    docker exec -w /nsp/data/experiments "$container" downloadSimS3.sh -u "$experiment" || exit 1
elif [[ ! -d $data/experiments/$id ]]; then
    nsp_fail "experiment $id not found in $data/experiments"
fi
echo "Experiment files: $data/experiments/$id"
