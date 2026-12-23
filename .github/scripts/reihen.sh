#!/usr/bin/env bash
# Führt mehrere Godot-Testaufrufe nacheinander aus, schreibt je Aufruf ein Protokoll nach
# testberichte/<name>.log und meldet am Ende alle Fehlschläge (Exit 1, wenn einer rot war).
# Aufruf: reihen.sh "name|args …" "name|args …" …   (GODOT = Pfad zu Godot)
set -u
mkdir -p testberichte
rot=()
for eintrag in "$@"; do
  name="${eintrag%%|*}"
  args="${eintrag#*|}"
  datei=$(grep -o 'res://[^ ]*' <<< "$args" | head -1)
  if [ -n "$datei" ] && [ ! -f "${datei#res://}" ]; then
    echo "--   $name (${datei} fehlt noch, übersprungen)" | tee -a testberichte/zusammenfassung.txt
    continue
  fi
  echo "::group::$name"
  start=$(date +%s)
  # shellcheck disable=SC2086
  timeout 40m "$GODOT" --audio-driver Dummy --path . $args > "testberichte/$name.log" 2>&1
  code=$?
  dauer=$(( $(date +%s) - start ))
  tail -n 40 "testberichte/$name.log"
  echo "::endgroup::"
  if [ $code -eq 0 ]; then
    echo "OK   $name (${dauer}s)" | tee -a testberichte/zusammenfassung.txt
  else
    echo "ROT  $name (Exit $code, ${dauer}s)" | tee -a testberichte/zusammenfassung.txt
    echo "::error title=$name::Exit $code nach ${dauer}s"
    rot+=("$name")
  fi
done
[ ${#rot[@]} -eq 0 ] || { echo "Rot: ${rot[*]}"; exit 1; }
