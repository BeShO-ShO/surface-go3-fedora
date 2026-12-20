#!/bin/bash
# Build and install a DKMS copy of hid-multitouch that neutralizes the Surface Go 3
# Type Cover (045e:09b5) touchpad's mode-set feature usages in report_fixup, i.e.
# before the first probe. Same bytes as the HID-BPF fix (linux-surface#2382), but it
# also covers the first bind after attaching the cover (keys dead ~22 s otherwise).
# 1.2: no feature fetches at probe, Input Mode only at probe/resume (not on every
# open/close or suspend): the cover mishandles control requests that overlap
# keyboard LED updates (touchpad dead after boot, "feature report did not match").
# Run: sudo bash install.sh [kernel-tag]   (source fetched for the running kernel)
# Remove: sudo dkms remove hid-multitouch-sgo3/1.2 --all && sudo rm -rf /usr/src/hid-multitouch-sgo3-1.2
set -e
NAME=hid-multitouch-sgo3; V=1.2; SRC=/usr/src/$NAME-$V
TAG=${1:-v$(uname -r | cut -d- -f1)}
BASE=https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git/plain/drivers/hid
here=$(dirname "$(readlink -f "$0")")
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

command -v dkms >/dev/null || dnf install -y dkms kernel-devel-matched gcc patch
for f in hid-multitouch.c hid-ids.h hid-haptic.h; do
  mkdir -p "$tmp/drivers/hid"; curl -fsSL -o "$tmp/drivers/hid/$f" "$BASE/$f?h=$TAG"
done
patch -d "$tmp" -p1 < "$here/sgo3-cover.patch"
for old in $(dkms status $NAME 2>/dev/null | cut -d, -f1 | sort -u); do dkms remove $old --all || true; done
rm -rf /usr/src/$NAME-*
rm -rf "$SRC"; mkdir -p "$SRC"
cp "$tmp"/drivers/hid/{hid-multitouch.c,hid-ids.h,hid-haptic.h} "$here/Makefile" "$here/dkms.conf" "$SRC/"
dkms add $NAME/$V && dkms build $NAME/$V && dkms install $NAME/$V
modinfo -k "$(uname -r)" hid-multitouch | grep -E '^(filename|signer)'
echo "Activate: sudo modprobe -r hid-multitouch && sudo modprobe hid-multitouch   (or reboot)"
