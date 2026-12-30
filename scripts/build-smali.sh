#!/usr/bin/env bash

# Build smali and baksmali from Google's source, each as one file that starts with Java.

set -euo pipefail

readonly VERSION=3.0.10

if [[ $* == --version ]]; then
    echo "${VERSION}"
    exit
fi

if (($# != 2)); then
    echo "usage: build-smali.sh TREE OUTPUT | --version" >&2
    exit 2
fi

readonly TREE=$1
mkdir -p "$2"
OUTPUT=$(cd "$2" && pwd)
RETRY=$(cd "$(dirname "$0")" && pwd)/retry.sh
readonly OUTPUT RETRY

if [[ ! -d ${TREE}/.git ]]; then
    "${RETRY}" git clone --quiet --depth 1 --branch "${VERSION}" \
        -c advice.detachedHead=false https://github.com/google/smali "${TREE}"
fi

cd "${TREE}"
# Gradle downloads its libraries while it builds.
"${RETRY}" ./gradlew --quiet --no-daemon :smali:fatJar :baksmali:fatJar

for tool in smali baksmali; do
    # Java ignores what stands before an archive, so two shell lines can start it.
    cat - "${tool}/build/libs/${tool}-${VERSION}-fat.jar" > "${OUTPUT}/${tool}" << 'START'
#!/bin/sh
exec java -jar "$0" "$@"
START
    chmod +x "${OUTPUT}/${tool}"
    "${OUTPUT}/${tool}" --version | head -n 1
done
install -D -m 0644 -t "${OUTPUT}/licenses/smali" LICENSE
