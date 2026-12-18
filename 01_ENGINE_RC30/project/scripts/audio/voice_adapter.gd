extends Node
## V0.9 Voice Adapter (docs/spec/VOICE_ADAPTER_SPEC.md).
## - tts_studio_vip: TTS Studio VIP qua http://127.0.0.1:7880 (GET /api/health, /api/voices, POST /api/tts -> job -> /audio, /srt).
## - folder_drop: nguoi dung tu dat <line_id>.wav vao thu muc (BlockStory ghi lines.csv lam danh sach).
## Moi yeu cau/tra loi HTTP ghi vao voice_log.txt (POST /api/tts chua tung chay that truoc V0.9).

const WavIO: GDScript = preload("res://scripts/audio/wav_io.gd")

signal progress(done: int, total: int, msg: String)

var base_url: String = "http://127.0.0.1:7880"
var cache_dir: String = "user://voice_cache"
var log_path: String = "user://voice_log.txt"
var poll_s: float = 0.5
var job_timeout_s: float = 120.0
var retry_waits: Array[float] = [1.0, 3.0, 9.0]
var _cancel: bool = false
var busy: bool = false


func configure(root_dir: String) -> void:
	if root_dir != "" and DirAccess.dir_exists_absolute(root_dir):
		cache_dir = root_dir.path_join("cache").path_join("voice")
		log_path = cache_dir.path_join("voice_log.txt")
	DirAccess.make_dir_recursive_absolute(cache_dir)


func cancel() -> void:
	_cancel = true


