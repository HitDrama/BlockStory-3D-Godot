extends Node3D
## BlockStory 3D Studio V0.18 - nhap tai nguyen GLB/glTF co kiem tra + Blender che do nen (muc 14).
## Che do (sau dau --):  --selftest  |  --gallery  |  --render=<job.json> | --render-file=<scenes.json> [--out= --quality=fast|cinematic|ultra --fps= --no-subs] |  --dump-derived=<file>  |  (mac dinh) cua so: NHAN VAT / PHIM
## --report-dir=<thu muc>  noi ghi SELFTEST.txt va anh kiem tra

const NodeLifecycle: GDScript = preload("res://scripts/core/node_lifecycle.gd")
const Registry: GDScript = preload("res://scripts/core/registry.gd")
const Character: GDScript = preload("res://scripts/engines/character.gd")
const Poses: GDScript = preload("res://scripts/engines/poses.gd")
const FaceBaker: GDScript = preload("res://scripts/engines/face_baker.gd")
const SelfTest: GDScript = preload("res://scripts/tests/selftest.gd")
const SetBuilder: GDScript = preload("res://scripts/set/set_builder.gd")
const FilmUI: GDScript = preload("res://scripts/ui/film_ui.gd")
const ScenePlayer: GDScript = preload("res://scripts/scene/scene_player.gd")
const PropBuilder: GDScript = preload("res://scripts/set/prop_builder.gd")
const RenderJob: GDScript = preload("res://scripts/render/render_job.gd")

const ACTION_VI: Dictionary = {"act_idle": "Đứng yên", "act_walk": "Đi bộ", "act_run": "Chạy", "act_talk_gesture": "Nói",
	"act_wave": "Vẫy tay", "act_point": "Chỉ tay", "act_sit": "Ngồi", "act_stand_up": "Đứng dậy", "act_jump": "Nhảy", "act_shrug": "Nhún vai"}

var registry: RefCounted
var baker: Node
var exprs: Dictionary = {}
const EXP_ORDER: Array[String] = ["exp_neutral", "exp_happy", "exp_laughing", "exp_sad", "exp_angry", "exp_surprised", "exp_scared", "exp_confused"]
var report_dir: String = ""
var camera: Camera3D
var current: Node3D
var action: String = "act_idle"
var t: float = 0.0
var orbit_yaw: float = 0.55
var orbit_pitch: float = 0.12
var orbit_dist: float = 3.6
var orbit_target: Vector3 = Vector3(0, 1.0, 0)
var auto_spin: bool = false
var dragging: bool = false
var ui_status: Label
var ui_caption: Label
var char_ids: Array[String] = []
var char_picker: OptionButton
var dump_path: String = ""
var quick: bool = false
var acting_only: bool = false
var cast_only: bool = false
var cast_tag: String = "rc23"   # RC29: --cast-tag=rc29 (horror cast)
var storyboard_only: bool = false
var sky_only: bool = false
var cine_only: bool = false
var audio_only: bool = false
var animals_only: bool = false
const ENVS15: Array[String] = ["env_bathroom_01", "env_kids_bedroom_01", "env_convenience_store_01", "env_cafe_01", "env_barber_shop_01",
	"env_office_01", "env_gym_01", "env_playground_01", "env_intersection_01", "env_forest_01", "env_snowfield_01", "env_village_road_01"]
const ENVS16: Array[String] = ["env_dining_room_01", "env_apartment_01", "env_stairwell_01", "env_backyard_01", "env_computer_lab_01",
	"env_toy_store_01", "env_clothing_store_01", "env_fast_food_01", "env_pet_shop_01", "env_parking_lot_01", "env_gas_station_01",
	"env_train_station_01", "env_bus_interior_01", "env_meeting_room_01", "env_bank_01", "env_police_station_01", "env_fire_station_01",
	"env_clinic_01", "env_cinema_01", "env_swimming_pool_01", "env_basketball_court_01", "env_birthday_party_01", "env_beach_01",
	"env_mountain_01", "env_lake_01", "env_desert_01", "env_cave_01", "env_campsite_01"]
const ENVS17: Array[String] = ["env_bungalow_01", "env_villa_01", "env_storage_shed_01", "env_sports_hall_01", "env_teachers_room_01", "env_principal_office_01", "env_dorm_room_01", "env_lecture_hall_01", "env_school_bus_stop_01", "env_phone_store_01", "env_electronics_store_01", "env_street_food_01", "env_bus_stop_01", "env_bus_terminal_01", "env_metro_01", "env_car_interior_01", "env_overpass_01", "env_highway_01", "env_tunnel_01", "env_residential_01", "env_factory_01", "env_warehouse_01", "env_workshop_01", "env_post_office_01", "env_courthouse_01", "env_operating_room_01", "env_football_field_01", "env_concert_stage_01", "env_auditorium_01", "env_amusement_park_01", "env_stadium_01", "env_film_studio_01", "env_recording_studio_01", "env_meadow_01", "env_rice_field_01", "env_waterfall_01", "env_ocean_01", "env_island_01", "env_rainforest_01", "env_moon_01"]
var envs_only: bool = false
var assets_only: bool = false
var asset_dirs: Array[String] = []        # V0.18: thu muc goi da cai them (--asset-dir=)
var asset_src: String = ""
var asset_dest: String = ""
var env_filter: Array[String] = ENVS15
var tts_url: String = ""
var sun: DirectionalLight3D
var fill_light: DirectionalLight3D
var rim_light: DirectionalLight3D
var world_env: Environment
var ground: MeshInstance3D
var film: Node
var char_panel: Control
var return_to_film: Button
var mode_ui: String = "char"
var render_job: Dictionary = {}


func _ready() -> void:
	var mode: String = "viewer"
	for a: String in OS.get_cmdline_user_args():
		if a == "--quick": quick = true
		if a == "--acting": acting_only = true
		if a == "--storyboard": storyboard_only = true
		if a == "--sky": sky_only = true
		if a == "--cine": cine_only = true
		if a == "--audio": audio_only = true
		if a == "--animals": animals_only = true
		if a == "--envs": envs_only = true
		if a == "--cast": cast_only = true
		if a.begins_with("--cast-tag="): cast_only = true; cast_tag = a.get_slice("=", 1)
		if a.begins_with("--envs-only="):
			envs_only = true
			var ef: Array[String] = []
			ef.assign(a.substr(12).split(","))
			env_filter = ef
		if a == "--envs17":
			envs_only = true
			env_filter = ENVS17
		if a == "--envs16":
			envs_only = true
			env_filter = ENVS16
		if a == "--selftest": mode = "selftest"
		elif a == "--gallery": mode = "gallery"
		elif a == "--assets": assets_only = true
		elif a.begins_with("--asset-dir="): asset_dirs.append(a.substr(12).replace("\\", "/"))
		elif a.begins_with("--asset-check="):
			mode = "asset_check"
			asset_src = a.substr(14).replace("\\", "/")
		elif a.begins_with("--asset-install="):
			mode = "asset_install"
			asset_src = a.substr(16).replace("\\", "/")
		elif a.begins_with("--asset-dest="): asset_dest = a.substr(13).replace("\\", "/")
		elif a == "--blender-probe": mode = "blender_probe"
		elif a.begins_with("--export-kit="):
			mode = "export_kit"
			asset_dest = a.substr(13).replace("\\", "/")
		elif a.begins_with("--report-dir="): report_dir = a.substr(13).replace("\\", "/")
		elif a.begins_with("--motion-bench="):
			mode = "motion_bench"
			render_job["scenes_file"] = a.substr(15).replace("\\", "/")
		elif a.begins_with("--bench-modes="): render_job["bench_modes"] = a.substr(14)
		elif a.begins_with("--snap="): render_job["snaps"] = a.substr(7)
		elif a.begins_with("--import-clips="):
			mode = "import_clips"
			render_job["clip_src"] = a.substr(15).replace("\\", "/")
		elif a.begins_with("--clip-prefix="): render_job["clip_prefix"] = a.substr(14)
		elif a.begins_with("--clip-dest="): render_job["clip_dest"] = a.substr(12).replace("\\", "/")
		elif a == "--voice-probe": mode = "voice_probe"
		elif a == "--voice-film": mode = "voice_film"
		elif a.begins_with("--tts-url="): tts_url = a.substr(10)
		elif a.begins_with("--render="):
			mode = "render"
			var jv: Variant = FilmUI.read_json(a.substr(9).replace("\\", "/"))
			if jv is Dictionary:
				render_job.merge(jv, true)
		elif a.begins_with("--render-file="):
			mode = "render"
			render_job["scenes_file"] = a.substr(14).replace("\\", "/")
		elif a.begins_with("--out="): render_job["out_dir"] = a.substr(6).replace("\\", "/")
		elif a.begins_with("--quality="): render_job["quality"] = a.substr(10)
		elif a.begins_with("--fps="): render_job["fps"] = int(a.substr(6))
		elif a == "--no-subs": render_job["subtitles"] = false
		elif a == "--vertical": render_job["vertical"] = true
		elif a == "--watermark": render_job["watermark"] = true
		elif a == "--no-overlays": render_job["overlays"] = false
		elif a.begins_with("--ffmpeg="): render_job["ffmpeg"] = a.substr(9).replace("\\", "/")
		elif a.begins_with("--encoder="): render_job["encoder"] = a.substr(10)
		elif a.begins_with("--size="):
			var wh: PackedStringArray = a.substr(7).split("x")
			if wh.size() == 2:
				render_job["width"] = int(wh[0])
				render_job["height"] = int(wh[1])
		elif a.begins_with("--dump-derived="):
			mode = "dump"
			dump_path = a.substr(15).replace("\\", "/")
	if report_dir == "":
		report_dir = OS.get_user_data_dir().path_join("reports")
	if DisplayServer.get_name() == "headless":
		get_tree().node_removed.connect(_headless_release)
	registry = Registry.new()
	registry.load_dir("res://packs")
	# V0.18: goi tai nguyen nguoi dung da cai (<root>/user_assets/packs) + thu muc them tu dong lenh
	for ud: String in [user_packs_dir()] + asset_dirs:
		if DirAccess.dir_exists_absolute(ud):
			registry.load_dir(ud)
	baker = FaceBaker.new()
	baker.manual_render = mode == "render"
	add_child(baker)
	for e: String in registry.list_ids("expression"):
		exprs[e] = registry.get_asset(e).get("params", {})
	char_ids = registry.list_ids("character")
	char_ids.sort_custom(func(a: String, b: String) -> bool: return _order(a) < _order(b))
	if mode == "dump":
		var dump_code: int = _dump_derived()
		await _drain_cli()
		get_tree().quit(dump_code)
		return
	if mode == "export_kit":
		var kr: Dictionary = load("res://scripts/core/kit_export.gd").export_kit(registry, asset_dest, "1.0.0-rc18c-motion-contact")
		print("EXPORT_KIT=%s %d %s" % ["PASS" if bool(kr["ok"]) else "FAIL", int(kr["count"]), asset_dest])
		get_tree().quit(0 if bool(kr["ok"]) else 3)
		return
	if mode in ["asset_check", "asset_install", "blender_probe"]:
		var asset_code: int = _asset_cli(mode)
		await _drain_cli()
		get_tree().quit(asset_code)
		return
	if mode == "voice_film":
		var film_code: int = await _voice_film()
		await _drain_cli()
		get_tree().quit(film_code)
		return
	if mode == "voice_probe":
		get_tree().quit(await _voice_probe())
		return
	if mode == "selftest":
		var st: RefCounted = SelfTest.new()
		var code: int = await st.run(self, registry, baker, report_dir)
		st = null
		await _drain_cli()
		get_tree().quit(code)
		return
	_build_stage()
	if mode == "import_clips":
		var RL: GDScript = load("res://scripts/engines/retarget_lib.gd")
		var src: String = str(render_job["clip_src"])
		var files: Array = []
		if DirAccess.dir_exists_absolute(src):
			for fn: String in DirAccess.get_files_at(src):
				if fn.get_extension().to_lower() in ["glb", "gltf"]:
					files.append(src.path_join(fn))
		elif FileAccess.file_exists(src):
			files.append(src)
		var dest: String = str(render_job.get("clip_dest", user_packs_dir()))
		DirAccess.make_dir_recursive_absolute(dest)
		var host_n: Node3D = Node3D.new()
		add_child(host_n)
		var ir: Dictionary = RL.import_clips(files, dest, str(render_job.get("clip_prefix", src.get_file().get_basename())), host_n)
		if bool(ir.get("ok", false)):
			print("IMPORT_CLIPS=PASS %d %s" % [(ir["actions"] as Array).size(), ir["pack_dir"]])
		else:
			print("IMPORT_CLIPS=FAIL %s" % str(ir.get("error", "")))
		for sk: Dictionary in ir.get("skipped", []):
			print("IMPORT_CLIPS_SKIPPED %s %s" % [sk["file"], sk["reason"]])
		await _drain_cli()
		get_tree().quit(0 if bool(ir.get("ok", false)) else 3)
		return
	if mode == "motion_bench":
		var mb: Node = load("res://scripts/tests/motion_bench.gd").new()
		add_child(mb)
		var bm: Array = []
		bm.assign(str(render_job.get("bench_modes", "sequential,seek")).split(","))
		var sn: Array = []
		if str(render_job.get("snaps", "")) != "":
			sn.assign(str(render_job["snaps"]).split(","))
		if str(render_job.get("bench_modes", "x")) == "none":
			bm = []
		var mc: int = await mb.run(self, str(render_job["scenes_file"]), report_dir if report_dir != "" else "user://motion_bench", int(render_job.get("fps", 60)), bm, sn)
		await _drain_cli()
		get_tree().quit(mc)
		return
	if mode == "render":
		get_window().size = Vector2i(800, 450)
		var rj: Node = RenderJob.new()
		add_child(rj)
		var rc: int = await rj.run(self, render_job)
		await rj.call("cleanup_after_run")
		rj.queue_free()
		await _drain_cli()
		get_tree().quit(rc)
		return
	if mode == "gallery":
		await _run_gallery()
		await _drain_cli()
		get_tree().quit(0)
		return
	get_window().mode = Window.MODE_MAXIMIZED
	_build_ui()
	_show_character(char_ids[0])
	_set_mode("film")


