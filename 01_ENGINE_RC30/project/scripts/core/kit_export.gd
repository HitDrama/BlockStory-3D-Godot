extends RefCounted
## V1.0: xuat "Chatbot Kit" tu registry THUC (gom goi nguoi dung da cai): asset_inventory.json, supported_features.json,
## scenes.schema.json, registry.schema.json, asset_pack.schema.json (addon), SCENE_JSON_SPEC.md, ASSET_PACK_V1.md, README.txt.
## Inventory: moi tai nguyen co id, mo ta, tham so, hanh dong tuong thich, diem tuong tac.

const EVENT_TYPES: Array[String] = ["action", "expression", "look_at", "sit", "move", "prop_attach", "prop_detach", "prop_throw", "prop_use", "prop_move", "animal", "sfx", "overlay",
	"camera_cut", "light_change", "bgm_change", "ambient_change"]
const SKIP_KEYS: Array[String] = ["id", "type", "name", "ai_hint", "license", "version", "status", "_pack", "_dir", "path", "derived",
	"obstacles", "bounds", "spots", "prop_slots", "camera_points", "paths", "builder", "appearance_slots", "tags", "interactions", "grip_points", "place_points"]
const SCHEMAS: Array[String] = ["scenes.schema.json", "registry.schema.json", "asset_pack.schema.json", "SCENE_JSON_SPEC.md", "ASSET_PACK_V1.md"]


static func _params(a: Dictionary) -> Dictionary:
	var p: Dictionary = {}
	for k: String in a.keys():
		if not SKIP_KEYS.has(k):
			p[k] = a[k]
	return p


static func _spot_actions(actions: Array) -> Dictionary:
	## spot kind -> action can dung spot do (requires.spot_kind)
	var m: Dictionary = {}
	for ac: Dictionary in actions:
		for sk: Variant in ac.get("requires", {}).get("spot_kind", []):
			if not m.has(str(sk)):
				m[str(sk)] = []
			(m[str(sk)] as Array).append(ac["id"])
	return m


