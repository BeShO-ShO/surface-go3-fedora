#!/bin/bash
# Android-side settings for a 2-core Surface Go 3. Run while Waydroid is running (after first boot).
# All are plain Android settings; undo commands are in issues/waydroid-android.md.
set -e
waydroid status | grep -q 'Session:.*RUNNING' || { echo "Start Waydroid first."; exit 1; }
# The container freezes when no Waydroid window is open, and 'waydroid shell' then hangs:
sudo waydroid container unfreeze 2>/dev/null || true
sudo waydroid shell -- sh -c '
  # shorter animations
  settings put global window_animation_scale 0.5
  settings put global transition_animation_scale 0.5
  settings put global animator_duration_scale 0.5
  # keep at most 16 cached background processes (default 1024)
  device_config put activity_manager max_cached_processes 16
  # media volume at max: Android scales its audio before PipeWire, at 8/15 it was ~-30 dB (inaudible)
  cmd media_session volume --stream 3 --set 15
  # give Android time to write settings to disk before anything stops it
  sleep 10
  echo "animations: $(settings get global window_animation_scale)  max_cached: $(device_config get activity_manager max_cached_processes)"
'
