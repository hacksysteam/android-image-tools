#!/usr/bin/env bash

# Run a download command again after a pause when a server refuses it.

set -uo pipefail

for pause in ${RETRY_PAUSES-20 60 180}; do
    "$@" && exit
    echo "retry: '$1' failed, trying again in ${pause} seconds" >&2
    sleep "${pause}"
done
exec "$@"