static func entry(reg: RefCounted, a: Dictionary, actions: Array, spot_act: Dictionary) -> Dictionary:
	var t: String = str(a["type"])
	var e: Dictionary = {"id": a["id"], "type": t, "name": a.get("name", {}), "description": str(a.get("ai_hint", "")), "tags": a.get("tags", []),
		"status": str(a.get("status", "")), "source": "user_pack" if str(a.get("_pack", "")).begins_with("usr_") else "core", "params": _params(a),
		"compatible_actions": [], "interaction_points": []}
	e["pack_id"] = str(a.get("_pack", ""))
	e["license"] = a.get("license", {})
	e["version"] = str(a.get("version", ""))
	var free_acts: Array = actions.filter(func(x: Dictionary) -> bool: return (x.get("requires", {}) as Dictionary).is_empty()).map(func(x: Dictionary) -> String: return str(x["id"]))
	match t:
		"character":
			var slots: Dictionary = {}
			for k: String in (a.get("appearance_slots", {}) as Dictionary).keys():
				var sl: Dictionary = a["appearance_slots"][k]
				slots[k] = {"kind": sl.get("kind", ""), "default": sl.get("default", ""), "options": sl.get("options", sl.get("palette", []))}
				if sl.has("min"):
					slots[k]["min"] = sl["min"]
				if sl.has("max"):
					slots[k]["max"] = sl["max"]
			e["params"]["appearance_slots"] = slots
			e["params"]["glb"] = str(a.get("builder", {}).get("kind", "")) == "glb"
			e["compatible_actions"] = actions.map(func(x: Dictionary) -> String: return str(x["id"]))
			e["interaction_points"] = [{"id": "GripL", "kind": "hand", "use": "prop_attach hand=left"}, {"id": "GripR", "kind": "hand", "use": "prop_attach hand=right"},
				{"id": "Head", "kind": "look", "use": "look_at / camera target"}, {"id": "Hips", "kind": "sit", "use": "sit on spot kind=sit"}]
		"prop":
			var acts: Array = []
			for it: Variant in a.get("interactions", []):
				if it is Dictionary and (it as Dictionary).has("action"):
					acts.append(str(it["action"]))
			var mk: String = str(a.get("motion", {}).get("kind", ""))
			var sz: Array = a.get("size_m", [])
			var small: bool = sz.size() == 3 and maxf(float(sz[0]), maxf(float(sz[1]), float(sz[2]))) <= 0.8
			var ev: Array = ["event:prop_move"]
			if mk == "animal":
				ev = ["event:animal", "event:prop_move"]
				e["params"]["behaviors"] = a.get("behaviors", a.get("motion", {}).get("behaviors", []))
			elif small or a.get("grip_points") is Array:
				ev.append("event:prop_attach")
			e["compatible_actions"] = acts + ev
			for gp: Variant in (a.get("grip_points") if a.get("grip_points") is Array else []):
				e["interaction_points"].append({"id": str(gp.get("id", "grip")), "kind": "grip", "hand": gp.get("hand", "any"), "position": gp.get("position", [])})
			for pp: Variant in (a.get("place_points") if a.get("place_points") is Array else []):
				e["interaction_points"].append({"id": str((pp as Dictionary).get("id", "place")), "kind": "place", "position": (pp as Dictionary).get("position", [])})
			if str(a.get("builder", {}).get("kind", "")) == "glb":
				e["params"]["glb"] = {"height_m": a["builder"].get("height_m", 0), "anim": a["builder"].get("anim", "")}
		"environment":
			var kinds: Dictionary = {}
			for sp: Dictionary in a.get("spots", []):
				var ip: Dictionary = {"id": sp["id"], "kind": "spot:" + str(sp.get("kind", "stand")), "capacity": sp.get("capacity", 1), "facing_deg": sp.get("facing_deg", 0),
					"position": sp.get("position", [])}
				if sp.has("sit_height"):
					ip["sit_height"] = sp["sit_height"]
				ip["actions"] = spot_act.get(str(sp.get("kind", "stand")), [])
				e["interaction_points"].append(ip)
				kinds[str(sp.get("kind", "stand"))] = true
			for sl: Dictionary in a.get("prop_slots", []):
				e["interaction_points"].append({"id": sl["id"], "kind": "slot", "tags": sl.get("tags", []), "position": sl.get("position", [])})
			for cp: Dictionary in a.get("camera_points", []):
				e["interaction_points"].append({"id": cp["id"], "kind": "camera_point", "shot": cp.get("shot", "")})
			for pa: Dictionary in a.get("paths", []):
				e["interaction_points"].append({"id": pa["id"], "kind": "path", "from": pa.get("from", ""), "to": pa.get("to", "")})
			var ca: Array = free_acts.duplicate()
			for k2: String in kinds.keys():
				for x: Variant in spot_act.get(k2, []):
					if not ca.has(x):
						ca.append(x)
			e["compatible_actions"] = ca
			e["params"]["interior"] = bool(a.get("interior", false))
		"action":
			var rq: Dictionary = a.get("requires", {})
			e["compatible_actions"] = []
			e["params"]["targets"] = "character"
			e["params"]["requires"] = rq
		"expression":
			e["params"]["targets"] = "character"
		"camera":
			e["params"]["usage"] = "shots[].camera.preset"
		"transition":
			e["params"]["usage"] = "scenes[].transition_in / shots[].transition_in"
	return e