## QA004: complete queued deletion and release cached GLTF state before CLI exits.
func _drain_cli() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	load("res://scripts/assets/glb_runtime.gd").clear_cache()
	await get_tree().process_frame


## V0.9: thu ket noi TTS Studio VIP that (khi dang mo): health, danh sach giong, 1 cau ngan qua POST /api/tts.
## Ghi VOICE_PROBE.txt. TTS Studio chua mo -> SKIP (khong phai loi). Tra ve 0 tru khi API tra loi sai.
func _voice_probe() -> int:
	var VA: GDScript = load("res://scripts/audio/voice_adapter.gd")
	var WI: GDScript = load("res://scripts/audio/wav_io.gd")
	var VI: GDScript = load("res://scripts/audio/voice_import.gd")
	var ad: Node = VA.new()
	add_child(ad)
	# Probe files belong only to this QA report, never to the stable voice cache.
	var probe_dir: String = report_dir.path_join("voice_probe")
	DirAccess.make_dir_recursive_absolute(probe_dir)
	ad.cache_dir = probe_dir
	ad.log_path = probe_dir.path_join("http.log")
	ad.retry_waits.clear()
	if tts_url != "":
		ad.base_url = tts_url
	var log: Array[String] = ["BLOCKSTORY QA005 REAL VOICE PROBE", "url=" + ad.base_url]
	var code: int = 1
	var h: Dictionary = await ad.health_check()
	log.append("health_ok=%s licensed=%s" % [h["ok"], h["licensed"]])
	if not bool(h["ok"]):
		log.append("health_error=" + str(h["message"]))
		log.append("VOICE_PROBE=SKIP (API unavailable)")
		code = 0
	else:
		var vs: Array = await ad.list_voices()
		log.append("voices=%d" % vs.size())
		if vs.is_empty():
			log.append("VOICE_PROBE=FAIL (no voices)")
		else:
			var key: String = str(vs[0]["id"])
			var res: Array = await ad.synthesize([{"line_id": "PROBE", "text": "Hello. This is a BlockStory voice test.", "voice": key, "speed": 1.0}], true)
			if res.is_empty() or str(res[0].get("error", "")) != "":
				log.append("tts_error=" + ("no result" if res.is_empty() else str(res[0]["error"])))
				log.append("VOICE_PROBE=FAIL")
			else:
				var audio_path: String = str(res[0].get("file", ""))
				var audio: Dictionary = WI.load_audio(audio_path)
				var pcm_ok: bool = bool(audio.get("ok", false)) and (audio.get("samples", PackedFloat32Array()) as PackedFloat32Array).size() > 0
				var sp: String = audio_path.get_basename() + ".srt"
				var cues: Array = VI.parse_srt(FileAccess.get_file_as_string(sp)) if FileAccess.file_exists(sp) else []
				var srt_ok: bool = not cues.is_empty()
				log.append("audio=%s pcm=%s duration=%.3f format=%s" % [audio_path.get_file(), pcm_ok, float(audio.get("duration", 0.0)), str(audio.get("format", ""))])
				log.append("srt_valid=%s cues=%d" % [srt_ok, cues.size()])
				log.append("VOICE_PROBE=" + ("PASS" if pcm_ok and srt_ok else "FAIL"))
				code = 0 if pcm_ok and srt_ok else 1
	# Keep only probe audio and SRT in the report; raw HTTP logs may include voice names.
	if FileAccess.file_exists(ad.log_path):
		DirAccess.remove_absolute(ad.log_path)
	ad.queue_free()
	await get_tree().process_frame
	var f: FileAccess = FileAccess.open(report_dir.path_join("VOICE_PROBE.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(log) + "\n")
		f.close()
	print("\n".join(log))
	return code


## QA007: synthesize the existing sample with two real voices; isolated report only.
func _voice_film() -> int:
	var VA: GDScript = load("res://scripts/audio/voice_adapter.gd")
	var WI: GDScript = load("res://scripts/audio/wav_io.gd")
	var VI: GDScript = load("res://scripts/audio/voice_import.gd")
	var ad: Node = VA.new()
	add_child(ad)
	var dest: String = report_dir.path_join("voice_film")
	DirAccess.make_dir_recursive_absolute(dest)
	ad.cache_dir = dest
	ad.log_path = report_dir.get_base_dir().path_join("voice_film_http.log")
	ad.retry_waits.clear()
	if tts_url != "":
		ad.base_url = tts_url
	var report: Dictionary = {"status": "FAIL", "files": {}, "lines": [], "voices_used": 0}
	var h: Dictionary = await ad.health_check()
	if not bool(h.get("ok", false)) or not bool(h.get("licensed", false)):
		report["reason"] = "API unavailable or unlicensed"
	else:
		var voices: Array = await ad.list_voices()
		var preferred: Array[String] = []
		var other: Array[String] = []
		for v: Dictionary in voices:
			var key: String = str(v.get("id", ""))
			if key == "" or key in preferred or key in other:
				continue
			var lang: String = str(v.get("language", "")).to_lower()
			if lang == "en" or lang.begins_with("en-") or lang == "english":
				preferred.append(key)
			else:
				other.append(key)
		var keys: Array[String] = preferred.duplicate()
		keys.append_array(other)
		report["voices_available"] = keys.size()
		report["english_prefix_matches"] = preferred.size()
		if keys.size() < 2:
			report["reason"] = "Need two distinct voices"
		else:
			var data: Variant = FilmUI.read_json("res://samples/scenes.robot_beep.json")
			if not data is Dictionary or data.has("__parse_error"):
				report["reason"] = "Sample JSON unreadable"
			else:
				var vm: Dictionary = {"voc_narrator_01": keys[0], "voc_ari": keys[1]}
				var jobs: Array = VA.build_jobs(registry, data, vm)
				report["expected_lines"] = jobs.size()
				report["voices_used"] = 2
				ad.progress.connect(func(done: int, total: int, _message: String) -> void:
					print("QA007_VOICE_PROGRESS ", done, "/", total))
				var results: Array = await ad.synthesize(jobs, true)
				var files: Dictionary = {}
				var records: Array = []
				for i: int in range(jobs.size()):
					var jb: Dictionary = jobs[i]
					var lid: String = str(jb["line_id"])
					var rec: Dictionary = {"line_id": lid, "speaker": jb["speaker"], "voice_slot": 2 if str(jb["voice_id"]) == "voc_ari" else 1, "text": jb["text"], "ok": false}
					if i < results.size():
						var rr: Dictionary = results[i]
						if str(rr.get("line_id", "")) == lid and str(rr.get("error", "")) == "":
							var ap: String = str(rr.get("file", ""))
							var au: Dictionary = WI.load_audio(ap)
							var pcm: PackedFloat32Array = au.get("samples", PackedFloat32Array())
							var sp: String = ap.get_basename() + ".srt"
							var cues: Array = VI.parse_srt(FileAccess.get_file_as_string(sp)) if FileAccess.file_exists(sp) else []
							var text_parts: PackedStringArray = []
							var cue_end: float = 0.0
							for cue: Dictionary in cues:
								text_parts.append(str(cue.get("text", "")))
								cue_end = maxf(cue_end, float(cue.get("end", 0.0)))
							var norm: RegEx = RegEx.create_from_string("[^a-z0-9]+")
							var match_text: bool = norm.sub(" ".join(text_parts).to_lower(), "", true) == norm.sub(str(jb["text"]).to_lower(), "", true)
							var duration: float = float(au.get("duration", 0.0))
							var raw_duration: float = duration + float(au.get("trimmed_s", 0.0))
							var srt_ok: bool = not cues.is_empty() and match_text and absf(cue_end - raw_duration) <= 0.75
							rec.merge({"duration": duration, "raw_duration": raw_duration, "pcm_samples": pcm.size(), "srt_cues": cues.size(), "srt_text_match": match_text, "srt_end": cue_end, "audio_file": ap.get_file()}, true)
							if bool(au.get("ok", false)) and not pcm.is_empty() and srt_ok:
								files[lid] = ap
								rec["ok"] = true
						else:
							rec["reason"] = "TTS job failed or missing"
					records.append(rec)
					print("QA007_VOICE_LINE ", lid, " ", "PASS" if bool(rec["ok"]) else "FAIL")
				report["lines"] = records
				report["files"] = files
				if jobs.size() == 4 and files.size() == jobs.size():
					report["status"] = "PASS"
				else:
					report["reason"] = "Incomplete voice or SRT mismatch"
	if FileAccess.file_exists(ad.log_path):
		DirAccess.remove_absolute(ad.log_path)
	ad.queue_free()
	await get_tree().process_frame
	var f: FileAccess = FileAccess.open(report_dir.path_join("VOICE_FILM.json"), FileAccess.WRITE)
	if f == null:
		return 1
	f.store_string(JSON.stringify(report, "  "))
	f.close()
	print("VOICE_FILM=", report["status"])
	return 0 if report["status"] == "PASS" else 1


## Cong cu phat trien: ghi spot/slot/camera/path/vat can do Set Builder sinh ra cho moi boi canh builder.
func _dump_derived() -> int:
	var out: Dictionary = {}
	var code: int = 0
	for eid: String in registry.list_ids("environment"):
		var env: Dictionary = registry.get_asset(eid)
		if not env.has("builder"):
			continue
		var sb: RefCounted = SetBuilder.new()
		var holder: Node3D = Node3D.new()
		add_child(holder)
		var d: Dictionary = sb.build(env, holder)
		var obs: Array = []
		for o: Dictionary in d["obstacles"]:
			var od: Dictionary = {"id": o["id"], "center": o["center"], "size": o["size"]}
			if o.has("view_h"):
				od["view_h"] = o["view_h"]
			if o.has("poles"):
				od["poles"] = o["poles"]
			obs.append(od)
		out[eid] = {"spots": d["spots"], "prop_slots": d["prop_slots"], "camera_points": d["camera_points"], "obstacles": obs,
			"paths": d["paths"], "bounds": d["bounds"]}
		for e: String in d["errors"]:
			printerr("SETBUILDER ", eid, ": ", e)
			code = 1
		NodeLifecycle.queue_tree(holder)
	var f: FileAccess = FileAccess.open(dump_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, " ", false))
	f.close()
	print("DUMP_DERIVED=", dump_path)
	return code


## V0.14: chay --headless (selftest): bo mesh truoc khi node bi xoa -> tranh hang tram nghin dong
## 'Parameter "m" is null' cua trinh ve gia (dummy) trong Godot 4.3. Khong anh huong ban co cua so.
func _headless_release(n: Node) -> void:
	if not n is MeshInstance3D:
		return
	var p: Node = n
	while p != null:
		if p.is_queued_for_deletion():
			if (n as MeshInstance3D).mesh != null:
				(n as MeshInstance3D).mesh = null
			return
		p = p.get_parent()


func _order(id: String) -> int:
	var o: Array[String] = ["chr_ari", "chr_mina", "chr_leo", "chr_zoe", "chr_marco", "chr_elena"]
	return o.find(id) if o.has(id) else 99


# ------------------------------------------------------------------ san khau
func _build_stage() -> void:
	var we: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	var sky: Sky = Sky.new()
	var sm: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("#6fa8e8")
	sm.sky_horizon_color = Color("#cfe3f5")
	sm.ground_horizon_color = Color("#cfe3f5")
	sm.ground_bottom_color = Color("#8a9a7a")
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b8c8e0")
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.glow_enabled = false
	we.environment = env
	add_child(we)
	world_env = env
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 160, 0)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)
	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, -30, 0)
	fill.light_energy = 0.18
	fill.light_color = Color("#bcd4ff")
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(fill)
	fill_light = fill
	rim_light = DirectionalLight3D.new()
	rim_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	rim_light.light_energy = 0.0
	rim_light.visible = false
	add_child(rim_light)
	ground = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	var gm: StandardMaterial3D = StandardMaterial3D.new()
	gm.albedo_color = Color("#8fae74")
	gm.roughness = 0.95
	gm.metallic_specular = 0.1
	ground.material_override = gm
	add_child(ground)
	camera = Camera3D.new()
	camera.fov = 40.0
	add_child(camera)
	camera.current = true


