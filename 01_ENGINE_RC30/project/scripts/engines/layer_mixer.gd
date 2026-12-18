extends RefCounted
## RC19 LayerMixer: several actions play at the same time on different joint groups
## (walk + wave, sit + eat + look around, talk + point with the left hand ...).
## Stateless and deterministic: the pose at time t depends only on the events, so preview seek == render.
## Each layered track fades in/out with a min-jerk envelope and uses overlapping action
## (forearm and head follow the upper arm / torso with a short lag), the main source of "smooth" cartoon motion.
const Poses: GDScript = preload("res://scripts/engines/poses.gd")

const MASKS: Dictionary = {
	"upper": ["spine_pitch", "neck_pitch", "neck_yaw", "neck_roll", "arm_l_swing", "arm_l_out", "elbow_l", "arm_r_swing", "arm_r_out", "elbow_r"],
	"arm_l": ["arm_l_swing", "arm_l_out", "elbow_l"],
	"arm_r": ["arm_r_swing", "arm_r_out", "elbow_r"],
	"head": ["neck_pitch", "neck_yaw", "neck_roll"],
	"torso": ["spine_pitch", "body_yaw", "hips_roll"],
	"legs": ["hips_x", "hips_z", "hips_y", "hips_pitch", "leg_l_swing", "knee_l", "leg_r_swing", "knee_r", "foot_l_pitch", "foot_r_pitch"],
	"additive": ["spine_pitch", "neck_pitch", "neck_yaw", "neck_roll", "arm_l_swing", "arm_l_out", "elbow_l", "arm_r_swing", "arm_r_out", "elbow_r", "hips_y", "hips_roll"],
}
## lower layers first; later layers are applied on top
const ORDER: Array[String] = ["legs", "torso", "upper", "arm_l", "arm_r", "head", "additive"]
const LAG_S: Dictionary = {"elbow_l": 0.06, "elbow_r": 0.06, "neck_pitch": 0.05, "neck_yaw": 0.05, "neck_roll": 0.05}
const MIRROR: Dictionary = {"arm_r_swing": "arm_l_swing", "arm_r_out": "arm_l_out", "elbow_r": "elbow_l"}


static func min_jerk(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return u * u * u * (10.0 + u * (-15.0 + 6.0 * u))


## Active layered tracks of one actor at time t (events must be sorted by time, as in the timeline).
static func collect(events: Array, cid: String, t: float, registry: RefCounted) -> Array:
	var out: Array = []
	for ev: Dictionary in events:
		var et: float = float(ev.get("time", 0.0))
		if et > t:
			break
		if str(ev.get("type", "")) != "action" or str(ev.get("target", "")) != cid or not ev.has("layer"):
			continue
		var aid: String = str(ev["action"])
		var a: Dictionary = registry.get_asset(aid) if registry != null else {}
		var rate: float = clampf(float(ev.get("speed", 1.0)), 0.25, 3.0)
		var natural: float = float(a.get("natural_duration", 1.0))
		var dur: float = natural / rate
		var looped: bool = bool(ev.get("loop", false)) or (bool(a.get("loop", false)) and ev.has("until_time"))
		if looped or ev.has("until_time"):
			dur = maxf(0.05, float(ev.get("until_time", et + dur)) - et)
		var bi: float = float(ev.get("blend_in", 0.25))
		var bo: float = float(ev.get("blend_out", 0.3))
		if t > et + dur + bo:
			continue
		out.append({"id": aid, "layer": str(ev["layer"]), "start": et, "dur": dur, "rate": rate, "natural": natural,
			"loop": looped, "blend_in": bi, "blend_out": bo, "weight": clampf(float(ev.get("weight", 1.0)), 0.0, 1.0)})
	return out


static func weight_at(tr: Dictionary, t: float) -> float:
	var s: float = float(tr["start"])
	var e: float = s + float(tr["dur"])
	var w_in: float = 1.0 if float(tr["blend_in"]) <= 0.0 else min_jerk((t - s) / float(tr["blend_in"]))
	# non-looping clip: fade out over the tail of the clip; looping/until: fade after the end time
	var w_out: float = 1.0
	if float(tr["blend_out"]) > 0.0:
		w_out = min_jerk((e + float(tr["blend_out"]) - t) / float(tr["blend_out"])) if bool(tr["loop"]) else min_jerk((e - t) / float(tr["blend_out"]))
	return clampf(w_in * w_out * float(tr["weight"]), 0.0, 1.0)


## Local clip clock (seconds of the authored clip).
static func clock(tr: Dictionary, t: float) -> float:
	var lt: float = maxf(0.0, t - float(tr["start"])) * float(tr["rate"])
	if not bool(tr["loop"]):
		lt = minf(lt, float(tr["natural"]))
	return lt


static func _sample(aid: String, lt: float, natural: float, loop: bool) -> Dictionary:
	if not loop:
		lt = clampf(lt, 0.0, natural)
	return Poses.evaluate(aid, maxf(0.0, lt))


## Clip channels for a track, with overlapping action (lagged child joints) and left/right mirroring.
static func channels(tr: Dictionary, t: float) -> Dictionary:
	var lt: float = clock(tr, t)
	var aid: String = str(tr["id"])
	var main: Dictionary = _sample(aid, lt, float(tr["natural"]), bool(tr["loop"]))
	var out: Dictionary = main.duplicate()
	for k: String in LAG_S.keys():
		var lagged: Dictionary = _sample(aid, lt - float(LAG_S[k]) * float(tr["rate"]), float(tr["natural"]), bool(tr["loop"]))
		out[k] = lagged.get(k, out.get(k, 0.0))
	var layer: String = str(tr["layer"])
	if layer == "arm_l" or layer == "arm_r":
		var rest: Dictionary = Poses.idle(0.0)
		var drives_r: bool = false
		var drives_l: bool = false
		for rk: String in MIRROR.keys():
			drives_r = drives_r or absf(float(out.get(rk, 0.0)) - float(rest.get(rk, 0.0))) > 0.05
			drives_l = drives_l or absf(float(out.get(MIRROR[rk], 0.0)) - float(rest.get(MIRROR[rk], 0.0))) > 0.05
		if layer == "arm_l" and drives_r and not drives_l:
			for rk2: String in MIRROR.keys():
				out[MIRROR[rk2]] = out.get(rk2, 0.0)
		elif layer == "arm_r" and drives_l and not drives_r:
			for rk3: String in MIRROR.keys():
				out[rk3] = out.get(MIRROR[rk3], 0.0)
	return out


static func apply(base: Dictionary, tracks: Array, t: float) -> Dictionary:
	var pose: Dictionary = base.duplicate()
	for layer: String in ORDER:
		for tr: Dictionary in tracks:
			if str(tr["layer"]) != layer:
				continue
			var w: float = weight_at(tr, t)
			if w <= 0.0001:
				continue
			var ch: Dictionary = channels(tr, t)
			if layer == "additive":
				var ref: Dictionary = Poses.idle(clock(tr, t))
				for k: String in MASKS["additive"]:
					pose[k] = float(pose.get(k, 0.0)) + (float(ch.get(k, 0.0)) - float(ref.get(k, 0.0))) * w
			else:
				for k2: String in MASKS[layer]:
					if ch.has(k2):
						pose[k2] = lerpf(float(pose.get(k2, 0.0)), float(ch[k2]), w)
	return pose


static func any_arm_layer(tracks: Array, t: float) -> bool:
	for tr: Dictionary in tracks:
		if str(tr["layer"]) in ["upper", "arm_l", "arm_r"] and weight_at(tr, t) > 0.05:
			return true
	return false
