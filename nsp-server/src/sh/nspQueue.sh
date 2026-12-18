#!/usr/bin/env bash
# nspQueue.sh: parse and validate one line of an NSP simulation queue.
#
# Source this file. It defines the functions and constants below and has no
# other effect.
#
# A queue line has the form
#
#     runSim.sh --option value [--option value ...] [;]
#
# The line is split into words without shell evaluation: no quoting, globbing,
# command substitution or variable expansion takes place. Every option must be
# one of the thirteen runSim.sh options, given at most once and followed by a
# value that passes the rule for that option. --simulator and --modelName are
# required.
#
# runSim.sh validates its own arguments with nsp_queue_parse_args, so a queue
# line and a direct call follow the same rules.

NSP_QUEUE_MAX_COLUMN_DEPTH=1000
NSP_QUEUE_MAX_RETINA=1024
NSP_QUEUE_MAX_NODES=256

# Character sets are spelled out instead of written as ranges such as A-Z,
# because what a range matches depends on the locale.
_NSP_QUEUE_RE_NAME='^[ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-]{1,64}$'
_NSP_QUEUE_RE_LABEL='^[ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._-]{1,64}$'
_NSP_QUEUE_RE_NUMBER='^([0123456789]+([.][0123456789]*)?|[.][0123456789]+)([eE][-+]?[0123456789]{1,3})?$'
_NSP_QUEUE_RE_INTEGER='^[123456789][0123456789]{0,8}$'

