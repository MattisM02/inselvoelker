extends SceneTree
## Echte Online-Partien in mehreren Prozessen, ohne Bildschirm. Aufruf:
##   godot --headless --audio-driver Dummy --path . -s res://tests/online_multi_test.gd             (alle Fälle, < 6 min)
##   godot --headless --audio-driver Dummy --path . -s res://tests/online_multi_test.gd -- --quick  (Schnellvariante, < 90 s)
##   … -- --case=N [--log]   (ein Fall; --log: Ablauf ausgeben)
## Je Fall startet dieser Prozess einen Host-Prozess, der Host 1–3 Gast-Prozesse (insgesamt 2–4 echte Godot-Prozesse,
## verschlüsselte Verbindungen über 127.0.0.1, auf Wunsch über den Störer tests/lossy_link.gd mit Verzögerung,
## Schwankung, Umordnung und Verlust). Computer spielen auf allen Plätzen bis zum Sieg, klassisch und Archipel: die
## Plätze der Gäste jeweils im Gast-Prozess über den Spiegel (jede Aktion ein Wunsch an den Host).
## Nach jedem Schritt des Hosts (jede Nachricht n) hält jeder Prozess eine Prüfsumme des öffentlichen Stands fest
## (je Feld eine eigene). Am Ende vergleicht der Host alle: Desync = Fehler mit Zug, Nummer und den Feldern, die abweichen.
## Störungen je Fall: Leitung weg (kurz), viel Verlust (eine Zeit lang), Gast trennt und kommt zurück, Gast schließt
## das Spiel und tritt mit seiner Kennung neu bei (neuer Prozess), Host-Fenster ohne Fokus (Host fragt nur alle 160 ms
## nach), Online fortsetzen mit neuem Code, ein Gast fehlt und der Computer übernimmt (X), der Fehlende wird danach
## abgewiesen, gleichzeitige Eingaben (Gäste schicken außerhalb ihres Zugs Wünsche, jeder genau einmal beantwortet; Abwerfen alle
## zugleich), Handel über das Netz (klassisch Angebot und Antwort, Archipel Handelstisch in beide Richtungen),
## Klau-Minispiel über das Netz bei verdeckten Rohstoffen (der Gast zieht selbst und erfährt nichts, was er nicht
## sehen darf: kein Zufall, keine fremden Karten, kein fremder Diebstahl).
## Exit-Code 0 = alles bestanden.

const Game = preload("res://scripts/core/game.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const ABot = preload("res://scripts/archipel/a_bot.gd")
const ANetDesk = preload("res://scripts/archipel/a_net_desk.gd")
const NetArchipel = preload("res://scripts/net/net_archipel.gd")
const NetCode = preload("res://scripts/net/net_code.gd")
const NetLink = preload("res://scripts/net/net_link.gd")
const NetView = preload("res://scripts/net/net_view.gd")
const NetHost = preload("res://scripts/net/net_host.gd")
const NetClient = preload("res://scripts/net/net_client.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")
const LossyLink = preload("res://tests/lossy_link.gd")
const ErrorGuard = preload("res://tests/error_guard.gd")

const P4: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
const FIRST_PORT := 24690
## Ohne jeden Fortschritt am Host so lange: hängt.
const HANG_MS := 40000
## Computer am Host: höchstens ein Schritt so oft (die Gäste brauchen je Wunsch eine Runde über die Leitung).
const HOST_STEP_MS := 8
## Fehlt ein Gast, der zurückkommen soll, warten die Plätze des Hosts höchstens so lange mit ihrem Zug.
const HOLD_MS := 15000
## Der Gast versucht es nach einer Trennung so oft neu (OnlineSession: alle 3 s).
const RETRY_MS := 3000
## Host-Fenster ohne Fokus: so selten fragt der Host nach.
const BLUR_STEP_MS := 160

## Fälle. links: je Gast [Verzögerung, Schwankung (ms), Verlust] oder [] (direkt). ev: Störungen ab Zug "at":
## cut (Leitung k weg, ms), burst (Leitung k mit loss, ms), blur (Host ohne Fokus, ms), leave (Gast k geht, kommt
## nach ms zurück), restart (Gast k schließt das Spiel, neue Instanz), resume (Host speichert und setzt mit neuem
## Code fort; Gast miss fehlt, der Computer übernimmt).
const CASES := [
	{"name": "klassisch, 4 Prozesse, verdeckt", "mode": "classic", "guests": 3, "open": false, "spam": true, "seed": 41,
		"links": [[15, 30, 0.03], [], [30, 50, 0.05]], "limit": 150,
		"ev": [{"at": 4, "do": "cut", "k": 0, "ms": 4500}, {"at": 6, "do": "leave", "k": 1, "ms": 2500},
			{"at": 9, "do": "blur", "ms": 6000}, {"at": 11, "do": "burst", "k": 2, "ms": 5000, "loss": 0.3},
			{"at": 14, "do": "restart", "k": 2}]},
	{"name": "Archipel, 4 Prozesse", "mode": "archipel", "guests": 3, "open": true, "spam": true, "seed": 42,
		"links": [[15, 30, 0.03], [], [30, 50, 0.05]], "limit": 150,
		"ev": [{"at": 2, "do": "cut", "k": 0, "ms": 4500}, {"at": 3, "do": "leave", "k": 1, "ms": 2500},
			{"at": 4, "do": "blur", "ms": 6000}, {"at": 5, "do": "burst", "k": 2, "ms": 5000, "loss": 0.3},
			{"at": 6, "do": "restart", "k": 2}]},
	{"name": "klassisch fortsetzen, 3 Prozesse", "mode": "classic", "guests": 2, "open": true, "spam": false, "seed": 43,
		"links": [[25, 40, 0.03], []], "limit": 120,
		"ev": [{"at": 8, "do": "resume", "miss": 1}, {"at": 12, "do": "leave", "k": 0, "ms": 2000}]},
	{"name": "Archipel fortsetzen, 3 Prozesse", "mode": "archipel", "guests": 2, "open": true, "spam": false, "seed": 44,
		"links": [[25, 40, 0.03], []], "limit": 120,
		"ev": [{"at": 4, "do": "resume", "miss": 1}, {"at": 6, "do": "leave", "k": 0, "ms": 2000}]},
	{"name": "klassisch, 2 Prozesse, schlecht", "mode": "classic", "guests": 1, "open": false, "spam": true, "seed": 45,
		"links": [[80, 100, 0.08]], "limit": 120,
		"ev": [{"at": 5, "do": "leave", "k": 0, "ms": 2000}, {"at": 8, "do": "blur", "ms": 5000}]},
	{"name": "Archipel, 2 Prozesse, schlecht", "mode": "archipel", "guests": 1, "open": true, "spam": true, "seed": 46,
		"links": [[50, 70, 0.07]], "limit": 150,
		"ev": [{"at": 3, "do": "leave", "k": 0, "ms": 2000}, {"at": 4, "do": "blur", "ms": 5000}]},
	{"name": "klassisch schnell, 2 Prozesse", "mode": "classic", "guests": 1, "open": false, "spam": true, "seed": 47,
		"links": [[15, 25, 0.03]], "limit": 75,
		"ev": [{"at": 4, "do": "cut", "k": 0, "ms": 4000}, {"at": 7, "do": "leave", "k": 0, "ms": 1500}, {"at": 10, "do": "blur", "ms": 3000}]},
	{"name": "Archipel schnell, 2 Prozesse", "mode": "archipel", "guests": 1, "open": true, "spam": true, "seed": 48,
		"links": [[15, 25, 0.03]], "limit": 75,
		"ev": [{"at": 2, "do": "cut", "k": 0, "ms": 4000}, {"at": 3, "do": "leave", "k": 0, "ms": 1500}, {"at": 4, "do": "blur", "ms": 3000}]},
]
## Schnellvariante: je Modus ein Fall mit Störer, Trennen, Fokusverlust, gleichzeitigen Eingaben (zugleich).
const QUICK := [6, 7]
## Ganze Reihe: so viele Fälle gleichzeitig (jeder 2–4 Prozesse).
const PARALLEL := 2

var passed := 0
var failed := 0
var _verbose := false
var _role := ""
var _ci := -1
var _dir := ""
var _log_lines: Array = []


func _initialize() -> void:
	ErrorGuard.install()
	var quick := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--case="):
			_ci = int(a.get_slice("=", 1))
		elif a.begins_with("--role="):
			_role = a.get_slice("=", 1)
		elif a.begins_with("--dir="):
			_dir = a.get_slice("=", 1)
		elif a == "--log":
			_verbose = true
		elif a == "--quick":
			quick = true
	match _role:
		"host":
			_host_main()
		"guest":
			_guest_main()
		_:
			_orchestrate(quick)


func check(cond: bool, msg: String) -> bool:
	if cond:
		passed += 1
	else:
		failed += 1
		_say("  - " + msg)
	return cond


func eq(a, b, msg: String) -> bool:
	return check(a == b, "%s (erwartet %s, ist %s)" % [msg, str(b), str(a)])


func _say(text: String) -> void:
	print(text)
	_log_lines.append(text)


# ================================================================ Ablauf aller Fälle

func _orchestrate(quick: bool) -> void:
	var t0 := Time.get_ticks_msec()
	var list: Array = []
	if _ci >= 0:
		list = [_ci]
	elif quick:
		list = QUICK.duplicate()
	else:
		for i in CASES.size():
			if not QUICK.has(i):
				list.append(i)
	var rows: Array = []
	var running: Array = []
	var todo := list.duplicate()
	while not todo.is_empty() or not running.is_empty():
		while not todo.is_empty() and running.size() < (1 if _ci >= 0 else PARALLEL):
			running.append(_launch(int(todo.pop_front())))
		for job in running.duplicate():
			if job.thread.is_alive():
				continue
			job.thread.wait_to_finish()
			running.erase(job)
			rows.append(_collect(job))
		OS.delay_msec(50)
	print("")
	print("Fall | Prozesse | Züge | Schritte | Wünsche Gäste | abgelehnt (davon außer der Reihe) | Trennungen | Handel übers Netz | Desync | s")
	for r in rows:
		print(r)
	var secs := (Time.get_ticks_msec() - t0) / 1000.0
	print("ONLINE_MULTI_TEST%s Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen (%.0f s)" % [" (schnell)" if quick else "", passed, failed, secs])
	quit(ErrorGuard.code(failed == 0))


func _launch(ci: int) -> Dictionary:
	var dir := OS.get_user_data_dir().path_join("online_multi").path_join("c%d_%d_%d" % [ci, OS.get_process_id(), Time.get_ticks_usec() % 100000])
	DirAccess.make_dir_recursive_absolute(dir)
	var args := ["--headless", "--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"),
		"-s", "res://tests/online_multi_test.gd", "--", "--role=host", "--case=%d" % ci, "--dir=" + dir]
	if _verbose:
		args.append("--log")
	var job := {"ci": ci, "dir": dir, "args": args, "out": [], "code": -1, "thread": Thread.new(), "t0": Time.get_ticks_msec()}
	job.thread.start(func():
		var out: Array = []
		job.code = OS.execute(OS.get_executable_path(), job.args, out, true)
		job.out = out)
	return job