static func supported(reg: RefCounted, engine_version: String) -> Dictionary:
	var by: Dictionary = {}
	for t: String in ["character", "environment", "prop", "action", "expression", "camera", "transition", "lighting", "weather", "vfx", "overlay", "bgm", "ambient", "sfx", "voice"]:
		by[t] = reg.list_ids(t)
	var ff: String = load("res://scripts/render/render_job.gd").find_ffmpeg("")
	return {"format": "blockstory.supported_features/1", "engine": engine_version, "generated": Time.get_datetime_string_from_system(),
		"scene_schema": "blockstory.scenes/1", "addon_schema": "blockstory.asset_pack/1", "event_types": EVENT_TYPES,
		"time_of_day": ["morning", "noon", "afternoon", "evening", "night"], "ids": by,
		"counts": by.keys().reduce(func(acc: Dictionary, k: String) -> Dictionary: acc[k] = (by[k] as Array).size(); return acc, {}),
		"features": {
			"series_rc25": {"status": "implemented_linux_runtime_tested", "note": "Studio tab Tập phim: a series folder <root>/projects/series/<slug>/ with series.json and episodes/tap_NNN_*.json. Write each episode as its own Scene JSON with the same cast ids so characters stay consistent. Pro batch-renders every unrendered episode; audio next to an episode (same name .mp3/.wav + .srt) is used automatically."},
			"cast_sets_rc25": {"status": "implemented_linux_runtime_tested", "note": "Pro users create named character sets; their characters have ids chr_u_<set>_<name> and appear in DANH_MUC_TAI_NGUYEN.md after export. Use them like built-in characters."},
			"lazy_preview_rc30": {"status": "implemented_linux_runtime_tested", "note": "Studio does not build the 3D preview when a Scene JSON is loaded or when speed/target WPM/aspect/acting change: only the timeline is recomputed. The 3D scene is built when the user presses Play or 'Dựng xem trước', and the render process builds its own scenes when production runs. Voice tempo WAV decoding moved to the background thread."},
			"horror_town_rc29": {"status": "implemented_linux_runtime_tested", "note": "Horror 'In This Town' kit: 20 characters chr_hz_* (narrator family, townsfolk, entities), appearance face_style blank/mask/hollow/grin/glow/stone, shirt_style long_coat/cloak/tunic/nightgown, accessories hood/blindfold/red_string/shawl/lantern_belt/tophat_black, body_type lanky, height_scale up to 1.6; medieval town env_old_town_01 (clock tower, timber houses lit at night, chapel, graveyard, walls, gate, forest); synthesized horror audio (drone, bell toll, heartbeat, creak, whisper, stinger, music box, clock, wail, 2 bgm); props lantern/candle with real light, hand mirror, old doll, white mask, crayon drawing; night fog now darkens with the night."},
			"voice_tempo_rc28": {"status": "implemented_linux_runtime_tested", "note": "Studio speed slider 0.70x-1.60x (step 0.01) + target words per minute: real voices (uploaded MP3/WAV+SRT or TTS) are time-stretched with FFmpeg atempo keeping pitch, no regeneration; the film is re-timed from the new lengths. project.target_wpm (0 = off) is stored and re-applied when a voice is loaded. project.scene_speed (written when 'speed up scene pacing' is on) divides line gaps, hold_after, pauses, min_duration, shot_time anchors and director.cut_every."},
			"capcut_package_rc26_1": {"status": "implemented_linux_runtime_tested", "note": "CapCut export always writes a drag-and-drop package (numbered silent scene clips, audio stems, SRT, Vietnamese steps) that works with every CapCut version; the native draft (learned template) is added to CapCut's project list, writes integer JSON numbers and a cover; encrypted CapCut projects are detected."},
			"city_rc26": {"status": "implemented_linux_runtime_tested", "note": "env_city_01 BLOCKVILLE: prebuilt Roblox city. Doors (capacity 3): police_door bank_door burger_door pizza_door toy_door news_door cinema_door fire_station_door mart_door hospital_door; stand: bus_stop hotdog_stand gas_pump_1 gas_pump_2 sidewalk_north sidewalk_south crosswalk_north crosswalk_south street_middle intersection side_street_north park_fountain park_entrance park_lawn playground basketball_court gas_station hospital_front; sit: park_bench_1..3 picnic_table. Reuse it for many scenes with different spots. background.traffic (cars on the 4-lane boulevard) and background.pedestrians work. Night lights the tower windows. Camera points: city_aerial skyline_low boulevard_east boulevard_west intersection_high park_view."},
			"vertical_director_rc26": {"status": "implemented_linux_runtime_tested", "note": "project.aspect 9:16: cam_two_shot becomes a medium single of the target, over-shoulder a medium close-up (partner kept for the 180-degree rule), wide/group lenses widen x1.3, fixed camera points widen x1.3, director.pace defaults to fast; the partner never covers the lens in a single."},
			"short_clip_rc26": {"status": "implemented_linux_runtime_tested", "note": "Studio export option: render only scenes a..b of a long film (e.g. to cut a 9:16 Short); the length limit is checked on the exported part."},
			"text_styles_rc25": {"status": "implemented_linux_runtime_tested", "note": "project.text_style: mac_dinh | roblox_vang | neon_hong | toi_gian | truyen_tranh | kinh_di | the_thao | pastel (Pro; Free renders mac_dinh)."},
			"editions_rc24": {"status": "implemented_linux_runtime_tested", "note": "FREE: 720p 30 FPS, watermark Blockstory3D Tool, landscape < 5 min (2/day), vertical 9:16 <= 30 s (3/day), voice = imported MP3/WAV + SRT only, no CapCut export. PRO (offline signed key bound to the machine code): 1080p 60 FPS, landscape unlimited, vertical <= 3 min, no watermark, TTS Studio VIP voice API, CapCut export."},
			"vertical_rc24": {"status": "implemented_linux_runtime_tested", "note": "project.aspect 9:16 renders 720x1280 (Free) or 1080x1920 (Pro); same vertical field of view, single-character framing works best; captions move up to 68% height."},
			"wardrobe_rc23": {"status": "implemented_linux_runtime_tested", "note": "every character accepts: hair_style side_part curly afro mohawk bob twin_tails pigtails braids anime_long messy slick_back buzz hime wavy anime_spiky emo long_ponytail space_buns; shirt_style suit dress overalls vest tank_top lab_coat jersey puffer sailor leather_jacket sweater cardigan kimono police doctor chef; skirt none|short|long|pleated; accessories headphones crown hair_bow cat_ears bunny_ears goggles beret cowboy_hat chef_hat police_cap sunglasses earrings necklace watch flower_clip halo horns headband bandana face_mask wings star_clip gold_chain headset_mic; accent colour; hair_color2; facial_hair beard goatee stubble; body_type tall chubby. 22 ready-made characters (pack cast_rc23, tag rc23): chr_lily chr_jade chr_nova chr_ruby chr_coco chr_sky chr_kai chr_zane chr_omar chr_ben chr_rex chr_tony chr_dr_lee chr_chef_gus chr_grandpa_joe chr_grandma_rose chr_mia chr_tim chr_ava chr_sam_angel chr_cole chr_ivy."},
			"room_dressing_rc23": {"status": "implemented_linux_runtime_tested", "note": "all interiors get automatic dressing themed by environment (school/home/shop/food/medical/office/sport/party): wainscot, crown trim, posters, framed pictures, clocks, wall shelves with books, curtains, rug, corner plant/lamp/bin/boxes (corner props are obstacles). layout.dressing false disables."},
			"auto_acting_rc22_1": {"status": "implemented_linux_runtime_tested", "note": "director.auto_acting (default true): during narrator lines the shot's camera target (and director.hero) performs gestures chosen from the words (question -> shrug, sad -> disappointed/head shake, surprise -> hand on forehead, thinking -> chin, intro -> present, happy -> clap) plus a matching expression; listeners nod near the end of dialogue lines. Authored action/move events of the same actor always win. Studio has a checkbox and a voice speed slider (project.voice_speed)."},
			"fast_pace_rc22": {"status": "implemented_linux_runtime_tested", "note": "director {pace: fast, cut_every: 1.9, hero: cast_id}: automatic camera cuts inside every shot on line/word boundaries (speaker close-ups, reaction of the listener, low angle, over-shoulder only in two-person dialogue), shallow depth of field, tight 0.06 s gaps between lines. shot.pace normal|fast overrides; shot.hold true or authored camera_cut events disable auto cuts. Write narration as speaker narrator in first person; 25-35 words per 10 s."},
			"punch_captions_rc22": {"status": "implemented_linux_runtime_tested", "note": "project.caption_style punch + caption_words 1-4: big white outlined captions, a few words at a time, pop animation; burned in by default. project.voice_speed 0.7-1.6 = default TTS speed (fast narration 1.15-1.3)."},
			"voices_rc22": {"status": "planned_assets", "note": "extra voice slots voc_boy_02, voc_girl_02, voc_woman_01, voc_man_01, voc_hero_fast_01; user maps each to a TTS Studio voice."},
			"action_layers_rc19": {"status": "implemented_linux_runtime_tested", "note": "action event keys layer (upper|arm_l|arm_r|head|torso|legs|additive), blend_in, blend_out, weight: several actions at once, e.g. walk + wave (arm_r) + look around (head). A right-hand clip on arm_l is mirrored. Events without layer behave as before."},
			"retarget_clips_rc19": {"status": "implemented_linux_runtime_tested", "note": "Studio button / --import-clips=<glb|folder>: humanoid glTF animations (UE, Mixamo, Godot humanoid, Rigify-style names) become actions act_<prefix>_<name> in a user pack. Root motion dropped; no finger channels."},
			"motion_bake_rc18x": {"status": "implemented_linux_runtime_tested", "note": "Whole-shot deterministic arm solve: collision-aware optimiser (torso, head, nearby table parts), min-jerk re-timing, projected smoothing. Preview seek equals render. Not mocap, not finger simulation; residual penetration reported by motion_bench."},
			"foot_lock_rc18x": {"status": "implemented_linux_runtime_tested", "note": "act_walk/act_walk_slow/act_walk_fast: stance foot locked at touch-down on curved routes, 3-DOF hip; first steps and corners still show residual slip and knee speed peaks."},
			"motion_bench_rc18x": {"status": "implemented", "note": "--motion-bench=<scenes.json> measures every frame: arm-body, hand-table, body-furniture, held-prop gap, joint speed/acceleration, foot slip, seek vs render."},
			"voice_tts_studio_vip": {"status": "supported", "api": "http://127.0.0.1:7880 /api/health /api/voices /api/tts /api/job/<id>[/audio|/srt]"},
			"voice_folder_drop": {"status": "supported", "files": "<line_id>.wav | <line_id>.mp3"},
			"voice_long_file_srt": {"status": "supported", "note": "RC04 Studio: exact normalized text, ordered cues; one dialogue line may span several cues. Legacy CLI alignment unchanged."},
			"mp3_decode": {"status": "supported" if ff != "" else "needs_ffmpeg"},
			"render_mp4": {"status": "supported" if ff != "" else "needs_ffmpeg", "quality": ["fast", "cinematic", "ultra"], "encoders": ["h264_nvenc", "h264_qsv", "h264_amf", "libx264", "h264_mf", "libopenh264", "mpeg4"]},
			"postprod_pack": {"status": "supported", "files": ["final.mp4", "scenes/*.mp4", "stems/*.wav", "subtitles.srt", "timeline.json"]},
			"capcut_draft": {"status": "experimental", "note": "can du an khuon BLOCKSTORY_KHUON trong CapCut 9.x; chua nghiem thu trong CapCut"},
			"glb_import": {"status": "supported", "types": ["character (rig blockstory_parts)", "prop (+anim)", "prop generator"]},
			"addon_zip_rc04": {"status": "implemented_not_runtime_tested", "types": ["character", "prop"], "note": "append new IDs only; ZIP or unpacked folder; no scripts"},
			"blender_background": {"status": "supported_if_installed", "convert": ["fbx", "obj", "dae", "blend"]},
			"prop_throw_rc10": {"status": "implemented_not_runtime_tested", "note": "Basketball held in right hand; target actor, prop_id, to=landing spot, duration 0.4-1.5s; release after 0.45s. No mid-air catch or collision response."},
			"living_world_rc11": {"status": "implemented_not_runtime_tested", "note": "background: birds 0-20, pedestrians 0-12 with stricter route validation including indoors, traffic 0-8 limited by safe lanes, waterbirds 0-6 and water_ripples boolean on registered water areas. Deterministic seeded motion; no dynamic crowd collision or traffic signals response."},
			"cinematic_lighting_rc12": {"status": "implemented_not_runtime_tested", "note": "Six opt-in lgt_rc12_* lighting profiles; key/fill/rim, grading, bounded SSAO and rain fog/exposure. Existing camera depth_of_field remains explicit; no GI or volumetric fog."},
			"sound_design_rc13": {"status": "implemented_not_runtime_tested", "note": "Automatic contact Foley, sampled background traffic cues, bounded voice RMS matching, indexed music ducking; audio.auto_contacts/auto_traffic/normalize_voice (default true), auto_music opt-in. Explicit SFX and BGM override. Synthesized source library, no LUFS mastering."},
			"film_director_rc14": {"status":"implemented_not_runtime_tested", "note":"Opt-in director.camera_safety, quality_review, master_audio, protect_action_time. Protects 1.05s for prop attach/detach when opted in. Sampled camera/collision warnings, repeated framing and missing voice checks; no automatic story rewrite. Final mix two-pass LUFS, original stems retained. film_qc.json and production report ZIP."},
			"collision_core_rc17c": {"status":"implemented_not_runtime_tested", "note":"Conservative shape-profile clearance, static swept XZ segments, fail-closed ground paths, procedural arm/head/torso OBB guard after IK. Route rejection and unresolved overlap/contact shift warnings. No full-body physics, dynamic collision response, held-prop collision or GLB rig certification."},
			"surface_grip_rc17b": {"status":"implemented_not_runtime_tested", "note":"Eight reviewed procedural props use left/right side anchors and actual hand mesh bounding surfaces. No new JSON fields. Cup/banana use IK compensates grip offset; no finger physics, addon hand validation or universal collision guarantee."},
			"contact_motion_rc17": {"status":"implemented_not_runtime_tested", "note":"prop_use: cup/drink or banana/eat, duration 1.8-5s, stationary one-hand holder only. Actual head rig IK, grip anchor and cup tilt. No consumption, liquid or finger simulation; overlap/missing ownership skipped."},
			"world_factory_rc16": {"status":"implemented_not_runtime_tested", "note":"Scene world overlay: floor_color, interior wall_color, up to 40 allowed items and 12 stand_spots, world_table surfaces at y=0.8m, world_sign text. Scene-local, base registry unchanged; no arbitrary mesh, terrain sculpt, or automatic furniture collision packing."},
			"wardrobe_rc15": {"status":"implemented_not_runtime_tested", "note":"Core procedural actors only. appearance.body_type standard/slim/stocky/muscular/child/elder; height_scale 0.6-1.3. Shot wardrobe array of cast_id + appearance patch, clothing only, persists across scenes and deterministic seek; no body morph or cloth simulation."},
			"subtitles": {"status": "supported", "modes": ["word", "line", "none"]}},
		"limits": {"addon_triangles": 200000, "addon_file_mb": 64, "addon_generator_parts": 400}}


