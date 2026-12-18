extends Node
## BlockStory V0.14 - Xuat video hoan chinh (Render Queue).
## Chay trong tien trinh Godot rieng (co cua so, can GPU):  -- --render=<job.json>  hoac  -- --render-file=<scenes.json> --out=<thu muc> --quality=cinematic
## Tung canh: dung lai khung hinh theo t (ScenePlayer la ham thuan cua t) trong SubViewport dung kich thuoc (1080p / 720p),
## day anh RGB qua ong (pipe) vao FFmpeg -> scenes cache MP4 (chi render lai canh da doi, chay lai thi tiep tuc).
## Am thanh: Audio Director tron offline 48 kHz stereo (chan dinh -1 dBFS) -> ghep vao final.mp4 + clip tung canh + stems + SRT + timeline.json.

const MotionAudit: GDScript = preload("res://scripts/engines/motion_audit.gd")
const CollisionAudit: GDScript = preload("res://scripts/engines/collision_audit_bridge.gd")
const FilmUI: GDScript = preload("res://scripts/ui/film_ui.gd")
const ScenePlayer: GDScript = preload("res://scripts/scene/scene_player.gd")
const FilmDirector: GDScript = preload("res://scripts/scene/film_director.gd")
const AudioDirector: GDScript = preload("res://scripts/audio/audio_director.gd")

const ENGINE_VERSION: String = "1.0.0"
const AUDIO_RATE: int = 48000
const UI_BASE: Vector2i = Vector2i(1600, 900)          # toa do 2D cua lop phu de / HUD (giong cua so xem truoc)

## Che do chat luong (dac ta muc 17): FAST de xem nhanh, CINEMATIC mac dinh, ULTRA nang nhat.
const QUALITY: Dictionary = {
	"fast": {"w": 1280, "h": 720, "msaa": Viewport.MSAA_DISABLED, "fxaa": true, "scale": 1.0, "dof": RenderingServer.DOF_BLUR_QUALITY_LOW, "shadow": 2048, "level": 0},
	"cinematic": {"w": 1920, "h": 1080, "msaa": Viewport.MSAA_4X, "fxaa": false, "scale": 1.0, "dof": RenderingServer.DOF_BLUR_QUALITY_HIGH, "shadow": 4096, "level": 1},
	"ultra": {"w": 1920, "h": 1080, "msaa": Viewport.MSAA_4X, "fxaa": false, "scale": 1.5, "dof": RenderingServer.DOF_BLUR_QUALITY_HIGH, "shadow": 8192, "level": 2},
}
const FPS_ALLOWED: Array[int] = [24, 25, 30, 60]
## Thu tu uu tien bo ma hoa: phan cung truoc (NVENC cua RTX 3060+), roi phan mem.
const ENCODERS: Array[String] = ["h264_nvenc", "h264_qsv", "h264_amf", "libx264", "h264_mf", "libopenh264", "mpeg4"]

var job: Dictionary = {}
var out_dir: String = ""
var cache_dir: String = ""
var ffmpeg: String = ""
var encoder: String = ""
var log_lines: Array[String] = []
var progress: Dictionary = {}
var _status: Label
var _render_viewport: SubViewport
var _render_ui: Node
## Godot 4.3: giai phong FileAccess stderr cua execute_with_pipe dong nham fd cua tien trinh -> lan goi FFmpeg thu 3 hong.
## Giu lai den het tien trinh render.
var _keep_pipes: Array = []
var film_qc: Dictionary = {}
var final_mix_rel: String = "stems/mix_stereo.wav"


# ================================================================ ham thuan (selftest kiem duoc khong can GPU)
static func normalize_job(j: Dictionary) -> Dictionary:
	var q: String = str(j.get("quality", "cinematic")).to_lower()
	if not QUALITY.has(q):
		q = "cinematic"
	var fps: int = int(j.get("fps", 30))
	if not fps in FPS_ALLOWED:
		fps = 30
	var out: Dictionary = j.duplicate(true)
	out["quality"] = q
	out["fps"] = fps
	out["subtitles"] = bool(j.get("subtitles", true))
	out["scene_clips"] = bool(j.get("scene_clips", true))
	out["stems"] = bool(j.get("stems", true))
	out["voice_files"] = j.get("voice_files", {}) if j.get("voice_files", {}) is Dictionary else {}
	out["vertical"] = bool(j.get("vertical", false))
	out["watermark"] = bool(j.get("watermark", false))
	out["overlays"] = bool(j.get("overlays", true))
	var qs: Dictionary = QUALITY[q]
	out["width"] = int(j.get("width", qs["h"] if out["vertical"] else qs["w"]))
	out["height"] = int(j.get("height", qs["w"] if out["vertical"] else qs["h"]))
	return out


static func slug(s: String) -> String:
	var r: String = ""
	for ch: String in s.to_lower().strip_edges():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			r += ch
		elif r != "" and not r.ends_with("_"):
			r += "_"
	r = r.trim_suffix("_")
	return r if r != "" else "phim"


## Cac canh theo timeline: [{index, scene_id, start, end}] (lien tiep, het phim)
static func scene_spans(tl: Dictionary) -> Array:
	var out: Array = []
	for s: Dictionary in tl.get("shots", []):
		var sid: String = str(s["scene_id"])
		if out.is_empty() or str(out[-1]["scene_id"]) != sid:
			out.append({"index": out.size(), "scene_id": sid, "start": float(s["start"]), "end": float(s["end"])})
		else:
			out[-1]["end"] = float(s["end"])
	return out


## Khung [f0, f1) cua doan [s0, s1) o fps: cac canh noi nhau khong thieu/thua khung, tong = round(T*fps).
static func frame_range(s0: float, s1: float, fps: int) -> Array[int]:
	return [roundi(s0 * float(fps)), roundi(s1 * float(fps))]


static func _sha(v: Variant) -> String:
	return JSON.stringify(v, "", true).sha256_text()


