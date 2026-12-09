#!/bin/bash
# Install a rEFInd binary as EFI/refind/grubx64.efi (loaded by shim): page-align .sbat (shim's
# "addr is not page aligned"), sign with the local MOK key, verify, keep a backup.
#   sudo bash fixes/refind/install-efi.sh <refind_x64.efi> [backup-suffix]
# SPDX-License-Identifier: MIT
set -euo pipefail
src=${1:?usage: install-efi.sh <refind_x64.efi> [backup-suffix]}
R=/boot/efi/EFI/refind; KEYS=/etc/refind.d/keys
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
cp "$src" "$tmp/in.efi"
sbat=$(objdump -h "$tmp/in.efi" | awk '$2==".sbat"{print $4}')
if [ -n "$sbat" ] && [ $((16#$sbat % 4096)) -ne 0 ]; then
    end=$(objdump -h "$tmp/in.efi" | awk '$1~/^[0-9]+$/ && $2!=".sbat"{e=strtonum("0x"$4)+strtonum("0x"$3); if(e>m)m=e} END{print m}')
    new=$(printf '0x%x' $(( (end + 4095) / 4096 * 4096 )))
    objcopy --change-section-address .sbat=$new "$tmp/in.efi" "$tmp/fixed.efi"
    echo ".sbat moved from 0x$sbat to $new"
else
    cp "$tmp/in.efi" "$tmp/fixed.efi"
fi
sbsign --key $KEYS/refind_local.key --cert $KEYS/refind_local.crt --output "$tmp/signed.efi" "$tmp/fixed.efi"
sbverify --cert $KEYS/refind_local.crt "$tmp/signed.efi"
[ -z "${2:-}" ] || [ -f "$R/grubx64.efi.$2" ] || cp -p "$R/grubx64.efi" "$R/grubx64.efi.$2"
cp "$tmp/signed.efi" "$R/grubx64.efi"
echo "installed $R/grubx64.efi"