## -> {ok, dir, files, counts}
static func export_kit(reg: RefCounted, out_dir: String, engine_version: String) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(out_dir)
	var actions: Array = []
	for id: String in reg.list_ids("action"):
		actions.append(reg.get_asset(id))
	var sa: Dictionary = _spot_actions(actions)
	var inv: Array = []
	var types: Array = reg.assets.values().map(func(x: Dictionary) -> String: return str(x["type"]))
	var ids: Array = reg.assets.keys()
	ids.sort()
	for id2: String in ids:
		inv.append(entry(reg, reg.get_asset(id2), actions, sa))
	var files: Array = []
	var inv_doc: Dictionary = {"format": "blockstory.asset_inventory/1", "engine": engine_version, "generated": Time.get_datetime_string_from_system(),
		"count": inv.size(), "spot_kind_actions": sa, "assets": inv}
	for pair: Array in [["asset_inventory.json", inv_doc], ["supported_features.json", supported(reg, engine_version)]]:
		var f: FileAccess = FileAccess.open(out_dir.path_join(pair[0]), FileAccess.WRITE)
		if f == null: return {"ok": false, "error": "Cannot write " + str(pair[0]), "count": 0, "files": files}
		f.store_string(JSON.stringify(pair[1], " "))
		f.close()
		files.append(pair[0])
	for sc: String in SCHEMAS:
		var src: String = "res://schemas".path_join(sc)
		if FileAccess.file_exists(src):
			var o: FileAccess = FileAccess.open(out_dir.path_join(sc), FileAccess.WRITE)
			if o == null: return {"ok": false, "error": "Cannot write " + sc, "count": 0, "files": files}
			o.store_buffer(FileAccess.get_file_as_bytes(src))
			o.close()
			files.append(sc)
	# RC24: Vietnamese catalogue + writing guide that a chatbot reads before writing Scene JSON
	for doc: Array in [["DANH_MUC_TAI_NGUYEN.md", catalog_vi(reg)], ["HUONG_DAN_VIET_KICH_BAN.md", guide_vi()]]:
		var fv: FileAccess = FileAccess.open(out_dir.path_join(doc[0]), FileAccess.WRITE)
		if fv != null:
			fv.store_string(str(doc[1]))
			fv.close()
			files.append(doc[0])
	var rd: FileAccess = FileAccess.open(out_dir.path_join("README.txt"), FileAccess.WRITE)
	if rd == null: return {"ok": false, "error": "Cannot write README", "count": 0, "files": files}
	rd.store_string("BlockStory 3D Studio %s - Chatbot Kit\nasset_inventory.json: %d tai nguyen (id, mo ta, tham so, hanh dong tuong thich, diem tuong tac)\nsupported_features.json: loai su kien, tinh nang, gioi han\nscenes.schema.json: Scene JSON | registry.schema.json: registry | asset_pack.schema.json: goi addon\n" % [engine_version, inv.size()])
	rd.close()
	files.append("README.txt")
	return {"ok": true, "dir": out_dir, "files": files, "count": inv.size()}


