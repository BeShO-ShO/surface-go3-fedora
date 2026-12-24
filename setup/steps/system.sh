#!/bin/bash
# System base: updates, RPM Fusion + full codecs + Intel VA-API, Chrome, Tailscale, tools the other
# steps need, zram/journal/services, snapshots before package changes, hostname, RTC in UTC, GRUB timeout 1 s.
set -euo pipefail
source "$(dirname "$0")/../lib.sh"

say "Updating Fedora"
before=$(rpm -q --last kernel-core | head -1 | cut -d' ' -f1)
SUDO dnf upgrade -y --refresh
after=$(rpm -q --last kernel-core | head -1 | cut -d' ' -f1)
# DKMS modules are built for the running kernel, so boot the new one before the hardware step
[ "$before" = "$after" ] && [ "kernel-core-$(uname -r)" = "$after" ] || touch "$STATE_DIR/reboot-needed"

say "RPM Fusion (free + nonfree), full ffmpeg/GStreamer codecs, Intel media driver"
v=$(rpm -E %fedora)
rpm -q rpmfusion-free-release >/dev/null 2>&1 || dnf_install \
    "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$v.noarch.rpm" \
    "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$v.noarch.rpm"
rpm -q ffmpeg >/dev/null 2>&1 || SUDO dnf swap -y ffmpeg-free ffmpeg --allowerasing
SUDO dnf install -y @multimedia --setopt=install_weak_deps=False --exclude=PackageKit-gstreamer-plugin --allowerasing
# Pentium 6500Y (Amber Lake): intel-media-driver (iHD) from RPM Fusion nonfree, not the free build
rpm -q intel-media-driver >/dev/null 2>&1 ||
    if rpm -q libva-intel-media-driver >/dev/null 2>&1; then SUDO dnf swap -y libva-intel-media-driver intel-media-driver --allowerasing
    else dnf_install intel-media-driver; fi

say "Google Chrome"
rpm -q google-chrome-stable >/dev/null 2>&1 ||
    dnf_install https://dl.google.com/linux/direct/google-chrome-stable_current_x86_64.rpm   # adds Google's repo for updates

say "Tailscale (installed and running, but you log in yourself and keep it down when not travelling)"
if ! rpm -q tailscale >/dev/null 2>&1; then
    SUDO dnf config-manager addrepo --overwrite --from-repofile=https://pkgs.tailscale.com/stable/fedora/tailscale.repo
    dnf_install tailscale
fi
SUDO systemctl enable --now tailscaled

say "Desktop packages"
# gnome-tweaks: cursor/theme switching; typing booster: Tabula OSK word suggestions;
# Atkinson Hyperlegible: Tabula OSK default font; git/python3-pillow/sassc: used by later steps
dnf_install gnome-tweaks gnome-extensions-app ibus-typing-booster atkinson-hyperlegible-next-fonts \
    gnome-shell-extension-system-monitor git-core python3-pillow sassc unzip
# Showtime is replaced by Clapper (apps step)
! rpm -q showtime >/dev/null 2>&1 || SUDO dnf remove -y showtime
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo 2>/dev/null ||
    SUDO flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo

say "zram with zstd, journal capped at 200 MB, one-word LAN names via router DNS, unneeded services off"
SUDO install -m 0644 "$FILES/etc/zram-generator.conf" /etc/systemd/zram-generator.conf
# swappiness 100 instead of tuned's 10, since swap is compressed RAM (issues/desktop-tweaks.md)
SUDO install -m 0644 "$FILES/etc/zram-sysctl.conf" /etc/sysctl.d/99-zram.conf
SUDO sysctl -q -p /etc/sysctl.d/99-zram.conf
SUDO install -D -m 0644 "$FILES/etc/journald-size.conf" /etc/systemd/journald.conf.d/size.conf
# one-word LAN names (the NAS) go to the router DNS, so Files > Network can open them
SUDO install -D -m 0644 "$FILES/etc/resolved-single-label.conf" /etc/systemd/resolved.conf.d/single-label.conf
SUDO systemctl restart systemd-resolved
SUDO systemctl disable --now NetworkManager-wait-online.service ModemManager.service 2>/dev/null || true
SUDO systemctl restart systemd-journald

say "Snapshot of / before every package change, newest 5 kept (issues/snapshots.md)"
SUDO bash "$FIXES/snapshots/install.sh"

say "Hostname: $(answer hostname)"
SUDO hostnamectl set-hostname "$(answer hostname)"

say "Hardware clock in UTC (Windows side: run fixes/windows-clock/clock-utc.reg there)"
SUDO timedatectl set-local-rtc 0

say "GRUB menu: 1 s (rEFInd already picks the OS; Fedora's auto-hide is undone when Windows is found)"
SUDO sed -i 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=1/' /etc/default/grub
SUDO grub2-mkconfig -o /boot/grub2/grub.cfg >/dev/null
