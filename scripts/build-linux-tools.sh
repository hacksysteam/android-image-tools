#!/usr/bin/env bash

# Build the file system, compression and device tree tools for this machine, each as one static file.
# Run it on Alpine Linux: programs made with glibc still load libraries from the machine they run on.

set -euo pipefail

declare -rA VERSIONS=(
    ["dtc"]=1.8.1
    ["e2fsprogs"]=1.47.4
    ["erofs-utils"]=1.9.4
    ["f2fs-tools"]=1.17.0
    ["lz4"]=1.12.0
    ["xz"]=5.8.5
)
declare -rA SOURCES=(
    ["dtc"]=https://git.kernel.org/pub/scm/utils/dtc/dtc.git
    ["e2fsprogs"]=https://git.kernel.org/pub/scm/fs/ext2/e2fsprogs.git
    ["erofs-utils"]=https://git.kernel.org/pub/scm/linux/kernel/git/xiang/erofs-utils.git
    ["f2fs-tools"]=https://git.kernel.org/pub/scm/linux/kernel/git/jaegeuk/f2fs-tools.git
    ["lz4"]=https://github.com/lz4/lz4
    ["xz"]=https://github.com/tukaani-project/xz
)
# Releases without a version tag; all others are tagged v<version>.
declare -rA COMMITS=(
    ["f2fs-tools"]=83fd39a184df96db5def895ddc55bf68e720ef76
)

if [[ $* == --versions ]]; then
    for project in "${!VERSIONS[@]}"; do
        echo "${project} ${VERSIONS[${project}]}"
    done | sort
    exit
fi

if (($# != 3)); then
    echo "usage: build-linux-tools.sh TREE OUTPUT JOBS | --versions" >&2
    exit 2
fi

mkdir -p "$1" "$2"
TREE=$(cd "$1" && pwd)
OUTPUT=$(cd "$2" && pwd)
RETRY=$(cd "$(dirname "$0")" && pwd)/retry.sh
readonly TREE OUTPUT RETRY
readonly JOBS=$3

# Fetch a project, enter its folder and keep its license.
enter() {
    local project=$1

    echo "== ${project} ${VERSIONS[${project}]}"
    local revision=${COMMITS[${project}]:-refs/tags/v${VERSIONS[${project}]}}

    if [[ ! -d ${TREE}/${project}/.git ]]; then
        git init --quiet "${TREE}/${project}"
    fi
    "${RETRY}" git -C "${TREE}/${project}" fetch --quiet --depth 1 "${SOURCES[${project}]}" "${revision}"
    git -C "${TREE}/${project}" -c advice.detachedHead=false checkout --quiet --force FETCH_HEAD
    cd "${TREE}/${project}"
    find . -maxdepth 1 -type f \( -name 'COPYING*' -o -name 'LICENSE*' -o -name 'NOTICE*' -o -name 'GPL' \) \
        -exec install -D -m 0644 -t "${OUTPUT}/licenses/${project}" {} +
}

collect() {
    local program=$1
    local name=${2:-${program##*/}}

    strip -o "${OUTPUT}/${name}" "${program}"
}

enter dtc
make --silent -j"${JOBS}" STATIC_BUILD=1 NO_PYTHON=1 NO_YAML=1 dtc fdtget fdtput
collect dtc
collect fdtget
collect fdtput

enter lz4
make --silent -j"${JOBS}" -C lib liblz4.a
make --silent -j"${JOBS}" -C programs LDFLAGS=-static lz4
collect programs/lz4

enter xz
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF \
    -DCMAKE_EXE_LINKER_FLAGS=-static -DXZ_NLS=OFF -DXZ_DOC=OFF > /dev/null
cmake --build build --parallel "${JOBS}" --target xz > /dev/null
collect build/xz

enter e2fsprogs
# These two features need a newer kernel than some phones have.
sed -i 's/,metadata_csum_seed//; s/,orphan_file//' misc/mke2fs.conf.in
# With a settings folder that does not exist, mkfs.ext4 uses its built-in features on every machine.
# char is unsigned on ARM64, which would give images another directory hash flag than on x86_64.
./configure --quiet --sysconfdir=/nonexistent --disable-nls --disable-fuse2fs \
    --disable-uuidd --without-libarchive CFLAGS="-g -O2 -fsigned-char" LDFLAGS=-static > /dev/null
make --silent -j"${JOBS}" libs > /dev/null
make --silent -j"${JOBS}" -C misc mke2fs tune2fs > /dev/null
make --silent -j"${JOBS}" -C e2fsck e2fsck > /dev/null
make --silent -j"${JOBS}" -C debugfs debugfs > /dev/null
collect misc/mke2fs mkfs.ext4
collect misc/tune2fs
collect e2fsck/e2fsck
collect debugfs/debugfs

enter f2fs-tools
./autogen.sh > /dev/null 2>&1
./configure --quiet --disable-shared --enable-static LIBS=-lpcre2-8 > /dev/null
for part in lib mkfs fsck; do
    make --silent -j"${JOBS}" -C "${part}" LDFLAGS=-all-static > /dev/null
done
collect mkfs/mkfs.f2fs
collect fsck/fsck.f2fs sload.f2fs

enter erofs-utils
./autogen.sh > /dev/null 2>&1
./configure --quiet --disable-shared --enable-static --disable-fuse --enable-lz4 --enable-lzma --with-zlib \
    --without-libcurl --without-openssl --without-libxml2 --without-json-c --without-libnl3 \
    liblz4_CFLAGS="-I${TREE}/lz4/lib" liblz4_LIBS="-L${TREE}/lz4/lib -llz4" > /dev/null
make --silent -j"${JOBS}" -C lib > /dev/null
for part in fsck mkfs; do
    make --silent -j"${JOBS}" -C "${part}" LDFLAGS=-all-static > /dev/null
done
collect fsck/fsck.erofs
collect mkfs/mkfs.erofs

ls -l "${OUTPUT}"
