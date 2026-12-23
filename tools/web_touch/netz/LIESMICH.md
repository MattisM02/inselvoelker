# Prototyp: Online im Browser (nur lokal)

Nicht Teil des Spiels. Zeigt, dass Schlüsselaustausch, Verschlüsselung und Protokoll des Spiels im Web-Export über
WebRTC-Datenkanal und über ein WebSocket-Relay laufen (Browser↔Browser, exe↔Browser, exe↔exe). Befund:
`tools/web_touch/doku/netz_befund.md`, Belege: `logs/`.

## Was fehlt hier absichtlich

Die Zusatzbibliothek webrtc-native (Binärdateien, 37 MB) ist nicht eingecheckt. Für die Fälle mit exe:

1. Release `1.2.2-stable` von https://github.com/godotengine/webrtc-native/releases herunterladen
   (Paket für GDExtension, enthält `addons/webrtc_native/`).
2. Nach `proto/` entpacken, sodass `proto/addons/webrtc_native/webrtc_native.gdextension` existiert.

Die Fälle Browser↔Browser brauchen sie nicht.

## Ablauf

1. `proto` exportieren: `godot --headless --path tools/web_touch/netz/proto --export-release "Web" build/web/index.html`
2. `node tools/web_touch/netz/run.mjs all` (startet `sig.mjs` als Signalisierung und Relay auf 127.0.0.1 und Chrome ohne Fenster)

`dl/`, `proto/addons/`, `proto/build/` und `proto/.godot/` sind per `.gitignore` ausgeschlossen.
