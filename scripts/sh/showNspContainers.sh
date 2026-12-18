#!/usr/bin/env bash
# showNspContainers.sh: list the NSP containers.
source "$(dirname "${BASH_SOURCE[0]}")/nspHost.sh"

case ${1:-} in
    '') ;;
    -h | --help)
        echo "Usage: showNspContainers.sh"
        echo "List the running and the stopped NSP containers."
        exit 0
        ;;
    *) echo "Usage: showNspContainers.sh" >&2; exit 1 ;;
esac

echo "Running containers:"
docker ps --filter "name=$NSP_CONTAINER_BASE"
echo "Stopped containers:"
docker ps --filter "name=$NSP_CONTAINER_BASE" --filter status=exited
