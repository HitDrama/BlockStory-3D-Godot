extends RefCounted
## RC13 pure sound helpers. All time is film time (seconds), gain in dB.

static func merge_spans(spans: Array) -> Array:
	var ordered: Array = spans.duplicate(true)
	ordered.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var out: Array = []
	for span: Array in ordered:
		if out.is_empty() or float(span[0]) > float(out[-1][1]):
			out.append(span.duplicate())
		else:
			out[-1][1] = maxf(float(out[-1][1]), float(span[1]))
	return out


static func duck_weight(spans: Array, t: float) -> float:
	# Find latest span whose start is <= t. Only that span and next can contribute.
	var lo: int = 0
	var hi: int = spans.size()
	while lo < hi:
		var mid: int = (lo + hi) / 2
		if float(spans[mid][0]) <= t:
			lo = mid + 1
		else:
			hi = mid
	var k: float = 0.0
	for i: int in range(maxi(0, lo - 1), mini(spans.size(), lo + 1)):
		var a: float = float(spans[i][0])
		var b: float = float(spans[i][1])
		if t < a:
			k = maxf(k, clampf(1.0 - (a - t) / 0.25, 0.0, 1.0))
		elif t > b:
			k = maxf(k, clampf(1.0 - (t - b) / 0.5, 0.0, 1.0))
		else:
			return 1.0
	return k


static func voice_trim(samples: PackedFloat32Array) -> float:
	# Bounded RMS matching over active samples, NOT LUFS normalization.
	var energy: float = 0.0
	var count: int = 0
	var peak: float = 0.0
	for x: float in samples:
		var a: float = absf(x)
		peak = maxf(peak, a)
		if a >= 0.01:
			energy += x * x
			count += 1
	if count == 0:
		return 0.0
	var rms: float = sqrt(energy / float(count))
	return minf(clampf(-19.0 - linear_to_db(rms), -12.0, 6.0), -3.0 - linear_to_db(peak))


static func contact_cue(model: String, tags: Array, before: String, after: String) -> String:
	if before == "flight" and after == "at":
		return "sfx_rc13_ball_land_01"
	if after == "flight":
		return "sfx_whoosh_01"
	if before == "push" or after == "push" or after == "frozen":
		return ""
	if after in ["hand", "two"]:
		if tags.has("paper") or model.contains("book") or model.contains("ticket"):
			return "sfx_paper_01"
		if model.contains("bottle") or tags.has("drink"):
			return "sfx_rc13_plastic_grip_01"
		return "" # do not invent a loud impact for every touch
	if before in ["hand", "two"] and after in ["at", "ground", "in"]:
		if tags.has("paper"):
			return "sfx_paper_01"
		if model.contains("bottle") or tags.has("drink"):
			return "sfx_rc13_plastic_set_01"
		return "sfx_object_drop_01"
	return ""


static func has_explicit_near(events: Array, at: float, prop_id: String, actor: String, cue: String) -> bool:
	for ev: Dictionary in events:
		if str(ev.get("type", "")) != "sfx" or absf(float(ev.get("time", -100.0)) - at) > 0.28:
			continue
		var target: String = str(ev.get("target", ""))
		var sound: String = str(ev.get("sound", ""))
		if sound == cue or ((target == prop_id or (actor != "" and target == actor)) and sound in ["sfx_object_drop_01", "sfx_ball_bounce_01", "sfx_ball_kick_01", "sfx_paper_01", "sfx_whoosh_01", "sfx_bag_open_01"]):
			return true
	return false