## Khoa cache cua 1 canh: doi noi dung canh, thoi diem bat dau, cai dat, giong, dau phim -> render lai; canh khac giu nguyen.
static func scene_key(data: Dictionary, span: Dictionary, settings: Dictionary, voice_sig: Dictionary, prev_dep: bool) -> String:
	var scs: Array = data.get("scenes", [])
	var idx: int = int(span["index"])
	var root: Dictionary = {}
	for k: String in data.keys():
		if k != "scenes" and k != "audio":
			root[k] = data[k]
	var parts: Dictionary = {
		"engine": ENGINE_VERSION, "render_revision": "rc18c_motion_contact",
		"root": _sha(root),
		"scene": _sha(scs[idx]) if idx < scs.size() else "",
		"prev": _sha(scs[idx - 1]) if prev_dep and idx > 0 and idx - 1 < scs.size() else "",
		"start": snappedf(float(span["start"]), 0.001),
		"end": snappedf(float(span["end"]), 0.001),
		"settings": {"w": settings["width"], "h": settings["height"], "fps": settings["fps"], "q": settings["quality"],
			"subs": settings["subtitles"], "enc": str(settings.get("encoder", ""))},
		"voice": voice_sig,
	}
	return _sha(parts).substr(0, 16)


static func _ts(t: float) -> String:
	var ms: int = maxi(0, roundi(t * 1000.0))
	return "%02d:%02d:%02d,%03d" % [ms / 3600000, (ms / 60000) % 60, (ms / 1000) % 60, ms % 1000]


## Phu de SRT tu cac cau thoai (thoi gian theo giong that neu co)
static func srt_text(lines: Array) -> String:
	var out: PackedStringArray = PackedStringArray()
	var n: int = 0
	for l: Dictionary in lines:
		var txt: String = str(l.get("text", "")).strip_edges()
		if txt == "":
			continue
		n += 1
		out.append(str(n))
		out.append("%s --> %s" % [_ts(float(l["start"])), _ts(float(l["end"]))])
		out.append(txt)
		out.append("")
	return "\n".join(out)


## Danh sach bo ma hoa H.264 co trong ban FFmpeg (tu ket qua `ffmpeg -encoders`), theo thu tu uu tien.
static func encoders_in(listing: String) -> Array[String]:
	var have: Dictionary = {}
	for ln: String in listing.split("\n"):
		var p: PackedStringArray = ln.strip_edges().split(" ", false)
		if p.size() >= 2 and p[0].length() == 6 and p[0].begins_with("V"):
			have[p[1]] = true
	var out: Array[String] = []
	for e: String in ENCODERS:
		if have.has(e):
			out.append(e)
	return out


static func encoder_args(enc: String, quality: String) -> PackedStringArray:
	var lv: int = int(QUALITY.get(quality, QUALITY["cinematic"])["level"])
	match enc:
		"h264_nvenc":
			return PackedStringArray(["-c:v", enc, "-preset", ["p3", "p5", "p7"][lv], "-tune", "hq", "-rc", "vbr", "-cq", str([23, 19, 17][lv]), "-b:v", "0", "-profile:v", "high"])
		"h264_qsv":
			return PackedStringArray(["-c:v", enc, "-preset", ["fast", "medium", "slow"][lv], "-global_quality", str([25, 21, 19][lv])])
		"h264_amf":
			return PackedStringArray(["-c:v", enc, "-quality", ["speed", "balanced", "quality"][lv], "-rc", "cqp", "-qp_i", str([24, 20, 18][lv]), "-qp_p", str([26, 22, 20][lv])])
		"libx264":
			return PackedStringArray(["-c:v", enc, "-preset", ["veryfast", "veryfast", "slow"][lv], "-crf", str([23, 19, 17][lv])])
		"h264_mf", "libopenh264":
			return PackedStringArray(["-c:v", enc, "-b:v", ["5M", "10M", "14M"][lv]])
		_:
			return PackedStringArray(["-c:v", "mpeg4", "-q:v", ["5", "3", "2"][lv]])


## Lenh FFmpeg nhan anh RGB24 tu ong vao -> MP4 H.264 (BT.709, yuv420p)
static func video_cmd(enc: String, quality: String, w: int, h: int, fps: int, out_path: String) -> PackedStringArray:
	var a: PackedStringArray = PackedStringArray(["-hide_banner", "-loglevel", "error", "-nostats", "-y",
		"-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "%dx%d" % [w, h], "-r", str(fps), "-i", "-",
		"-vf", "scale=out_color_matrix=bt709:out_range=tv,format=yuv420p"])
	a.append_array(encoder_args(enc, quality))
	a.append_array(PackedStringArray(["-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-r", str(fps), "-an", "-f", "mp4", out_path]))
	return a


static func concat_list(paths: Array) -> String:
	var out: PackedStringArray = PackedStringArray()
	for p: String in paths:
		out.append("file '%s'" % p.replace("\\", "/").replace("'", "'\\''"))
	return "\n".join(out) + "\n"


# ================================================================ FFmpeg
static func _run(exe: String, args: PackedStringArray) -> Dictionary:
	var out: Array = []
	var code: int = OS.execute(exe, args, out, true)
	return {"code": code, "out": "\n".join(out)}


## Tim FFmpeg: job.ffmpeg -> <goc>/runtime/ffmpeg/bin -> PATH. Tra ve "" neu khong co.
static func find_ffmpeg(hint: String = "") -> String:
	var cands: Array[String] = []
	if hint != "":
		cands.append(hint)
	var root: String = FilmUI.root_dir()
	var exe: String = "ffmpeg.exe" if OS.get_name() == "Windows" else "ffmpeg"
	if root != "":
		cands.append(root.path_join("runtime").path_join("ffmpeg").path_join("bin").path_join(exe))
		cands.append(root.path_join("runtime").path_join("ffmpeg").path_join(exe))
	cands.append("ffmpeg")
	for c: String in cands:
		if c != "ffmpeg" and not FileAccess.file_exists(c):
			continue
		var r: Dictionary = _run(c, PackedStringArray(["-hide_banner", "-version"]))
		if int(r["code"]) == 0 and str(r["out"]).contains("ffmpeg version"):
			return c
	return ""


