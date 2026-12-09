# CPU stalls at 400 MHz on battery (firmware power limits too high)

**Status:** ✅ Fixed (power cap 7 W / 12 W) · **Core i3-10100Y units only**

> This fix is for the **Core i3-10100Y** Surface Go 3. The **Pentium Gold 6500Y** unit never had
> the problem and didn't need it. The setup installs the cap on both; on a 6500Y it most likely makes
> no difference, because that chip doesn't draw enough power to reach the limits.

## Symptom
A second Surface Go 3 (**Core i3-10100Y**) with exactly the same setup as the first unit (Pentium
Gold 6500Y) felt sluggish: slow login, stutter under any load. On battery the clock swung between
3,200 MHz and **400 MHz** every second or two, even though the chip stayed cool (50–70 °C) and the
thermal throttle counters stayed at 0. SSD (1.2 GB/s write, 2.9 GB/s read), RAM and battery health
(95 %, 8 cycles) were all fine.

## Cause
The firmware of this unit sets the RAPL package power limits to **PL1 15 W / PL2 24 W**, although the
i3-10100Y is a 5–7 W part:

```sh
cat /sys/class/powercap/intel-rapl:0/constraint_{0,1}_power_limit_uw   # 15000000 24000000
```

On the charger the CPU really draws that much (16.7 W, 92 °C after 16 s). On battery the small
2-cell pack sags under it (7.39 V at 42 %, below its 7.66 V design minimum). The embedded controller
then asserts **BD PROCHOT**, which forces the CPU to minimum clock, it recovers, spikes again, and so
on. The registers confirm it (`sudo rdmsr -p0 0x64f` / `0x1fc`): PROCHOT is logged, thermal is not,
and BD PROCHOT is enabled. `thermald` can't help: it starts before `intel_rapl` loads
(`NO RAPL sysfs present`) and has no config for this device.

## Measurements
All on battery, 4 threads fully loaded, `turbostat`, power profile Performance:

| Limits (PL1 / PL2) | Clock | Package power | Temperature |
|---|---|---|---|
| 15 W / 24 W (firmware) | **~980 MHz** average (750–1,090) | 3–4.7 W | 49–64 °C |
| 9 W / 14 W | ~1,450 MHz, unsteady (PROCHOT back) | 5–8 W | 53–72 °C, swinging |
| **7 W / 12 W** | **2,890 MHz** for ~25 s, then **2,290 MHz steady** | 12 W, then 6.9 W | levels off at 65 °C |
| 7 W / 12 W, Balanced profile | 1,900 MHz steady | 4.6 W | 54 °C |
| 9 W / 12 W | 2,545 MHz steady after the bursts | 12 W, then 8.95 W | 77 °C, still creeping up |
| 12 W / 12 W | 1,958 MHz average, swinging 550 ↔ 2,880 (PROCHOT) | 2–12 W | up to 84 °C |
| 13 W / 13 W | **1,180 MHz** average, stuck at 550–950 in the second half | 2–8 W | up to 79 °C |

Higher limits make it *slower* on battery. 12 W works as a ~30 s burst but not sustained; the
sustained limit has to stay at about 9 W or below. 7 W / 12 W is about 2.3× the sustained speed of
the firmware default. 9 W / 12 W is ~11 % faster under long loads only, but runs ~10 °C warmer, so
7 W / 12 W was kept. The safe ceiling for bursts lies somewhere between 12 and 14 W at ~35 % charge and
drops as the battery empties.

## Fix
[`surface-powercap.service`](../fixes/power-cap/surface-powercap.service), a oneshot unit that
writes PL1 7 W / PL2 12 W at boot and again after every resume (the `hardware` setup step installs
it). Writing the powercap sysfs works with Secure Boot on. `wrmsr` doesn't (kernel lockdown), so
turning BD PROCHOT off is not an option, and it would only hide the battery's protection anyway.

```sh
cat /sys/class/powercap/intel-rapl:0/constraint_{0,1}_power_limit_uw   # 7000000 12000000
```

The 6500Y unit didn't need this: it never stalled on battery. The cap stays harmless there, since a
6500Y doesn't draw enough power to reach 7 W / 12 W in normal use.

**Undo:** `sudo systemctl disable --now surface-powercap.service && sudo rm /etc/systemd/system/surface-powercap.service`, then reboot.

## Windows
Windows 11 on the same unit does **not** have the problem, even in *Best performance* mode at 25 %
battery, and without the Intel Dynamic Tuning (DPTF) drivers installed. Same load (4 threads,
60 s), clock read from the `Processor Information` performance counters:

| | Avg | Min | Under 800 MHz |
|---|---|---|---|
| Battery, 25 % | 1,625 MHz | 664 MHz | 2 of 57 samples, only in the first seconds |
| Plugged in | 1,598 MHz | 1,281 MHz | 0 of 57 |

After one short dip right at the start of the load, the clock stays steady at 1,550–1,770 MHz.
Windows keeps the package power low enough on its own, so it never sets off the repeated PROCHOT
stalls. It also never runs as fast as Linux with the 7 W / 12 W cap (2,290 MHz sustained). No change
is needed on Windows.

If stutter ever shows up there at very low charge, a battery-only clock cap with built-in tools
does the job (admin PowerShell; `0` removes it):
```powershell
powercfg -attributes SUB_PROCESSOR 75b0ae3f-bce0-45a7-8c89-c9611c25e100 -ATTRIB_HIDE
powercfg -setdcvalueindex SCHEME_CURRENT SUB_PROCESSOR PROCFREQMAX 2000
powercfg -setactive SCHEME_CURRENT
```
Avoid ThrottleStop and similar tools: their kernel driver needs Memory Integrity / the vulnerable
driver blocklist turned off.

The firmware itself can't be changed (no power settings in the Surface UEFI, signed firmware) and
rewrites 15 W / 24 W at every boot, so the Linux cap has to be applied on each start.

## Test it yourself
```sh
sudo dnf install -y kernel-tools msr-tools
(for i in 1 2 3 4; do timeout 60 sh -c 'while :; do :; done' & done
 sudo turbostat --quiet --show Bzy_MHz,PkgWatt,PkgTmp -i 5 -n 12)
```
Unplug the charger first. Drops to a few hundred MHz at low power and temperature mean PROCHOT.
