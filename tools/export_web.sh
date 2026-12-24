#!/bin/sh
# Web-Export (Einzel-Thread, braucht keine COOP/COEP-Kopfzeilen) nach builds/web.
# Aufruf: sh tools/export_web.sh            nur exportieren (z. B. CI)
#         sh tools/export_web.sh --vorrat   dazu den Shader-Vorrat aufnehmen (docs/web.md, „Erster Start“):
#                                           braucht Node >= 22, Python und Chrome mit echter Grafikkarte; dauert
#                                           einige Minuten, weil im Browser eine ganze Partie durchläuft.
# Lokal ansehen: python -m http.server 8377 --bind 127.0.0.1 --directory builds/web  ->  http://127.0.0.1:8377/
# Die Musik steckt im Web nicht in index.pck (Vorgabe „Web“ schließt assets/music/ aus), sondern in
# musik_<prüfsumme>.pck daneben; musik.json nennt das Paket. Das Spiel lädt es nach dem ersten Menübild nach
# (scripts/platform/web_musik.gd). Alle Dateien in builds/web gehören zusammen auf den Server.
# Veröffentlichen: docs/deploy.md (macht Mattis selbst).
GODOT="${GODOT:-C:/Users/Mattis/Godot/Godot_v4.8-stable_win64_console.exe}"
PORT="${IV_VORRAT_PORT:-8391}"
mkdir -p builds/web
# Godot soll builds/ nie einlesen (sonst liegen .import-Dateien neben den Web-Dateien).
[ -f builds/.gdignore ] || : > builds/.gdignore
# Ein Vorrat aus einem älteren Stand passt nicht mehr sicher zu den Shadern: nie stehen lassen.
rm -f builds/web/shader_vorrat.bin
"$GODOT" --headless --audio-driver Dummy --export-release "Web" builds/web/index.html || exit 1
"$GODOT" --headless --audio-driver Dummy -s res://tools/musik_pack.gd -- --out=builds/web || exit 1
[ -f builds/web/index.wasm ] || { echo "Export fehlgeschlagen: builds/web/index.wasm fehlt"; exit 1; }
# Seitendateien (tools/web/iv_*.js, iv_seite.css, datenschutz.html) dazulegen, Prüfsummen (SRI) setzen und die Seite
# prüfen: keine eingebetteten Skripte/Stile, Inhaltsrichtlinie, keine Schlüssel (docs/security.md). Braucht Node.
node tools/web/seite_sichern.mjs builds/web || exit 1

if [ "$1" = "--vorrat" ]; then
	python -m http.server "$PORT" --bind 127.0.0.1 --directory builds/web > /dev/null 2>&1 &
	SERVER=$!
	sleep 2
	# 1. Menü und eine ganze klassische Partie bis zum Sieg (Autoplay), 2. Archipel: Partie starten und laufen lassen.
	node tools/web/start_messen.mjs --port=9361 "--url=http://127.0.0.1:$PORT/?arg=--&arg=--qa-autoplay" \
		--sekunden=1500 "--bis=RELEASE_AUTOPLAY (OK|FEHLER)" --aufnehmen=builds/web/shader_vorrat.bin --kurz
	node tools/web/start_messen.mjs --port=9362 "--url=http://127.0.0.1:$PORT/" --sekunden=75 \
		--tasten=klick:640x600,Escape,Enter,ArrowUp,ArrowUp,ArrowUp,ArrowUp,ArrowUp,ArrowRight,ArrowDown,ArrowDown,ArrowDown,ArrowDown,ArrowDown,Enter,3000,Enter,1500,Enter,1500,Enter \
		--danach=90 --aufnehmen=builds/web/shader_vorrat.bin --dazu --kurz
	kill "$SERVER" 2> /dev/null
	ls -la builds/web/shader_vorrat.bin
fi
