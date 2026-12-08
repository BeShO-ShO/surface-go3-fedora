# CPU stalls at 400 MHz on battery (firmware power limits too high)

**Status:** ✅ Fixed (power cap 7 W / 12 W)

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

Higher limits make it *slower* on battery. 7 W / 12 W is about 2.3× the sustained speed of the
firmware default. The safe ceiling for bursts lies somewhere between 12 and 14 W at ~35 % charge and
drops as the battery empties.

## Fix
[`surface-powercap.service`](../fixes/power-cap/surface-powercap.service), a oneshot unit that
writes PL1 7 W / PL2 12 W at boot and again after every resume (the `hardware` setup step installs
it). Writing the powercap sysfs works with Secure Boot on. `wrmsr` doesn't (kernel lockdown), so
turning BD PROCHOT off is not an option, and it would only hide the battery's protection anyway.

```sh
cat /sys/class/powercap/intel-rapl:0/constraint_{0,1}_power_limit_uw   # 7000000 12000000
```

On a unit whose firmware already sets lower limits (like the 6500Y one), the cap is harmless.

**Undo:** `sudo systemctl disable --now surface-powercap.service && sudo rm /etc/systemd/system/surface-powercap.service`, then reboot.

## Test it yourself
```sh
sudo dnf install -y kernel-tools msr-tools
(for i in 1 2 3 4; do timeout 60 sh -c 'while :; do :; done' & done
 sudo turbostat --quiet --show Bzy_MHz,PkgWatt,PkgTmp -i 5 -n 12)
```
Unplug the charger first. Drops to a few hundred MHz at low power and temperature mean PROCHOT.
