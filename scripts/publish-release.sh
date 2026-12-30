#!/usr/bin/env bash

# Publish the tested archives as a GitHub release.

set -euo pipefail

readonly FOLDER=${1:?usage: publish-release.sh FOLDER}

name=$(scripts/build-android-tools.sh --release-name)
commit=$(git rev-parse HEAD)
declare -A version
while read -r project number; do
    version["${project}"]=${number}
done < <(scripts/build-linux-tools.sh --versions)
archives=("${FOLDER}"/android-image-tools-linux-{arm64,x86_64}.zip)

{
    cat << NOTES
Built from <https://android.googlesource.com/platform/manifest/+/refs/tags/${name}>
with the small build changes in [patches](https://github.com/${GITHUB_REPOSITORY}/tree/${commit}/patches).

## Tools

| Source | Version | Tools |
|---|---|---|
| Android | ${name} | aapt2, avbtool, dex2oat, dexdump, fec, lpdump, lpmake, lpunpack, oatdump, profman, zipalign |
| smali | $(scripts/build-smali.sh --version) | smali, baksmali |
| e2fsprogs | ${version[e2fsprogs]} | mkfs.ext4, e2fsck, debugfs, tune2fs |
| f2fs-tools | ${version["f2fs-tools"]} | mkfs.f2fs, sload.f2fs |
| erofs-utils | ${version["erofs-utils"]} | mkfs.erofs, fsck.erofs |
| dtc | ${version[dtc]} | dtc, fdtget, fdtput |
| lz4 | ${version[lz4]} | lz4 |
| xz | ${version[xz]} | xz |

## Downloads

| File | SHA-256 |
|---|---|
NOTES
    for archive in "${archives[@]}"; do
        checksum=$(sha256sum "${archive}")
        file=${archive##*/}
        echo "| ${file} | \`${checksum%% *}\` |"
    done
} > notes.md

gh release create "${name}" "${archives[@]}" \
    --target "${commit}" --title "${name}" --notes-file notes.md