static func _vi(a: Dictionary) -> String:
	var n: Variant = a.get("name", {})
	if n is Dictionary:
		return str((n as Dictionary).get("vi", (n as Dictionary).get("en", "")))
	return str(n)


## RC24: human-readable Vietnamese catalogue of everything a script may use.
static func catalog_vi(reg: RefCounted) -> String:
	var L: Array[String] = []
	L.append("# DANH MỤC TÀI NGUYÊN BLOCKSTORY 3D")
	L.append("Xuất lúc %s. Chỉ dùng đúng các ID dưới đây trong Scene JSON. Tổng %d tài nguyên." % [Time.get_datetime_string_from_system(), reg.assets.size()])
	L.append("")
	L.append("## 1. Nhân vật (character)")
	L.append("| ID | Tên | Vẻ ngoài mặc định | Tính cách / gợi ý |")
	L.append("|---|---|---|---|")
	for id: String in reg.list_ids("character"):
		var a: Dictionary = reg.get_asset(id)
		var sl: Dictionary = a.get("appearance_slots", {})
		var look: Array[String] = []
		for k: String in ["hair_style", "hair_color", "shirt_style", "shirt", "skirt", "accessories", "body_type", "facial_hair", "face_style", "height_scale", "skin"]:
			if sl.has(k):
				var dv: Variant = (sl[k] as Dictionary).get("default", "")
				if k == "hair_color" and str((sl.get("hair_style", {}) as Dictionary).get("default", "")) == "bald":
					continue
				if k == "skin" and not (a.get("tags", []) as Array).has("monster"):
					continue
				if k == "face_style" and str(dv) == "normal":
					continue
				if k == "height_scale":
					if absf(float(dv) - 1.0) > 0.01:
						look.append("height_scale=%.2f" % float(dv))
					continue
				if (dv is Array and not (dv as Array).is_empty()) or (dv is String and dv != "" and dv != "none"):
					look.append("%s=%s" % [k, (", ".join(dv) if dv is Array else str(dv))])
		L.append("| %s | %s | %s | %s |" % [id, _vi(a), "; ".join(look), str(a.get("ai_hint", "")).replace("|", "/")])
	L.append("")
	L.append("Mọi nhân vật đổi được trang phục qua `cast[].appearance`. Danh sách giá trị hợp lệ:")
	var any_chr: Dictionary = reg.get_asset(reg.list_ids("character")[0]) if not reg.list_ids("character").is_empty() else {}
	for k2: String in ["hair_style", "shirt_style", "skirt", "accessories", "body_type", "facial_hair", "eyes"]:
		var sd: Dictionary = any_chr.get("appearance_slots", {}).get(k2, {})
		if sd.has("options"):
			L.append("- **%s**: %s" % [k2, ", ".join(sd["options"])])
	L.append("- **face_style** (RC29 kinh dị): normal, blank = không mặt, mask = mặt nạ trắng, hollow = hốc mắt đen, grin = cười quá rộng, glow = mắt phát sáng (màu eye_color), stone = mặt tượng nứt")
	L.append("- **height_scale**: 0.6–1.6 (quái vật cao: 1.3–1.6)")
	L.append("- **figure**: standard (đầu khối, mắt to) | classic (kiểu Roblox cổ điển: đầu hình trụ, không tai/mũi, mắt bầu dục đen, tay khối). Bộ chr_hz_* mặc định classic; nhân vật khác đổi được bằng appearance.figure = classic + eyes = classic")
	L.append("- Màu (hair_color, hair_color2, shirt, pants, shoes, skin, eye_color, accent): mã #RRGGBB")
	for sec: Array in [["environment", "2. Bối cảnh"], ["action", "3. Hành động"], ["expression", "4. Biểu cảm"], ["camera", "5. Góc máy"],
			["transition", "6. Chuyển cảnh"], ["prop", "7. Đạo cụ"], ["bgm", "8. Nhạc nền"], ["sfx", "9. Hiệu ứng âm thanh"], ["ambient", "10. Âm thanh nền"],
			["lighting", "11. Ánh sáng"], ["weather", "12. Thời tiết"], ["vfx", "13. Hiệu ứng hình"], ["overlay", "14. Bảng chữ / thẻ"], ["voice", "15. Giọng đọc"]]:
		L.append("")
		L.append("## %s (%s)" % [sec[1], sec[0]])
		for id2: String in reg.list_ids(str(sec[0])):
			var a2: Dictionary = reg.get_asset(id2)
			var extra: String = ""
			if str(sec[0]) == "environment":
				var spots: Array[String] = []
				var lay: Dictionary = a2.get("builder", {}).get("layout", {})
				for w: Dictionary in lay.get("walls", {}).values():
					for o: Dictionary in w.get("openings", []):
						if o.has("spot"): spots.append(str(o["spot"]))
				for it: Dictionary in lay.get("items", []):
					if it.has("spot"): spots.append(str(it["spot"]))
				for es: Dictionary in lay.get("extra_spots", []):
					spots.append(str(es.get("id", "")))
				extra = " · %s · điểm đứng/ngồi: %s" % ["trong nhà" if bool(a2.get("interior", false)) else "ngoài trời", ", ".join(spots)]
			L.append("- `%s` %s%s" % [id2, _vi(a2), extra])
	return "\n".join(L) + "\n"


