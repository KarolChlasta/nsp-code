#!/usr/bin/env bash
# Test stub for runSim.sh: appends its arguments, as one line, to $NSP_TEST_CALLS.
printf '%s\n' "$*" >> "$NSP_TEST_CALLS"
