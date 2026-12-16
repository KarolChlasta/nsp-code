#!/usr/bin/env bats
# Every sample queue shipped in nsp-queues/ must pass the queue parser.

load test_helper

setup() {
    # shellcheck source=../nsp-server/src/sh/nspQueue.sh
    source "$REPO_ROOT/nsp-server/src/sh/nspQueue.sh"
}

@test "every line of every sample queue is accepted" {
    local file line n rc
    local -a failures=()
    for file in "$REPO_ROOT"/nsp-queues/*.nsp; do
        n=0
        while IFS= read -r line || [[ -n $line ]]; do
            n=$(( n + 1 ))
            rc=0
            nsp_queue_parse_line "$line" || rc=$?
            if (( rc == 1 )); then
                failures+=("${file##*/}:$n: $NSP_QUEUE_ERROR")
            fi
        done < "$file"
    done
    if (( ${#failures[@]} > 0 )); then
        printf '%s\n' "${failures[@]}"
        return 1
    fi
}
