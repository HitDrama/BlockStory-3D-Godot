extends RefCounted
## V1.0: nhap 1 file giong dai (WAV/MP3) + SRT -> cat thanh <line_id>.wav theo thu tu cau trong phim.
## Ghep cue SRT vao cau theo so tu (cue co the ngan hon cau: nhieu cue = 1 cau). Ket qua dung tiep qua "Giong tu thu muc".

const WavIO: GDScript = preload("res://scripts/audio/wav_io.gd")


static func _ts(s: String) -> float:
	var m: RegExMatch = RegEx.create_from_string("(\\d+):(\\d+):(\\d+)[,.](\\d+)").search(s)
	if m == null:
		return -1.0
	return float(m.get_string(1)) * 3600.0 + float(m.get_string(2)) * 60.0 + float(m.get_string(3)) + float(m.get_string(4)) / pow(10.0, m.get_string(4).length())


## -> [{start, end, text}]
static func parse_srt(text: String) -> Array:
	var out: Array = []
	var blocks: PackedStringArray = text.replace("\r\n", "\n").replace("\r", "\n").strip_edges().split("\n\n", false)
	for b: String in blocks:
		var ls: PackedStringArray = b.strip_edges().split("\n")
		var ti: int = -1
		for k: int in range(ls.size()):
			if ls[k].contains("-->"):
				ti = k
				break
		if ti < 0:
			continue
		var parts: PackedStringArray = ls[ti].split("-->")
		var a: float = _ts(parts[0])
		var e: float = _ts(parts[1]) if parts.size() > 1 else -1.0
		if a < 0.0 or e <= a:
			continue
		out.append({"start": a, "end": e, "text": " ".join(ls.slice(ti + 1)).strip_edges()})
	return out


static func _words(s: String) -> int:
	var n: int = 0
	for w: String in s.replace("\n", " ").split(" ", false):
		if RegEx.create_from_string("[\\p{L}\\p{N}]").search(w) != null:
			n += 1
	return n


## Ghep cue -> cau. Bang so cue = so cau: 1-1. Khac: tich luy so tu cho den khi du so tu cua cau.
## -> {ok, segs: [{line_id, start, end}], error}
static func align(cues: Array, jobs: Array) -> Dictionary:
	if cues.is_empty() or jobs.is_empty():
		return {"ok": false, "error": "SRT rỗng hoặc phim không có câu thoại", "segs": []}
	var segs: Array = []
	if cues.size() == jobs.size():
		for i: int in range(jobs.size()):
			segs.append({"line_id": jobs[i]["line_id"], "start": cues[i]["start"], "end": cues[i]["end"]})
		return {"ok": true, "segs": segs, "mode": "1-1"}
	var ci: int = 0
	for i: int in range(jobs.size()):
		if ci >= cues.size():
			return {"ok": false, "error": "SRT hết cue ở câu %s (%d/%d)" % [jobs[i]["line_id"], i, jobs.size()], "segs": segs}
		var need: int = maxi(1, _words(str(jobs[i]["text"])))
		var got: int = 0
		var s0: float = float(cues[ci]["start"])
		var e0: float = float(cues[ci]["end"])
		while ci < cues.size():
			got += _words(str(cues[ci]["text"]))
			e0 = float(cues[ci]["end"])
			ci += 1
			if got >= need or (i == jobs.size() - 1 and ci >= cues.size()):
				break
			if float(got) >= float(need) * 0.85 and ci < cues.size() and _words(str(cues[ci]["text"])) > need - got + 2:
				break
		if i == jobs.size() - 1:
			while ci < cues.size():
				e0 = float(cues[ci]["end"])
				ci += 1
		segs.append({"line_id": jobs[i]["line_id"], "start": s0, "end": e0})
	return {"ok": true, "segs": segs, "mode": "words"}


