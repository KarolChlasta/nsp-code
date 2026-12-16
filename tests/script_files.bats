#!/usr/bin/env bats
# Shell scripts must be stored with Unix line endings and the executable bit,
# or they cannot run on Linux, neither in the image nor on the host.

load test_helper

@test "every shell script is stored with Unix line endings" {
    local offending
    offending=$(git -C "$REPO_ROOT" ls-files --eol -- '*.sh' |
        awk '$1 != "i/lf" && $1 != "i/none" { print $NF }')
    if [[ -n $offending ]]; then
        printf 'not stored with LF: %s\n' $offending
        return 1
    fi
}

@test "every shell script is executable" {
    local offending
    offending=$(git -C "$REPO_ROOT" ls-files -s -- '*.sh' | awk '$1 != "100755" { print $NF }')
    if [[ -n $offending ]]; then
        printf 'not executable: %s\n' $offending
        return 1
    fi
}