func _log(s: String) -> void:
	var f: FileAccess = FileAccess.open(log_path, FileAccess.READ_WRITE if FileAccess.file_exists(log_path) else FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line("[%s] %s" % [Time.get_datetime_string_from_system(), s])
	f.close()


## -> {code, body: PackedByteArray, text, error}
func _http(method: int, path: String, body: String = "", save_to: String = "") -> Dictionary:
	var rq: HTTPRequest = HTTPRequest.new()
	rq.timeout = 30.0
	add_child(rq)
	if save_to != "":
		rq.download_file = save_to
	var headers: PackedStringArray = ["Content-Type: application/json; charset=utf-8"] if body != "" else []
	var err: int = rq.request(base_url + path, headers, method, body)
	if err != OK:
		rq.queue_free()
		_log("%s %s -> loi gui %d" % ["POST" if method == HTTPClient.METHOD_POST else "GET", path, err])
		return {"code": 0, "error": "Không gửi được yêu cầu (lỗi %d)" % err, "body": PackedByteArray(), "text": ""}
	var res: Array = await rq.request_completed
	rq.queue_free()
	var code: int = int(res[1])
	var raw: PackedByteArray = res[3]
	var text: String = "" if save_to != "" else raw.get_string_from_utf8()
	_log("%s %s %s -> ket qua %d, HTTP %d, %s" % ["POST" if method == HTTPClient.METHOD_POST else "GET", path, body.left(400),
		int(res[0]), code, ("[luu file %s]" % save_to) if save_to != "" else text.left(600)])
	if int(res[0]) != HTTPRequest.RESULT_SUCCESS:
		return {"code": 0, "error": "Không kết nối được %s (mã %d). Mở TTS Studio VIP trước." % [base_url, int(res[0])], "body": raw, "text": text}
	return {"code": code, "error": "", "body": raw, "text": text}


func health_check() -> Dictionary:
	var r: Dictionary = await _http(HTTPClient.METHOD_GET, "/api/health")
	if str(r["error"]) != "":
		return {"ok": false, "message": str(r["error"]), "licensed": false}
	var j: Variant = JSON.parse_string(str(r["text"]))
	if r["code"] != 200 or not (j is Dictionary) or not bool((j as Dictionary).get("ok", false)):
		return {"ok": false, "message": "TTS Studio trả lời không đúng: HTTP %d %s" % [r["code"], str(r["text"]).left(200)], "licensed": false}
	return {"ok": true, "message": "%s %s" % [j.get("name", "TTS Studio"), j.get("version", "")], "licensed": bool(j.get("licensed", false))}


func list_voices() -> Array:
	var r: Dictionary = await _http(HTTPClient.METHOD_GET, "/api/voices")
	var j: Variant = JSON.parse_string(str(r.get("text", "")))
	var out: Array = []
	if j is Dictionary:
		for v: Variant in (j as Dictionary).get("voices", []):
			if v is Dictionary:
				var vid: String = str(v.get("id", ""))
				out.append({"id": vid, "name": str(v.get("name", vid)), "language": vid.get_slice("/", 0)})
	return out


static func cache_key(adapter: String, voice: String, speed: float, text: String) -> String:
	return ("%s|%s|%.2f|%s" % [adapter, voice, speed, text]).sha256_text().left(16)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


## jobs: [{line_id, text, voice, speed}] -> [{line_id, file, duration, cached, error}]
## Chay tuan tu (TTS dung GPU). Loi 402/403 -> dung ngay, hien nguyen van.
func synthesize(jobs: Array, force: bool = false) -> Array:
	busy = true
	_cancel = false
	var out: Array = []
	var stop_msg: String = ""
	for i: int in range(jobs.size()):
		var jb: Dictionary = jobs[i]
		var lid: String = str(jb["line_id"])
		if _cancel or stop_msg != "":
			out.append({"line_id": lid, "error": stop_msg if stop_msg != "" else "Đã hủy"})
			continue
		var key: String = cache_key("tts_studio_vip", str(jb["voice"]), float(jb.get("speed", 1.0)), str(jb["text"]))
		var cached: String = _cached_file(key)
		if cached != "" and not force:
			out.append({"line_id": lid, "file": cached, "cached": true, "error": ""})
			progress.emit(i + 1, jobs.size(), "%s: có sẵn trong cache" % lid)
			continue
		progress.emit(i, jobs.size(), "%s: đang tạo giọng…" % lid)
		var res: Dictionary = {}
		for attempt: int in range(retry_waits.size() + 1):
			res = await _one_job(jb, key)
			if str(res.get("error", "")) == "" or bool(res.get("fatal", false)) or _cancel:
				break
			if attempt < retry_waits.size():
				progress.emit(i, jobs.size(), "%s: lỗi, thử lại sau %d s (%s)" % [lid, int(retry_waits[attempt]), res["error"]])
				await _wait(retry_waits[attempt])
		if bool(res.get("fatal", false)):
			stop_msg = str(res["error"])
		res["line_id"] = lid
		out.append(res)
		progress.emit(i + 1, jobs.size(), "%s: %s" % [lid, "xong" if str(res.get("error", "")) == "" else str(res["error"])])
	busy = false
	return out


func _cached_file(key: String) -> String:
	for ext: String in ["wav", "mp3"]:
		var p: String = cache_dir.path_join(key + "." + ext)
		if FileAccess.file_exists(p):
			return p
	return ""


func _one_job(jb: Dictionary, key: String) -> Dictionary:
	var body: String = JSON.stringify({"text": str(jb["text"]), "voice": str(jb["voice"]), "speed": float(jb.get("speed", 1.0)), "title": str(jb["line_id"])})
	var r: Dictionary = await _http(HTTPClient.METHOD_POST, "/api/tts", body)
	if int(r["code"]) in [402, 403]:
		var je: Variant = JSON.parse_string(str(r["text"]))
		return {"error": "TTS Studio từ chối (HTTP %d): %s" % [r["code"], str(je.get("error", r["text"])) if je is Dictionary else str(r["text"])], "fatal": true}
	if str(r["error"]) != "":
		return {"error": str(r["error"])}
	var j: Variant = JSON.parse_string(str(r["text"]))
	if int(r["code"]) != 200 or not (j is Dictionary) or str((j as Dictionary).get("job", "")) == "":
		return {"error": "POST /api/tts trả lời không đúng: HTTP %d %s" % [r["code"], str(r["text"]).left(200)]}
	var job: String = str(j["job"])
	var waited: float = 0.0
	while true:
		if _cancel:
			return {"error": "Đã hủy"}
		await _wait(poll_s)
		waited += poll_s
		var s: Dictionary = await _http(HTTPClient.METHOD_GET, "/api/job/" + job.uri_encode())
		var sj: Variant = JSON.parse_string(str(s.get("text", "")))
		if sj is Dictionary:
			var stt: String = str((sj as Dictionary).get("status", ""))
			if stt == "done":
				break
			if stt == "error":
				return {"error": "Job lỗi: " + str(sj.get("error", sj.get("message", "")))}
		if waited >= job_timeout_s:
			return {"error": "Quá %d s chưa xong" % int(job_timeout_s)}
	var tmp: String = cache_dir.path_join(key + ".part")
	var a: Dictionary = await _http(HTTPClient.METHOD_GET, "/api/job/" + job.uri_encode() + "/audio", "", tmp)
	if str(a["error"]) != "" or int(a["code"]) != 200 or not FileAccess.file_exists(tmp):
		return {"error": "Tải audio lỗi: HTTP %d %s" % [a["code"], a["error"]]}
	var head: PackedByteArray = FileAccess.get_file_as_bytes(tmp).slice(0, 4)
	var ext: String = "wav" if head.get_string_from_ascii() == "RIFF" else "mp3"
	var final_path: String = cache_dir.path_join(key + "." + ext)
	DirAccess.rename_absolute(tmp, final_path)
	var srt: Dictionary = await _http(HTTPClient.METHOD_GET, "/api/job/" + job.uri_encode() + "/srt")
	if int(srt.get("code", 0)) == 200 and str(srt.get("text", "")).strip_edges() != "":
		var f: FileAccess = FileAccess.open(cache_dir.path_join(key + ".srt"), FileAccess.WRITE)
		if f != null:
			f.store_string(str(srt["text"]))
			f.close()
	return {"file": final_path, "cached": false, "error": ""}


# ---------------------------------------------------------------- folder_drop
## Ghi danh sach cau can doc (UTF-8 co BOM de Excel doc dung). Khong ghi de file da co.
static func write_lines_csv(dir: String, jobs: Array) -> String:
	DirAccess.make_dir_recursive_absolute(dir)
	var p: String = dir.path_join("lines.csv")
	var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_buffer(PackedByteArray([0xEF, 0xBB, 0xBF]))
	f.store_line("line_id,voice_key,speed,text")
	for jb: Dictionary in jobs:
		f.store_line("%s,%s,%.2f,\"%s\"" % [jb["line_id"], str(jb["voice"]).replace(",", " "), float(jb.get("speed", 1.0)), str(jb["text"]).replace("\"", "\"\"")])
	f.close()
	return p


## Tim <line_id>.wav / .mp3 trong dir hoac dir/out.
static func find_drop_files(dir: String, jobs: Array) -> Dictionary:
	var found: Dictionary = {}
	for jb: Dictionary in jobs:
		for sub: String in ["", "out"]:
			for ext: String in ["wav", "mp3"]:
				var p: String = dir.path_join(sub).path_join("%s.%s" % [jb["line_id"], ext]) if sub != "" else dir.path_join("%s.%s" % [jb["line_id"], ext])
				if not found.has(jb["line_id"]) and FileAccess.file_exists(p):
					found[jb["line_id"]] = p
	return found


# ---------------------------------------------------------------- danh sach cau can tao giong
## -> [{line_id, text, voice, voice_id, speaker, speed}] theo thu tu phim. voice_map: voc_* -> id giong TTS (ghi de).
static func build_jobs(registry: RefCounted, scenes: Dictionary, voice_map: Dictionary) -> Array:
	var cast_voice: Dictionary = {}
	for c: Dictionary in scenes.get("cast", []):
		cast_voice[str(c["cast_id"])] = str(c.get("voice", ""))
	cast_voice["narrator"] = str(scenes.get("narrator", {}).get("voice", ""))
	var out: Array = []
	var dspeed: float = float(scenes.get("project", {}).get("voice_speed", 1.0))   # RC22 fast narration
	for sc: Dictionary in scenes.get("scenes", []):
		for sh: Dictionary in sc.get("shots", []):
			for ln: Dictionary in sh.get("lines", []):
				var spk: String = str(ln.get("speaker", "narrator"))
				var vid: String = str(cast_voice.get(spk, ""))
				var key: String = str(voice_map.get(vid, registry.get_asset(vid).get("adapter_voice_key", "")))
				out.append({"line_id": str(ln["line_id"]), "text": str(ln["text"]), "voice": key, "voice_id": vid, "speaker": spk,
					"speed": float(ln.get("delivery", {}).get("speed", dspeed))})
	return out