func _make_character(cid: String) -> Node3D:
	var res: Dictionary = registry.resolve_appearance(cid)
	var c: Node3D = Character.new()
	add_child(c)
	c.setup(registry.get_asset(cid), res["appearance"], exprs, baker)
	return c


# ------------------------------------------------------------------ cua so xem
func _build_ui() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	var panel: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color("#16152aee")
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", sb)
	panel.position = Vector2(12, 60)
	panel.custom_minimum_size = Vector2(330, 0)
	layer.add_child(panel)
	char_panel = panel
	# thanh chon che do
	var tabs: HBoxContainer = HBoxContainer.new()
	tabs.position = Vector2(12, 12)
	layer.add_child(tabs)
	var brand: Label = Label.new()
	brand.text = "BLOCKSTORY 3D STUDIO · V1.0 RC30    "
	get_window().title = "BlockStory 3D Studio V1.0 RC30"   # RC27: window bar always matches the version shown
	if OS.has_feature("template"):   # customer build: product name, no build tag
		brand.text = "BLOCKSTORY 3D STUDIO · 1.0    "
		get_window().title = "BlockStory 3D Studio 1.0"
	brand.add_theme_font_size_override("font_size", 20)
	brand.add_theme_color_override("font_color", Color("#ff9a4d"))
	brand.add_theme_color_override("font_outline_color", Color("#16152a"))
	brand.add_theme_constant_override("outline_size", 6)
	tabs.add_child(brand)
	return_to_film = Button.new()
	return_to_film.text = "← VỀ SẢN XUẤT"
	return_to_film.pressed.connect(func() -> void: _set_mode("film"))
	tabs.add_child(return_to_film)
	film = FilmUI.new()
	add_child(film)
	film.setup(registry, baker, exprs, camera, {"sun": sun, "fill": fill_light, "rim": rim_light, "env": world_env, "ground": ground, "orbit": Callable(self, "_update_camera"), "orbit_input": Callable(self, "_unhandled_input"), "character_view": Callable(self, "_set_mode").bind("char"), "refresh_characters": Callable(self, "_refresh_char_picker")}, layer)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	var title: Label = Label.new()
	title.text = "XEM NHÂN VẬT"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color("#ff9a4d"))
	v.add_child(title)
	_section(v, "Nhân vật")
	var ob: OptionButton = OptionButton.new()
	char_picker = ob
	for cid: String in char_ids:
		ob.add_item(str(registry.get_asset(cid).get("name", {}).get("vi", cid)))
	ob.item_selected.connect(func(i: int) -> void: _show_character(char_ids[i]))
	v.add_child(ob)
	_section(v, "Biểu cảm")
	var ge: GridContainer = GridContainer.new()
	ge.columns = 2
	v.add_child(ge)
	for e: String in _expr_ids():
		var b: Button = Button.new()
		b.text = str(registry.get_asset(e).get("name", {}).get("vi", e))
		b.pressed.connect(func() -> void: if current: current.set_expression(e))
		ge.add_child(b)
	_section(v, "Hành động (xem thử)")
	var ga: GridContainer = GridContainer.new()
	ga.columns = 2
	v.add_child(ga)
	for a: String in Poses.ACTIONS:
		var b2: Button = Button.new()
		b2.text = ACTION_VI.get(a, a)
		b2.pressed.connect(func() -> void:
			action = a
			t = 0.0)
		ga.add_child(b2)
	_section(v, "Góc máy")
	var gc: HBoxContainer = HBoxContainer.new()
	v.add_child(gc)
	for pair: Array in [["Trước", 0.0], ["3/4", 0.55], ["Bên", 1.57], ["Sau", 3.14]]:
		var b3: Button = Button.new()
		b3.text = str(pair[0])
		var yaw: float = float(pair[1])
		b3.pressed.connect(func() -> void:
			orbit_yaw = yaw
			orbit_dist = 3.6
			orbit_target.y = 1.0)
		gc.add_child(b3)
	var bc: Button = Button.new()
	bc.text = "Cận mặt"
	bc.pressed.connect(func() -> void:
		orbit_yaw = 0.25
		orbit_dist = 1.35
		orbit_target.y = (current.get("height_m") as float) * 0.86 if current else 1.6)
	gc.add_child(bc)
	var spin: CheckBox = CheckBox.new()
	spin.text = "Tự xoay quanh"
	spin.toggled.connect(func(on: bool) -> void: auto_spin = on)
	v.add_child(spin)
	ui_status = Label.new()
	ui_status.add_theme_color_override("font_color", Color("#8fe0b0"))
	ui_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui_status.custom_minimum_size = Vector2(300, 0)
	v.add_child(ui_status)
	var hint: Label = Label.new()
	hint.text = "Kéo chuột trái/giữa: xoay · Lăn chuột: thu phóng"
	hint.add_theme_color_override("font_color", Color("#a3a1bd"))
	hint.add_theme_font_size_override("font_size", 12)
	v.add_child(hint)


func _refresh_char_picker() -> void:
	var old: String = char_ids[char_picker.selected] if is_instance_valid(char_picker) and char_picker.selected >= 0 and char_picker.selected < char_ids.size() else ""
	char_ids = registry.list_ids("character")
	char_ids.sort_custom(func(a: String, b: String) -> bool: return _order(a) < _order(b))
	if is_instance_valid(char_picker):
		char_picker.clear()
		for cid: String in char_ids:
			char_picker.add_item(str(registry.get_asset(cid).get("name", {}).get("vi", cid)))
		char_picker.select(maxi(0, char_ids.find(old)))


func _set_mode(m: String) -> void:
	mode_ui = m
	if is_instance_valid(return_to_film): return_to_film.visible = m == "char"
	char_panel.visible = m == "char"
	if current:
		current.visible = m == "char"
	film.set_active(m == "film")
	if m == "char":
		ground.visible = true
		sun.light_color = Color.WHITE
		sun.light_energy = 0.9
		sun.rotation_degrees = Vector3(-45, 160, 0)
		world_env.ambient_light_color = Color("#b8c8e0")
		orbit_target = Vector3(0, 1.0, 0)
		orbit_dist = 3.6
	else:
		orbit_target = Vector3(0, 1.0, 0)
		orbit_dist = 9.0
		orbit_pitch = 0.45


func _expr_ids() -> Array[String]:
	# thu tu co dinh de doc anh; id la khong co trong EXP_ORDER thi xep sau
	var all: Array[String] = registry.list_ids("expression")
	var out: Array[String] = []
	for e: String in EXP_ORDER:
		if all.has(e):
			out.append(e)
	for e: String in all:
		if not out.has(e):
			out.append(e)
	return out


func _section(v: VBoxContainer, text: String) -> void:
	var l: Label = Label.new()
	l.text = text.to_upper()
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color("#a3a1bd"))
	v.add_child(l)


