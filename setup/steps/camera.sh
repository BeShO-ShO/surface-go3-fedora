#!/bin/bash
# Full-resolution photo launcher for the Surface Go 3 cameras (rear 3200x1800 with its own focus
# sweep, front 2560x1080). On stock Fedora, camera apps only get 1280x720 through PipeWire. See issues/cameras.md.
set -euo pipefail
source "$(dirname "$0")/../lib.sh"

say "Camera photo launcher"
dnf_install libcamera-gstreamer v4l-utils ImageMagick bubblewrap gstreamer1-plugins-good
mkdir -p "$HOME/.local/bin" "${XDG_DATA_HOME:-$HOME/.local/share}/applications"
install -m 0755 "$SETUP_DIR/camera/surface-photo" "$HOME/.local/bin/surface-photo"
for w in front rear; do
    sed "s#@HOME@#$HOME#g" "$SETUP_DIR/camera/surface-photo-$w.desktop" \
        > "${XDG_DATA_HOME:-$HOME/.local/share}/applications/surface-photo-$w.desktop"
done
update-desktop-database "${XDG_DATA_HOME:-$HOME/.local/share}/applications" 2>/dev/null || true
info "App grid: 'Front Full-res Photo' / 'Rear Full-res Photo'. Long-press for 'Calibrate colours'"
info "(aim at a plain white surface) to build the colour/vignette correction for this unit."
