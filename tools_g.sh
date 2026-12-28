#!/bin/bash
# Runs Godot for this project, one process at a time for the whole machine (memory is tight).
# Usage: bash tools_g.sh <godot arguments...>      e.g.  bash tools_g.sh --headless --fixed-fps 60 --quit-after 20000 res://tests/m_boot.tscn
# Waits up to 15 minutes for another run to finish. A run is cut off after 5 minutes.
G=/c/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe
P="$(cd "$(dirname "$0")" && pwd)"
LOCK="$P/build/godot.lock"
mkdir -p "$P/build"
for i in $(seq 1 450); do
  if mkdir "$LOCK" 2>/dev/null; then break; fi
  # A lock older than 7 minutes is left over from a run that was cut off.
  if [ -n "$(find "$LOCK" -maxdepth 0 -mmin +7 2>/dev/null)" ]; then rmdir "$LOCK" 2>/dev/null; continue; fi
  if [ "$i" = 450 ]; then echo "tools_g: gave up waiting for the Godot lock"; exit 97; fi
  sleep 2
done
trap 'rmdir "$LOCK" 2>/dev/null' EXIT
timeout 300 "$G" --path "$P" "$@" 2>&1
status=${PIPESTATUS[0]}
echo "tools_g: exit $status"
exit "$status"
