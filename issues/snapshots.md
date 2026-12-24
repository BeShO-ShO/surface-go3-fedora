# Snapshots before package changes

Fedora puts `/` on btrfs but takes no snapshots. With DKMS drivers and a patched libcamera, a bad update
is a real possibility here, so `/` is now snapshotted **before every package change**.

- **How:** the dnf5 `actions` plugin runs [`dnf-snapshot`](../fixes/snapshots/dnf-snapshot), which makes a
  [snapper](http://snapper.io) snapshot. It works for `dnf` and for `dnf5daemon`, which GNOME Software uses.
- **Kept:** the newest 5 (a daily timer removes older ones once they are over an hour old). No hourly snapshots.
- **Not covered:** `/home`, `/boot` (kernels) and per-user Flatpaks. Snapshots are on the same SSD, so they
  are **not a backup**.
- If a snapshot fails, the package change still goes ahead; see `journalctl -t dnf-snapshot`.
- `locate` skips `.snapshots` (`PRUNENAMES` in `/etc/updatedb.conf`).

Install: `sudo bash fixes/snapshots/install.sh` (part of the `system` setup step).

Tested 2026-12-24: snapshots from `dnf` and `dnf5daemon`, restoring one file, and the limit of 5.
The full rollback below has **not** been tried on this machine.

## Use
```sh
sudo snapper list                          # number, date and the command that followed
sudo snapper status 4..0                   # files changed since snapshot 4
sudo snapper undochange 4..0 /etc/foo.conf # put one file back
```
For one bad package, try `sudo dnf history undo last` first.

## Full rollback (untested)
Don't use `snapper rollback`: it expects openSUSE's layout, while Fedora mounts the subvolume named `root`.
From the running system, or a Fedora live USB if it no longer boots (4 = snapshot number):
```sh
sudo mount -o subvolid=5 /dev/nvme0n1p6 /mnt
sudo mv /mnt/root /mnt/root.broken
sudo btrfs subvolume snapshot /mnt/root.broken/.snapshots/4/snapshot /mnt/root
sudo rmdir /mnt/root/.snapshots && sudo mv /mnt/root.broken/.snapshots /mnt/root/
```
Reboot, and in GRUB pick a kernel that was already installed when the snapshot was made. Everything in `/`
goes back, including `/etc` and `/var` (Waydroid's system images too). `root.broken` keeps the old state
until you delete it.

## Undo
```sh
sudo rm /etc/dnf/libdnf5-plugins/actions.d/snapshot.actions /usr/local/sbin/dnf-snapshot
sudo systemctl disable --now snapper-cleanup.timer
sudo snapper delete 1-99999               # the snapshots themselves
sudo snapper delete-config
```