func _collect(job: Dictionary) -> String:
	var c: Dictionary = CASES[int(job.ci)]
	for raw in "\n".join(job.out).split("\n"):
		var line := _utf8(raw)
		if line.begins_with("       [") or line.begins_with("   at:"):
			continue
		if line.begins_with("SCRIPT ERROR") or line.begins_with("FEHLER"):
			print(line)
	var res = _read_json(str(job.dir).path_join("host.json"))
	var got: bool = res is Dictionary
	# Die Zeilen des Hosts aus seiner Ergebnisdatei (die Prozessausgabe verstümmelt unter Windows Umlaute).
	if got:
		for line in res.get("log", []):
			print(line)
	if got:
		passed += int(res.passed)
		failed += int(res.failed)
	check(got and int(job.code) == 0, "%s: Host-Prozess endet sauber (Exit %d)" % [c.name, job.code])
	# Übrig gebliebene Gast-Prozesse (nur die eigenen) beenden.
	var pids = _read_json(str(job.dir).path_join("pids.json"))
	if pids is Array:
		for pid in pids:
			if OS.is_process_running(int(pid)):
				OS.kill(int(pid))
	_clear_dir(str(job.dir))
	var secs := (Time.get_ticks_msec() - int(job.t0)) / 1000.0
	if not got:
		return "%s | – | – | – | – | – | – | – | – | %.0f" % [c.name, secs]
	return "%s | %d | %d | %d | %d | %d (%d) | %d | %d | %d | %.0f" % [c.name, int(c.guests) + 1, int(res.turns), int(res.steps),
		int(res.requests), int(res.rejects), int(res.spam), int(res.drops), int(res.trades), int(res.desync), secs]


static func _clear_dir(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


static func _read_json(path: String):
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))


static func _write_json(path: String, v) -> void:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(v))
	f.close()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	DirAccess.rename_absolute(tmp, path)


## Unter Windows kommt die Ausgabe der Kindprozesse Byte für Byte als Zeichen an: wieder als UTF-8 lesen.
static func _utf8(text: String) -> String:
	var b := PackedByteArray()
	for i in text.length():
		var u := text.unicode_at(i)
		if u > 255:
			return text
		b.append(u)
	var fixed := b.get_string_from_utf8()
	return fixed if fixed != "" else text


# ================================================================ Prüfsummen

## Wie über die Leitung: ganze Zahlen als int (so liest der Gast sie), Schlüssel als Text.
static func _ints(v) -> Variant:
	if v is float and v == floorf(v) and absf(v) < 9.0e15:
		return int(v)
	if v is Array:
		return v.map(func(x): return _ints(x))
	if v is Dictionary:
		var d := {}
		for k in v:
			d[str(k)] = _ints(v[k])
		return d
	return v


