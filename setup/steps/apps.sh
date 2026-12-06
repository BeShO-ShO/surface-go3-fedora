#!/bin/bash
# Flathub apps, the locally patched Clapper (gestures, shuffle next/prev, Add Folder, sorting,
# pinch zoom, delete file, live seek preview) and small helper scripts.
set -euo pipefail
source "$(dirname "$0")/../lib.sh"

say "Flathub apps"
SUDO flatpak install -y --noninteractive flathub \
    com.brave.Browser \
    com.github.flxzt.rnote \
    com.github.rafostar.Clapper \
    com.mattjakeman.ExtensionManager \
    dev.deedles.Trayscale \
    media.emby.EmbyTheater \
    tv.plex.PlexDesktop

say "Clapper 0.10.0 with local patches (builds on top of the Flathub app; a few minutes)"
dnf_install flatpak-builder
# --user build needs Flathub as a user remote too (system.sh only adds the system one)
flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
B="${XDG_CACHE_HOME:-$HOME/.cache}/sgo3-setup/clapper"
mkdir -p "$B"
( cd "$SETUP_DIR/clapper" &&
  flatpak-builder --user --install --force-clean --install-deps-from=flathub \
      --state-dir="$B/state" "$B/build" com.github.rafostar.Clapper.json )
flatpak make-current --user com.github.rafostar.Clapper local
info "Back to the plain Flathub build: flatpak uninstall --user com.github.rafostar.Clapper//local"

say "Helper scripts"
mkdir -p "$HOME/.local/bin" "${XDG_DATA_HOME:-$HOME/.local/share}/nautilus/scripts"
install -m 0755 "$SETUP_DIR/clapper/clapper-folder" "$HOME/.local/bin/clapper-folder"
install -m 0755 "$SETUP_DIR/clapper/play-in-clapper" "${XDG_DATA_HOME:-$HOME/.local/share}/nautilus/scripts/Play in Clapper"
# graphical sudo password prompt for `sudo -A` (used by Claude Code)
install -m 0755 "$FILES/sudo-askpass" "$HOME/.local/bin/sudo-askpass"
grep -qs 'SUDO_ASKPASS=' "$HOME/.bashrc" || echo 'export SUDO_ASKPASS="$HOME/.local/bin/sudo-askpass"' >> "$HOME/.bashrc"
info "clapper-folder, Files > right-click > Scripts > Play in Clapper, sudo-askpass"
