# Type Cover touchpad dead after boot / keys dead right after attaching

**Status:** ✅ Symptom A (touchpad and Caps Lock light dead after boot / login): HID-BPF fix ·
🧪 Symptom B (keys dead after attach): patched `hid-multitouch` (DKMS, testing since 2026-12-01)

## Symptom A: touchpad dead after boot or after logging out and back in
In about 4 of 15 boots, and on 2 of 5 logout → login cycles, the touchpad gives no pointer. The keyboard
works, but often the Caps Lock light doesn't come on either. Detaching and re-attaching fixes it.
- The touchpad always enumerates (~1.9 s), with no USB errors.
- Raw evdev on the touchpad node is silent even with nothing grabbing it, so this is device/kernel, not GNOME.
- After a logout/login the kernel logs nothing at all for the cover: no disconnect, no reset (USB autosuspend
  is off).

### Cause
`hid-multitouch` sends mode-switch feature reports (SET_REPORT Feature, report IDs 7 latency mode, 8 input
mode, 16 surface/button switch) to the touchpad every time its input device is opened or closed
(`mt_on_hid_hw_open` / `mt_on_hid_hw_close` → `mt_set_modes`) and at suspend. A logout/login, and the
boot-time login-screen → session handover, close and reopen the touchpad several times in a row.

The Type Cover firmware sometimes never answers one of these requests. That leaves the cover's control
endpoint (ep0, shared by all its interfaces) stuck: the touchpad sends **nothing**, not even on its raw
`hidraw` node, and keyboard LED updates (Caps Lock) queue behind it and time out every ~5 s with `-104`,
while typing still works. This was confirmed on the wire with `usbmon` by NNBR1 in
[linux-surface #2382](https://github.com/linux-surface/linux-surface/issues/2382). The same requests are what
[stall suspend for 10 s](typecover-sleep-eio.md).

### Fix: HID-BPF descriptor fixup
[`fixes/hid-bpf/`](../fixes/hid-bpf/), written by NNBR1 (from the issue above). A small HID-BPF program,
loaded by `udev-hid-bpf` whenever the cover appears, blanks the four mode-setting usages in the touchpad's
614-byte report descriptor (bytes 530, 578, 597, 599). `hid-multitouch` then never sends those requests again.
The very first probe at boot still sets the touchpad to multitouch mode before the program is attached, so
the touchpad keeps working normally (taps, two-finger scroll, palm rejection). It works with Secure Boot,
since nothing is added to the kernel itself.
```sh
bash fixes/hid-bpf/install.sh      # installs udev-hid-bpf + build tools, builds, installs, attaches
bash fixes/hid-bpf/uninstall.sh    # undo
```
Check it's attached: `sudo ls /sys/fs/bpf/hid/` lists `0003_045E_09B5_…`.

Result here (2026-11-19, kernel 7.3.3): touchpad and Caps Lock light work after a cold boot, and suspend no
longer stalls (see the sleep page).

Known limit: when the cover is attached, the driver probes it once *before* the program attaches, and that
first probe still sends the requests. This is Symptom B below.

### Earlier workarounds (superseded)
In [`fixes/superseded/`](../fixes/superseded/): a login service that re-bound the driver, then USB-reset the
cover (`usbreset`), then re-enumerated it (sysfs `authorized` 0 → 1). Each worked for a while and then failed
on some boot. In hindsight that's expected: every reset makes the driver probe the touchpad again and send the
same requests that get stuck. They also cost 1–16 s of dead keyboard per login or wake. `fixes/hid-bpf/install.sh`
turns them off if they're installed.

## Symptom B: keys dead right after attaching
About half of attaches (2026-11-27 / 12-01, kernel 7.3.4, HID-BPF fix installed) come up with dead keys.
22–23 s later the cover drops off USB by itself and re-enumerates, and after that it works. The kernel log is
identical for good and bad attaches.

### Cause
On every attach `hid-multitouch` binds the touchpad with the **unmodified** descriptor, and `mt_probe()` →
`mt_set_modes()` sends the same mode-switch requests as in Symptom A. udev-hid-bpf only loads the fixup and
rebinds ~120 ms later, which is too late. Proof: with `echo 1 > /sys/module/hid/parameters/ignore_special_drivers`
(the touchpad binds to `hid-generic`, no gestures), **11 of 11 attaches were clean**. It's not the pogo pins.

### Fix: patched hid-multitouch (DKMS)
[`fixes/hid-multitouch/`](../fixes/hid-multitouch/) builds the stock `hid-multitouch.c` for your running kernel
with a small `mt_report_fixup()` addition that blanks the latency-mode and surface/button-switch usages (bytes
530, 597, 599, same checks as the HID-BPF program). This runs *before* the first probe, so attaching is covered
too. **Input Mode (byte 578) is deliberately kept:** it's what switches the cover from mouse mode to touchpad mode
at probe. Version 1.0 blanked it as well and the touchpad lost all gestures. It's the same approach mainline
already uses for the Lenovo Yoga Book 9. DKMS rebuilds it for each new kernel and signs it with your MOK key
(see [volume rocker](volume-rocker-hold.md) for the key setup).
```sh
sudo bash fixes/hid-multitouch/install.sh
sudo modprobe -r hid-multitouch && sudo modprobe hid-multitouch     # or reboot
```
Check after attaching: `journalctl -k | grep "Surface Go 3 Type Cover"` shows
`mode-set feature usages neutralized`. Keep the HID-BPF fix installed as a fallback: if the module ever fails to
build for a new kernel, the stock driver plus HID-BPF still covers boot, login and sleep. With the module
active, the HID-BPF loader sees an already-fixed descriptor and skips it, so there's no extra rebind.
Remove: `sudo dkms remove hid-multitouch-sgo3/1.1 --all && sudo rm -rf /usr/src/hid-multitouch-sgo3-1.1`.

Reported in [linux-surface #2382](https://github.com/linux-surface/linux-surface/issues/2382#issuecomment-7301721560).

## Other options (not applied)
The linux-surface kernel quirk for `045e:0c46` (`MT_QUIRK_SKIP_MODESET_ON_HW_OPEN_CLOSE`) only covers
open/close, not probe or suspend/resume, so it wouldn't fix Symptom B or the sleep stall on its own.

How to diagnose: run `sudo libinput debug-events` while it's dead. No output means device/kernel; events mean the compositor.

Related: [Type Cover sleep stall](typecover-sleep-eio.md)