static func _canon(v) -> String:
	return JSON.stringify(_ints(v), "", true)


## Prüfsumme je Feld (Spieler je Spieler und Feld), damit ein Desync sagt, was abweicht.
static func parts_of(st: Dictionary) -> Dictionary:
	var out := {}
	for k in st:
		var v = st[k]
		if str(k) == "players" and v is Array:
			for i in v.size():
				var pd = v[i]
				if pd is Dictionary:
					for f in pd:
						out["players[%d].%s" % [i, f]] = _canon(pd[f]).md5_text().left(8)
				else:
					out["players[%d]" % i] = _canon(pd).md5_text().left(8)
		else:
			out[str(k)] = _canon(v).md5_text().left(8)
	return out


static func hash_of(parts: Dictionary) -> String:
	var keys := parts.keys()
	keys.sort()
	var s := ""
	for k in keys:
		s += "%s=%s;" % [k, parts[k]]
	return s.md5_text().left(12)


## Öffentlicher Stand einer klassischen Partie (Host oder Spiegel): was alle sehen dürfen.
static func classic_view(g, open_res: bool) -> Dictionary:
	var d: Dictionary = NetView.state_for(g.snapshot(), -1, open_res)
	d.erase("undo")
	return d


## Stand einer Archipel-Partie (Host oder Spiegel): alle Felder, die über die Leitung gehen, und der Handelstisch.
static func archipel_view(g, desk_state) -> Dictionary:
	var d := {}
	for n in NetArchipel.fields():
		d[n] = NetArchipel.plain(g.get(n))
	d["desk"] = NetArchipel.plain(desk_state)
	return d


# ================================================================ Host

var _c := {}
var _arch := false
var _open_res := true
var _host: NetHost = null
var _g = null
var _kit = null
var _desk = null
var _hbot = null
var _sess := 0
var _port := FIRST_PORT
var _secret := ""
var _links: Array = []          # je Gast: LossyLink oder null
var _guests: Array = []         # je Gast: {pid, gid, seat, name, gone, restarts}
var _hmap := {}                 # Schlüssel "sess:n" / "sess:in" -> {t, h, p}
var _hstats := {"steps": 0, "remote": 0, "rejects": 0, "trades": 0, "steals": 0, "drops": 0, "backs": 0, "asks": []}
var _seen := {}                 # erledigte Störungen
var _blur_until := 0
var _burst := {}                # Gast -> [Ende, alter Verlust]
var _held_since := 0
var _host_offered := {}
var _offer_at := 0
var _pids: Array = []


func _host_main() -> void:
	var t0 := Time.get_ticks_msec()
	_c = CASES[_ci]
	_arch = _c.mode == "archipel"
	_open_res = bool(_c.open)
	_secret = NetCode.new_code()
	var ok := _host_run()
	var secs := (Time.get_ticks_msec() - t0) / 1000.0
	for gu in _guests:
		if OS.is_process_running(int(gu.pid)):
			OS.kill(int(gu.pid))
	if _host != null:
		_host.close()
	for ln in _links:
		if ln != null:
			ln._exit_tree()
			ln.free()
	var desync := int(_hstats.get("desync", 0))
	_say("%s  %s (%.1f s)" % ["PASS" if failed == 0 and ok else "FAIL", _c.name, secs])
	_write_json(_dir.path_join("host.json"), {"passed": passed, "failed": failed, "turns": _turn(), "steps": _host._n if _host != null else 0,
		"requests": int(_hstats.remote), "rejects": int(_hstats.rejects), "spam": int(_hstats.get("spam", 0)), "drops": int(_hstats.drops),
		"trades": int(_hstats.trades), "desync": desync, "log": _log_lines})
	quit(ErrorGuard.code(failed == 0))


func _note(text: String) -> void:
	if _verbose:
		_say("    %6.1f s  %s" % [Time.get_ticks_msec() / 1000.0, text])


func _turn() -> int:
	if _g == null:
		return 0
	return int(_g.turn) if _arch else int(_g.turn_number)


func _over() -> bool:
	return _g != null and _g.phase == (AGame.Phase.GAME_OVER if _arch else Game.Phase.GAME_OVER)


func _actor() -> int:
	return int(_g.current) if _arch else Bot.actor(_g)


## Freier Port für den Host (im Bereich des langen Codes).
func _free_port() -> int:
	while _port < NetCode.DEFAULT_PORT + 190:
		_port += 1
		var probe := PacketPeerUDP.new()
		if probe.bind(_port, "127.0.0.1") == OK:
			probe.close()
			return _port
	return _port


func _start_host() -> bool:
	_host = NetHost.new()
	if not eq(_host.start(_free_port(), _secret, "127.0.0.1"), OK, "Host gestartet (Sitzung %d)" % _sess):
		return false
	# Computer spielen schneller, als das Ratenlimit für Menschen erlaubt.
	_host.link.rate_burst = 1000000.0
	_host.link.rate_per_sec = 1000000.0
	_host.tap = _on_tap
	_host.guest_left.connect(func(gid, why):
		_hstats.drops += 1
		_note("Host: Gast-Kennung %d weg (%s)" % [gid, why]))
	_host.guest_back.connect(func(gid):
		_hstats.backs += 1
		_note("Host: Gast-Kennung %d wieder da" % gid))
	_host.join_asked.connect(func(key, nm): _hstats.asks.append([key, str(nm)]))
	_host.remote_action.connect(func(_seat, a, _evs):
		_hstats.remote += 1
		if a in ["propose_trade", "respond_trade", "trade_offer", "trade_answer"]:
			_hstats.trades += 1
		if a == "steal":
			_hstats.steals += 1)
	for ln in _links:
		if ln != null:
			ln._exit_tree()
			ln.free()
	_links.clear()
	for k in int(_c.guests):
		var spec: Array = _c.links[k]
		if spec.is_empty():
			_links.append(null)
			continue
		var ln := LossyLink.new()
		check(ln.start(_port, int(_c.seed) * 10 + k + _sess * 100) > 0, "Störer %d bereit" % k)
		ln.delay_ms = int(spec[0])
		ln.jitter_ms = int(spec[1])
		ln.loss = float(spec[2])
		_links.append(ln)
	return true


func _code_for(k: int) -> String:
	var ln = _links[k]
	return NetCode.encode("127.0.0.1", ln.port if ln != null else _port, _secret)


func _on_tap(_gid: int, msg: Dictionary) -> void:
	var t := str(msg.get("t", ""))
	if t != "ev" and t != "init":
		return
	var key := ("%d:%d" if t == "ev" else "%d:i%d") % [_sess, int(msg.n)]
	if _hmap.has(key):
		return
	var parts := parts_of(_view_host())
	_hmap[key] = {"t": _turn(), "h": hash_of(parts), "p": parts}


