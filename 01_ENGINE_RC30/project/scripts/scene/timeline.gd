extends RefCounted

const WorldFactory: GDScript = preload("res://scripts/set/world_factory.gd")
## Timeline Engine (ban xem truoc V0.5). Cung thuat toan voi bo tham chieu Python `sync` (SCENE_JSON_SPEC muc 6).
## Thoi luong cau: lay tu `durations` (do dai WAV that, V0.6) neu co; neu khong thi UOC LUONG (timing_source = "estimated").

const LINE_GAP: float = 0.15
static var _ss: float = 1.0   # RC28: project.scene_speed (nhip canh) cho shot_time trong _resolve


static func estimate_duration(text: String, speed: float = 1.0) -> float:
	var words: int = text.split(" ", false).size()
	return snappedf((float(words) / 2.6 + 0.25) / speed, 0.001)


static func scene_speed(scenes: Dictionary) -> float:
	return clampf(float(scenes.get("project", {}).get("scene_speed", 1.0)), 0.5, 2.0)


static func _r3(v: float) -> float:
	return snappedf(v, 0.001)


static func path_len(pts: Array) -> float:
	var s: float = 0.0
	for i: int in range(pts.size() - 1):
		s += (pts[i] as Vector3).distance_to(pts[i + 1])
	return s


static func v3(a: Variant) -> Vector3:
	if a is Array and (a as Array).size() >= 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.ZERO


