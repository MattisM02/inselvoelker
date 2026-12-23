extends SceneTree
## Empfänger für Godots eingebauten Profiler (wie der Editor): Start mit
##   godot --headless --path . --script res://tools/prof_server.gd -- [--port=6008] [--secs=120] [--spike=25] [--incl]
## und dann das Spiel mit --remote-debug tcp://127.0.0.1:6008 starten. Gibt am Ende die teuersten
## Skriptfunktionen aus (gesamt und in Bildern über --spike ms).

var _port := 6008
var _secs := 120.0
var _spike := 25.0
## Bilder mit mehr Skriptzeit als das einzeln auflisten (--detail=ms).
var _detail := 20.0
## --incl: je Ruckler-Bild auch die Funktionen nach Gesamtzeit (Aufrufpfad).
var _incl := false
var _server := TCPServer.new()
var _peer: StreamPeerTCP
var _t0 := 0
var _sigs := {}
var _total := {}
var _in_spikes := {}
var _frames := 0
var _spike_frames := 0
var _first := {}
## Nur während einer Messung des Probelaufs (MESSUNG START …) zählen; Laden fällt so heraus.
var _phase := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--port="):
			_port = int(a.get_slice("=", 1))
		elif a.begins_with("--secs="):
			_secs = float(a.get_slice("=", 1))
		elif a.begins_with("--detail="):
			_detail = float(a.get_slice("=", 1))
		elif a == "--incl":
			_incl = true
		elif a.begins_with("--spike="):
			_spike = float(a.get_slice("=", 1))
	_server.listen(_port, "127.0.0.1")
	print("Warte auf Port ", _port)
	_t0 = Time.get_ticks_msec()


func _process(_d: float) -> bool:
	if _peer == null:
		if _server.is_connection_available():
			_peer = _server.take_connection()
			_peer.set_no_delay(true)
			print("Verbunden")
			_send("profiler:servers", [true, [512, true]])
			_t0 = Time.get_ticks_msec()
		return false
	_peer.poll()
	if _peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		_report()
		return true
	while _peer.get_available_bytes() >= 4:
		var msg = _peer.get_var(true)
		_handle(msg)
	if (Time.get_ticks_msec() - _t0) / 1000.0 > _secs:
		_report()
		return true
	return false


func _send(cmd: String, data: Array) -> void:
	_peer.put_var([cmd, 1, data])


func _handle(msg) -> void:
	if not msg is Array or msg.size() < 3:
		return
	var cmd: String = msg[0]
	var data: Array = msg[2] if msg[2] is Array else []
	if not _first.has(cmd):
		_first[cmd] = true
		print("Nachricht ", cmd, " (", data.size(), ")")
	if cmd == "servers:function_signature":
		# [name, id, name, id, ...]
		for i in range(0, data.size() - 1, 2):
			_sigs[int(data[i + 1])] = str(data[i])
	elif cmd == "output":
		var text := str(data)
		if "MESSUNG START " in text:
			_phase = text.get_slice("MESSUNG START ", 1).get_slice("\"", 0).get_slice("]", 0).strip_edges()
			print("Phase ", _phase)
		elif "PERF " in text and "Bilder," in text:
			_phase = ""
	elif cmd == "servers:profile_frame":
		if not _first.has("roh"):
			_first["roh"] = true
			var ints: Array = []
			for j in data.size():
				if typeof(data[j]) == TYPE_INT and int(data[j]) > 50:
					ints.append([j, data[j]])
			print("ROH ", data.size(), " ", str(ints.slice(0, 12)), " typ ", typeof(data[data.size() - 5]))
		_frame(data)


## Aufbau (core/debugger, ServersDebugger::ServersProfilerFrame::serialize):
## frame_number, frame_time, process_time, physics_time, physics_frame_time, script_time,
## Anzahl Server, je Server [Name, Anzahl Funktionen, je Name/Zeit], Anzahl Skriptfunktionen, je 4 Werte.
func _frame(d: Array) -> void:
	var i := 0
	i += 1  # frame_number
	var frame_ms := float(d[i]) * 1000.0
	i += 5
	# Hinten stehen die Skriptfunktionen: Anzahl Werte (5 je Funktion), dann die Werte. Von vorn die Stelle suchen, an der das aufgeht.
	var nfun := 0
	for j in range(i, d.size()):
		if typeof(d[j]) == TYPE_INT and int(d[j]) + j + 1 == d.size():
			nfun = int(d[j]) / 5
			i = j + 1
			break
	if _phase == "":
		return
	_frames += 1
	var rows: Array = []
	var sum := 0.0
	var native := 0.0
	for f in nfun:
		rows.append([_sigs.get(int(d[i]), str(d[i])), float(d[i + 2]), float(d[i + 3]), float(d[i + 4])])
		sum += float(d[i + 2])  # Eigenzeit
		native += float(d[i + 4])
		i += 5  # Signatur, Aufrufe, Eigenzeit, Gesamtzeit, eingebaute Zeit
	# Ruckler: die Skripte allein brauchen in diesem Bild mehr als --spike ms.
	var spike := sum * 1000.0 > _spike
	if spike:
		_spike_frames += 1
	if (sum + native) * 1000.0 > _detail:
		rows.sort_custom(func(a, b): return a[1] + a[3] > b[1] + b[3])
		var top: Array = []
		for r in rows.slice(0, 7):
			top.append("%s %.1f/%.1f" % [str(r[0]).get_file().replace(".gd::", ":"), r[1] * 1000.0, r[3] * 1000.0])
		print("BILD %.1f ms Skript, %.1f ms eingebaut [%s]: %s" % [sum * 1000.0, native * 1000.0, _phase, ", ".join(top)])
		if _incl:
			# Nach Gesamtzeit inkl. Aufrufe: zeigt den Aufrufpfad (äußere Funktionen zuerst).
			rows.sort_custom(func(a, b): return a[2] > b[2])
			var path: Array = []
			for r in rows.slice(0, 16):
				path.append("%s %.1f" % [str(r[0]).get_file().replace(".gd::", ":"), r[2] * 1000.0])
			print("  INKL ", ", ".join(path))
	for r in rows:
		var a: Array = _total.get(r[0], [0.0, 0.0, 0])
		a[0] += r[1]
		a[1] += r[2]
		a[2] += 1
		_total[r[0]] = a
		if spike:
			var b: Array = _in_spikes.get(r[0], [0.0, 0.0])
			b[0] += r[1]
			b[1] += r[2]
			_in_spikes[r[0]] = b


func _report() -> void:
	print("Bilder %d, davon über %.0f ms: %d" % [_frames, _spike, _spike_frames])
	print("== Gesamt, nach Eigenzeit (ms) ==")
	_top(_total, 0, 30)
	print("== In Rucklern, nach Gesamtzeit inkl. Aufrufe (ms) ==")
	_top(_in_spikes, 1, 40)
	print("== In Rucklern, nach Eigenzeit (ms) ==")
	_top(_in_spikes, 0, 30)


func _top(m: Dictionary, k: int, n: int) -> void:
	var keys := m.keys()
	keys.sort_custom(func(a, b): return m[a][k] > m[b][k])
	for name in keys.slice(0, n):
		print("  %9.1f  %9.1f  %s" % [m[name][0] * 1000.0, m[name][1] * 1000.0, name])
