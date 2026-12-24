#!/bin/bash
# Snapshot of / before every dnf / GNOME Software package change, newest 5 kept:
#   sudo bash fixes/snapshots/install.sh
# Needs / on btrfs. Undo and restore: issues/snapshots.md
# SPDX-License-Identifier: MIT
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
[ "$(findmnt -no FSTYPE /)" = btrfs ] || { echo "/ is not btrfs, skipping snapshots"; exit 0; }
rpm -q snapper libdnf5-plugin-actions >/dev/null 2>&1 || dnf install -y snapper libdnf5-plugin-actions
[ -e /etc/snapper/configs/root ] || snapper -c root create-config /
# no hourly snapshots, only the ones made by dnf
snapper -c root set-config TIMELINE_CREATE=no NUMBER_CLEANUP=yes NUMBER_LIMIT=5 NUMBER_LIMIT_IMPORTANT=5
# keep locate from indexing every snapshot
grep -q '^PRUNENAMES' /etc/updatedb.conf || echo 'PRUNENAMES = ".snapshots"' >> /etc/updatedb.conf
install -m 0755 "$here/dnf-snapshot" /usr/local/sbin/dnf-snapshot
install -D -m 0644 "$here/snapshot.actions" /etc/dnf/libdnf5-plugins/actions.d/snapshot.actions
restorecon /usr/local/sbin/dnf-snapshot /etc/dnf/libdnf5-plugins/actions.d/snapshot.actions 2>/dev/null || true
systemctl disable --now snapper-timeline.timer snapper-boot.timer 2>/dev/null || true
systemctl enable --now snapper-cleanup.timer
