#!/bin/sh
# Probe-Standbilder einer Einstellung: probe.sh <name> <sek> <zeiten> [ordner]
G="${GODOT:-C:/Users/Mattis/Godot/Godot_v4.8-stable_win64_console.exe}"
OUT="${4:-entwuerfe/aufbau_neu/trailer/probe}"
"$G" --audio-driver Dummy --screen 1 --resolution 1280x720 --fixed-fps 30 --disable-vsync --path . \
  res://tools/aufbau_trailer/trailer.tscn -- --shot="$1" --sek="$2" --bilder="$OUT" --bei="$3" 2>&1 | grep -v "^$" | grep -i "trailer\|error\|warn\|script" | head -20
