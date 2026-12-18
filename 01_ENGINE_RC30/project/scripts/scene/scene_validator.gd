extends RefCounted

const WorldFactory: GDScript = preload("res://scripts/set/world_factory.gd")
## Scene Validator V1 (SCENE_JSON_SPEC muc 8). Ket qua phai GIONG bo tham chieu Python `validate` (golden test trong selftest).
## validate(registry, scenes, for_render) -> Array of {sev: "E"|"W", code, where, msg}

const SchemaCheck: GDScript = preload("res://scripts/scene/schema_check.gd")
const SCHEMA_PATH: String = "res://schemas/scenes.schema.json"

const TYPE_OF_PREFIX: Dictionary = {"chr": "character", "env": "environment", "prp": "prop", "act": "action", "exp": "expression",
	"cam": "camera", "trn": "transition", "sfx": "sfx", "amb": "ambient", "bgm": "bgm", "voc": "voice", "lgt": "lighting",
	"wth": "weather", "ovl": "overlay", "vfx": "vfx"}

var out: Array = []
var reg: RefCounted
var for_render: bool = false


static func load_schema() -> Dictionary:
	var f: FileAccess = FileAccess.open(SCHEMA_PATH, FileAccess.READ)
	if f == null:
		return {}
	var d: Variant = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


func _err(code: String, where: String, msg: String) -> void:
	out.append({"sev": "E", "code": code, "where": where, "msg": msg})


func _warn(code: String, where: String, msg: String) -> void:
	out.append({"sev": "W", "code": code, "where": where, "msg": msg})


func _need(aid: String, where: String, expected_type: String = "") -> Dictionary:
	var a: Dictionary = reg.assets.get(aid, {})
	if a.is_empty():
		_err("E010", where, "Không có tài nguyên '%s' trong thư viện" % aid)
		return {}
	var t: String = expected_type if expected_type != "" else str(TYPE_OF_PREFIX.get(aid.split("_")[0], ""))
	if str(a.get("type", "")) != t:
		_err("E010", where, "'%s' là %s, cần %s" % [aid, a.get("type", "?"), t])
		return {}
	var st: String = str(a.get("status", ""))
	if st == "deprecated":
		_warn("W011", where, "'%s' đã ngừng dùng" % aid + (", thay bằng %s" % a["replaced_by"] if a.has("replaced_by") else ""))
	if st == "planned":
		if for_render:
			_err("E011", where, "'%s' chưa có file (planned)" % aid)
		else:
			_warn("W012", where, "'%s' chưa có file (planned)" % aid)
	return a


static func _supports_action(ch: Dictionary, act: Dictionary) -> bool:
	if ch.is_empty() or act.is_empty():
		return true
	var acts: Variant = ch.get("actions", "")
	if acts is String and acts == "rig" and str(act.get("rig", "")) == str(ch.get("rig", "")):
		return true
	return acts is Array and (acts as Array).has(act.get("id", ""))


static func _supports_expr(ch: Dictionary, ex: Dictionary) -> bool:
	if ch.is_empty() or ex.is_empty():
		return true
	var exps: Variant = ch.get("expressions", "")
	if exps is String and exps == "face_system" and (ex.get("face_systems", []) as Array).has(ch.get("face_system", "")):
		return true
	return exps is Array and (exps as Array).has(ex.get("id", ""))


static func _word_count(text: String) -> int:
	return text.split(" ", false).size()


