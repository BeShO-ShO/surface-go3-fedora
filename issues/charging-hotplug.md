# Won't charge when the charger is plugged in after booting on battery

**Status:** ✅ Fixed by keeping `ucsi_acpi` off the USB-C port ([`no-ucsi.conf`](../fixes/usb-c-charging/no-ucsi.conf)).
Tested on 3 of 3 cold boots on battery (2026-12-09, i3-10100Y unit).

## Symptom
Boot Fedora on battery, then plug in the **USB-C** charger. Either `ACAD` shows online but the battery stays
`pending-charge` / "Not charging" at 0 A, or the charger isn't detected at all (`ACAD` offline). Shutting
down and powering on again, or booting Windows, fixes it. The magnetic **Surface Connect** charger always
works, even in the same session. The USB-C charger and cable work fine on other devices.
I first noticed it after the Fedora 44 → 45 upgrade (BIOS 18.109.143 unchanged).

```sh
upower -i $(upower -e | grep BAT)        # state: pending-charge
journalctl -b -k | grep ucsi
```

## Findings
- `ucsi_acpi USBC000:00: error -ETIMEDOUT: PPM init failed` (or `-EINVAL`) appears on most boots.
- Across the battery-start boots I checked: when UCSI stayed silent or unbound, plugging in later charged fine.
  When PPM init failed, the battery stayed in `pending-charge`. The sample is small, but the pattern was consistent.
- `PPM init failed` showed up on 11 of 14 boots on 2026-12-08/09.
- While stuck, the charger still **powers** the device (battery current ~0 mA, voltage steady), but the firmware
  reports no AC and doesn't charge. The original reporter of #1873 saw the same, and dates it to kernel 6.16 → 6.17.
- Same as [linux-surface #1873](https://github.com/linux-surface/linux-surface/issues/1873)
  (SGO3 charges only if the charger was connected at boot; open).
- UCSI only *reports* USB-C port state. The EC firmware runs the port, so blacklisting the driver
  shouldn't break USB-C.

## Runtime tests (2026-11-14) — none of them helped
With USB-C stuck (`ACAD` offline, `PPM init failed` on that boot):
- `sudo modprobe -r ucsi_acpi`, then unplug/replug the charger: still not detected. So the UCSI driver
  isn't what blocks charging at runtime.
- `sudo modprobe ucsi_acpi` again: `PPM init failed` again.
- Re-binding the ACPI AC driver (`ACPI0003:00` on `platform/drivers/ac`): firmware still reports no AC.
- Flipping the USB-C plug: no change.
- **Restart** with the charger plugged in: still not charging, `PPM init failed` again.
- **Shut down → power on** with USB-C plugged in: charging, and **no** UCSI error on that boot.

So the USB-C power-delivery controller comes up in a bad state on some boots and stays that way until a full
power-off; the UCSI error is a symptom of that, not the cause. A restart doesn't power the controller down.

## Fix: keep `ucsi_acpi` off the port from boot (2026-12-09)
Unloading the driver at runtime came too late. The controller is already wedged by then. Blocking it before
it ever probes works:
```sh
sudo install -m 0644 fixes/usb-c-charging/no-ucsi.conf /etc/modprobe.d/no-ucsi.conf
sudo install -m 0644 fixes/usb-c-charging/dracut-no-ucsi.conf /etc/dracut.conf.d/no-ucsi.conf
sudo dracut -f --regenerate-all
# shut down (not restart), then power on
```
([`no-ucsi.conf`](../fixes/usb-c-charging/no-ucsi.conf) has `blacklist ucsi_acpi` and `install ucsi_acpi /bin/true`.)
**The initramfs matters too.** Fedora's initramfs includes `ucsi_acpi` but not files added to
`/etc/modprobe.d` later, so on some boots it loaded and bound the driver before the root filesystem's
blacklist applied (one `PPM init failed` boot after the first tests). [`dracut-no-ucsi.conf`](../fixes/usb-c-charging/dracut-no-ucsi.conf)
leaves the driver out of the initramfs and copies the blacklist in. Check with
`sudo lsinitrd | grep ucsi_acpi` (should print nothing) and `ls /sys/bus/platform/drivers/ucsi_acpi/` (no `USBC000:00`).

| Boot on battery, USB-C plugged in after login | `ACAD` | Battery |
|---|---|---|
| Driver attached, `PPM init failed` (12:50) | 0 | Not charging, ~0 mA |
| Blocked, test 1 (12:54) | 1 | Charging, 3.5 A |
| Blocked, test 2 (12:58) | 1 | Charging, 3.2 A |
| Blocked, test 3 (13:02) | 1 | Charging, 3.0–3.4 A |

Before, only about 1 boot in 5 was a good one, so three in a row is very unlikely to be luck.
GNOME's battery icon can take a few seconds to switch to charging after plugging in.

What you lose: Linux's Type-C view of the port (`/sys/class/typec`, port role and partner info). The EC still
runs the port, so charging, USB data and DisplayPort over USB-C are handled by the firmware. USB works over USB-C
with the block in place.

Undo: `sudo rm /etc/modprobe.d/no-ucsi.conf /etc/dracut.conf.d/no-ucsi.conf && sudo dracut -f --regenerate-all`,
then shut down and power on.

## Old workarounds
Use the magnetic Surface Connect charger, or **shut down** (not restart) and power on with the USB-C charger
connected.

## Unrelated: charging stops at 50 %
Charging stopped at exactly 50 % on **both** Windows and Linux. This is a firmware cap
(UEFI *Battery Limit* or Surface app *Smart Charging*), not a Linux bug.
