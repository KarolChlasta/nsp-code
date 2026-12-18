#!/bin/bash
# Print an NSP debug message when nsp_debug is greater than zero.
if [[ -n ${nsp_debug:-} && $nsp_debug =~ ^[0-9]+$ ]] && (( nsp_debug > 0 )); then
    echo "NSP DEBUG> $*"
fi