func _view_host() -> Dictionary:
	return archipel_view(_g, _desk.state()) if _arch else classic_view(_g, _open_res)


func _tick() -> void:
	for ln in _links:
		if ln != null:
			ln.pump()
	_host.poll()
	if _desk != null:
		_desk.poll()
		_host.flush()
	for ln in _links:
		if ln != null:
			ln.pump()


func _pump(cond: Callable, ms: int) -> bool:
	var until := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < until:
		_tick()
		_watch_restarts()
		if cond.call():
			return true
		OS.delay_msec(1)
	return cond.call()


func _spawn(k: int, extra: Array = []) -> int:
	var c: Dictionary = _c
	var args := ["--headless", "--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"),
		"-s", "res://tests/online_multi_test.gd", "--", "--role=guest", "--case=%d" % _ci, "--dir=" + _dir, "--k=%d" % k,
		"--code=" + _code_for(k)]
	for e in c.ev:
		if int(e.get("k", -1)) == k and e.do in ["leave", "restart"]:
			args.append("--%s=%d:%d" % [e.do, int(e.at), int(e.get("ms", 0))])
		if e.do == "resume":
			args.append("--resume=%d" % (1 if int(e.miss) == k else 0))
	if _verbose:
		args.append("--log")
	args.append_array(extra)
	var pid := OS.create_process(OS.get_executable_path(), args)
	_pids.append(pid)
	_write_json(_dir.path_join("pids.json"), _pids)
	return pid


func _name(k: int) -> String:
	return "Gast%d" % (k + 1)


func _seat_of(k: int) -> int:
	return k + 1


## Spielt am Host ein Computer diesen Platz (eigener Platz oder Gast gerade nicht da)?
func _host_ctl(seat: int) -> bool:
	for gu in _guests:
		if int(gu.seat) == seat:
			return not _host.is_online(int(gu.gid))
	return true


## Fehlt gerade ein Gast, der zurückkommen soll?
func _someone_expected() -> bool:
	for gu in _guests:
		if not bool(gu.gone) and not _host.is_online(int(gu.gid)):
			return true
	return false


func _host_run() -> bool:
	if not _start_host():
		return false
	for k in int(_c.guests):
		_guests.append({"k": k, "pid": _spawn(k), "gid": -1, "seat": _seat_of(k), "name": _name(k), "gone": false, "restarts": 0})
	if not check(_pump(func(): return _host.guests.size() == int(_c.guests), 60000), "alle %d Gäste sind in der Lobby" % int(_c.guests)):
		return false
	for gid in _host.guests:
		for gu in _guests:
			if str(_host.guests[gid].name) == str(gu.name):
				gu.gid = int(gid)
	for gu in _guests:
		if not check(int(gu.gid) >= 0, "%s hat eine Kennung" % gu.name):
			return false
	_make_game()
	_begin()
	check(_pump(func(): return _all_inited(), 30000), "alle Gäste haben den Anfangsstand")
	var ok := _play()
	# Ausklingen: Endstand an alle, dann melden die Gäste ihr Ergebnis.
	_pump(func(): return _results_ready(), 30000)
	_compare()
	return ok


func _make_game() -> void:
	var names: Array = ["Host"]
	for gu in _guests:
		names.append(gu.name)
	while names.size() < 4:
		names.append("CPU%d" % names.size())
	if _arch:
		_g = AGame.new()
		eq(_g.setup(AGame.load_config(), P4, int(_c.seed), names), "", "Archipel-Partie angelegt")
		_hbot = ABot.new(int(_c.seed) + 7)
	else:
		_g = Game.new()
		_g.setup(Game.load_config(), P4, int(_c.seed))
		_hbot = Bot.new(int(_c.seed) + 7, Bot.load_weights())


## Partie (oder fortgesetzte Partie) an die Gäste geben.
func _begin() -> void:
	var seats: Array = []
	for i in 4:
		var guest := false
		for gu in _guests:
			if int(gu.seat) == i:
				guest = true
		if _arch:
			seats.append({"people": P4[i], "bot": not guest, "level": "", "net": guest})
		else:
			seats.append({"people": P4[i], "name": "", "bot": not guest, "level": "medium", "net": guest})
	if _arch:
		_kit = NetArchipel.new(_g)
		_desk = ANetDesk.new(_g)
		_desk.is_bot = func(p: int) -> bool: return _host_ctl(p)
		_desk.bot_of = func(): return _hbot
		_kit.desk = _desk
		_host.kit = _kit
	var map := {}
	for gu in _guests:
		map[int(gu.gid)] = int(gu.seat)
	_host.begin_game(_g, map, {"seats": seats, "options": {"mode": "archipel"} if _arch else {"board": "standard"}}, _open_res)
	if not _arch:
		# Klau-Minispiel: Gäste ziehen selbst (wie GameScreen für Plätze, die kein Computer sind).
		_g.steal_pick = []
		for gu in _guests:
			_g.steal_pick.append(int(gu.seat))


func _all_inited() -> bool:
	for gu in _guests:
		if _host.is_online(int(gu.gid)) and not _hmap.has("%d:i%d" % [_sess, _host._n]):
			return false
	return true


func _play() -> bool:
	var limit := Time.get_ticks_msec() + int(_c.limit) * 1000
	var last_key := ""
	var changed := Time.get_ticks_msec()
	var next_step := 0
	while Time.get_ticks_msec() < limit:
		_tick()
		_watch_restarts()
		var now := Time.get_ticks_msec()
		if _over():
			return true
		var key := "%d/%d/%d/%d" % [_host._n, _turn(), _actor(), _g.phase]
		if key != last_key:
			last_key = key
			changed = now
		elif now - changed > HANG_MS:
			check(false, "%s: hängt (Zug %d, %s, %s)" % [_c.name, _turn(), key, _why()])
			return false
		_disturb(now)
		if _blur_until > now:
			OS.delay_msec(BLUR_STEP_MS)
			_tick()
		if now < next_step:
			OS.delay_msec(1)
			continue
		if _host_move(now):
			next_step = now + HOST_STEP_MS
			_hstats.steps += 1
		else:
			OS.delay_msec(1)
	check(false, "%s: Partie in %d s nicht fertig (Zug %d, %s)" % [_c.name, int(_c.limit), _turn(), _why()])
	return false


func _why() -> String:
	var parts: Array = ["am Zug %d" % _actor(), "Phase %d" % _g.phase, "n %d" % _host._n, "Warteschlange %d" % _host._queue.size()]
	for gu in _guests:
		parts.append("%s %s" % [gu.name, "da" if _host.is_online(int(gu.gid)) else "weg"])
	return ", ".join(parts)


