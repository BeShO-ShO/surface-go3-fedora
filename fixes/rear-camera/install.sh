#!/bin/bash
# Build and install a DKMS copy of ov8865 (rear camera): 30 fps above 1280x720 and fine gain steps.
# Run: sudo bash install.sh, then restart. The source is fetched from kernel.org for the running 7.3 kernel.
# Remove: sudo dkms remove ov8865-sgo3/1.0 --all && sudo rm -r /usr/src/ov8865-sgo3-1.0 && sudo depmod -a
set -e
NAME=ov8865-sgo3; V=1.0; SRC=/usr/src/$NAME-$V
TAG=${1:-v$(uname -r | cut -d- -f1)}
case "$TAG" in v7.3|v7.3.*) ;; *) echo "Made for kernel 7.3, not $TAG"; exit 1;; esac
here=$(dirname "$(readlink -f "$0")")
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

command -v dkms >/dev/null || dnf install -y dkms kernel-devel-matched gcc patch
curl -fsSL -o "$tmp/ov8865.c" "https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git/plain/drivers/media/i2c/ov8865.c?h=$TAG"
patch -d "$tmp" -p1 < "$here/ov8865.patch"
cp "$here/Makefile" "$here/dkms.conf" "$tmp/"

dkms remove $NAME/$V --all 2>/dev/null || true
rm -rf "$SRC"; mkdir -p "$SRC"; cp "$tmp"/{ov8865.c,Makefile,dkms.conf} "$SRC/"
dkms add $NAME/$V && dkms build $NAME/$V && dkms install $NAME/$V
modinfo ov8865 | grep -E '^(filename|signer)'
echo "Restart to load it."
