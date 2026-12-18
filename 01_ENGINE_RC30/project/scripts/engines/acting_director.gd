extends RefCounted
## RC09: deterministic dialogue staging; no mutable state or random frame history.
## Explicit actions and look events take priority in ScenePlayer. No lip-sync override.

static func envelope(t: float, start: float, end: float, attack: float = 0.28, release: float = 0.32) -> float:
	if t < start or t > end:
		return 0.0
	var a: float = smoothstep(0.0, maxf(0.01, attack), t - start)
	var b: float = smoothstep(0.0, maxf(0.01, release), end - t)
	return minf(a, b)


static func focus_line(lines: Array, cast_ids: Array, t: float) -> Dictionary:
	var best: Dictionary = {}
	var best_distance: float = 1e9
	for line: Dictionary in lines:
		if not cast_ids.has(str(line.get("speaker", ""))):
			continue
		var s: float = float(line["start"])
		var e: float = float(line["end"])
		if t < s - 0.20 or t > e + 0.55:
			continue
		var d: float = maxf(0.0, maxf(s - t, t - e))
		if d < best_distance:
			best = line
			best_distance = d
	return best


static func partner(lines: Array, cast_ids: Array, cid: String, line: Dictionary) -> String:
	if line.is_empty():
		return ""
	var speaker: String = str(line["speaker"])
	if speaker != cid:
		return speaker
	if cast_ids.size() == 2:
		for other: Variant in cast_ids:
			if str(other) != cid:
				return str(other)
	# In a larger cast prefer an adjacent reply, not a random extra.
	var near_id: String = ""
	var best: float = 4.0
	for other_line: Dictionary in lines:
		var other: String = str(other_line.get("speaker", ""))
		if other == cid or not cast_ids.has(other):
			continue
		var gap: float = minf(absf(float(other_line["end"]) - float(line["start"])), absf(float(other_line["start"]) - float(line["end"])))
		if gap < best:
			best = gap
			near_id = other
	return near_id


static func gesture(pose: Dictionary, line: Dictionary, t: float, moving: bool) -> Dictionary:
	var out: Dictionary = pose.duplicate()
	var s: float = float(line["start"])
	var e: float = float(line["end"])
	var dur: float = maxf(0.1, e - s)
	var u: float = clampf((t - s) / dur, 0.0, 1.0)
	var beats: float = clampf(roundf(dur / 2.1), 1.0, 4.0)
	var beat: float = pow(maxf(0.0, sin(u * PI * beats)), 2.0)
	var weight: float = envelope(t, s, e, 0.25, 0.30) * (0.55 if moving else 1.0)
	var emo: String = str(line.get("emotion", ""))
	var strength: float = 0.8
	if emo in ["exp_excited", "exp_angry", "exp_furious", "exp_surprised", "exp_shocked", "exp_very_happy"]:
		strength = 1.18
	elif emo in ["exp_sad", "exp_very_sad", "exp_shy", "exp_tired", "exp_worried"]:
		strength = 0.42
	var right: bool = str(line.get("line_id", "")).hash() % 2 == 0
	var side: String = "r" if right else "l"
	var off: String = "l" if right else "r"
	var w: float = weight * strength
	out["arm_" + side + "_swing"] = lerpf(float(out.get("arm_" + side + "_swing", 0.0)), 0.30 + beat * 0.48, minf(w, 1.0))
	out["elbow_" + side] = lerpf(float(out.get("elbow_" + side, 0.0)), 0.45 + beat * 0.55, minf(w, 1.0))
	out["arm_" + side + "_out"] = lerpf(float(out.get("arm_" + side + "_out", 0.05)), 0.12 + beat * 0.17, minf(w, 1.0))
	out["arm_" + off + "_swing"] = float(out.get("arm_" + off + "_swing", 0.0)) + 0.12 * w * beat
	out["neck_pitch"] = float(out.get("neck_pitch", 0.0)) + 0.065 * w * beat
	return out


static func reaction(line: Dictionary, t: float) -> float:
	var s: float = float(line["start"])
	var e: float = float(line["end"])
	var center: float = lerpf(s, e, 0.73) + 0.13
	return pow(maxf(0.0, 1.0 - absf(t - center) / 0.32), 2.0)
