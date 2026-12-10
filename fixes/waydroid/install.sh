#!/bin/bash
# Installs Waydroid with the WayDroid-ATV Android 17 GApps image (LineageOS 24.0) on Fedora,
# including the SELinux module that stops the boot loop under Enforcing (WayDroid-ATV #52).
# See issues/waydroid-android.md. Run as your normal user; it uses sudo where needed.
#   bash install.sh            fresh install (refuses if Android data already exists)
#   FRESH=1 bash install.sh    wipe existing Android data first (factory reset, data is LOST)
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
OTA=https://waydroid-atv.github.io/ota/a17-qpr0
DATA="$HOME/.local/share/waydroid"

sudo dnf install -y waydroid          # also pulls waydroid-selinux and lxc

# Android services started from /apex run as spc_t and need binder IPC to servicemanager
# (container_runtime_t). Fedora's policy denies it; this module allows only that.
sudo semodule -i "$HERE/waydroid_atv_binder.cil"

if [ -e "$DATA" ]; then
    if [ "${FRESH:-0}" = 1 ]; then
        waydroid session stop 2>/dev/null || true
        sudo systemctl stop waydroid-container || true
        sudo rm -rf "$DATA" /var/lib/waydroid/overlay*
    else
        echo "$DATA exists. Back it up, then re-run with FRESH=1 to wipe it."; exit 1
    fi
fi

# Documented WayDroid-ATV method (images come from their SourceForge, ~1.75 GB)
sudo waydroid init -f -c "$OTA/system" -v "$OTA/vendor" -r lineage -s GAPPS

# Tabula OSK: Android brings its own keyboard; keep Tabula from auto-opening (and reserving space) in Waydroid
TS="$HOME/.local/share/gnome-shell/extensions/tabula-osk@besho-sho/schemas"
if [ -d "$TS" ]; then
    K=org.gnome.shell.extensions.tabula-osk
    L=$(gsettings --schemadir "$TS" get $K auto-show-blocked-apps)
    case "$L" in
        *Waydroid.desktop*) ;;
        "@as []") gsettings --schemadir "$TS" set $K auto-show-blocked-apps "['Waydroid.desktop']" ;;
        *) gsettings --schemadir "$TS" set $K auto-show-blocked-apps "${L%]}, 'Waydroid.desktop']" ;;
    esac
fi

# App-grid launchers: open the Waydroid window too (full-UI mode only starts the app inside Android)
bash "$HERE/launchers/install.sh"

echo
echo "Done. Start Waydroid from the app grid (the container starts on demand; no service needs"
echo "enabling). After the first boot, run: bash $HERE/tune-android.sh"
