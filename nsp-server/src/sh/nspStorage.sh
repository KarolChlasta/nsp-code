#!/usr/bin/env bash
# nspStorage.sh: where NSP reads models and keeps experiments, statistics and queues.
#
# Source this file and call nsp_storage_init before any other function. The
# settings come from the environment, where config.nsp puts them:
#
#   nsp_storage      local (the default) or s3
#   nsp_s3_bucket    the bucket; required when nsp_storage is s3
#   nsp_s3_prefix    optional; a key prefix inside the bucket, such as lab/nsp
#   nsp_region       optional; exported as AWS_DEFAULT_REGION unless AWS_REGION
#                    or AWS_DEFAULT_REGION is already set
#   nsp_aws_profile  optional; exported as AWS_PROFILE unless it is already set
#
# Data is addressed by keys that are the same in both modes, such as
# experiments/<id>/results/<file> or requests/<file>. In local mode a key is a
# file under NSP_DATA_DIR (default /nsp/data); in s3 mode it is the object
# s3://BUCKET[/PREFIX]/KEY. Models are read from NSP_MODELS_DIR/<model>
# (default /nsp/models, for example a clone of nsp-model) in local mode, and
# from s3://BUCKET[/PREFIX]/models/genesis/<model>/ in s3 mode.
#
# Credentials for s3 mode come from the standard AWS credential chain; this
# file never reads or writes them.

_NSP_STORAGE_RE_BUCKET='^[abcdefghijklmnopqrstuvwxyz0123456789][abcdefghijklmnopqrstuvwxyz0123456789.-]{1,61}[abcdefghijklmnopqrstuvwxyz0123456789]$'
_NSP_STORAGE_RE_PART='^[ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._-]{1,128}$'

# nsp_storage_init
#
# Reads the settings above. Returns 0 and sets NSP_STORAGE_MODE to local or s3,
# or returns 1 and sets NSP_STORAGE_ERROR.
nsp_storage_init() {
    local prefix

    NSP_STORAGE_ERROR=
    NSP_STORAGE_MODE=${nsp_storage:-local}
    case $NSP_STORAGE_MODE in
        local)
            _NSP_DATA_ROOT=${NSP_DATA_DIR:-/nsp/data}
            _NSP_MODELS_ROOT=${NSP_MODELS_DIR:-/nsp/models}
            ;;
        s3)
            if [[ -z ${nsp_s3_bucket:-} ]]; then
                NSP_STORAGE_ERROR="nsp_s3_bucket must be set when nsp_storage is s3"
                return 1
            fi
            if [[ ! $nsp_s3_bucket =~ $_NSP_STORAGE_RE_BUCKET || $nsp_s3_bucket == *..* ]]; then
                NSP_STORAGE_ERROR="nsp_s3_bucket '$nsp_s3_bucket' is not a valid bucket name"
                return 1
            fi
            _NSP_DATA_ROOT="s3://$nsp_s3_bucket"
            prefix=${nsp_s3_prefix:-}
            prefix=${prefix%/}
            if [[ -n $prefix ]]; then
                if ! _nsp_storage_valid_key "$prefix"; then
                    NSP_STORAGE_ERROR="nsp_s3_prefix '$nsp_s3_prefix' may contain only letters, digits, ., _ and -, in parts separated by /"
                    return 1
                fi
                _NSP_DATA_ROOT+="/$prefix"
            fi
            _NSP_MODELS_ROOT="$_NSP_DATA_ROOT/models/genesis"
            if [[ -n ${nsp_region:-} && -z ${AWS_REGION:-} && -z ${AWS_DEFAULT_REGION:-} ]]; then
                export AWS_DEFAULT_REGION=$nsp_region
            fi
            if [[ -n ${nsp_aws_profile:-} && -z ${AWS_PROFILE:-} ]]; then
                export AWS_PROFILE=$nsp_aws_profile
            fi
            ;;
        *)
            NSP_STORAGE_ERROR="nsp_storage must be local or s3, not '$NSP_STORAGE_MODE'"
            return 1
            ;;
    esac
    return 0
}

# nsp_storage_location KEY: print where KEY is kept, a path or an s3:// URI.
nsp_storage_location() {
    _nsp_storage_check_key "$1" || return 1
    printf '%s/%s\n' "$_NSP_DATA_ROOT" "$1"
}

# nsp_storage_get KEY FILE: copy the object KEY to FILE. Returns 1 if KEY does not exist.
nsp_storage_get() {
    _nsp_storage_check_key "$1" || return 1
    _nsp_location_get "$_NSP_DATA_ROOT/$1" "$2"
}

