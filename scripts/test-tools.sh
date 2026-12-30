#!/usr/bin/env bash

# Check that every tool runs on this machine, and use the file tools once for real.

set -euo pipefail

TOOLS=$(cd "${1:?usage: test-tools.sh FOLDER}" && pwd)
readonly TOOLS
readonly -a ANDROID=(aapt2 dex2oat dexdump fec lpdump lpmake lpunpack oatdump profman zipalign)
readonly -a LINUX=(debugfs dtc e2fsck fdtget fdtput fsck.erofs lz4 mkfs.erofs mkfs.ext4 mkfs.f2fs sload.f2fs tune2fs xz)

for tool in "${ANDROID[@]}" "${LINUX[@]}"; do
    kind=$(file --brief "${TOOLS}/${tool}")
    echo "${tool}: ${kind}"
    [[ ${kind} == *"statically linked"* || ${kind} == *"static-pie linked"* ]]
done

for tool in "${ANDROID[@]}" fsck.erofs; do
    echo "== ${tool}"
    # Some tools end with an error code after printing their usage.
    text=$("${TOOLS}/${tool}" --help 2>&1) || true
    head -n 5 <<< "${text}"
    grep -qiE "usage|${tool}:? \[" <<< "${text}"
done

echo "== avbtool, smali, baksmali"
"${TOOLS}/avbtool" version
"${TOOLS}/smali" --version
"${TOOLS}/baksmali" --version

work=$(mktemp -d)
trap 'rm -rf "${work}"' EXIT
cd "${work}"
mkdir seed
echo content > seed/file

echo "== ext4"
truncate -s 64M ext4.img
"${TOOLS}/mkfs.ext4" -q -F -d seed ext4.img
"${TOOLS}/tune2fs" -m 0 ext4.img
"${TOOLS}/e2fsck" -f -n ext4.img
[[ $("${TOOLS}/debugfs" -R "cat /file" ext4.img 2> /dev/null) == content ]]
features=$("${TOOLS}/tune2fs" -l ext4.img)
[[ ${features} != *orphan_file* && ${features} != *metadata_csum_seed* && ${features} == *" signed_directory_hash"* ]]

echo "== f2fs"
truncate -s 128M f2fs.img
"${TOOLS}/mkfs.f2fs" -f -g android f2fs.img > /dev/null
"${TOOLS}/sload.f2fs" -f seed -t / f2fs.img | tail -n 1

echo "== erofs"
"${TOOLS}/mkfs.erofs" --quiet -zlz4hc erofs.img seed
"${TOOLS}/fsck.erofs" --extract=erofs erofs.img
cmp erofs/file seed/file

echo "== lz4 and xz"
for tool in lz4 xz; do
    "${TOOLS}/${tool}" -c seed/file > packed
    "${TOOLS}/${tool}" -d -c < packed | cmp - seed/file
done

echo "== device tree"
echo '/dts-v1/; / { node { value = "old"; }; };' > tree.dts
"${TOOLS}/dtc" -q -O dtb -o tree.dtb tree.dts
"${TOOLS}/fdtput" -t s tree.dtb /node value new
[[ $("${TOOLS}/fdtget" tree.dtb /node value) == new ]]

echo "== dex file"
printf '.class public LTest;\n.super Ljava/lang/Object;\n' > test.smali
"${TOOLS}/smali" assemble test.smali -o test.dex
"${TOOLS}/dexdump" test.dex | grep "LTest;"

echo "== APK"
echo '<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="test.app"/>' > AndroidManifest.xml
"${TOOLS}/aapt2" link --manifest AndroidManifest.xml -o test.apk
[[ $("${TOOLS}/aapt2" dump packagename test.apk) == test.app ]]

echo "All tools work."
