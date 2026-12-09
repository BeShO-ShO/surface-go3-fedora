# rEFInd on a Secure Boot Surface Go 3: dark theme, Windows black screen, shim warning, backup, boot indicator

![rEFInd menu with the minimal-taichi-dark theme (mock-up)](../images/refind-menu-mockup.png)
*Mock-up of the menu, rendered at the panel's 1920×1280, matching photos of the real menu. The Windows logo in the
middle is the firmware's BGRT logo, at the firmware's exact position. The triangle and "Boot Windows" mark the OS
that starts when the countdown ends ([section 5](#5-no-sign-of-which-os-will-boot-automatically)).*

Setup: rEFInd 0.14.2 ([patched](#5-no-sign-of-which-os-will-boot-automatically)) chain-loaded through **shim** (Secure Boot on), signed with a locally
generated key enrolled as a MOK. The screen is 1920×1280. Windows was installed first, then Fedora, sharing one ESP.

Active `refind.conf` (comments stripped):
```
timeout 5
use_graphics_for windows,linux
default_selection "+,Windows"
enable_touch
enable_mouse
big_icon_size 540
scanfor manual
menuentry "Windows" {
    ostype Windows
    icon /EFI/refind/themes/minimal-taichi-dark/icons/os_win.png
    loader /EFI/Microsoft/Boot/bootmgfw.efi
}
menuentry "Fedora" {
    graphics on
    icon /EFI/refind/themes/minimal-taichi-dark/icons/os_fedora.png
    loader /EFI/fedora/shimx64.efi
}
include themes/minimal-taichi-dark/theme.conf
hideui singleuser,safemode,hwtest,arrows,editor,badges,hints
```
`default_selection "+,Windows"` boots the last-used OS (rEFInd keeps it in the `PreviousBoot` NVRAM
variable), and Windows when there is none yet.

## 1. Booting Windows shows a blue "rEFInd – Booting OS" bar or rEFInd's background
**Status:** ✅ Mostly fixed (now black screen + spinner, accepted)

**Cause:** Windows `bootmgr` trusts the ACPI **BGRT** table, which says the firmware logo is
still on screen. So it draws only the spinner and never repaints the logo. By then rEFInd has
drawn over the screen. In text mode you get rEFInd's blue bar. In graphics mode, rEFInd's
background stays under the spinner. Fedora isn't affected because Plymouth redraws the BGRT logo itself.

Setting `firmware_bootnum` avoids it, but costs an extra firmware reboot (10–15 s).

**Fix:** a dark theme (`minimal-taichi-dark`, based on *minimal-taichi*). Its background is black,
with the firmware logo at exactly the firmware's position:
- The firmware logo can be read without root from `/sys/firmware/acpi/bgrt/image` (BMP). The offset
  is in `/sys/firmware/acpi/bgrt/xoffset` and `yoffset` (here 200×200 at +860+540).
- Build a 1920×1280 black `background.png` with the logo composited at that offset, and set
  `banner_scale fillscreen`.
- OS icons sit on 540×540 transparent canvases with the glyph near the bottom. rEFInd always
  vertically centres the icon row, so this places the glyphs just below the logo. Icons are inverted to white.
- Upstream has no `func_hidden` icon (the *hidden tags* tool), so rEFInd showed its stock orange
  recycle icon in the tool row. The generator draws one in the same style: two white circular arrows.
- `selection_big` is a white triangle under the selected icon (26×14 px), and `font` is rEFInd's bundled
  Liberation Mono 28 so the label and countdown are readable at 1920×1280 (see section 5).
- **Gotcha:** `hideui banner` (in `theme.conf` *or* `refind.conf`) silently drops the background
  and gives the default grey. Remove `banner` from `hideui` (see [`fix-banner.sh`](../fixes/refind/fix-banner.sh)).

Result: the menu matches the firmware splash. The Windows handoff is a fully black screen with
only the spinner, because rEFInd clears to the background colour before launching. Plain GRUB gives the same result.

Files: [`theme.conf`](../fixes/refind/theme/theme.conf), [`install-refind-dark.sh`](../fixes/refind/install-refind-dark.sh).
The theme images aren't included: the icons come from the third-party minimal-taichi theme (no licence
file), and the background contains the device's firmware logo. [`setup/refind/make-dark-theme.py`](../setup/refind/make-dark-theme.py)
builds the whole theme from upstream minimal-taichi and your own BGRT logo; the `refind` step of
[SETUP.md](../SETUP.md) runs it, along with the `.sbat` fix below.

## 2. Shim flashes "Invalid call dxe_update_mem_attrs … addr is not page aligned"
**Status:** ✅ Fixed (harmless anyway)

The message comes from **shim 16.1**, not from the firmware or rEFInd. In rEFInd 0.14.2's binary
(`grubx64.efi` when installed for shim), the `.sbat` section sits at VMA `0x989680` (decimal
10000000, from `objcopy --adjust-vma`), which isn't 4K-aligned. Shim tries to set memory
attributes on it and complains.

Fix: move `.sbat` to the next free page-aligned address (`0x58000` here; `0x57000` overlapped `.dynsym`),
re-sign with your MOK key, and check with `sbverify`. Keep the original as `grubx64.efi.pre-sbatfix`
([`undo-sbatfix.sh`](../fixes/refind/undo-sbatfix.sh)). If rEFInd won't load afterwards, use the firmware boot menu → Fedora, then undo.

## 3. Backup & restore after a reinstall
[`make-backup.sh`](../fixes/refind/make-backup.sh) copies `/boot/efi/EFI/refind`, both configs,
`/etc/refind.d` keys, `efibootmgr`/`mokutil`/`lsblk` snapshots, and the theme sources into a tarball.
[`restore.sh dark|light`](../fixes/refind/restore.sh) puts it back, checks that the Windows and Fedora
loaders exist, creates the "rEFInd Boot Manager" firmware entry (or moves it first in BootOrder), and runs
`mokutil --import` if the cert isn't enrolled yet.

> ⚠️ The backup contains your **private signing key** (`refind_local.key`). Keep the tarball private
> (`make-backup.sh` now creates it with mode 600) and copy it off the device.

Re-run `make-backup.sh` after changing anything on the ESP. My first backup predated the `.sbat` fix above,
so a restore would have brought the unpatched `grubx64.efi` (and the shim warning) back. The same goes for
the patched rEFInd of section 5: back up again after installing it.

The MOK lives in firmware NVRAM, so reinstalling Fedora normally doesn't need a re-enroll.

## 4. Upgrades
- The `rEFInd` RPM has no scriptlets. Package updates never touch the ESP copy, so customisations (and the
  patched binary) survive. Only a new `refind-install` replaces it; then rerun `build-patched.sh` and `install-efi.sh`.
- The Fedora entry points at `/EFI/fedora/shimx64.efi`, which Fedora's shim updates keep current.
- `dnf system-upgrade` reboots start from Fedora, so the last-used default picks Fedora again. If Windows
  was booted in between, pick Fedora by hand (the triangle shows which one will start).
- rEFInd's editor is hidden, so kernel parameters are added at GRUB (Fedora's shim → GRUB):
  `sudo grub2-set-bootflag menu_show_once`, then press `e` at the GRUB menu.

## 5. No sign of which OS will boot automatically
**Status:** ✅ Patched rEFInd (selection shows from the start; checked on the i3 unit)

With `default_selection "+,Windows"` rEFInd boots the last-used OS after 5 s, but nothing showed
*which* one. The selection triangle and the label only appeared after a key press or a touch. That's
deliberate in rEFInd: with `enable_touch`/`enable_mouse` it starts with the selection hidden
(`menu.c`, `RunMainMenu()`: `DrawSelection = !PointerEnabled`), and the label is also hidden while
the pointer is active. No config option changes this.

Fix: [`show-default.patch`](../fixes/refind/show-default.patch) on Fedora's own rEFInd 0.14.2 source
RPM:
- the selection and its label show from the start (touch still works; touching empty space hides
  them as before)
- manual stanzas are labelled `Boot Windows` / `Boot Fedora` (not `Boot Windows from <volume>`)

The theme adds the visible part: a bigger triangle (26×14 px, twice the area of the original) and
rEFInd's bundled Liberation Mono 28 font, so `Boot Fedora` and `Automatic boot in 5 seconds` are
readable at 1920×1280. Don't use the bundled `ubuntu-mono-28.png`: its glyphs don't line up with
the 17 px cells rEFInd cuts the 96 characters into, so every label comes out garbled.

[`build-patched.sh`](../fixes/refind/build-patched.sh) builds it, and
[`install-efi.sh`](../fixes/refind/install-efi.sh) applies the `.sbat` fix (section 2), signs it
with the MOK key and installs it as `EFI/refind/grubx64.efi`. The `refind` setup step does both.
The previous binary is kept as `grubx64.efi.pre-sgo3patch`.

- **After the first boot with the patch** the default may fall back to Windows once: rEFInd stores
  the last boot by its label, and the label text changed.
- **Fedora rEFInd updates** don't touch the ESP, so the patched binary stays until you reinstall.
  After a `refind-install`, rerun the two scripts.
- **Undo:** `sudo bash fixes/refind/install-efi.sh /usr/share/rEFInd/refind/refind_x64.efi` (stock
  rEFInd). If rEFInd won't start at all: firmware boot menu → *Fedora* or *Windows Boot Manager*,
  then `sudo cp /boot/efi/EFI/refind/grubx64.efi.pre-sgo3patch /boot/efi/EFI/refind/grubx64.efi`.
