#!/bin/sh
# Web-Export (Einzel-Thread, braucht keine COOP/COEP-Kopfzeilen) nach builds/web. Aufruf: sh tools/export_web.sh
# Lokal ansehen: python -m http.server 8377 --bind 127.0.0.1 --directory builds/web  ->  http://127.0.0.1:8377/
# Die Musik steckt im Web nicht in index.pck (Vorgabe „Web“ schließt assets/music/ aus), sondern in
# musik_<prüfsumme>.pck daneben; musik.json nennt das Paket. Das Spiel lädt es nach dem ersten Menübild nach
# (scripts/platform/web_musik.gd). Alle Dateien in builds/web gehören zusammen auf den Server.
GODOT="${GODOT:-C:/Users/Mattis/Godot/Godot_v4.8-stable_win64_console.exe}"
mkdir -p builds/web
# Godot soll builds/ nie einlesen (sonst liegen .import-Dateien neben den Web-Dateien).
[ -f builds/.gdignore ] || : > builds/.gdignore
"$GODOT" --headless --audio-driver Dummy --export-release "Web" builds/web/index.html || exit 1
"$GODOT" --headless --audio-driver Dummy -s res://tools/musik_pack.gd -- --out=builds/web || exit 1
