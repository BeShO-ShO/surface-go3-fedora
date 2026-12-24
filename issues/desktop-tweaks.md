# Desktop tweaks & notes

## On-screen keyboard: Tabula OSK
GNOME's built-in OSK only appears in touch mode and was too limited, so I wrote my own:
**[Tabula OSK](https://github.com/BeShO-ShO/tabula-osk)**. It has a tablet layout, word suggestions,
swipe typing, auto-show on touch, and supports GNOME 50/51. Version 1.5 (November 2026) added an emoji panel
(☺ key left of the space bar), a paste button for recently copied text, a per-app "stay closed" list, and
key repeat for held letters while swipe typing is on.

Things learned while building it:
- Surface hardware buttons (volume `Intel HID 5 button array`, `Power Button`, `Video Bus`) show
  up as **keyboard devices**. Ignore them when deciding "a hardware keyboard is in use".
- GTK and Chromium request the OSK on tap through `Main.inputMethod` `input-panel-state`.
- IBus Typing Booster's slow first start makes GNOME's `IBusManager` time out (4 s), fall back to
  `xkb:us::eng`, and keep a stale engine name. Track `global-engine-changed` instead.
- Typing Booster candidate labels are wrapped in U+202A…U+202C bidi marks; strip `\p{Cf}`.
- On Wayland, new extension JS only loads after logging out and back in. `gnome-extensions disable/enable` doesn't reload modules.
- The shell shares **one** input-method focus between all apps, so moving from one app's text field to
  another's never looks like "focus gained". Track what holds the focus (shell entry or focused window)
  instead. Some apps (Ptyxis) only request the OSK from the second tap on.
- The overview leaves the app behind it with its text focus, so don't auto-show there unless the search
  entry itself was tapped (fixed in Tabula OSK 1.4.1).
- A Clutter actor's `notify::width` / `notify::height` only fire when the size is *set*, not when the
  layout allocates it. To lay out content for the space a widget ends up with (the emoji grid), listen to
  `notify::allocation` and read `actor.allocation`.
- Never destroy a `Clutter.Text` that still has the input-method focus: the next
  `Main.inputMethod.request_surrounding()` crashes gnome-shell (SIGSEGV in `clutter_text_get_buffer`).
  Move the key focus away first. This was a long-standing "random" crash in my headless test runs.
- Clipboard changes: `global.display.get_selection()` emits `owner-changed`; read the text with
  `St.Clipboard`. Password managers tag what they copy with the `x-kde-passwordManagerHint` MIME type,
  so that can be skipped. Don't show clipboard text on the lock screen (`Main.sessionMode.isLocked`).
- Emoji (multi-code-point sequences) go in through `Main.inputMethod.commit()`; they can't be typed as key presses.
- An app can be recognised for per-app rules with `Shell.WindowTracker.get_default().focus_app.get_id()`.
- Type Cover keys dead right after attaching is a cover USB bounce, not the OSK.
  See [Type Cover issues](typecover-dead-after-boot.md).

## Dock
- **Dash to Dock** (supports 51) is the one in use, with autohide + intellihide, together with
  **[TouchUp](https://github.com/mityax/gnome-extension-touchup)** (gesture navigation bar). A short swipe up
  from the bottom edge shows the hidden dock over a maximized window; a longer one opens the overview.
- **TouchUp 1.7.1 + Dash to Dock v110 bug:** the dock slid in during the swipe but never stayed up, with
  `TypeError: this.dock._show is not a function` in the journal on every swipe. Dash to Dock renamed
  `_show()`/`_hide()` to `showDock()`/`hideDock()`. Reported upstream
  ([mityax/gnome-extension-touchup#39](https://github.com/mityax/gnome-extension-touchup/issues/39)).
  Local fix: [`fixes/touchup/dash-to-dock-v110.patch`](../fixes/touchup/dash-to-dock-v110.patch) (also keeps
  the dock up 4 s instead of 2 and lets Dash to Dock decide when to hide it). **Fixed upstream in TouchUp
  1.7.2** (#39 closed 2026-11-17, same approach), so the patch is only needed on 1.7.1.
  [`fixes/touchup/apply.sh`](../fixes/touchup/apply.sh) applies whichever local TouchUp patches are still needed
  (this one only on 1.7.1, plus the [Waydroid bottom-edge patch](waydroid-android.md#touch-gestures-vs-touchup)):
  ```sh
  bash fixes/touchup/apply.sh
  ```
  Log out and back in afterwards.
- **Dock broken after screen rotation** (cover detached → auto-rotate): after rotating, a swipe up went
  straight into the overview (the app shrinks as soon as the finger moves) until locking the screen; once that
  was fixed, the dock appeared but **never hid again** until something on it was tapped. Two bugs, both
  triggered because Dash to Dock destroys and re-creates its docks on every monitor change:
  - **TouchUp 1.7.2** reconnected to the dock at the moment the old one was destroyed, before the new one
    existed, and never looked again; a pending hide timer also fired on the destroyed dock. Reported:
    [mityax/gnome-extension-touchup#42](https://github.com/mityax/gnome-extension-touchup/issues/42).
    Fix: [`fixes/touchup/dash-to-dock-rotation.patch`](../fixes/touchup/dash-to-dock-rotation.patch)
    (reconnects on Dash to Dock's `docks-ready`, cancels the stale timer; also contains TouchUp's unreleased
    2026-11-22 fix), applied by `fixes/touchup/apply.sh`.
  - **Dash to Dock v110**: a dock created at runtime starts visible but with its state set to *hidden*, so
    its hide animation returns early. My one-line fix
    ([ubuntu/dash-to-dock#2796](https://github.com/ubuntu/dash-to-dock/pull/2796)) was closed because
    **v111 fixed it upstream** (#2759: `_animateOut()` only skips when the dock is really slid out).
    Confirmed on the device with v111, no patch. The patch is kept for v110 only; `apply.sh` skips it on v111+.
    Local copy: [`fixes/dash-to-dock/rotation-dock-state.patch`](../fixes/dash-to-dock/rotation-dock-state.patch):
    ```sh
    bash fixes/dash-to-dock/apply.sh
    ```
  - TouchUp's navigation bar is set to stay invisible in touch mode too
    (`navigation-bar-gestures-invisible-mode='always'`); the gestures work the same. Not needed for the fix.
- Tried **Dash2Dock Animated** (dash2dock-lite). It needed `"51"` added to its metadata, plus a local patch:
  the *Show Apps* icon reacted to mouse but not touch, so I added a `touch-event` handler
  (`TOUCH_END` → same toggle) next to `button-press-event` in `dock.js`. Dropped it because the dock
  hid behind maximized windows (probably `autohide-dodge`). Don't run both docks at once.

## Power
- power-profiles-daemon: **Balanced** draws ~4.1 W, versus ~5.5–7 W on Performance.
- On the i3-10100Y the CPU power limits are set by a battery-aware cap in every power mode: 7 W sustained,
  burst limit and clock cap by battery level (3.5 GHz at ≥ 60 % down to 2.4 GHz below 15 %); 9 W / 12 W plugged in. Without it the CPU stalls at 400 MHz on battery
  ([cpu-throttle-battery.md](cpu-throttle-battery.md)).
- Firefox: turn off AV1 (`media.av1.enabled=false`). This iGPU has no AV1 hardware decode, while VA-API
  H.264/HEVC/VP9 works.
- Skipped `powertop --auto-tune`: USB autosuspend makes the Type Cover flaky.
- Only s2idle is available. Hibernate is blocked by Secure Boot lockdown, and the system has zram-only swap.
- Battery: 28.4 Wh design, 94 % health. Linux battery life was better than a fresh Windows install's estimate.

## Login speed
On battery, login (password to desktop) took 17–19 s on the i3-10100Y unit. Most of that was the CPU
stalling at low charge, fixed by the battery-aware power cap ([cpu-throttle-battery.md](cpu-throttle-battery.md)).
Now ~11 s even at 11 % battery. Two things also kept the 2-core CPU busy while GNOME Shell started:
- **IBus emoji preload:** `ibus-extension-gtk3` spent 8.8 s of CPU loading the emoji data at login.
  `org.freedesktop.ibus.panel.emoji load-emoji-at-startup=false` (in `settings.ini`) loads it on first
  use of the emoji picker (Super+.) instead.
- **GNOME Software (tried, removed 2026-12-21):** its catalog refresh (with `dnf5daemon` and `fwupd`) takes
  about a minute of a full core and starts 5 s into the login. A drop-in with `ExecStartPre=/bin/sleep 60`
  kept it out of the login, but clicking the Software icon uses the same service, so opening Software in
  the first minute after login waited for the sleep to end (up to 60 s). Removed; Software starts at login
  as stock again.

Extensions cost only ~0.5–1 s of the login (measured with `disable-user-extensions`), so they stay.

## Small system tweaks
- Set a static hostname (`hostnamectl set-hostname …`). Without one the machine took the ISP's
  reverse-DNS name, which then shows up in every journal line.
- zram swap with zstd instead of the default lzo-rle: `/etc/systemd/zram-generator.conf` with
  `compression-algorithm = zstd`.
- Swap tuned for zram: `/etc/sysctl.d/99-zram.conf` with `vm.swappiness = 100` and `vm.page-cluster = 0`.
  GNOME's Performance mode (tuned `throughput-performance`) sets swappiness 10, meant for swap on a disk.
  Measured in a memory-limited test (1.2 GB limit, 1 GB idle memory + 500 MB of files in use, 2 runs each):
  SSD reads 920 → ~676 MB and the active task 5–10 % faster, but going back to the idle memory took
  0.52 → 0.58 s. 150 was no better than 100. No difference expected while memory is free.
- Disabled `NetworkManager-wait-online` (~6 s of boot, nothing here needs it) and `ModemManager` (no modem).
- Journal capped with `SystemMaxUse=200M` in `/etc/systemd/journald.conf.d/`.

<a id="nas-in-network"></a>
## NAS missing from Files › Network
The Synology NAS showed up on a Windows PC but not in Files › Network here. Sometimes it did show, then it went missing again.
The user journal repeated `gvfsd … wsdd WARNING: could not fetch metadata from: http://BeShO-NASa:5357/…
<urlopen error [Errno -2] Name or service not known>`. WS-Discovery did find the NAS, but the NAS
announces itself by its one-word name, and Fedora couldn't turn that name into an address.

- The network was fine: ping and SMB (445) worked, and the router DNS knows the name
  (`dig BeShO-NASa @<router>` → the NAS IP).
- **Root cause:** `systemd-resolved` never sends a one-word name (no dot) to unicast DNS
  (`ResolveUnicastSingleLabel=no` is the default). It tries only LLMNR, which the NAS doesn't answer. The router hands out
  no search domain, so nothing adds one. `resolvectl query -p dns BeShO-NASa` →
  *No appropriate name servers or networks for name found*. Windows does send these names to DNS.
- Bonjour/mDNS doesn't help here: the NAS answered no `.local` queries, and the Fedora Workstation firewall zone
  doesn't allow `mdns` anyway.
- **Fix:** [`single-label.conf`](../setup/files/etc/resolved-single-label.conf) in `/etc/systemd/resolved.conf.d/`
  with `ResolveUnicastSingleLabel=yes`, then `systemctl restart systemd-resolved`. Files already running
  keeps the failed lookup: `kill $(pgrep -x gvfsd-network)` (or log out and in) and the NAS appears as `smb://BeShO-NASa/`.
- Not used: an `/etc/hosts` line or a bookmark. They work around the lookup instead of fixing it, and break if the NAS IP changes.

## Look
- **Theme:** [Colloid](https://github.com/vinceliuice/Colloid-gtk-theme) Light, installed per user with
  `install.sh -l --tweaks normal`: `-l` also styles libadwaita (GTK 4) apps through `~/.config/gtk-4.0`
  (fixed light; it doesn't follow dark mode), `normal` keeps GNOME's own window buttons instead of
  coloured dots. The top bar needs the **User Themes** extension.
- **Icons:** [Papirus](https://github.com/PapirusDevelopmentTeam/papirus-icon-theme)-Light. It redraws
  every icon, including GNOME's own apps. Tried [MoreWaita](https://github.com/somepaulo/MoreWaita)
  first and removed it: it only adds Adwaita-style icons for apps Adwaita lacks, so GNOME's own app icons stay stock.
- **Cursor:** [Phinger](https://github.com/phisch/phinger-cursors) dark (replaced Bibata Modern, which didn't fit).
- Picked to look modern without imitating macOS or Windows (Colloid's own icon set and coloured
  window buttons were dropped for that reason).
- Undo: [`setup/theme/restore-stock.sh`](../setup/theme/restore-stock.sh), then log out and in.
