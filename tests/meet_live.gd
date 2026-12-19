extends SceneTree
## Von Hand, sparsam: derselbe Ablauf wie tests/meet_test.gd, aber mit den ECHTEN öffentlichen Diensten
## (Treffpunkt und STUN-Server aus online_session.gd). Host und Gast laufen beide auf diesem Rechner, also
## hinter demselben Router: Das prüft die Dienste und den Ablauf, nicht den Weg zwischen zwei Anschlüssen.
## Gehört nicht zu den automatischen Tests. Gibt keine Adressen aus. Aufruf:
##   godot --headless --audio-driver Dummy --path . -s res://tests/meet_live.gd

const OnlineSession = preload("res://scripts/net/online_session.gd")
const NetMeet = preload("res://scripts/net/net_meet.gd")


func _initialize() -> void:
	OnlineSession.upnp_enabled = false
	OnlineSession.lan_enabled = false
	var h := OnlineSession.new()
	if h.start_host() != OK:
		print("MEET_LIVE: Host startet nicht")
		quit(1)
		return
	var t0 := Time.get_ticks_msec()
	await _wait(func(): return h.meet_online() or h.meet_failed(), [h], 15000)
	print("MEET_LIVE: Treffpunkt erreichbar: %s (nach %d ms)" % [h.meet_online(), Time.get_ticks_msec() - t0])
	var g := OnlineSession.new()
	var why := [""]
	g.guest_closed.connect(func(w): why[0] = w)
	g.join(h.code(), "Test")
	t0 = Time.get_ticks_msec()
	await _wait(func(): return (g.client != null and g.client.is_up()) or why[0] != "", [h, g], 30000)
	var up: bool = g.client != null and g.client.is_up()
	print("MEET_LIVE: verbunden: %s (nach %d ms) %s" % [up, Time.get_ticks_msec() - t0, why[0]])
	if g._g_punch != null:
		var p = g._g_punch
		var kinds := {"öffentlich": 0, "eigenes Netz": 0, "IPv6": 0}
		for a in p.local:
			var ip := str(NetMeet.parse_addr(a)[0])
			kinds["IPv6" if ip.contains(":") else ("öffentlich" if OnlineSession._is_public(ip) else "eigenes Netz")] += 1
		print("MEET_LIVE: Adressen des Gastes: %s; Router vergibt je Ziel andere Ports: %s" % [str(kinds), p.symmetric])
		if up:
			var ip := str(p.peer_ip)
			print("MEET_LIVE: Weg zum Host über: %s" % ("IPv6" if ip.contains(":") else ("öffentliche Adresse (Router leitet zurück)" if OnlineSession._is_public(ip) else "eigenes Netz")))
	g.close()
	h.close()
	g.free()
	h.free()
	quit(0 if up else 1)


func _wait(cond: Callable, sessions: Array, ms: int) -> void:
	var until := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < until and not cond.call():
		for s in sessions:
			s.poll()
		await process_frame
