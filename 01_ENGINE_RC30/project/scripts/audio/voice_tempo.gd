extends RefCounted
## RC28: toc do giong + toc do muc tieu (tu/phut), giong tool giong.
## - Giong that (MP3/WAV tai len hoac TTS): FFmpeg atempo co gian thoi gian, GIU NGUYEN cao do.
## - Do toc do: so tu / tong thoi gian noi (khong tinh khoang nghi) x 60.
## - Khong chay ma tu JSON; chi doi file am thanh trong thu muc cache.

const MIN_SPEED: float = 0.7
const MAX_SPEED: float = 1.6


## line_id -> so tu, theo dung thu tu trong phim
static func word_counts(scenes: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for sc: Dictionary in scenes.get("scenes", []):
		for sh: Dictionary in sc.get("shots", []):
			for ln: Dictionary in sh.get("lines", []):
				out[str(ln.get("line_id", ""))] = count_words(str(ln.get("text", "")))
	return out


static func count_words(text: String) -> int:
	var n: int = 0
	for w: String in text.split(" ", false):
		if RegEx.create_from_string("[\\p{L}\\p{N}]").search(w) != null:
			n += 1
	return n


## tu/phut cua cac cau co thoi luong. 0 neu khong do duoc.
static func wpm(words: Dictionary, durations: Dictionary) -> float:
	var w: int = 0
	var d: float = 0.0
	for lid: Variant in durations.keys():
		if words.has(lid):
			w += int(words[lid])
			d += float(durations[lid])
	return float(w) * 60.0 / d if d > 0.05 and w > 0 else 0.0


## Toc do can dat de giong dat muc tieu. base_wpm do o toc do base_speed.
## -> {speed, clamped}
static func speed_for_target(target_wpm: float, base_wpm: float, base_speed: float = 1.0) -> Dictionary:
	if target_wpm <= 0.0 or base_wpm <= 0.0:
		return {"speed": base_speed, "clamped": false}
	var raw: float = base_speed * target_wpm / base_wpm
	var s: float = snappedf(clampf(raw, MIN_SPEED, MAX_SPEED), 0.01)
	return {"speed": s, "clamped": absf(s - raw) > 0.006}


## Ten thu muc cache on dinh cho 1 bo file goc + he so
static func cache_key(files: Dictionary, factor: float) -> String:
	var keys: Array = files.keys()
	keys.sort()
	var src: String = ""
	for k: Variant in keys:
		var p: String = str(files[k])
		src += str(k) + "=" + p + ":" + str(FileAccess.get_modified_time(p)) + ";"
	return "%s_%04d" % [src.md5_text().substr(0, 12), roundi(factor * 1000.0)]


## Co gian tat ca file (chay trong Thread duoc). -> {ok, files: {line_id: wav}, errors: []}
static func stretch(ffmpeg: String, files: Dictionary, factor: float, out_dir: String) -> Dictionary:
	var res: Dictionary = {"ok": true, "files": {}, "errors": []}
	if ffmpeg == "":
		return {"ok": false, "files": {}, "errors": ["Không tìm thấy FFmpeg"]}
	DirAccess.make_dir_recursive_absolute(out_dir)
	var f: float = clampf(factor, 0.5, 2.0)
	for lid: Variant in files.keys():
		var src: String = str(files[lid])
		var dst: String = out_dir.path_join(str(lid) + ".wav")
		if FileAccess.file_exists(dst) and FileAccess.get_modified_time(dst) >= FileAccess.get_modified_time(src):
			res["files"][lid] = dst
			continue
		var tmp: String = dst + ".part.wav"
		var out: Array = []
		var code: int = OS.execute(ffmpeg, PackedStringArray(["-hide_banner", "-y", "-v", "error", "-i", src,
			"-filter:a", "atempo=%.4f" % f, "-c:a", "pcm_s16le", tmp]), out, true)
		if code == 0 and FileAccess.file_exists(tmp):
			if FileAccess.file_exists(dst):
				DirAccess.remove_absolute(dst)
			DirAccess.rename_absolute(tmp, dst)
			res["files"][lid] = dst
		else:
			if FileAccess.file_exists(tmp):
				DirAccess.remove_absolute(tmp)
			(res["errors"] as Array).append("%s: FFmpeg lỗi %d %s" % [lid, code, "\n".join(out).strip_edges().left(160)])
	res["ok"] = (res["errors"] as Array).is_empty()
	return res
