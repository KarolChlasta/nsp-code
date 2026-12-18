#!/usr/bin/env bash
# nspHost.sh: settings and helpers shared by the NSP host scripts. Source it.
#
# The scripts work from any folder: NSP_ROOT, the root of the repository, is
# found from the location of this file. By default the configuration is
# NSP_ROOT/config.nsp (NSP_CONFIG overrides it), the models are in
# NSP_ROOT/nsp-model and the results in NSP_ROOT/nsp-data.
#
# Functions that print a value exit only their subshell when they fail, so call
# them as value=$(function ...) || exit 1.

NSP_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
NSP_SCRIPT=$(basename "$0")
NSP_IMAGE_REPO=karolchlasta/genesis-sim
NSP_CONTAINER_BASE=nsp_genesis
# The defaults below are read by the scripts that source this file.
# shellcheck disable=SC2034
NSP_DEFAULT_TAG=2
# shellcheck disable=SC2034
NSP_DEFAULT_MODELS_DIR=$NSP_ROOT/nsp-model
# shellcheck disable=SC2034
NSP_DEFAULT_DATA_DIR=$NSP_ROOT/nsp-data

# Character sets are spelled out instead of written as ranges, because what a
# range matches depends on the locale.
_NSP_HOST_RE_TAG='^[ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_][ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_.-]{0,127}$'
_NSP_HOST_RE_ID='^[ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_.-]{1,255}$'
_NSP_HOST_RE_COUNT='^[0123456789]{1,6}$'

# nsp_fail MESSAGE: print MESSAGE, prefixed with the script name, and exit 1.
nsp_fail() {
    echo "$NSP_SCRIPT: $*" >&2
    exit 1
}

# nsp_need_value OPTION COUNT: fail unless an option has a value after it;
# COUNT is $# at the option.
nsp_need_value() {
    if (( $2 < 2 )); then
        nsp_fail "$1 needs a value"
    fi
}

# nsp_config_load [FILE]: read the configuration into NSP_CONFIG_VALUES and set
# NSP_CONFIG_FILE to its absolute path. The file is read as KEY=VALUE lines, the
# format of docker run --env-file; it is never run as a script. Fails if the
# file is missing or still holds the AWS access key settings of NSP 1.0.
nsp_config_load() {
    local file=${1:-${NSP_CONFIG:-$NSP_ROOT/config.nsp}} line key
    if [[ ! -f $file ]]; then
        nsp_fail "$file not found. Copy config.nsp.example to config.nsp in $NSP_ROOT and edit it."
    fi
    NSP_CONFIG_FILE=$(cd "$(dirname "$file")" && pwd)/$(basename "$file")
    declare -gA NSP_CONFIG_VALUES=()
    while IFS= read -r line || [[ -n $line ]]; do
        line=${line%$'\r'}
        [[ $line == *=* && $line != '#'* ]] || continue
        key=${line%%=*}
        case $key in
            nsp_aws_access_key_id | nsp_aws_secret_access_key)
                nsp_fail "$file sets $key. NSP 2.0 takes AWS credentials from an AWS profile (nsp_aws_profile) or the standard AWS credential chain, not from config.nsp. Remove the nsp_aws_access_key_id and nsp_aws_secret_access_key lines; config.nsp.example shows the settings."
                ;;
        esac
        NSP_CONFIG_VALUES[$key]=${line#*=}
    done < "$file"
}

# nsp_setting KEY [DEFAULT]: print the value of KEY from the configuration, or
# DEFAULT when it is not set or empty.
nsp_setting() {
    local value=${NSP_CONFIG_VALUES[$1]:-}
    printf '%s\n' "${value:-${2:-}}"
}

# nsp_storage_mode: print local or s3, from nsp_storage. Fails on other values.
nsp_storage_mode() {
    local mode
    mode=$(nsp_setting nsp_storage local)
    case $mode in
        local | s3) printf '%s\n' "$mode" ;;
        *) nsp_fail "nsp_storage in $NSP_CONFIG_FILE must be local or s3, not '$mode'" ;;
    esac
}

# nsp_require_s3: fail unless the configuration chooses s3 storage.
nsp_require_s3() {
    local mode
    mode=$(nsp_storage_mode) || exit 1
    if [[ $mode != s3 ]]; then
        nsp_fail "this needs nsp_storage=s3 and nsp_s3_bucket in $NSP_CONFIG_FILE"
    fi
}

# nsp_image TAG: print the image name for TAG. Fails on a malformed tag.
nsp_image() {
    if [[ ! $1 =~ $_NSP_HOST_RE_TAG ]]; then
        nsp_fail "'$1' is not a valid image tag"
    fi
    printf '%s:%s\n' "$NSP_IMAGE_REPO" "$1"
}

# nsp_container [NAME]: print NAME, or the newest running NSP container. Fails
# when no NSP container is running.
nsp_container() {
    local container=${1:-}
    if [[ -z $container ]]; then
        container=$(docker ps -q --filter "name=$NSP_CONTAINER_BASE" --filter status=running | head -n 1)
    fi
    if [[ -z $container ]]; then
        nsp_fail "no NSP container is running. Start one with startNspContainer.sh."
    fi
    printf '%s\n' "$container"
}

# nsp_experiment_id EXPERIMENT: print the id of an experiment given as its id,
# as experiments/<id> or as an S3 URI, as runSim.sh prints them.
nsp_experiment_id() {
    local id=${1%/}
    id=${id##*/}
    if [[ ! $id =~ $_NSP_HOST_RE_ID || $id == . || $id == .. ]]; then
        nsp_fail "'$1' does not name an experiment"
    fi
    printf '%s\n' "$id"
}

# nsp_check_count VALUE OPTION: fail unless VALUE is a whole number.
nsp_check_count() {
    if [[ ! $1 =~ $_NSP_HOST_RE_COUNT ]]; then
        nsp_fail "$2 needs a whole number, not '$1'"
    fi
}
