# Won't charge when the charger is plugged in after booting on battery

**Status:** ⚠️ Open. **Plug in USB-C within a few minutes of powering on**, or use the magnetic Surface Connect
charger. Blocking `ucsi_acpi` looked like a fix but isn't (see below).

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

## It depends on how long after power-on you plug in (2026-12-09)
Every boot tested that day, by minutes from power-on to plugging in USB-C (on battery until then):

| Plugged in after | `ucsi_acpi` | Charged? |
|---|---|---|
| ~1 min | blocked | ✅ 3.5 A |
| ~1.5 min | blocked | ✅ 3.2 A |
| ~1.5 min | blocked | ✅ 3.0–3.4 A |
| ~1.5 min | **not blocked** | ✅ 3.5 A |
| ~2.5 min | blocked (also out of the initramfs) | ✅ 3.4 A |
| ~8 min | not blocked, `PPM init failed` | ❌ ~0 mA, `ACAD` 0 |
| **~12 min** | **blocked, not loaded at all** | ❌ ~0 mA, `ACAD` 0; replugging didn't help |

Within ~3 minutes it always charged; after 8 minutes it never did, **with or without the driver**. So the
earlier fix (keeping `ucsi_acpi` off the port, kept in [`fixes/superseded/usb-c-charging`](../fixes/superseded/usb-c-charging))
only looked like it worked because the tests plugged in right after login. The 12-minute failure happened
with the driver fully blocked. The cut-off lies somewhere between 3 and 8 minutes, and what changes then is
still unknown.

While stuck, the charger still **powers** the device (battery current ~0 mA, voltage steady), but the firmware
reports no AC and doesn't charge.

**GNOME can lag behind.** On one boot the kernel didn't send a change event when the charger was plugged in:
`/sys/class/power_supply/BAT1` said Charging, but UPower kept `line_power online: no`. Resending the event fixes the display:
`sudo udevadm trigger --action=change /sys/class/power_supply/ACAD`.

## Workarounds
- Plug in USB-C within a few minutes of powering on.
- Use the magnetic Surface Connect charger (always works).
- Or **shut down** (not restart) and power on with the USB-C charger connected.

## Unrelated: charging stops at 50 %
Charging stopped at exactly 50 % on **both** Windows and Linux. This is a firmware cap
(UEFI *Battery Limit* or Surface app *Smart Charging*), not a Linux bug.