func validate(registry: RefCounted, scenes: Variant, render: bool = false) -> Array:
	out = []
	reg = registry
	for_render = render
	for s: String in registry.issues:
		_err("R000", "registry", s)
	if not (scenes is Dictionary):
		_err("S001", "(gốc)", "Sai cấu trúc: file không phải một object JSON")
		return out
	var schema: Dictionary = load_schema()
	if schema.is_empty():
		_err("S000", SCHEMA_PATH, "Không đọc được schema")
		return out
	var serrs: Array = SchemaCheck.new(schema).validate(scenes)
	for e: Dictionary in serrs:
		_err("S001", str(e["path"]), "Sai cấu trúc: " + str(e["msg"]))
	if not serrs.is_empty():
		return out
	var sc_all: Dictionary = scenes
	var cast: Dictionary = {}
	if sc_all.has("narrator"):
		_need(str(sc_all["narrator"]["voice"]), "narrator.voice")
	var cl: Array = sc_all["cast"]
	for i: int in range(cl.size()):
		var c: Dictionary = cl[i]
		var w: String = "cast[%d]" % i
		if cast.has(c["cast_id"]):
			_err("E001", w, "cast_id '%s' bị trùng" % c["cast_id"])
		var ch: Dictionary = _need(str(c["character"]), w + ".character")
		_need(str(c["voice"]), w + ".voice")
		cast[c["cast_id"]] = [c, ch]
		if not ch.is_empty():
			var slots: Dictionary = ch.get("appearance_slots", {})
			var app: Dictionary = c.get("appearance", {})
			for k: String in app.keys():
				var v: Variant = app[k]
				if not slots.has(k):
					_err("E020", "%s.appearance.%s" % [w, k], "Nhân vật %s không có slot '%s'" % [ch["id"], k])
					continue
				var sd: Dictionary = slots[k]
				var vals: Array = v if v is Array else [v]
				if str(sd.get("kind", "")) in ["option", "options_multi"]:
					for x: Variant in vals:
						if not (sd.get("options", []) as Array).has(x):
							_err("E020", "%s.appearance.%s" % [w, k], "'%s' không có trong %s" % [x, JSON.stringify(sd.get("options", []))])
				if str(sd.get("kind", "")) == "number" and (v is float or v is int):
					if float(v) < float(sd.get("min", -1e9)) or float(v) > float(sd.get("max", 1e9)):
						_err("E020", "%s.appearance.%s" % [w, k], "%s ngoài khoảng [%s, %s]" % [v, sd.get("min"), sd.get("max")])
	var seen_shot: Dictionary = {}
	var seen_line: Dictionary = {}
	var prev_ids: Dictionary = {}        # V0.12: id co trong canh cua shot truoc (cho trn_match_cut)
	var first_shot: bool = true
	var scl: Array = sc_all["scenes"]
	for si: int in range(scl.size()):
		var sc: Dictionary = scl[si]
		var W: String = "scenes[%d](%s)" % [si, sc["scene_id"]]
		var env: Dictionary = _need(str(sc["environment"]), W + ".environment")
		for world_err: String in WorldFactory.errors(env, sc):
			_err("E060", W + ".world", world_err)
		env = WorldFactory.resolve(env, sc)
		var spots: Dictionary = {}
		var cam_pts: Dictionary = {}
		var pslots: Dictionary = {}
		var paths: Dictionary = {}
		for s: Dictionary in env.get("spots", []):
			spots[s["id"]] = s
		for cp: Dictionary in env.get("camera_points", []):
			cam_pts[cp["id"]] = true
		for ps: Dictionary in env.get("prop_slots", []):
			pslots[ps["id"]] = true
		for pp: Dictionary in env.get("paths", []):
			paths[pp["id"]] = true
		var has_env: bool = not env.is_empty()
		for k: String in ["lighting", "weather"]:
			if sc.has(k):
				_need(str(sc[k]), "%s.%s" % [W, k])
		for k2: String in ["ambient", "bgm"]:
			if sc.has(k2) and sc[k2] is Dictionary:
				_need(str(sc[k2]["id"]), "%s.%s" % [W, k2])
		for pj: int in range(si):
			if str(scl[pj]["scene_id"]) == str(sc["scene_id"]):
				_err("E001", W, "scene_id bị trùng")
				break
		var placed: Dictionary = {}
		var spot_use: Dictionary = {}
		var pls: Array = sc["placements"]
		for pi: int in range(pls.size()):
			var p: Dictionary = pls[pi]
			var w2: String = "%s.placements[%d]" % [W, pi]
			var cid: String = str(p["cast_id"])
			if not cast.has(cid):
				_err("E030", w2, "'%s' không có trong cast" % cid)
				continue
			if placed.has(cid):
				_err("E030", w2, "'%s' được đặt 2 lần" % cid)
			var spid: String = str(p["spot"])
			if has_env and not spots.has(spid):
				_err("E030", w2, "Bối cảnh %s không có spot '%s'. Có: %s" % [sc["environment"], spid, ", ".join(spots.keys())])
			spot_use[spid] = int(spot_use.get(spid, 0)) + 1
			if spots.has(spid) and int(spot_use[spid]) > int(spots[spid].get("capacity", 1)):
				_err("E030", w2, "Spot '%s' chỉ chứa %d người" % [spid, int(spots[spid].get("capacity", 1))])
			placed[cid] = p
			if p.has("pose"):
				var act: Dictionary = _need(str(p["pose"]), w2 + ".pose")
				var req: Array = act.get("requires", {}).get("spot_kind", [])
				if not act.is_empty() and not req.is_empty() and not req.has(spots.get(spid, {}).get("kind", null)):
					_err("E032", w2, "Tư thế %s cần spot kiểu %s, '%s' là %s" % [p["pose"], JSON.stringify(req), spid, spots.get(spid, {}).get("kind", "?")])
				if not act.is_empty() and not _supports_action(cast[cid][1], act):
					_err("E032", w2, "Nhân vật không hỗ trợ %s" % p["pose"])
			if p.has("expression"):
				var ex: Dictionary = _need(str(p["expression"]), w2 + ".expression")
				if not ex.is_empty() and not _supports_expr(cast[cid][1], ex):
					_err("E032", w2, "Mặt nhân vật không hỗ trợ %s" % p["expression"])
			var f: Dictionary = p.get("facing", {})
			if f.has("spot") and has_env and not spots.has(f["spot"]):
				_err("E031", w2 + ".facing", "Không có spot '%s'" % f["spot"])
		for pi2: int in range(pls.size()):
			var f2: Dictionary = pls[pi2].get("facing", {})
			if f2.has("cast_id") and not placed.has(f2["cast_id"]):
				_err("E031", "%s.placements[%d].facing" % [W, pi2], "'%s' không có mặt trong scene" % f2["cast_id"])
		var props: Dictionary = {}
		var prl: Array = sc.get("props", [])
		for qi: int in range(prl.size()):
			var pr: Dictionary = prl[qi]
			var w3: String = "%s.props[%d]" % [W, qi]
			if props.has(pr["prop_id"]):
				_err("E040", w3, "prop_id '%s' bị trùng" % pr["prop_id"])
			props[pr["prop_id"]] = pr
			_need(str(pr["prop"]), w3 + ".prop")
			if pr.has("slot") and has_env and not pslots.has(pr["slot"]):
				var ks: Array = pslots.keys()
				ks.sort()
				_err("E040", w3, "Không có prop_slot '%s'. Có: %s" % [pr["slot"], ", ".join(ks)])
			if pr.has("held_by") and not placed.has(pr["held_by"]):
				_err("E040", w3, "'%s' không có mặt trong scene" % pr["held_by"])
			if pr.has("spot") and has_env and not spots.has(pr["spot"]):
				_err("E040", w3, "Không có spot '%s' để đặt đồ vật" % pr["spot"])
		var ctx: Dictionary = {"placed": placed, "spots": spots, "cam_pts": cam_pts, "has_env": has_env, "props": props}
		var cur_ids: Dictionary = {}
		for d0: Dictionary in [placed, props, spots]:
			for k0: Variant in d0.keys():
				cur_ids[str(k0)] = true
		var shl: Array = sc["shots"]
		for hi: int in range(shl.size()):
			var sh: Dictionary = shl[hi]
			var w4: String = "%s.shots[%d](%s)" % [W, hi, sh["shot_id"]]
			if not str(sh["shot_id"]).begins_with(str(sc["scene_id"]) + "_"):
				_err("E001", w4, "shot_id phải bắt đầu bằng '%s_'" % sc["scene_id"])
			if seen_shot.has(sh["shot_id"]):
				_err("E001", w4, "shot_id bị trùng")
			seen_shot[sh["shot_id"]] = true
			var wardrobe_seen: Dictionary = {}
			for change: Dictionary in sh.get("wardrobe", []):
				var who: String = str(change["cast_id"])
				if not placed.has(who) or not cast.has(who) or wardrobe_seen.has(who):
					_err("E020", w4 + ".wardrobe", "Unknown/absent/duplicate wardrobe cast: " + who)
					continue
				wardrobe_seen[who] = true
				var actor_asset: Dictionary = cast[who][1]
				if str(actor_asset.get("_pack", "")) != "core_acceptance" or str(actor_asset.get("builder", {}).get("kind", "")) == "glb":
					_err("E020", w4 + ".wardrobe", "RC15 wardrobe supports core procedural characters only")
					continue
				var wr: Dictionary = reg.resolve_appearance(str(actor_asset.get("id", "")), change["appearance"])
				for err: String in wr["errors"]:
					_err("E020", w4 + ".wardrobe", err)
			var lines: Dictionary = {}
			var lnl: Array = sh.get("lines", [])
			for li: int in range(lnl.size()):
				var ln: Dictionary = lnl[li]
				var lw: String = "%s.lines[%d]" % [w4, li]
				if seen_line.has(ln["line_id"]):
					_err("E001", lw, "line_id '%s' bị trùng" % ln["line_id"])
				seen_line[ln["line_id"]] = true
				lines[ln["line_id"]] = ln
				var spk: String = str(ln["speaker"])
				if spk == "narrator":
					if not sc_all.has("narrator"):
						_err("E021", lw, "Có lời narrator nhưng chưa khai báo 'narrator'")
				elif not cast.has(spk):
					_err("E021", lw, "Người nói '%s' không có trong cast" % spk)
				elif not placed.has(spk):
					_warn("W060", lw, "'%s' nói nhưng không có mặt trong scene (giọng ngoài khung hình)" % spk)
				if ln.has("emotion"):
					var ex2: Dictionary = _need(str(ln["emotion"]), lw + ".emotion")
					if not ex2.is_empty() and cast.has(spk) and not _supports_expr(cast[spk][1], ex2):
						_err("E032", lw, "Không hỗ trợ %s" % ln["emotion"])
			_check_camera(sh["camera"], w4 + ".camera", lines, ctx)
			var trw: String = w4 + ".transition_in"
			var tr0: Variant = sh.get("transition_in", null)
			if tr0 == null and hi == 0 and sc.has("transition_in"):
				tr0 = sc["transition_in"]
				trw = W + ".transition_in"
			if tr0 != null:
				_check_transition(tr0, trw, prev_ids, cur_ids, first_shot)
			first_shot = false
			prev_ids = cur_ids
			var evl: Array = sh.get("events", [])
			for ei: int in range(evl.size()):
				var ev: Dictionary = evl[ei]
				var ew: String = "%s.events[%d](%s)" % [w4, ei, ev["type"]]
				_check_anchor(ev["at"], ew + ".at", lines)
				if ev.has("until"):
					_check_anchor(ev["until"], ew + ".until", lines)
				var tg: String = str(ev.get("target", ""))
				if str(ev["type"]) == "vfx":
					_check_vfx(ev, ew, cur_ids, placed)
					continue
				if str(ev["type"]) == "sfx":
					_need(str(ev["sound"]), ew + ".sound")
					if tg != "" and not cur_ids.has(tg):
						_err("E071", ew, "'%s' không có trong cảnh (nhân vật, prop_id hoặc spot)" % tg)
					if bool(ev.get("spatial", false)) and tg == "":
						_warn("W041", ew, "spatial = true nhưng thiếu target: âm thanh sẽ ở giữa")
					continue
				if tg != "" and not placed.has(tg):
					_err("E071", ew, "'%s' không có mặt trong scene" % tg)
					continue
				var ch2: Dictionary = cast[tg][1] if tg != "" and cast.has(tg) else {}
				var ty: String = str(ev["type"])
				match ty:
					"action":
						var a2: Dictionary = _need(str(ev["action"]), ew + ".action")
						if not a2.is_empty() and not _supports_action(ch2, a2):
							_err("E072", ew, "Nhân vật không hỗ trợ %s" % ev["action"])
					"expression":
						var e3: Dictionary = _need(str(ev["expression"]), ew + ".expression")
						if not e3.is_empty() and not _supports_expr(ch2, e3):
							_err("E072", ew, "Mặt nhân vật không hỗ trợ %s" % ev["expression"])
					"look_at":
						var lk: Dictionary = ev["look"]
						if lk.has("cast_id") and not placed.has(lk["cast_id"]):
							_err("E073", ew, "Nhìn '%s' nhưng người này không có mặt" % lk["cast_id"])
						if lk.has("spot") and has_env and not spots.has(lk["spot"]):
							_err("E073", ew, "Không có spot '%s'" % lk["spot"])
					"sit" when ev.has("prop_id"):
						if not props.has(ev["prop_id"]):
							_err("E075", ew, "Không có prop_id '%s' trong scene" % ev["prop_id"])
						else:
							var seat_ok: bool = false
							for itr: Dictionary in reg.get_asset(str(props[ev["prop_id"]]["prop"])).get("interactions", []):
								seat_ok = seat_ok or str(itr.get("action", "")) in ["act_drive", "act_ride"]
							if not seat_ok:
								_err("E076", ew, "'%s' không có chỗ ngồi lái (chỉ ô tô con, taxi, xe cảnh sát, xe đạp, xe máy, xe tay ga)" % ev["prop_id"])
					"move", "sit":
						var sp: String = str(ev["to"]) if ty == "move" else str(ev["spot"])
						if has_env and not spots.has(sp):
							_err("E074", ew, "Không có spot '%s'. Có: %s" % [sp, ", ".join(spots.keys())])
						if ty == "sit" and str(spots.get(sp, {}).get("kind", "")) != "sit":
							_err("E074", ew, "Spot '%s' không phải chỗ ngồi" % sp)
						if ev.has("path") and has_env and not paths.has(ev["path"]):
							_err("E074", ew, "Không có path '%s'" % ev["path"])
						if ev.has("gait"):
							var g: Dictionary = _need(str(ev["gait"]), ew + ".gait")
							if not g.is_empty() and str(g.get("category", "")) != "locomotion":
								_err("E074", ew, "%s không phải dáng di chuyển" % ev["gait"])
					"prop_attach", "prop_detach":
						if not props.has(ev["prop_id"]):
							_err("E075", ew, "Không có prop_id '%s' trong scene" % ev["prop_id"])
						elif ty == "prop_detach" and ev.has("to"):
							var to: String = str(ev["to"])
							if to == str(ev["prop_id"]):
								_err("E077", ew, "Đồ vật không thể chứa chính nó")
							elif props.has(to):
								if not (reg.get_asset(str(props[to]["prop"])).get("tags", []) as Array).has("container"):
									_err("E077", ew, "'%s' không phải thùng chứa (cần xe đẩy, giỏ hoặc túi)" % to)
							elif has_env and not pslots.has(to):
								var ks2: Array = pslots.keys()
								ks2.sort()
								_err("E077", ew, "Không có prop_slot hay prop_id '%s' để đặt đồ. Slot: %s" % [to, ", ".join(ks2)])
					"prop_use":
						if not props.has(ev["prop_id"]):
							_err("E075", ew, "Không có prop_id '%s' trong scene" % ev["prop_id"])
						elif not ((str(props[ev["prop_id"]]["prop"]) == "prp_cup_01" and str(ev["use_kind"]) == "drink") or (str(props[ev["prop_id"]]["prop"]) == "prp_banana_01" and str(ev["use_kind"]) == "eat")):
							_err("E075", ew, "RC17: prop_use chỉ hỗ trợ cup/drink hoặc banana/eat")
					"prop_throw":
						if not props.has(ev["prop_id"]):
							_err("E075", ew, "Không có prop_id '%s' trong scene" % ev["prop_id"])
						elif str(props[ev["prop_id"]]["prop"]) != "prp_basketball_01":
							_err("E075", ew, "RC10 chỉ hỗ trợ ném bóng rổ prp_basketball_01")
						if has_env and not spots.has(ev["to"]):
							_err("E074", ew, "Không có spot đích '%s'" % ev["to"])
					"prop_move":
						if not props.has(ev["prop_id"]):
							_err("E075", ew, "Không có prop_id '%s' trong scene" % ev["prop_id"])
						if has_env and not spots.has(ev["to"]):
							_err("E074", ew, "Không có spot '%s'. Có: %s" % [ev["to"], ", ".join(spots.keys())])
						if ev.has("path") and has_env and not paths.has(ev["path"]):
							_err("E074", ew, "Không có path '%s'" % ev["path"])
					"animal":
						if not props.has(ev["prop_id"]):
							_err("E075", ew, "Không có prop_id '%s' trong scene" % ev["prop_id"])
						else:
							var am: Dictionary = reg.get_asset(str(props[ev["prop_id"]]["prop"])).get("motion", {})
							if str(am.get("kind", "")) != "animal":
								_err("E081", ew, "'%s' không phải con vật" % ev["prop_id"])
							elif not (am.get("behaviors", []) as Array).has(str(ev["behavior"])):
								_err("E081", ew, "%s không làm được '%s'. Được: %s" % [props[ev["prop_id"]]["prop"], ev["behavior"], ", ".join(am.get("behaviors", []))])
					"sfx":
						_need(str(ev["sound"]), ew + ".sound")
					"overlay":
						_need(str(ev["overlay"]), ew + ".overlay")
					"camera_cut":
						_check_camera(ev["camera"], ew + ".camera", lines, ctx)
					"light_change":
						_need(str(ev["lighting"]), ew + ".lighting")
					"bgm_change":
						if ev["bgm"] is Dictionary:
							_need(str(ev["bgm"]["id"]), ew + ".bgm")
					"ambient_change":
						if ev["ambient"] is Dictionary:
							_need(str(ev["ambient"]["id"]), ew + ".ambient")
	return out


