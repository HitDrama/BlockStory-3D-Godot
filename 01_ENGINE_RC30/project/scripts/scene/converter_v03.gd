extends RefCounted
## Chuyen file sample_scene.json cua V0.3 (schema_version 1) sang blockstory.scenes/1.
## convert(v03, registry) -> {"scenes": Dictionary, "notes": Array[String]} ; notes = nhung gi phai doan / bo di (tieng Viet).

const CHAR_ORDER: Array[String] = ["chr_ari", "chr_mina", "chr_leo", "chr_zoe", "chr_marco", "chr_elena"]
const CAM_MAP: Dictionary = {"wide": "cam_wide", "full": "cam_full", "medium": "cam_medium", "close": "cam_close_up",
	"close_up": "cam_close_up", "closeup": "cam_close_up", "two_shot": "cam_two_shot", "over_shoulder": "cam_over_shoulder"}
const MOVE_MAP: Dictionary = {"static": "static", "slow_push_in": "push_in", "push_in": "push_in", "pull_out": "pull_out",
	"orbit": "orbit_left", "orbit_left": "orbit_left", "orbit_right": "orbit_right", "handheld": "handheld", "pan": "pan_follow"}
const TRN_MAP: Dictionary = {"fade": "trn_fade_black", "fade_black": "trn_fade_black", "cut": "trn_cut", "whip": "trn_whip"}


static func _slug(s: String) -> String:
	var out: String = ""
	for ch: String in s.to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
		elif out != "" and not out.ends_with("_"):
			out += "_"
	out = out.trim_suffix("_")
	if out == "" or not (out[0] >= "a" and out[0] <= "z"):
		out = "c_" + out
	return out.left(32)


