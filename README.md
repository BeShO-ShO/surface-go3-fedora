# Surface Go 3 + Fedora: issues found & fixed

A running log of problems I hit running Fedora Linux on a **Microsoft Surface Go 3**, with what
caused them and how I fixed or worked around each one. Everything uses the **stock Fedora kernel**
(no linux-surface) with Secure Boot on, dual-booting Windows 11 via rEFInd.

| | |
|---|---|
| Device | Surface Go 3 (Pentium Gold 6500Y or Core i3-10100Y, 8 GB, 1920×1280 touchscreen, Type Cover `045e:09b5`) |
| OS | Fedora 45 Workstation, GNOME 51 (Wayland), kernel 7.3 |
| Boot | rEFInd 0.14.2 ([patched](issues/refind-dual-boot.md#5-no-sign-of-which-os-will-boot-automatically)) → shim (Secure Boot) → GRUB / Windows Boot Manager |

<p align="center"><img src="images/refind-menu-mockup.png" width="600" alt="rEFInd boot menu (mock-up)"><br>
<sub>rEFInd boot menu with a dark theme that matches the firmware splash. The triangle and label mark the OS that boots when the countdown ends (mock-up). <a href="issues/refind-dual-boot.md">Details</a></sub></p>

## New Surface? Start here
**[SETUP.md](SETUP.md)** takes a stock Fedora 45 install to this whole setup with one script
(`bash setup/setup.sh`): hardware fixes, rEFInd dual boot, extensions, look, settings and apps.
The pages below explain the why behind each piece.

## Index

Status: ✅ fixed / worked around · ⚠️ open · ℹ️ not a bug

### Hardware & power
| Issue | Status |
|---|---|
| [CPU stalls at 400 MHz on battery (firmware power limits 15/24 W), i3-10100Y only](issues/cpu-throttle-battery.md) | ✅ battery-aware power cap (6500Y: not needed) |
| [Type Cover touchpad stalls suspend 10 s (`usbhid suspend error -5`)](issues/typecover-sleep-eio.md) | ✅ HID-BPF fix |
| [Type Cover touchpad / Caps Lock light dead after boot / login, keys dead after attach](issues/typecover-dead-after-boot.md) | ✅ HID-BPF fix / 🧪 patched hid-multitouch 1.2 (DKMS, no probe-time feature requests) |
| [USB-C won't charge when plugged in after booting on battery (`ucsi_acpi PPM init failed`)](issues/charging-hotplug.md) | ⚠️ plug in within a few minutes of power-on, or magnetic charger |
| [Auto-brightness jumps around in dim light](issues/auto-brightness-pumping.md) | ✅ extension |
| [Auto-rotate off with cover attached / stuck after resume](issues/auto-rotate.md) | ℹ️ / ✅ |
| [Volume rocker doesn't repeat when held (`intel-hid`)](issues/volume-rocker-hold.md) | ✅ DKMS patch |
| [Cameras](issues/cameras.md) | ✅ work on stock kernel; better picture with an optional setup; rear camera at 30 fps with a DKMS patch |
| [Touchscreen misses taps on the couch (since fitting a screen protector)](issues/touchscreen-dead-spots.md) | ℹ️ grounding + screen protector |

### Boot & dual boot
| Issue | Status |
|---|---|
| [rEFInd dark theme, Windows black-screen handoff, shim `.sbat` warning, backup/restore, no sign of which OS will boot](issues/refind-dual-boot.md) | ✅ / ✅ patched rEFInd |
| [Clock 11 h off after dual boot](issues/dual-boot-clock.md) | ✅ (+ Windows `.reg` file) |
| [No way back after a bad update: snapshot of `/` before every package change](issues/snapshots.md) | ✅ snapper + dnf5 hook (full rollback untested) |
| [Fedora 44 → 45 upgrade notes (GNOME 51 extension API breaks)](issues/fedora45-upgrade.md) | ✅ |

### Desktop
| Issue | Status |
|---|---|
| [On-Screen Touchpad extension: GNOME 51 port + grabbed the Type Cover touchpad](issues/onscreen-touchpad.md) | ✅ patch |
| [On-screen keyboard (Tabula OSK), dock + TouchUp gestures, power tweaks](issues/desktop-tweaks.md) | ✅ patch |
| [NAS missing from Files › Network (`wsdd: could not fetch metadata … Name or service not known`)](issues/desktop-tweaks.md#nas-in-network) | ✅ resolved setting |
| [Slow login on battery (17–19 s): CPU stalls, IBus emoji preload, GNOME Software refresh](issues/desktop-tweaks.md#login-speed) | ✅ ~11 s |
| [Chrome loses profile sign-in (oo7 secret service)](issues/chrome-signin-keyring.md) | ✅ autologin off |
| [Look: Colloid-Light theme, Papirus-Light icons, Phinger cursor (no macOS/Windows imitation)](issues/desktop-tweaks.md#look) | ✅ restore-to-stock script |
| [Waydroid Android 17 (WayDroid-ATV) + Play: SELinux boot loop, no sound, TouchUp swipes, dock in portrait, app-grid launchers](issues/waydroid-android.md) | ✅ SELinux module + patch / ⚠️ rotation (upstream #60) |

## Fix files
```
setup/                                      stock Fedora -> this setup: setup.sh + steps/, settings, Clapper patch,
                                            rEFInd dark-theme generator, theme restore-to-stock (see SETUP.md)
research/cameras/                           camera measurements, tools and draft kernel reports (ov8865, ov5693)
fixes/
├── hid-bpf/                                Type Cover touchpad HID-BPF fix (dead touchpad/Caps Lock, 10 s suspend) + install.sh
├── hid-multitouch/                         DKMS hid-multitouch: same fix before first probe, no probe/open/close feature requests
├── superseded/                             older Type Cover workarounds (sleep hook, login/resume resets) and the
│                                           ucsi_acpi block that didn't fix USB-C charging, kept for reference
├── volume-rocker/                          intel-hid hold-repeat patch + DKMS install.sh
├── rear-camera/                            ov8865: 30 fps above 1280x720 + fine gain steps, patch + DKMS install.sh
├── rotate/                                 restart iio-sensor-proxy after resume
├── power-cap/                              battery-aware CPU power limits + battery clock cap (i3-10100Y): script, service, timer, udev rule + install.sh
├── snapshots/                              btrfs snapshot of / before every dnf / GNOME Software change + install.sh
├── windows-clock/                          .reg files: make Windows keep the RTC in UTC
├── touchup/                                TouchUp patches (Dash to Dock v110 + rotation, Waydroid bottom edge) + apply.sh
├── dash-to-dock/                           Dash to Dock: dock stuck visible after rotation (upstream PR #2796) + apply.sh
├── waydroid/                               Android 17 install.sh, SELinux binder module, tune-android.sh, launchers/ (app grid opens the window)
├── brightness/                             Smooth Brightness extension + install.sh
├── refind/                                 patched rEFInd (show-default.patch, build-patched.sh, install-efi.sh),
│                                           dark theme.conf, install/backup/restore scripts
└── onscreen-touchpad/                      GNOME 51 port + helper patch, uinput udev rule
```
Read the matching write-up before installing anything. All of these were tested on this one machine only.

## Useful commands
```sh
journalctl -b -k | grep -Ei 'usbhid|ucsi|suspend'         # kernel side of most issues here
journalctl -b -1 -k                                        # previous boot
sudo libinput debug-events                                 # does input reach evdev at all?
upower -i $(upower -e | grep BAT)                          # charging state
cat /sys/power/suspend_stats/last_hw_sleep                 # s2idle residency (µs)
cat /sys/class/powercap/intel-rapl:0/constraint_{0,1}_power_limit_uw   # CPU power limits (µW)
journalctl -b -u surface-powercap                          # when the power cap changed (limits, clock cap)
sudo turbostat --quiet --show Bzy_MHz,PkgWatt,PkgTmp -i 2  # real clock, package power, temperature
```

## License
Scripts: [MIT](LICENSE). Write-ups: CC BY 4.0. The Clapper patch follows [Clapper's own licenses](setup/clapper/README.md#license) (GPL/LGPL). The camera patches follow [the projects they are for](setup/camera/intel-ipu3/README.md#licences).
