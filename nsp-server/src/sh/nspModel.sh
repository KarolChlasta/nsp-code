#!/usr/bin/env bash
# nspModel.sh: put the values of a simulation into the sources of a model.
#
# Source this file. A model source refers to a value as $name$, for example
# $columnDepth$. The twelve NSP variables are the runSim.sh options other than
# --simulator; models written for NSP 1.0 may also use $simulationTime$ and
# $simulationTimeStepInSec$, the earlier names of $simTime$ and
# $simTimeStepInSec$.

# nsp_model_input_number VALUE
#
# Prints the number a model uses for the input pattern VALUE: P, J, A, T and K
# become 10, 11, 12, 13 and 14, as in NSP 1.0; other characters stay.
nsp_model_input_number() {
    local value=$1
    value=${value//P/10}
    value=${value//J/11}
    value=${value//A/12}
    value=${value//T/13}
    value=${value//K/14}
    printf '%s\n' "$value"
}

# nsp_sed_escape TEXT: print TEXT escaped for the replacement part of a sed
# s/// command, so that /, & and \ in it are copied literally.
nsp_sed_escape() {
    printf '%s\n' "$1" | sed -e 's/[\/&\\]/\\&/g'
}

# nsp_substitute_variables SOURCE TARGET NAME=VALUE...
#
# Writes SOURCE to TARGET with every $NAME$ replaced by VALUE. NAME must consist
# of letters only. Names not given are left as they are.
nsp_substitute_variables() {
    local source=$1 target=$2 pair name value
    local -a script=()
    shift 2
    for pair in "$@"; do
        name=${pair%%=*}
        value=${pair#*=}
        if [[ ! $name =~ ^[ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]+$ ]]; then
            echo "nsp_substitute_variables: '$name' is not a variable name" >&2
            return 1
        fi
        script+=(-e "s/\\\$$name\\\$/$(nsp_sed_escape "$value")/g")
    done
    sed "${script[@]}" "$source" > "$target"
}
