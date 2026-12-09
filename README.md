# Surface Go 3 + Fedora: issues found & fixed

A running log of problems I hit running Fedora Linux on a **Microsoft Surface Go 3**, with what
caused them and how I fixed or worked around each one. Everything uses the **stock Fedora kernel**
(no linux-surface) with Secure Boot on, dual-booting Windows 11 via rEFInd.

| | |
|---|---|
| Device | Surface Go 3 (Pentium Gold 6500Y or Core i3-10100Y, 8 GB, 1920×1280 touchscreen, Type Cover `045e:09b5`) |
| OS | Fedora 45 Workstation, GNOME 51 (Wayland), kernel 7.3 |
| Boot | rEFInd 0.14.2 → shim (Secure Boot) → GRUB / Windows Boot Manager |

<p align="center"><img src="images/refind-menu-mockup.png" width="600" alt="rEFInd boot menu (mock-up)"><br>
<sub>rEFInd boot menu with a dark theme that matches the firmware splash (mock-up). <a href="issues/refind-dual-boot.md">Details</a></sub></p>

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
| [Type Cover touchpad / Caps Lock light dead after boot / login, keys dead after attach](issues/typecover-dead-after-boot.md) | ✅ HID-BPF fix / 🧪 patched hid-multitouch (DKMS) |
| [USB-C won't charge when plugged in after booting on battery (`ucsi_acpi PPM init failed`)](issues/charging-hotplug.md) | ⚠️ magnetic charger, or shut down + power on |
| [Auto-brightness jumps around in dim light](issues/auto-brightness-pumping.md) | ✅ extension |
| [Auto-rotate off with cover attached / stuck after resume](issues/auto-rotate.md) | ℹ️ / ✅ |
| [Volume rocker doesn't repeat when held (`intel-hid`)](issues/volume-rocker-hold.md) | ✅ DKMS patch |
| [Cameras](issues/cameras.md) | ℹ️ work on stock kernel |
| [Touchscreen misses taps on the couch](issues/touchscreen-dead-spots.md) | ℹ️ grounding |

### Boot & dual boot
| Issue | Status |
|---|---|
| [rEFInd dark theme, Windows black-screen handoff, shim `.sbat` warning, backup/restore](issues/refind-dual-boot.md) | ✅ |
| [Clock 11 h off after dual boot](issues/dual-boot-clock.md) | ✅ (+ Windows `.reg` file) |
| [Fedora 44 → 45 upgrade notes (GNOME 51 extension API breaks)](issues/fedora45-upgrade.md) | ✅ |

### Desktop
| Issue | Status |
|---|---|
| [On-Screen Touchpad extension: GNOME 51 port + grabbed the Type Cover touchpad](issues/onscreen-touchpad.md) | ✅ patch |
| [On-screen keyboard (Tabula OSK), dock + TouchUp gestures, power tweaks](issues/desktop-tweaks.md) | ✅ patch |
| [Chrome loses profile sign-in (oo7 secret service)](issues/chrome-signin-keyring.md) | ✅ autologin off |
| [Look: Colloid-Light theme, Papirus-Light icons, Phinger cursor (no macOS/Windows imitation)](issues/desktop-tweaks.md#look) | ✅ restore-to-stock script |
| [Waydroid Android 17 (WayDroid-ATV) + Play: SELinux boot loop, no sound, TouchUp swipes, dock in portrait](issues/waydroid-android.md) | ✅ SELinux module + patch / ⚠️ rotation (upstream #60) |

## Fix files
```
setup/                                      stock Fedora -> this setup: setup.sh + steps/, settings, Clapper patch,
                                            rEFInd dark-theme generator, theme restore-to-stock (see SETUP.md)
fixes/
├── hid-bpf/                                Type Cover touchpad HID-BPF fix (dead touchpad/Caps Lock, 10 s suspend) + install.sh
├── hid-multitouch/                         DKMS hid-multitouch with the same fix before first probe (keys dead after attach)
├── superseded/                             older Type Cover workarounds (sleep hook, login/resume resets), kept for reference
├── volume-rocker/                          intel-hid hold-repeat patch + DKMS install.sh
├── rotate/                                 restart iio-sensor-proxy after resume
├── windows-clock/                          .reg files: make Windows keep the RTC in UTC
├── touchup/                                TouchUp patches (Dash to Dock v110 + rotation, Waydroid bottom edge) + apply.sh
├── dash-to-dock/                           Dash to Dock: dock stuck visible after rotation (upstream PR #2796) + apply.sh
├── waydroid/                               Android 17 install.sh, SELinux binder module, tune-android.sh
├── brightness/                             Smooth Brightness extension + install.sh
├── refind/                                 dark theme.conf, install/backup/restore scripts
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
```

## License
Scripts: [MIT](LICENSE). Write-ups: CC BY 4.0.
