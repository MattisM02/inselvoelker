extends RefCounted
## Anschluss an einen Vermittlungsdienst für den Treffpunkt (net_meet.gd): ein öffentlicher ntfy-Server
## (https://ntfy.sh, quelloffen, ohne Konto nutzbar). Unter einem zufälligen Namen aus dem Einladungscode
## hören beide Seiten zu und legen dort ihre verschlüsselten Kurznachrichten ab. Der Dienst reicht sie nur
## weiter (ohne sie zu speichern) und kann sie nicht lesen. Es gehen keine Namen und keine Spielinhalte hin.
## Zuhören: eine offene Anfrage (GET /name/json), der Server schickt je Nachricht eine Zeile JSON.
## Senden: POST /name. poll() muss regelmäßig laufen; nichts blockiert.

const RETRY_MS := 4000
const TIMEOUT_MS := 8000
const MAX_LINE := 16000
const MAX_QUEUE := 8

var url := ""
var topic := ""
## Die Leitung zum Zuhören steht (der Dienst hat sie bestätigt).
var online := false
## Schon einmal erreicht bzw. endgültig Fehlversuche gezählt (für die Anzeige beim Host).
var fails := 0
var _host := ""
var _port := 0
var _tls := false
var _sub: HTTPClient = null
var _sub_state := ""
var _sub_since := 0
var _sub_retry := 0
var _buf := PackedByteArray()
var _pub: HTTPClient = null
var _pub_state := ""
var _pub_since := 0
var _queue: Array = []
var _closed := true


## p_url: "https://ntfy.sh" oder "http://127.0.0.1:8080" (Tests).
func start(p_url: String, p_topic: String) -> bool:
	close()
	url = p_url
	topic = p_topic
	_tls = p_url.begins_with("https://")
	var rest := p_url.trim_prefix("https://").trim_prefix("http://").trim_suffix("/")
	_host = rest.get_slice(":", 0)
	_port = int(rest.get_slice(":", 1)) if rest.contains(":") else (443 if _tls else 80)
	if _host == "" or _port < 1:
		return false
	_closed = false
	_sub_retry = 0
	return true


func close() -> void:
	_closed = true
	online = false
	for c in [_sub, _pub]:
		if c != null:
			c.close()
	_sub = null
	_pub = null
	_sub_state = ""
	_pub_state = ""
	_queue.clear()
	_buf.clear()


## Nachricht ablegen (geht hinaus, sobald die Leitung frei ist).
func publish(text: String) -> void:
	if not _closed and _queue.size() < MAX_QUEUE:
		_queue.append(text)


## Neue Nachrichten (Texte) seit dem letzten Aufruf.
func poll(now: int) -> Array:
	var out: Array = []
	if _closed:
		return out
	_poll_sub(now, out)
	_poll_pub(now)
	return out


func _connect(c: HTTPClient) -> bool:
	return c.connect_to_host(_host, _port, TLSOptions.client() if _tls else null) == OK


func _sub_fail(now: int) -> void:
	if _sub != null:
		_sub.close()
	_sub = null
	_sub_state = ""
	online = false
	fails += 1
	_buf.clear()
	_sub_retry = now + RETRY_MS


func _poll_sub(now: int, out: Array) -> void:
	if _sub == null:
		if now < _sub_retry:
			return
		_sub = HTTPClient.new()
		_sub.read_chunk_size = 4096
		if not _connect(_sub):
			_sub_fail(now)
			return
		_sub_state = "connect"
		_sub_since = now
		return
	_sub.poll()
	var st := _sub.get_status()
	match _sub_state:
		"connect":
			if st == HTTPClient.STATUS_CONNECTED:
				if _sub.request(HTTPClient.METHOD_GET, "/%s/json" % topic, ["Accept: application/x-ndjson"]) != OK:  # i18n: aus
					_sub_fail(now)
					return
				_sub_state = "request"
			elif st != HTTPClient.STATUS_RESOLVING and st != HTTPClient.STATUS_CONNECTING or now - _sub_since > TIMEOUT_MS:
				_sub_fail(now)
		"request":
			if st == HTTPClient.STATUS_BODY:
				if _sub.get_response_code() != 200:
					_sub_fail(now)
					return
				_sub_state = "body"
			elif st != HTTPClient.STATUS_REQUESTING or now - _sub_since > TIMEOUT_MS:
				_sub_fail(now)
		"body":
			if st != HTTPClient.STATUS_BODY:
				_sub_fail(now)
				return
			for i in 16:
				var chunk := _sub.read_response_body_chunk()
				if chunk.is_empty():
					break
				_buf.append_array(chunk)
			_lines(out)
			if _buf.size() > MAX_LINE:
				_sub_fail(now)


func _lines(out: Array) -> void:
	while true:
		var cut := _buf.find(10)
		if cut < 0:
			return
		var line := _buf.slice(0, cut).get_string_from_utf8()
		_buf = _buf.slice(cut + 1)
		var json := JSON.new()
		if line.strip_edges() == "" or json.parse(line) != OK or not json.data is Dictionary:
			continue
		var ev: Dictionary = json.data
		match str(ev.get("event", "")):
			"open":
				online = true
				fails = 0
			"message":
				if ev.get("message") is String and out.size() < 64:
					out.append(ev.message)


func _poll_pub(now: int) -> void:
	if _pub == null:
		if _queue.is_empty():
			return
		_pub = HTTPClient.new()
		if not _connect(_pub):
			_pub = null
			_queue.pop_front()
			return
		_pub_state = "connect"
		_pub_since = now
		return
	_pub.poll()
	var st := _pub.get_status()
	if now - _pub_since > TIMEOUT_MS or st in [HTTPClient.STATUS_CANT_RESOLVE, HTTPClient.STATUS_CANT_CONNECT,
			HTTPClient.STATUS_CONNECTION_ERROR, HTTPClient.STATUS_TLS_HANDSHAKE_ERROR, HTTPClient.STATUS_DISCONNECTED]:
		_pub.close()
		_pub = null
		if _pub_state != "idle" and not _queue.is_empty():
			_queue.pop_front()
		return
	match _pub_state:
		"connect", "idle":
			if st == HTTPClient.STATUS_CONNECTED:
				if _queue.is_empty():
					_pub_state = "idle"
					_pub_since = now
					return
				# Nicht speichern (X-Cache) und nicht an Handy-Dienste weiterreichen (X-Firebase).
				var head := ["Content-Type: text/plain", "X-Cache: no", "X-Firebase: no"]  # i18n: aus
				if _pub.request(HTTPClient.METHOD_POST, "/" + topic, head, str(_queue[0])) != OK:
					_pub.close()
					_pub = null
					return
				_queue.pop_front()
				_pub_state = "request"
				_pub_since = now
		"request":
			if st == HTTPClient.STATUS_BODY:
				_pub.read_response_body_chunk()
			elif st == HTTPClient.STATUS_CONNECTED:
				_pub_state = "idle"
				_pub_since = now