static func convert(v03: Dictionary, registry: RefCounted) -> Dictionary:
	var notes: Array[String] = []
	var proj: Dictionary = v03.get("project", {})
	var fps: int = int(proj.get("fps", 30))
	if not [24, 30, 60].has(fps):
		notes.append("fps %d không hỗ trợ, đổi thành 30" % fps)
		fps = 30
	var out: Dictionary = {"schema": "blockstory.scenes/1",
		"project": {"title": str(proj.get("title", "Converted from V0.3")), "language": "en", "aspect": "16:9", "resolution": "1080p", "fps": fps, "subtitles": "word"},
		"narrator": {"voice": "voc_narrator_01", "display_name": "Narrator"}, "cast": [], "scenes": []}
	var voices: Array[String] = registry.list_ids("voice")
	var cast_ids: Dictionary = {}
	var chars: Array = v03.get("characters", [])
	for i: int in range(chars.size()):
		var c: Dictionary = chars[i]
		var cid: String = _slug(str(c.get("id", "c%d" % i)))
		if cid == "narrator":
			cid = "narrator_c"
		var prof: int = int(c.get("profile", i))
		var chr: String = CHAR_ORDER[prof % CHAR_ORDER.size()]
		var voice: String = "voc_" + cid
		if not voices.has(voice):
			voice = str(registry.get_asset(chr).get("default_voice", voices[0] if voices.size() > 0 else "voc_narrator_01"))
			notes.append("Nhân vật '%s': giọng '%s' không có, dùng %s" % [cid, c.get("voice_id", ""), voice])
		var app: Dictionary = {}
		var a3: Dictionary = c.get("appearance", {})
		var slots: Dictionary = registry.get_asset(chr).get("appearance_slots", {})
		for pair: Array in [["shirt_color", "shirt"], ["skin_color", "skin"], ["hair_color", "hair_color"], ["pants_color", "pants"]]:
			if a3.has(pair[0]) and slots.has(pair[1]):
				app[pair[1]] = str(a3[pair[0]]).to_lower()
		var entry: Dictionary = {"cast_id": cid, "character": chr, "voice": voice, "display_name": str(c.get("id", cid)).to_upper()}
		if not app.is_empty():
			entry["appearance"] = app
		out["cast"].append(entry)
		cast_ids[str(c.get("id", ""))] = cid
	var envs: Dictionary = {}
	for e: Dictionary in v03.get("environments", []):
		envs[str(e.get("id", ""))] = e
	var line_n: int = 1
	var scn: Array = v03.get("scenes", [])
	for si: int in range(scn.size()):
		var s: Dictionary = scn[si]
		var scene_id: String = "sc%03d" % (si + 1)
		var e3: Dictionary = envs.get(str(s.get("environment_id", "")), {})
		var etype: String = str(e3.get("type", ""))
		var env_id: String = "env_classroom_01" if etype in ["classroom", "school", "interior", "room"] else "env_street_01"
		notes.append("%s: bối cảnh V0.3 '%s' (%s) chưa có trong thư viện, dùng %s" % [scene_id, s.get("environment_id", ""), etype, env_id])
		var env: Dictionary = registry.get_asset(env_id)
		var stand: Array = []
		for sp: Dictionary in env.get("spots", []):
			if str(sp.get("kind", "")) == "stand":
				stand.append(sp)
		var sc: Dictionary = {"scene_id": scene_id, "environment": env_id, "placements": [], "shots": []}
		var tod: String = str(e3.get("time_of_day", ""))
		if tod in ["morning", "noon", "afternoon", "evening", "night"]:
			sc["time_of_day"] = tod
		if str(e3.get("lighting", "")) == "warm" or tod == "evening":
			sc["lighting"] = "lgt_evening_warm"
		var placed: Dictionary = {}
		var shots: Array = s.get("shots", [])
		for hi: int in range(shots.size()):
			var sh: Dictionary = shots[hi]
			var shot_id: String = "%s_sh%02d" % [scene_id, hi + 1]
			for a: Dictionary in sh.get("actors", []):
				var cid2: String = str(cast_ids.get(str(a.get("character_id", "")), ""))
				if cid2 == "" or placed.has(cid2):
					continue
				var sp2: Dictionary = stand[mini(placed.size(), stand.size() - 1)] if stand.size() > 0 else {}
				var pl: Dictionary = {"cast_id": cid2, "spot": str(sp2.get("id", "")), "pose": "act_idle"}
				var ex: String = "exp_" + str(a.get("expression", "neutral"))
				if registry.get_asset(ex, "expression").is_empty():
					notes.append("%s: biểu cảm '%s' không có, dùng exp_neutral" % [cid2, a.get("expression", "")])
					ex = "exp_neutral"
				pl["expression"] = ex
				placed[cid2] = true
				sc["placements"].append(pl)
				notes.append("%s: vị trí tọa độ %s đổi thành spot '%s'" % [cid2, JSON.stringify(a.get("position", [])), pl["spot"]])
			var cam3: Dictionary = sh.get("camera", {})
			var preset: String = str(CAM_MAP.get(str(cam3.get("type", "medium")), "cam_medium"))
			var camo: Dictionary = {"preset": preset, "move": str(MOVE_MAP.get(str(cam3.get("movement", "static")), "static"))}
			var cams: Array = env.get("camera_points", [])
			if preset == "cam_wide" and cams.size() > 0:
				camo["camera_point"] = str(cams[0]["id"])
			elif sc["placements"].size() > 0:
				camo["target"] = str(sc["placements"][0]["cast_id"])
				if preset in ["cam_two_shot", "cam_over_shoulder"]:
					if sc["placements"].size() > 1:
						camo["with"] = str(sc["placements"][1]["cast_id"])
					else:
						camo["preset"] = "cam_medium"
			else:
				camo["camera_point"] = str(cams[0]["id"]) if cams.size() > 0 else ""
			var shot: Dictionary = {"shot_id": shot_id, "camera": camo}
			var lines: Array = []
			for d: Dictionary in sh.get("dialogue", []):
				var spk: String = str(cast_ids.get(str(d.get("character_id", "")), "narrator"))
				lines.append({"line_id": "L%04d" % line_n, "speaker": spk, "text": str(d.get("text", "..."))})
				line_n += 1
				if d.has("start"):
					notes.append("L%04d: bỏ thời điểm tuyệt đối start=%s (thời gian lấy theo audio)" % [line_n - 1, d["start"]])
			if lines.is_empty():
				shot["min_duration"] = maxf(1.0, float(sh.get("duration", 3.0)))
			else:
				shot["lines"] = lines
			var events: Array = []
			for a2: Dictionary in sh.get("actors", []):
				var act: String = "act_" + str(a2.get("action", "idle"))
				var cid3: String = str(cast_ids.get(str(a2.get("character_id", "")), ""))
				if cid3 != "" and act != "act_idle" and not registry.get_asset(act, "action").is_empty():
					events.append({"type": "action", "at": {"shot_time": 0}, "target": cid3, "action": act, "loop": true})
			if not events.is_empty():
				shot["events"] = events
			var au: Dictionary = sh.get("audio", {})
			for k: String in au.keys():
				notes.append("%s: âm thanh '%s' = %s chưa có trong thư viện, bỏ qua" % [shot_id, k, JSON.stringify(au[k])])
			sc["shots"].append(shot)
		var tro: Dictionary = s.get("transition_out", {})
		if not tro.is_empty() and si + 1 < scn.size():
			notes.append("%s: transition_out đổi thành transition_in của cảnh sau" % scene_id)
		if si > 0:
			var prev: Dictionary = scn[si - 1].get("transition_out", {})
			if not prev.is_empty():
				sc["transition_in"] = {"id": str(TRN_MAP.get(str(prev.get("type", "cut")), "trn_cut")), "duration": float(prev.get("duration", 0.5))}
		out["scenes"].append(sc)
	return {"scenes": out, "notes": notes}
