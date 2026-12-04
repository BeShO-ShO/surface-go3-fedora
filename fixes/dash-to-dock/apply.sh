#!/bin/bash
# Re-applies this repo's local Dash to Dock patch (run after installing or updating Dash to Dock):
#   rotation-dock-state.patch   a dock re-created at runtime (screen rotation, monitor change) starts
#                               visible but with dockState HIDDEN, so it never hides again until tapped.
#                               = upstream PR ubuntu/dash-to-dock#2796 (closed: fixed differently in v111 by #2759).
#                               Only needed on v110; skipped on v111+.
# Already applied / no longer needed patches are skipped. Log out and back in afterwards (Wayland).
# Undo: cd <extension dir> && git apply -R <patch>
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
EXT="$HOME/.local/share/gnome-shell/extensions/dash-to-dock@micxgx.gmail.com"
[ -d "$EXT" ] || { echo "Dash to Dock is not installed in $EXT"; exit 1; }
cd "$EXT"
p=rotation-dock-state.patch
if grep -q 'this.dockState === State.HIDDEN && this._slider.slideX === 0' docking.js; then
    echo "not needed: $p (fixed upstream in Dash to Dock v111, ubuntu/dash-to-dock#2759)"
elif grep -q 'this.dockState = Main.layoutManager._startingUp ? State.HIDDEN : State.SHOWN' docking.js; then
    echo "already applied: $p"
elif git apply --check "$HERE/$p" 2>/dev/null; then
    git apply "$HERE/$p" && echo "applied: $p" && echo "Log out and back in to load the patched Dash to Dock."
else
    echo "DOES NOT APPLY (Dash to Dock changed upstream?): $p"
fi
