#!/bin/bash
# Look: Colloid-Light (apps incl. libadwaita, top bar; GNOME-style window buttons), Papirus-Light
# icons, Phinger dark cursor. All per-user, pinned to the versions in use.
# Back to stock Fedora: bash setup/theme/restore-stock.sh, then log out and in.
set -euo pipefail
source "$(dirname "$0")/../lib.sh"

COLLOID_COMMIT=fe11342f37f124f1b29d44cf33e9a06053f4bba2   # 2026-08-23
PAPIRUS_COMMIT=626182cfe885b7eb2dbb7bcae5cde6d8d1048f2f   # 2026-11-22
PHINGER_VERSION=v2.2                                       # 2026-10-09
ICONS="${XDG_DATA_HOME:-$HOME/.local/share}/icons"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
mkdir -p "$ICONS"

fetch() {  # fetch <github owner/repo> <commit> <dir>
    mkdir -p "$3"
    curl -fsSL "https://github.com/$1/archive/$2.tar.gz" | tar -xz -C "$3" --strip-components=1
}

say "Colloid GTK/GNOME Shell theme (light; libadwaita apps too; normal window buttons)"
command -v sassc >/dev/null || dnf_install sassc
fetch vinceliuice/Colloid-gtk-theme $COLLOID_COMMIT "$tmp/colloid"
( cd "$tmp/colloid" && ./install.sh -l --tweaks normal </dev/null | tail -3 )

say "Papirus icons"
fetch PapirusDevelopmentTeam/papirus-icon-theme $PAPIRUS_COMMIT "$tmp/papirus"
for t in Papirus Papirus-Light Papirus-Dark; do
    rm -rf "${ICONS:?}/$t"; cp -a "$tmp/papirus/$t" "$ICONS/"
    gtk-update-icon-cache -q -f "$ICONS/$t" || true
done

say "Phinger cursors"
curl -fsSL "https://github.com/phisch/phinger-cursors/releases/download/$PHINGER_VERSION/phinger-cursors-variants.tar.bz2" |
    tar -xj -C "$ICONS"

say "Applying"
gsettings set org.gnome.desktop.interface gtk-theme 'Colloid-Light'
gsettings set org.gnome.desktop.interface icon-theme 'Papirus-Light'
gsettings set org.gnome.desktop.interface cursor-theme 'phinger-cursors-dark'
ext_gsettings user-theme@gnome-shell-extensions.gcampax.github.com set org.gnome.shell.extensions.user-theme name 'Colloid-Light'
info "Top bar and cursor change at the next login. Undo: bash setup/theme/restore-stock.sh"