## Ein Schritt eines Computers am Host, falls einer dran ist. true = gehandelt.
func _host_move(now: int) -> bool:
	var who := _actor()
	if _arch:
		if _desk.from >= 0:
			# Ein Angebot läuft: Computer antworten über den Tisch, Gäste über die Leitung. Hängt es, zieht der Bietende zurück.
			if _host_ctl(int(_desk.from)) and now - _offer_at > 8000:
				_desk.cancel(int(_desk.from))
			return false
		if not _host_ctl(who):
			return false
		if _hold(who, now):
			return false
		# Handel über das Netz, Richtung Host -> Gast: ein Computer am Host bietet den Gästen einmal je Zug an.
		if _g.phase == AGame.Phase.MAIN and _g.turn >= 2 and not _host_offered.has(_g.turn) and not _is_guest_seat(who):
			_host_offered[_g.turn] = true
			var to: Array = []
			for gu in _guests:
				if _host.is_online(int(gu.gid)):
					to.append(int(gu.seat))
			var give := _one_of(_g.players[who].stock)
			if not to.is_empty() and give >= 0:
				var g := AGame.empty()
				g[give] = 1
				var w := AGame.empty()
				w[(give + 1) % AGame.RAW] = 1
				if _desk.offer(who, to, g, w):
					_offer_at = now
					return true
		_hbot.step(_g)
		return true
	if _g.phase == Game.Phase.DISCARD:
		# Online werfen alle zugleich ab: die Computer am Host hier, die Gäste gleichzeitig über die Leitung.
		for p in _g.discard_queue.duplicate():
			if _host_ctl(int(p)):
				_g.discard_queue.erase(p)
				_g.discard_queue.push_front(p)
				_g.discard(int(p), _hbot._discard_choice(_g, int(p), int(_g.discard_needed[p])))
				return true
		return false
	if not _host_ctl(who):
		return false
	if _hold(who, now):
		return false
	_hbot.step(_g)
	return true


func _is_guest_seat(seat: int) -> bool:
	for gu in _guests:
		if int(gu.seat) == seat:
			return true
	return false


## Fehlt ein Gast, der zurückkommen soll, wartet ein Platz des Hosts mit seinem Zug (sonst wäre die Partie vorbei).
## Den Platz des Fehlenden spielt währenddessen der Computer (wie GameScreen.net_away).
func _hold(who: int, now: int) -> bool:
	if _is_guest_seat(who) or not _someone_expected():
		_held_since = 0
		return false
	if _held_since == 0:
		_held_since = now
	return now - _held_since < HOLD_MS


static func _one_of(stock: Array) -> int:
	for k in AGame.RAW:
		if int(stock[k]) > 0:
			return k
	return -1


func _disturb(now: int) -> void:
	var t := _turn()
	for i in _c.ev.size():
		var e: Dictionary = _c.ev[i]
		if _seen.has(i) or t < int(e.at):
			continue
		match str(e.do):
			"cut":
				_seen[i] = true
				_links[int(e.k)].cut(int(e.ms))
				_note("Zug %d: Leitung zu %s %d ms weg" % [t, _name(int(e.k)), int(e.ms)])
			"burst":
				_seen[i] = true
				_burst[int(e.k)] = [now + int(e.ms), _links[int(e.k)].loss]
				_links[int(e.k)].loss = float(e.loss)
				_note("Zug %d: Leitung zu %s mit %d %% Verlust" % [t, _name(int(e.k)), int(float(e.loss) * 100)])
			"blur":
				_seen[i] = true
				_blur_until = now + int(e.ms)
				_note("Zug %d: Host ohne Fokus, %d ms" % [t, int(e.ms)])
			"resume":
				# Am Anfang eines eigenen Zugs des Hosts (sauberer Stand, kein Wunsch offen).
				var start_phase: int = AGame.Phase.ROLL if _arch else Game.Phase.ROLL
				if _actor() == 0 and _g.phase == start_phase and _host._queue.is_empty():
					_seen[i] = true
					_resume(int(e.miss))
			_:
				_seen[i] = true  # leave/restart lösen die Gäste selbst aus
	for k in _burst.keys():
		if now >= int(_burst[k][0]):
			_links[k].loss = float(_burst[k][1])
			_burst.erase(k)


## Gast hat sein Spiel geschlossen (Datei restart_k.json): neue Instanz mit demselben Code und seiner Kennung.
func _watch_restarts() -> void:
	for gu in _guests:
		var path := _dir.path_join("restart_%d.json" % int(gu.k))
		if FileAccess.file_exists(path) and int(gu.restarts) == 0 and not OS.is_process_running(int(gu.pid)):
			gu.restarts = 1
			gu.pid = _spawn(int(gu.k), ["--second"])
			_note("%s startet neu (neuer Prozess)" % gu.name)


## Online fortsetzen: speichern, Sitzung schließen, mit neuem Code fortsetzen. Gast miss kommt nicht; nach der
## Wartezeit übernimmt der Computer seinen Platz (X), und er wird abgewiesen, als er es später versucht.
func _resume(miss: int) -> void:
	var t := _turn()
	_note("Zug %d: Host speichert und setzt online fort (%s fehlt)" % [t, _name(miss)])
	var before := _view_host()
	before.erase("desk")
	# Wie auf der Platte: Archipel als JSON (a_save.gd), klassisch als Text (SaveGame.encode).
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_g.to_dict())) if _arch else SaveGame.decode(SaveGame.encode(SaveGame.to_dict(_g)))
	_host.close()
	_sess += 1
	_secret = NetCode.new_code()
	if _arch:
		var g2 := AGame.new()
		eq(g2.from_dict(AGame.load_config(), saved), "", "Archipel-Spielstand geladen")
		_g = g2
	else:
		var r := SaveGame.from_dict(saved, Game.load_config())
		check(r.game != null, "Spielstand geladen (%s)" % str(r.err))
		_g = r.game
	_desk = null
	_kit = null
	if not _start_host():
		return
	# Jeder Platz eines Gastes wartet als reservierter Gast (NetHost.reserve), Neue fragen an.
	var resv := {}
	for gu in _guests:
		gu.gid = _host.reserve(str(gu.name))
		resv[str(gu.name)] = int(gu.gid)
		gu.gone = int(gu.k) == miss
	for gu in _guests:
		_write_json(_dir.path_join("code_%d_%d.json" % [int(gu.k), _sess]), {"code": _code_for(int(gu.k))})
	var want := func() -> bool:
		for k in _hstats.asks.duplicate():
			_hstats.asks.erase(k)
			check(resv.has(str(k[1])), "Anfrage von einem früheren Gast (%s)" % str(k[1]))
			_host.answer(int(k[0]), resv.has(str(k[1])), int(resv.get(str(k[1]), -1)))
		for gu in _guests:
			if not bool(gu.gone) and not _host.is_online(int(gu.gid)):
				return false
		return true
	check(_pump(want, 30000), "alle anwesenden Gäste sind mit dem neuen Code zurück")
	# X: Der Computer übernimmt den fehlenden Platz; die Partie beginnt.
	_begin()
	var after := _view_host()
	after.erase("desk")
	var diff: Array = []
	var pa := parts_of(after)
	var pb := parts_of(before)
	for f in pb:
		if str(pa.get(f, "")) != str(pb[f]):
			diff.append(f)
	eq(diff, [], "fortgesetzte Partie gleicht dem gespeicherten Stand")
	_write_json(_dir.path_join("started_%d.json" % _sess), {"n": _host._n})
	for gu in _guests:
		if bool(gu.gone):
			check(not _host.is_online(int(gu.gid)), "%s fehlt, der Computer spielt seinen Platz" % gu.name)