## Tra ve {"fps", "total_duration", "lines": [...], "shots": [...], "events": [...], "estimated": bool}
static func sync(registry: RefCounted, scenes: Dictionary, durations: Dictionary = {}) -> Dictionary:
	var fps: int = int(scenes.get("project", {}).get("fps", 30))
	var lines_out: Array = []
	var shots_out: Array = []
	var events_out: Array = []
	var estimated: bool = false
	var t: float = 0.0
	# RC22: fast pace = tight gaps between lines and shots; project.voice_speed is the default TTS speed
	var fast: bool = str(scenes.get("director", {}).get("pace", "normal")) == "fast"
	# RC28: project.scene_speed = nhip canh (khoang nghi, giu hinh, shot khong loi, moc shot_time) nhanh/cham theo giong
	var ss: float = scene_speed(scenes)
	_ss = ss
	var gap: float = (0.06 if fast else LINE_GAP) / ss
	var hold_dflt: float = (0.12 if fast else 0.3) / ss
	var dspeed: float = float(scenes.get("project", {}).get("voice_speed", 1.0))
	for sc: Dictionary in scenes.get("scenes", []):
		var env: Dictionary = WorldFactory.resolve(registry.get_asset(str(sc.get("environment", ""))), sc)
		var spots: Dictionary = {}
		for s: Dictionary in env.get("spots", []):
			spots[s["id"]] = s
		var pending: Array = []
		var shots: Array = sc.get("shots", [])
		for hi: int in range(shots.size()):
			var sh: Dictionary = shots[hi]
			var sh_start: float = t
			var cursor: float = t
			var line_times: Dictionary = {}
			for ln: Dictionary in sh.get("lines", []):
				var dl: Dictionary = ln.get("delivery", {})
				var lid: String = str(ln["line_id"])
				var real: bool = durations.has(lid)
				var d: float = float(durations[lid]) if real else estimate_duration(str(ln["text"]), float(dl.get("speed", dspeed)))
				if not real:
					estimated = true
				cursor += float(dl.get("pause_before", 0.0)) / ss
				var s0: float = cursor
				var e0: float = cursor + d
				var words: PackedStringArray = str(ln["text"]).split(" ", false)
				var tot: int = 0
				for w: String in words:
					tot += w.length() + 1
				var acc: float = s0
				var wt: Array = []
				for w: String in words:
					var dd: float = d * float(w.length() + 1) / float(tot)
					wt.append({"w": w, "start": _r3(acc), "end": _r3(acc + dd)})
					acc += dd
				lines_out.append({"line_id": lid, "scene_id": sc["scene_id"], "shot_id": sh["shot_id"], "speaker": ln["speaker"],
					"text": ln["text"], "emotion": ln.get("emotion", ""), "start": _r3(s0), "end": _r3(e0), "words": wt,
					"timing_source": "audio" if real else "estimated"})
				line_times[lid] = [s0, e0, wt]
				cursor = e0 + (float(dl["pause_after"]) / ss if dl.has("pause_after") else gap)
			var has_lines: bool = not (sh.get("lines", []) as Array).is_empty()
			var end_t: float = t
			if has_lines:
				end_t = cursor - gap + (float(sh["hold_after"]) / ss if sh.has("hold_after") else hold_dflt)
			end_t = maxf(end_t, t + float(sh.get("min_duration", 0.0)) / ss)
			var evs: Array = sh.get("events", [])
			# RC14: protect contact/release and recovery when enabled. Never move a voice cue.
			if bool(scenes.get("director", {}).get("protect_action_time", false)):
				var original_end: float = end_t
				for action_ev: Dictionary in evs:
					if str(action_ev.get("type", "")) not in ["prop_attach", "prop_detach"]:
						continue
					var anchor: Dictionary = action_ev["at"]
					if anchor.has("shot_time") and sh_start + float(anchor["shot_time"]) > original_end + 0.001:
						continue # invalid authoring remains a review issue
					var action_start: float = _resolve(anchor, sh_start, original_end, line_times)
					end_t = maxf(end_t, action_start + 1.05)
			for i: int in range(evs.size()):
				var ev: Dictionary = evs[i]
				var at: float = _resolve(ev["at"], sh_start, end_t, line_times)
				var rec: Dictionary = ev.duplicate(true)
				rec.erase("at")
				rec["shot_id"] = sh["shot_id"]
				rec["scene_id"] = sc["scene_id"]
				rec["index"] = i
				rec["time"] = _r3(at)
				rec["frame"] = roundi(at * fps)
				if ev.has("until"):
					rec["until_time"] = _r3(_resolve(ev["until"], sh_start, end_t, line_times))
				if str(ev["type"]) == "prop_use":
					var use_finish: float = at + float(ev["duration"])
					rec["end_time"] = _r3(use_finish)
					end_t = maxf(end_t, use_finish + 0.15)
				if str(ev["type"]) == "prop_throw":
					var release_end: float = at + 0.45 + float(ev["duration"])
					rec["end_time"] = _r3(release_end)
					end_t = maxf(end_t, release_end + 0.3)
				if str(ev["type"]) == "prop_move":
					var pr: Dictionary = {}
					for q0: Dictionary in sc.get("props", []):
						if str(q0["prop_id"]) == str(ev["prop_id"]):
							pr = q0
					var pa: Dictionary = registry.get_asset(str(pr.get("prop", "")))
					var spd: float = float(pa.get("motion", {}).get("speed_m_s", 1.3)) * float(ev.get("speed", 1.0))
					var ppts: Array = []
					for p2: Dictionary in env.get("paths", []):
						if str(p2["id"]) == str(ev.get("path", "")):
							for q2: Variant in p2["points"]:
								ppts.append(v3(q2))
					if ppts.is_empty():
						ppts = [v3(spots.get(str(pr.get("spot", "")), {}).get("position", [0, 0, 0])), v3(spots.get(str(ev["to"]), {}).get("position", [0, 0, 0]))]
					var pm: Dictionary = pa.get("motion", {})
					if float(pm.get("fly_speed_m_s", 0.0)) > 0.0:
						var p_a: Vector3 = ppts[0]
						var p_b: Vector3 = ppts[ppts.size() - 1]
						var fl: bool = str(pm.get("class", "")) == "insect" or (bool(ev["fly"]) if ev.has("fly") else (str(pm.get("class", "")) == "bird" and Vector2(p_b.x - p_a.x, p_b.z - p_a.z).length() > 4.0))
						if fl:
							spd = float(pm["fly_speed_m_s"]) * float(ev.get("speed", 1.0))
					rec["end_time"] = _r3(at + path_len(ppts) / spd)
					pending.append(rec)
				if str(ev["type"]) == "move":
					var act: Dictionary = registry.get_asset(str(ev.get("gait", "act_walk")))
					var pts: Array = []
					for p: Dictionary in env.get("paths", []):
						if str(p["id"]) == str(ev.get("path", "")):
							for q: Variant in p["points"]:
								pts.append(v3(q))
					if pts.is_empty():
						var p0: String = ""
						for pl: Dictionary in sc.get("placements", []):
							if str(pl["cast_id"]) == str(ev["target"]):
								p0 = str(pl["spot"])
						pts = [v3(spots.get(p0, {}).get("position", [0, 0, 0])), v3(spots.get(str(ev["to"]), {}).get("position", [0, 0, 0]))]
					var dur: float = path_len(pts) / maxf(0.1, float(act.get("speed_m_s", 1.3)) * clampf(float(ev.get("speed", 1.0)), 0.25, 3.0))
					rec["end_time"] = _r3(at + dur)
					pending.append(rec)
				events_out.append(rec)
			var tr: Variant = sh.get("transition_in", null)
			if tr == null and hi == 0:
				tr = sc.get("transition_in", null)
			var so: Dictionary = {"shot_id": sh["shot_id"], "scene_id": sc["scene_id"], "start": _r3(sh_start), "end": _r3(end_t),
				"frame_start": roundi(sh_start * fps), "frame_end": roundi(end_t * fps)}
			if tr != null:
				so["transition_in"] = tr
			shots_out.append(so)
			t = end_t
		for rec: Dictionary in pending:
			rec["end_time"] = _r3(minf(float(rec["end_time"]), t))
	return {"fps": fps, "total_duration": _r3(t), "lines": lines_out, "shots": shots_out, "events": events_out, "estimated": estimated}


static func _resolve(a: Dictionary, sh_start: float, end_t: float, line_times: Dictionary) -> float:
	if a.has("shot_time"):
		return minf(sh_start + float(a["shot_time"]) / _ss, end_t)
	var lt: Array = line_times.get(str(a.get("line", "")), [sh_start, sh_start, []])
	var base: float
	if a.has("word"):
		var wt: Array = lt[2]
		var wi: int = clampi(int(a["word"]) - 1, 0, maxi(0, wt.size() - 1))
		base = float(wt[wi]["start"]) if wt.size() > 0 else float(lt[0])
	elif str(a.get("edge", "start")) == "end":
		base = float(lt[1])
	else:
		base = float(lt[0])
	return maxf(sh_start, minf(end_t, base + float(a.get("offset", 0.0))))
