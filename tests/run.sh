#!/usr/bin/env bash
# Run the NSP test suite with the copy of bats-core pinned in tests/bats.
# With no arguments, runs every *.bats file in tests/.
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
if [[ ! -x $here/bats/bin/bats ]]; then
    echo "bats-core is missing. Run: git submodule update --init tests/bats" >&2
    exit 1
fi
if (( $# == 0 )); then
    set -- "$here"
fi
exec "$here/bats/bin/bats" "$@"
