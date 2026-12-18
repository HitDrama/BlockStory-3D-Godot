extends RefCounted
## RC18B: data-driven, deterministic upper-body clip bank for the existing pivot rig.
## No external binary, no new action IDs. Values are radians, normalized clip times.
const M: GDScript = preload("res://scripts/engines/motion_quality.gd")
const BANK: String = "res://motion/upper_body_clips.json"
const OVERRIDE: String = "user://motion_clips_rc18b.json"
const ALLOWED: Dictionary = {"act_wave":1.6,"act_point":1.2,"act_shrug":1.1,"act_talk_gesture":2.4,"act_nod":1.0,"act_shake_head":1.1}
const CHANNELS: Array[String] = ["spine_pitch","neck_pitch","neck_yaw","neck_roll","arm_l_swing","arm_l_out","elbow_l","arm_r_swing","arm_r_out","elbow_r"]
static var _loaded: bool = false
static var _clips: Dictionary = {}

static func valid_clip(id: String, raw: Variant) -> bool:
	if not ALLOWED.has(id) or not raw is Dictionary:
		return false
	var c: Dictionary = raw
	if not (c.get("duration") is float or c.get("duration") is int) or not c.get("loop") is bool or not c.get("tracks") is Dictionary:
		return false
	if absf(float(c["duration"])-float(ALLOWED[id])) > 0.0001 or bool(c["loop"]) != (id == "act_talk_gesture"):
		return false
	var tr: Dictionary = c["tracks"]
	if tr.is_empty() or tr.size() > CHANNELS.size():
		return false
	for key: Variant in tr.keys():
		if not CHANNELS.has(str(key)) or not tr[key] is Array:
			return false
		var rows: Array = tr[key]
		if rows.size() < 2 or rows.size() > 600:
			return false
		var prev: float = -1.0
		for row: Variant in rows:
			if not row is Array or row.size() != 2:
				return false
			if not (row[0] is int or row[0] is float) or not (row[1] is int or row[1] is float):
				return false
			var u: float = float(row[0])
			var v: float = float(row[1])
			if not (u >= 0.0 and u <= 1.0 and u > prev and absf(v) <= 3.1):
				return false
			prev = u
		if float(rows[0][0]) != 0.0 or float(rows[-1][0]) != 1.0:
			return false
		if bool(c["loop"]) and absf(float(rows[0][1])-float(rows[-1][1])) > 0.0001:
			return false
	return true

static func _read_bank(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not raw is Dictionary or raw.get("format") != "blockstory.motion_channels/1" or raw.get("rig") != "blocky_v1" or not raw.get("clips") is Dictionary:
		return {}
	return raw["clips"]

static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	for path: String in [BANK, OVERRIDE]:
		var bank: Dictionary = _read_bank(path)
		for id: Variant in bank.keys():
			if valid_clip(str(id),bank[id]):
				_clips[str(id)] = bank[id]
			else:
				push_warning("Motion clip rejected: " + str(id))

static func has(id: String) -> bool:
	_load()
	return _clips.has(id)

static func sample(id: String, t: float) -> Dictionary:
	if not has(id):
		return {}
	var c: Dictionary = _clips[id]
	var dur: float = float(c["duration"])
	var u: float = fposmod(t,dur)/dur if bool(c["loop"]) else clampf(t/dur,0.0,1.0)
	var out: Dictionary = {}
	for key: String in c["tracks"].keys():
		var tr: Array = c["tracks"][key]
		var lo: int = 0
		var hi: int = tr.size()-1
		while hi-lo > 1:
			var mid: int = floori(float(lo+hi)*0.5)
			if float(tr[mid][0]) <= u:
				lo = mid
			else:
				hi = mid
		out[key] = M.channel_segment(tr,lo,u)
	return out
