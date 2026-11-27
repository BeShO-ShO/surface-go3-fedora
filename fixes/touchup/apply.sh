#!/bin/bash
# Re-applies this repo's local TouchUp patches (run after installing or updating TouchUp):
#   dash-to-dock-v110.patch     dock reveal works with Dash to Dock v110 (upstream #39; TouchUp 1.7.1 only,
#                               fixed upstream in 1.7.2)
#   waydroid-bottom-edge.patch  bottom-edge swipes inside the Waydroid window go to Android
#   dash-to-dock-rotation.patch the swipe-up dock keeps working after screen rotation (TouchUp 1.7.2;
#                               Dash to Dock re-creates its docks on rotation)
#                               Also apply ../dash-to-dock/apply.sh (dock stuck visible after rotation).
# Patches that are already applied are skipped. Log out and back in afterwards (Wayland).
# Undo one: cd <extension dir> && git apply -R <patch>
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
EXT="$HOME/.local/share/gnome-shell/extensions/touchup@mityax"
[ -d "$EXT" ] || { echo "TouchUp is not installed in $EXT"; exit 1; }
cd "$EXT"
for p in dash-to-dock-v110.patch waydroid-bottom-edge.patch dash-to-dock-rotation.patch; do
    if [ $p = dash-to-dock-v110.patch ] && ! grep -q 'this\.dock\._show()' features/integrations/dashToDockIntegrationFeature.js; then
        echo "not needed: $p (fixed upstream in TouchUp 1.7.2)"
    elif git apply --reverse --check "$HERE/$p" 2>/dev/null; then
        echo "already applied: $p"
    elif git apply --check "$HERE/$p" 2>/dev/null; then
        git apply "$HERE/$p" && echo "applied: $p"
    else
        echo "DOES NOT APPLY (TouchUp changed upstream?): $p"
    fi
done
echo "Log out and back in to load the patched TouchUp."
