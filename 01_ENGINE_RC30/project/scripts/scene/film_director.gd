extends RefCounted
## RC14: deterministic camera obstacle proxies and advisory production QC.
## No generated dialogue, unrequested camera cuts or edits to the authored JSON.

static func background_boxes(extras: Array) -> Array[AABB]:
	var result: Array[AABB] = []
	for ex: Dictionary in extras:
		var p: Vector3 = ex["pos"]
		var half: Vector3 = Vector3(2.4, 0.9, 1.0) if str(ex.get("kind", "")) == "car" else Vector3(0.35, 0.95, 0.35)
		result.append(AABB(p - Vector3(half.x, 0.0, half.z), half * 2.0))
	return result


static func background_blocked(origin: Vector3, aim: Vector3, boxes: Array[AABB]) -> bool:
	if origin.distance_squared_to(aim) < 0.0001:
		return false
	for box: AABB in boxes:
		if box.has_point(origin) or box.intersects_segment(origin, aim) != null:
			return true
	return false


static func story_notes(data: Dictionary, tl: Dictionary, voice: Dictionary) -> Dictionary:
	var notes: Array[Dictionary] = []
	var shot_count: int = 0
	var silent_count: int = 0
	var previous_env: String = ""
	var previous_props: Dictionary = {}
	for sc: Dictionary in data.get("scenes", []):
		var sid: String = str(sc.get("scene_id", ""))
		var env: String = str(sc.get("environment", ""))
		var same_run: int = 0
		var last_cam: String = ""
		var props: Dictionary = {}
		for p: Dictionary in sc.get("props", []):
			var pid: String = str(p.get("prop_id", ""))
			props[pid] = str(p.get("prop", ""))
			if env == previous_env and previous_props.has(pid) and previous_props[pid] != props[pid]:
				notes.append({"code":"PROP_ID_REUSED", "scene":sid, "prop":pid, "note":"Same environment and prop ID, different asset; verify continuity."})
		previous_env = env
		previous_props = props
		for sh: Dictionary in sc.get("shots", []):
			shot_count += 1
			var hid: String = str(sh.get("shot_id", ""))
			var camera: Dictionary = sh.get("camera", {})
			var signature: String = str(camera.get("preset", "")) + "|" + str(camera.get("target", "")) + "|" + str(camera.get("with", "")) + "|" + str(camera.get("camera_point", ""))
			if signature == last_cam:
				same_run += 1
			else:
				same_run = 1
			last_cam = signature
			if same_run == 3:
				notes.append({"code":"REPEATED_FRAMING", "scene":sid, "shot":hid, "note":"Three consecutive similar camera declarations; review visual variety."})
			if (sh.get("lines", []) as Array).is_empty():
				silent_count += 1
			elif (sh.get("events", []) as Array).is_empty():
				notes.append({"code":"DIALOGUE_ONLY", "scene":sid, "shot":hid, "note":"No authored events; automatic acting may still apply. Review visual storytelling."})
	var missing_voice: Array[String] = []
	var audio: Dictionary = voice.get("audio", {})
	for ln: Dictionary in tl.get("lines", []):
		var lid: String = str(ln.get("line_id", ""))
		var pcm: PackedFloat32Array = audio.get(lid, {}).get("samples", PackedFloat32Array())
		if str(ln.get("timing_source", "")) != "audio" or pcm.is_empty():
			missing_voice.append(lid)
	return {"shots":shot_count, "silent_shots":silent_count, "lines":(tl.get("lines", []) as Array).size(), "missing_voice":missing_voice, "notes":notes}


static func loudnorm_stats(log: String) -> Dictionary:
	var a: int = log.rfind("{")
	var b: int = log.rfind("}")
	if a < 0 or b <= a:
		return {}
	var data: Variant = JSON.parse_string(log.substr(a, b - a + 1))
	if not data is Dictionary:
		return {}
	var d: Dictionary = data
	for key: String in ["input_i", "input_tp", "input_lra", "input_thresh", "target_offset"]:
		if not d.has(key) or not str(d[key]).is_valid_float() or not is_finite(float(d[key])):
			return {}
	return d
