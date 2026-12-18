extends RefCounted
## RC26.2: free disk space from finished render sessions. Every render folder (<root>/output/*_video) keeps the
## deliverables (final.mp4, subtitles.srt, reports, small json/txt) and loses the heavy intermediate data
## (per-scene clips, render cache, audio stems, frames, CapCut media snapshots, collision traces).
## TTS voice cache files older than 7 days are removed too. Folders listed in `busy` are skipped.

const HEAVY_DIRS: Array[String] = ["render_cache", "scenes", "stems", "capcut_media", "frames", "previews", "tmp"]
const HEAVY_FILES: Array[String] = ["collision_proxy_trace.jsonl", "scenes_render.json"]
const KEEP_EXT: Array[String] = ["mp4", "srt", "zip", "json", "txt", "md", "log"]
const VOICE_DAYS: float = 7.0


static func settings_path(root: String) -> String:
	return (root if root != "" else OS.get_user_data_dir()).path_join("config").path_join("studio_settings.json")


static func auto_clean_enabled(root: String) -> bool:
	var p: String = settings_path(root)
	if not FileAccess.file_exists(p):
		return true
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	return not (d is Dictionary) or bool((d as Dictionary).get("auto_clean", true))


static func set_auto_clean(root: String, on: bool) -> void:
	var p: String = settings_path(root)
	var d: Dictionary = {}
	if FileAccess.file_exists(p):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
		if v is Dictionary:
			d = v
	d["auto_clean"] = on
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d, " "))
		f.close()


static func _rm_tree(path: String) -> int:
	var freed: int = 0
	var d: DirAccess = DirAccess.open(path)
	if d == null:
		return 0
	for f: String in d.get_files():
		var fp: String = path.path_join(f)
		var fa: FileAccess = FileAccess.open(fp, FileAccess.READ)
		if fa != null:
			freed += fa.get_length()
			fa.close()
		DirAccess.remove_absolute(fp)
	for sub: String in d.get_directories():
		freed += _rm_tree(path.path_join(sub))
	DirAccess.remove_absolute(path)
	return freed


## -> {freed_bytes, sessions}
static func clean(root: String, busy: Array = []) -> Dictionary:
	var base: String = (root if root != "" else OS.get_user_data_dir()).path_join("output")
	var freed: int = 0
	var sessions: int = 0
	var norm_busy: Array = []
	for b: Variant in busy:
		norm_busy.append(str(b).replace("\\", "/").trim_suffix("/"))
	if DirAccess.dir_exists_absolute(base):
		for sess: String in DirAccess.get_directories_at(base):
			var sp: String = base.path_join(sess)
			if norm_busy.has(sp.replace("\\", "/")):
				continue
			if FileAccess.file_exists(sp.path_join("render.lock")):
				continue
			var before: int = freed
			for hd: String in HEAVY_DIRS:
				if DirAccess.dir_exists_absolute(sp.path_join(hd)):
					freed += _rm_tree(sp.path_join(hd))
			for f: String in DirAccess.get_files_at(sp):
				var fp: String = sp.path_join(f)
				if HEAVY_FILES.has(f) or not KEEP_EXT.has(f.get_extension().to_lower()):
					var fa: FileAccess = FileAccess.open(fp, FileAccess.READ)
					if fa != null:
						freed += fa.get_length()
						fa.close()
					DirAccess.remove_absolute(fp)
			if freed > before:
				sessions += 1
	var vc: String = (root if root != "" else OS.get_user_data_dir()).path_join("cache").path_join("voice")
	if DirAccess.dir_exists_absolute(vc):
		var now: int = int(Time.get_unix_time_from_system())
		for f2: String in DirAccess.get_files_at(vc):
			if f2 == "voice_log.txt":
				continue
			var fp2: String = vc.path_join(f2)
			if float(now - int(FileAccess.get_modified_time(fp2))) > VOICE_DAYS * 86400.0:
				var fb: FileAccess = FileAccess.open(fp2, FileAccess.READ)
				if fb != null:
					freed += fb.get_length()
					fb.close()
				DirAccess.remove_absolute(fp2)
	# RC28: ban giong da doi toc do (tao lai duoc tu giong goc) — xoa khi dong tool, tru luc dang render
	if norm_busy.is_empty():
		var vt: String = (root if root != "" else OS.get_user_data_dir()).path_join("cache").path_join("voice_tempo")
		if DirAccess.dir_exists_absolute(vt):
			freed += _rm_tree(vt)
	return {"freed_bytes": freed, "sessions": sessions}
