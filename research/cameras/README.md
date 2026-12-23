# Camera research: Surface Go 3

How the problems behind the [camera setup](../../setup/camera/intel-ipu3/README.md) and the
[rear camera driver patch](../../fixes/rear-camera) were found: measurements, tools and draft reports for the
kernel developers. For the short version see [issues/cameras.md](../../issues/cameras.md).

The work was done by an AI assistant (Claude) on one Surface Go 3 (i3, Fedora 45, kernel 7.3.10, libcamera 0.7.2)
in December 2026, with me checking the picture. Treat the figures as measurements of one device.

## Reports

| File | About | State |
|---|---|---|
| [reports/ov8865.txt](reports/ov8865.txt) | Rear: half frame rate in unbinned modes, gain 2048 wraps; with a proposed change | not sent |
| [reports/ov5693.txt](reports/ov5693.txt) | Front: pixel rate 4.8 % too high, gain not monotonic | not sent |

## Sensor timing

| | Driver says | Measured |
|---|---|---|
| `ov8865` 3264x2448, line | 13.5 us | 27 us (15 fps); 13.5 us (30 fps) with the patch |
| `ov8865` 1632x1224, line | 6.7 us | 26.7 us |
| `ov5693` 2592x1944, frame | 33.31 ms | 34.91 ms, which is 160 MHz instead of 167.68 MHz |
| Both, delay of a new gain | 1 frame (libcamera's default) | 2 frames |

**Lamp flicker as a clock.** Lamps on 50 Hz mains pulse every 10 ms. With a rolling shutter that gives bands, and
they vanish when the exposure is a whole number of pulses. Stepping through the exposure and looking for the
minimum shows how many lines 10 ms really are. Front camera, 1920x1080:

| Exposure (lines) | Bands | | Exposure (lines) | Bands |
|---|---|---|---|---|
| 300 | 3.68 % | | 860 | 1.18 % |
| 440 | 1.65 % | | 1000 | 0.90 % |
| 510 | 0.86 % | | 1140 | 0.27 % |
| **580** | **0.19 %** | | **1210** | **0.13 %** |
| 650 | 0.53 % | | 1280 | 0.34 % |
| 720 | 0.92 % | | 1350 | 0.47 % |

160 MHz / 2688 predicts minimums at 595 and 1190 lines, 167.68 MHz at 624 and 1248.

## Analogue gain

`ov5693`, raw frames, black level subtracted, relative to control value 16 (7.3 driver: register = value x 16):

| Control value | 16 | 47 | 56 | 62 | 64 | 96 | 120 | 126 |
|---|---|---|---|---|---|---|---|---|
| Signal | 1.0 | 3.0 | 3.6 | **4.0** | **2.0** | 3.0 | 3.6 | 1.9 |

`ov8865`: follows the control value up to 2047 in steps as fine as 1, 2048 gives half. The driver offers steps of
128 up to 2048.

## What the fixes changed

Each pair was measured in the same place shortly after each other. Bands depend on the light and on movement, so
other runs can read higher.

| | Before | After |
|---|---|---|
| Rear camera, 1920x1080 | 15 fps | 30-31 fps |
| Lamp bands, front, 1920x1080 | 0.23-0.24 % | 0.04-0.07 % |
| Lamp bands, rear, 1920x1080 | 0.43-0.52 % | 0.07-0.16 %; 0.03 % in one run with the patched driver |
| Extra comb lines from noise reduction, rear | 37 % (soft), 52 % (sharp) | 9 %, 2 % |
| Refocusing, rear, from five blurred positions | up to more than 2 s | 0.5-1.1 s |
| Width shown at 1920x1080, front (calculated) | 83 % | 97 % |

## Windows for comparison

Measured on the same tablet in Windows (camera drivers 30.18305.6.5127):

| | Rear | Front |
|---|---|---|
| Frame rate, 1280x720 and 1920x1080, daylight | 29.7 fps | 30 fps |
| Exposure, daylight | 30 ms, constant | 20-31 ms |
| Dim light, 1280x720 | 15 fps, 66.6 ms | 18-30 fps, 30-54 ms |
| Refocusing | about 1 s, in steps of 4-40 units about every 100 ms | no autofocus |

The rear sensor's full size mode in the Windows driver is nearly the same as in Linux, except for a line length
(HTS) of 1942 instead of 3888 and a slightly faster MIPI clock. That was the hint for the frame rate bug.

This repository contains no Microsoft or Intel files and no pictures or recordings.

## Tools

Python 3 without extra modules; `cam` is from `libcamera-tools`. Usage is in the first line of each file. Close other
camera apps first.

In a terminal, `cam` uses the camera setup's processing only after
`export LIBCAMERA_IPA_MODULE_PATH=~/.local/lib/libcamera-ipu3-intel`; without it you measure libcamera's own.

| Tool | For |
|---|---|
| [ctl.py](tools/ctl.py) | Set a sensor's exposure and gain |
| [rawstat.py](tools/rawstat.py), [black.py](tools/black.py) | Brightness and black level of raw frames |
| [scan.py](tools/scan.py), [bandrun.py](tools/bandrun.py) | Lamp bands, for an exposure scan or a normal recording. `scan.py` needs an IPA changed to step the exposure every 10 frames from frame 12 |
| [grain3.py](tools/grain3.py) | Grain |
| [aflog.sh](tools/aflog.sh) | Focus trace; needs the IPA from the camera setup |
| [ovtab.py](tools/ovtab.py) | List the register tables in your own copy of the Windows driver |
| [htstest.py](tools/htstest.py), [gaintest.py](tools/gaintest.py) | Write to the running `ov8865` over I2C and restore it |

> [!WARNING]
> `htstest.py` and `gaintest.py` need root and write directly to a sensor on I2C bus 2, where it is on the Surface
> Go 3. They check the sensor's ID before they write, but don't run them on another device without checking the bus.

Example, brightness of a raw frame of the front camera (`cam -l` shows the camera's number):

```bash
cam -c 1 --capture=3 --stream role=viewfinder,width=1280,height=720 --stream role=raw,width=2592,height=1944 --file="f-#.bin"
python3 tools/rawstat.py f-*stream1* 2592 1944 front
```
