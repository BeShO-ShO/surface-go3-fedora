#!/bin/bash
# rEFInd through shim (Secure Boot stays on), signed with a locally generated key that is enrolled
# as a MOK; the same key signs the DKMS drivers (hardware step). Then: .sbat alignment fix, the
# minimal-taichi-dark theme built from this Surface's firmware logo, and a refind.conf that boots
# the last-used OS (Windows on first boot). rEFInd is rebuilt with show-default.patch so that OS is
# marked (triangle + \"Boot <OS>\") without touching the screen first. See issues/refind-dual-boot.md.
set -euo pipefail
source "$(dirname "$0")/../lib.sh"

ESP=/boot/efi
R=$ESP/EFI/refind
KEYS=/etc/refind.d/keys
THEME_REPO=https://github.com/astra-sparkle/minimal-taichi.git
THEME_COMMIT=800a60e46c0fc1e4f298d4d2fad78744a45bf95f

SUDO test -f $ESP/EFI/Microsoft/Boot/bootmgfw.efi ||
    die "No Windows Boot Manager on $ESP. Install Windows first, then Fedora (same ESP), or answer no to dual boot."
SUDO test -f $ESP/EFI/fedora/shimx64.efi || die "Fedora's shim is missing from $ESP/EFI/fedora."

dnf_install rEFInd sbsigntools openssl mokutil efibootmgr binutils python3-pillow git-core

say "Installing rEFInd for shim with a local signing key"
# --yes: no prompts (the MOK is imported below); --nodrivers: Fedora boots via shim/GRUB, no fs drivers needed
SUDO refind-install --shim $ESP/EFI/fedora/shimx64.efi --localkeys --nodrivers --yes
SUDO test -f $R/grubx64.efi || die "refind-install did not create $R/grubx64.efi"

say "Patched rEFInd: mark the OS that boots on timeout as soon as the menu appears"
# Stock rEFInd hides the selection and its label until the first key/touch when enable_touch is on,
# so nothing shows which OS will auto-boot. Same Fedora source RPM + show-default.patch, then the
# .sbat alignment fix (shim's 'addr is not page aligned') and signing with the local MOK key.
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
dnf_install gnu-efi-devel gcc make cpio patch
bash "$FIXES/refind/build-patched.sh" "$tmp/refind.efi"
SUDO bash "$FIXES/refind/install-efi.sh" "$tmp/refind.efi" pre-sgo3patch
info "Undo: sudo bash fixes/refind/install-efi.sh /usr/share/rEFInd/refind/refind_x64.efi (stock rEFInd)"

say "Building the dark theme from this Surface's firmware logo"
git clone -q $THEME_REPO "$tmp/minimal-taichi"
git -C "$tmp/minimal-taichi" checkout -q $THEME_COMMIT
SUDO cat /sys/firmware/acpi/bgrt/image > "$tmp/bgrt.bmp"
python3 "$SETUP_DIR/refind/make-dark-theme.py" "$tmp/minimal-taichi" "$tmp/minimal-taichi-dark" "$tmp/bgrt.bmp"
SUDO rm -rf $R/themes/minimal-taichi-dark
SUDO mkdir -p $R/themes
SUDO cp -r "$tmp/minimal-taichi-dark" $R/themes/

say "refind.conf: Windows + Fedora, boot the last-used OS, 5 s timeout, touch enabled"
SUDO test -f $R/refind.conf.orig || SUDO cp $R/refind.conf $R/refind.conf.orig
SUDO install -m 0644 "$FILES/refind/refind.conf" $R/refind.conf

say "rEFInd first in the firmware boot order"
num=$(SUDO efibootmgr | sed -n 's/^Boot\([0-9A-F]*\)\*\? rEFInd Boot Manager.*/\1/p' | head -1)
[ -n "$num" ] || die "No 'rEFInd Boot Manager' firmware entry was created."
rest=$(SUDO efibootmgr | sed -n 's/^BootOrder: //p' | tr ',' '\n' | grep -v "^$num$" | paste -sd,)
SUDO efibootmgr -o "$num${rest:+,$rest}" >/dev/null

say "Secure Boot: enrolling the local key as a MOK"
if SUDO mokutil --test-key $KEYS/refind_local.cer 2>&1 | grep -q 'already enrolled'; then
    info "key already enrolled"
else
    info "Choose a one-time password now; you type it again in the blue MOK Manager on the next boot."
    until SUDO mokutil --import $KEYS/refind_local.cer; do warn "try again"; done
fi

warn "Your private signing key is in $KEYS. Back it up privately (fixes/refind/make-backup.sh), never publish it."