## V0.12 chuyen canh: id co trong registry; trn_match_cut can match_from (canh shot truoc) + match_to (canh nay).
func _check_transition(tr: Dictionary, w: String, prev_ids: Dictionary, cur_ids: Dictionary, first: bool) -> void:
	var a: Dictionary = _need(str(tr["id"]), w)
	if a.is_empty():
		return
	var kind: String = str(a.get("kind", ""))
	if kind == "match_cut":
		if first:
			_err("E078", w, "trn_match_cut không dùng được ở shot đầu phim (không có shot trước để khớp)")
		elif not tr.has("match_from") or not tr.has("match_to"):
			_err("E078", w, "trn_match_cut cần match_from (ở shot trước) và match_to (ở shot này)")
		else:
			if not prev_ids.has(str(tr["match_from"])):
				_err("E078", w, "match_from '%s' không có trong cảnh của shot trước (nhân vật/đồ vật/spot)" % tr["match_from"])
			if not cur_ids.has(str(tr["match_to"])):
				_err("E078", w, "match_to '%s' không có trong cảnh này (nhân vật/đồ vật/spot)" % tr["match_to"])
	elif first and kind in ["dissolve", "slide", "wipe", "motion", "day_night", "timelapse", "fade_out"]:
		_warn("W031", w, "%s ở shot đầu phim: không có hình trước để chuyển, sẽ hiện dần từ màn đen" % tr["id"])