## Warten auf die Ergebnisse aller Gast-Prozesse, die noch laufen oder gemeldet haben.
func _results_ready() -> bool:
	for gu in _guests:
		var path := _dir.path_join("guest_%d.json" % int(gu.k))
		if not FileAccess.file_exists(path) and OS.is_process_running(int(gu.pid)):
			return false
	return true


func _compare() -> void:
	var desync := 0
	var host_last := {}
	for key in _hmap:
		var s := int(str(key).get_slice(":", 0))
		var n := str(key).get_slice(":", 1)
		if not n.begins_with("i"):
			host_last[s] = maxi(int(host_last.get(s, -1)), int(n))
	for gu in _guests:
		var k := int(gu.k)
		var data = _read_json(_dir.path_join("guest_%d.json" % k))
		if not check(data is Dictionary, "%s meldet ein Ergebnis" % gu.name):
			continue
		eq(int(data.failed), 0, "%s: eigene Prüfungen bestanden (%d bestanden)" % [gu.name, int(data.passed)])
		for line in data.get("errors", []):
			_say("      %s: %s" % [gu.name, str(line)])
		var hashes: Dictionary = data.hashes
		var bad: Array = []
		for key in hashes:
			var mine = _hmap.get(key)
			var got: Dictionary = hashes[key]
			if mine == null:
				bad.append("%s: beim Host unbekannt" % key)
				continue
			if str(mine.h) != str(got.h):
				var diff: Array = []
				for f in mine.p:
					if str(got.p.get(f, "")) != str(mine.p[f]):
						diff.append(f)
				for f in got.p:
					if not mine.p.has(f):
						diff.append(f)
				bad.append("Schritt %s, Zug %d (Gast Zug %d): %s" % [key, int(mine.t), int(got.t), ", ".join(diff.slice(0, 8))])
		desync += bad.size()
		if not eq(bad.size(), 0, "%s: kein Desync in %d Schritten" % [gu.name, hashes.size()]):
			for b in bad.slice(0, 5):
				_say("      Desync %s: %s" % [gu.name, b])
		check(hashes.size() > 20, "%s hat viele Schritte geprüft (%d)" % [gu.name, hashes.size()])
		_hstats.rejects += int(data.rejects)
		_hstats["spam"] = int(_hstats.get("spam", 0)) + int(data.spam_sent)
		eq(int(data.dup), 0, "%s: kein Wunsch doppelt beantwortet" % gu.name)
		check(int(data.open) <= int(data.reconnects), "%s: jeder Wunsch beantwortet (%d offen, %d-mal neu verbunden)" % [gu.name, int(data.open), int(data.reconnects)])
		if bool(_c.spam) and not bool(gu.gone):
			# Was der Spiegel noch als fremden Zug zeigte, kann am Host schon der eigene sein (dann gilt es): Abgelehnt
			# werden muss der Großteil, und keiner darf den Stand auseinanderbringen (Prüfsummen oben).
			check(int(data.spam_sent) >= 3 and int(data.spam_rejected) * 2 > int(data.spam_sent),
				"%s: Wünsche außer der Reihe abgelehnt (%d von %d)" % [gu.name, int(data.spam_rejected), int(data.spam_sent)])
		if bool(gu.gone):
			check(str(data.get("refused", "")).contains("läuft schon"), "%s wird nach dem Start abgewiesen (%s)" % [gu.name, str(data.get("refused", ""))])
			continue
		# Am Ende: denselben letzten Stand und dasselbe Ende wie der Host.
		eq(int(data.last_n), int(host_last.get(_sess, -1)), "%s hat den letzten Schritt des Hosts" % gu.name)
		eq(int(data.winner), int(_g.winner), "%s sieht denselben Sieger" % gu.name)
		eq(int(data.seat), int(gu.seat), "%s sitzt am Ende auf seinem Platz" % gu.name)
		_say("    %s: %d Schritte, %d Wünsche, %d abgelehnt (%d außer der Reihe), %d-mal neu verbunden, %d Leitungsmeldungen, Handel %d, Klau %d" % [
			gu.name, hashes.size(), int(data.requests), int(data.rejects), int(data.spam_sent), int(data.reconnects), int(data.stalls),
			int(data.trades), int(data.steals)])
		for e in _c.ev:
			if int(e.get("k", -1)) != k:
				continue
			match str(e.do):
				"leave":
					check(int(data.reconnects) >= 1, "%s kam nach dem Gehen zurück" % gu.name)
				"restart":
					check(bool(data.second), "%s: die neue Instanz spielt zu Ende" % gu.name)
					check(int(data.reconnects) >= 1, "%s: die neue Instanz kam mit der Kennung zurück" % gu.name)
				"cut":
					check(int(data.stalls) >= 1 or int(data.reconnects) >= 1, "%s zeigt den Ausfall" % gu.name)
	_hstats["desync"] = desync
	check(_hmap.size() > 30, "Host hat viele Schritte verschickt (%d)" % _hmap.size())
	check(int(_hstats.remote) > 20, "Gäste haben über die Leitung gespielt (%d Wünsche ausgeführt)" % int(_hstats.remote))
	check(int(_hstats.trades) > 0, "Handel über das Netz (%d)" % int(_hstats.trades))
	if not _arch and not _open_res:
		check(int(_hstats.steals) > 0, "Klau-Minispiel über das Netz: Gäste ziehen selbst (%d)" % int(_hstats.steals))
	for i in _c.ev.size():
		check(_seen.has(i), "Störung %s lief" % str(_c.ev[i].do))
	if _over():
		_say("    Partie: Zug %d, Sieger Platz %d, %d Schritte, %d Computerzüge am Host" % [_turn(), int(_g.winner), _host._n, int(_hstats.steps)])


# ================================================================ Gast

var _k := -1
var _cl: NetClient = null
var _gbot = null
var _gs := {"hashes": {}, "requests": 0, "rejects": 0, "spam_sent": 0, "spam_applied": 0, "spam_rejected": 0, "dup": 0, "open": 0, "reconnects": 0, "stalls": 0,
	"trades": 0, "steals": 0, "passed": 0, "failed": 0, "errors": [], "refused": "", "second": false, "sess": 0, "turn_max": 0}
var _spam_ids := {}
## Nummer eines Wunschs -> beantwortet (Ablehnung oder Schritt mit „re“).
var _answers := {}
var _leave := [-1, 0]
var _restart_at := -1
var _resume_mode := -1   # -1: kein Fortsetzen, 0: kommt zurück, 1: fehlt
var _down := false
var _away_until := 0
var _retry_at := 0
var _host_gone := false
var _offered := {}
var _offer_until := 0
var _answer_yes := false
var _spam_rng := RandomNumberGenerator.new()
var _quitting := false
var _spam_at := 0


