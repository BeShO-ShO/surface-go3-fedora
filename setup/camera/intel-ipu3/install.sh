#!/bin/bash
# Better cameras for the Surface Go 3: pkarnakov/surface-go-ipu3-camera (Intel's image processing
# with the Windows tuning) at a fixed commit, plus the patches next to this script. See README.md.
# SPDX-License-Identifier: MIT
#   ./install.sh [directory]     default: ~/src/surface-go-ipu3-camera
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEST="${1:-$HOME/src/surface-go-ipu3-camera}"
COMMIT=0b56fde4e445c2e3f25beacd78c7ffd13e9c20e8

[ "$(rpm -E %fedora)" = 45 ] || { echo "Only for Fedora 45: it replaces Fedora 45's libcamera 0.7.2."; exit 1; }
if [ -e "$DEST" ]; then echo "$DEST exists already: move it away, or give another directory."; exit 1; fi
free=$(df --output=avail -BG "$(dirname "$DEST")" 2>/dev/null | tail -1 | tr -dc 0-9 || true)
[ "${free:-0}" -ge 12 ] || { echo "Needs about 12 GB free where $DEST goes (now: ${free:-?} GB)."; exit 1; }
for c in git podman curl unzip sfdisk debugfs python3 gcc make; do
    command -v "$c" >/dev/null || { echo "Missing: $c"; exit 1; }
done

git clone https://github.com/pkarnakov/surface-go-ipu3-camera.git "$DEST"
cd "$DEST"
git checkout -q "$COMMIT"
git apply "$HERE/patches/scripts.patch"
cp "$HERE"/patches/0002-*.patch patches/ipu3-ipa/
cp "$HERE"/patches/010[4-6]-*.patch patches/libcamera/

./fetch-blobs.sh          # 2.5 GB: Microsoft's driver package, a ChromeOS recovery image
./build-libcamera.sh
./build-ipa.sh
./install-libcamera.sh    # asks for the password; locks libcamera's version
./install-ipa.sh
echo "Done. Chrome also needs chrome://flags/#enable-webrtc-pipewire-camera set to Enabled."
