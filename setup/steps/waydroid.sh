#!/bin/bash
# Waydroid with WayDroid-ATV Android 17 + Google Play (see issues/waydroid-android.md).
# Also makes app-grid launchers open the Waydroid window (fixes/waydroid/launchers).
# After it boots once: bash fixes/waydroid/tune-android.sh, then sign in to Play and certify the device.
set -euo pipefail
source "$(dirname "$0")/../lib.sh"

say "Waydroid Android 17 (downloads ~1.75 GB)"
bash "$FIXES/waydroid/install.sh"