## V0.12 hieu ung ke chuyen (vfx): target/to co mat, du truong theo loai (text, values, lines, item).
func _check_vfx(ev: Dictionary, w: String, cur_ids: Dictionary, placed: Dictionary) -> void:
	var a: Dictionary = _need(str(ev["vfx"]), w + ".vfx")
	if a.is_empty():
		return
	if bool(a.get("needs_target", false)) and not ev.has("target"):
		_err("E079", w, "%s cần target (nhân vật, đồ vật hoặc spot)" % ev["vfx"])
	if ev.has("target") and not cur_ids.has(str(ev["target"])):
		_err("E079", w, "target '%s' không có trong cảnh (nhân vật có mặt, prop_id hoặc spot)" % ev["target"])
	if bool(a.get("needs_to", false)) and not cur_ids.has(str(ev.get("to", ""))):
		_err("E079", w, "%s cần 'to' là nhân vật/đồ vật/spot trong cảnh" % ev["vfx"])
	if bool(a.get("needs_text", false)) and str(ev.get("text", "")).strip_edges() == "":
		_err("E079", w, "%s cần 'text'" % ev["vfx"])
	if bool(a.get("needs_values", false)) and (ev.get("values", []) as Array).is_empty():
		_err("E079", w, "%s cần 'values' (các số của cột)" % ev["vfx"])
	if bool(a.get("needs_lines", false)) and (ev.get("lines", []) as Array).is_empty():
		_err("E079", w, "%s cần 'lines' (các dòng tin nhắn/chữ)" % ev["vfx"])
	if ev.has("item"):
		var it: Dictionary = _need(str(ev["item"]), w + ".item")
		if not it.is_empty() and str(it.get("type", "")) != "prop":
			_err("E080", w, "item '%s' phải là đồ vật (prp_*)" % ev["item"])
		elif not it.is_empty() and str(it.get("builder", {}).get("model", "")) == "":
			_err("E080", w, "item '%s' chưa có hình 3D để hiện trong bong bóng" % ev["item"])
	if str(a.get("kind", "")) == "thought_bubble" and not ev.has("item") and str(ev.get("text", "")).strip_edges() == "":
		_err("E079", w, "vfx_thought_bubble cần 'item' (đồ vật hiện trong bong bóng) hoặc 'text'")


