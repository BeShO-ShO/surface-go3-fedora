#!/bin/bash
# Install the battery-aware CPU power cap: sudo bash fixes/power-cap/install.sh
# SPDX-License-Identifier: MIT
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
install -m 0755 "$here/surface-powercap" /usr/local/sbin/surface-powercap
install -m 0644 "$here/surface-powercap.service" "$here/surface-powercap.timer" /etc/systemd/system/
install -m 0644 "$here/90-surface-powercap.rules" /etc/udev/rules.d/
restorecon -R /usr/local/sbin/surface-powercap /etc/systemd/system/surface-powercap.* /etc/udev/rules.d/90-surface-powercap.rules 2>/dev/null || true
systemctl daemon-reload
udevadm control --reload
systemctl enable surface-powercap.service surface-powercap.timer
systemctl start surface-powercap.service surface-powercap.timer
