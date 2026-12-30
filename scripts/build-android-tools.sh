#!/usr/bin/env bash

# Build Android's image tools for Linux, each as one static file, from only the Android projects they need.

# build/envsetup.sh reads unset variables, so nounset stays off.
set -eo pipefail

RETRY=$(cd "$(dirname "$0")" && pwd)/retry.sh
PATCHES=$(cd "$(dirname "$0")/../patches" && pwd)
readonly RETRY PATCHES
readonly GERRIT=https://android.googlesource.com
readonly TAG=android-16.0.0_r1
readonly PRODUCT=aosp_arm64-bp2a-userdebug
readonly CLANG=clang-r547379
readonly RUST=1.83.0

if [[ $* == --release-name ]]; then
    echo "${TAG}"
    exit
fi

if (($# != 4)) || [[ $4 != arm64 && $4 != x86_64 ]]; then
    echo "usage: build-android-tools.sh TREE OUTPUT JOBS arm64|x86_64 | --release-name" >&2
    exit 2
fi

mkdir -p "$1" "$2"
TREE=$(cd "$1" && pwd)
OUTPUT=$(cd "$2" && pwd)
readonly TREE OUTPUT
readonly JOBS=$3
readonly ARCH=$4

# Program name and its module in the Android tree.
declare -rA TOOLS=(
    [aapt2]=frameworks/base/tools/aapt2/aapt2
    [dex2oat]=art/dex2oat/dex2oats
    [dexdump]=art/dexdump/dexdump
    [fec]=system/extras/verity/fec/fec
    [lpdump]=system/extras/partition_tools/lpdump
    [lpmake]=system/extras/partition_tools/lpmake
    [lpunpack]=system/extras/partition_tools/lpunpack
    [oatdump]=art/oatdump/oatdumps
    [profman]=art/profman/profmans
    [zipalign]=build/make/tools/zipalign/zipalign
)

readonly -a PROJECTS=(
    # Build system
    build/bazel
    build/bazel_common_rules
    build/blueprint
    build/make
    build/pesto
    build/release
    build/soong
    external/go-cmp
    external/golang-protobuf
    external/sqlite
    external/starlark-go
    prebuilts/build-tools
    prebuilts/gcc/linux-x86/host/x86_64-linux-glibc2.17-4.8
    prebuilts/go/linux-x86
    prebuilts/jdk/jdk21
    toolchain/pgo-profiles

    # Named by the product's system image, which is described but not built
    external/avb
    external/e2fsprogs
    external/pcre
    external/selinux

    # Android's C library
    bionic
    external/arm-optimized-routines
    external/gwp_asan
    external/libcxx
    external/libcxxabi
    external/llvm-libc
    external/scudo

    # The tools and what they link
    art
    external/boringssl
    external/cpu_features
    external/dlmalloc
    external/expat
    external/fec
    external/fmtlib
    external/googletest
    external/icu
    external/jsoncpp
    external/libcap
    external/libpng
    external/lz4
    external/lzma
    external/oj-libjdwp
    external/protobuf
    external/rust/android-crates-io
    external/rust/cxx
    external/squashfs-tools
    external/tinyxml2
    external/vixl
    external/zlib
    external/zopfli
    external/zstd
    libcore
    libnativehelper
    packages/modules/common
    system/apex
    system/core
    system/extras
    system/incremental_delivery
    system/libbase
    system/libprocinfo
    system/libziparchive
    system/logging
    system/memory/libmeminfo
    system/sepolicy
    system/tools/aidl
    system/tools/xsdc
    system/unwinding
    test/app_compat/csuite
)

step() {
    echo "== $1"
    df -h "${TREE}" | tail -n 1
}

fetch_projects() {
    if [[ ! -x ${TREE}/.bin/repo ]]; then
        mkdir -p "${TREE}/.bin"
        "${RETRY}" curl -fsSL https://storage.googleapis.com/git-repo-downloads/repo \
            -o "${TREE}/.bin/repo"
        chmod +x "${TREE}/.bin/repo"
    fi

    cd "${TREE}"
    "${RETRY}" .bin/repo init --quiet \
        --manifest-url "${GERRIT}/platform/manifest" --manifest-branch "${TAG}" \
        --depth=1 --partial-clone --clone-filter=blob:none \
        --no-clone-bundle --no-tags < /dev/null
    "${RETRY}" .bin/repo sync --quiet --current-branch --no-tags --retry-fetches=5 \
        --jobs="${JOBS}" "${PROJECTS[@]}"
}

# Fetch only the named files of a project that is too large to fetch whole.
fetch_part() {
    local path=$1
    shift

    if [[ ! -e ${TREE}/${path}/.git ]]; then
        "${RETRY}" git clone --quiet --filter=blob:none --no-checkout --depth=1 \
            --branch "${TAG}" "${GERRIT}/platform/${path}" "${TREE}/${path}"
    fi
    git -C "${TREE}/${path}" sparse-checkout set --no-cone "$@"
    # With a partial clone, this downloads the files.
    "${RETRY}" git -C "${TREE}/${path}" -c advice.detachedHead=false checkout --quiet "${TAG}"
}

# Undo an earlier run's patch first, so a kept tree builds again.
apply_patch() {
    git -C "${TREE}/$1" checkout --quiet -- .
    git -C "${TREE}/$1" apply "${PATCHES}/$2"
}

step "Fetching the source"
fetch_projects

fetch_part prebuilts/clang/host/linux-x86 \
    '/Android.bp' '/soong/**' \
    "/${CLANG}/bin/**" "/${CLANG}/include/**" \
    "/${CLANG}/lib/libxml2.so*" "/${CLANG}/lib/clang/**" \
    "/${CLANG}/lib/x86_64-unknown-linux-gnu/**" \
    "/${CLANG}/android_libc++/platform/**" \
    "/${CLANG}/android_libc++/platform_noexcept/**"

fetch_part prebuilts/rust \
    '/Android.bp' '/soong/**' \
    "/linux-x86/${RUST}/bin/**" "/linux-x86/${RUST}/lib/*.so*" \
    "/linux-x86/${RUST}/lib64/**" "/linux-x86/${RUST}/libexec/**" \
    "/linux-x86/${RUST}/lib/rustlib/src/**" \
    "/linux-x86/${RUST}/lib/rustlib/i686-unknown-linux-gnu/**" \
    "/linux-x86/${RUST}/lib/rustlib/x86_64-unknown-linux-gnu/**"

fetch_part prebuilts/sdk '/Android.bp' '/*/finalized-flags.txt' '/*/*/api/*.txt'
fetch_part external/compiler-rt '/lib/cfi/cfi_blocklist.txt'
fetch_part frameworks/base '/NOTICE' '/cmds/idmap2/**' '/libs/androidfw/**' \
    '/tools/aapt2/**' '!/tools/aapt2/integration-tests/**'
# Its Android.bp names the folder libs/binder, which must exist.
fetch_part frameworks/native '/Android.bp' '/NOTICE' '/aidl/**' '/include/**' '/include_sensor/**' '/libs/binder/OWNERS'

# The product lists these old library versions, and the build checks that their folders exist.
for version in 30 31 32 33 34; do
    fetch_part "prebuilts/vndk/v${version}" '/Android.bp' '/*/Android.bp'
done

# Google builds only dex2oat and oatdump as one static file each.
apply_patch art art.patch
apply_patch frameworks/base frameworks-base.patch
apply_patch build/make build-make.patch
apply_patch system/extras system-extras.patch

# Android links its demangler only for phones; static Linux programs need it too.
apply_patch build/soong build-soong.patch
apply_patch prebuilts/clang/host/linux-x86 prebuilts-clang.patch

step "Building"
cd "${TREE}"
export ALLOW_MISSING_DEPENDENCIES=true
export WITH_DEXPREOPT=false
export HOST_CROSS_OS=linux_bionic
export HOST_CROSS_ARCH="${ARCH}"

module_output() {
    echo "out/soong/.intermediates/$1/linux_bionic_${ARCH}/${1##*/}"
}

targets=()
for module in "${TOOLS[@]}"; do
    targets+=("$(module_output "${module}")")
done

# shellcheck source=/dev/null
source build/envsetup.sh
lunch "${PRODUCT}"
# -k shows all errors of a run, not only the first.
m -k -j"${JOBS}" --soong-only "${targets[@]}"

step "Collecting the programs"
for tool in "${!TOOLS[@]}"; do
    "prebuilts/clang/host/linux-x86/${CLANG}/bin/llvm-strip" \
        -o "${OUTPUT}/${tool}" "$(module_output "${TOOLS[${tool}]}")"
done
install -m 0755 external/avb/avbtool.py "${OUTPUT}/avbtool"
for project in "${PROJECTS[@]}" frameworks/base frameworks/native; do
    case ${project} in
        build/* | prebuilts/* | toolchain/* | test/*) continue ;;
    esac
    find "${project}" -maxdepth 1 -type f \
        \( -name 'NOTICE*' -o -name 'LICENSE*' -o -name 'COPYING*' \) \
        -exec install -D -m 0644 -t "${OUTPUT}/licenses/${project}" {} +
done
echo "${TAG}" > "${OUTPUT}/SOURCE"
ls -l "${OUTPUT}"
step "Done"