func gcheck(cond: bool, msg: String) -> bool:
	if cond:
		_gs.passed += 1
	else:
		_gs.failed += 1
		if _gs.errors.size() < 20:
			_gs.errors.append(msg)
	return cond


func _guest_main() -> void:
	var code := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--k="):
			_k = int(a.get_slice("=", 1))
		elif a.begins_with("--code="):
			code = a.get_slice("=", 1)
		elif a.begins_with("--leave="):
			var v := a.get_slice("=", 1)
			_leave = [int(v.get_slice(":", 0)), int(v.get_slice(":", 1))]
		elif a.begins_with("--restart="):
			_restart_at = int(a.get_slice("=", 1).get_slice(":", 0))
		elif a.begins_with("--resume="):
			_resume_mode = int(a.get_slice("=", 1))
		elif a == "--second":
			_gs.second = true
	_c = CASES[_ci]
	_arch = _c.mode == "archipel"
	_open_res = bool(_c.open)
	_spam_rng.seed = int(_c.seed) * 31 + _k
	_gbot = ABot.new(int(_c.seed) + 100 + _k) if _arch else Bot.new(int(_c.seed) + 100 + _k, Bot.load_weights())
	_cl = NetClient.new()
	var rs = null
	if _gs.second:
		# Neu gestartet: Kennung und Bisheriges aus der Datei, die die geschlossene Instanz hinterließ.
		rs = _read_json(_dir.path_join("restart_%d.json" % _k))
		if rs is Dictionary:
			for key in rs.gs:
				if key != "second":
					_gs[key] = rs.gs[key]
			_restart_at = -1
			_leave = [-1, 0]
	_cl.closed.connect(_on_closed)
	_cl.stall.connect(func(on): if on: _gs.stalls += 1)
	_cl.rejected.connect(_on_rejected)
	_cl.link.received.connect(_on_msg)
	var err := _cl.join(code, "Gast%d" % (_k + 1))
	gcheck(err == "", "Beitritt: %s" % err)
	if rs is Dictionary:
		_cl.token = str(rs.token)
	var t0 := Time.get_ticks_msec()
	var limit := t0 + (int(_c.limit) + 60) * 1000
	var done := false
	while Time.get_ticks_msec() < limit and not done:
		done = _guest_tick()
		OS.delay_msec(1)
	if _quitting:
		quit(0)
		return
	gcheck(done, "Gast %d: Partie zu Ende gesehen" % _k)
	_finish()


func _finish() -> void:
	var m = _cl.game
	var out := _gs.duplicate()
	out["last_n"] = int(_gs.get("last_n", -1))
	out["winner"] = int(m.winner) if m != null else -2
	out["seat"] = _cl.seat
	var open := 0
	for id in range(1, _cl._next_id):
		if not _answers.has(id):
			open += 1
	out["open"] = open
	out["passed"] = _gs.passed
	out["failed"] = _gs.failed
	_cl.close()
	_write_json(_dir.path_join("guest_%d.json" % _k), out)
	quit(0)


func _on_closed(why: String) -> void:
	_down = true
	if why == NetLink.WHY_HOST_GONE and _resume_mode >= 0 and not _host_gone:
		_host_gone = true
		return
	if why.contains("läuft schon"):
		_gs.refused = why
	_retry_at = maxi(_retry_at, Time.get_ticks_msec() + 300)


func _answered(id: int) -> void:
	if id <= 0:
		return
	if _answers.has(id):
		_gs.dup += 1
		gcheck(false, "Wunsch %d doppelt beantwortet" % id)
	_answers[id] = true


func _on_rejected(id: int, _err: String) -> void:
	_gs.rejects += 1
	_answered(id)
	if _spam_ids.has(id):
		_spam_ids.erase(id)
		_gs.spam_rejected += 1


## Jede Nachricht vom Host (nachdem der Spiegel sie übernommen hat): Prüfsumme festhalten, nichts Geheimes darin.
func _on_msg(_id: int, msg: Dictionary) -> void:
	var t := str(msg.get("t", ""))
	if t != "ev" and t != "init":
		return
	var m = _cl.game
	if m == null:
		return
	if t == "ev" and msg.get("re") is int:
		_answered(int(msg.re))
		if _spam_ids.has(int(msg.re)):
			_spam_ids.erase(int(msg.re))
			_gs.spam_applied += 1
	if t == "ev":
		_gs["last_n"] = int(msg.n)
	_leaks(msg)
	var key := ("%d:%d" if t == "ev" else "%d:i%d") % [int(_gs.sess), int(msg.n)]
	var view := archipel_view(m, m.desk) if _arch else classic_view(m, _open_res)
	var parts := parts_of(view)
	var turn := int(m.turn) if _arch else int(m.turn_number)
	_gs.turn_max = maxi(int(_gs.turn_max), turn)
	_gs.hashes[key] = {"t": turn, "h": hash_of(parts), "p": parts}
	if not _arch and t == "ev":
		for e in msg.ev:
			if str(e[0]) == "stolen" and int(e[1].get("player", -1)) == _cl.seat:
				_gs.steals += 1
			if str(e[0]) == "trade_done" and (int(e[1].get("from", -1)) == _cl.seat or int(e[1].get("to", -1)) == _cl.seat):
				_gs.trades += 1


## Sicht des Gastes: kein Zufall, kein Seed, keine fremden Karten; bei verdeckten Rohstoffen nur Kartenzahlen und
## kein fremder Diebstahl oder Abwurf. Archipel: nur aufgedeckte Felder.
func _leaks(msg: Dictionary) -> void:
	var states: Array = [msg.state] if str(msg.t) == "init" else msg.st
	var me := _cl.seat
	for st0 in states:
		var st = st0
		if _arch:
			var inner = st.get("state", st) if str(msg.t) == "init" else st
			st = NetArchipel.unpack(inner) if inner is Dictionary else {}
			for bad in ["rng", "seed_value", "cfg", "rules"]:
				gcheck(not st.has(bad), "Archipel-Stand enthält %s" % bad)
			var vis: Array = st.get("visible", [])
			for hi in st.get("seen", {}):
				gcheck(vis.has(int(hi)) or vis.has(str(hi)), "Feld %s im Nebel verraten" % str(hi))
			continue
		gcheck(not st.has("rng_state") and not st.has("rng_seed"), "Zufall verschickt")
		for c in st.get("dev_deck", []):
			if not gcheck(str(c) == NetView.HIDDEN, "Stapel der Entwicklungskarten verraten"):
				break
		if int(st.get("phase", 0)) == Game.Phase.GAME_OVER:
			continue
		var pl: Array = st.get("players", [])
		for i in pl.size():
			if i == me:
				continue
			for dc in pl[i].get("dev_cards", []):
				gcheck(str(dc.get("type", "")) == NetView.HIDDEN, "fremde Entwicklungskarte verraten")
			if not _open_res:
				var r: Array = pl[i].get("res", [])
				gcheck(r.size() == 5 and int(r[1]) + int(r[2]) + int(r[3]) + int(r[4]) == 0, "fremde Rohstoffe verraten (Platz %d: %s)" % [i, str(r)])
	if str(msg.t) == "ev" and not _arch and not _open_res:
		for e in msg.ev:
			var d: Dictionary = e[1]
			match str(e[0]):
				"stolen":
					if int(d.get("player", -1)) != me and int(d.get("victim", -1)) != me:
						gcheck((d.get("cards", []) as Array).is_empty(), "fremder Diebstahl verraten: %s" % str(d))
				"discarded":
					if int(d.get("player", -1)) != me:
						gcheck(not d.has("amounts"), "fremder Abwurf verraten")


