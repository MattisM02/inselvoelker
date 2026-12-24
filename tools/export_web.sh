#!/bin/sh
# Web-Export (Einzel-Thread, braucht keine COOP/COEP-Kopfzeilen) nach builds/web. Aufruf: sh tools/export_web.sh
# Lokal ansehen: python -m http.server 8377 --bind 127.0.0.1 --directory builds/web  ->  http://127.0.0.1:8377/
GODOT="${GODOT:-C:/Users/Mattis/Godot/Godot_v4.8-stable_win64_console.exe}"
mkdir -p builds/web
"$GODOT" --headless --audio-driver Dummy --export-release "Web" builds/web/index.html
