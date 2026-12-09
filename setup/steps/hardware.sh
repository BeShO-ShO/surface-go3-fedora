#!/bin/bash
# Surface Go 3 hardware fixes, current versions only (the write-ups in issues/ explain each):
#   - Type Cover touchpad: HID-BPF fix + patched hid-multitouch (DKMS)  issues/typecover-*.md
#   - volume rocker repeats when held: patched intel-hid (DKMS)         issues/volume-rocker-hold.md
#   - auto-rotate keeps working after suspend                           issues/auto-rotate.md
#   - CPU power cap 7 W + battery-aware bursts, no 400 MHz stalls (i3-10100Y;    issues/cpu-throttle-battery.md
#     not needed on the 6500Y, harmless there)
# DKMS modules are signed with the rEFInd key (refind step) so they load with Secure Boot on.
set -euo pipefail
source "$(dirname "$0")/../lib.sh"

say "Kernel module signing key for DKMS"
if SUDO test -f /etc/refind.d/keys/refind_local.key; then
    SUDO install -D -m 0644 "$FILES/etc/dkms-local-key.conf" /etc/dkms/framework.conf.d/local-key.conf
    info "DKMS signs with /etc/refind.d/keys/refind_local.* (enrolled by the refind step)"
else
    info "No rEFInd key: DKMS makes its own (/var/lib/dkms/mok.*); it gets enrolled below"
fi
dnf_install dkms kernel-devel-matched gcc patch make

say "Type Cover touchpad: HID-BPF fix"
bash "$FIXES/hid-bpf/install.sh"

say "Type Cover: hid-multitouch with the same fix before the first probe (DKMS)"
SUDO bash "$FIXES/hid-multitouch/install.sh"

say "Volume rocker hold-to-repeat: patched intel-hid (DKMS)"
SUDO bash "$FIXES/volume-rocker/install.sh"

if ! SUDO test -f /etc/refind.d/keys/refind_local.key && SUDO test -f /var/lib/dkms/mok.pub; then
    if ! SUDO mokutil --test-key /var/lib/dkms/mok.pub 2>&1 | grep -q 'already enrolled'; then
        info "Choose a one-time password; you type it again in the blue MOK Manager on the next boot."
        until SUDO mokutil --import /var/lib/dkms/mok.pub; do warn "try again"; done
    fi
fi

say "Auto-rotate after resume: restart iio-sensor-proxy"
SUDO install -m 0644 "$FIXES/rotate/iio-sensor-proxy-resume.service" /etc/systemd/system/
SUDO systemctl daemon-reload
SUDO systemctl enable iio-sensor-proxy-resume.service

say "USB-C charging after boot: keep ucsi_acpi off the port (it wedges the PD controller)"
SUDO install -m 0644 "$FIXES/usb-c-charging/no-ucsi.conf" /etc/modprobe.d/no-ucsi.conf
SUDO install -m 0644 "$FIXES/usb-c-charging/dracut-no-ucsi.conf" /etc/dracut.conf.d/no-ucsi.conf
SUDO dracut -f --regenerate-all

say "CPU power cap: 7 W, bursts 12/9/8 W by battery level, 2.4 GHz on battery (no PROCHOT stalls)"
SUDO bash "$FIXES/power-cap/install.sh"

info "The drivers load after the next reboot (and after the MOK is enrolled)."
