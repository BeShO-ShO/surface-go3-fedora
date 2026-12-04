#!/bin/bash
# GNOME Shell extensions in use, with this repo's local patches. They load at the next login.
set -euo pipefail
source "$(dirname "$0")/../lib.sh"

OST_REPO=https://github.com/abiharbani/on-screen-touchpad.git
OST_COMMIT=77064dde532278bbadad1222906820c45a344d41
mkdir -p "$EXT_DIR"

say "Dash to Dock (rotation fix is upstream since v111; apply.sh only patches v110)"
ego_install dash-to-dock@micxgx.gmail.com
bash "$FIXES/dash-to-dock/apply.sh"

say "TouchUp (gesture navigation; + Dash to Dock rotation and Waydroid bottom-edge patches)"
ego_install touchup@mityax
bash "$FIXES/touchup/apply.sh"

say "Tabula OSK (latest release)"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
curl -fsSL -o "$tmp/tabula.zip" \
    "https://github.com/BeShO-ShO/tabula-osk/releases/latest/download/tabula-osk@besho-sho.shell-extension.zip"
gnome-extensions install --force "$tmp/tabula.zip"

say "On-Screen Touchpad (GNOME 51 port + helper ignores the Type Cover touchpad)"
git clone -q $OST_REPO "$tmp/ost"
git -C "$tmp/ost" checkout -q $OST_COMMIT
patch -d "$tmp/ost/extension" -p1 < "$FIXES/onscreen-touchpad/gnome51-local.patch"
# its installer copies the extension and sets up /dev/uinput (udev rule, module, input group)
( cd "$tmp/ost" && bash ./install.sh )

say "Smooth Brightness"
bash "$FIXES/brightness/install.sh"

say "User Themes (lets the theme step style the top bar)"
ego_install user-theme@gnome-shell-extensions.gcampax.github.com

say "Enabling"
for uuid in touchup@mityax onscreen-touchpad@aharbani.github.io \
            system-monitor@gnome-shell-extensions.gcampax.github.com background-logo@fedorahosted.org \
            dash-to-dock@micxgx.gmail.com tabula-osk@besho-sho smooth-brightness@besho-sho \
            user-theme@gnome-shell-extensions.gcampax.github.com; do
    ext_enable "$uuid"
done
gsettings set org.gnome.shell disable-user-extensions false
info "Enabled; they start at the next login. Their settings come with the settings step."