static func ffprobe_of(ff: String) -> String:
	if ff == "ffmpeg":
		return "ffprobe"
	var p: String = ff.get_base_dir().path_join(ff.get_file().replace("ffmpeg", "ffprobe"))
	return p if FileAccess.file_exists(p) else ""


## Chon bo ma hoa dung duoc that tren may nay (thu ma hoa 0.2 s anh den). preferred = ep dung 1 bo.
static func pick_encoder(ff: String, preferred: String = "") -> Dictionary:
	var lst: Dictionary = _run(ff, PackedStringArray(["-hide_banner", "-encoders"]))
	var avail: Array[String] = encoders_in(str(lst["out"]))
	var tried: Array[String] = []
	var order: Array[String] = []
	if preferred != "" and preferred in avail:
		order.append(preferred)
	for e: String in avail:
		if not e in order:
			order.append(e)
	for e2: String in order:
		var a: PackedStringArray = PackedStringArray(["-hide_banner", "-loglevel", "error", "-f", "lavfi", "-i", "color=c=gray:s=320x180:r=30:d=0.2",
			"-vf", "format=yuv420p"])
		a.append_array(encoder_args(e2, "fast"))
		a.append_array(PackedStringArray(["-f", "null", "-"]))
		var r: Dictionary = _run(ff, a)
		tried.append("%s:%s" % [e2, "ok" if int(r["code"]) == 0 else "loi"])
		if int(r["code"]) == 0:
			return {"encoder": e2, "available": avail, "tried": tried}
	return {"encoder": "", "available": avail, "tried": tried}


# ================================================================ chay render (tien trinh co cua so)
func _log(s: String) -> void:
	log_lines.append("[%s] %s" % [Time.get_time_string_from_system(), s])
	print("RENDER: " + s)
	if _status != null:
		_status.text = s


