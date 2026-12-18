extends Node
## Gia lap TTS Studio VIP (VOICE_ADAPTER_SPEC) cho selftest: /api/health, /api/voices, POST /api/tts, /api/job/<id>[/audio|/srt].

var server: TCPServer = TCPServer.new()
var peers: Array = []
var wav: PackedByteArray = PackedByteArray()
var jobs: Dictionary = {}
var hits: Array[String] = []
var fail_first_tts: int = 0


func start(port: int, wav_bytes: PackedByteArray) -> bool:
	wav = wav_bytes
	return server.listen(port, "127.0.0.1") == OK


func _process(_d: float) -> void:
	while server.is_connection_available():
		peers.append({"c": server.take_connection(), "buf": PackedByteArray()})
	for p: Dictionary in peers.duplicate():
		var c: StreamPeerTCP = p["c"]
		c.poll()
		var n: int = c.get_available_bytes()
		if n > 0:
			var r: Array = c.get_data(n)
			p["buf"] = (p["buf"] as PackedByteArray) + (r[1] as PackedByteArray)
		var txt: String = (p["buf"] as PackedByteArray).get_string_from_utf8()
		var he: int = txt.find("\r\n\r\n")
		if he < 0:
			if c.get_status() != StreamPeerTCP.STATUS_CONNECTED:
				peers.erase(p)
			continue
		var m: RegExMatch = RegEx.create_from_string("(?i)content-length:\\s*(\\d+)").search(txt.substr(0, he))
		var need: int = int(m.get_string(1)) if m != null else 0
		var body_bytes: PackedByteArray = (p["buf"] as PackedByteArray).slice(txt.substr(0, he + 4).to_utf8_buffer().size())
		if body_bytes.size() < need:
			continue
		var line: PackedStringArray = txt.substr(0, txt.find("\r\n")).split(" ")
		_reply(c, line[0], line[1], body_bytes.get_string_from_utf8())
		peers.erase(p)


func _reply(c: StreamPeerTCP, method: String, path: String, body: String) -> void:
	hits.append("%s %s" % [method, path])
	var code: int = 200
	var out: PackedByteArray = PackedByteArray()
	var ctype: String = "application/json"
	if path == "/api/health":
		out = JSON.stringify({"ok": true, "name": "MockTTS", "version": "1.0", "licensed": true}).to_utf8_buffer()
	elif path == "/api/voices":
		out = JSON.stringify({"voices": [{"id": "en/mock_a", "name": "Mock A"}, {"id": "en/mock_b", "name": "Mock B"}]}).to_utf8_buffer()
	elif method == "POST" and path == "/api/tts":
		if fail_first_tts > 0:
			fail_first_tts -= 1
			code = 500
			out = "{\"error\":\"busy\"}".to_utf8_buffer()
		else:
			var j: Variant = JSON.parse_string(body)
			var id: String = "job%d" % (jobs.size() + 1)
			jobs[id] = j
			out = JSON.stringify({"job": id}).to_utf8_buffer()
	elif path.begins_with("/api/job/"):
		var rest: String = path.substr(9)
		var id2: String = rest.get_slice("/", 0)
		if not jobs.has(id2):
			code = 404
			out = "{}".to_utf8_buffer()
		elif rest.ends_with("/audio"):
			out = wav
			ctype = "audio/wav"
		elif rest.ends_with("/srt"):
			out = ("1\n00:00:00,000 --> 00:00:00,800\n%s\n" % str(jobs[id2].get("text", ""))).to_utf8_buffer()
			ctype = "text/plain"
		else:
			out = JSON.stringify({"status": "done"}).to_utf8_buffer()
	else:
		code = 404
		out = "{}".to_utf8_buffer()
	var head: String = "HTTP/1.1 %d X\r\nContent-Type: %s\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % [code, ctype, out.size()]
	c.put_data(head.to_utf8_buffer() + out)
	c.disconnect_from_host()


func stop() -> void:
	server.stop()