# nsp_queue_parse_line LINE
#
# Returns 0 when LINE is valid and sets the array NSP_QUEUE_ARGS to the words
# to pass to runSim.sh, in the order given, and the associative array
# NSP_QUEUE_VALUES to the value of each option given. Returns 1 when LINE is
# rejected and sets NSP_QUEUE_ERROR to the reason. Returns 2 when LINE is empty
# or a comment. When NSP_KNOWN_MODELS holds a space-separated list of model
# names, the value of --modelName must be one of them.
nsp_queue_parse_line() {
    local line=$1
    local IFS=$' \t'
    local -a words

    NSP_QUEUE_ARGS=()
    declare -gA NSP_QUEUE_VALUES=()
    NSP_QUEUE_ERROR=

    line=${line//$'\r'/}
    line=${line#"${line%%[![:space:]]*}"}
    line=${line%"${line##*[![:space:]]}"}
    if [[ -z $line || $line == '#'* ]]; then
        return 2
    fi
    line=${line%;}

    read -r -a words <<< "$line"

    if [[ ${words[0]} != runSim.sh ]]; then
        _nsp_queue_reject "a queue line must start with runSim.sh"
        return 1
    fi
    nsp_queue_parse_args "${words[@]:1}"
}

# nsp_queue_parse_args [--option value ...]
#
# Validates the arguments of runSim.sh by the same rules as a queue line.
# Returns 0 and sets NSP_QUEUE_ARGS and NSP_QUEUE_VALUES, or returns 1 and sets
# NSP_QUEUE_ERROR. A value that contains a space is rejected like any other
# character outside the rule for its option.
nsp_queue_parse_args() {
    local -a words=("$@")
    local i name value required

    NSP_QUEUE_ARGS=()
    declare -gA NSP_QUEUE_VALUES=()
    NSP_QUEUE_ERROR=

    for (( i = 0; i < ${#words[@]}; i += 2 )); do
        if [[ ${words[i]} != --* ]]; then
            _nsp_queue_reject "expected an option, found '${words[i]}'"
            return 1
        fi
        name=${words[i]#--}
        if ! _nsp_queue_is_option "$name"; then
            _nsp_queue_reject "unknown option --$name"
            return 1
        fi
        if [[ -n ${NSP_QUEUE_VALUES[$name]+set} ]]; then
            _nsp_queue_reject "option --$name is given more than once"
            return 1
        fi
        if (( i + 1 >= ${#words[@]} )); then
            _nsp_queue_reject "option --$name has no value"
            return 1
        fi
        value=${words[i + 1]}
        if ! _nsp_queue_check_value "$name" "$value"; then
            return 1
        fi
        NSP_QUEUE_VALUES[$name]=$value
        NSP_QUEUE_ARGS+=("--$name" "$value")
    done

    for required in simulator modelName; do
        if [[ -z ${NSP_QUEUE_VALUES[$required]+set} ]]; then
            _nsp_queue_reject "required option --$required is missing"
            return 1
        fi
    done
    return 0
}

_nsp_queue_reject() {
    # shellcheck disable=SC2034  # read by the scripts that source this file
    NSP_QUEUE_ERROR=$1
    NSP_QUEUE_ARGS=()
    NSP_QUEUE_VALUES=()
}

_nsp_queue_is_option() {
    case $1 in
        simulator | modelName | simSuffix | simDesc | simTimeStepInSec | simTime | \
            columnDepth | synapticProbability | retX | retY | parallelMode | numNodes | modelInput)
            return 0
            ;;
    esac
    return 1
}

_nsp_queue_check_value() {
    local name=$1 value=$2
    case $name in
        simulator)
            if [[ $value == genesis || $value == pgenesis ]]; then
                return 0
            fi
            _nsp_queue_reject "--simulator must be genesis or pgenesis"
            ;;
        modelName)
            if [[ ! $value =~ $_NSP_QUEUE_RE_NAME ]]; then
                _nsp_queue_reject "--modelName may contain only letters, digits, _ and -, 1 to 64 characters"
            elif [[ -n ${NSP_KNOWN_MODELS:-} ]] && ! _nsp_queue_is_known_model "$value"; then
                _nsp_queue_reject "--modelName $value is not in the model store"
            else
                return 0
            fi
            ;;
        simSuffix | simDesc)
            if [[ $value =~ $_NSP_QUEUE_RE_LABEL ]]; then
                return 0
            fi
            _nsp_queue_reject "--$name may contain only letters, digits, ., _ and -, 1 to 64 characters"
            ;;
        simTimeStepInSec | simTime | synapticProbability)
            if [[ ! $value =~ $_NSP_QUEUE_RE_NUMBER || ${value%%[eE]*} != *[123456789]* ]]; then
                _nsp_queue_reject "--$name must be a positive decimal number"
            elif [[ $name == synapticProbability ]] &&
                ! LC_ALL=C awk -v v="$value" 'BEGIN { exit !(v + 0 <= 1) }'; then
                _nsp_queue_reject "--synapticProbability must be at most 1"
            else
                return 0
            fi
            ;;
        columnDepth)
            _nsp_queue_check_integer "$name" "$value" "$NSP_QUEUE_MAX_COLUMN_DEPTH" && return 0
            ;;
        retX | retY)
            _nsp_queue_check_integer "$name" "$value" "$NSP_QUEUE_MAX_RETINA" && return 0
            ;;
        numNodes)
            _nsp_queue_check_integer "$name" "$value" "$NSP_QUEUE_MAX_NODES" && return 0
            ;;
        parallelMode)
            if [[ $value == 0 || $value == 1 ]]; then
                return 0
            fi
            _nsp_queue_reject "--parallelMode must be 0 or 1"
            ;;
        modelInput)
            if [[ $value =~ $_NSP_QUEUE_RE_NAME ]]; then
                return 0
            fi
            _nsp_queue_reject "--modelInput may contain only letters, digits, _ and -, 1 to 64 characters"
            ;;
    esac
    return 1
}

_nsp_queue_check_integer() {
    local name=$1 value=$2 max=$3
    if [[ ! $value =~ $_NSP_QUEUE_RE_INTEGER ]]; then
        _nsp_queue_reject "--$name must be a positive integer"
        return 1
    fi
    if (( value > max )); then
        _nsp_queue_reject "--$name must be at most $max"
        return 1
    fi
    return 0
}

_nsp_queue_is_known_model() {
    local -a known
    local model
    read -r -a known <<< "$NSP_KNOWN_MODELS"
    for model in "${known[@]}"; do
        if [[ $model == "$1" ]]; then
            return 0
        fi
    done
    return 1
}
