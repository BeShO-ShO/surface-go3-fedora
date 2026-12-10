# Waydroid: Android 17 (WayDroid-ATV) with Google Play

**Status:** ✅ Works with SELinux enforcing. Touch, audio, network and Play all work; the camera doesn't (not pursued).
Upstream last checked 2026-12-10: 20261017 is still the newest image (no newer OTA channel), Waydroid is still 1.6.3, and #52/#60 are still open, so nothing here changed.
⚠️ Window size isn't updated after rotation (dock stays up in portrait, right third see-through in landscape) ([upstream #60](https://github.com/WayDroid-ATV/waydroid-builds/issues/60)), workaround below.

I moved Waydroid from the official Android 13 image (LineageOS 20 GApps) to the community
[WayDroid-ATV](https://github.com/WayDroid-ATV/waydroid-builds) tablet build **20261017: LineageOS 24.0,
Android 17, GApps** (not their separate Android TV repo). Waydroid 1.6.3 from the Fedora repos, stock kernel
(its Rust binder works), GNOME 51 on Wayland.

## Why it wasn't smooth (and what a newer Android doesn't fix)
The GPU was already used on Android 13: SurfaceFlinger reported
`GLES: Intel, Mesa Intel(R) UHD Graphics 615 (AML-KBL), OpenGL ES 3.2`, and `libgallium_dri.so` (iris) was
loaded in `surfaceflinger`. There was no llvmpipe/SwiftShader and no "Skipped frames". The
`MESA-LOADER: failed to retrieve device information` warnings in logcat are harmless.
The limit is the **2-core Pentium**: a minute after boot the CPU was 88% busy (Play Services, Play Store, the
Google app, Facebook, Chrome all starting at once). Android 17 is not lighter than 13; the tuning below helps more.

Check it yourself:
```sh
sudo waydroid shell -- sh -c 'dumpsys SurfaceFlinger | grep -m1 ^GLES; grep -o "[a-z_]*dri[a-z_]*\.so" /proc/$(pidof surfaceflinger)/maps | sort -u'
```

## Install
Why Android 17 and not 16: the Android 16 OTA channel (`a16-qpr2`) still serves 20260717, which has a
hwcomposer crash loop on Intel iGPUs ([#37](https://github.com/WayDroid-ATV/waydroid-builds/issues/37),
[#49](https://github.com/WayDroid-ATV/waydroid-builds/issues/49)); the fix only exists as an unofficial test build.
The Android 17 release also fixes crashes on non-wlroots compositors (GNOME).

```sh
bash fixes/waydroid/install.sh          # dnf install, SELinux module, waydroid init -f with their OTA server
# start "Waydroid" from the app grid, wait for the first boot, then:
bash fixes/waydroid/tune-android.sh
```
`install.sh` uses WayDroid-ATV's documented method (`waydroid init -f -c …/a17-qpr0/system -v …/a17-qpr0/vendor
-r lineage -s GAPPS`); it doesn't mirror their images. Upgrading in place from Android 13 isn't recommended by
them, so this is a **fresh start**: apps reinstall from Play, app data that isn't synced to Google is lost.
Back up `~/.local/share/waydroid` and `/var/lib/waydroid` first if you want to roll back
(`cp -a --reflink=auto` on btrfs takes no extra space).

## SELinux boot loop (Fedora, Enforcing)
**Symptom:** the first boot never finishes (stuck at the LineageOS boot animation,
[#52](https://github.com/WayDroid-ATV/waydroid-builds/issues/52)). `sudo ausearch -m avc -ts recent` shows
thousands of `avc: denied { call } … scontext=system_u:system_r:spc_t:s0 tcontext=system_u:system_r:container_runtime_t:s0 tclass=binder`.

**Cause:** on these images, Android services started from `/apex` end up in the `spc_t` domain, while
servicemanager runs as `container_runtime_t`. Fedora's policy doesn't allow binder IPC between the two, so every
service aborts and restarts.

**Fix:** with `setenforce 0` (temporary) it booted in 46 s, and the only boot-relevant denials it logged were
binder `call`/`transfer` both ways between those two types. The module
[`waydroid_atv_binder.cil`](../fixes/waydroid/waydroid_atv_binder.cil) allows exactly that and nothing else:
```sh
sudo semodule -i fixes/waydroid/waydroid_atv_binder.cil     # install.sh does this
sudo semodule -r waydroid_atv_binder                       # undo
```
With it, Android 17 boots in about 27 s with SELinux **Enforcing**, with no denials afterwards, also after a reboot.

## Tuning for 2 cores (`tune-android.sh`)
| Setting | Why | Undo (inside `sudo waydroid shell`) |
|---|---|---|
| Animations 0.5× (window, transition, animator) | feels faster, less work per transition | `settings put global <key> 1.0` |
| `device_config activity_manager max_cached_processes 16` (default 1024) | fewer background apps kept alive | `device_config delete activity_manager max_cached_processes` |
| Media volume 15/15 | see Audio below | volume keys in Android |

Kept as is: `suspend_action = freeze` in `/var/lib/waydroid/waydroid.cfg` (the whole container is frozen while no
Waydroid window is open, so it uses no CPU), full-UI mode (multi-window doesn't work on this build, see below), native 1920×1240 rendering
(a lower resolution blurs and the GPU isn't the bottleneck).

Tried and dropped: Android's cached-app freezer (`settings put global cached_apps_freezer enabled`): Android
logs `Freezer disabled` because the LXC container has no per-app cgroups (`/sys/fs/cgroup/uid_*`).

Gotchas:
- Android writes settings to disk asynchronously. Stopping Waydroid right after `settings put` loses them, so
  the script waits 10 s.
- `sudo waydroid shell` hangs while the container is frozen (no window open): `sudo waydroid container unfreeze` first.
- The **Waydroid** launcher starts the container on demand via D-Bus (`id.waydro.Container`), so
  `waydroid-container.service` doesn't need to be enabled.

## Audio: "no sound"
Android's audio reached PipeWire and the speaker (checked with `parec` on the stream and on the sink monitor), but a
test beep peaked at only 1049/32767 (about −30 dBFS): Android's media volume (8/15) scales the samples before
they're sent. At 15/15 the same beep peaked at 18767. Keep Android at max and use the Surface volume rocker /
GNOME slider.

## Touch gestures vs TouchUp
With the [TouchUp](https://github.com/mityax/gnome-extension-touchup) gesture navigation bar enabled, a swipe up
from the bottom edge inside Waydroid went to GNOME (and revealed Dash to Dock) instead of being Android's home
gesture. TouchUp's bottom strip captures touches on the whole stage before any window sees them.

**Fix:** [`fixes/touchup/waydroid-bottom-edge.patch`](../fixes/touchup/waydroid-bottom-edge.patch): if a touch
starts inside the focused window and its app id is `Waydroid` (or `waydroid.<package>` in multi-window mode),
the navigation bar leaves it alone. The Dash to Dock integration hangs off the same gesture, so it's skipped too.
Everywhere else the bottom swipe works as before.
```sh
bash fixes/touchup/apply.sh      # applies the local TouchUp patches that are still needed; then log out and in
```

Left as is: the Waydroid window is maximized, so GNOME's top bar stays above it. A swipe that starts on the top bar
belongs to GNOME; start it just below the bar for Android's notification shade. Ways back to GNOME:
**three-finger swipe up** (GNOME's own gesture, works over Android), a tap on the top bar, or Super / Alt+Tab.

## Dock stays up over Waydroid in portrait
**Symptom:** in portrait, Dash to Dock (intellihide) stays visible on top of Android, also with no keyboard open.
Maximized Linux apps hide it fine. Landscape is fine.

Read live from GNOME Shell (Looking Glass, `global.context.unsafe_mode = true` while testing, off again afterwards):
the Waydroid window was still **1536×992** (its landscape size) on a 1024×1536 portrait screen, so for GNOME it ended
two thirds down the screen and never overlapped the dock. Maximized Files was 1024×1504.

**Cause 1: Waydroid bug (open upstream).** After a rotation Android gets the new size, but the window geometry that
Waydroid told GNOME at window creation is never updated: the hwcomposer only re-sends it when it *rejects* the
offered size (a workaround for Lomiri). Reported as
[WayDroid-ATV/waydroid-builds#60](https://github.com/WayDroid-ATV/waydroid-builds/issues/60). No property works
around it (`persist.waydroid.width/height` pin a fixed size and break rotation).

**The other direction** (started in portrait, rotated to landscape) shows the same bug more visibly: Android draws
the full 1536-wide landscape screen, but GNOME still treats the window as 1024 wide. The right third of Android
(from x = 1024 logical, 1280 physical px) is drawn **see-through**, with the window behind showing through it, because
GNOME only treats the old geometry as the window's opaque part.

**Workaround:** after rotating, long-press the Waydroid icon in the dock → **Stop Waydroid**, then tap the icon again.
The new window gets the right size. Don't use **Quit**: it closes the window and this build never recreates it
(`waydroid.open_windows=0`) until `waydroid session stop`.

**Cause 2: Tabula opened invisibly for Android text fields (fixed).** Waydroid forwards Android's text-field focus to
GNOME, so [Tabula OSK](https://github.com/BeShO-ShO/tabula-osk) auto-opened as well. Android shows its own keyboard,
but Tabula's docked strip still reserved space, so GNOME shrank the window (work area 1504 → 1074 in portrait).
Fix, live without logging out: Tabula preferences → *Stay closed in these apps* → Waydroid, or
```sh
S=~/.local/share/gnome-shell/extensions/tabula-osk@besho-sho/schemas
gsettings --schemadir $S set org.gnome.shell.extensions.tabula-osk auto-show-blocked-apps "['Waydroid.desktop']"
```
(`install.sh` adds it if Tabula is installed.)

## App-grid launchers open nothing
**Symptom:** clicking an Android app (Gmail, Play Store…) in the GNOME app grid shows nothing. The app only
appears after opening **Waydroid** itself, already running inside it.

**Cause:** Waydroid's launchers run `waydroid app launch <package>`. In full-UI mode that starts the app inside
Android but doesn't open the Waydroid window; only `waydroid show-full-ui` (the **Waydroid** launcher) does.
On a cold start the app is also sent before Android has booted, so it can get lost.

**Multi-window mode doesn't help on this build.** With `persist.waydroid.multi_windows true` (and a session
restart) Android starts the app (`dumpsys activity`: resumed, visible, focused), but no window reaches GNOME:
`waydroid.open_windows` stays 0 and `waydroid.task_streams_active` 0, while the hwcomposer composes Android 17's own
desktop mode (`Caption of Task=…`, `VRI-Taskbar`) into one surface. Switched back to full UI
(`waydroid prop set persist.waydroid.multi_windows false`, `waydroid session stop`).

**Fix:** [`fixes/waydroid/launchers/`](../fixes/waydroid/launchers/)
- `waydroid-open-app` runs the launcher's command, then `waydroid show-full-ui`. With no session it starts the
  session through `show-full-ui` (detached) and waits for `sys.boot_completed` before sending the app.
- Waydroid rewrites `~/.local/share/applications/waydroid.*.desktop` on every Android start and on every app
  install or update (`Exec=waydroid app launch …`), so a one-off edit doesn't last. `waydroid-fix-launchers`
  re-points `Exec=` (the app and its *App Settings* action) at the wrapper, run by a systemd user path unit
  whenever that folder changes, and once at login.
```sh
bash fixes/waydroid/launchers/install.sh           # install.sh runs this too
bash fixes/waydroid/launchers/install.sh --undo
```
Tested: a launcher reset to `Exec=waydroid app launch …` was fixed again within 2 s; a cold launch of Gmail from its
launcher started the session, waited for the boot (~40 s) and opened the Waydroid window.

## Google Play certification
Read the GSF ID with root (newer Play Services keep it in GMS's database, not GSF's):
```sh
sudo waydroid shell -- sqlite3 /data/data/com.google.android.gms/databases/gservices.db \
  "select value from main where name='android_id';"
```
Submit the decimal number at <https://www.google.com/android/uncertified>. It can take a while; clearing Play
Store and Play Services data afterwards helps. Apps that use strict Play Integrity checks (banking, some streaming
apps) may still refuse on a custom build. That's expected and not fixable here.

## Not working
- **Camera:** doesn't work in Android, and it's not being pursued. Android's camera service runs (`ro.hardware.camera=v4l2`,
  the external/USB camera provider), but `dumpsys media.camera` reports `Number of camera devices: 0`. Waydroid passes
  `/dev/video*` into the container, but on the Surface those are the raw IPU3 nodes, not UVC webcams, and Android
  has no libcamera to drive them (see [cameras](cameras.md)). The only route would be a `v4l2loopback` device fed from
  libcamera on the host (RPM Fusion akmod, which has to be signed for Secure Boot). That costs CPU while it runs, and the
  image would be no better than in Snapshot, so it isn't worth it here.
