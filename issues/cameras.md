# Cameras

**Status:** ✅ Work on the stock kernel; good picture with an [optional setup](../setup/camera/intel-ipu3/README.md)

The Surface Go 3 has three sensors behind an Intel IPU3: front `ov5693`, rear `ov8865` (with
`dw9719` autofocus motor) and the IR `ov7251`. On Fedora 45 / kernel 7.3 all of the drivers are in
the stock kernel and bind at boot (no linux-surface kernel or DKMS needed):

```
ipu3-cio2 0000:00:14.3: Connected 3 cameras
```

libcamera lists the front and rear cameras (`cam -l`). Apps reach them through PipeWire
(`pipewire-plugin-libcamera`), e.g. GNOME's Camera app.

## Stock Fedora

- No tuning file for these sensors: libcamera falls back to `uncalibrated.yaml`, and the picture is dark
  and plain.
- Apps get at most 1280x720. A request for a small 16:9 size such as 640x360 can crash WirePlumber
  (libcamera 0.7.2).

## With Intel's processing (what I use)

[setup/camera/intel-ipu3](../setup/camera/intel-ipu3/README.md) installs
[surface-go-ipu3-camera](https://github.com/pkarnakov/surface-go-ipu3-camera) with fixes for this tablet:

- natural colours without green or blue edges, much less grain
- sizes up to 2560x1600 (front) and 3200x2400 (rear) in apps, and a wider view
- working autofocus on the rear camera
- steady exposure

It uses closed Intel libraries and holds libcamera at one version, so it is not part of `setup.sh`.

## Rear camera at 30 fps

The stock driver runs the rear camera at 15 fps above 1280x720. [fixes/rear-camera](../fixes/rear-camera) is a
small DKMS patch that makes it 30 fps, like Windows, and gives the gain fine steps:

```bash
sudo bash fixes/rear-camera/install.sh   # then restart
```

The cause: without binning the sensor counts its line length in clock cycles of two pixels each, and the driver
programs pixels, twice as many as needed. Found by comparing register values with the Windows driver, whose
other timing for this mode is nearly the same. Trade-off: the longest exposure at these sizes drops from 67 to
33 ms, so dim scenes get darker or grainier. For kernel 7.3 only; later kernels load Fedora's own driver.

The patch is GPL-2.0 like the driver. I run the same patched source on my tablet, installed with DKMS by hand;
this `install.sh`, which downloads the source first, has not been run as a whole.

## Sensor quirks found on the way

Measured from raw frames; useful to anyone working on these drivers. Details, tools and draft reports for the
kernel developers: [research/cameras](../research/cameras/README.md).

- `ov8865`: analogue gain works in fine steps up to 2047 (16x), but the driver offers steps of 128, and its
  maximum, 2048, gives only 8x.
- `ov5693`: analogue gain is linear up to 62 (3.9x); 64 gives 2x, and nothing above reaches 4x.
- `ov5693`: the driver reports a pixel rate of 167.68 MHz; frame time and lamp flicker both measure 160 MHz.
- Both: a new gain takes effect after 2 frames, like the exposure.
- Both: the black level is about 16 (10 bit); the Windows tuning expects 64.

## Known limits

- The IR camera binds but nothing uses it (no Windows Hello-style face login).
- Apps that only speak V4L2 see the raw IPU3 nodes, not a usable webcam; they need PipeWire camera
  support. In Chrome: `chrome://flags/#enable-webrtc-pipewire-camera`.
