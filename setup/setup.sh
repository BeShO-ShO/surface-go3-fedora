#!/bin/bash
# Surface Go 3: stock Fedora 45 Workstation -> the setup described in this repo.
#
#   bash setup/setup.sh            run all steps (asks its questions first, then runs unattended)
#   bash setup/setup.sh <step>...  run only these steps, e.g.  bash setup/setup.sh theme settings
#   bash setup/setup.sh --list     list the steps and which are done
#
# Run as your normal user from a terminal (it uses sudo where needed). Safe to re-run: finished steps
# are skipped unless named explicitly. See SETUP.md for the manual steps before and after.
# SPDX-License-Identifier: MIT
set -euo pipefail
source "$(dirname "$0")/lib.sh"

STEPS=(system refind hardware extensions theme settings apps camera waydroid)
declare -A DESC=(
  [system]="updates, RPM Fusion + codecs, Chrome, Tailscale, zram/journal/LAN names/services, snapshots before updates, hostname, UTC clock"
  [refind]="rEFInd boot menu (dark theme, last-booted OS marked from the start), Secure Boot signing key"
  [hardware]="Type Cover HID-BPF + hid-multitouch, volume rocker, rotation after resume, battery-aware CPU power cap"
  [extensions]="Dash to Dock, TouchUp, Tabula OSK, On-Screen Touchpad, Smooth Brightness, System Monitor, User Themes"
  [theme]="Colloid-Light theme, Papirus-Light icons, Phinger cursor (+ restore-to-stock script)"
  [settings]="GNOME settings, extension settings, dock favourites, fonts, display scale, Firefox, faster login"
  [apps]="Flatpaks (Brave, Rnote, Plex, Emby, Trayscale, Extension Manager) + patched Clapper"
  [camera]="full-resolution photo launcher (optional)"
  [waydroid]="Waydroid Android 17 with Play Store, working app-grid launchers (optional, ~1.75 GB)"
)

if [ "${1:-}" = --list ]; then
    for s in "${STEPS[@]}"; do printf '%-11s %-5s %s\n' "$s" "$(is_done "$s" && echo done || echo -)" "${DESC[$s]}"; done
    exit 0
fi
[ "$(id -u)" -ne 0 ] || die "Run as your normal user, not root."
[ -t 0 ] || die "Run from a terminal (it asks questions)."
grep -q '^VERSION_ID=45' /etc/os-release || warn "Made for Fedora 45; this is $(. /etc/os-release; echo "$PRETTY_NAME")."
grep -qi 'Surface Go 3' /sys/class/dmi/id/product_name 2>/dev/null ||
    { warn "This is not a Surface Go 3 ($(cat /sys/class/dmi/id/product_name 2>/dev/null))."; ask "Continue anyway?" n || exit 1; }

# ---- questions first, so the rest can run unattended -------------------------------------------
if [ -z "$(answer hostname)" ]; then
    say "A few questions first"
    read -r -p "Hostname for this Surface [besho-fedgo3-2]: " h </dev/tty; set_answer hostname "${h:-besho-fedgo3-2}"
    ask "Dual-boot Windows with the rEFInd menu (Windows must already be installed)?" y && set_answer refind y || set_answer refind n
    ask "Install the full-resolution camera photo launcher?" y && set_answer camera y || set_answer camera n
    ask "Install Waydroid (Android 17 + Play Store, ~1.75 GB download) now?" n && set_answer waydroid y || set_answer waydroid n
    info "Answers saved in $ANSWERS (delete it to be asked again)."
fi

if [ $# -gt 0 ]; then
    run=("$@"); force=1
else
    run=("${STEPS[@]}"); force=0
fi
SUDO -v   # ask for the password once up front
( while true; do sudo -n -v 2>/dev/null; sleep 50; done ) & KEEP=$!; trap 'kill $KEEP 2>/dev/null' EXIT

for s in "${run[@]}"; do
    [ -n "${DESC[$s]:-}" ] || die "Unknown step: $s (try --list)"
    if [ $force = 0 ] && is_done "$s"; then info "skip $s (done)"; continue; fi
    case $s in
        refind)   [ "$(answer refind)" = y ]   || { info "skip refind (not dual-booting)"; continue; } ;;
        camera)   [ "$(answer camera)" = y ]   || { info "skip camera (not wanted)"; continue; } ;;
        waydroid) [ "$(answer waydroid)" = y ] || { info "skip waydroid (run later: bash setup/setup.sh waydroid)"; continue; } ;;
    esac
    say "Step: $s - ${DESC[$s]}"
    bash "$SETUP_DIR/steps/$s.sh"
    done_mark "$s"
    if [ -e "$STATE_DIR/reboot-needed" ] && [ $force = 0 ]; then
        rm -f "$STATE_DIR/reboot-needed"
        say "Reboot needed (new kernel). Reboot, then run this script again to continue."
        exit 0
    fi
done

say "All done"
cat <<EOF
    Now:
    1. Reboot. If rEFInd was set up, the blue MOK Manager appears once: Enroll MOK > Continue > Yes,
       type the password you chose, Reboot. (This lets the signed drivers load.)
    2. Log in. New extensions, theme and cursor load at login.
    3. Finish the manual steps in SETUP.md ("After setup").
EOF
