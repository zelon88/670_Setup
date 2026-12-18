#!/bin/bash
# DKMS runs this before each build of nouveau-lut (PRE_BUILD in dkms.conf),
# in its build directory, with the target kernel as $1. It puts Ubuntu's own
# nouveau source for that kernel in ./nouveau and applies lut-off.patch.
#
# The source comes from src/Ubuntu-<version>.tar.gz when the kit had it
# (nouveau-lut.sh copies it), else from Ubuntu's kernel git at the tag
# Ubuntu-<version>, where <version> is the kernel's package version, e.g.
# 6.8.0-155.155 (a ~260 MB download). Ubuntu carries its own nouveau fixes,
# so building upstream's source would not match the kernel.
#
# On any failure ./nouveau is removed, so the build fails and the stock
# nouveau stays in use.
set -euo pipefail
REPO="https://git.launchpad.net/~ubuntu-kernel/ubuntu/+source/linux/+git/noble"
kver="${1:?usage: prebuild.sh KERNEL}"
cd "$(dirname "${BASH_SOURCE[0]}")"
export HOME="${HOME:-/root}"

rm -rf nouveau
tmp=""
fail() {
    echo "prebuild.sh: $*; the stock nouveau stays" >&2
    rm -rf nouveau ${tmp:+"$tmp"}
    exit 1
}
trap 'fail "a step failed (line $LINENO)"' ERR

version="$(dpkg-query -W -f='${Version}' "linux-modules-$kver" 2>/dev/null)" ||
    fail "no linux-modules-$kver package, so no Ubuntu version to fetch"
tag="Ubuntu-$version"

if [[ -f "src/$tag.tar.gz" ]]; then
    tar -xzf "src/$tag.tar.gz"
    echo "prebuild.sh: nouveau source $tag from the kit's copy"
else
    tmp="$(mktemp -d)"
    echo "prebuild.sh: fetching nouveau source $tag from Ubuntu's kernel git"
    git clone -q --depth 1 --no-checkout --branch "$tag" "$REPO" "$tmp/linux" ||
        fail "couldn't fetch $tag (network?)"
    git -C "$tmp/linux" sparse-checkout set --no-cone /drivers/gpu/drm/nouveau/
    git -C "$tmp/linux" checkout -q "$tag"
    mv "$tmp/linux/drivers/gpu/drm/nouveau" nouveau
    rm -rf "$tmp"
    tmp=""
fi
[[ -f nouveau/Kbuild && -f nouveau/dispnv50/head.c ]] || fail "$tag has no nouveau source"

patch -d nouveau -p5 --forward --batch --quiet < lut-off.patch ||
    fail "lut-off.patch doesn't apply to $tag"
grep -q 'nouveau-lut: a gamma ramp within one 8-bit step' nouveau/dispnv50/head.c ||
    fail "the patch didn't land in head.c"
trap - ERR
echo "prebuild.sh: $tag patched (lut-off.patch)"
