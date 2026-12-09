#!/bin/bash
# GNOME + extension settings, dock favourites, wallpaper, keyboard repeat, Tabula OSK font and
# custom layout, display scale 125 %, Firefox AV1 off, GNOME Software started 60 s after login.
# Values: setup/files/gnome/settings.ini
set -euo pipefail
source "$(dirname "$0")/../lib.sh"

say "GNOME and extension settings"
grep -v '^#' "$FILES/gnome/settings.ini" | dconf load /

say "GNOME Software: start 60 s after login, at lower priority (its catalog refresh needs ~1 min of a core)"
D="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/gnome-software.service.d"
mkdir -p "$D"
install -m 0644 "$FILES/systemd-user/gnome-software.service.d/delay.conf" "$D/delay.conf"
systemctl --user daemon-reload 2>/dev/null || true

say "Tabula OSK: Google Sans Flex font (OFL) + custom layout"
F="${XDG_DATA_HOME:-$HOME/.local/share}/fonts/GoogleSansFlex"
mkdir -p "$F"
base=https://raw.githubusercontent.com/google/fonts/main/ofl/googlesansflex
curl -fsSL -o "$F/GoogleSansFlex[ROND,opsz,slnt,wdth,wght].ttf" "$base/GoogleSansFlex%5BROND,opsz,slnt,wdth,wght%5D.ttf"
curl -fsSL -o "$F/OFL.txt" "$base/OFL.txt"
fc-cache -f "$F" >/dev/null
mkdir -p "$HOME/.config/tabula-osk"
[ -f "$HOME/.config/tabula-osk/custom_layout.json" ] || cp "$FILES/tabula-osk/custom_layout.json" "$HOME/.config/tabula-osk/"

say "Display scale 125 %"
gdctl set --persistent --logical-monitor --primary --monitor eDP-1 --scale 1.25 ||
    warn "Couldn't set the scale (run this step from inside the GNOME session). Settings > Displays > Scale 125 %."

say "Firefox: AV1 off (no AV1 hardware decode on this GPU; VP9/H.264 are decoded in hardware)"
profiles() { find "$HOME/.config/mozilla/firefox" "$HOME/.mozilla/firefox" -maxdepth 1 -type d -name '*.default-release' 2>/dev/null; }
if [ -z "$(profiles)" ]; then
    timeout 20 firefox --headless --first-startup about:blank >/dev/null 2>&1 || true   # creates the profile
fi
for p in $(profiles); do
    grep -qs 'media.av1.enabled' "$p/user.js" || cat "$FILES/firefox-user.js" >> "$p/user.js"
    info "$p/user.js"
done
[ -n "$(profiles)" ] || warn "No Firefox profile yet: start Firefox once, then: bash setup/setup.sh settings"