static func guide_vi() -> String:
	return """# HƯỚNG DẪN VIẾT KỊCH BẢN CHO BLOCKSTORY 3D (gửi kèm DANH_MUC_TAI_NGUYEN.md)

1. Xuất đúng định dạng Scene JSON theo scenes.schema.json ("schema": "blockstory.scenes/1"). Chỉ dùng ID có trong danh mục.
2. Video ngang: project.aspect = "16:9". Video dọc (Shorts/TikTok): project.aspect = "9:16", ưu tiên cận cảnh 1 nhân vật.
   Ở khung dọc tool tự đổi cảnh 2 người (cam_two_shot / cam_over_shoulder) thành cận từng người, mở rộng ống kính cho cảnh rộng
   và mặc định cắt nhanh. Short dưới 30 giây (bản Free) ≈ 60–70 từ lời thoại; Pro tối đa 3 phút.
   Có thể cắt Short từ phim dài: trong tool tick "Chỉ xuất một đoạn" và chọn từ cảnh … đến cảnh ….
2b. Thành phố dựng sẵn env_city_01 (BLOCKVILLE): dùng cùng một bối cảnh cho nhiều cảnh, mỗi cảnh chọn điểm đứng khác
   (police_door, bank_door, pizza_door, park_fountain, hospital_door, gas_station...). Thêm "background": {"traffic": 4, "pedestrians": 6}
   để có xe chạy và người qua đường. Ban đêm (time_of_day "night") cửa sổ các tòa nhà tự sáng.
3. Nhịp nhanh, chuyển cảnh liên tục: "director": {"pace": "fast", "cut_every": 1.8, "hero": "<cast_id nhân vật chính>", "auto_acting": true}.
   Tool tự cắt góc máy khoảng 2 giây/lần và cho nhân vật tự diễn theo lời kể. Không cần viết camera_cut.
4. Lời kể ngôi thứ nhất: speaker "narrator". Câu ngắn 5–12 từ, khoảng 30 từ cho mỗi 10 giây. Câu đầu là câu móc gây tò mò, câu cuối để mở tập sau.
5. Mỗi bối cảnh 1–4 shot, mỗi shot 1–2 câu. Đổi bối cảnh bằng transition_in (trn_whip, trn_zoom, trn_cut, trn_fade_black, trn_day_to_night).
6. Mở bối cảnh bằng ovl_location_tag (địa điểm + giờ). Giới thiệu nhân vật bằng ovl_name_tag. Thẻ chữ chỉ hiện khi người dùng tick "In thẻ tên, bảng chữ vào video".
7b. Thể loại kinh dị "In this town": dùng bộ nhân vật chr_hz_* và thị trấn cổ env_old_town_01 (đêm: time_of_day night + lgt_night_moon + wth_fog), âm thanh amb_horror_drone_01, bgm_creepy_lullaby_01, bgm_dread_01, sfx_bell_toll_01, sfx_horror_stinger_01; quái vật bằng appearance.face_style (mask/hollow/grin/glow/blank/stone).
7. Tốc độ giọng: project.voice_speed 1.15–1.3 cho kiểu kể nhanh. Người dùng có thể đặt trong tool "Tốc độ mục tiêu" (project.target_wpm, từ/phút) và "Tăng tốc cả nhịp cảnh" (project.scene_speed 0.7–1.6: khoảng nghỉ, giữ hình, min_duration, shot_time, nhịp cắt máy chia cho hệ số) — chatbot KHÔNG cần tự ghi hai trường này, cứ viết min_duration/hold_after ở nhịp bình thường. Phụ đề kiểu chữ lớn: project.caption_style "punch", caption_words 2.
8. Giới hạn BẢN FREE: video ngang dưới 5 phút (2 video/ngày), video dọc tối đa 30 giây (3 video/ngày), 720p, có logo.
   BẢN PRO: 1080p 60 FPS, video ngang không giới hạn, video dọc tối đa 3 phút, không logo.
9. Nếu cần tài nguyên chưa có, liệt kê riêng ở cuối dưới tiêu đề "TÀI NGUYÊN CẦN TẠO THÊM" (ID đề xuất, loại, mô tả), không dùng trong JSON.
"""
