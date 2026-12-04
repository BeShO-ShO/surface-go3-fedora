#!/bin/bash
# Put the stock Fedora look back (Adwaita theme, icons and cursor) and remove what the theme step
# installed: Colloid, Papirus, Phinger, the libadwaita override and the User Themes extension.
#   bash restore-stock.sh                 then log out and back in
#   bash restore-stock.sh --remove-sassc  also uninstall sassc (only used to build Colloid)
# SPDX-License-Identifier: MIT
set -u
UT=user-theme@gnome-shell-extensions.gcampax.github.com
D="${XDG_DATA_HOME:-$HOME/.local/share}"

gnome-extensions disable "$UT" 2>/dev/null
gsettings set org.gnome.shell enabled-extensions \
    "$(gsettings get org.gnome.shell enabled-extensions | python3 -c "import ast,sys; l=ast.literal_eval(sys.stdin.read().replace('@as ','')); print([x for x in l if x!='$UT'])")"
for k in gtk-theme icon-theme cursor-theme; do gsettings reset org.gnome.desktop.interface $k; done
rm -rf "$D/gnome-shell/extensions/$UT"
rm -rf "$HOME"/.themes/Colloid*; rmdir "$HOME/.themes" 2>/dev/null
rm -rf "$D"/icons/Papirus "$D"/icons/Papirus-Light "$D"/icons/Papirus-Dark "$D"/icons/phinger-cursors-*
# Colloid's libadwaita override; stock Fedora has no files here
rm -rf "$HOME"/.config/gtk-4.0/{assets,windows-assets,gtk.css,gtk-dark.css}
[ "${1:-}" = --remove-sassc ] && sudo dnf remove -y sassc
echo "Stock look restored. Log out and back in to finish (top bar + cursor)."