func _show_character(cid: String) -> void:
	if current:
		current.queue_free()
	current = _make_character(cid)
	t = 0.0
	if ui_status:
		var a: Dictionary = registry.get_asset(cid)
		ui_status.text = "%s · cao %.2f m\n%s" % [cid, current.get("height_m"), str(a.get("ai_hint", ""))]


func _process(delta: float) -> void:
	if current == null or ui_status == null or mode_ui != "char":
		return
	t += delta
	current.apply_pose(Poses.evaluate(action, t))
	current.set_blink(fmod(t + 0.8, 3.7) < 0.12)
	if auto_spin:
		orbit_yaw += delta * 0.5
	_update_camera()


func _update_camera() -> void:
	# yaw = 0 dat camera o phia -Z (truoc mat nhan vat)
	var off: Vector3 = Vector3(sin(orbit_yaw) * cos(orbit_pitch), sin(orbit_pitch), -cos(orbit_yaw) * cos(orbit_pitch)) * orbit_dist
	camera.position = orbit_target + off
	camera.look_at(orbit_target, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			orbit_dist = maxf(0.8, orbit_dist * 0.92)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			orbit_dist = minf(40.0, orbit_dist * 1.08)
	elif event is InputEventMouseMotion and dragging:
		var mm: InputEventMouseMotion = event
		orbit_yaw -= mm.relative.x * 0.008
		orbit_pitch = clampf(orbit_pitch + mm.relative.y * 0.005, -0.3, 1.2)


# ------------------------------------------------------------------ chup anh kiem tra
func _snap() -> Image:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


func _caption_layer() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	ui_caption = Label.new()
	ui_caption.position = Vector2(24, 16)
	ui_caption.add_theme_font_size_override("font_size", 34)
	ui_caption.add_theme_color_override("font_color", Color.WHITE)
	ui_caption.add_theme_color_override("font_outline_color", Color.BLACK)
	ui_caption.add_theme_constant_override("outline_size", 10)
	layer.add_child(ui_caption)


func _cam(pos: Vector3, look: Vector3, fov: float = 40.0) -> void:
	camera.fov = fov
	camera.position = pos
	camera.look_at(look, Vector3.UP)


func _sheet(cells: Array, cols: int, cw: int, ch: int) -> Image:
	var rows: int = int(ceil(float(cells.size()) / float(cols)))
	var sheet: Image = Image.create(cols * cw, rows * ch, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("#16152a"))
	for i: int in range(cells.size()):
		var img: Image = cells[i]
		img.convert(Image.FORMAT_RGBA8)
		img.resize(cw, ch, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(img, Rect2i(0, 0, cw, ch), Vector2i((i % cols) * cw, (i / cols) * ch))
	return sheet


## RC23: line-up of every RC23 character (front, 3/4, back) + head close-ups.
func _gallery_cast(log: Array[String]) -> void:
	var ids: Array[String] = []
	for cid: String in registry.list_ids("character"):
		if (registry.get_asset(cid).get("tags", []) as Array).has(cast_tag):
			ids.append(cid)
	ids.sort()
	var per: int = 6
	var row: int = 0
	var i0: int = 0
	while i0 < ids.size():
		var group: Array[String] = []
		for k: int in range(i0, mini(i0 + per, ids.size())):
			group.append(ids[k])
		var cs: Array[Node3D] = []
		for i: int in range(group.size()):
			var c: Node3D = _make_character(group[i])
			c.position.x = (i - (group.size() - 1) / 2.0) * 1.2
			c.rotation.y = PI
			cs.append(c)
		for c2: Node3D in cs:
			await c2.prebake_faces()
			c2.apply_pose(Poses.idle(0.3))
		ui_caption.text = ", ".join(group)
		_cam(Vector3(0, 1.4, 8.4), Vector3(0, 1.0, 0), 40.0)
		var a1: Image = await _snap()
		_cam(Vector3(-4.6, 1.7, 6.9), Vector3(0, 1.0, 0), 40.0)
		var a2: Image = await _snap()
		_cam(Vector3(0, 1.6, -8.4), Vector3(0, 1.0, 0), 40.0)
		var a3: Image = await _snap()
		var heads: Array = []
		for c3: Node3D in cs:
			var h: float = c3.get("height_m")
			_cam(c3.position + Vector3(0.35, h * 0.86, 1.7), c3.position + Vector3(0, h * 0.84, 0), 36.0)
			heads.append(await _snap())
		var fn: String = "cast_%s_%02d.png" % [cast_tag, row]
		_sheet([a1, a2, a3], 1, 1280, 720).save_png(report_dir.path_join(fn))
		_sheet(heads, 3, 640, 360).save_png(report_dir.path_join("cast_%s_heads_%02d.png" % [cast_tag, row]))
		log.append(fn)
		for c4: Node3D in cs:
			c4.queue_free()
		await get_tree().process_frame
		i0 += per
		row += 1


func _run_gallery() -> void:
	DirAccess.make_dir_recursive_absolute(report_dir)
	get_window().size = Vector2i(1280, 720)
	_caption_layer()
	var log: Array[String] = ["BLOCKSTORY V1.0 GALLERY", "renderer=%s" % RenderingServer.get_video_adapter_name()]
	if cast_only:
		await _gallery_cast(log)
		log.append("GALLERY=DONE")
		var fct: FileAccess = FileAccess.open(report_dir.path_join("GALLERY.txt"), FileAccess.WRITE)
		fct.store_string("\n".join(log) + "\n")
		fct.close()
		return
	if envs_only:
		await _gallery_sets(log)
		log.append("GALLERY=DONE")
		var fe: FileAccess = FileAccess.open(report_dir.path_join("GALLERY.txt"), FileAccess.WRITE)
		fe.store_string("\n".join(log) + "\n")
		fe.close()
		return
	if assets_only:
		await _gallery_imported(log)
		log.append("GALLERY=DONE")
		var fi: FileAccess = FileAccess.open(report_dir.path_join("GALLERY.txt"), FileAccess.WRITE)
		fi.store_string("\n".join(log) + "\n")
		fi.close()
		return
	if animals_only:
		await _gallery_animals15(log)
		log.append("GALLERY=DONE")
		var fz: FileAccess = FileAccess.open(report_dir.path_join("GALLERY.txt"), FileAccess.WRITE)
		fz.store_string("\n".join(log) + "\n")
		fz.close()
		return
	if audio_only:
		await _gallery_audio(log)
		log.append("GALLERY=DONE")
		var fa: FileAccess = FileAccess.open(report_dir.path_join("GALLERY.txt"), FileAccess.WRITE)
		fa.store_string("\n".join(log) + "\n")
		fa.close()
		return
	if cine_only:
		await _gallery_cine(log)
		log.append("GALLERY=DONE")
		var fc: FileAccess = FileAccess.open(report_dir.path_join("GALLERY.txt"), FileAccess.WRITE)
		fc.store_string("\n".join(log) + "\n")
		fc.close()
		return
	if sky_only:
		await _gallery_sky(log)
		log.append("GALLERY=DONE")
		var fk: FileAccess = FileAccess.open(report_dir.path_join("GALLERY.txt"), FileAccess.WRITE)
		fk.store_string("\n".join(log) + "\n")
		fk.close()
		return
	if storyboard_only:
		await _gallery_storyboard(log)
		log.append("GALLERY=DONE")
		var fs: FileAccess = FileAccess.open(report_dir.path_join("GALLERY.txt"), FileAccess.WRITE)
		fs.store_string("\n".join(log) + "\n")
		fs.close()
		return
	if acting_only:
		await _gallery_acting(log)
		log.append("GALLERY=DONE")
		var fa: FileAccess = FileAccess.open(report_dir.path_join("GALLERY.txt"), FileAccess.WRITE)
		fa.store_string("\n".join(log) + "\n")
		fa.close()
		return
	# ---- tong quan: 6 nhan vat
	var cs: Array[Node3D] = []
	for i: int in range(char_ids.size()):
		var c: Node3D = _make_character(char_ids[i])
		c.position.x = (i - (char_ids.size() - 1) / 2.0) * 1.15
		cs.append(c)
	for c: Node3D in cs:
		await c.prebake_faces()
	ui_caption.text = "6 nhân vật · nhìn thẳng"
	_cam(Vector3(0, 1.35, -8.2), Vector3(0, 1.0, 0), 40.0)
	var a1: Image = await _snap()
	ui_caption.text = "6 nhân vật · góc 3/4"
	_cam(Vector3(4.5, 1.6, -6.8), Vector3(0, 1.0, 0), 40.0)
	var a2: Image = await _snap()
	ui_caption.text = "6 nhân vật · phía sau"
	_cam(Vector3(0, 1.5, 8.2), Vector3(0, 1.0, 0), 40.0)
	var a3: Image = await _snap()
	_sheet([a1, a2, a3], 1, 1280, 720).save_png(report_dir.path_join("gallery_00_overview.png"))
	log.append("gallery_00_overview.png")
	for c: Node3D in cs:
		c.queue_free()
	await get_tree().process_frame
	# ---- tung nhan vat: 8 bieu cam + tu the
	var n: int = 1
	for cid: String in char_ids:
		var c: Node3D = _make_character(cid)
		await c.prebake_faces()
		var h: float = c.get("height_m")
		var cells: Array = []
		for e: String in _expr_ids():
			c.set_expression(e)
			c.apply_pose(Poses.idle(0.0))
			ui_caption.text = str(registry.get_asset(e).get("name", {}).get("vi", e))
			_cam(Vector3(0.28, h * 0.87, -1.6), Vector3(0, h * 0.87 + 0.03, 0), 38.0)
			cells.append(await _snap())
		c.set_expression("exp_neutral")
		for pose: Array in [["act_talk_gesture", 0.4], ["act_wave", 0.3], ["act_walk", 0.3], ["act_run", 0.2], ["act_point", 0.5], ["act_sit", 1.0], ["act_jump", 0.55], ["act_shrug", 0.55]]:
			var a: String = pose[0]
			c.apply_pose(Poses.evaluate(a, float(pose[1])))
			var chair: Node3D = null
			c.position.y = 0.0
			if a == "act_sit":
				chair = Node3D.new()
				add_child(chair)
				var sbc: RefCounted = SetBuilder.new()
				sbc.set("_root", chair)
				sbc.call("_piece", "chair", Vector3.ZERO, 0.0, "#4f7fbf", "", "", "school_v1", 1)
				c.position.y = maxf(0.0, 0.42 - 0.325 * h / 1.9)
			ui_caption.text = ACTION_VI.get(a, a)
			_cam(Vector3(2.4, 1.5, -3.9), Vector3(0, h * 0.62, 0), 40.0)
			cells.append(await _snap())
			if chair != null:
				chair.queue_free()
			c.position.y = 0.0
		var fn: String = "gallery_%02d_%s.png" % [n, cid]
		_sheet(cells, 4, 640, 360).save_png(report_dir.path_join(fn))
		log.append(fn)
		c.queue_free()
		await get_tree().process_frame
		n += 1
	if quick:
		log.append("GALLERY=DONE")
		var fq: FileAccess = FileAccess.open(report_dir.path_join("GALLERY.txt"), FileAccess.WRITE)
		fq.store_string("\n".join(log) + "\n")
		fq.close()
		return
	await _gallery_acting(log)
	await _gallery_sets(log)
	await _gallery_props(log)
	await _gallery_storyboard(log)
	log.append("GALLERY=DONE")
	var f: FileAccess = FileAccess.open(report_dir.path_join("GALLERY.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(log) + "\n")
		f.close()


# ------------------------------------------------------------------ V0.8: thu vien dien xuat
func _gallery_acting(log: Array[String]) -> void:
	var cid: String = char_ids[0]
	ui_caption.add_theme_font_size_override("font_size", 64)
	var c: Node3D = _make_character(cid)
	await c.prebake_faces()
	var h: float = c.get("height_m")
	# 40 bieu cam, cuong do 1
	var cells: Array = []
	var exps: Array[String] = registry.list_ids("expression")
	exps.sort()
	c.apply_pose(Poses.idle(0.0))
	for e: String in exps:
		c.set_expression(e, 1.0, 0.0)
		await c.prebake_faces([e])
		c.set_expression(e, 1.0, 0.0)
		var body: Dictionary = registry.get_asset(e).get("params", {}).get("body", {})
		var pz: Dictionary = Poses.idle(0.0)
		for bk: String in body.keys():
			pz[bk] = float(pz.get(bk, 0.0)) + float(body[bk])
		c.apply_pose(pz)
		ui_caption.text = str(registry.get_asset(e).get("name", {}).get("vi", e))
		_cam(Vector3(0.35, h * 0.85, -1.9), Vector3(0, h * 0.84, 0), 38.0)
		cells.append(await _snap())
	_sheet(cells.slice(0, 20), 5, 512, 288).save_png(report_dir.path_join("gallery_11a_expressions.png"))
	_sheet(cells.slice(20), 5, 512, 288).save_png(report_dir.path_join("gallery_11b_expressions.png"))
	log.append("gallery_11a_expressions.png")
	log.append("gallery_11b_expressions.png")
	log.append("EXPRESSIONS=%d" % exps.size())
	# cuong do 0.33 / 0.66 / 1.0
	cells.clear()
	for e: String in ["exp_happy", "exp_sad", "exp_angry", "exp_shocked"]:
		for k: float in [0.0, 0.5, 0.75, 1.0]:
			c.set_expression(e, k, 0.0)
			await c.prebake_faces([e])
			c.set_expression(e, k, 0.0)
			c.apply_pose(Poses.idle(0.0))
			ui_caption.text = "%s · %d%%" % [str(registry.get_asset(e).get("name", {}).get("vi", e)), int(round(k * 100.0))]
			_cam(Vector3(0.2, h * 0.87, -1.4), Vector3(0, h * 0.87, 0), 38.0)
			cells.append(await _snap())
	_sheet(cells, 4, 640, 360).save_png(report_dir.path_join("gallery_11c_intensity.png"))
	log.append("gallery_11c_intensity.png")
	# hanh dong: tu the giua dong tac
	c.set_expression("exp_neutral", 1.0, 0.0)
	var acts: Array[String] = registry.list_ids("action")
	acts.sort()
	cells.clear()
	var sheet_n: int = 0
	for a: String in acts:
		var d: float = Poses.ActionsLib.duration(a) if Poses.ActionsLib.has(a) else float(registry.get_asset(a).get("natural_duration", 1.0))
		var tt: float = d * (0.3 if Poses.ActionsLib.is_loop(a) else 0.5)
		var pz: Dictionary = Poses.evaluate(a, tt)
		c.apply_pose(pz)
		c.position.y = 0.0
		var lie: bool = a in ["act_lie_sleep", "act_lie_down", "act_wake_up"] or str(registry.get_asset(a).get("end_pose", "")) == "lie"
		var sitp: bool = float(pz.get("hips_y", 0.0)) < -0.12 and not lie
		if sitp:
			c.position.y = maxf(0.0, 0.42 - 0.325 * h / 1.9) * clampf(-float(pz.get("hips_y", 0.0)) / 0.22, 0.0, 1.0)
		var bed: Node3D = null
		if lie:
			bed = Node3D.new()
			add_child(bed)
			var sbb: RefCounted = SetBuilder.new()
			sbb.set("_root", bed)
			sbb.call("_piece", "bed", Vector3(0, 0, 0), -90.0, "", "", "", "home_v1", 1)
			c.position.y = maxf(0.0, 0.55 - 0.55 * h / 1.9)
		ui_caption.text = "%s (%s)" % [str(registry.get_asset(a).get("name", {}).get("vi", a)), a.substr(4)]
		_cam(Vector3(1.9, 1.3, -2.9), Vector3(0, h * 0.5, 0), 40.0)
		cells.append(await _snap())
		if bed != null:
			bed.queue_free()
		if cells.size() == 24:
			sheet_n += 1
			var fn: String = "gallery_12%s_actions.png" % "abcdef"[sheet_n - 1]
			_sheet(cells, 4, 480, 270).save_png(report_dir.path_join(fn))
			log.append(fn)
			cells.clear()
	if not cells.is_empty():
		sheet_n += 1
		var fn2: String = "gallery_12%s_actions.png" % "abcdef"[sheet_n - 1]
		_sheet(cells, 4, 480, 270).save_png(report_dir.path_join(fn2))
		log.append(fn2)
	log.append("ACTIONS=%d" % acts.size())
	ui_caption.add_theme_font_size_override("font_size", 34)
	c.queue_free()
	await get_tree().process_frame


# ------------------------------------------------------------------ V0.11: anh sang + thoi tiet
## Moi o = mot canh ngan khong nhan vat, cung boi canh, doi preset anh sang / thoi tiet (chay qua ScenePlayer nhu phim that).
func _gallery_sky(log: Array[String]) -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	var pl: Node3D = ScenePlayer.new()
	add_child(pl)
	var hooks: Dictionary = {"sun": sun, "fill": fill_light, "rim": rim_light, "env": world_env, "ground": ground}
	var cells: Array = []
	var lights: Array[String] = ["lgt_dawn", "lgt_day_soft", "lgt_noon_bright", "lgt_sunset", "lgt_evening_warm", "lgt_night_street", "lgt_night_moon", "lgt_cinematic_moody"]
	for lg: String in lights:
		var sd: Dictionary = {"schema": "blockstory.scenes/1", "project": {"fps": 30}, "cast": [], "scenes": [{"scene_id": "sky", "environment": "env_street_01",
			"lighting": lg, "weather": "wth_clear", "background": {"birds": 6, "traffic": 2, "pedestrians": 0, "seed": 4}, "placements": [],
			"shots": [{"shot_id": "sky_sh01", "camera": {"preset": "cam_wide", "camera_point": "street_establishing"}, "min_duration": 3.0}]}]}
		pl.setup(registry, baker, exprs, sd, camera, hooks)
		pl.cur_scene = -1
		pl.evaluate(1.5)
		ui_caption.text = "%s · %s" % [lg, str(registry.get_asset(lg).get("name", {}).get("vi", ""))]
		cells.append(await _snap())
	_sheet(cells, 4, 640, 360).save_png(report_dir.path_join("gallery_15_lighting.png"))
	log.append("gallery_15_lighting.png")
	cells.clear()
	var wths: Array = [["wth_clear", "lgt_day_soft"], ["wth_cloudy", "lgt_day_soft"], ["wth_windy", "lgt_day_soft"], ["wth_rain_light", "lgt_day_soft"],
		["wth_rain_heavy", "lgt_storm_dark"], ["wth_storm", "lgt_storm_dark"], ["wth_snow", "lgt_day_soft"], ["wth_fog", "lgt_dawn"]]
	for wl: Array in wths:
		var sd2: Dictionary = {"schema": "blockstory.scenes/1", "project": {"fps": 30}, "cast": [], "scenes": [{"scene_id": "sky", "environment": "env_park_01",
			"lighting": wl[1], "weather": wl[0], "background": {"birds": 4, "seed": 9}, "placements": [],
			"shots": [{"shot_id": "sky_sh01", "camera": {"preset": "cam_wide", "camera_point": "ground_wide"}, "min_duration": 3.0}]}]}
		pl.setup(registry, baker, exprs, sd2, camera, hooks)
		pl.cur_scene = -1
		var tt: float = 1.5
		if str(wl[0]) == "wth_storm":
			# chup dung luc chop loe
			pl.evaluate(0.1)
			var lf: Node3D = pl.life
			var k: float = 0.0
			while k < 20.0 and lf.lightning_at(k) < 0.6:
				k += 0.02
			tt = k
		pl.evaluate(tt)
		ui_caption.text = "%s · %s" % [wl[0], str(registry.get_asset(str(wl[0])).get("name", {}).get("vi", ""))]
		cells.append(await _snap())
	_sheet(cells, 4, 640, 360).save_png(report_dir.path_join("gallery_16_weather.png"))
	log.append("gallery_16_weather.png")
	pl._clear_scene()
	pl.queue_free()
	layer.queue_free()
	ui_caption.text = ""
	await get_tree().process_frame


# ------------------------------------------------------------------ V0.5: boi canh + storyboard
func _gallery_sets(log: Array[String]) -> void:
	ground.visible = false
	var n: int = 30
	for eid: String in registry.list_ids("environment"):
		var env: Dictionary = registry.get_asset(eid)
		if not env.has("builder"):
			continue
		if envs_only and not env_filter.has(eid):
			n += 1
			continue
		var holder: Node3D = Node3D.new()
		add_child(holder)
		var d: Dictionary = SetBuilder.new().build(env, holder)
		var warm: bool = false
		sun.rotation_degrees = Vector3(-50, 150, 0)
		sun.light_energy = 0.95
		# danh dau spot: tru mau + ten
		var markers: Node3D = Node3D.new()
		holder.add_child(markers)
		for sp: Dictionary in d["spots"]:
			var p: Vector3 = Vector3(float(sp["position"][0]), 0, float(sp["position"][2]))
			var mi: MeshInstance3D = MeshInstance3D.new()
			var cm: CylinderMesh = CylinderMesh.new()
			cm.top_radius = 0.18
			cm.bottom_radius = 0.18
			cm.height = 0.05
			mi.mesh = cm
			var mm: StandardMaterial3D = StandardMaterial3D.new()
			mm.albedo_color = Color("#ff4fa3") if str(sp["kind"]) == "sit" else Color("#ffcc33")
			mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mi.material_override = mm
			mi.position = p + Vector3(0, 0.06 + (0.45 if str(sp["kind"]) == "sit" else 0.0), 0)
			markers.add_child(mi)
			var arrow: MeshInstance3D = MeshInstance3D.new()
			var bm: BoxMesh = BoxMesh.new()
			bm.size = Vector3(0.06, 0.03, 0.4)
			arrow.mesh = bm
			arrow.material_override = mm
			arrow.position = mi.position + SetBuilder.facing_dir(float(sp.get("facing_deg", 0))) * 0.3
			arrow.rotation.y = SetBuilder.yaw_of_facing(float(sp.get("facing_deg", 0)))
			markers.add_child(arrow)
			var lb: Label3D = Label3D.new()
			lb.text = str(sp["id"])
			lb.font_size = 56
			lb.pixel_size = 0.005 if bool(d["interior"]) else 0.012
			lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lb.no_depth_test = true
			lb.outline_size = 12
			lb.position = mi.position + Vector3(0, 0.35, 0)
			markers.add_child(lb)
		for pa: Dictionary in d["paths"]:
			var pts: Array = pa["points"]
			for i: int in range(pts.size() - 1):
				var a0: Vector3 = Vector3(float(pts[i][0]), 0.07, float(pts[i][2]))
				var a1: Vector3 = Vector3(float(pts[i + 1][0]), 0.07, float(pts[i + 1][2]))
				var seg: MeshInstance3D = MeshInstance3D.new()
				var sbm: BoxMesh = BoxMesh.new()
				sbm.size = Vector3(0.07, 0.02, a0.distance_to(a1))
				seg.mesh = sbm
				var sm2: StandardMaterial3D = StandardMaterial3D.new()
				sm2.albedo_color = Color("#3fd0ff")
				sm2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				seg.material_override = sm2
				seg.position = (a0 + a1) * 0.5
				seg.look_at_from_position(seg.position, a1 + Vector3(0.0001, 0, 0), Vector3.UP)
				markers.add_child(seg)
		var cells: Array = []
		var bmin: Vector3 = Vector3(float(d["bounds"]["min"][0]), 0, float(d["bounds"]["min"][2]))
		var bmax: Vector3 = Vector3(float(d["bounds"]["max"][0]), 0, float(d["bounds"]["max"][2]))
		var size_xz: float = maxf(bmax.x - bmin.x, bmax.z - bmin.z)
		var ceil: Node = holder.find_child("Ceiling", true, false)
		if ceil != null:
			(ceil as Node3D).visible = false
		ui_caption.text = "%s · nhìn từ trên (vàng = chỗ đứng/cửa, hồng = chỗ ngồi, xanh = đường đi)" % eid
		_cam(Vector3(0, size_xz * (1.05 if bool(d["interior"]) else 0.75), 0.01 + size_xz * 0.35), Vector3(0, 0, 0), 50.0)
		cells.append(await _snap())
		if ceil != null:
			(ceil as Node3D).visible = true
		markers.visible = false
		for cp: Dictionary in d["camera_points"]:
			ui_caption.text = "%s · camera %s" % [eid, cp["id"]]
			_cam(Vector3(float(cp["position"][0]), float(cp["position"][1]), float(cp["position"][2])),
				Vector3(float(cp["look_at"][0]), float(cp["look_at"][1]), float(cp["look_at"][2])), float(cp.get("fov", 50)))
			cells.append(await _snap())
			if cells.size() >= 4:
				break
		warm = warm
		var fn: String = "gallery_%02d_%s.png" % [n, eid]
		_sheet(cells, 2, 960, 540).save_png(report_dir.path_join(fn))
		log.append(fn)
		NodeLifecycle.queue_tree(holder)
		await get_tree().process_frame
		n += 1
	ground.visible = true


func _gallery_props(log: Array[String]) -> void:
	ground.visible = true
	var holder: Node3D = Node3D.new()
	add_child(holder)
	var ids: Array[String] = registry.list_ids("prop")
	var cols: int = 4
	var p4: Array = load("res://scripts/set/prop_builder4.gd").PROPS4
	ids = ids.filter(func(x: String) -> bool: return not p4.has(str(registry.get_asset(x).get("builder", {}).get("model", ""))) and not (registry.get_asset(x).get("tags", []) as Array).has("vehicle") and not (registry.get_asset(x).get("tags", []) as Array).has("animal") and not (registry.get_asset(x).get("tags", []) as Array).has("food") and not (registry.get_asset(x).get("tags", []) as Array).has("grocery") and not (registry.get_asset(x).get("tags", []) as Array).has("container") and x != "prp_cash_01")
	for i: int in range(ids.size()):
		var a: Dictionary = registry.get_asset(ids[i])
		var model: String = str(a.get("builder", {}).get("model", ""))
		var n: Node3D = PropBuilder.build(model)
		var x: float = (float(i % cols) - (cols - 1) / 2.0) * 0.75
		var z: float = float(i / cols) * 0.75 - 1.1
		n.position = Vector3(x, 0.0, z)
		holder.add_child(n)
		var lb: Label3D = Label3D.new()
		lb.text = "%s\n%s" % [ids[i], str(a.get("name", {}).get("vi", ""))]
		lb.font_size = 40
		lb.pixel_size = 0.0022
		lb.outline_size = 10
		lb.position = Vector3(x, 0.05, z - 0.3)
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.font_size = 32
		holder.add_child(lb)
	sun.rotation_degrees = Vector3(-55, 150, 0)
	ui_caption.text = "Đồ vật dựng sẵn (%d) — dùng trong Scene JSON qua props[]" % ids.size()
	_cam(Vector3(0, 2.1, -3.0), Vector3(0, 0.0, 0.0), 42.0)
	var img: Image = await _snap()
	img.save_png(report_dir.path_join("gallery_09_props.png"))
	log.append("gallery_09_props.png")
	NodeLifecycle.queue_tree(holder)
	await get_tree().process_frame
	await _gallery_imported(log)
	await _gallery_catalog(log, "vehicle", "gallery_07_vehicles.png", "Phương tiện", 5, 11.0)
	await _gallery_catalog(log, "animal", "gallery_08_animals.png", "Động vật", 6, 1.6)
	var ids15: Array[String] = []
	for m15: String in load("res://scripts/set/prop_builder4.gd").PROPS4:
		ids15.append("prp_%s_01" % m15)
	await _gallery_catalog(log, "", "gallery_09b_household_school.png", "Đồ dùng sinh hoạt / học tập / công việc (V0.15)", 6, 0.55, ids15)
	await _gallery_animals15(log)
	await _gallery_catalog(log, "food", "gallery_10_food.png", "Món ăn", 4, 0.55)
	await _gallery_catalog(log, "grocery", "gallery_13_grocery.png", "Hàng siêu thị", 5, 0.42)
	await _gallery_catalog(log, "container", "gallery_14_carts_bags.png", "Xe đẩy, giỏ, túi", 3, 1.2)


func _gallery_catalog(log: Array[String], tag: String, fn: String, title: String, cols: int, step: float, only: Array[String] = []) -> void:
	var holder: Node3D = Node3D.new()
	add_child(holder)
	var ids: Array[String] = only.duplicate()
	if ids.is_empty():
		for pid: String in registry.list_ids("prop"):
			if (registry.get_asset(pid).get("tags", []) as Array).has(tag):
				ids.append(pid)
	var rows: int = int(ceil(float(ids.size()) / float(cols)))
	for i: int in range(ids.size()):
		var a: Dictionary = registry.get_asset(ids[i])
		var n: Node3D = PropBuilder.build(str(a.get("builder", {}).get("model", "")))
		var x: float = (float(i % cols) - (cols - 1) / 2.0) * step
		var z: float = (float(i / cols) - (rows - 1) / 2.0) * step
		n.position = Vector3(x, 0.0, z)
		n.rotation.y = -0.6
		holder.add_child(n)
		var lb: Label3D = Label3D.new()
		lb.text = str(a.get("name", {}).get("vi", ids[i]))
		lb.font_size = 48
		lb.pixel_size = step * 0.0024
		lb.outline_size = 12
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.position = Vector3(x, 0.05, z - step * 0.42)
		holder.add_child(lb)
	ui_caption.text = "%s dựng sẵn (%d)" % [title, ids.size()]
	var span: float = maxf(cols, rows) * step
	_cam(Vector3(0, span * 0.75, -span * 0.95), Vector3(0, 0, 0.0), 45.0)
	var img: Image = await _snap()
	img.save_png(report_dir.path_join(fn))
	log.append(fn)
	NodeLifecycle.queue_tree(holder)
	await get_tree().process_frame


func _gallery_storyboard(log: Array[String]) -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	var fu: Node = FilmUI.new()
	add_child(fu)
	fu.setup(registry, baker, exprs, camera, {"sun": sun, "fill": fill_light, "rim": rim_light, "env": world_env, "ground": ground}, layer)
	fu.set("panel", fu.get("panel"))
	(fu.get("overlay_root") as Control).visible = true
	var cells: Array = []
	var cnt: int = 0
	var per: Dictionary = {}
	var first: Dictionary = {}   # V0.15: o dau tien cua tung phim (truoc day cat tu cuoi -> to 25 lan sang phim 7)
	for src: String in ["res://samples/scenes.example.json", "CONVERT", "res://samples/scenes.town_tour.json", "res://samples/scenes.on_the_move.json", "res://samples/scenes.shopping_day.json", "res://samples/scenes.rainy_day.json", "res://samples/scenes.big_match.json", "res://samples/scenes.busy_morning.json", "res://samples/scenes.weekend_trip.json", "res://samples/scenes.city_day.json", "res://samples/scenes.big_day_out.json"]:
		var ok: int = 0
		if src == "CONVERT":
			var tmp: String = OS.get_user_data_dir().path_join("v03_sample_scene.json")
			var fsrc: FileAccess = FileAccess.open("res://samples/v03_sample_scene.json", FileAccess.READ)
			var fdst: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
			fdst.store_string(fsrc.get_as_text())
			fdst.close()
			ok = 0 if fu.call("convert_file", tmp) != "" else 1
		else:
			ok = fu.call("load_file", src)
		if ok != 0:
			log.append("STORYBOARD_LOAD_FAIL " + src)
			continue
		var pl: Node3D = fu.get("player")
		var shots: Array = pl.tl.get("shots", [])
		var last_scene: String = ""
		for s: Dictionary in shots:
			var at: float = float(s["start"]) + (float(s["end"]) - float(s["start"])) * 0.55
			pl.evaluate(at)
			if str(s["scene_id"]) != last_scene:
				last_scene = str(s["scene_id"])
				await pl.prebake()
			await fu.call("prepare_frame", at)
			ui_caption.text = "%s · %s" % [s["shot_id"], ("V0.3 → V0.5" if src == "CONVERT" else ("phim mẫu 2" if src.contains("town_tour") else ("phim mẫu 3" if src.contains("on_the_move") else ("phim mẫu 4" if src.contains("shopping") else ("phim mẫu 5" if src.contains("rainy") else ("phim mẫu 6" if src.contains("big_match") else ("phim mẫu 7" if src.contains("busy") else ("phim mẫu 8" if src.contains("weekend") else "phim mẫu"))))))))]
			if not first.has(src):
				first[src] = cells.size()
			cells.append(await _snap())
			cnt += 1
			per[src] = int(per.get(src, 0)) + 1
	(fu.get("overlay_root") as Control).visible = false
	fu.call("set_active", false)
	var fn: String = "gallery_20_storyboard.png"
	_sheet(cells.slice(0, 8), 2, 960, 540).save_png(report_dir.path_join(fn))
	log.append(fn)
	if cells.size() > 8:
		_sheet(cells.slice(8, 16), 2, 960, 540).save_png(report_dir.path_join("gallery_21_storyboard_town_tour.png"))
		log.append("gallery_21_storyboard_town_tour.png")
	if cells.size() > 16:
		_sheet(cells.slice(16, 24), 2, 960, 540).save_png(report_dir.path_join("gallery_22_storyboard_on_the_move.png"))
		log.append("gallery_22_storyboard_on_the_move.png")
	if cells.size() > 24:
		_sheet(cells.slice(24, 32), 2, 960, 540).save_png(report_dir.path_join("gallery_23_storyboard_shopping_day.png"))
		log.append("gallery_23_storyboard_shopping_day.png")
	if cells.size() > 32:
		_sheet(cells.slice(32, 40), 2, 960, 540).save_png(report_dir.path_join("gallery_24_storyboard_rainy_day.png"))
		log.append("gallery_24_storyboard_rainy_day.png")
	log.append("STORYBOARD_SHOTS=%d" % mini(cnt, 8))
	log.append("STORYBOARD2_SHOTS=%d" % int(per.get("res://samples/scenes.town_tour.json", 0)))
	log.append("STORYBOARD3_SHOTS=%d" % int(per.get("res://samples/scenes.on_the_move.json", 0)))
	log.append("STORYBOARD4_SHOTS=%d" % int(per.get("res://samples/scenes.shopping_day.json", 0)))
	log.append("STORYBOARD5_SHOTS=%d" % int(per.get("res://samples/scenes.rainy_day.json", 0)))
	var n6: int = int(per.get("res://samples/scenes.big_match.json", 0))
	if n6 > 0:
		_sheet(cells.slice(int(first.get("res://samples/scenes.big_match.json", 0)), int(first.get("res://samples/scenes.big_match.json", 0)) + n6), 4, 640, 360).save_png(report_dir.path_join("gallery_25_storyboard_big_match.png"))
		log.append("gallery_25_storyboard_big_match.png")
	log.append("STORYBOARD6_SHOTS=%d" % n6)
	var n7: int = int(per.get("res://samples/scenes.busy_morning.json", 0))
	if n7 > 0:
		_sheet(cells.slice(int(first.get("res://samples/scenes.busy_morning.json", 0)), int(first.get("res://samples/scenes.busy_morning.json", 0)) + n7), 4, 640, 360).save_png(report_dir.path_join("gallery_28_storyboard_busy_morning.png"))
		log.append("gallery_28_storyboard_busy_morning.png")
	log.append("STORYBOARD7_SHOTS=%d" % n7)
	var n8: int = int(per.get("res://samples/scenes.weekend_trip.json", 0))
	if n8 > 0:
		_sheet(cells.slice(int(first.get("res://samples/scenes.weekend_trip.json", 0)), int(first.get("res://samples/scenes.weekend_trip.json", 0)) + n8), 4, 640, 360).save_png(report_dir.path_join("gallery_29_storyboard_weekend_trip.png"))
		log.append("gallery_29_storyboard_weekend_trip.png")
	log.append("STORYBOARD8_SHOTS=%d" % n8)
	var c9: String = "res://samples/scenes.city_day.json"
	var n9: int = int(per.get(c9, 0))
	if n9 > 0:
		_sheet(cells.slice(int(first.get(c9, 0)), int(first.get(c9, 0)) + n9), 4, 640, 360).save_png(report_dir.path_join("gallery_29b_storyboard_city_day.png"))
		log.append("gallery_29b_storyboard_city_day.png")
	log.append("STORYBOARD9_SHOTS=%d" % n9)
	var c10: String = "res://samples/scenes.big_day_out.json"
	var n10: int = int(per.get(c10, 0))
	if n10 > 0:
		_sheet(cells.slice(int(first.get(c10, 0)), int(first.get(c10, 0)) + n10), 4, 640, 360).save_png(report_dir.path_join("gallery_29c_storyboard_big_day_out.png"))
		log.append("gallery_29c_storyboard_big_day_out.png")
	log.append("STORYBOARD10_SHOTS=%d" % n10)
	await _gallery_sky(log)
	await _gallery_cine(log)
	await _gallery_audio(log)


## V0.12: 33 goc may, 26 hieu ung ke chuyen, 20 chuyen canh (giua hieu ung) tu cac file kiem thu trong tests/fixtures.
func _gallery_cine(log: Array[String]) -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	var fu: Node = FilmUI.new()
	add_child(fu)
	fu.setup(registry, baker, exprs, camera, {"sun": sun, "fill": fill_light, "rim": rim_light, "env": world_env, "ground": ground}, layer)
	(fu.get("overlay_root") as Control).visible = true
	for spec: Array in [["res://tests/fixtures/camera_catalog.json", "gallery_17_cameras.png", 0.7, "CAMERA_SHOTS"],
			["res://tests/fixtures/vfx_catalog.json", "gallery_18_vfx.png", 0.55, "VFX_SHOTS"],
			["res://tests/fixtures/transition_catalog.json", "gallery_19_transitions.png", -1.0, "TRANSITION_SHOTS"]]:
		if fu.call("load_file", str(spec[0])) != 0:
			log.append("CINE_LOAD_FAIL " + str(spec[0]))
			continue
		var pl: Node3D = fu.get("player")
		var shots: Array = pl.tl.get("shots", [])
		var cells: Array = []
		var last_scene: String = ""
		for i: int in range(shots.size()):
			var s: Dictionary = shots[i]
			var at: float = float(s["start"]) + (float(s["end"]) - float(s["start"])) * float(spec[2])
			var cap: String = ""
			var sh: Dictionary = pl.shot_index.get(s["shot_id"], {})
			if float(spec[2]) < 0.0:
				var info: Dictionary = pl.trn_info(i)
				cap = str(s.get("transition_in", {}).get("id", "trn_cut"))
				at = float(s["start"]) + 0.3
				if not info.is_empty():
					if float(info["after"]) > 0.01:
						at = float(s["start"]) + float(info["after"]) * (0.3 if str(info["kind"]) in ["day_night", "timelapse"] else 0.45)
					elif float(info["before"]) > 0.01:
						at = float(s["start"]) - float(info["before"]) * 0.35
			elif str(spec[3]) == "CAMERA_SHOTS":
				cap = str(sh.get("camera", {}).get("preset", ""))
			else:
				for ev: Dictionary in sh.get("events", []):
					if str(ev["type"]) == "vfx":
						cap = str(ev["vfx"])
			pl.evaluate(at)
			if str(pl.tl["shots"][pl.shot_at(at)]["scene_id"]) != last_scene:
				last_scene = str(pl.tl["shots"][pl.shot_at(at)]["scene_id"])
				await pl.prebake()
			await fu.call("prepare_frame", at)
			ui_caption.text = cap
			cells.append(await _snap())
		_sheet(cells, 6, 480, 270).save_png(report_dir.path_join(str(spec[1])))
		log.append(str(spec[1]))
		log.append("%s=%d" % [spec[3], cells.size()])
	ui_caption.text = ""
	(fu.get("overlay_root") as Control).visible = false
	fu.call("set_active", false)
	fu.queue_free()
	layer.queue_free()


## V0.13: song am cua ca thu vien (85 am thanh tu tong hop) + cac track cua phim mau 7 (nhac ha khi co thoai, tieng dong dung luc).
func _wave_img(smp: PackedFloat32Array, w: int, h: int, col: Color) -> Image:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.07, 0.07, 0.12))
	var n: int = smp.size()
	if n <= 0:
		return img
	var mid: int = h / 2
	img.fill_rect(Rect2i(0, mid, w, 1), Color(1, 1, 1, 0.15))
	for x: int in range(w):
		var a: int = int(float(x) / float(w) * float(n))
		var b: int = int(float(x + 1) / float(w) * float(n))
		var mx: float = 0.0
		var st: int = maxi(1, (b - a) / 64)
		for k: int in range(a, mini(b, n), st):
			mx = maxf(mx, absf(smp[k]))
		var hh: int = int(clampf(mx, 0.0, 1.0) * float(mid - 1))
		img.fill_rect(Rect2i(x, mid - hh, 1, hh * 2 + 1), col)
	return img


func _gallery_audio(log: Array[String]) -> void:
	var WavIO2: GDScript = load("res://scripts/audio/wav_io.gd")
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color("#16152a")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var ids: Array = []
	for ty: String in ["ambient", "sfx", "bgm"]:
		ids.append_array(registry.list_ids(ty))
	var colors: Dictionary = {"ambient": Color("#5fb3ff"), "sfx": Color("#ffcf5a"), "bgm": Color("#ff7ab6")}
	var pages: Array = []
	var per: int = 36
	var probe: Image = await _snap()
	var ss: Vector2i = Vector2i(probe.get_width(), probe.get_height())
	var vs: Vector2 = get_viewport().get_visible_rect().size
	bg.size = vs
	var cw: int = int((vs.x - 16.0 - 30.0) / 6.0)
	var chh: int = int((vs.y - 16.0 - 20.0) / 6.0) - 20
	for p0: int in range(0, ids.size(), per):
		var grid: GridContainer = GridContainer.new()
		grid.columns = 6
		grid.position = Vector2(8, 8)
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 4)
		layer.add_child(grid)
		for i: int in range(p0, mini(ids.size(), p0 + per)):
			var id: String = ids[i]
			var a: Dictionary = registry.get_asset(id)
			var box: VBoxContainer = VBoxContainer.new()
			box.add_theme_constant_override("separation", 0)
			var lb: Label = Label.new()
			lb.text = "%s · %.1fs%s" % [id, float(a.get("duration", 0.0)), " (lặp)" if bool(a.get("loop", false)) else ""]
			lb.add_theme_font_size_override("font_size", 12)
			lb.add_theme_color_override("font_color", colors.get(str(a["type"]), Color.WHITE))
			box.add_child(lb)
			var d: Dictionary = WavIO2.decode_wav(FileAccess.get_file_as_bytes(str(a.get("path", ""))))
			var tr: TextureRect = TextureRect.new()
			if bool(d.get("ok", false)):
				tr.texture = ImageTexture.create_from_image(_wave_img(d["samples"], cw, chh, colors.get(str(a["type"]), Color.WHITE)))
			box.add_child(tr)
			grid.add_child(box)
		pages.append(await _snap())
		grid.queue_free()
	var sheet: Image = Image.create(ss.x, ss.y * pages.size(), false, Image.FORMAT_RGBA8)
	for pi: int in range(pages.size()):
		var im: Image = pages[pi]
		im.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(im, Rect2i(0, 0, ss.x, ss.y), Vector2i(0, pi * ss.y))
	sheet.save_png(report_dir.path_join("gallery_26_audio_library.png"))
	log.append("gallery_26_audio_library.png")
	log.append("AUDIO_ASSETS=%d" % ids.size())
	# --- cac track cua phim mau 7
	var l2: CanvasLayer = CanvasLayer.new()
	add_child(l2)
	var fu: Node = FilmUI.new()
	add_child(fu)
	fu.setup(registry, baker, exprs, camera, {"sun": sun, "fill": fill_light, "rim": rim_light, "env": world_env, "ground": ground}, l2)
	(fu.get("overlay_root") as Control).visible = false
	if fu.call("load_file", "res://samples/scenes.busy_morning.json") == 0:
		var pl: Node3D = fu.get("player")
		pl.visible = false
		var ad: Node = fu.get("director")
		var r: Dictionary = ad.render(11025)
		var tot: float = pl.total()
		var lanes: Array = [["NHẠC NỀN (tự hạ khi có thoại; vùng sọc = có thoại)", r["music"], Color("#ff7ab6")], ["ÂM NỀN (bối cảnh + thời tiết)", r["ambient"], Color("#5fb3ff")],
			["HIỆU ỨNG + TIẾNG ĐỘNG (bước chân, bíp, còi, gà gáy…)", r["sfx"], Color("#ffcf5a")], ["BẢN TRỘN (chặn đỉnh -1 dBFS)", r["mix_l"], Color("#9be3b0")]]
		var vb: VBoxContainer = VBoxContainer.new()
		vb.position = Vector2(12, 10)
		layer.add_child(vb)
		var title: Label = Label.new()
		title.text = "PHIM MẪU 7 · %s · %.1f s · đỉnh %.1f dBFS\n%s" % [str(pl.scenes["project"]["title"]), tot, float(r["peak_db"]), ad.summary()]
		title.add_theme_font_size_override("font_size", 15)
		vb.add_child(title)
		var lw: int = int(vs.x) - 24
		var lh: int = int((vs.y - 150.0) / 4.0) - 22
		for ln: Array in lanes:
			var lb2: Label = Label.new()
			lb2.text = str(ln[0])
			lb2.add_theme_font_size_override("font_size", 13)
			lb2.add_theme_color_override("font_color", ln[2])
			vb.add_child(lb2)
			var img: Image = _wave_img(ln[1], lw, lh, ln[2])
			for l: Dictionary in pl.tl["lines"]:
				var x0: int = int(float(l["start"]) / tot * float(lw))
				var x1: int = int(float(l["end"]) / tot * float(lw))
				for x: int in range(x0, mini(lw, x1)):
					for y: int in range(0, lh, 6):
						img.set_pixel(x, y, Color(1, 1, 1, 0.3))
			for so: Dictionary in pl.tl["shots"]:
				img.fill_rect(Rect2i(clampi(int(float(so["start"]) / tot * float(lw)), 0, lw - 1), 0, 1, lh), Color(1, 1, 1, 0.35))
			var tr2: TextureRect = TextureRect.new()
			tr2.texture = ImageTexture.create_from_image(img)
			vb.add_child(tr2)
		var img2: Image = await _snap()
		img2.save_png(report_dir.path_join("gallery_27_audio_mix.png"))
		log.append("gallery_27_audio_mix.png")
		log.append("AUDIO_CLIPS=%d" % (ad.clips as Array).size())
		vb.queue_free()
		fu.call("set_active", false)
	fu.queue_free()
	l2.queue_free()
	layer.queue_free()


## V0.15: 26 loai dong vat x 3 tu the hanh vi (di / an / ngu; chim: mo / bay / ngu; ca: boi / giat minh; con trung: bay / dau).
func _gallery_animals15(log: Array[String]) -> void:
	ground.visible = true
	var SP: GDScript = load("res://scripts/scene/scene_player.gd")
	var PB4G: GDScript = load("res://scripts/set/prop_builder4.gd")
	var poser: Node3D = SP.new()
	add_child(poser)
	var cells: Array = []
	var ids: Array[String] = []
	for pid: String in registry.list_ids("prop"):
		if str(registry.get_asset(pid).get("motion", {}).get("kind", "")) == "animal":
			ids.append(pid)
	sun.rotation_degrees = Vector3(-50, 150, 0)
	for pid2: String in ids:
		var a: Dictionary = registry.get_asset(pid2)
		var model: String = str(a.get("builder", {}).get("model", ""))
		var cls: String = str(a.get("motion", {}).get("class", PB4G.CLASS_OF.get(model, "quadruped")))
		var sz: Array = a.get("size_m", [0.3, 0.3, 0.3])
		var big: float = maxf(maxf(float(sz[0]), float(sz[1])), float(sz[2]))
		var frames: Array = []
		match cls:
			"quadruped": frames = [["đi", {"moving": true}], ["ăn", {"beh": {"name": "eat", "age": 1.0}}], ["ngủ", {"beh": {"name": "sleep", "age": 1.0}}]]
			"bird": frames = [["mổ ăn", {"beh": {"name": "eat", "age": 0.1}}], ["bay", {"flying": true}], ["ngủ", {"beh": {"name": "sleep", "age": 1.0}}]]
			"fish": frames = [["bơi", {}], ["ăn", {"beh": {"name": "eat", "age": 1.0}}], ["giật mình", {"beh": {"name": "startle", "age": 0.2}}]]
			_: frames = [["bay", {"flying": true}], ["đậu nghỉ", {"beh": {"name": "rest", "age": 1.0}}], ["giật mình", {"flying": true, "beh": {"name": "startle", "age": 0.2}}]]
		for fr: Array in frames:
			var n: Node3D = PropBuilder.build(model)
			add_child(n)
			var info: Dictionary = (fr[1] as Dictionary).duplicate()
			info["cls"] = cls
			info["seed"] = 0.3
			var lift: float = 0.0
			if bool(info.get("flying", false)) and cls == "bird":
				lift = big * 0.6
			if cls == "fish":
				lift = big * 0.6
			n.position = Vector3(0, lift, 0)
			n.rotation = Vector3(0, -2.3, 0)
			poser.call("_pose_animal", n, model, 0.37, info)
			var d: float = big * 2.4 + 0.12
			var up: float = d * (0.85 if cls == "insect" else 0.25)
			_cam(Vector3(d * 0.55, big * 0.55 + lift + up, -d * 0.85), Vector3(0, big * 0.35 + lift, 0), 40.0)
			ui_caption.text = "%s · %s" % [str(a.get("name", {}).get("vi", pid2)), fr[0]]
			cells.append(await _snap())
			n.queue_free()
	ui_caption.text = ""
	poser.queue_free()
	_sheet(cells, 6, 320, 180).save_png(report_dir.path_join("gallery_08b_animal_behaviors.png"))
	log.append("gallery_08b_animal_behaviors.png")
	log.append("ANIMALS=%d" % ids.size())


# ================================================================ V0.18 tai nguyen GLB / Blender
static func user_packs_dir() -> String:
	var r: String = FilmUI.root_dir()
	return (r.path_join("user_assets") if r != "" else OS.get_user_data_dir().path_join("user_assets")).path_join("packs")


func _asset_cli(mode: String) -> int:
	DirAccess.make_dir_recursive_absolute(report_dir)
	var AP: GDScript = load("res://scripts/assets/asset_pack.gd")
	var BB: GDScript = load("res://scripts/assets/blender_bridge.gd")
	var bb: RefCounted = BB.new(FilmUI.root_dir())
	var log: PackedStringArray = ["BLOCKSTORY V1.0 ASSETS", "BLENDER=%s" % (("%s (%s)" % [bb.get("exe"), bb.get("version")]) if bb.call("available") else "NOT FOUND")]
	var code: int = 0
	if mode == "asset_check":
		var ap: RefCounted = AP.new()
		ap.call("check", asset_src, registry.assets.keys(), bb.call("available"))
		log.append(str(ap.call("report_text")))
		code = 0 if (ap.call("errors") as Array).is_empty() else 3
	elif mode == "asset_install":
		var ap2: RefCounted = AP.new()
		var dest: String = asset_dest if asset_dest != "" else user_packs_dir()
		var res: Dictionary = ap2.call("install", asset_src, dest, registry, bb)
		log.append(str(res.get("report", "")))
		log.append("ASSET_INSTALL=%s" % ("PASS" if bool(res.get("ok", false)) else "FAIL"))
		code = 0 if bool(res.get("ok", false)) else 3
	var f: FileAccess = FileAccess.open(report_dir.path_join("ASSETS_%s.txt" % mode.to_upper()), FileAccess.WRITE)
	f.store_string("\n".join(log) + "\n")
	f.close()
	print("\n".join(log))
	return code


## Anh nghiem thu tai nguyen nhap: nhan vat GLB (dung / di / vay tay / cam do) + do vat GLB (+ hoat anh o 2 thoi diem)
func _gallery_imported(log: Array[String]) -> void:
	var GR: GDScript = load("res://scripts/assets/glb_runtime.gd")
	var chrs: Array[String] = []
	var props: Array[String] = []
	for id: String in registry.list_ids("character"):
		if GR.is_glb(registry.get_asset(id)):
			chrs.append(id)
	for id2: String in registry.list_ids("prop"):
		if GR.is_glb(registry.get_asset(id2)):
			props.append(id2)
	log.append("IMPORTED_ASSETS=%d" % (chrs.size() + props.size()))
	if chrs.is_empty() and props.is_empty():
		return
	ground.visible = true
	sun.rotation_degrees = Vector3(-50, 150, 0)
	var cells: Array = []
	var poses: Array = [["đứng", {}], ["đi", {"leg_l_swing": 0.5, "leg_r_swing": -0.5, "arm_l_swing": -0.45, "arm_r_swing": 0.45, "knee_r": 0.4}],
		["vẫy tay", {"arm_r_out": 2.6, "elbow_r": 0.4}], ["ngồi", {"hips_y": -0.27, "leg_l_swing": 1.55, "leg_r_swing": 1.55, "knee_l": 1.55, "knee_r": 1.55}]]
	for cid: String in chrs:
		var res: Dictionary = registry.resolve_appearance(cid, {})
		for pz: Array in poses:
			var c: Node3D = Character.new()
			add_child(c)
			c.setup(registry.get_asset(cid), res["appearance"], exprs, baker)
			c.apply_pose(pz[1])
			c.set_expression("exp_happy" if pz[0] == "vẫy tay" else "exp_neutral", 1.0, 0.0)
			c.rotation.y = -2.6
			_cam(Vector3(1.6, 1.35, -2.7), Vector3(0, 0.95, 0), 40.0)
			ui_caption.text = "%s · %s · GLB %d phần" % [str(registry.get_asset(cid).get("name", {}).get("vi", cid)), pz[0], int(c.get_meta("glb_skin", {}).get("parts", 0))]
			cells.append(await _snap())
			c.queue_free()
	for pid: String in props:
		var a: Dictionary = registry.get_asset(pid)
		var times: Array = [0.0, 0.5] if a.get("builder", {}).has("anim") else [0.0]
		for tt: float in times:
			var n: Node3D = GR.make_prop(a)
			add_child(n)
			GR.seek_anim(n, tt)
			n.rotation.y = -0.5
			var h: float = float(a.get("builder", {}).get("height_m", 1.0))
			_cam(Vector3(h * 0.9, h * 0.75, -h * 1.5), Vector3(0, h * 0.45, 0), 40.0)
			ui_caption.text = "%s · %s%s" % [str(a.get("name", {}).get("vi", pid)), pid, (" · t=%.1f s" % tt) if times.size() > 1 else ""]
			cells.append(await _snap())
			n.queue_free()
	ui_caption.text = ""
	_sheet(cells, 4, 480, 270).save_png(report_dir.path_join("gallery_29d_imported_assets.png"))
	log.append("gallery_29d_imported_assets.png")

