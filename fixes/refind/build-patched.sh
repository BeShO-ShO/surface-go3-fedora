#!/bin/bash
# Build Fedora's rEFInd (same source RPM and Fedora patches) plus show-default.patch:
# the OS that boots on timeout is marked (selection + "Boot <OS>" label) as soon as the menu
# appears, even with enable_touch. Stock rEFInd hides both until the first key or touch.
#   bash fixes/refind/build-patched.sh <out.efi>      (run as your user; needs gnu-efi-devel)
# See issues/refind-dual-boot.md. SPDX-License-Identifier: MIT
set -euo pipefail
out=$(realpath -m "${1:?usage: build-patched.sh <out.efi>}")
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
dnf download -y --source rEFInd </dev/null >/dev/null
rpm2cpio rEFInd-*.src.rpm | cpio -idm --quiet
ver=$(rpm -qp --qf '%{VERSION}' rEFInd-*.src.rpm 2>/dev/null)
tar xzf "refind-src-$ver.tar.gz"
cd "refind-$ver"
# Fedora's own patches, in spec order
for p in $(awk '/^Patch[0-9]*:/{print $2}' ../rEFInd.spec); do patch -p1 -s < "../$p"; done
patch -p1 < "$here/show-default.patch"
make -s GNUEFILIB=/usr/lib EFILIB=/usr/lib EFICRT0=/usr/lib LIBDIR=/usr/lib64 gnuefi >build.log 2>&1 ||
    { tail -20 build.log; exit 1; }
cp refind/refind_x64.efi "$out"
echo "built $out (rEFInd $ver + show-default.patch)"
