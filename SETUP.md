# Setting up a Surface Go 3 from scratch

This takes a **stock Fedora 45 Workstation** install to the setup described in this repo: every
hardware fix, the rEFInd dual-boot menu, extensions, look, settings and apps, in their current
versions. The experiments and older workarounds in [`issues/`](issues) are skipped.

Tested pieces: all scripts come from a working Surface Go 3 (Fedora 45, GNOME 51.1, kernel 7.3,
December 2026). The whole run on a fresh machine is new, so read what each step prints.

## Before you start
1. **Windows first** (if you dual-boot): install / update Windows 11. Have your **BitLocker recovery
   key** at hand (aka.ms/myrecoverykey): changing the boot order and enrolling a key can make
   Windows ask for it once. Shrink the Windows partition (Disk Management) to make room.
2. **UEFI** (hold Volume Up while powering on): keep **Secure Boot on**. Boot from USB.
3. **Install Fedora 45 Workstation** into the free space with automatic partitioning. It reuses
   the Windows EFI partition. Make your user an administrator. Don't turn on automatic login
   (it breaks Chrome's saved sign-in, see [issues/chrome-signin-keyring.md](issues/chrome-signin-keyring.md)).
4. First login: connect to Wi-Fi, then get this repo:
   ```sh
   curl -L https://github.com/BeShO-ShO/surface-go3-fedora/archive/main.tar.gz | tar -xz
   cd surface-go3-fedora-main
   ```

## Run it
```sh
bash setup/setup.sh
```
It asks four things first (hostname, dual boot, camera launcher, Waydroid now or later) and your
password, then runs on its own. If the update installs a new kernel it stops and asks you to
**reboot and run it again**; it continues where it left off. Re-running is safe.

| Step | What it does |
|---|---|
| `system` | Updates; RPM Fusion, full ffmpeg/GStreamer codecs, Intel `intel-media-driver`; Chrome; Tailscale; Tweaks, Typing Booster, fonts; Flathub; zram zstd with matching [swap tuning](issues/desktop-tweaks.md#small-system-tweaks), [snapshot of `/` before every package change](issues/snapshots.md) (newest 5 kept), journal 200 MB, one-word LAN names resolved via the router DNS (NAS in Files › Network), `NetworkManager-wait-online` + `ModemManager` off; hostname; clock in UTC; GRUB menu 1 s; Showtime removed (Clapper instead) |
| `refind` | rEFInd through shim with a local signing key (MOK), [`.sbat` fix](issues/refind-dual-boot.md), dark theme generated from this unit's firmware logo, **boots the last-used OS** (Windows the first time), 5 s, touch on, [patched](issues/refind-dual-boot.md) so the OS that will boot is marked right away |
| `hardware` | Type Cover [HID-BPF fix](issues/typecover-sleep-eio.md) + [patched hid-multitouch](issues/typecover-dead-after-boot.md), [volume rocker repeat](issues/volume-rocker-hold.md) (both DKMS, signed with the rEFInd key), [rotation after resume](issues/auto-rotate.md), [battery-aware CPU power cap](issues/cpu-throttle-battery.md) (for the i3-10100Y; harmless on the 6500Y) |
| `extensions` | Dash to Dock, TouchUp, [Tabula OSK](https://github.com/BeShO-ShO/tabula-osk), [On-Screen Touchpad](issues/onscreen-touchpad.md), [Smooth Brightness](issues/auto-brightness-pumping.md), System Monitor, User Themes, with this repo's patches |
| `theme` | Colloid-Light (apps, libadwaita, top bar; GNOME-style window buttons), Papirus-Light icons, Phinger cursor |
| `settings` | Extension settings, dock favourites, wallpaper, key repeat 300/60 ms, battery %, Alt+Tab windows, list view in Files, Tabula font + layout, scale 125 %, Firefox AV1 off, IBus emoji preload off |
| `apps` | Brave, Rnote, Plex, Emby, Trayscale, Extension Manager (Flathub); [patched Clapper](setup/clapper); `clapper-folder`, "Play in Clapper" in Files, `sudo-askpass` |
| `camera` | *(optional)* full-resolution photo launcher ([cameras](issues/cameras.md)) |
| `waydroid` | *(optional)* [Android 17 + Play Store](issues/waydroid-android.md), app-grid launchers that open the Waydroid window |

Other commands: `bash setup/setup.sh --list` (what's done), `bash setup/setup.sh theme settings`
(re-run single steps).

## After setup
1. **Reboot.** With dual boot a blue **MOK Manager** screen appears once: *Enroll MOK → Continue →
   Yes*, type the password you chose, *Reboot*. Without this the Type Cover and volume-rocker
   drivers can't load (Secure Boot). In the rEFInd menu a triangle and "Boot Windows" / "Boot Fedora"
   mark the OS that starts when the countdown ends (the first boot after setup defaults to Windows).
2. **Log in.** Extensions, theme and cursor load now. Check: the dock appears with a short swipe up
   from the bottom edge, the on-screen keyboard opens on a tap into a text field, holding a
   volume key repeats, the Type Cover touchpad works after attaching it. On the i3-10100Y,
   `journalctl -b -u surface-powercap` shows the CPU power limits it chose (e.g. `7 W / 12 W (plugged in)`).
3. **Back up the signing key** (it lives only on this machine; keep the backup private):
   `sudo bash fixes/refind/make-backup.sh`, then copy the tarball off the device.
4. **Windows**: boot it once and run [`fixes/windows-clock/clock-utc.reg`](fixes/windows-clock) so
   both systems keep the clock in UTC. Windows needs no CPU power cap: it doesn't stall on battery
   ([tested](issues/cpu-throttle-battery.md#windows)).
5. **Sign in**: Firefox, Chrome, Brave; Plex, Emby; Tailscale through Trayscale (then keep it
   switched off except when travelling).
6. **Waydroid** (if installed): start it once from the app grid, run
   `bash fixes/waydroid/tune-android.sh`, then sign in to Google Play (see the
   [Play certification note](issues/waydroid-android.md)).
7. **Camera** (if installed): long-press *Rear/Front Full-res Photo* → *Calibrate colours* while
   aiming at a plain white surface.
8. Your choice, not scripted: power mode (Balanced uses ~4.1 W vs ~5.5–7 W on Performance) and
   Bluetooth on/off in the quick settings. The CPU power cap applies in every power mode.

## Undo
| What | How |
|---|---|
| Look | `bash setup/theme/restore-stock.sh`, log out and in |
| Patched Clapper | `flatpak uninstall --user com.github.rafostar.Clapper//local` |
| A DKMS driver | the remove line at the top of `fixes/hid-multitouch/install.sh` / `fixes/volume-rocker/install.sh` / `fixes/rear-camera/install.sh` |
| HID-BPF fix | `bash fixes/hid-bpf/uninstall.sh` |
| rEFInd `.sbat` fix | `sudo sh fixes/refind/undo-sbatfix.sh` |
| Patched rEFInd (boot indicator) | `sudo bash fixes/refind/install-efi.sh /usr/share/rEFInd/refind/refind_x64.efi` (stock rEFInd, `.sbat` fix kept) |
| An extension | `gnome-extensions uninstall <uuid>` |
| CPU power cap | see *Undo* in [issues/cpu-throttle-battery.md](issues/cpu-throttle-battery.md), reboot |
| One-word LAN names via router DNS | `sudo rm /etc/systemd/resolved.conf.d/single-label.conf && sudo systemctl restart systemd-resolved` |
| Snapshots before package changes | see *Undo* in [issues/snapshots.md](issues/snapshots.md) |
| Swap tuning | `sudo rm /etc/sysctl.d/99-zram.conf`, reboot |
| IBus emoji preload off | `gsettings set org.freedesktop.ibus.panel.emoji load-emoji-at-startup true` |
| Waydroid app-grid launchers | `bash fixes/waydroid/launchers/install.sh --undo` |

## Kept up to date how
- **Kernel updates**: DKMS rebuilds both drivers automatically. After a *major* kernel version
  (7.3 → 7.4) re-run `sudo bash fixes/hid-multitouch/install.sh` and
  `sudo bash fixes/volume-rocker/install.sh` to pick up upstream driver changes.
- **Extension updates** (Extension Manager / GNOME Software): re-run `bash fixes/touchup/apply.sh`
  and `bash fixes/dash-to-dock/apply.sh`; they skip patches that are already applied or fixed
  upstream.
- **Clapper**: when Flathub moves past 0.10.0, the patch in `setup/clapper` has to be rebased.
- **rEFInd**: Fedora's rEFInd package updates don't touch the ESP, so the patched binary stays. After
  a `refind-install` (or a new rEFInd version you want), rebuild and reinstall:
  `bash fixes/refind/build-patched.sh /tmp/refind.efi && sudo bash fixes/refind/install-efi.sh /tmp/refind.efi`.
  If `show-default.patch` no longer applies, see [issues/refind-dual-boot.md](issues/refind-dual-boot.md#5-no-sign-of-which-os-will-boot-automatically).

## Not included (on purpose)
Superseded Type Cover workarounds (`fixes/superseded/`), the linux-surface kernel and key, tried
and dropped extensions (Dash2Dock Animated, other OSKs, GSConnect), camera/GPU debugging tools,
and personal data (browser profiles, Tabula's learned words, Android apps).
