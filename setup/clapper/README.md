# Patched Clapper 0.10.0

A patch for [Clapper](https://github.com/Rafostar/clapper), Rafostar's GNOME media player, that makes it
nicer to use with a touchscreen and long playlists. This is an unofficial local build, not a fork and not
supported by the Clapper project: please don't report problems with it upstream.

**The code was written by an AI assistant (Claude)** from my requirements, and tested by me on a
Surface Go 3 with Fedora/GNOME. I asked upstream whether AI-assisted contributions are welcome in
[Rafostar/clapper#638](https://github.com/Rafostar/clapper/issues/638).

## What it changes

**Touch**
- Double-tap the left/right edge to seek; further single taps on that edge keep seeking for about a second.
  Edge taps no longer pause the video. Hold the second tap to seek continuously.
- Swipe sideways, or double-tap one half with two fingers, for the next/previous item.
- Pinch to zoom, drag with one finger to pan. Zoom resets on the next item.

**Playback**
- Next/Previous respect shuffle: Next picks a random unplayed item, Previous goes back through what was played.
- The picture updates while seeking.

**Playlist**
- *Add Folder…* queues all media in the chosen folders, including subfolders, in natural filename order.
- *Sort* by name, date modified or size, or reverse the order.
- *Delete Playing File…* (or the Delete key) moves the file to the trash or deletes it permanently. It asks first.

## Files

| File | |
|---|---|
| `clapper-0.10.0-local.patch` | the changes, against tag `0.10.0` |
| `com.github.rafostar.Clapper.json` | Flatpak manifest: rebuilds Clapper with the patch on top of the Flathub app |
| `clapper-folder` | command that queues folders (recursively) or files: `clapper-folder [--enqueue] DIR\|FILE...` |
| `play-in-clapper` | the same from Files: right-click › Scripts › Play in Clapper (needs `clapper-folder` in `~/.local/bin`) |

## Build and install

`setup.sh apps` does this as part of the [whole setup](../../SETUP.md). For Clapper alone, with
`flatpak-builder` installed, run in this folder:

```bash
flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
B=~/.cache/sgo3-setup/clapper; mkdir -p "$B"
flatpak-builder --user --install --force-clean --install-deps-from=flathub \
    --state-dir="$B/state" "$B/build" com.github.rafostar.Clapper.json
flatpak make-current --user com.github.rafostar.Clapper local
```

It installs as branch `local`, next to the Flathub version. The manifest gives the app access to your
whole home folder (`--filesystem=home`).

Remove it again:

```bash
flatpak uninstall --user com.github.rafostar.Clapper//local
```

The patch only targets 0.10.0 and has to be rebased for newer Clapper versions.

## License

The patch is **not** under this repo's MIT license. It follows the license of the Clapper files it changes:

- `src/bin/clapper-app/`: [GPL-3.0-or-later](https://github.com/Rafostar/clapper/blob/0.10.0/COPYING-GPL)
- `src/lib/`: [LGPL-2.1-or-later](https://github.com/Rafostar/clapper/blob/0.10.0/COPYING-LGPL)

The manifest and the two scripts are [MIT](../../LICENSE), like the rest of the repo.