## Ein Durchlauf. true = fertig (Ende gesehen oder als Fehlender abgewiesen).
func _guest_tick() -> bool:
	_cl.poll()
	var now := Time.get_ticks_msec()
	var m = _cl.game
	# Fortsetzen: Der Host hat die Sitzung beendet; neuer Code kommt (wie über eine Nachricht unter Freunden).
	# Der Fehlende versucht es erst, wenn die fortgesetzte Partie schon läuft.
	if _resume_mode >= 0 and str(_gs.refused) == "":
		var path := _dir.path_join("code_%d_%d.json" % [_k, int(_gs.sess) + 1])
		var started := FileAccess.file_exists(_dir.path_join("started_%d.json" % (int(_gs.sess) + 1)))
		if FileAccess.file_exists(path) and (_resume_mode == 0 or started):
			var d = _read_json(path)
			_cl.close()
			_host_gone = false
			_down = false
			_leave = [-1, 0] if _resume_mode == 1 else _leave
			_gs.sess = int(_gs.sess) + 1
			gcheck(_cl.join(str(d.code), "Gast%d" % (_k + 1)) == "", "Beitritt mit neuem Code")
			_gs.reconnects += 1
			return false
	if _host_gone:
		return false
	if str(_gs.refused) != "":
		return _resume_mode == 1
	# Gehen und Wiederkommen (wie WLAN aus), mit der eigenen Kennung.
	if _leave[0] >= 0 and m != null and _turn_of(m) >= int(_leave[0]) and _cl.is_up() and not _cl.waiting():
		_leave[0] = -1
		_cl.close()
		_down = true
		_away_until = now + int(_leave[1])
		_retry_at = _away_until
		return false
	# Spiel schließen: Kennung und Bisheriges ablegen, der Host startet eine neue Instanz.
	if _restart_at >= 0 and m != null and _turn_of(m) >= _restart_at and _cl.is_up() and not _cl.waiting():
		_cl.close()
		var gs := _gs.duplicate()
		gs.reconnects = int(gs.reconnects) + 1
		_write_json(_dir.path_join("restart_%d.json" % _k), {"token": _cl.token, "gs": gs})
		_quitting = true
		return true
	if _down:
		if now >= _retry_at and now >= _away_until:
			_retry_at = now + RETRY_MS
			if _cl.rejoin() == "":
				_down = false
				_gs.reconnects += 1
		return false
	if m == null or not _cl.is_up():
		return false
	if _turn_of(m) > 0 and m.phase == (AGame.Phase.GAME_OVER if _arch else Game.Phase.GAME_OVER):
		return not _cl.waiting()
	if _cl.waiting() or not _cl.inbox.is_empty():
		return false
	if _arch:
		_guest_move_a(m, now)
	else:
		_guest_move_c(m)
	return false


func _turn_of(m) -> int:
	return int(m.turn) if _arch else int(m.turn_number)


func _sent(before: int) -> void:
	_gs.requests += _cl._next_id - before


func _guest_move_c(m) -> void:
	var me := _cl.seat
	var before := _cl._next_id
	if m.phase == Game.Phase.DISCARD:
		# Abwerfen: alle zugleich, ohne auf die Reihenfolge zu warten.
		if m.discard_queue.has(me):
			var need := int(m.discard_needed.get(me, m.discard_needed.get(str(me), 0)))
			if need > 0:
				m.discard(me, _gbot._discard_choice(m, me, need))
		else:
			_spam(m)
		_sent(before)
		return
	if Bot.actor(m) == me:
		_gbot.step(m)
	else:
		_spam(m)
	_sent(before)


func _guest_move_a(m, now: int) -> void:
	var me := _cl.seat
	var before := _cl._next_id
	var desk: Dictionary = m.desk
	if int(desk.get("from", -1)) >= 0 and int(desk.get("asked", -1)) == me:
		# Gefragt: abwechselnd annehmen und ablehnen.
		_answer_yes = not _answer_yes
		_cl.request("trade_answer", [_answer_yes, int(desk.n)])
		_gs.trades += 1
		_sent(before)
		return
	if int(m.current) != me:
		_spam(m)
		_sent(before)
		return
	if int(desk.get("from", -1)) == me:
		# Eigenes Angebot läuft: warten, bis alle geantwortet haben (sonst zurückziehen).
		if now > _offer_until:
			_cl.request("trade_cancel", [])
		_sent(before)
		return
	# Handel über das Netz, Richtung Gast -> andere: einmal je Zug ab Zug 2.
	if m.phase == AGame.Phase.MAIN and int(m.turn) >= 2 and not _offered.has(int(m.turn)):
		_offered[int(m.turn)] = true
		var give := _one_of(m.players[me].stock)
		if give >= 0:
			var g := AGame.empty()
			g[give] = 1
			var w := AGame.empty()
			w[(give + 2) % AGame.RAW] = 1
			var to: Array = []
			for i in m.players.size():
				if i != me:
					to.append(i)
			_cl.request("trade_offer", [to, g, w])
			_offer_until = now + 8000
			_gs.trades += 1
			_sent(before)
			return
	_gbot.step(m)
	_sent(before)


## Gleichzeitige Eingaben: Ab und zu drückt ein Gast außerhalb seines Zugs; der Host muss jeden Wunsch ablehnen.
func _spam(m) -> void:
	var now := Time.get_ticks_msec()
	if not bool(_c.spam) or now < _spam_at or _spam_ids.size() > 2:
		return
	_spam_at = now + _spam_rng.randi_range(150, 900)
	var list: Array
	if _arch:
		list = [["roll", []], ["end_turn", []], ["move_storm", [0]], ["build_road", [_cl.seat, 0]]]
	else:
		list = [["roll", []], ["end_turn", []], ["buy_dev", []], ["build_road", [0]], ["move_storm", [0]], ["finish_free_roads", []]]
	var pick: Array = list[_spam_rng.randi_range(0, list.size() - 1)]
	var id := _cl.request(str(pick[0]), pick[1])
	if id >= 0:
		_spam_ids[id] = true
		_gs.spam_sent += 1
