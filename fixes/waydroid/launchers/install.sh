#!/bin/bash
# Makes Waydroid app launchers in the GNOME app grid open the app in the Waydroid window.
# See issues/waydroid-android.md ("App-grid launchers open nothing"). Run as your normal user.
#   bash install.sh            install
#   bash install.sh --undo     remove and restore Waydroid's own launcher commands
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
BIN="$HOME/.local/bin"
UNITS="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
APPS="${XDG_DATA_HOME:-$HOME/.local/share}/applications"

if [ "${1:-}" = --undo ]; then
    systemctl --user disable --now waydroid-fix-launchers.path waydroid-fix-launchers.service 2>/dev/null || true
    rm -f "$UNITS"/waydroid-fix-launchers.{path,service} "$BIN"/waydroid-{open-app,fix-launchers}
    systemctl --user daemon-reload
    sed -i "s|^Exec=$BIN/waydroid-open-app app |Exec=waydroid app |" "$APPS"/waydroid.*.desktop 2>/dev/null || true
    echo "Removed."; exit 0
fi

mkdir -p "$BIN" "$UNITS" "$APPS"
install -m 0755 "$HERE/waydroid-open-app" "$HERE/waydroid-fix-launchers" "$BIN/"
install -m 0644 "$HERE/waydroid-fix-launchers.path" "$HERE/waydroid-fix-launchers.service" "$UNITS/"
systemctl --user daemon-reload
systemctl --user enable --now waydroid-fix-launchers.path
systemctl --user enable waydroid-fix-launchers.service
"$BIN/waydroid-fix-launchers"
echo "Done: Android apps in the app grid now open in the Waydroid window."