# nsp_storage_put FILE KEY: copy FILE to the object KEY, replacing it.
nsp_storage_put() {
    _nsp_storage_check_key "$2" || return 1
    _nsp_location_put "$1" "$_NSP_DATA_ROOT/$2"
}

# nsp_storage_list KEY: print the names of the objects and folders directly
# under KEY, one per line, sorted. Prints nothing if KEY does not exist.
nsp_storage_list() {
    _nsp_storage_check_key "$1" || return 1
    _nsp_location_list "$_NSP_DATA_ROOT/$1" all
}

# nsp_storage_list_folders KEY: like nsp_storage_list, folders only.
nsp_storage_list_folders() {
    _nsp_storage_check_key "$1" || return 1
    _nsp_location_list "$_NSP_DATA_ROOT/$1" folders
}

# nsp_storage_get_folder KEY DIR: copy everything under KEY into the directory
# DIR, which is created if needed. Returns 1 if KEY holds nothing.
nsp_storage_get_folder() {
    _nsp_storage_check_key "$1" || return 1
    _nsp_location_get_folder "$_NSP_DATA_ROOT/$1" "$2"
}

# nsp_model_list: print the names of the models in the model store, sorted.
nsp_model_list() {
    _nsp_location_list "$_NSP_MODELS_ROOT" folders
}

# nsp_model_get MODEL DIR: copy the files of MODEL into the directory DIR.
# Returns 1 and sets NSP_STORAGE_ERROR if the model store has no such model.
nsp_model_get() {
    _nsp_storage_check_key "$1" || return 1
    if [[ $1 == */* ]]; then
        NSP_STORAGE_ERROR="'$1' is not a model name"
        return 1
    fi
    if ! _nsp_location_get_folder "$_NSP_MODELS_ROOT/$1" "$2"; then
        NSP_STORAGE_ERROR="model $1 is not in the model store, $_NSP_MODELS_ROOT"
        return 1
    fi
}

# nsp_model_put_all DIR: upload every model folder in DIR, such as a clone of
# nsp-model, to the model store. Only in s3 mode: in local mode models are read
# from NSP_MODELS_DIR directly.
nsp_model_put_all() {
    if [[ $NSP_STORAGE_MODE != s3 ]]; then
        NSP_STORAGE_ERROR="models are uploaded only in s3 mode; in local mode they are read from $_NSP_MODELS_ROOT"
        return 1
    fi
    aws s3 cp "$1" "$_NSP_MODELS_ROOT" --recursive --exclude "*.md" --exclude ".*" --only-show-errors
}

_nsp_storage_valid_key() {
    local part
    local -a parts
    [[ -n $1 && $1 != /* && $1 != */ && $1 != *//* ]] || return 1
    IFS=/ read -r -a parts <<< "$1"
    for part in "${parts[@]}"; do
        if [[ ! $part =~ $_NSP_STORAGE_RE_PART || $part == . || $part == .. ]]; then
            return 1
        fi
    done
    return 0
}

_nsp_storage_check_key() {
    if ! _nsp_storage_valid_key "$1"; then
        # shellcheck disable=SC2034  # read by the scripts that source this file
        NSP_STORAGE_ERROR="'$1' is not a valid storage key"
        return 1
    fi
}

_nsp_location_get() {
    if [[ $1 == s3://* ]]; then
        aws s3 cp "$1" "$2" --only-show-errors
    else
        [[ -f $1 ]] && cp -- "$1" "$2"
    fi
}

_nsp_location_put() {
    if [[ $2 == s3://* ]]; then
        aws s3 cp "$1" "$2" --only-show-errors
    else
        mkdir -p -- "${2%/*}" && cp -- "$1" "$2"
    fi
}

_nsp_location_list() {
    local entry
    if [[ $1 == s3://* ]]; then
        aws s3 ls "$1/" 2> /dev/null |
            awk -v kind="$2" '
                $1 == "PRE" { sub(/\/$/, "", $2); print $2; next }
                kind == "all" && NF >= 4 { print $4 }'
    else
        for entry in "$1"/*; do
            if [[ -d $entry || ($2 == all && -f $entry) ]]; then
                printf '%s\n' "${entry##*/}"
            fi
        done
    fi | LC_ALL=C sort
}

_nsp_location_get_folder() {
    if [[ -z $(_nsp_location_list "$1" all) ]]; then
        return 1
    fi
    mkdir -p -- "$2" || return 1
    if [[ $1 == s3://* ]]; then
        aws s3 cp "$1/" "$2" --recursive --only-show-errors
    else
        cp -R -- "$1/." "$2/"
    fi
}
