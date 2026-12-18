#!/usr/bin/env bats
# Tests for nsp-server/src/sh/nspModel.sh, which puts simulation values into model sources.

load test_helper

setup() {
    # shellcheck source=../nsp-server/src/sh/nspModel.sh
    source "$REPO_ROOT/nsp-server/src/sh/nspModel.sh"
    cd "$BATS_TEST_TMPDIR"
}

@test "maps the input patterns P, J, A, T and K to numbers as NSP 1.0 did" {
    [ "$(nsp_model_input_number P)" = 10 ]
    [ "$(nsp_model_input_number J)" = 11 ]
    [ "$(nsp_model_input_number A)" = 12 ]
    [ "$(nsp_model_input_number T)" = 13 ]
    [ "$(nsp_model_input_number K)" = 14 ]
    [ "$(nsp_model_input_number 0)" = 0 ]
    [ "$(nsp_model_input_number 7)" = 7 ]
}

@test "escapes slash, ampersand and backslash for sed" {
    [ "$(nsp_sed_escape 'a/b&c\d')" = 'a\/b\&c\\d' ]
    [ "$(nsp_sed_escape 'RetNet40')" = RetNet40 ]
}

@test "replaces every given variable and leaves other names alone" {
    printf '%s\n' 'x = $retX$ y = $retY$ again $retX$' 'name = "$modelName$"' 'keep $other$' > model.g
    nsp_substitute_variables model.g out.g retX=5 retY=8 modelName=RetNet40
    [ "$(sed -n 1p out.g)" = 'x = 5 y = 8 again 5' ]
    [ "$(sed -n 2p out.g)" = 'name = "RetNet40"' ]
    [ "$(sed -n 3p out.g)" = 'keep $other$' ]
}

@test "copies values with sed metacharacters literally" {
    printf '%s\n' 'value = $simDesc$' > model.g
    nsp_substitute_variables model.g out.g 'simDesc=a/b&c\d'
    [ "$(cat out.g)" = 'value = a/b&c\d' ]
}

@test "refuses a variable name that is not letters only" {
    printf '%s\n' 'value = $x$' > model.g
    run nsp_substitute_variables model.g out.g 'x.*=1'
    [ "$status" -eq 1 ]
    [[ $output == *"is not a variable name"* ]]
}
