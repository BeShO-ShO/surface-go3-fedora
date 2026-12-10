# CPU stalls at 400 MHz on battery (firmware power limits too high)

**Status:** ✅ Fixed (battery: 7 W, bursts and clock cap by charge, 3.5 → 2.4 GHz; plugged in: 9 W / 12 W) · **Core i3-10100Y units only**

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

### At low battery
At 15 % the 12 W bursts stall too: under load the clock sat at 400 MHz most of the time and the pack
sagged to 6.72 V. Logins on battery took 17–19 s instead of 9 s on the charger. Burst limits at
13–15 % charge (PL1 7 W, 4 threads loaded, 2 s samples):

| PL2 | Clock |
|---|---|
| 12 W | mostly 400 MHz |
| 10 W | **~490 MHz for 14 s**, then 2,650 |
| 9 W | 2,550 → 2,260 MHz, clean |
| 8 W | 2,430 → 2,260 MHz, clean |
| 7 W (PL1 6 W) | 2,280 → 2,100 MHz, clean |

So the burst limit has to follow the battery level.

### Bursty everyday load needs a clock cap too
All tests above load 4 threads, where the power limit holds the clock near 2.3–2.9 GHz. Everyday use is
different: with Chrome busy (2 threads' worth, in bursts) at 35 % battery, single cores turbo to 3.2–3.9 GHz
and the clock still fell to 400 MHz several times a minute. The current spikes are too short for the power
limit to catch. Per-second average clock, 20 s each, same load:

| Limit | Drops to 400 MHz |
|---|---|
| PL2 12 W, full turbo (3.9 GHz) | 6 |
| PL2 9 W, full turbo | 6 |
| Max clock 2.8 GHz | 2 |
| **Max clock 2.4 GHz** | **0** (steady 2.4 GHz) |

Sustained loads ran at ~2.3 GHz on battery anyway, so the clock cap mostly costs short single-core
peaks, and those ended in stalls. Plugged in, the clock is not capped.

A finer sweep (2026-12-10, battery 27 → 22 %, PL2 9 W) with a repeatable bursty load (4 workers, ~200 ms
busy / ~300 ms idle) and the PROCHOT-active bit (`MSR 0x64F` bit 0) polled every 50 ms:

| Max clock | PROCHOT events / 60 s | Lowest battery voltage |
|---|---|---|
| 2.4 GHz | 0 | 7.09 V |
| 2.5 GHz | 0 | 7.06 V |
| **2.6 GHz** | **0** | **7.00 V** |
| 2.7 GHz | 2 | 6.94 V |
| 2.8 GHz | 0 | 6.94 V |
| 3.9 GHz (none) | 1 | 6.84 V |

Each 100 MHz costs ~40–60 mV of sag; events start near 6.9–7.0 V. This load is milder than real browser use.

The same sweep at higher charge, with a second, heavier pattern (~400 ms busy / ~150 ms idle), 45 s each
(PROCHOT events, light / heavy):

| Max clock | 97 → 90 % | 70 → 63 % | 50 → 44 % | 40 → 34 % |
|---|---|---|---|---|
| 2.6 GHz | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| 2.8 GHz | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| 3.0 GHz | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 (35 %, 7.01 V) |
| 3.2 GHz | 0 / 0 | 0 / 0 | **28** / 1 (44 %) | 0 / **25** (38 %) |
| 3.5 GHz | 0 / 0 | 0 / 0 | 0 / 0 (46–47 %) | – |
| 3.9 GHz (none) | 0 / 0 | 0 / **2** | 0 / 0 (48–49 %) | – |

The safe clock drops sharply below ~45 %. Light-load clocks: 2,600 MHz at the 2.6 GHz cap, ~3,000 at 3.0 GHz,
~3,250 at 3.5 GHz; heavy load stays ~2,600–2,800 MHz either way (the power limits hold it first).

The cause is the battery: 5 years old and kept at full charge, it still shows 95 % capacity but has
~360 mΩ internal resistance (0.4 V sag for +1.1 A at 100 %; a healthy pack is ~100–150 mΩ).

### Plugged in: heat is the limit, and thermald
No battery limit on AC, only heat (fanless). 3 min of 4-thread load per setting:

| PL1 / PL2 | Burst (~20 s) | Sustained | Temperature |
|---|---|---|---|
| 7 / 12 W | 2,900 MHz | 2,315 MHz at 7 W | 63–70 °C |
| **9 / 12 W** | 2,880 MHz | **2,560 MHz at 9 W** | 77–83 °C |
| 9 / 15 W | 3,100 MHz, 93 °C | **~7 W, 2,305 MHz** | 73 °C |
| 15 / 24 W (firmware) | 3,200 MHz, 93 °C in 10 s | **~7 W, 2,320 MHz** | 70–74 °C |

Repeated 30 s bursts with 60 s idle between show why: every burst starts high again (PL2 is untouched),
but when the package reaches ~94 °C, **thermald** (running without a `thermal-conf.xml`) rewrites
PL1 in powercap to 6, then 7 W and keeps it there even after 60 s idle at 42 °C. With 12/20 and 15/24, later
bursts fall to 7 W after ~10 s and average ~2,680 MHz, slower than 9/12 (~2,900 MHz, max 80 °C). 9/15 gained
only 3 % per burst at 87–90 °C, too close to the 94 °C trip. So plugged in: 9 W / 12 W.

## Fix
[`surface-powercap`](../fixes/power-cap/surface-powercap) sets the limits from the power source and
battery level:

| | PL1 (sustained) | PL2 (bursts) | Max clock |
|---|---|---|---|
| Plugged in | 9 W | 12 W | 3.9 GHz (full) |
| Battery ≥ 60 % | 7 W | 12 W | 3.5 GHz |
| Battery 35–59 % | 7 W | 12 W | 3.0 GHz |
| Battery 15–34 % | 7 W | 9 W | 2.6 GHz |
| Battery < 15 % | 7 W | 8 W | 2.4 GHz |

It runs at boot and after resume ([`surface-powercap.service`](../fixes/power-cap/surface-powercap.service)),
every minute to follow the charge ([`surface-powercap.timer`](../fixes/power-cap/surface-powercap.timer)),
and when the charger is plugged in or unplugged ([`90-surface-powercap.rules`](../fixes/power-cap/90-surface-powercap.rules); on this unit the change sometimes only shows up at the next timer run, so allow up to a minute).
The clock cap uses `scaling_max_freq`. If thermald lowers PL1, the script leaves it until the power source
or tier changes (it remembers its own last value in `/run/surface-powercap.last`), so the two don't fight.
It only writes when something changes and logs each change (`journalctl -u surface-powercap`).
[`install.sh`](../fixes/power-cap/install.sh) installs it; the `hardware` setup step runs it.
Checked at 12 %: 8 W bursts hold 2,400–2,500 MHz where 12 W sat at 400 MHz.

Writing the powercap sysfs works with Secure Boot on. `wrmsr` doesn't (kernel lockdown), so turning
BD PROCHOT off is not an option, and it would only hide the battery's protection anyway.

```sh
cat /sys/class/powercap/intel-rapl:0/constraint_{0,1}_power_limit_uw   # e.g. 7000000 12000000
```

The 6500Y unit didn't need this: it never stalled on battery. The cap stays harmless there, since a
6500Y doesn't draw enough power to reach 7 W / 12 W in normal use.

**Undo:** `sudo systemctl disable --now surface-powercap.timer surface-powercap.service && sudo rm /etc/systemd/system/surface-powercap.{service,timer} /etc/udev/rules.d/90-surface-powercap.rules /usr/local/sbin/surface-powercap`, then reboot.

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