func _check_anchor(a: Dictionary, w: String, lines: Dictionary) -> void:
	if a.has("line"):
		if not lines.has(a["line"]):
			_err("E070", w, "Neo vào %s nhưng câu này không thuộc shot này" % a["line"])
		elif a.has("word") and int(a["word"]) > _word_count(str(lines[a["line"]]["text"])):
			_err("E070", w, "Câu %s chỉ có %d từ" % [a["line"], _word_count(str(lines[a["line"]]["text"]))])


func _check_camera(cam: Dictionary, w: String, lines: Dictionary, ctx: Dictionary) -> void:
	var cp: Dictionary = _need(str(cam["preset"]), w + ".preset")
	var placed: Dictionary = ctx["placed"]
	if cam.has("camera_point") and ctx["has_env"] and not (ctx["cam_pts"] as Dictionary).has(cam["camera_point"]):
		var ks: Array = (ctx["cam_pts"] as Dictionary).keys()
		ks.sort()
		_err("E050", w, "Không có camera_point '%s'. Có: %s" % [cam["camera_point"], ", ".join(ks)])
	var props: Dictionary = ctx.get("props", {})
	if cam.has("target") and not placed.has(cam["target"]) and not (ctx["spots"] as Dictionary).has(cam["target"]) and not props.has(cam["target"]):
		_err("E050", w, "target '%s' không phải nhân vật có mặt, spot hay prop_id" % cam["target"])
	var size: String = str(cp.get("shot_size", ""))
	if size in ["insert", "object"] and cam.has("target") and not props.has(cam["target"]):
		_err("E050", w, "%s cần target là prop_id (đồ vật trong scene)" % cam["preset"])
	if not cp.is_empty() and bool(cp.get("requires_group", false)):
		var grp: Array = cam.get("group", [])
		if grp.size() < 2:
			_err("E050", w, "%s cần 'group' (ít nhất 2 cast_id cùng khung với target)" % cam["preset"])
		for g: Variant in grp:
			if not placed.has(g):
				_err("E050", w, "group: '%s' không có mặt trong scene" % g)
	if not cam.has("target") and not cam.has("camera_point") and not cam.has("keyframes"):
		_err("E050", w, "Camera cần target, camera_point hoặc keyframes")
	if not cp.is_empty() and bool(cp.get("requires_with", false)) and not cam.has("with"):
		_err("E050", w, "%s cần 'with'" % cam["preset"])
	if cam.has("with") and not placed.has(cam["with"]):
		if not (size == "pov" and (props.has(cam["with"]) or (ctx["spots"] as Dictionary).has(cam["with"]))):
			_err("E050", w, "with '%s' không có mặt trong scene" % cam["with"])
	var kfs: Array = cam.get("keyframes", [])
	for ki: int in range(kfs.size()):
		_check_anchor(kfs[ki]["at"], "%s.keyframes[%d].at" % [w, ki], lines)


## Van ban tieng Viet de dan lai cho chatbot sua.
static func report_text(issues: Array) -> String:
	var lines: Array[String] = []
	var ne: int = 0
	for i: Dictionary in issues:
		if str(i["sev"]) == "E":
			ne += 1
		lines.append("[%s] %s %s: %s" % [i["sev"], i["code"], i["where"], i["msg"]])
	lines.append("=> %d lỗi, %d cảnh báo" % [ne, issues.size() - ne])
	return "\n".join(lines)