func _write_progress(extra: Dictionary) -> void:
	for k: String in extra.keys():
		progress[k] = extra[k]
	progress["time"] = Time.get_datetime_string_from_system()
	var f: FileAccess = FileAccess.open(out_dir.path_join("render_progress.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(progress, " "))
		f.close()


func _write_text(path: String, txt: String) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(txt)
		f.close()


func _finish(code: int, msg: String) -> int:
	_log(msg)
	_write_progress({"state": "done" if code == 0 else "error", "code": code, "message": msg})
	_write_text(out_dir.path_join("render_log.txt"), "\n".join(log_lines) + "\n")
	if code != 0:
		film_qc["render"] = {"status":"FAIL", "exit_code":code, "message":msg}
		_write_text(out_dir.path_join("film_qc.json"), JSON.stringify(film_qc, "  "))
		_write_review_zip(false)
	return code


static func default_out_dir(title: String) -> String:
	var root: String = FilmUI.root_dir()
	var base: String = root.path_join("output") if root != "" else OS.get_user_data_dir().path_join("output")
	return base.path_join(slug(title) + "_video")


## main: node goc (main.gd) co registry, baker, exprs, sun, world_env, ground. Tra ve ma thoat (0 = xong).
func run(main: Node, j: Dictionary) -> int:
	job = normalize_job(j)
	film_qc = {"format":"blockstory.film_qc/1", "status":"STARTING"}
	final_mix_rel = "stems/mix_stereo.wav"
	var data: Variant = FilmUI.read_json(str(job.get("scenes_file", "")))
	var title: String = "phim"
	if data is Dictionary:
		title = str((data as Dictionary).get("project", {}).get("title", str(job.get("scenes_file", "phim")).get_file().get_basename()))
	out_dir = str(job.get("out_dir", ""))
	if out_dir == "":
		out_dir = default_out_dir(title)
	out_dir = out_dir.replace("\\", "/")
	cache_dir = str(job.get("cache_dir", out_dir.path_join("render_cache"))).replace("\\", "/")
	DirAccess.make_dir_recursive_absolute(cache_dir)
	_status_window(main)
	_log("BlockStory %s render: %s -> %s (%s %dx%d %dfps, phu de %s)" % [ENGINE_VERSION, job.get("scenes_file", ""), out_dir, str(job["quality"]).to_upper(),
		int(job["width"]), int(job["height"]), int(job["fps"]), "co" if bool(job["subtitles"]) else "khong"])
	_write_progress({"state": "starting", "scene": 0, "scenes": 0, "frame": 0, "frames": 0, "message": "Khởi động"})
	# ---- FFmpeg + bo ma hoa
	ffmpeg = find_ffmpeg(str(job.get("ffmpeg", "")))
	if ffmpeg == "":
		return _finish(3, "Khong tim thay FFmpeg (runtime/ffmpeg/bin hoac PATH). Chay lai CAI_DAT_VA_CAP_NHAT.bat de tai FFmpeg.")
	var pe: Dictionary = pick_encoder(ffmpeg, str(job.get("encoder", "")))
	encoder = str(pe["encoder"])
	_log("FFmpeg: %s · bo ma hoa co: %s · thu: %s" % [ffmpeg, ", ".join(pe["available"]), ", ".join(pe["tried"])])
	if encoder == "":
		return _finish(5, "FFmpeg khong ma hoa duoc H.264/MPEG-4 tren may nay.")
	job["encoder"] = encoder
	_log("Bo ma hoa: " + encoder)
	# ---- nap phim (trong SubViewport dung kich thuoc video)
	var qs: Dictionary = QUALITY[job["quality"]]
	var w: int = int(job["width"])
	var h: int = int(job["height"])
	var fps: int = int(job["fps"])
	var sv: SubViewport = SubViewport.new()
	_render_viewport = sv
	sv.size = Vector2i(w, h)
	sv.size_2d_override = Vector2i(UI_BASE.y, UI_BASE.x) if bool(job["vertical"]) else UI_BASE
	sv.size_2d_override_stretch = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.msaa_3d = qs["msaa"]
	sv.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if bool(qs["fxaa"]) else Viewport.SCREEN_SPACE_AA_DISABLED
	sv.scaling_3d_scale = float(qs["scale"])
	sv.positional_shadow_atlas_size = 4096
	sv.transparent_bg = false
	main.add_child(sv)
	RenderingServer.camera_attributes_set_dof_blur_quality(qs["dof"], true)
	RenderingServer.directional_shadow_atlas_set_size(int(qs["shadow"]), true)
	var cam: Camera3D = Camera3D.new()
	cam.fov = 40.0
	sv.add_child(cam)
	cam.current = true
	var layer: CanvasLayer = CanvasLayer.new()
	sv.add_child(layer)
	var fu: Node = FilmUI.new()
	_render_ui = fu
	sv.add_child(fu)
	fu.setup(main.get("registry"), main.get("baker"), main.get("exprs"), cam, {"sun": main.get("sun"), "fill": main.get("fill_light"), "rim": main.get("rim_light"), "env": main.get("world_env"), "ground": main.get("ground")}, layer)
	fu.set("render_mode", true)
	fu.set("show_subs", bool(job["subtitles"]))
	fu.set("show_overlays", bool(job["overlays"]))
	fu.set("vertical", bool(job["vertical"]))
	(fu.get("panel") as Control).visible = false
	(fu.get("ov_sub") as Label).add_theme_font_size_override("font_size", 44)
	(fu.get("overlay_root") as Control).visible = true
	if not data is Dictionary or (data as Dictionary).has("__parse_error"):
		return _finish(4, "Khong doc duoc file kich ban: " + str(job.get("scenes_file", "")))
	if bool(job["vertical"]) and data is Dictionary:
		if not (data as Dictionary).has("project"):
			data["project"] = {}
		data["project"]["aspect"] = "9:16"
	var ne: int = fu.call("load_scenes", data, str(job.get("scenes_file", "")).get_file())
	fu.set("watermark", bool(job["watermark"]))
	fu.set("vertical", bool(job["vertical"]))
	var issues: Array = fu.get("issues")
	var warn_missing: Array[String] = []
	for i: Dictionary in issues:
		if str(i["sev"]) == "W" and str(i["code"]) == "W012":
			warn_missing.append("%s %s" % [i["where"], i["msg"]])
	if ne > 0:
		var errs: Array[String] = []
		for i2: Dictionary in issues:
			if str(i2["sev"]) == "E":
				errs.append("%s %s %s" % [i2["code"], i2["where"], i2["msg"]])
		_write_text(out_dir.path_join("render_errors.txt"), "\n".join(errs) + "\n")
		return _finish(4, "Kich ban co %d loi -> khong render. Xem render_errors.txt" % ne)
	# giong that (neu co): line_id -> file
	var vf: Dictionary = job["voice_files"]
	var voice_sig: Dictionary = {}
	if not vf.is_empty():
		fu.call("_apply_voice", vf, "render job", [], true, 1.0)   # RC28: file da chinh toc do san; khong reset toc do / nhip canh, khong co gian lan 2
	var voice: Dictionary = fu.get("voice")
	for lid: String in (voice.get("files", {}) as Dictionary).keys():
		var p: String = str(voice["files"][lid])
		voice_sig[lid] = "%s|%d|%d" % [p.get_file(), FileAccess.get_file_as_bytes(p).size() if FileAccess.file_exists(p) else -1, FileAccess.get_modified_time(p)]
	var pl: Node3D = fu.get("player")
	var director: Node = fu.get("director")
	var tl: Dictionary = pl.tl
	if bool(job.get("require_voice", false)):
		var audio_map: Dictionary = voice.get("audio", {})
		var actual_lines: Array = tl.get("lines", [])
		if actual_lines.is_empty() or bool(tl.get("estimated", true)):
			return _finish(4, "QA007: missing real audio timing")
		for line: Dictionary in actual_lines:
			var lid: String = str(line["line_id"])
			var pcm: PackedFloat32Array = audio_map.get(lid, {}).get("samples", PackedFloat32Array())
			if pcm.is_empty() or str(line.get("timing_source", "")) != "audio":
				return _finish(4, "QA007: missing PCM for " + lid)
		_log("QA007_REAL_VOICE_LINES=%d" % actual_lines.size())
	var total: float = pl.total()
	var cfg: Dictionary = data.get("director", {})
	film_qc = {"format":"blockstory.film_qc/1", "status":"ADVISORY_NOT_VISUAL_CERTIFICATION", "duration":total, "story":FilmDirector.story_notes(data, tl, voice), "camera_safety":bool(cfg.get("camera_safety", false)), "pre_voice_asset_warnings":warn_missing, "protect_action_time":bool(cfg.get("protect_action_time", false))}
	if bool(cfg.get("quality_review", false)):
		_write_progress({"state":"review", "message":"Kiểm tra bố cục và va chạm theo thời lượng thực"})
		var step: float = maxf(0.35, total / 1200.0)
		film_qc["sample_step_s"] = step
		film_qc["camera_warnings"] = pl.camera_report(step)
		film_qc["collision_warnings"] = pl.collision_report(step)
		film_qc["review_status"] = "SAMPLED_NOT_EXHAUSTIVE"
	else:
		film_qc["review_status"] = "NOT_REQUESTED"
	_write_text(out_dir.path_join("film_qc.json"), JSON.stringify(film_qc, "  "))
	var spans: Array = scene_spans(tl)
	var n_frames: int = roundi(total * float(fps))
	_log("Phim %.2f s · %d canh · %d khung · giong: %s" % [total, spans.size(), n_frames, "%d cau that" % voice_sig.size() if not voice_sig.is_empty() else "chua co (thoi luong uoc luong, khong co tieng thoai)"])
	var miss_audio: Array[String] = director.missing_files()
	if not warn_missing.is_empty() or not miss_audio.is_empty():
		_log("CANH BAO tai nguyen chua co file (khong thay bang khoi hop): %s" % "; ".join((warn_missing + miss_audio).slice(0, 12)))
	_write_progress({"state": "audio", "scenes": spans.size(), "frames": n_frames, "message": "Trộn âm thanh 48 kHz"})
	# ---- am thanh: tron offline + stems
	var t_a: int = Time.get_ticks_msec()
	DirAccess.make_dir_recursive_absolute(out_dir.path_join("stems"))
	var st: Dictionary = director.render_stems(out_dir.path_join("stems"), AUDIO_RATE)
	var mix: String = out_dir.path_join("stems").path_join("mix_stereo.wav")
	film_qc["missing_audio_ids"] = miss_audio
	film_qc["master_audio"] = {"status":"NOT_REQUESTED"}
	if bool(cfg.get("master_audio", false)):
		var master: Dictionary = _master_audio(mix)
		film_qc["master_audio"] = master
		if str(master.get("status", "")) == "OK":
			final_mix_rel = "stems/mix_mastered.wav"
			mix = out_dir.path_join(final_mix_rel)
	_write_text(out_dir.path_join("film_qc.json"), JSON.stringify(film_qc, "  "))
	_log("Am thanh: %d file stems, dinh %.1f dBFS (%.1f s)" % [(st["files"] as Array).size(), float(st["peak_db"]), float(Time.get_ticks_msec() - t_a) / 1000.0])
	# ---- hinh: tung canh (cache theo khoa)
	var scene_files: Array = []
	var scene_info: Array = []
	var done_frames: int = 0
	var t0: int = Time.get_ticks_msec()
	var rendered_frames: int = 0
	var collision_frames: Dictionary = {}
	var motion_review: RefCounted = MotionAudit.new()
	var proxy_path: String = out_dir.path_join("collision_proxy_trace.jsonl")
	var proxy_file: FileAccess = FileAccess.open(proxy_path, FileAccess.WRITE)
	var proxy_count: int = 0
	var proxy_stride: int = maxi(maxi(1, roundi(float(fps)/4.0)), ceili(float(n_frames)/360.0))
	for sp: Dictionary in spans:
		var fr: Array[int] = frame_range(float(sp["start"]), float(sp["end"]), fps)
		var k: int = int(sp["index"])
		var first_shot: int = pl.shot_at(float(sp["start"]) + 0.0001)
		var ti: Dictionary = pl.trn_info(first_shot)
		var prev_dep: bool = not ti.is_empty() and str(ti["kind"]) in ["dissolve", "slide", "wipe", "motion", "day_night", "timelapse"]
		var key: String = scene_key(data, sp, job, voice_sig, prev_dep)
		var base: String = "scene_%02d_%s" % [k + 1, slug(str(sp["scene_id"]))]
		var vid: String = cache_dir.path_join("%s_%s.mp4" % [base, key])
		var cached: bool = FileAccess.file_exists(vid) and FileAccess.file_exists(vid + ".ok")
		_clean_cache(base, vid)
		scene_info.append({"index": k + 1, "scene_id": sp["scene_id"], "start": sp["start"], "end": sp["end"], "frames": fr[1] - fr[0], "key": key, "cached": cached, "video": vid.get_file()})
		if cached:
			_log("Canh %d/%d %s: dung lai ban da render (khong doi)" % [k + 1, spans.size(), sp["scene_id"]])
			done_frames += fr[1] - fr[0]
			scene_files.append(vid)
			continue
		var part: String = vid.get_basename() + ".part.mp4"
		var cmd: PackedStringArray = video_cmd(encoder, str(job["quality"]), w, h, fps, part)
		var pp: Dictionary = OS.execute_with_pipe(ffmpeg, cmd)
		if pp.is_empty():
			return _finish(5, "Khong mo duoc FFmpeg de ma hoa.")
		_keep_pipes.append(pp)
		var pipe: FileAccess = pp["stdio"]
		var perr: FileAccess = pp.get("stderr", null)
		var pid: int = int(pp["pid"])
		await pl.prebake()
		pl.reset_motion_history()
		_log("Canh %d/%d %s: render %d khung" % [k + 1, spans.size(), sp["scene_id"], fr[1] - fr[0]])
		for fi: int in range(fr[0], fr[1]):
			var t: float = float(fi) / float(fps)
			await fu.call("prepare_frame", t)
			motion_review.sample(pl,t,fps)
			if proxy_file != null and proxy_count < 360 and (fi == fr[0] or fi % proxy_stride == 0):
				proxy_file.store_line(JSON.stringify(CollisionAudit.snapshot(pl,t)))
				proxy_count += 1
			for warning: String in pl.collision_frame_warnings(t):
				var row: Dictionary = collision_frames.get(warning, {"first_s": t, "last_s": t, "frames": 0})
				row["last_s"] = t
				row["frames"] = int(row["frames"]) + 1
				collision_frames[warning] = row
			await RenderingServer.frame_post_draw
			var img: Image = sv.get_texture().get_image()
			if img == null or img.get_width() != w or img.get_height() != h:
				pipe.close()
				return _finish(5, "Khong lay duoc anh %dx%d tu GPU (khung %d)" % [w, h, fi])
			img.convert(Image.FORMAT_RGB8)
			if not OS.is_process_running(pid):
				var em0: String = perr.get_as_text() if perr != null else ""
				return _finish(5, "FFmpeg da thoat (canh %d, khung %d, ma %d): %s" % [k + 1, fi, OS.get_process_exit_code(pid), em0.strip_edges().left(400)])
			pipe.store_buffer(img.get_data())
			if pipe.get_error() != OK or not OS.is_process_running(pid):
				var em: String = perr.get_as_text() if perr != null else ""
				return _finish(5, "FFmpeg dung giua chung (canh %d, khung %d): %s" % [k + 1, fi, em.strip_edges().left(400)])
			done_frames += 1
			rendered_frames += 1
			if fi % 15 == 0:
				var el: float = float(Time.get_ticks_msec() - t0) / 1000.0
				var rate: float = float(rendered_frames) / maxf(el, 0.001)
				_write_progress({"state": "video", "scene": k + 1, "frame": done_frames, "fps_render": snappedf(rate, 0.1),
					"eta_s": roundi(float(n_frames - done_frames) / maxf(rate, 0.01)), "message": "Cảnh %d/%d · khung %d/%d" % [k + 1, spans.size(), done_frames, n_frames]})
				if _status != null:
					_status.text = "Cảnh %d/%d · khung %d/%d · %.1f khung/giây" % [k + 1, spans.size(), done_frames, n_frames, rate]
		pipe.close()
		while OS.is_process_running(pid):
			await get_tree().create_timer(0.05).timeout
		var ec: int = OS.get_process_exit_code(pid)
		var em2: String = perr.get_as_text() if perr != null else ""
		if ec != 0 or not FileAccess.file_exists(part):
			return _finish(5, "FFmpeg loi khi ma hoa canh %d (ma %d): %s" % [k + 1, ec, em2.strip_edges().left(400)])
		DirAccess.rename_absolute(part, vid)
		_write_text(vid + ".ok", JSON.stringify({"key": key, "frames": fr[1] - fr[0], "encoder": encoder}))
		scene_files.append(vid)
	if proxy_file != null:
		proxy_file.close()
	var vt: float = float(Time.get_ticks_msec() - t0) / 1000.0
	_log("Hinh: %d khung moi render trong %.1f s (%.1f khung/giay), %d canh dung lai" % [rendered_frames, vt, float(rendered_frames) / maxf(vt, 0.001), spans.size() - _count_rendered(scene_info)])
	var fb: Node = main.get("baker")
	_log("QA006_FACE_BAKE count=%d time_ms=%d cache=%d" % [int(fb.get("rendered_bakes")), int(fb.get("bake_wait_ms")), (fb.get("cache") as Dictionary).size()])
	# ---- ghep: final.mp4 = noi cac canh (khong ma hoa lai) + am thanh AAC
	_write_progress({"state": "mux", "frame": n_frames, "message": "Ghép video + âm thanh"})
	var lst: String = cache_dir.path_join("concat.txt")
	_write_text(lst, concat_list(scene_files))
	var final_mp4: String = out_dir.path_join("final.mp4")
	var dur_s: String = "%.3f" % (float(n_frames) / float(fps))
	var mux: Dictionary = _run(ffmpeg, PackedStringArray(["-hide_banner", "-loglevel", "error", "-y", "-f", "concat", "-safe", "0", "-i", lst, "-i", mix,
		"-map", "0:v:0", "-map", "1:a:0", "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-ar", str(AUDIO_RATE), "-t", dur_s, "-movflags", "+faststart", final_mp4]))
	if int(mux["code"]) != 0:
		return _finish(6, "Loi ghep final.mp4: " + str(mux["out"]).left(400))
	# RC18X: AAC true-peak guard (always). Windows FFmpeg 8 delivered +2.8 dBTP after AAC encode while the
	# same mix measured -0.3 dBTP with FFmpeg 6 on Linux. If the delivered file exceeds -1.0 dBTP the audio is
	# re-encoded once through loudnorm dynamic mode (internal true-peak limiter, TP -2.5) and measured again.
	var final_check: Dictionary = _run(ffmpeg, PackedStringArray(["-hide_banner", "-nostats", "-i", final_mp4, "-vn", "-af", "loudnorm=I=-14:TP=-1.5:LRA=11:print_format=json", "-f", "null", "-"]))
	var aac_stats: Dictionary = FilmDirector.loudnorm_stats(str(final_check.get("out", "")))
	film_qc["aac_measurement"] = aac_stats if int(final_check.get("code", -1)) == 0 and not aac_stats.is_empty() else {"status":"NOT_MEASURED"}
	if not aac_stats.is_empty() and float(aac_stats.get("input_tp", -99.0)) > -1.0:
		var guarded: String = out_dir.path_join("final_tpguard.mp4")
		var gr: Dictionary = _run(ffmpeg, PackedStringArray(["-hide_banner", "-loglevel", "error", "-y", "-i", final_mp4, "-map", "0:v:0", "-map", "0:a:0", "-c:v", "copy",
			"-af", "loudnorm=I=-14:TP=-2.5:LRA=11,aresample=48000", "-c:a", "aac", "-b:a", "192k", "-ar", str(AUDIO_RATE), "-t", dur_s, "-movflags", "+faststart", guarded]))
		var g_stats: Dictionary = {}
		if int(gr["code"]) == 0 and FileAccess.file_exists(guarded):
			var gc: Dictionary = _run(ffmpeg, PackedStringArray(["-hide_banner", "-nostats", "-i", guarded, "-vn", "-af", "loudnorm=I=-14:TP=-1.5:LRA=11:print_format=json", "-f", "null", "-"]))
			g_stats = FilmDirector.loudnorm_stats(str(gc.get("out", "")))
		if not g_stats.is_empty() and float(g_stats.get("input_tp", 99.0)) <= -1.0:
			DirAccess.remove_absolute(final_mp4)
			DirAccess.rename_absolute(guarded, final_mp4)
			film_qc["aac_true_peak_guard"] = {"status": "APPLIED", "before_dbtp": aac_stats["input_tp"], "after_dbtp": g_stats["input_tp"], "after_lufs": g_stats["input_i"]}
			_log("RC18X AAC true-peak guard: %s -> %s dBTP (%s LUFS)" % [aac_stats["input_tp"], g_stats["input_tp"], g_stats["input_i"]])
		else:
			DirAccess.remove_absolute(guarded)
			film_qc["aac_true_peak_guard"] = {"status": "FAILED", "before_dbtp": aac_stats["input_tp"], "after": g_stats}
			_log("RC18X AAC true-peak guard FAILED; final.mp4 kept, peak %s dBTP" % aac_stats["input_tp"])
	elif not aac_stats.is_empty():
		film_qc["aac_true_peak_guard"] = {"status": "NOT_NEEDED", "dbtp": aac_stats["input_tp"]}
	# ---- clip rieng tung canh (co tieng)
	var clips_out: Array[String] = []
	if bool(job["scene_clips"]):
		var cdir: String = out_dir.path_join("scenes")
		DirAccess.make_dir_recursive_absolute(cdir)
		for si: int in range(scene_info.size()):
			var inf: Dictionary = scene_info[si]
			var fr2: Array[int] = frame_range(float(inf["start"]), float(inf["end"]), fps)
			var cp: String = cdir.path_join("%02d_%s.mp4" % [int(inf["index"]), slug(str(inf["scene_id"]))])
			var r2: Dictionary = _run(ffmpeg, PackedStringArray(["-hide_banner", "-loglevel", "error", "-y", "-i", scene_files[si],
				"-ss", "%.4f" % (float(fr2[0]) / float(fps)), "-t", "%.4f" % (float(fr2[1] - fr2[0]) / float(fps)), "-i", mix,
				"-map", "0:v:0", "-map", "1:a:0", "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-ar", str(AUDIO_RATE), "-shortest", "-movflags", "+faststart", cp]))
			if int(r2["code"]) == 0:
				clips_out.append(cp.get_file())
				inf["clip"] = "scenes/" + cp.get_file()
			else:
				_log("Canh %d: khong cat duoc clip rieng: %s" % [int(inf["index"]), str(r2["out"]).left(200)])
	# ---- phu de + timeline
	_write_text(out_dir.path_join("subtitles.srt"), srt_text(tl.get("lines", [])))
	var tlj: Dictionary = timeline_json(data, pl, director, scene_info, voice)
	_write_text(out_dir.path_join("timeline.json"), JSON.stringify(tlj, " ", false))
	if not bool(job["stems"]):
		for fs: String in st["files"]:
			if not fs.ends_with("mix_stereo.wav"):
				DirAccess.remove_absolute(fs)
	_log("XONG: %s (%.2f s, %d khung, %d clip canh, phu de SRT %d cau)" % [final_mp4, float(n_frames) / float(fps), n_frames, clips_out.size(), (tl.get("lines", []) as Array).size()])
	_write_progress({"final": final_mp4, "encoder": encoder, "rendered_frames": rendered_frames, "video_seconds": snappedf(vt, 0.1)})
	film_qc["collision_core_frames"] = {"coverage":"NEWLY_RENDERED_FRAMES_ONLY", "checked_frames":rendered_frames, "cached_frames":n_frames-rendered_frames, "warnings":collision_frames, "scope":"static route rejection, procedural arm overlap, arm-table proxy overlap, rate limit, grip and mouth contact diagnostics; not universal certification"}
	film_qc["motion_review"] = motion_review.report()
	film_qc["fcl_proxy_audit"] = _run_fcl_audit(proxy_path,proxy_count)
	film_qc["render"] = {"status":"PASS", "frames":n_frames, "rendered_frames":rendered_frames, "video_seconds":vt, "encoder":encoder, "final_mix":final_mix_rel}
	_write_text(out_dir.path_join("film_qc.json"), JSON.stringify(film_qc, "  "))
	var result: int = _finish(0, "RENDER=PASS " + final_mp4)
	_write_review_zip()
	return result


## QA004: release the render viewport after the last frame and mux, not during encoding.
func cleanup_after_run() -> void:
	if is_instance_valid(_render_ui):
		_render_ui.set_process(false)
		_render_ui.call("_stop_audio")
		var d: Node = _render_ui.get("director")
		if is_instance_valid(d):
			d.call("stop_all")
	if is_instance_valid(_render_viewport):
		_render_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_render_viewport.queue_free()
	_render_ui = null
	_render_viewport = null
	await get_tree().process_frame
	await get_tree().process_frame
	# Keep Godot 4.3 pipe references through all FFmpeg operations, release only now.
	_keep_pipes.clear()
	await get_tree().process_frame


func _count_rendered(info: Array) -> int:
	var n: int = 0
	for i: Dictionary in info:
		n += 0 if bool(i["cached"]) else 1
	return n


## Cache co gioi han: moi canh chi giu 1 ban (ban moi nhat); xoa ban cu + file .part do bi ngat giua chung.
func _clean_cache(base: String, keep: String) -> void:
	var d: DirAccess = DirAccess.open(cache_dir)
	if d == null:
		return
	for f: String in d.get_files():
		if f.begins_with(base + "_") and not keep.get_file() in [f, f.trim_suffix(".ok")]:
			DirAccess.remove_absolute(cache_dir.path_join(f))


func timeline_json(data: Dictionary, pl: Node3D, director: Node, scene_info: Array, voice: Dictionary) -> Dictionary:
	var shots: Array = []
	for s: Dictionary in pl.tl.get("shots", []):
		var sh: Dictionary = pl.shot_index.get(s["shot_id"], {})
		shots.append({"shot_id": s["shot_id"], "scene_id": s["scene_id"], "start": s["start"], "end": s["end"],
			"camera": str(sh.get("camera", {}).get("preset", "")), "transition_in": str(s.get("transition_in", {}).get("id", "trn_cut")) if s.get("transition_in", {}) is Dictionary else str(s.get("transition_in", ""))})
	var lines: Array = []
	var vfiles: Dictionary = voice.get("files", {})
	for l: Dictionary in pl.tl.get("lines", []):
		lines.append({"line_id": l["line_id"], "scene_id": l["scene_id"], "shot_id": l["shot_id"], "speaker": l["speaker"], "start": l["start"], "end": l["end"],
			"text": l.get("text", ""), "timing_source": l.get("timing_source", "estimated"), "voice_file": str(vfiles.get(str(l["line_id"]), "")).get_file()})
	var aclips: Array = []
	for c: Dictionary in director.clips:
		aclips.append({"track": c["track"], "id": c["id"], "start": snappedf(float(c["start"]), 0.001), "dur": snappedf(float(c["dur"]), 0.001), "gain_db": snappedf(float(c["gain_db"]), 0.1), "loop": c["loop"]})
	return {"format": "blockstory.timeline/1", "engine": ENGINE_VERSION, "title": str(data.get("project", {}).get("title", "")),
		"video": {"file": "final.mp4", "width": job["width"], "height": job["height"], "fps": job["fps"], "quality": job["quality"], "encoder": encoder,
			"subtitles_burned_in": job["subtitles"], "duration": snappedf(pl.total(), 0.001), "frames": roundi(pl.total() * float(job["fps"]))},
		"audio": {"file": final_mix_rel, "rate": AUDIO_RATE, "stems": ["voice", "music", "ambient", "sfx", "foley"]},
		"subtitles": "subtitles.srt", "scenes": scene_info, "shots": shots, "lines": lines, "audio_clips": aclips}


## Cua so nho hien tien do (cua so phai hien: Windows khong ve khi thu nho)
func _status_window(main: Node) -> void:
	var vp: Viewport = main.get_viewport()
	vp.disable_3d = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var layer: CanvasLayer = CanvasLayer.new()
	main.add_child(layer)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color("#141826")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	_status = Label.new()
	_status.position = Vector2(40, 40)
	_status.size = Vector2(1500, 800)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 40)
	layer.add_child(_status)


## Two-pass measured loudness normalization. Failure never replaces the original mix.
func _master_audio(source: String) -> Dictionary:
	var target: String = out_dir.path_join("stems/mix_mastered.wav")
	DirAccess.remove_absolute(target)
	var first: Dictionary = _run(ffmpeg, PackedStringArray(["-hide_banner", "-nostats", "-i", source, "-af", "loudnorm=I=-14:TP=-1.5:LRA=11:print_format=json", "-f", "null", "-"]))
	var stats: Dictionary = FilmDirector.loudnorm_stats(str(first.get("out", "")))
	if int(first.get("code", -1)) != 0 or stats.is_empty():
		_log("RC14 mastering skipped: unavailable measurement or silence")
		return {"status":"SKIPPED", "reason":"measurement unavailable or silence"}
	var filter: String = "loudnorm=I=-14:TP=-1.5:LRA=11:measured_I=%s:measured_TP=%s:measured_LRA=%s:measured_thresh=%s:offset=%s:linear=true:print_format=json" % [stats["input_i"], stats["input_tp"], stats["input_lra"], stats["input_thresh"], stats["target_offset"]]
	var second: Dictionary = _run(ffmpeg, PackedStringArray(["-hide_banner", "-nostats", "-y", "-i", source, "-af", filter, "-ar", "48000", "-c:a", "pcm_s24le", target]))
	var verified: Dictionary = {}
	if int(second.get("code", -1)) == 0 and FileAccess.file_exists(target):
		var check: Dictionary = _run(ffmpeg, PackedStringArray(["-hide_banner", "-nostats", "-i", target, "-af", "loudnorm=I=-14:TP=-1.5:LRA=11:print_format=json", "-f", "null", "-"]))
		if int(check.get("code", -1)) == 0:
			verified = FilmDirector.loudnorm_stats(str(check.get("out", "")))
	if verified.is_empty() or float(verified.get("input_tp", 99.0)) > -1.0:
		DirAccess.remove_absolute(target)
		_log("RC14 mastering verification failed; original mix retained")
		return {"status":"FALLBACK", "input":stats, "verification":verified}
	_log("RC14 master: %s LUFS -> %s LUFS; peak %s dBTP" % [stats["input_i"], verified["input_i"], verified["input_tp"]])
	return {"status":"OK", "target_lufs":-14.0, "input":stats, "output":verified, "stems_mastered":false, "aac_peak_not_measured":true}


func _write_review_zip(success: bool = true) -> void:
	var z: ZIPPacker = ZIPPacker.new()
	var path: String = out_dir.path_join("BAO_CAO_SAN_XUAT_RC26.zip")
	if z.open(path) != OK:
		_log("Could not create review ZIP; send individual JSON/log files.")
		return
	var paths: Array[String] = ["film_qc.json", "render_log.txt", "render_progress.json", "fcl_proxy_audit.json"]
	if success:
		paths.append_array(["timeline.json", "stems/audio_plan.json"])
	for rel: String in paths:
		var fp: String = out_dir.path_join(rel)
		if FileAccess.file_exists(fp) and z.start_file(rel) == OK:
			z.write_file(FileAccess.get_file_as_bytes(fp))
			z.close_file()
	z.close()
	# RC20: also keep a copy in <root>/reports/production so the launcher (and the user) always find it,
	# whichever window or shortcut started the render.
	var root_d: String = FilmUI.root_dir()
	if root_d != "":
		var pd: String = root_d.path_join("reports").path_join("production")
		DirAccess.make_dir_recursive_absolute(pd)
		var stamp: String = Time.get_datetime_string_from_system(false, false).replace(":", "").replace("-", "").replace("T", "_")
		DirAccess.copy_absolute(path, pd.path_join("BAO_CAO_SAN_XUAT_RC26_%s_%s.zip" % [stamp, slug(out_dir.get_file())]))


## Optional external backend: one bounded offline audit after render, no per-frame Python process.
func _run_fcl_audit(trace_path: String, count: int) -> Dictionary:
	var path: String = out_dir.path_join("fcl_proxy_audit.json")
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	var deps: String = ProjectSettings.globalize_path("res://../integrations").simplify_path()
	var state_path: String = deps.path_join("integration_status.json")
	var result: Dictionary = {"status":"NOT_AVAILABLE", "samples":count,"scope":"newly rendered sampled proxies only"}
	if count > 0 and FileAccess.file_exists(state_path):
		var state: Variant = JSON.parse_string(FileAccess.get_file_as_string(state_path))
		if state is Dictionary and str(state.get("fcl", {}).get("status", "")) == "PASS":
			var exe: String = str(state.get("fcl", {}).get("python", deps.path_join("fcl/Scripts/python.exe")))
			var script: String = ProjectSettings.globalize_path("res://integrations/fcl_audit.py")
			if FileAccess.file_exists(exe):
				_log("FCL: independent proxy collision audit (%d samples)" % count)
				var rr: Dictionary = _run(exe, PackedStringArray([script,"--trace",trace_path,"--out",path]))
				if int(rr["code"]) == 0 and FileAccess.file_exists(path):
					var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
					if parsed is Dictionary:
						return {"status":str(parsed.get("status", "UNKNOWN")),"samples":count,"candidate_pairs":parsed.get("findings", {}).size(),"report":"fcl_proxy_audit.json"}
				result["status"] = "FAIL"
				result["error"] = str(rr["out"]).left(1500)
	if count == 0:
		result["status"] = "NO_NEW_SAMPLES"
	_write_text(path,JSON.stringify(result,"  "))
	return result
