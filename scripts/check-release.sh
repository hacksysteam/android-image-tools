#!/usr/bin/env bash

# Print the release name, and whether a build is needed, as GitHub job outputs.

set -euo pipefail

readonly PUBLISH=${1:?usage: check-release.sh true|false}

name=$(scripts/build-android-tools.sh --release-name)
build=true

if [[ ${PUBLISH} == true ]]; then
    # An empty answer means "no such release"; a failed request stops the script.
    released=$(gh release list --limit 1000 --json tagName \
        --jq ".[] | select(.tagName == \"${name}\") | .tagName")
    if [[ -n ${released} ]]; then
        echo "::notice::${name} is already released; nothing to do." >&2
        build=false
    fi
fi

echo "name=${name}"
echo "build=${build}"
