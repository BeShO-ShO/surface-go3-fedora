# Better cameras: Intel's IPU3 processing, tuned for the Surface Go 3

Stock Fedora 45 shows both cameras, but dark, plain and only at 1280x720. This sets up
[pkarnakov/surface-go-ipu3-camera](https://github.com/pkarnakov/surface-go-ipu3-camera), which did the hard
part: it runs Intel's own IPU3 image processing with the tuning from Microsoft's Windows driver, on a patched
libcamera. The patches here go on top of its commit `0b56fde`.

**The patches were written by an AI assistant (Claude)** and tested by me on one Surface Go 3 (i3, Fedora 45,
stock kernel 7.3). Please don't report problems with them to that project, libcamera or Fedora.

## What the patches fix

Measured on the tablet, partly against raw frames and against the same cameras in Windows.

| Problem | Cause | Fix |
|---|---|---|
| Green or blue picture edges | The sensors are flipped so that the picture isn't mirrored, the lens shading table wasn't | Mirror the table (`0002`), black level 3584 (`scripts.patch`) |
| Grain | The advanced noise reduction is far too weak with the tuning's values, the colour noise reduction is off | Kernel default weights, 4-6x strength (front) or 3-4.5x (rear), colour noise reduction on (`0002`) |
| Comb lines on soft edges of the rear camera, like interlaced video | At higher gains the `ov8865` tuning's noise reduction is up to twice as strong for red and blue as for green, and 0 for one of the greens; more strength shows it | Same strength for all four channels (`0002`) |
| Rear camera jumps between bright and dim | `ov8865`: gain 2048 (16x) really gives 8x, and the stock driver rounds gains to steps of 128 | Stop at 1920, round in the IPA and make up for it with the exposure (`0002`); not needed with the [patched driver](../../../fixes/rear-camera) |
| Front camera too dark in dim light | `ov5693`: the gain is right up to 62 (3.9x), 64 gives only 2x | Stop at 62 (`0002`) |
| Faint bands moving over the rear camera's picture under 50 Hz lamps | Shortening the exposure for the gain steps left the flicker-free multiples of 10 ms | Choose gain step and exposure as a pair near a multiple of 10 ms (`0002`) |
| Faint bands flipping with every frame of the front camera under 50 Hz lamps, like interlacing | The `ov5693` driver reports a 167.68 MHz pixel clock, measured it is 160 MHz: exposures were 4 % off the 10 ms multiples | Use 160 MHz (`0002`) |
| Exposure hunts | Statistics were matched to a frame by exposure *or* gain | Match both (`0002`) |
| One-frame flashes | libcamera assumes that a gain takes 1 frame, both sensors take 2 | Control delays for both sensors (`0106`) |
| Rear camera out of focus | Intel's autofocus never found the peak here; the driver's line time is 2-4x off | Own contrast autofocus in small steps, corrected line time (`0002`) |
| At most 1280x720 | libcamera's IPU3 pipeline advertises no more | Advertise up to the full frame, 1280x720 stays the default (`0104`) |
| Picture too zoomed in | The crop search tries all heights for the first width only | Try them for each width (`0105`) |

## Install

Needs Fedora 45, about 12 GB of free disk while it runs, and a few GB of downloads. The builds take a while on
the tablet, and `install-libcamera.sh` asks for the password.

```bash
sudo dnf install git podman unzip e2fsprogs gcc make
setup/camera/intel-ipu3/install.sh
```

Chrome and Chromium see no camera until `chrome://flags/#enable-webrtc-pipewire-camera` is *Enabled*.

> [!NOTE]
> I ran these steps one by one while developing the patches. The all-in-one `install.sh` itself has not been
> run from start to finish.

**Good to know**
- It runs closed Intel libraries, taken from a ChromeOS image, under your user account. This repo contains none
  of the Intel or Microsoft files: the scripts download them from Google and Microsoft.
- It replaces Fedora's libcamera and locks its version, so updates that need a newer one are held back. Undo it
  before upgrading to Fedora 46.
- Flicker reduction is for 50 Hz mains.

## Undo

```bash
cd ~/src/surface-go-ipu3-camera && ./install-ipa.sh --uninstall
sudo dnf versionlock delete 'libcamera*'
sudo dnf distro-sync 'libcamera*'
systemctl --user restart wireplumber
```

## Limits

- With the stock driver the rear camera runs at 15 fps above 1280x720. The [patched driver](../../../fixes/rear-camera)
  makes it 30, as in Windows, and refocusing takes about 1 second.
- Dim light stays grainier and darker than in Windows, which lowers the frame rate to collect more light.
- Temporal noise reduction stays off: it left trails behind movement.

## Licences

`0002` is for [ipu3-ipa](https://gitlab.freedesktop.org/camera/ipu3-ipa) and, like it, Apache-2.0; the noise
reduction weights in it are the defaults from the Linux kernel's `ipu3-tables.c` (GPL-2.0). `0104`-`0106` are for
libcamera, LGPL-2.1-or-later. `scripts.patch` follows surface-go-ipu3-camera (Apache-2.0). `install.sh` is MIT.