## Cat file giong theo segs -> out_dir/<line_id>.wav (them 0.06 s dem 2 dau). -> {ok, files: {line_id: path}, error}
static func split(audio_path: String, segs: Array, out_dir: String, strict: bool = false) -> Dictionary:
	var a: Dictionary = WavIO.load_audio(audio_path)
	var pcm: Dictionary = {}
	if bool(a.get("ok", false)) and a.has("decoded_wav"):
		pcm = WavIO.decode_wav(FileAccess.get_file_as_bytes(str(a["decoded_wav"])))
	elif audio_path.to_lower().ends_with(".wav"):
		pcm = WavIO.decode_wav(FileAccess.get_file_as_bytes(audio_path))
	if not bool(pcm.get("ok", false)):
		return {"ok": false, "error": "Không đọc được PCM từ %s (MP3 cần FFmpeg)" % audio_path.get_file(), "files": {}}
	var s: PackedFloat32Array = pcm["samples"]
	var rate: int = int(pcm["rate"])
	DirAccess.make_dir_recursive_absolute(out_dir)
	var files: Dictionary = {}
	if strict:
		for seg: Dictionary in segs:
			if float(seg["start"]) < 0.0 or float(seg["end"]) > float(s.size()) / float(rate) + 0.02:
				return {"ok": false, "files": {}, "error": "SRT vượt thời lượng audio thực tế."}
	var pad: float = 0.0 if strict else 0.06
	for sg: Dictionary in segs:
		var i0: int = clampi(int((float(sg["start"]) - pad) * rate), 0, s.size())
		var i1: int = clampi(int((float(sg["end"]) + pad) * rate), i0, s.size())
		if i1 - i0 < rate / 20:
			continue
		var p: String = out_dir.path_join("%s.wav" % sg["line_id"])
		if WavIO.write_wav16(p, s.slice(i0, i1), rate):
			files[str(sg["line_id"])] = p
	var complete: bool = not files.is_empty() and (not strict or files.size() == segs.size())
	return {"ok": complete, "files": files, "error": "" if complete else "Không cắt đủ các câu thoại."}


## Exact text alignment: allows a sentence to span multiple SRT cues; rejects wrong text/order.
static func _normalized(text: String) -> String:
	return RegEx.create_from_string("[^\\p{L}\\p{N}\\p{M}]+").sub(text.to_lower(), "", true)


static func align_exact(cues: Array, jobs: Array) -> Dictionary:
	var segs: Array = []
	if cues.is_empty() or jobs.is_empty():
		return {"ok": false, "segs": [], "error": "SRT hoặc danh sách thoại rỗng."}
	var ci: int = 0
	var previous_end: float = 0.0
	for job: Dictionary in jobs:
		var expected: String = _normalized(str(job["text"]))
		var actual: String = ""
		var start: float = -1.0
		var end: float = -1.0
		if expected.is_empty():
			return {"ok": false, "segs": [], "error": "Câu thoại không có nội dung: " + str(job["line_id"])}
		while actual.length() < expected.length() and ci < cues.size():
			var cue: Dictionary = cues[ci]
			if float(cue["start"]) + 0.02 < previous_end:
				return {"ok": false, "segs": [], "error": "SRT bị chồng hoặc sai thứ tự thời gian."}
			if start < 0.0: start = float(cue["start"])
			end = float(cue["end"])
			previous_end = end
			actual += _normalized(str(cue["text"]))
			ci += 1
			if not expected.begins_with(actual): break
		if actual != expected:
			return {"ok": false, "segs": [], "error": "Nội dung SRT không khớp " + str(job["line_id"]) + ". Hãy xuất SRT đúng câu thoại hoặc dùng audio từng câu."}
		segs.append({"line_id": job["line_id"], "start": start, "end": end})
	if ci != cues.size():
		return {"ok": false, "segs": [], "error": "SRT còn cue thừa sau câu cuối."}
	return {"ok": true, "segs": segs, "mode": "exact"}
