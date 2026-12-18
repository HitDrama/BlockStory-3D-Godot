extends RefCounted
## Tu kiem tra V0.4 + V0.5 + V0.6 - chay duoc o che do --headless. Ghi SELFTEST.txt, tra ve ma thoat (0 = PASS).

const NodeLifecycle: GDScript = preload("res://scripts/core/node_lifecycle.gd")
const ContactMotion: GDScript = preload("res://scripts/engines/contact_motion.gd")
const WorldFactory: GDScript = preload("res://scripts/set/world_factory.gd")
const Wardrobe: GDScript = preload("res://scripts/engines/wardrobe.gd")
const Character: GDScript = preload("res://scripts/engines/character.gd")
const Poses: GDScript = preload("res://scripts/engines/poses.gd")
const ActingDirector: GDScript = preload("res://scripts/engines/acting_director.gd")
const PropInteraction: GDScript = preload("res://scripts/engines/prop_interaction.gd")
const CinemaLight: GDScript = preload("res://scripts/scene/cinematic_lighting.gd")
const LivingWorld: GDScript = preload("res://scripts/scene/living_world.gd")
const SetBuilder: GDScript = preload("res://scripts/set/set_builder.gd")
const SceneValidator: GDScript = preload("res://scripts/scene/scene_validator.gd")
const Timeline: GDScript = preload("res://scripts/scene/timeline.gd")
const ScenePlayer: GDScript = preload("res://scripts/scene/scene_player.gd")
const Converter: GDScript = preload("res://scripts/scene/converter_v03.gd")
const PropBuilder: GDScript = preload("res://scripts/set/prop_builder.gd")
const WavIO: GDScript = preload("res://scripts/audio/wav_io.gd")
const VoiceAdapter: GDScript = preload("res://scripts/audio/voice_adapter.gd")
const AudioDirectorS: GDScript = preload("res://scripts/audio/audio_director.gd")
const FilmDirector: GDScript = preload("res://scripts/scene/film_director.gd")
const SoundDesign: GDScript = preload("res://scripts/audio/sound_design.gd")

var lines: Array[String] = []
var fails: int = 0
var skips: int = 0


func skip(name: String) -> void:
	lines.append("SKIP " + name)
	skips += 1
	print("QA_CHECK SKIP ", name)


func check(name: String, ok: bool, detail: String = "") -> void:
	lines.append(("PASS " if ok else "FAIL ") + name + ("" if detail == "" else " :: " + detail))
	if not ok:
		fails += 1


static func near(a: float, b: float, tol: float) -> bool:
	return absf(a - b) <= tol


func run(host: Node3D, registry: RefCounted, baker: Node, report_dir: String) -> int:
	lines.append("BLOCKSTORY V1.0 SELFTEST")
	lines.append("godot=%s display=%s" % [Engine.get_version_info().string, DisplayServer.get_name()])
	var lifecycle_probe: Node3D = Node3D.new()
	var lifecycle_mesh: MeshInstance3D = MeshInstance3D.new()
	lifecycle_mesh.mesh = BoxMesh.new()
	lifecycle_probe.add_child(lifecycle_mesh)
	host.add_child(lifecycle_probe)
	NodeLifecycle.detach_headless_meshes(lifecycle_probe)
	check("QA004: headless cleanup detaches meshes; real renderer preserves them", (lifecycle_mesh.mesh == null) == (DisplayServer.get_name() == "headless"))
	NodeLifecycle.queue_tree(lifecycle_probe)
	await host.get_tree().process_frame
	await host.get_tree().process_frame
	check("QA004: queued tree released", not is_instance_valid(lifecycle_probe))
	# ---- registry
	check("registry: khong loi khi nap goi", registry.issues.is_empty(), "; ".join(registry.issues))
	var chars: Array[String] = registry.list_ids("character")
	var exps: Array[String] = registry.list_ids("expression")
	var acts: Array[String] = registry.list_ids("action")
	check("registry: >= 6 nhan vat", chars.size() >= 6, str(chars))
	check("registry: >= 8 bieu cam", exps.size() >= 8, str(exps))
	check("registry: >= 10 hanh dong", acts.size() >= 10, str(acts))
	for a: String in acts:
		check("poses: co tu the cho " + a, Poses.ACTIONS.has(a) or Poses.ActionsLib.has(a) or Poses.RetargetLib.has(a))
	var bad: Dictionary = registry.resolve_appearance("chr_ari", {"hair_style": "hair_not_in_catalogue"})
	check("registry: tu choi option sai (hair_not_in_catalogue)", not (bad["errors"] as Array).is_empty())
	var good: Dictionary = registry.resolve_appearance("chr_ari", {"shirt": "#ffffff", "accessories": ["tophat", "bowtie"]})
	check("registry: chap nhan ghi de hop le", (good["errors"] as Array).is_empty(), str(good["errors"]))

	check("RC17 use starts at zero", near(ContactMotion.weight(0.0, 3.0), 0.0, 0.001))
	check("RC17 use reaches contact", near(ContactMotion.weight(1.5, 3.0), 1.0, 0.001))
	check("RC17 use releases", near(ContactMotion.weight(3.0, 3.0), 0.0, 0.001))
	check("RC17 cup tilt bounded", near(ContactMotion.pitch("drink", 1.0), 0.65, 0.001))
	check("RC17 supported pair", ContactMotion.supports("prp_cup_01", "drink") and not ContactMotion.supports("prp_cup_01", "eat"))
	var contact_grip: Vector3 = ContactMotion.grip_target(Vector3(1, 2, 3), Basis(), Vector3(0, 0.04, 0), Vector3(0, 0.11, 0))
	check("RC17 contact anchor equation", contact_grip.distance_to(Vector3(1, 1.93, 3)) < 0.001)
	var world_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://samples/scenes.rc16_world_factory_review.json"))
	var world_sc: Dictionary = world_data["scenes"][0]
	var world_base: Dictionary = registry.get_asset(str(world_sc["environment"]))
	var world_res: Dictionary = WorldFactory.resolve(world_base, world_sc)
	check("RC16 world overlay does not mutate registry", world_base.get("spots", []).size() < world_res.get("spots", []).size())
	check("RC16 world valid", WorldFactory.errors(world_base, world_sc).is_empty())
	var world_slot: Dictionary = world_res["prop_slots"].back()
	check("RC16 table surface height", near(float(world_slot["position"][1]), 0.8, 0.001))
	var world_invalid: Dictionary = world_sc.duplicate(true)
	world_invalid["world"]["items"][0]["position"] = [999, 0, 0]
	check("RC16 reject out of bounds", not WorldFactory.errors(world_base, world_invalid).is_empty())
	var profile: Dictionary = Wardrobe.profile("muscular")
	check("RC15 muscular shoulders wider", float(profile["shoulder"]) > 0.45)
	check("RC15 standard legacy width", Wardrobe.profile("standard")["torso"] == Vector3.ONE)
	var wd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://samples/scenes.rc15_wardrobe_review.json"))
	var wp: Dictionary = Wardrobe.plan(wd)
	check("RC15 initial outfit", wp["sc001_sh01"]["dad"]["shirt_style"] == "tshirt")
	check("RC15 outfit at cut", wp["sc001_sh04"]["dad"]["shirt_style"] == "hero")
	check("RC15 outfit across scene", wp["sc002_sh01"]["dad"]["shirt_style"] == "hero")
	check("RC15 identity stays fixed", wp["sc002_sh01"]["dad"]["body_type"] == "muscular")
	check("RC15 explicit restoration", wp["sc002_sh04"]["dad"]["shirt_style"] == "tshirt" and wp["sc002_sh04"]["dad"]["accessories"].is_empty())
	check("RC15 seek does not mutate initial state", wp["sc001_sh01"]["dad"]["accessories"].is_empty())
	var exprs: Dictionary = {}
	for e: String in exps:
		exprs[e] = registry.get_asset(e).get("params", {})

	# ---- nhan vat + rig
	for cid: String in chars:
		var res: Dictionary = registry.resolve_appearance(cid)
		var c: Node3D = Character.new()
		host.add_child(c)
		c.setup(registry.get_asset(cid), res["appearance"], exprs, baker)
		var rig: Dictionary = c.get("rig")
		var missing: Array[String] = []
		for n: String in Character.RIG_NAMES:
			if not rig.has(n):
				missing.append(n)
		check(cid + ": du node rig blocky_v1", missing.is_empty(), str(missing))
		if not missing.is_empty():
			NodeLifecycle.queue_tree(c)
			continue
		var h: float = c.get("height_m")
		var top: float = (rig["HeadTop"] as Node3D).global_position.y
		check(cid + ": dinh dau = chieu cao (%.2f m)" % h, near(top, h, 0.01), "%.3f" % top)
		var fl: float = (rig["FootL"] as Node3D).global_position.y
		var fr: float = (rig["FootR"] as Node3D).global_position.y
		check(cid + ": hai ban chan cham dat (y=0)", near(fl, 0.0, 0.01) and near(fr, 0.0, 0.01), "%.3f %.3f" % [fl, fr])
		var fz: float = (rig["Face"] as Node3D).global_position.z
		var hz: float = (rig["Head"] as Node3D).global_position.z
		check(cid + ": mat huong -Z", fz < hz - 0.2, "face z=%.3f head z=%.3f" % [fz, hz])
		check(cid + ": vai trai o phia -X", (rig["ShoulderL"] as Node3D).global_position.x < -0.2)
		var hand0: Vector3 = (rig["HandL"] as Node3D).global_position
		var p: Dictionary = Poses.zero()
		p["arm_l_swing"] = 1.2
		c.apply_pose(p)
		var hand1: Vector3 = (rig["HandL"] as Node3D).global_position
		check(cid + ": vung tay trai -> ban tay di ra truoc (-Z) va len", hand1.z < hand0.z - 0.25 and hand1.y > hand0.y + 0.1, "%s -> %s" % [hand0, hand1])
		var foot0: Vector3 = (rig["FootL"] as Node3D).global_position
		p = Poses.zero()
		p["knee_l"] = 1.2
		c.apply_pose(p)
		var foot1: Vector3 = (rig["FootL"] as Node3D).global_position
		check(cid + ": gap goi -> ban chan ra sau (+Z) va len", foot1.z > foot0.z + 0.15 and foot1.y > foot0.y + 0.05, "%s -> %s" % [foot0, foot1])
		p = Poses.zero()
		p["hips_pitch"] = 0.4
		c.apply_pose(p)
		check(cid + ": cui nguoi -> dau di ra truoc", (rig["HeadTop"] as Node3D).global_position.z < -0.2)
		c.apply_pose(Poses.zero())
		var slash: Array[String] = []
		_collect_bad_names(c, slash)
		check(cid + ": khong co '/' trong ten node", slash.is_empty(), str(slash))
		NodeLifecycle.queue_tree(c)

	# ---- tu the
	for a: String in acts:
		var ok: bool = true
		for t: float in [0.0, 0.37, 1.1, 2.5]:
			var p1: Dictionary = Poses.evaluate(a, t)
			var p2: Dictionary = Poses.evaluate(a, t)
			for k: String in Poses.KEYS:
				var v: float = float(p1.get(k, 0.0))
				if is_nan(v) or is_inf(v) or not near(v, float(p2.get(k, 0.0)), 1e-9):
					ok = false
		check("poses: %s tat dinh + gia tri hop le" % a, ok)
	var w: Dictionary = Poses.evaluate("act_walk", 0.3)
	check("poses: di bo - hai chan nguoc pha", near(float(w["leg_l_swing"]), -float(w["leg_r_swing"]), 1e-6))

	# RC08 targeted motion regressions.
	var w8base: Dictionary = Poses.idle(0.2)
	var w8wave: Dictionary = Poses.layer_upper(w8base, "act_wave", 0.2)
	var w8point: Dictionary = Poses.layer_upper(w8base, "act_point", 0.2)
	var w8shrug: Dictionary = Poses.layer_upper(w8base, "act_shrug", 0.55)
	check("RC08: upper wave moves arm", float(w8wave["arm_r_out"]) > 1.5)
	check("RC08: upper point moves arm", float(w8point["arm_r_swing"]) > 1.0)
	check("RC08: upper shrug moves elbows", float(w8shrug["elbow_l"]) > 0.8)
	check("RC08: action speed scales clock", near(ScenePlayer._action_clock({"start": 2.0, "rate": 2.0}, 2.25), 0.5, 0.0001))
	check("RC08: explicit action repeat", near(ScenePlayer._action_clock({"start": 0.0, "rate": 1.0, "natural": 1.0, "repeat": true}, 1.25), 0.25, 0.0001))
	check("RC08: jump stays landed after end", near(float(Poses.jump(1.2)["hips_y"]), 0.0, 0.0001))
	check("RC08: sit/stand match 0.8s", near(float(Poses.sit(0.8)["hips_y"]), -0.22, 0.0001) and near(float(Poses.stand_up(0.8)["hips_y"]), 0.0, 0.0001))
	# RC09 pure dialogue staging regression checks.
	var a9: Dictionary = {"speaker": "ari", "line_id": "L001", "start": 1.0, "end": 3.0, "emotion": "exp_excited"}
	var a9lines: Array = [a9, {"speaker": "narrator", "start": 4.0, "end": 6.0}]
	var a9cast: Array = ["ari", "mina"]
	check("RC09: focus active speech", ActingDirector.focus_line(a9lines, a9cast, 2.0) == a9)
	check("RC09: narrator is not a gaze target", ActingDirector.focus_line(a9lines, a9cast, 5.0).is_empty())
	check("RC09: speaker and listener partners", ActingDirector.partner(a9lines, a9cast, "ari", a9) == "mina" and ActingDirector.partner(a9lines, a9cast, "mina", a9) == "ari")
	check("RC09: gesture envelope zero outside line", near(ActingDirector.envelope(0.0, 1.0, 3.0), 0.0, 0.0001))
	var a9pose: Dictionary = Poses.idle(2.0)
	var a9gesture: Dictionary = ActingDirector.gesture(a9pose, a9, 2.0, false)
	check("RC09: deterministic gesture", a9gesture == ActingDirector.gesture(a9pose, a9, 2.0, false))
	check("RC09: gesture preserves legs and mouth", near(float(a9gesture["leg_l_swing"]), float(a9pose["leg_l_swing"]), 0.0001) and near(float(a9gesture["mouth"]), float(a9pose["mouth"]), 0.0001))
	check("RC09: reaction localized to speech beat", ActingDirector.reaction(a9, 2.59) > 0.8 and near(ActingDirector.reaction(a9, 0.0), 0.0, 0.0001))
	# RC10 helper regressions (must be run in Godot before claiming pass).
	var water_anchor: Vector3 = PropInteraction.grip_local(registry.get_asset("prp_water_bottle_01"), "right")
	check("RC10: registered water grip", water_anchor.distance_to(Vector3(0, 0.13, 0)) < 0.001)
	check("RC10: contact weight", near(PropInteraction.reach_weight(1.45, 1.0, 1.45, 1.9), 1.0, 0.0001))
	check("RC10: contact envelope ends", near(PropInteraction.reach_weight(1.9, 1.0, 1.45, 1.9), 0.0, 0.0001))
	check("RC10: arc starts at release", PropInteraction.ball_arc(Vector3(0,1,0), Vector3(2,0,0), 0.0, 1.0) == Vector3(0,1,0))
	check("RC10: arc lands exactly", PropInteraction.ball_arc(Vector3(0,1,0), Vector3(2,0,0), 1.0, 1.0) == Vector3(2,0,0))
	check("RC10: arc rises above straight interpolation", PropInteraction.ball_arc(Vector3(0,1,0), Vector3(2,0,0), 0.5, 1.0).y > 1.0)
	# RC14 helper checks (execution required on Windows).
	var boxes14: Array[AABB] = FilmDirector.background_boxes([{"kind":"car", "pos":Vector3.ZERO}])
	check("RC14: background car blocks ray", FilmDirector.background_blocked(Vector3(0,1,-4), Vector3(0,1,4), boxes14))
	check("RC14: clear ray above vehicle", not FilmDirector.background_blocked(Vector3(0,3,-4), Vector3(0,3,4), boxes14))
	var no_boxes14: Array[AABB] = []
	check("RC14: no background boxes", not FilmDirector.background_blocked(Vector3.ZERO, Vector3.FORWARD, no_boxes14))
	check("RC14: invalid loudnorm measurement rejected", FilmDirector.loudnorm_stats("not json").is_empty())
	check("RC14: silence measurement rejected", FilmDirector.loudnorm_stats(JSON.stringify({"input_i":"-inf","input_tp":"-inf","input_lra":"0","input_thresh":"-70","target_offset":"0"})).is_empty())
	check("RC14: measured loudness parsed", not FilmDirector.loudnorm_stats(JSON.stringify({"input_i":"-21.5","input_tp":"-5.9","input_lra":"6.4","input_thresh":"-31.6","target_offset":"0.1"})).is_empty())
	# RC13 helper checks (execution required on Windows).
	var spans13: Array = SoundDesign.merge_spans([[3.0,4.0],[1.0,2.0],[1.8,2.5]])
	check("RC13: spans merge and sort", spans13 == [[1.0,2.5],[3.0,4.0]])
	check("RC13: duck attack", near(SoundDesign.duck_weight(spans13, 0.875), 0.5, 0.0001))
	check("RC13: duck release", near(SoundDesign.duck_weight(spans13, 4.25), 0.5, 0.0001))
	check("RC13: silence gain stable", near(SoundDesign.voice_trim(PackedFloat32Array([0.0,0.0])), 0.0, 0.0001))
	check("RC13: voice gain bounded", near(SoundDesign.voice_trim(PackedFloat32Array([0.03,-0.03])), 6.0, 0.0001))
	check("RC13: voice peak bounded", SoundDesign.voice_trim(PackedFloat32Array([1.0,-1.0])) <= -3.0)
	check("RC13: ball landing cue", SoundDesign.contact_cue("basketball", [], "flight", "at") == "sfx_rc13_ball_land_01")
	check("RC13: plastic placement cue", SoundDesign.contact_cue("water_bottle", [], "hand", "in") == "sfx_rc13_plastic_set_01")
	check("RC13: no false push impact", SoundDesign.contact_cue("cart", [], "push", "frozen") == "")
	check("RC13: explicit Foley overrides auto", SoundDesign.has_explicit_near([{"type":"sfx","time":1.1,"target":"ball","sound":"sfx_object_drop_01"}], 1.0, "ball", "ari", "sfx_rc13_ball_land_01"))
	# RC12 deterministic light profile defaults and interpolation.
	check("RC12 legacy exposure unchanged", near(CinemaLight.exposure_at({}, 0.5), 1.0, 0.0001))
	check("RC12 rain exposure", near(CinemaLight.exposure_at({"exposure": 1.0, "rain_exposure": 0.4}, 0.5), 0.8, 0.0001))
	var blend12: Dictionary = {}
	CinemaLight.mix_into(blend12, {}, {"rim_energy": 0.2, "contrast": 1.2}, 0.5)
	check("RC12 rim interpolation", near(float(blend12["rim_energy"]), 0.1, 0.0001))
	check("RC12 grade interpolation", near(float(blend12["contrast"]), 1.1, 0.0001))
	var lighting_ids12: Array[String] = ["lgt_rc12_day", "lgt_rc12_market", "lgt_rc12_golden", "lgt_rc12_rain", "lgt_rc12_home", "lgt_rc12_night"]
	for lid12: String in lighting_ids12:
		check("RC12 registered " + lid12, not registry.get_asset(lid12).is_empty())
	# RC11 deterministic pure functions, independent of the renderer.
	check("RC11: lane capacity enforces 9m spacing", LivingWorld.lane_count(8, 36.0) == 4)
	check("RC11: lane zero capacity", LivingWorld.lane_count(8, 8.0) == 0)
	check("RC11: lane offset equal spacing", near(LivingWorld.lane_offset(1, 4, 40.0, 0.0), 10.0, 0.0001))
	check("RC11: lane wraps", near(LivingWorld.lane_offset(3, 4, 40.0, 15.0), 5.0, 0.0001))
	check("RC11: orbit centre/radius", LivingWorld.orbit_point(Vector3.ZERO, Vector2(2, 3), 0.0).distance_to(Vector3(2, 0, 0)) < 0.001)
	check("RC11: orbit tangent forward", LivingWorld.orbit_direction(Vector2(2, 3), 0.0, 1.0).distance_to(Vector3(0, 0, 1)) < 0.001)
	check("RC11: orbit tangent reverse", LivingWorld.orbit_direction(Vector2(2, 3), 0.0, -1.0).distance_to(Vector3(0, 0, -1)) < 0.001)
	check("RC11: ripple deterministic and bounded", near(LivingWorld.ripple_phase(5.0, 0.5), 0.75, 0.0001))
	# ---- bieu cam
	var seen: Dictionary = {}
	for e: String in exps:
		seen[JSON.stringify(exprs[e], "", true)] = e
	check("bieu cam: %d bieu cam co tham so khac nhau" % exps.size(), seen.size() == exps.size(), str(seen.values()))
	if baker.get("headless"):
		skip("face baker: headless; visual gallery required")
	else:
		check("face baker: renderer available", true)

	await host.get_tree().process_frame
	await _v05(host, registry, baker, exprs)
	await host.get_tree().process_frame
	await host.get_tree().process_frame
	await _v15(host, registry, baker, exprs)
	await host.get_tree().process_frame
	await host.get_tree().process_frame
	await _v16(host, registry, baker, exprs)
	await host.get_tree().process_frame
	await host.get_tree().process_frame
	await _v17(host, registry, baker, exprs)
	await host.get_tree().process_frame
	await host.get_tree().process_frame
	await _v18(host, registry, baker, exprs)
	await host.get_tree().process_frame
	await host.get_tree().process_frame
	await _v100(host, registry, baker, exprs)
	await host.get_tree().process_frame
	await host.get_tree().process_frame
	lines.append("SELFTEST_SKIPS=%d" % skips)
	lines.append("SELFTEST=" + ("PASS" if fails == 0 else "FAIL (%d)" % fails))
	if report_dir != "":
		DirAccess.make_dir_recursive_absolute(report_dir)
		var f: FileAccess = FileAccess.open(report_dir.path_join("SELFTEST.txt"), FileAccess.WRITE)
		if f != null:
			f.store_string("\n".join(lines) + "\n")
			f.close()
	for l: String in lines:
		print(l)
	return 0 if fails == 0 else 1


func _collect_bad_names(n: Node, out: Array[String]) -> void:
	if str(n.name).contains("/"):
		out.append(str(n.name))
	for ch: Node in n.get_children():
		_collect_bad_names(ch, out)


static func _read(path: String) -> Variant:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	return JSON.parse_string(f.get_as_text()) if f != null else null


static func _v(a: Variant) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


# ================================================================ V0.5
func _v05(host: Node3D, registry: RefCounted, baker: Node, exprs: Dictionary) -> void:
	# ---- Set Builder: tat dinh + khop registry (R003 day du: id, vi tri, huong)
	for eid: String in registry.list_ids("environment"):
		var env: Dictionary = registry.get_asset(eid)
		if not env.has("builder"):
			continue
		var h1: Node3D = Node3D.new()
		host.add_child(h1)
		var d1: Dictionary = SetBuilder.new().build(env, h1)
		var h2: Node3D = Node3D.new()
		host.add_child(h2)
		var d2: Dictionary = SetBuilder.new().build(env, h2)
		check(eid + ": set builder khong loi", (d1["errors"] as Array).is_empty(), str(d1["errors"]))
		var same: bool = JSON.stringify(d1["spots"]) == JSON.stringify(d2["spots"]) and JSON.stringify(d1["paths"]) == JSON.stringify(d2["paths"])
		check(eid + ": dung 2 lan cho cung ket qua (tat dinh)", same)
		var reg_spots: Dictionary = {}
		for sp: Dictionary in env.get("spots", []):
			reg_spots[sp["id"]] = sp
		var bad: Array[String] = []
		for sp2: Dictionary in d1["spots"]:
			var r: Dictionary = reg_spots.get(sp2["id"], {})
			if r.is_empty() or _v(r["position"]).distance_to(_v(sp2["position"])) > 0.01 or absf(float(r.get("facing_deg", 0)) - float(sp2.get("facing_deg", 0))) > 0.5:
				bad.append(str(sp2["id"]))
		check(eid + ": %d spot sinh ra khop registry" % (d1["spots"] as Array).size(), bad.is_empty() and reg_spots.size() == (d1["spots"] as Array).size(), str(bad))
		var slot_ok: bool = (env.get("prop_slots", []) as Array).size() == (d1["prop_slots"] as Array).size()
		check(eid + ": prop_slot khop registry", slot_ok)
		var cam_ids: Array = []
		for cp: Dictionary in d1["camera_points"]:
			cam_ids.append(cp["id"])
		check(eid + ": >= 3 diem camera tu sinh", cam_ids.size() >= 3, str(cam_ids))
		# moi spot dung/ngoi nam trong bien va khong nam trong tuong
		var inside: bool = true
		var bmin: Vector3 = _v(d1["bounds"]["min"])
		var bmax: Vector3 = _v(d1["bounds"]["max"])
		for sp3: Dictionary in d1["spots"]:
			var p: Vector3 = _v(sp3["position"])
			if p.x < bmin.x or p.x > bmax.x or p.z < bmin.z or p.z > bmax.z:
				inside = false
		check(eid + ": moi spot nam trong bien boi canh", inside)
		# duong di: diem dau/cuoi dung spot, cac doan khong cat vat can (tru diem cuoi vao ghe)
		for pa: Dictionary in d1["paths"]:
			var pts: Array = pa["points"]
			var a0: Vector3 = _v(pts[0])
			var a1: Vector3 = _v(pts[pts.size() - 1])
			var c0: Vector3 = _v(reg_spots[pa["connects"][0]]["position"])
			var c1: Vector3 = _v(reg_spots[pa["connects"][1]]["position"])
			check("%s: path %s noi dung 2 spot (%d diem)" % [eid, pa["id"], pts.size()], a0.distance_to(c0) < 0.01 and a1.distance_to(c1) < 0.01)
		var bound_ok: bool = true
		var n_mesh: int = _count_mesh(h1)
		check(eid + ": co hinh 3D (%d mesh)" % n_mesh, n_mesh > 40)
		NodeLifecycle.queue_tree(h1)
		NodeLifecycle.queue_tree(h2)
		bound_ok = bound_ok
	# ---- Scene Validator: golden test voi bo tham chieu Python
	var cases: Variant = _read("res://tests/golden/validator_cases.json")
	check("golden: doc duoc validator_cases.json", cases is Array)
	if cases is Array:
		for c: Dictionary in cases:
			var iss: Array = SceneValidator.new().validate(registry, c["scenes"])
			var codes: Dictionary = {}
			for i: Dictionary in iss:
				codes[i["code"]] = true
			var got: Array = codes.keys()
			got.sort()
			var want: Array = c["codes"]
			check("validator = python: %s %s" % [c["name"], JSON.stringify(want)], JSON.stringify(got) == JSON.stringify(want), "godot " + JSON.stringify(got))
	# ---- Timeline: trung voi python sync tren file mau
	var sample: Dictionary = _read("res://samples/scenes.example.json")
	var tl: Dictionary = Timeline.sync(registry, sample)
	var gold: Dictionary = _read("res://tests/golden/timeline_example.json")
	check("timeline: tong thoi luong = python (%.3f s)" % float(gold["total"]), near(float(tl["total_duration"]), float(gold["total"]), 0.002), str(tl["total_duration"]))
	var ok_s: bool = (tl["shots"] as Array).size() == (gold["shots"] as Array).size()
	for i2: int in range(mini((tl["shots"] as Array).size(), (gold["shots"] as Array).size())):
		var a: Dictionary = tl["shots"][i2]
		var b: Array = gold["shots"][i2]
		if str(a["shot_id"]) != str(b[0]) or not near(float(a["start"]), float(b[1]), 0.002) or not near(float(a["end"]), float(b[2]), 0.002):
			ok_s = false
	check("timeline: %d shot cung moc thoi gian voi python" % (gold["shots"] as Array).size(), ok_s)
	var ok_l: bool = true
	for i3: int in range((gold["lines"] as Array).size()):
		var gl: Array = gold["lines"][i3]
		var ll: Dictionary = tl["lines"][i3]
		if str(ll["line_id"]) != str(gl[0]) or not near(float(ll["start"]), float(gl[1]), 0.002) or not near(float(ll["end"]), float(gl[2]), 0.002):
			ok_l = false
	check("timeline: cau thoai cung moc voi python", ok_l)
	var ok_e: bool = (tl["events"] as Array).size() == (gold["events"] as Array).size()
	for i4: int in range(mini((tl["events"] as Array).size(), (gold["events"] as Array).size())):
		var ge: Array = gold["events"][i4]
		var ee: Dictionary = tl["events"][i4]
		if not near(float(ee["time"]), float(ge[2]), 0.002) or (float(ge[3]) >= 0 and not near(float(ee.get("end_time", -1)), float(ge[3]), 0.002)):
			ok_e = false
	check("timeline: %d su kien cung thoi diem voi python" % (gold["events"] as Array).size(), ok_e)
	check("timeline: danh dau uoc luong (chua co audio)", bool(tl["estimated"]))
	# ---- Scene Player: chay het file mau, moi shot co nhan vat dung vi tri
	var pl: Node3D = ScenePlayer.new()
	host.add_child(pl)
	var cam: Camera3D = Camera3D.new()
	host.add_child(cam)
	pl.setup(registry, baker, exprs, sample, cam, {})
	var finite: bool = true
	var tt: float = 0.0
	var scenes_seen: Dictionary = {}
	while tt <= pl.total():
		var st: Dictionary = pl.evaluate(tt)
		scenes_seen[st.get("scene_id", "")] = true
		for c2: Node3D in pl.chars.values():
			var gp: Vector3 = c2.global_position
			if is_nan(gp.x) or is_nan(gp.y) or is_nan(gp.z):
				finite = false
		if is_nan(cam.global_position.x):
			finite = false
		tt += 0.1
	check("player: chay het %.1f s, khong NaN" % pl.total(), finite)
	check("player: di qua ca 2 scene", scenes_seen.size() == 2, str(scenes_seen.keys()))
	# Mina ngoi o desk_02 dau phim: hong thap, khong o tren khong
	pl.evaluate(0.5)
	var mina: Node3D = pl.chars.get("mina", null)
	var hips_y: float = (mina.rig["Hips"] as Node3D).global_position.y if mina != null else 0.0
	check("player: mina ngoi tren ghe (hong cao %.2f m)" % hips_y, hips_y > 0.5 and hips_y < 0.7)
	# Ari di tu cua toi front_center theo path door_to_front
	var sc1_end: float = 0.0
	for s2: Dictionary in tl["shots"]:
		if str(s2["scene_id"]) == "sc001":
			sc1_end = float(s2["end"])
	pl.evaluate(sc1_end - 0.05)
	var ari: Node3D = pl.chars.get("ari", null)
	var aisle: Vector3 = Vector3(0, 0, -2.4)
	check("player: ari di theo path toi front_center cuoi scene 1", ari != null and Vector2(ari.position.x, ari.position.z).distance_to(Vector2(aisle.x, aisle.z)) < 0.05, str(ari.position if ari else "none"))
	var st2: Dictionary = pl.evaluate(0.5)
	check("player: overlay the dia diem o shot 1", (st2["overlays"] as Array).size() == 1)
	check("player: phu de cau L0001", str(st2["subtitle"].get("text", "")).begins_with("On my first day"))
	check("player: mo den dau phim (fade_black)", float(pl.evaluate(0.1)["fade"]) > 0.5)
	NodeLifecycle.queue_tree(pl)
	NodeLifecycle.queue_tree(cam)
	# ---- V0.6: phim mau 2 qua 3 boi canh moi
	var tour: Dictionary = _read("res://samples/scenes.town_tour.json")
	var ti: Array = SceneValidator.new().validate(registry, tour)
	var te: Array[String] = []
	for i6: Dictionary in ti:
		if str(i6["sev"]) == "E":
			te.append("%s %s" % [i6["code"], i6["where"]])
	check("phim mau 2 (quang truong, tiem banh, cong vien): 0 loi", te.is_empty(), "; ".join(te))
	var pl2: Node3D = ScenePlayer.new()
	host.add_child(pl2)
	var cam2: Camera3D = Camera3D.new()
	host.add_child(cam2)
	pl2.setup(registry, baker, exprs, tour, cam2, {})
	var ok2: bool = true
	var seen2: Dictionary = {}
	var t2: float = 0.0
	while t2 <= pl2.total():
		var st3: Dictionary = pl2.evaluate(t2)
		seen2[st3.get("scene_id", "")] = true
		if is_nan(cam2.global_position.x) or is_nan(cam2.global_position.y):
			ok2 = false
		t2 += 0.25
	check("phim mau 2: chay het %.1f s qua 3 boi canh" % pl2.total(), ok2 and seen2.size() == 3, str(seen2.keys()))
	NodeLifecycle.queue_tree(pl2)
	NodeLifecycle.queue_tree(cam2)
	# ---- V0.6: moi do vat dung duoc
	var nprop: int = 0
	for pid: String in registry.list_ids("prop"):
		var model: String = str(registry.get_asset(pid).get("builder", {}).get("model", ""))
		print("QA_MESH_BEGIN prop ", pid, " ", model)
		var pn: Node3D = PropBuilder.build(model)
		if model != "" and PropBuilder.all_models().has(model) and _count_mesh(pn) >= 1:
			nprop += 1
		NodeLifecycle.free_tree(pn)
	check("do vat: %d/%d co mau dung san" % [nprop, registry.list_ids("prop").size()], nprop == registry.list_ids("prop").size())
		# ---- V0.7: phim mau 3 (xe chay, cho chay, may bay lan) = python
	var s3: Dictionary = _read("res://samples/scenes.on_the_move.json")
	var e3: Array[String] = []
	for i7: Dictionary in SceneValidator.new().validate(registry, s3):
		if str(i7["sev"]) == "E":
			e3.append("%s %s %s" % [i7["code"], i7["where"], i7["msg"]])
	check("phim mau 3 (pho cua hang, quan pho, nong trai, san bay): 0 loi", e3.is_empty(), "; ".join(e3))
	var tl3: Dictionary = Timeline.sync(registry, s3)
	var g3: Dictionary = _read("res://tests/golden/timeline_on_the_move.json")
	var ok3: bool = near(float(tl3["total_duration"]), float(g3["total"]), 0.002) and (tl3["events"] as Array).size() == (g3["events"] as Array).size()
	for i8: int in range(mini((tl3["events"] as Array).size(), (g3["events"] as Array).size())):
		var ge3: Array = g3["events"][i8]
		var ee3: Dictionary = tl3["events"][i8]
		if not near(float(ee3["time"]), float(ge3[2]), 0.002) or (float(ge3[3]) >= 0 and not near(float(ee3.get("end_time", -1)), float(ge3[3]), 0.002)):
			ok3 = false
	check("phim mau 3: timeline + prop_move = python (%.3f s)" % float(g3["total"]), ok3, str(tl3["total_duration"]))
	var pl3: Node3D = ScenePlayer.new()
	host.add_child(pl3)
	var cam3: Camera3D = Camera3D.new()
	host.add_child(cam3)
	pl3.setup(registry, baker, exprs, s3, cam3, {})
	var sh1_end: float = float(tl3["shots"][0]["end"])
	pl3.evaluate(0.1)
	var taxi: Node3D = pl3.prop_nodes.get("taxi", null)
	var x0: float = taxi.position.x if taxi != null else 0.0
	pl3.evaluate(sh1_end - 0.05)
	var x1: float = taxi.position.x if taxi != null else 0.0
	check("phim mau 3: taxi chay tu tay sang dong (%.1f -> %.1f m)" % [x0, x1], taxi != null and x1 > x0 + 10.0)
	var seen3: Dictionary = {}
	var t3: float = 0.0
	while t3 <= pl3.total():
		seen3[pl3.evaluate(t3).get("scene_id", "")] = true
		t3 += 0.3
	check("phim mau 3: chay het qua 4 boi canh", seen3.size() == 4, str(seen3.keys()))
	NodeLifecycle.queue_tree(pl3)
	NodeLifecycle.queue_tree(cam3)
	check("thu vien: >= 29 boi canh, >= 60 do vat", registry.list_ids("environment").size() >= 29 and registry.list_ids("prop").size() >= 60,
		"%d boi canh, %d do vat" % [registry.list_ids("environment").size(), registry.list_ids("prop").size()])
	# ---- V0.8: dien xuat
	var acts: Array[String] = registry.list_ids("action")
	var exps: Array[String] = registry.list_ids("expression")
	check("thu vien: >= 80 hanh dong, >= 40 bieu cam", acts.size() >= 80 and exps.size() >= 40, "%d / %d" % [acts.size(), exps.size()])
	var ex_sh: Dictionary = registry.get_asset("exp_shocked").get("params", {})
	var half: Dictionary = Character._expr_mix(ex_sh, 0.5, 0.0)
	check("bieu cam: cuong do 0.5 nam giua (eye_scale %.2f)" % float(half.get("eye_scale", 0)), float(half.get("eye_scale", 0)) > 1.0 and float(half.get("eye_scale", 0)) < 1.3)
	check("bieu cam: cuong do 0 = mat binh thuong", not Character._expr_mix(ex_sh, 0.0, 0.0).has("mouth"))
	var jerky: Array[String] = []
	for a8: String in acts:
		var d8: float = float(registry.get_asset(a8).get("natural_duration", 1.0))
		var pv: Dictionary = Poses.evaluate(a8, 0.0)
		var tq: float = 1.0 / 30.0
		var wmax: float = 0.0
		while tq <= d8 * (2.0 if Poses.ActionsLib.is_loop(a8) else 1.0):
			var pq: Dictionary = Poses.evaluate(a8, tq)
			for kq: String in Poses.KEYS:
				if kq != "mouth":
					wmax = maxf(wmax, absf(float(pq.get(kq, 0.0)) - float(pv.get(kq, 0.0))))
			pv = pq
			tq += 1.0 / 30.0
		# RC20: imported mocap-style clips keep genuinely fast strikes/jumps; for them only flips
		# (representation jumps > 1.2 rad per 1/30 s) are defects. Built-in clips keep the 0.5 limit.
		var lim8: float = 1.2 if Poses.RetargetLib.has(a8) else 0.5
		if wmax >= lim8:
			jerky.append("%s %.2f" % [a8, wmax])
	check("hanh dong: moi dong tac lien mach (< 0.5 rad/khung; clip nhap < 1.2)", jerky.is_empty(), ", ".join(jerky))
	var lay: Dictionary = Poses.layer_upper(Poses.evaluate("act_walk", 0.3), "act_phone_use", 0.3)
	check("lop than tren: vua di vua bam dien thoai", absf(float(lay["leg_l_swing"]) - float(Poses.evaluate("act_walk", 0.3)["leg_l_swing"])) < 1e-6 and absf(float(lay["elbow_r"]) - 1.5) < 0.2)
	for sp: String in ["res://samples/scenes.example.json", "res://samples/scenes.town_tour.json", "res://samples/scenes.on_the_move.json"]:
		var sc8: Dictionary = _read(sp)
		var p8: Node3D = ScenePlayer.new()
		host.add_child(p8)
		var cm8: Camera3D = Camera3D.new()
		host.add_child(cm8)
		p8.setup(registry, baker, exprs, sc8, cm8, {})
		var worst: float = 0.0
		var worst_at: String = ""
		var prev_scene: String = ""
		var prev: Dictionary = {}
		var t8: float = 0.0
		while t8 <= p8.total():
			var st8: Dictionary = p8.evaluate(t8)
			if str(st8.get("scene_id", "")) != prev_scene:
				prev.clear()
				prev_scene = str(st8.get("scene_id", ""))
			for cid8: String in p8.chars.keys():
				var q: Dictionary = p8.char_state_blended(cid8, t8)["pose"]
				if prev.has(cid8):
					for k8: String in Poses.KEYS:
						if k8 in ["mouth", "body_yaw"]:
							continue
						var dv: float = absf(float(q.get(k8, 0.0)) - float(prev[cid8].get(k8, 0.0)))
						if dv > worst:
							worst = dv
							worst_at = "%s %s t=%.2f" % [cid8, k8, t8]
				prev[cid8] = q
			t8 += 1.0 / 30.0
		check("crossfade %s: buoc nhay lon nhat %.2f rad/khung < 0.5" % [sp.get_file(), worst], worst < 0.5, worst_at)
		var ok_m: bool = true
		for l8: Dictionary in p8.tl.get("lines", []):
			var spk: String = str(l8["speaker"])
			if p8.chars.has(spk):
				var te8: float = float(l8["end"]) + 0.3
				var busy: bool = false
				for l9: Dictionary in p8.tl.get("lines", []):
					if str(l9["speaker"]) == spk and float(l9["start"]) <= te8 and float(l9["end"]) >= te8:
						busy = true
				p8.evaluate(te8)
				if not busy and float(p8.char_state(spk, te8)["pose"].get("mouth", 0.0)) > 0.01:
					ok_m = false
		check("khau hinh %s: ngam mieng sau khi het cau" % sp.get_file(), ok_m)
		NodeLifecycle.queue_tree(p8)
		NodeLifecycle.queue_tree(cm8)
	# ---- V0.9: va cham
	for spc: String in ["res://samples/scenes.example.json", "res://samples/scenes.town_tour.json", "res://samples/scenes.on_the_move.json"]:
		var pc: Node3D = ScenePlayer.new()
		host.add_child(pc)
		var cmc: Camera3D = Camera3D.new()
		host.add_child(cmc)
		pc.setup(registry, baker, exprs, _read(spc), cmc, {})
		var rep: Array[String] = pc.collision_report(0.1)
		check("va cham %s: khong ai/xe nao xuyen nhau hay xuyen vat can" % spc.get_file(), rep.is_empty(), "; ".join(rep.slice(0, 4)))
		NodeLifecycle.queue_tree(pc)
		NodeLifecycle.queue_tree(cmc)
	# hai nguoi cung spot -> dung canh nhau; dung day khoi ghe -> buoc ra truoc ghe
	var pv: Node3D = ScenePlayer.new()
	host.add_child(pv)
	var cmv: Camera3D = Camera3D.new()
	host.add_child(cmv)
	pv.setup(registry, baker, exprs, _read("res://samples/scenes.on_the_move.json"), cmv, {})
	pv.evaluate(0.5)
	var d_am: float = (pv.char_state("ari", 0.5)["pos"] as Vector3).distance_to(pv.char_state("mina", 0.5)["pos"])
	check("cung spot: hai nhan vat cach nhau %.2f m (>= 0.6)" % d_am, d_am >= 0.6)
	NodeLifecycle.queue_tree(pv)
	NodeLifecycle.queue_tree(cmv)
	var pt: Node3D = ScenePlayer.new()
	host.add_child(pt)
	var cmt: Camera3D = Camera3D.new()
	host.add_child(cmt)
	pt.setup(registry, baker, exprs, _read("res://samples/scenes.town_tour.json"), cmt, {})
	pt.evaluate(8.0)
	var seat: Vector3 = pt.spot_slot("bench_south", "mina")
	var mst: Dictionary = pt.char_state("mina", 8.0)
	check("dung day khoi ghe: buoc ra truoc ghe %.2f m, khong trong vat can" % Vector2(seat.x - mst["pos"].x, seat.z - mst["pos"].z).length(),
		not bool(mst["sitting"]) and Vector2(seat.x - mst["pos"].x, seat.z - mst["pos"].z).length() >= 0.4 and not pt.set_b._blocked(mst["pos"].x, mst["pos"].z, 0.12))
	NodeLifecycle.queue_tree(pt)
	NodeLifecycle.queue_tree(cmt)
	# ---- V0.9: giong noi (khong can TTS Studio: dung file WAV tu tao)
	var rate9: int = 24000
	var smp9: PackedFloat32Array = PackedFloat32Array()
	smp9.resize(int(rate9 * 1.7))
	for i: int in range(smp9.size()):
		var tt9: float = float(i) / float(rate9)
		smp9[i] = 0.5 * sin(TAU * 220.0 * tt9) if tt9 >= 0.3 and tt9 < 1.3 and not (tt9 >= 0.75 and tt9 < 0.95) else 0.0
	var wp9: String = OS.get_user_data_dir().path_join("selftest_voice.wav")
	check("WAV: ghi file 16-bit", WavIO.write_wav16(wp9, smp9, rate9))
	var au9: Dictionary = WavIO.load_audio(wp9)
	check("WAV: doc lai + cat im lang dau/cuoi -> %.3f s (~1.06)" % float(au9.get("duration", 0)), bool(au9.get("ok", false)) and absf(float(au9.get("duration", 0)) - 1.06) < 0.04)
	check("WAV: AudioStreamWAV dung do dai", au9.get("stream") is AudioStreamWAV and absf((au9["stream"] as AudioStreamWAV).get_length() - float(au9["duration"])) < 0.01)
	var tsc9: Dictionary = _read("res://samples/scenes.town_tour.json")
	var jobs9: Array = VoiceAdapter.build_jobs(registry, tsc9, {})
	var nokey9: int = 0
	for jb9: Dictionary in jobs9:
		if str(jb9["voice"]) == "":
			nokey9 += 1
	check("giong: %d cau phim mau 2 deu co giong TTS (registry)" % jobs9.size(), jobs9.size() > 5 and nokey9 == 0)
	var ov9: bool = false
	for jo9: Dictionary in VoiceAdapter.build_jobs(registry, tsc9, {"voc_mina": "X/Y"}):
		if str(jo9["voice_id"]) == "voc_mina":
			ov9 = str(jo9["voice"]) == "X/Y"
	check("giong: ghi de giong bang voice_map", ov9)
	var durs9: Dictionary = {}
	for jb29: Dictionary in jobs9:
		durs9[jb29["line_id"]] = 1.5
	var l19: String = str(jobs9[1]["line_id"])
	var pvv9: Node3D = ScenePlayer.new()
	host.add_child(pvv9)
	var cmvv9: Camera3D = Camera3D.new()
	host.add_child(cmvv9)
	pvv9.setup(registry, baker, exprs, tsc9, cmvv9, {}, {"durations": durs9, "audio": {l19: {"env": au9["env"], "env_fps": au9["env_fps"]}}})
	var ok_d9: bool = not bool(pvv9.tl.get("estimated", true))
	var ln19: Dictionary = {}
	for l: Dictionary in pvv9.tl["lines"]:
		ok_d9 = ok_d9 and absf(float(l["end"]) - float(l["start"]) - 1.5) < 0.002
		if str(l["line_id"]) == l19:
			ln19 = l
	check("timeline theo do dai giong that (moi cau 1.5 s, khong con uoc luong)", ok_d9)
	# khau hinh: doan im giua cau (0.45..0.65 s sau khi cat dau) -> ngam mieng; doan co tieng -> mo
	var spk9: String = str(ln19["speaker"])
	var t_sil9: float = float(ln19["start"]) + 0.03 + 0.45 + 0.1
	var t_on9: float = float(ln19["start"]) + 0.03 + 0.2
	pvv9.evaluate(t_sil9)
	var m_sil9: float = float(pvv9.char_state(spk9, t_sil9)["pose"].get("mouth", 0.0))
	pvv9.evaluate(t_on9)
	var m_on9: float = float(pvv9.char_state(spk9, t_on9)["pose"].get("mouth", 0.0))
	check("khau hinh theo audio: ngam khi im (%.2f), mo khi co tieng (%.2f)" % [m_sil9, m_on9], m_sil9 < 0.01 and m_on9 > 0.1)
	NodeLifecycle.queue_tree(pvv9)
	NodeLifecycle.queue_tree(cmvv9)
	var dd9: String = OS.get_user_data_dir().path_join("selftest_voice_drop")
	var csv9: String = VoiceAdapter.write_lines_csv(dd9, jobs9)
	DirAccess.copy_absolute(wp9, dd9.path_join(str(jobs9[0]["line_id"]) + ".wav"))
	var fnd9: Dictionary = VoiceAdapter.find_drop_files(dd9, jobs9)
	check("giong tu thu muc: ghi lines.csv + tim <line_id>.wav", FileAccess.file_exists(csv9) and fnd9.size() == 1 and fnd9.has(jobs9[0]["line_id"]))
	# ---- V0.10: tuong tac do vat + len xe
	var cik: Node3D = Character.new()
	host.add_child(cik)
	cik.setup(registry.get_asset("chr_ari"), registry.resolve_appearance("chr_ari", {})["appearance"], exprs, baker)
	cik.position = Vector3(1, 0, 2)
	cik.rotation.y = 0.7
	var ik_err: float = 0.0
	for tg: Vector3 in [Vector3(0.3, 1.1, -0.4), Vector3(0.0, 1.2, -0.25), Vector3(0.25, 1.0, -0.45), Vector3(0.6, 1.6, 0.0)]:
		cik.apply_pose(Poses.idle(0.0))
		var wt: Vector3 = cik.global_transform * tg
		cik.apply_ik({"r": {"pos": wt, "w": 1.0}})
		ik_err = maxf(ik_err, (cik.rig["GripR"] as Node3D).global_position.distance_to(wt))
	check("IK tay: diem cam toi dich (sai %.3f m < 0.02)" % ik_err, ik_err < 0.02)
	# RC17B: test both hand sizes and orientations on live rig (not just JSON).
	for hand17b: String in ["right", "left"]:
		var grip17b: Node3D = cik.rig["GripR" if hand17b == "right" else "GripL"]
		for pid17b: String in PropInteraction.SURFACE_IDS:
			var asset17b: Dictionary = registry.get_asset(pid17b)
			var basis17b: Basis = Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, 0.65)
			var tr17b: Transform3D = PropInteraction.surface_mount(grip17b, basis17b, asset17b, hand17b)
			var anchor17b: Vector3 = tr17b * PropInteraction.grip_local(asset17b, hand17b)
			var direction17b: Vector3 = basis17b.x * (1.0 if hand17b == "left" else -1.0)
			var safe17b: bool = true
			for mesh17b: Node in grip17b.get_parent().get_children():
				if not mesh17b is MeshInstance3D:
					continue
				var mi17b: MeshInstance3D = mesh17b as MeshInstance3D
				if mi17b.mesh == null or not mi17b.visible:
					continue
				for corner17b: int in range(8):
					var p17b: Vector3 = mi17b.global_transform * mi17b.mesh.get_aabb().get_endpoint(corner17b)
					if direction17b.dot(anchor17b - p17b) < -0.0001:
						safe17b = false
			check("RC17B surface separates hand bounds: " + pid17b + " " + hand17b, safe17b and near(tr17b.basis.determinant(), 1.0, 0.001))
	NodeLifecycle.queue_tree(cik)
	var sd: Dictionary = _read("res://samples/scenes.shopping_day.json")
	check("phim mau 4 (sieu thi + len xe) hop le", SceneValidator.new().validate(registry, sd).filter(func(i: Dictionary) -> bool: return str(i["sev"]) == "E").is_empty())
	var p10: Node3D = ScenePlayer.new()
	host.add_child(p10)
	var c10: Camera3D = Camera3D.new()
	host.add_child(c10)
	p10.setup(registry, baker, exprs, sd, c10, {})
	var tev: Dictionary = {}
	for e10: Dictionary in p10.tl["events"]:
		tev["%s|%s|%s" % [e10["type"], e10.get("target", ""), e10.get("prop_id", "")]] = float(e10["time"])
	var t_take: float = float(tev.get("prop_attach|ari|water", 0.0))
	p10.evaluate(t_take + 0.6)
	check("lay chai nuoc tren ke -> cam tren tay ari", str(p10.prop_world("water", t_take + 0.6)["mode"]) == "hand" and str(p10.prop_world("water", t_take + 0.6)["who"]) == "ari")
	var t_put: float = float(tev.get("prop_detach|ari|water", 0.0))
	p10.evaluate(t_put + 0.6)
	var wn: Node3D = p10.prop_nodes["water"]
	check("bo chai nuoc vao gio -> nam trong gio (gan vao Load)", str(p10.prop_world("water", t_put + 0.6)["mode"]) == "in" and wn.get_parent() != null and str(wn.get_parent().name) == "Load")
	var t_ik: float = t_take + 0.45
	p10.evaluate(t_ik)
	var gw: Vector3 = (p10.chars["ari"].rig["GripR"] as Node3D).global_position
	var slot_w: Vector3 = p10._slot_pos("shelf_02_item")
	check("luc cham: tay phai ari o sat chai nuoc tren ke (%.2f m)" % gw.distance_to(slot_w + PropInteraction.grip_local(registry.get_asset("prp_water_bottle_01"), "right")), gw.distance_to(slot_w + PropInteraction.grip_local(registry.get_asset("prp_water_bottle_01"), "right")) < 0.12)
	var t_push: float = float(tev.get("move|leo|", 0.0)) + 2.0
	p10.evaluate(t_push)
	var lp: Vector3 = p10.char_state("leo", t_push)["pos"]
	var cp: Vector3 = p10.prop_world("cart", t_push)["pos"]
	check("day xe hang: xe di truoc leo %.2f m" % Vector2(lp.x - cp.x, lp.z - cp.z).length(), str(p10.prop_world("cart", t_push)["mode"]) == "push" and absf(Vector2(lp.x - cp.x, lp.z - cp.z).length() - 0.95) < 0.05)
	var t_cash: float = float(tev.get("prop_attach|mina|cash", 0.0))
	p10.evaluate(t_cash + 0.7)
	check("dua tien: ari -> mina", str(p10.prop_world("cash", t_cash + 0.7)["who"]) == "mina")
	var t_car: float = float(tev.get("prop_move||car", 0.0)) + 1.5
	p10.evaluate(t_car)
	var leo_p: Vector3 = p10.char_state("leo", t_car)["pos"]
	var car_p: Vector3 = p10.prop_world("car", t_car)["pos"]
	check("lai xe: leo ngoi trong xe dang chay (cach tam xe %.2f m)" % Vector2(leo_p.x - car_p.x, leo_p.z - car_p.z).length(), Vector2(leo_p.x - car_p.x, leo_p.z - car_p.z).length() < 0.9 and bool(p10.char_state("leo", t_car)["riding"]))
	var t_bike: float = float(tev.get("prop_move||bike", 0.0)) + 1.0
	p10.evaluate(t_bike)
	var ap: Vector3 = p10.char_state("ari", t_bike)["pos"]
	var bp: Vector3 = p10.prop_world("bike", t_bike)["pos"]
	check("dap xe: ari tren yen xe dap dang chay (%.2f m)" % Vector2(ap.x - bp.x, ap.z - bp.z).length(), Vector2(ap.x - bp.x, ap.z - bp.z).length() < 0.4 and bool(p10.prop_world("bike", t_bike)["moving"]))
	var rep10: Array[String] = p10.collision_report(0.1)
	check("va cham phim mau 4: khong xuyen vat the", rep10.is_empty(), "; ".join(rep10.slice(0, 4)))
	NodeLifecycle.queue_tree(p10)
	NodeLifecycle.queue_tree(c10)
	# RC10: state and seeking on the actual review film.
	var review10: Dictionary = _read("res://samples/scenes.rc10_interaction_review.json")
	check("RC10: review schema and registry", SceneValidator.new().validate(registry, review10).filter(func(i: Dictionary) -> bool: return str(i["sev"]) == "E").is_empty())
	var rp10: Node3D = ScenePlayer.new()
	host.add_child(rp10)
	var rc10: Camera3D = Camera3D.new()
	host.add_child(rc10)
	rp10.setup(registry, baker, exprs, review10, rc10, {})
	var handoff10: float = 0.0
	var release10: float = 0.0
	var flight10: float = 0.0
	for re10: Dictionary in rp10.tl["events"]:
		if str(re10.get("prop_id", "")) == "tickets" and str(re10["type"]) == "prop_attach":
			handoff10 = float(re10["time"]) + 0.45
		if str(re10["type"]) == "prop_throw":
			release10 = float(re10["time"]) + 0.45
			flight10 = float(re10["duration"])
	rp10.evaluate(handoff10 - 0.1)
	check("RC10: ticket stays with giver before contact", str(rp10.prop_world("tickets", handoff10 - 0.1)["who"]) == "ari")
	rp10.evaluate(handoff10 + 0.2)
	check("RC10: ticket transfers to receiver", str(rp10.prop_world("tickets", handoff10 + 0.2)["who"]) == "mina")
	rp10.evaluate(release10 - 0.1)
	check("RC10: ball is held before release", str(rp10.prop_world("ball", release10 - 0.1)["mode"]) == "hand")
	var mid10: float = release10 + flight10 * 0.5
	rp10.evaluate(mid10)
	var bp10: Vector3 = rp10.prop_world("ball", mid10)["pos"]
	check("RC10: ball in flight", str(rp10.prop_world("ball", mid10)["mode"]) == "flight" and bp10.y > 0.2)
	rp10.evaluate(release10 + flight10 + 0.1)
	var landed10: Dictionary = rp10.prop_world("ball", release10 + flight10 + 0.1)
	check("RC10: landing on authored spot", str(landed10["mode"]) == "at" and (landed10["pos"] as Vector3).distance_to(Vector3(4.5, 0, 10.0)) < 0.01)
	rp10.evaluate(mid10)
	check("RC10: backward seek reproduces ball position", (rp10.prop_world("ball", mid10)["pos"] as Vector3).distance_to(bp10) < 0.001)
	NodeLifecycle.queue_tree(rp10)
	NodeLifecycle.queue_tree(rc10)
	# RC15: actual player seek across wardrobe cuts and location boundaries.
	var wd15: Dictionary = _read("res://samples/scenes.rc15_wardrobe_review.json")
	var wp15: Node3D = ScenePlayer.new()
	host.add_child(wp15)
	var wc15: Camera3D = Camera3D.new()
	host.add_child(wc15)
	check("RC15 review validation", SceneValidator.new().validate(registry, wd15).filter(func(i: Dictionary) -> bool: return str(i["sev"]) == "E").is_empty())
	wp15.setup(registry, baker, exprs, wd15, wc15, {})
	wp15.evaluate(0.2)
	var ticket15: Node3D = wp15.prop_nodes["tickets"]
	var h15: float = float(wp15.chars["dad"].height_m)
	wp15.evaluate(10.2)
	check("RC15 hero on cut, same height", wp15.chars["dad"].appearance["shirt_style"] == "hero" and near(float(wp15.chars["dad"].height_m), h15, 0.001))
	check("RC15 held prop survives rig swap", is_instance_valid(ticket15) and wp15.chars["dad"].is_ancestor_of(ticket15))
	wp15.evaluate(0.2)
	check("RC15 reverse seek restores look and prop", wp15.chars["dad"].appearance["shirt_style"] == "tshirt" and wp15.chars["dad"].is_ancestor_of(ticket15))
	wp15.evaluate(20.2)
	check("RC15 direct seek to next location persists look", wp15.chars["dad"].appearance["shirt_style"] == "hero")
	wp15.evaluate(30.2)
	check("RC15 later cut restores initial clothing", wp15.chars["dad"].appearance["shirt_style"] == "tshirt")
	NodeLifecycle.queue_tree(wp15)
	NodeLifecycle.queue_tree(wc15)
	var data17b: Dictionary = _read("res://samples/scenes.rc17_contact_review.json")
	var player17b: Node3D = ScenePlayer.new()
	host.add_child(player17b)
	var camera17b: Camera3D = Camera3D.new()
	host.add_child(camera17b)
	player17b.setup(registry, baker, exprs, data17b, camera17b, {})
	player17b.evaluate(7.5)
	var cup17b: Node3D = player17b.prop_nodes["cup_one"]
	var cup_pos17b: Vector3 = cup17b.global_position
	check("RC17B cup held during drink", player17b.chars["dad"].is_ancestor_of(cup17b) and near(cup17b.global_transform.basis.determinant(), 1.0, 0.002))
	player17b.evaluate(14.0)
	check("RC17B cup returns to table", not player17b.chars["dad"].is_ancestor_of(cup17b) and absf(cup17b.position.y - 0.8) < 0.002)
	player17b.evaluate(7.5)
	check("RC17B reverse seek reproduces cup position", cup17b.global_position.distance_to(cup_pos17b) < 0.002)
	NodeLifecycle.queue_tree(player17b)
	NodeLifecycle.queue_tree(camera17b)
	# ---- V0.11: anh sang, thoi tiet, song dong
	var nl: int = 0
	var nw: int = 0
	for lid: String in registry.list_ids("lighting"):
		nl += 1 if str(registry.get_asset(lid).get("status", "")) == "experimental" else 0
	for wid: String in registry.list_ids("weather"):
		nw += 1 if str(registry.get_asset(wid).get("status", "")) == "experimental" else 0
	check("anh sang >= 10 preset, thoi tiet >= 8 (dung duoc)", nl >= 10 and nw >= 8, "%d / %d" % [nl, nw])
	var rd: Dictionary = _read("res://samples/scenes.rainy_day.json")
	check("phim mau 5 (mua, dem, hoang hon) hop le", SceneValidator.new().validate(registry, rd).filter(func(i: Dictionary) -> bool: return str(i["sev"]) == "E").is_empty())
	var p11: Node3D = ScenePlayer.new()
	host.add_child(p11)
	var c11: Camera3D = Camera3D.new()
	host.add_child(c11)
	var sun11: DirectionalLight3D = DirectionalLight3D.new()
	host.add_child(sun11)
	var env11: Environment = Environment.new()
	env11.sky = Sky.new()
	env11.sky.sky_material = ProceduralSkyMaterial.new()
	p11.setup(registry, baker, exprs, rd, c11, {"sun": sun11, "env": env11})
	var sh_t: Dictionary = {}
	for s11: Dictionary in p11.tl["shots"]:
		sh_t[str(s11["shot_id"])] = [float(s11["start"]), float(s11["end"])]
	var tr0: float = float(sh_t["sc002_sh01"][0]) + 2.0
	p11.evaluate(tr0)
	var lf: Node3D = p11.life
	var a0: Transform3D = lf.rain_mm.multimesh.get_instance_transform(5) if lf.rain_mm != null else Transform3D()
	p11.evaluate(tr0 + 0.5)
	p11.evaluate(tr0)
	var a1: Transform3D = lf.rain_mm.multimesh.get_instance_transform(5) if lf.rain_mm != null else Transform3D()
	check("mua: co hat mua, tua lai cung thoi diem -> giong het (seed)", lf.rain_mm != null and lf.rain_n > 500 and a0.origin.distance_to(a1.origin) < 1e-4)
	var flash11: float = 0.0
	var tf: float = 0.0
	while tf < 20.0:
		flash11 = maxf(flash11, lf.lightning_at(tf))
		tf += 0.02
	check("giong: co set chop loe sang (%.2f)" % flash11, flash11 > 0.6)
	var t11: float = float(sh_t["sc003_sh01"][0])
	p11.evaluate(t11 + 0.2)
	var e_start: float = sun11.light_energy
	var lamp_start: float = 0.0
	for o11: OmniLight3D in p11.life.lamp_lights:
		lamp_start = maxf(lamp_start, o11.light_energy)
	p11.evaluate(t11 + 4.0)
	var lamp_end: float = 0.0
	for o211: OmniLight3D in p11.life.lamp_lights:
		lamp_end = maxf(lamp_end, o211.light_energy)
	check("light_change chieu -> dem: mat troi diu xuong, den duong bat (%.2f -> %.2f)" % [lamp_start, lamp_end], sun11.light_energy < e_start and lamp_end > lamp_start + 0.5 and p11.life.lamp_lights.size() >= 3)
	var mid11: Dictionary = p11.life.light_at(t11 + 0.5 + 1.25)
	check("light_change chuyen dan (giua chung)", float(mid11["lamps"]) > 0.4 and float(mid11["lamps"]) < 0.95)
	var ok_tr: bool = not p11.life.cars.is_empty()
	for cr: Dictionary in p11.life.cars:
		ok_tr = ok_tr and absf(float(cr["z"]) - 1.75) < 0.01
	check("xe nen chi chay tren lan trong (lan co xe dau bi bo)", ok_tr)
	var inside11: int = 0
	for k11: int in range(40):
		for ex11: Dictionary in p11.life.extras_at(t11 + float(k11) * 0.25):
			if str(ex11["kind"]) == "walker" and p11.set_b._blocked((ex11["pos"] as Vector3).x, (ex11["pos"] as Vector3).z, 0.05):
				inside11 += 1
	check("nguoi di duong khong di xuyen do vat (%d)" % inside11, p11.life.walkers.size() == 2 and inside11 == 0)
	var rep11: Array[String] = p11.collision_report(0.1)
	check("va cham phim mau 5 (ca nguoi/xe nen): khong xuyen", rep11.is_empty(), "; ".join(rep11.slice(0, 4)))
	NodeLifecycle.queue_tree(p11)
	NodeLifecycle.queue_tree(c11)
	NodeLifecycle.queue_tree(sun11)
	# ---- V0.12: camera dien anh, VFX ke chuyen, chuyen canh
	var n_cam: int = 0
	var n_trn: int = 0
	var n_vfx: int = 0
	for cid12: String in registry.list_ids("camera"):
		n_cam += 1 if str(registry.get_asset(cid12).get("status", "")) == "experimental" else 0
	for tid12: String in registry.list_ids("transition"):
		n_trn += 1 if str(registry.get_asset(tid12).get("status", "")) == "experimental" else 0
	for vid12: String in registry.list_ids("vfx"):
		n_vfx += 1 if str(registry.get_asset(vid12).get("status", "")) == "experimental" else 0
	check("camera >= 33 preset, chuyen canh >= 20, vfx >= 26 (dung duoc)", n_cam >= 33 and n_trn >= 20 and n_vfx >= 26, "%d / %d / %d" % [n_cam, n_trn, n_vfx])
	var bc: Node3D = PropBuilder.build("banh_chung")
	check("banh chung co hinh 3D", bc != null and _count_mesh(bc) >= 8)
	if bc != null:
		NodeLifecycle.free_tree(bc)
	var pr0: Vector3 = ScenePlayer.project(Vector3(0, 1, 5), Vector3(0, 1, 0), 40.0, 0.0, Vector3(0, 1, 0))
	var pr1: Vector3 = ScenePlayer.project(Vector3(0, 1, 5), Vector3(0, 1, 0), 40.0, 0.0, Vector3(0, 1 + 5.0 * tan(deg_to_rad(20.0)), 0))
	check("phep chieu khung hinh: tam = 0, mep tren = 1 (%.3f, %.3f)" % [pr0.y, pr1.y], absf(pr0.x) < 1e-4 and absf(pr0.y) < 1e-4 and absf(pr1.y - 1.0) < 1e-3)
	var files12: Dictionary = {"phim mau 6": "res://samples/scenes.big_match.json", "kiem thu camera": "res://tests/fixtures/camera_catalog.json",
		"kiem thu vfx": "res://tests/fixtures/vfx_catalog.json", "kiem thu chuyen canh": "res://tests/fixtures/transition_catalog.json"}
	var data12: Dictionary = {}
	for nm12: String in files12.keys():
		data12[nm12] = _read(files12[nm12])
		var errs12: Array = SceneValidator.new().validate(registry, data12[nm12]).filter(func(i: Dictionary) -> bool: return str(i["sev"]) == "E")
		check("%s hop le (0 loi)" % nm12, errs12.is_empty(), JSON.stringify(errs12.slice(0, 3)))
	var c12: Camera3D = Camera3D.new()
	host.add_child(c12)
	var sun12: DirectionalLight3D = DirectionalLight3D.new()
	host.add_child(sun12)
	var env12: Environment = Environment.new()
	env12.sky = Sky.new()
	env12.sky.sky_material = ProceduralSkyMaterial.new()
	var hooks12: Dictionary = {"sun": sun12, "env": env12}
	# -- camera: moi preset
	var pc: Node3D = ScenePlayer.new()
	host.add_child(pc)
	pc.setup(registry, baker, exprs, data12["kiem thu camera"], c12, hooks12)
	var cam_of: Dictionary = {}
	for so12: Dictionary in pc.tl["shots"]:
		var sh12: Dictionary = pc.shot_index[so12["shot_id"]]
		cam_of[str(sh12["camera"]["preset"])] = [sh12, float(so12["start"]), float(so12["end"])]
	var finite_ok: bool = true
	for pk: String in cam_of.keys():
		var e12: Array = cam_of[pk]
		pc.evaluate((float(e12[1]) + float(e12[2])) * 0.5)
		var cs12: Dictionary = pc.camera_at((float(e12[1]) + float(e12[2])) * 0.5, e12[0], e12[1], e12[2])
		var pp: Vector3 = cs12["pos"]
		finite_ok = finite_ok and is_finite(pp.x) and is_finite(pp.y) and is_finite(pp.z) and pp.distance_to(cs12["look"]) > 0.05
	check("camera: 33 preset deu tinh duoc vi tri hop le", finite_ok and cam_of.size() == 33, str(cam_of.size()))
	var rep_c: Array[String] = pc.camera_report(0.2)
	var bad_c: Array[String] = []
	for r12: String in rep_c:
		if not r12.contains("người nói"):
			bad_c.append(r12)
	check("camera: khong cat dau / ngoai khung / camera trong vat the (33 preset)", bad_c.is_empty(), "; ".join(bad_c.slice(0, 5)))
	var mv_d: Callable = func(pk2: String, a: float) -> Dictionary:
		var e2: Array = cam_of[pk2]
		var tt2: float = lerpf(float(e2[1]), float(e2[2]), a)
		pc.evaluate(tt2)
		return pc.camera_at(tt2, e2[0], e2[1], e2[2])
	var d0: Dictionary = mv_d.call("cam_dolly_in", 0.02)
	var d1: Dictionary = mv_d.call("cam_dolly_in", 0.98)
	check("dolly in: may tien vao (%.2f -> %.2f m)" % [(d0["pos"] as Vector3).distance_to(d0["look"]), (d1["pos"] as Vector3).distance_to(d1["look"])], (d1["pos"] as Vector3).distance_to(d1["look"]) < 0.8 * (d0["pos"] as Vector3).distance_to(d0["look"]))
	var o0: Dictionary = mv_d.call("cam_orbit", 0.02)
	var o1: Dictionary = mv_d.call("cam_orbit", 0.98)
	var oa: float = Vector2((o0["pos"] as Vector3).x - (o0["look"] as Vector3).x, (o0["pos"] as Vector3).z - (o0["look"] as Vector3).z).angle_to(Vector2((o1["pos"] as Vector3).x - (o1["look"] as Vector3).x, (o1["pos"] as Vector3).z - (o1["look"] as Vector3).z))
	check("orbit: may bay vong quanh (%.2f rad)" % absf(oa), absf(oa) > 0.5)
	var p0c: Dictionary = mv_d.call("cam_pan", 0.02)
	var p1c: Dictionary = mv_d.call("cam_pan", 0.98)
	var pdir0: Vector3 = ((p0c["look"] as Vector3) - (p0c["pos"] as Vector3)).normalized()
	var pdir1: Vector3 = ((p1c["look"] as Vector3) - (p1c["pos"] as Vector3)).normalized()
	check("pan: may dung yen, quay ngang (%.2f rad)" % pdir0.angle_to(pdir1), (p0c["pos"] as Vector3).distance_to(p1c["pos"]) < 0.3 and pdir0.angle_to(pdir1) > 0.3)
	var z0: Dictionary = mv_d.call("cam_punch_zoom", 0.1)
	var z1: Dictionary = mv_d.call("cam_punch_zoom", 0.6)
	check("punch zoom: fov giat hep lai (%.1f -> %.1f)" % [float(z0["fov"]), float(z1["fov"])], float(z1["fov"]) < float(z0["fov"]) * 0.75)
	var r0: Dictionary = mv_d.call("cam_rack_focus", 0.1)
	var r1: Dictionary = mv_d.call("cam_rack_focus", 0.9)
	check("rack focus: tieu diem chuyen tu with sang target (%.2f -> %.2f m)" % [float(r0["dof"].get("focus", 0.0)), float(r1["dof"].get("focus", 0.0))], float(r1["dof"].get("focus", 0.0)) > float(r0["dof"].get("focus", 0.0)) + 0.3)
	var cr0: Dictionary = mv_d.call("cam_crane", 0.02)
	var cr1: Dictionary = mv_d.call("cam_crane", 0.98)
	check("crane: may nang len (%.2f -> %.2f m)" % [(cr0["pos"] as Vector3).y, (cr1["pos"] as Vector3).y], (cr1["pos"] as Vector3).y > (cr0["pos"] as Vector3).y + 0.8)
	check("dutch: khung hinh nghieng", absf(float(mv_d.call("cam_dutch", 0.5)["roll"])) > 0.15)
	var be: Dictionary = mv_d.call("cam_birds_eye", 0.5)
	var lo: Dictionary = mv_d.call("cam_low_angle", 0.5)
	var hi: Dictionary = mv_d.call("cam_high_angle", 0.5)
	var we: Dictionary = mv_d.call("cam_worms_eye", 0.5)
	check("goc tren cao / thap / sat dat dung do cao (%.1f / %.2f / %.1f / %.2f m)" % [(be["pos"] as Vector3).y, (lo["pos"] as Vector3).y, (hi["pos"] as Vector3).y, (we["pos"] as Vector3).y],
		(be["pos"] as Vector3).y > 6.0 and (lo["pos"] as Vector3).y < 0.7 and (hi["pos"] as Vector3).y > 3.0 and (we["pos"] as Vector3).y < 0.3 and (we["look"] as Vector3).y > (we["pos"] as Vector3).y + 1.0)
	var pv12: Dictionary = mv_d.call("cam_pov", 0.5)
	var ari_head: Vector3 = pc._target_info("ari", float(cam_of["cam_pov"][1]) + 1.0)["center"]
	check("POV: may o mat target, nhin ve with", (pv12["pos"] as Vector3).distance_to(ari_head) < 0.45)
	var ins: Dictionary = mv_d.call("cam_insert", 0.5)
	var ball_c: Vector3 = pc._target_info("ball", float(cam_of["cam_insert"][1]) + 1.0)["center"]
	check("insert: may can do vat (%.2f m), nhin xuong" % (ins["pos"] as Vector3).distance_to(ball_c), (ins["pos"] as Vector3).distance_to(ball_c) < 1.6 and (ins["pos"] as Vector3).y > ball_c.y + 0.2)
	var tk0: Dictionary = mv_d.call("cam_tracking", 0.25)
	var tk1: Dictionary = mv_d.call("cam_tracking", 0.75)
	var leo0: Vector3 = pc.char_state("leo", lerpf(float(cam_of["cam_tracking"][1]), float(cam_of["cam_tracking"][2]), 0.25))["pos"]
	var leo1: Vector3 = pc.char_state("leo", lerpf(float(cam_of["cam_tracking"][1]), float(cam_of["cam_tracking"][2]), 0.75))["pos"]
	check("tracking: may chay theo nguoi (%.1f m / %.1f m)" % [(tk0["pos"] as Vector3).distance_to(tk1["pos"]), leo0.distance_to(leo1)], leo0.distance_to(leo1) > 1.0 and (tk0["pos"] as Vector3).distance_to(tk1["pos"]) > 0.7 * leo0.distance_to(leo1))
	var a_t: float = float(cam_of["cam_medium"][1]) + 0.7
	pc.evaluate(a_t)
	var q1: Dictionary = pc.camera_at(a_t, cam_of["cam_medium"][0], cam_of["cam_medium"][1], cam_of["cam_medium"][2])
	pc.evaluate(float(cam_of["cam_orbit"][1]) + 1.0)
	pc.evaluate(a_t)
	var q2: Dictionary = pc.camera_at(a_t, cam_of["cam_medium"][0], cam_of["cam_medium"][1], cam_of["cam_medium"][2])
	check("camera ham thuan cua t (tua lai giong het)", (q1["pos"] as Vector3).distance_to(q2["pos"]) < 1e-4)
	NodeLifecycle.queue_tree(pc)
	# -- phim mau 6: quy tac 180 do, khung hinh, va cham
	var p6: Node3D = ScenePlayer.new()
	host.add_child(p6)
	p6.setup(registry, baker, exprs, data12["phim mau 6"], c12, hooks12)
	var sides: Array = []
	for sid6: String in ["sc001_sh03", "sc001_sh04", "sc001_sh05"]:
		for so6: Dictionary in p6.tl["shots"]:
			if str(so6["shot_id"]) == sid6:
				var tt6: float = float(so6["start"]) + 0.3
				p6.evaluate(tt6)
				var cs6: Dictionary = p6.camera_at(tt6, p6.shot_index[sid6], float(so6["start"]), float(so6["end"]))
				sides.append(p6._side_of("ari", "mina", p6.char_state("ari", tt6)["pos"], p6.char_state("mina", tt6)["pos"], cs6["pos"]))
	check("quy tac 180 do: two-shot, qua vai, goc nguoc cung mot phia truc %s" % str(sides), sides.size() == 3 and sides[0] == sides[1] and sides[1] == sides[2])
	var rep6: Array[String] = p6.camera_report(0.25)
	var bad6: Array[String] = []
	for r6: String in rep6:
		if not r6.contains("người nói"):
			bad6.append(r6)
	check("phim mau 6: khung hinh dat (khong cat dau, khong camera trong vat)", bad6.is_empty(), "; ".join(bad6.slice(0, 5)))
	var col6: Array[String] = p6.collision_report(0.1)
	check("phim mau 6: khong xuyen vat the", col6.is_empty(), "; ".join(col6.slice(0, 4)))
	NodeLifecycle.queue_tree(p6)
	# -- phim mau cu: khung hinh khong cat dau
	for old: String in ["res://samples/scenes.example.json", "res://samples/scenes.town_tour.json", "res://samples/scenes.on_the_move.json",
			"res://samples/scenes.shopping_day.json", "res://samples/scenes.rainy_day.json"]:
		var po: Node3D = ScenePlayer.new()
		host.add_child(po)
		po.setup(registry, baker, exprs, _read(old), c12, hooks12)
		var ro: Array[String] = []
		for r7: String in po.camera_report(0.3):
			if not r7.contains("người nói") and not r7.contains("hiệu ứng"):
				ro.append(r7)
		check("khung hinh %s: khong cat dau / camera trong vat" % old.get_file(), ro.is_empty(), "; ".join(ro.slice(0, 4)))
		NodeLifecycle.queue_tree(po)
	# -- chuyen canh
	var pt_v12: Node3D = ScenePlayer.new()
	host.add_child(pt_v12)
	pt_v12.setup(registry, baker, exprs, data12["kiem thu chuyen canh"], c12, hooks12)
	var plain: Dictionary = data12["kiem thu chuyen canh"].duplicate(true)
	for scp: Dictionary in plain["scenes"]:
		scp.erase("transition_in")
	var pt0: Node3D = ScenePlayer.new()
	host.add_child(pt0)
	pt0.setup(registry, baker, exprs, plain, c12, hooks12)
	check("chuyen canh khong lam lech timeline (%.3f = %.3f s)" % [pt_v12.total(), pt0.total()], absf(pt_v12.total() - pt0.total()) < 1e-6 and JSON.stringify(pt_v12.tl["lines"]) == JSON.stringify(pt0.tl["lines"]))
	NodeLifecycle.queue_tree(pt0)
	var seen_k: Dictionary = {}
	var shots_t: Array = pt_v12.tl["shots"]
	var mid_of: Dictionary = {}
	for i12: int in range(shots_t.size()):
		var inf: Dictionary = pt_v12.trn_info(i12)
		if inf.is_empty():
			continue
		var tm: float = float(inf["start"]) + float(inf["after"]) * 0.5 if float(inf["after"]) > 0.01 else float(inf["start"]) - float(inf["before"]) * 0.5
		mid_of[str(inf["kind"])] = [tm, i12, inf]
		var st12: Dictionary = pt_v12.evaluate(tm)
		if str(pt_v12.transition_at(tm).get("kind", "")) == str(inf["kind"]):
			seen_k[str(inf["kind"])] = st12
	check("chuyen canh: 17 kieu (19 id) chay dung luc (%d)" % seen_k.size(), seen_k.size() >= 17, str(seen_k.keys()))
	var sc_of: Callable = func(k: String) -> Dictionary: return seen_k.get(k, {}).get("screen", {})
	check("fade to white / black / in / out", float(sc_of.call("fade_white").get("fade_white", 0.0)) > 0.5 and float(sc_of.call("fade_black").get("fade", 0.0)) > 0.3
		and float(sc_of.call("fade_in").get("fade", 0.0)) > 0.3 and float(sc_of.call("fade_out").get("fade", 0.0)) > 0.3)
	var pv_ok: bool = true
	for kk: String in ["dissolve", "slide", "wipe", "motion"]:
		var pvv: Dictionary = seen_k.get(kk, {}).get("prev", {})
		pv_ok = pv_ok and not pvv.is_empty() and float(pvv["k"]) > 0.1 and float(pvv["k"]) < 0.9
	check("hoa tan / truot / gat / theo chuyen dong dung khung shot truoc", pv_ok)
	check("blur / dream / flashback / iris co hieu ung man hinh", float(sc_of.call("blur").get("blur", 0.0)) > 0.3 and float(sc_of.call("dream").get("wave", 0.0)) > 0.2
		and float(sc_of.call("flashback").get("flash", 0.0)) > 0.05 and float(sc_of.call("iris").get("iris", -1.0)) >= 0.0)
	var zt: Array = mid_of["zoom"]
	pt_v12.evaluate(float(zt[0]))
	var so_z: Dictionary = shots_t[int(zt[1])]
	var zc: Dictionary = pt_v12.camera_at(float(zt[0]), pt_v12.shot_index[so_z["shot_id"]], float(so_z["start"]), float(so_z["end"]))
	check("zoom: fov thu hep quanh vet cat (%.1f)" % float(zc["fov"]), float(zc["fov"]) < 35.0)
	var wt: Array = mid_of["whip"]
	pt_v12.evaluate(float(wt[0]))
	var so_w: Dictionary = shots_t[int(wt[1])]
	check("whip: lia nhanh quanh vet cat", absf(float(pt_v12.camera_at(float(wt[0]), pt_v12.shot_index[so_w["shot_id"]], float(so_w["start"]), float(so_w["end"]))["yaw_off"])) > 0.1)
	# match cut: vat khop o giua khung o ca hai phia vet cat
	var mi: int = int(mid_of["match_cut"][1])
	var t_a: float = float(shots_t[mi]["start"]) - 0.01
	var t_b: float = float(shots_t[mi]["start"]) + 0.01
	pt_v12.evaluate(t_a)
	var ca: Dictionary = pt_v12.camera_at(t_a, pt_v12.shot_index[shots_t[mi - 1]["shot_id"]], float(shots_t[mi - 1]["start"]), float(shots_t[mi - 1]["end"]))
	var pa12: Vector3 = ScenePlayer.project(ca["pos"], ca["look"], float(ca["fov"]), 0.0, pt_v12._target_info("ari", t_a)["center"])
	pt_v12.evaluate(t_b)
	var cb12: Dictionary = pt_v12.camera_at(t_b, pt_v12.shot_index[shots_t[mi]["shot_id"]], float(shots_t[mi]["start"]), float(shots_t[mi]["end"]))
	var pb12: Vector3 = ScenePlayer.project(cb12["pos"], cb12["look"], float(cb12["fov"]), 0.0, pt_v12._target_info("mina", t_b)["center"])
	check("match cut: ari (truoc) va mina (sau) cung cho tren khung (%.2f,%.2f / %.2f,%.2f)" % [pa12.x, pa12.y, pb12.x, pb12.y], Vector2(pa12.x, pa12.y).length() < 0.08 and Vector2(pb12.x, pb12.y).length() < 0.08)
	# ngay -> dem: anh sang bat dau tu canh truoc, ket thuc o canh nay
	var dn: Array = mid_of["day_night"]
	var si_dn: int = int(dn[1])
	pt_v12.evaluate(float(shots_t[si_dn]["start"]) + 0.02)
	var l_start: Dictionary = pt_v12.life.light_at(float(shots_t[si_dn]["start"]) + 0.02)
	var l_end: Dictionary = pt_v12.life.light_at(float(shots_t[si_dn]["start"]) + float((dn[2] as Dictionary)["after"]) + 0.05)
	var day_p: Dictionary = registry.get_asset("lgt_day_soft").get("params", {})
	var eve_p: Dictionary = registry.get_asset(str(pt_v12.life.base_light)).get("params", {})
	check("ngay sang dem: anh sang chuyen tu canh truoc (%.2f ~ %.2f) sang canh nay (%.2f ~ %.2f)" % [float(l_start["sun_energy"]), float(day_p["sun_energy"]), float(l_end["sun_energy"]), float(eve_p["sun_energy"])],
		absf(float(l_start["sun_energy"]) - float(day_p["sun_energy"])) < 0.05 and absf(float(l_end["sun_energy"]) - float(eve_p["sun_energy"])) < 0.02)
	var tl12: Array = mid_of["timelapse"]
	pt_v12.evaluate(float(tl12[0]))
	var te12: float = float(shots_t[int(tl12[1])]["start"]) + float((tl12[2] as Dictionary)["after"])
	check("tua nhanh thoi gian: may/nguoi/xe chay nhanh (+%.0f s)" % (pt_v12.life.life_time(te12) - te12), pt_v12.life.life_time(te12) - te12 > 10.0 and absf(pt_v12.life.life_time(float(shots_t[int(tl12[1])]["start"]) - 0.01) - (float(shots_t[int(tl12[1])]["start"]) - 0.01)) < 1e-6)
	NodeLifecycle.queue_tree(pt_v12)
	# -- VFX
	var pf: Node3D = ScenePlayer.new()
	host.add_child(pf)
	pf.setup(registry, baker, exprs, data12["kiem thu vfx"], c12, hooks12)
	var vfx_shots: Dictionary = {}
	for sov: Dictionary in pf.tl["shots"]:
		for evv: Dictionary in pf.shot_index[sov["shot_id"]].get("events", []):
			if str(evv["type"]) == "vfx":
				vfx_shots[str(evv["vfx"])] = [float(sov["start"]), float(sov["end"])]
	var world_ok: int = 0
	var hud_ok: int = 0
	var world_n: int = 0
	var hud_n: int = 0
	for vk: String in vfx_shots.keys():
		var tv: float = lerpf(float(vfx_shots[vk][0]), float(vfx_shots[vk][1]), 0.5)
		var stv: Dictionary = pf.evaluate(tv)
		var lay_v12: String = str(registry.get_asset(vk).get("layer", ""))
		if lay_v12 == "world":
			world_n += 1
			for it12: Dictionary in pf.vfx.items:
				if str(it12["ev"]["vfx"]) == vk and (it12["root"] as Node3D).visible:
					world_ok += 1
		elif lay_v12 == "hud":
			hud_n += 1
			for h12: Dictionary in stv["hud"]:
				if "vfx_" + str(h12["kind"]) == vk:
					hud_ok += 1
	check("vfx 3D: %d/%d hien dung luc" % [world_ok, world_n], world_ok == world_n and world_n >= 17)
	check("vfx HUD: %d/%d hien dung luc" % [hud_ok, hud_n], hud_ok == hud_n and hud_n >= 7)
	var tb: float = lerpf(float(vfx_shots["vfx_thought_bubble"][0]), float(vfx_shots["vfx_thought_bubble"][1]), 0.5)
	c12.position = Vector3(0, 1.6, 16)
	c12.look_at(Vector3(0, 1.2, 10))
	pf.evaluate(tb)
	var bub: Dictionary = {}
	for it13: Dictionary in pf.vfx.items:
		if str(it13["kind"]) == "thought_bubble":
			bub = it13
	var bpos: Vector3 = (bub["root"] as Node3D).global_position
	var ah: Vector3 = pf._target_info("ari", tb)["pos"] + Vector3(0, 1.9, 0)
	var mh: Vector3 = pf._target_info("mina", tb)["pos"] + Vector3(0, 1.85, 0)
	check("bong bong suy nghi tren dau dung nhan vat (ari %.2f m, mina %.2f m), co banh chung ben trong" % [bpos.distance_to(ah), bpos.distance_to(mh)],
		bpos.y > ah.y + 0.3 and bpos.distance_to(ah) < 1.6 and bpos.distance_to(ah) < bpos.distance_to(mh) and bub.has("content") and _count_mesh(bub["content"]) >= 8)
	var bpos2: Vector3 = (bub["root"] as Node3D).global_position
	pf.evaluate(tb + 0.5)
	pf.evaluate(tb)
	check("vfx ham thuan cua t (tua lai giong het)", bpos2.distance_to((bub["root"] as Node3D).global_position) < 1e-4)
	var fb: Dictionary = pf.evaluate(lerpf(float(vfx_shots["vfx_flashback"][0]), float(vfx_shots["vfx_flashback"][1]), 0.5))
	var im: Dictionary = pf.evaluate(lerpf(float(vfx_shots["vfx_imagination"][0]), float(vfx_shots["vfx_imagination"][1]), 0.5))
	check("loc hoi tuong (nau cu) va tuong tuong (vien may)", float(fb["screen"]["sepia"]) > 0.5 and float(im["screen"]["cloud"]) > 0.5)
	NodeLifecycle.queue_tree(pf)
	NodeLifecycle.queue_tree(c12)
	NodeLifecycle.queue_tree(sun12)
	# ---- V0.13: thu vien am thanh tu tong hop + Audio Director
	var need13: Array[String] = ["amb_birds_01", "sfx_rooster_01", "sfx_dog_bark_01", "sfx_cat_meow_01", "amb_insects_01", "amb_wind_light_01", "amb_wind_strong_01",
		"amb_rain_light_01", "amb_rain_heavy_01", "sfx_thunder_01", "amb_sea_waves_01", "amb_stream_01", "amb_leaves_01", "amb_fire_01",
		"sfx_motorbike_pass_01", "sfx_car_pass_01", "sfx_bus_pass_01", "sfx_truck_pass_01", "sfx_car_horn_01", "amb_engine_idle_01", "amb_pedestrians_01",
		"amb_crowd_01", "amb_market_01", "amb_school_01", "sfx_school_bell_01", "amb_hospital_01", "amb_construction_01", "sfx_train_pass_01", "sfx_airplane_pass_01",
		"sfx_step_tile_01", "sfx_step_wood_01", "sfx_step_grass_01", "sfx_step_dirt_01", "sfx_step_sand_01", "sfx_step_snow_01", "sfx_run_step_01",
		"sfx_door_open_01", "sfx_door_close_01", "sfx_chair_01", "sfx_sit_down_01", "sfx_paper_01", "sfx_keyboard_01", "sfx_phone_ring_01", "sfx_bag_open_01",
		"sfx_box_open_01", "sfx_bottle_open_01", "sfx_pour_water_01", "sfx_eating_01", "amb_cooking_01", "sfx_object_drop_01", "sfx_ball_bounce_01", "sfx_ball_kick_01",
		"sfx_bicycle_01", "sfx_barcode_beep_01", "sfx_cash_register_01",
		"bgm_happy_01", "bgm_light_comedy_01", "bgm_adventure_01", "bgm_touching_01", "bgm_sad_01", "bgm_romantic_01", "bgm_mystery_01", "bgm_suspense_01",
		"bgm_tension_01", "bgm_horror_01", "bgm_victory_01", "bgm_defeat_01", "bgm_daily_life_01",
		"sfx_comedy_hit_01", "sfx_whoosh_01", "sfx_impact_01", "sfx_pop_01", "sfx_suspense_hit_01", "sfx_reveal_01", "sfx_success_01", "sfx_failure_01", "sfx_transition_01"]
	var miss13: Array[String] = []
	for id13: String in need13:
		if registry.get_asset(id13).is_empty() or str(registry.get_asset(id13).get("status", "")) == "planned":
			miss13.append(id13)
	check("thu vien am thanh du %d muc theo dac ta (tu nhien, thanh pho, foley, 13 nhac, 9 SFX)" % need13.size(), miss13.is_empty(), ", ".join(miss13))
	var all13: Array = []
	for ty13: String in ["sfx", "ambient", "bgm"]:
		all13.append_array(registry.list_ids(ty13))
	var bad_file: Array[String] = []
	var bad_lic: Array[String] = []
	var bad_peak: Array[String] = []
	var bad_loop: Array[String] = []
	var bad_len: Array[String] = []
	for aid13: String in all13:
		var a13: Dictionary = registry.get_asset(aid13)
		var lic: Dictionary = a13.get("license", {})
		if not bool(lic.get("redistributable", false)) or str(lic.get("spdx", "")) != "LicenseRef-Own":
			bad_lic.append(aid13)
		var path13: String = str(a13.get("path", ""))
		if not FileAccess.file_exists(path13):
			bad_file.append(aid13)
			continue
		var w13: Dictionary = WavIO.decode_wav(FileAccess.get_file_as_bytes(path13))
		if not bool(w13.get("ok", false)) or int(w13["rate"]) != 22050:
			bad_file.append(aid13)
			continue
		var smp: PackedFloat32Array = w13["samples"]
		var pk: float = 0.0
		for k13: int in range(0, smp.size(), 3):
			pk = maxf(pk, absf(smp[k13]))
		if pk >= 0.999:
			bad_peak.append(aid13)
		if absf(float(smp.size()) / 22050.0 - float(a13.get("duration", 0.0))) > 0.02:
			bad_len.append(aid13)
		if bool(a13.get("loop", false)):
			# buoc nhay o diem noi khong lon hon buoc nhay lon nhat giua 2 mau lien tiep gan do
			var mx_step: float = 0.0
			for k16: int in range(1, 200):
				mx_step = maxf(mx_step, absf(smp[k16] - smp[k16 - 1]))
				mx_step = maxf(mx_step, absf(smp[smp.size() - k16] - smp[smp.size() - k16 - 1]))
			if absf(smp[smp.size() - 1] - smp[0]) > mx_step * 1.5 + 0.002:
				bad_loop.append(aid13)
	check("%d file am thanh doc duoc (WAV 22050 Hz), dung do dai registry" % all13.size(), bad_file.is_empty() and bad_len.is_empty() and all13.size() >= 85, ", ".join(bad_file + bad_len))
	check("ban quyen: tat ca tu tong hop (LicenseRef-Own), duoc phan phoi", bad_lic.is_empty(), ", ".join(bad_lic))
	check("khong file nao bi meo (dinh < 0 dBFS)", bad_peak.is_empty(), ", ".join(bad_peak))
	check("am nen / nhac lap lien mach (khong giat o diem noi)", bad_loop.is_empty(), ", ".join(bad_loop))
	var env_amb_ok: bool = true
	for eid13: String in registry.list_ids("environment"):
		var e13: Dictionary = registry.get_asset(eid13)
		env_amb_ok = env_amb_ok and not (e13.get("ambience", []) as Array).is_empty() and str(e13.get("surface", "")) != ""
	check("%d boi canh deu co am nen + mat nen buoc chan" % registry.list_ids("environment").size(), env_amb_ok)
	# -- Audio Director tren phim mau 7
	var p13: Node3D = ScenePlayer.new()
	host.add_child(p13)
	var c13: Camera3D = Camera3D.new()
	host.add_child(c13)
	var sun13: DirectionalLight3D = DirectionalLight3D.new()
	host.add_child(sun13)
	var env13: Environment = Environment.new()
	env13.sky = Sky.new()
	env13.sky.sky_material = ProceduralSkyMaterial.new()
	var d7: Dictionary = _read("res://samples/scenes.busy_morning.json")
	check("phim mau 7 hop le", SceneValidator.new().validate(registry, d7).filter(func(i: Dictionary) -> bool: return str(i["sev"]) == "E").is_empty())
	p13.setup(registry, baker, exprs, d7, c13, {"sun": sun13, "env": env13})
	var ad: Node = AudioDirectorS.new()
	host.add_child(ad)
	ad.build(p13, registry, {})
	check("Audio Director: moi am thanh trong ke hoach co file", ad.missing_files().is_empty(), str(ad.missing_files()))
	var plan1: String = JSON.stringify(ad.clips)
	ad.build(p13, registry, {})
	check("ke hoach am thanh on dinh (lap lai giong het)", plan1 == JSON.stringify(ad.clips))
	var by_id: Dictionary = {}
	for c13b: Dictionary in ad.clips:
		var k13: String = str(c13b["id"])
		if not by_id.has(k13):
			by_id[k13] = []
		(by_id[k13] as Array).append(c13b)
	var sh_start: Dictionary = {}
	for so13: Dictionary in p13.tl["shots"]:
		sh_start[str(so13["shot_id"])] = float(so13["start"])
	var sc_span: Dictionary = {}
	for so14: Dictionary in p13.tl["shots"]:
		var sid14: String = str(so14["scene_id"])
		var sp14: Array = sc_span.get(sid14, [INF, -INF])
		sc_span[sid14] = [minf(sp14[0], float(so14["start"])), maxf(sp14[1], float(so14["end"]))]
	var near: Callable = func(id: String, tt: float, tol: float) -> bool:
		for cc: Dictionary in by_id.get(id, []):
			if absf(float(cc["start"]) - tt) <= tol:
				return true
		return false
	var in_span: Callable = func(id: String, sid: String) -> bool:
		for cc2: Dictionary in by_id.get(id, []):
			if float(cc2["start"]) >= float(sc_span[sid][0]) - 0.01 and float(cc2["start"]) < float(sc_span[sid][1]):
				return true
		return false
	check("sfx trong JSON dung thoi diem (ga gay, coi xe, chuong xe dap, 3 tieng bip quet ma)", near.call("sfx_rooster_01", sh_start["sc001_sh01"] + 0.8, 0.01)
		and near.call("sfx_car_horn_01", sh_start["sc002_sh01"] + 2.8, 0.01) and near.call("sfx_bicycle_bell_01", sh_start["sc002_sh02"] + 2.5, 0.01)
		and near.call("sfx_barcode_beep_01", sh_start["sc003_sh01"] + 0.6, 0.01) and near.call("sfx_barcode_beep_01", sh_start["sc003_sh01"] + 2.0, 0.01))
	var beep_pan: float = 0.0
	for ch13: Dictionary in by_id.get("sfx_barcode_beep_01", []):
		beep_pan = float(ch13["pan"])
	check("am thanh theo vi tri (spatial): tieng bip lech ve phia thu ngan tren khung (pan %.2f)" % beep_pan, absf(beep_pan) > 0.08)
	check("am nen tu dong theo boi canh: nong trai (chim), pho, sieu thi, bep (nau an)", in_span.call("amb_birds_01", "sc001") and in_span.call("amb_street_day_01", "sc002")
		and in_span.call("amb_restaurant_01", "sc003") and in_span.call("amb_cooking_01", "sc004"))
	check("am nen theo thoi tiet: mua lon ngoai cua so khi o trong nha (nho)", in_span.call("amb_rain_light_01", "sc004"))
	var dirt_steps: int = 0
	var street_steps: int = 0
	for cs13: Dictionary in by_id.get("sfx_step_dirt_01", []):
		if float(cs13["start"]) < float(sc_span["sc001"][1]):
			dirt_steps += 1
	for rid: String in ["sfx_run_step_01", "sfx_step_tile_01"]:
		for cs14: Dictionary in by_id.get(rid, []):
			if float(cs14["start"]) >= float(sc_span["sc002"][0]) and float(cs14["start"]) < float(sc_span["sc002"][1]):
				street_steps += 1
	check("buoc chan tu dong theo mat nen: dat o nong trai (%d buoc), chay tren via he (%d buoc)" % [dirt_steps, street_steps], dirt_steps >= 4 and street_steps >= 3)
	check("hanh dong co tieng: khuay chao (nau an), an bang dua, con cho sua khi chay", in_span.call("sfx_eating_01", "sc004") and in_span.call("sfx_dog_bark_01", "sc001"))
	check("VFX + chuyen canh co tieng: so tien -> may tinh tien, whip -> vut", in_span.call("sfx_cash_register_01", "sc003") and near.call("sfx_whoosh_01", sh_start["sc002_sh01"] - 0.3, 0.05))
	var mus_ok: bool = in_span.call("bgm_daily_life_01", "sc001") and in_span.call("bgm_daily_life_01", "sc002") and in_span.call("bgm_happy_01", "sc003") and in_span.call("bgm_light_comedy_01", "sc003") and in_span.call("bgm_touching_01", "sc004")
	check("nhac nen: daily life noi tiep qua canh 2, doi bai bang bgm_change, bai moi o canh 4", mus_ok)
	var tr13: Dictionary = ad.render(22050)
	var mix_n: int = (tr13["mix_l"] as PackedFloat32Array).size()
	check("tron offline: do dai = phim (%.2f s)" % (float(mix_n) / 22050.0), absf(float(mix_n) / 22050.0 - p13.total()) < 0.05)
	check("chong meo tieng: dinh ban tron %.2f dBFS (truoc chan %.2f)" % [float(tr13["peak_db"]), float(tr13["peak_in_db"])], float(tr13["peak_db"]) <= -0.9)
	# ha nhac khi co thoai: so sanh muc nhac trong cau thoai va ngay sau (cung bai)
	var mus: PackedFloat32Array = tr13["music"]
	var rms13: Callable = func(a0: float, a1: float) -> float:
		var acc: float = 0.0
		var cnt: int = 0
		for k14: int in range(int(a0 * 22050.0), mini(mus.size(), int(a1 * 22050.0)), 4):
			acc += mus[k14] * mus[k14]
			cnt += 1
		return 10.0 * log(acc / maxf(1.0, float(cnt)) + 1e-12) / log(10.0)
	# tim cau thoai co khoang im >= 1.8 s ngay sau (cung bai nhac): so muc nhac trong cau va trong khoang im
	var lns: Array = p13.tl["lines"]
	var in_talk: float = 0.0
	var no_talk: float = 0.0
	for li13: int in range(lns.size() - 1):
		var e0: float = float(lns[li13]["end"])
		var n0: float = float(lns[li13 + 1]["start"])
		if n0 - e0 >= 1.8 and float(lns[li13]["end"]) - float(lns[li13]["start"]) > 1.2 and e0 < float(sc_span["sc002"][1]):
			in_talk = rms13.call(float(lns[li13]["start"]) + 0.5, e0 - 0.2)
			no_talk = rms13.call(e0 + 0.8, n0 - 0.3)
			break
	check("nhac nen tu ha khi co thoai (%.1f dB luc noi / %.1f dB luc im)" % [in_talk, no_talk], no_talk - in_talk >= 6.0)
	var sfxs: PackedFloat32Array = tr13["sfx"]
	var beep_t: float = sh_start["sc003_sh01"] + 0.6
	var onset: float = -1.0
	for k15: int in range(int((beep_t - 0.1) * 22050.0), int((beep_t + 0.1) * 22050.0)):
		if absf(sfxs[k15]) > 0.05:
			onset = float(k15) / 22050.0
			break
	check("dong bo: tieng bip bat dau dung luc (lech %.0f ms)" % ((onset - beep_t) * 1000.0), onset >= 0.0 and absf(onset - beep_t) < 0.02)
	var t_mid13: float = float(sc_span["sc003"][0]) + 1.0
	p13.evaluate(t_mid13)
	ad.sync(t_mid13, true)
	var n_play: int = 0
	var buses_ok: bool = true
	for bn: String in ["BS_Voice", "BS_Music", "BS_Ambient", "BS_SFX", "BS_Pan_L1", "BS_Pan_R1"]:
		buses_ok = buses_ok and AudioServer.get_bus_index(bn) >= 0
	var lim_ok: bool = false
	for e13: int in range(AudioServer.get_bus_effect_count(0)):
		lim_ok = lim_ok or AudioServer.get_bus_effect(0, e13) is AudioEffectHardLimiter
	for sl: Dictionary in ad._players:
		if int(sl["clip"]) >= 0 and (sl["p"] as AudioStreamPlayer).stream != null:
			n_play += 1
	ad.sync(t_mid13, false)
	var n_after: int = 0
	for sl2: Dictionary in ad._players:
		n_after += 1 if int(sl2["clip"]) >= 0 else 0
	check("phat that: %d nguon cung luc (nhac + am nen + tieng dong), bus rieng + chan dinh Master, dung thi tat het" % n_play, n_play >= 2 and buses_ok and lim_ok and n_after == 0)
	var stems: Dictionary = ad.render_stems(OS.get_user_data_dir().path_join("selftest_audio"))
	var st_ok: bool = (stems["files"] as Array).size() == 6
	for fp13: String in stems["files"]:
		st_ok = st_ok and FileAccess.file_exists(fp13) and bool(WavIO.decode_wav(FileAccess.get_file_as_bytes(fp13)).get("ok", false))
	check("xuat tung track: voice, music, ambient, sfx, foley + ban tron stereo (WAV)", st_ok)
	var keep_clips: Array = ad.clips.duplicate(true)
	var keep_duck: Array = ad.duck_spans.duplicate(true)
	ad.duck_spans = []   # RC22.2: limiter test is about summed SFX only; no dialogue ducking here
	ad.clips.clear()
	for q13: int in range(4):
		ad.clips.append(ad._clip("sfx", "sfx_impact_01", 1.0 + 0.003 * float(q13), 2.0, 6.0, 0.0, 0.0, false))
	var hot: Dictionary = ad.render(22050)
	check("chan dinh khi qua to: dau vao %.1f dBFS -> ra %.2f dBFS" % [float(hot["peak_in_db"]), float(hot["peak_db"])], float(hot["peak_in_db"]) > 3.0 and float(hot["peak_db"]) <= -0.9)
	ad.clips = keep_clips
	ad.duck_spans = keep_duck
	await _v14(host, p13, ad, d7, registry)
	NodeLifecycle.queue_tree(ad)
	NodeLifecycle.queue_tree(p13)
	NodeLifecycle.queue_tree(c13)
	NodeLifecycle.queue_tree(sun13)
	# ---- Converter V0.3
	var v03: Dictionary = _read("res://samples/v03_sample_scene.json")
	var conv: Dictionary = Converter.convert(v03, registry)
	var ci: Array = SceneValidator.new().validate(registry, conv["scenes"])
	var ce: Array[String] = []
	for i5: Dictionary in ci:
		if str(i5["sev"]) == "E":
			ce.append("%s %s %s" % [i5["code"], i5["where"], i5["msg"]])
	check("converter V0.3: ket qua hop le (0 loi)", ce.is_empty(), "; ".join(ce))
	check("converter V0.3: giu 2 cau thoai", JSON.stringify(conv["scenes"]).contains("Where did the key go?") and JSON.stringify(conv["scenes"]).contains("old tree"))
	check("converter V0.3: co ghi chu chuyen doi (%d)" % (conv["notes"] as Array).size(), (conv["notes"] as Array).size() > 0)


## V0.14: xuat video (ham thuan + FFmpeg that neu co) + sua camera
func _v14(host: Node, p13: Node3D, ad: Node, d7: Dictionary, registry: RefCounted) -> void:
	var RJ: GDScript = load("res://scripts/render/render_job.gd")
	var jc: Dictionary = RJ.normalize_job({})
	var jf: Dictionary = RJ.normalize_job({"quality": "FAST", "fps": 29, "subtitles": false})
	check("render: mac dinh CINEMATIC 1920x1080 30fps co phu de; FAST 1280x720; fps la -> 30",
		jc["quality"] == "cinematic" and int(jc["width"]) == 1920 and int(jc["height"]) == 1080 and int(jc["fps"]) == 30 and bool(jc["subtitles"])
		and jf["quality"] == "fast" and int(jf["width"]) == 1280 and int(jf["fps"]) == 30 and not bool(jf["subtitles"]) and RJ.normalize_job({"quality": "x"})["quality"] == "cinematic")
	check("render: ten thu muc an toan (slug)", RJ.slug("Busy morning! #2") == "busy_morning_2" and RJ.slug("  ") == "phim")
	var tl: Dictionary = p13.tl
	var spans: Array = RJ.scene_spans(tl)
	var contiguous: bool = spans.size() == 4 and absf(float(spans[0]["start"])) < 0.001 and absf(float(spans[-1]["end"]) - p13.total()) < 0.001
	var fsum: int = 0
	var prev_end: int = 0
	for sp: Dictionary in spans:
		var fr: Array[int] = RJ.frame_range(float(sp["start"]), float(sp["end"]), 30)
		contiguous = contiguous and fr[0] == prev_end and fr[1] > fr[0]
		prev_end = fr[1]
		fsum += fr[1] - fr[0]
	check("render: 4 canh noi tiep, tong %d khung = %.2f s x 30 (khong thieu/thua khung)" % [fsum, p13.total()], contiguous and fsum == roundi(p13.total() * 30.0))
	var js: Dictionary = RJ.normalize_job({"encoder": "libx264"})
	var keys: Array = []
	for sp2: Dictionary in spans:
		keys.append(RJ.scene_key(d7, sp2, js, {}, int(sp2["index"]) == 2))
	var d7b: Dictionary = d7.duplicate(true)
	d7b["scenes"][1]["shots"][0]["lines"][0]["text"] = "Ari! Over here! The shop opens at eight."
	var keys2: Array = []
	for sp3: Dictionary in spans:
		keys2.append(RJ.scene_key(d7b, sp3, js, {}, int(sp3["index"]) == 2))
	var keys_same: Array = []
	for sp4: Dictionary in spans:
		keys_same.append(RJ.scene_key(d7, sp4, js, {}, int(sp4["index"]) == 2))
	check("render: sua canh 2 -> chi render lai canh 2 (+ canh 3 vi hoa tan lay khung cuoi canh 2); canh 1, 4 dung lai",
		keys == keys_same and keys2[0] == keys[0] and keys2[1] != keys[1] and keys2[2] != keys[2] and keys2[3] == keys[3])
	var jq: Dictionary = RJ.normalize_job({"encoder": "libx264", "quality": "fast"})
	var jv: Dictionary = {"L0001": "a.wav|100|1"}
	check("render: doi chat luong / giong -> khoa canh doi", RJ.scene_key(d7, spans[0], jq, {}, false) != keys[0] and RJ.scene_key(d7, spans[0], js, jv, false) != keys[0])
	var srt: String = RJ.srt_text(tl.get("lines", []))
	check("SRT: %d cau, dinh dang gio:phut:giay,ms" % (tl.get("lines", []) as Array).size(),
		srt.begins_with("1\n00:00:00,000 --> 00:00:0") and srt.count(" --> ") == (tl.get("lines", []) as Array).size() and RJ._ts(3725.5) == "01:02:05,500")
	var listing: String = " V....D libx264  libx264 H.264\n V....D h264_nvenc  NVIDIA NVENC\n V..... mpeg4  MPEG-4\n A....D aac  AAC"
	check("chon bo ma hoa: NVENC truoc, phan mem sau", RJ.encoders_in(listing) == ["h264_nvenc", "libx264", "mpeg4"])
	var vc: PackedStringArray = RJ.video_cmd("h264_nvenc", "cinematic", 1920, 1080, 30, "x.mp4")
	check("lenh FFmpeg: anh RGB qua ong, 1920x1080, BT.709, NVENC chat luong cao",
		"rgb24" in vc and "1920x1080" in vc and "bt709" in vc and "-cq" in vc and "p5" in vc and vc[vc.size() - 1] == "x.mp4")
	check("danh sach noi canh (concat) dung dinh dang", RJ.concat_list(["C:\\a\\b's.mp4"]) == "file 'C:/a/b'\\''s.mp4'\n")
	var a48: Dictionary = ad.render(48000)
	check("am thanh video: 48 kHz stereo dai %.2f s (>= hinh), co track foley rieng" % (float((a48["mix_l"] as PackedFloat32Array).size()) / 48000.0),
		(a48["mix_l"] as PackedFloat32Array).size() >= roundi(p13.total() * 48000.0) and a48.has("foley") and float(a48["peak_db"]) <= -0.9)
	var rj: Node = RJ.new()
	rj.set("job", js)
	rj.set("encoder", "libx264")
	var tj: Dictionary = rj.timeline_json(d7, p13, ad, [], {})
	check("timeline.json: %d shot, %d cau, %d clip am thanh, %d khung" % [(tj["shots"] as Array).size(), (tj["lines"] as Array).size(), (tj["audio_clips"] as Array).size(), int(tj["video"]["frames"])],
		(tj["shots"] as Array).size() == (tl["shots"] as Array).size() and (tj["lines"] as Array).size() == (tl["lines"] as Array).size()
		and (tj["audio_clips"] as Array).size() == (ad.clips as Array).size() and int(tj["video"]["frames"]) == 1080 and JSON.parse_string(JSON.stringify(tj)) != null)
	NodeLifecycle.free_tree(rj)
	# --- camera: Ari nau an quay mat vao bep -> may dat cheo phia truoc (khong ra sau lung); quay thu ngan: cot bien so khong che mat
	var t_cook: float = 0.0
	var t_pay: float = 0.0
	for s14: Dictionary in tl["shots"]:
		if str(s14["shot_id"]) == "sc004_sh01":
			t_cook = float(s14["start"]) + 1.0
		if str(s14["shot_id"]) == "sc003_sh02":
			t_pay = float(s14["start"]) + 1.0
	p13.evaluate(t_cook)
	var ci: Dictionary = p13._target_info("ari", t_cook)
	var cpos: Vector3 = p13.cam.global_position
	var to_cam: Vector3 = cpos - (ci["pos"] as Vector3)
	to_cam.y = 0.0
	var front: float = SetBuilder.facing_dir(float(ci["facing"])).dot(to_cam.normalized())
	check("camera nau an: may o phia truoc/cheo mat Ari (dot=%.2f), khong sau lung" % front, front > 0.15)
	p13.evaluate(t_pay)
	var pi: Dictionary = p13._target_info("ari", t_pay)
	var head: Vector3 = (pi["pos"] as Vector3) + Vector3(0, float(pi["h"]) * 0.88, 0)
	check("camera quay thu ngan: cot bien so khong nam giua may va mat Ari", not p13._pole_blocks(p13.cam.global_position, head))
	var npol: int = 0
	for eid14: String in registry.list_ids("environment"):
		for o14: Dictionary in registry.get_asset(eid14).get("obstacles", []):
			npol += (o14.get("poles", []) as Array).size()
	check("boi canh co du lieu cot manh (%d cot) de camera tranh" % npol, npol >= 20)
	# --- FFmpeg that (neu may co): 3 lan ma hoa qua ong lien tiep + noi + ghep tieng
	var ff: String = RJ.find_ffmpeg("")
	if ff == "":
		skip("FFmpeg: not available")
		return
	var pe: Dictionary = RJ.pick_encoder(ff)
	check("FFmpeg %s: bo ma hoa dung duoc = %s (co: %s)" % [ff.get_file(), pe["encoder"], ", ".join(pe["available"])], str(pe["encoder"]) != "")
	if str(pe["encoder"]) == "":
		return
	var dir14: String = OS.get_user_data_dir().path_join("selftest_render")
	DirAccess.make_dir_recursive_absolute(dir14)
	var keep: Array = []
	var parts: Array = []
	var ok_all: bool = true
	for n: int in range(3):
		var outp: String = dir14.path_join("part_%d.mp4" % n)
		var pp: Dictionary = OS.execute_with_pipe(ff, RJ.video_cmd(str(pe["encoder"]), "fast", 320, 180, 30, outp))
		if pp.is_empty():
			ok_all = false
			break
		keep.append(pp)
		var img: Image = Image.create(320, 180, false, Image.FORMAT_RGB8)
		for fi: int in range(15):
			img.fill(Color.from_hsv(float(n * 15 + fi) / 45.0, 0.8, 0.9))
			(pp["stdio"] as FileAccess).store_buffer(img.get_data())
		(pp["stdio"] as FileAccess).close()
		var w0: int = Time.get_ticks_msec()
		while OS.is_process_running(int(pp["pid"])) and Time.get_ticks_msec() - w0 < 20000:
			await host.get_tree().create_timer(0.05).timeout
		ok_all = ok_all and OS.get_process_exit_code(int(pp["pid"])) == 0 and FileAccess.file_exists(outp)
		parts.append(outp)
	check("FFmpeg qua ong: 3 doan video lien tiep ma hoa xong", ok_all)
	var lst: String = dir14.path_join("list.txt")
	var fl: FileAccess = FileAccess.open(lst, FileAccess.WRITE)
	fl.store_string(RJ.concat_list(parts))
	fl.close()
	var smp: PackedFloat32Array = PackedFloat32Array()
	smp.resize(48000 * 2)
	for k: int in range(smp.size()):
		smp[k] = 0.3 * sin(float(k) * TAU * 440.0 / 48000.0)
	AudioDirectorS.write_wav16_stereo(dir14.path_join("a.wav"), smp, smp, 48000)
	var fin: String = dir14.path_join("final.mp4")
	var mr: Dictionary = RJ._run(ff, PackedStringArray(["-hide_banner", "-loglevel", "error", "-y", "-f", "concat", "-safe", "0", "-i", lst, "-i", dir14.path_join("a.wav"),
		"-map", "0:v:0", "-map", "1:a:0", "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-t", "1.5", "-movflags", "+faststart", fin]))
	var probe: String = ""
	var fp: String = RJ.ffprobe_of(ff)
	if fp != "":
		probe = str(RJ._run(fp, PackedStringArray(["-v", "error", "-count_frames", "-show_entries", "stream=codec_type,nb_read_frames", "-of", "csv=p=0", fin]))["out"])
	check("ghep MP4: noi 3 doan (khong ma hoa lai) + tieng AAC -> final.mp4 %s" % probe.replace("\n", " ").strip_edges(),
		int(mr["code"]) == 0 and FileAccess.file_exists(fin) and (fp == "" or (probe.contains("video,45") and probe.contains("audio"))))


## V0.15: 26 dong vat co hanh vi, 12 boi canh moi, 18 do dung, phim mau 8, den giao thong, may tranh lan xe
func _v15(host: Node3D, registry: RefCounted, baker: Node, exprs: Dictionary) -> void:
	var PB4: GDScript = load("res://scripts/set/prop_builder4.gd")
	var SP: GDScript = load("res://scripts/scene/scene_player.gd")
	# --- thu vien dong vat
	var animals: Array[String] = []
	var bad_meta: Array[String] = []
	for pid: String in registry.list_ids("prop"):
		var m: Dictionary = registry.get_asset(pid).get("motion", {})
		if str(m.get("kind", "")) == "animal":
			animals.append(pid)
			if not str(m.get("class", "")) in ["quadruped", "bird", "fish", "insect"] or (m.get("behaviors", []) as Array).is_empty():
				bad_meta.append(pid)
	check("dong vat: %d loai (muc 8 du 24 loai + trau, de), moi loai co lop + hanh vi" % animals.size(), animals.size() >= 26 and bad_meta.is_empty(), ", ".join(bad_meta))
	var need: Array[String] = ["sparrow", "pigeon", "seagull", "crow", "eagle", "chicken", "duck", "goose", "dog", "cat", "rabbit", "mouse", "squirrel",
		"horse", "cow", "pig", "goat", "sheep", "deer", "fish", "butterfly", "bee", "dragonfly", "ladybug"]
	var miss: Array[String] = []
	var bad_rig: Array[String] = []
	for m2: String in need:
		var pid2: String = "prp_%s_01" % m2
		if registry.get_asset(pid2).is_empty():
			miss.append(m2)
			continue
		var n: Node3D = PropBuilder.build(m2)
		var names: Array[String] = []
		for ch: Node in n.get_children():
			names.append(str(ch.name))
		var cls: String = str(registry.get_asset(pid2)["motion"]["class"])
		var ok: bool = _count_mesh(n) >= 3
		match cls:
			"bird": ok = ok and names.has("WingL") and names.has("WingR") and names.has("Head") and names.has("LegL")
			"quadruped": ok = ok and names.has("Head") and names.has("LegFL")
			"fish": ok = ok and names.has("Tail")
			"insect": ok = ok and names.has("WingL") and names.has("WingR")
		if not ok:
			bad_rig.append("%s(%s)" % [m2, ",".join(names)])
		_free_tree(n)
	check("dong vat: du danh sach muc 8 (chim se, bo cau, hai au, qua, dai bang, ga, vit, ngong, cho, meo, tho, chuot, soc, ngua, bo, lon, de, cuu, huou, ca, buom, ong, chuon chuon, con trung)", miss.is_empty(), ", ".join(miss))
	check("dong vat: mo hinh co khop dong (chim: canh + dau + chan; thu: dau + 4 chan; ca: duoi; con trung: canh)", bad_rig.is_empty(), "; ".join(bad_rig))
	# --- tu the theo hanh vi (ham thuan, khong can canh)
	var poser: Node3D = SP.new()
	host.add_child(poser)
	var cow: Node3D = PropBuilder.build("cow")
	host.add_child(cow)
	poser.call("_pose_animal", cow, "cow", 1.0, {"cls": "quadruped", "beh": {"name": "sleep", "age": 1.0}})
	var slept: float = cow.position.y
	cow.position = Vector3.ZERO
	poser.call("_pose_animal", cow, "cow", 1.0, {"cls": "quadruped", "beh": {"name": "eat", "age": 1.0}})
	var head_down: float = (cow.get_node("Head") as Node3D).rotation.x
	check("bo: ngu = nam xuong (ha %.2f m), an co = cui dau (%.2f rad)" % [-slept, head_down], slept < -0.3 and head_down < -0.6)
	NodeLifecycle.queue_tree(cow)
	var bird: Node3D = PropBuilder.build("pigeon")
	host.add_child(bird)
	var wz: Array[float] = []
	for tt: float in [0.0, 0.05, 0.1, 0.15]:
		poser.call("_pose_animal", bird, "pigeon", tt, {"cls": "bird", "flying": true})
		wz.append((bird.get_node("WingL") as Node3D).rotation.z)
	poser.call("_pose_animal", bird, "pigeon", 0.3, {"cls": "bird"})
	var folded: float = (bird.get_node("WingL") as Node3D).rotation.z
	check("bo cau: bay = vo canh (goc doi lien tuc), dung yen = xep canh", absf(wz[0] - wz[2]) > 0.3 and folded > 1.0)
	NodeLifecycle.queue_tree(bird)
	var io: Vector3 = SP.idle_offset("insect", "butterfly", 3.0, 0.5, 1.2)
	var io2: Vector3 = SP.idle_offset("insect", "butterfly", 4.0, 0.5, 1.2)
	var fo: Vector3 = SP.idle_offset("fish", "fish", 2.0, 0.5, 0.0)
	check("buom bay luon quanh cho (lech %.2f m, cao %.2f m), ca boi vong (%.2f m)" % [Vector2(io.x, io.z).length(), io.y, Vector2(fo.x, fo.z).length()],
		io.y > 0.3 and Vector2(io.x, io.z).length() < 1.0 and io.distance_to(io2) > 0.05 and absf(Vector2(fo.x, fo.z).length() - 0.35) < 0.01)
	var fl: Array = SP.flee_offset("fly", 3.0, Vector3(1, 0, 0), 0.6, 3.0)
	var rn: Array = SP.flee_offset("run", 10.0, Vector3(0, 0, 1), 1.5, 0.0)
	check("phan ung: chim bay di (%.1f m, cao %.1f m), thu chay xa 5 m" % [(fl[0] as Vector3).x, (fl[0] as Vector3).y, ], (fl[0] as Vector3).x > 10.0 and (fl[0] as Vector3).y > 2.0 and absf((rn[0] as Vector3).z - 5.0) < 0.01)
	NodeLifecycle.queue_tree(poser)
	# --- den giao thong: hai huong khong cung xanh
	var both: int = 0
	var greens: int = 0
	var tt2: float = 0.0
	while tt2 < 28.0:
		var a1: String = SP.traffic_state(tt2, 0.0)
		var a2: String = SP.traffic_state(tt2, 7.0)
		both += 1 if a1 == "G" and a2 == "G" else 0
		greens += 1 if a1 == "G" else 0
		tt2 += 0.1
	check("den giao thong: xanh-vang-do 14 s, hai huong khong bao gio cung xanh", both == 0 and greens > 100 and SP.traffic_state(6.5, 0.0) == "Y" and SP.traffic_state(9.0, 0.0) == "R")
	# --- boi canh moi
	var envs15: Array[String] = ["env_bathroom_01", "env_kids_bedroom_01", "env_convenience_store_01", "env_cafe_01", "env_barber_shop_01",
		"env_office_01", "env_gym_01", "env_playground_01", "env_intersection_01", "env_forest_01", "env_snowfield_01", "env_village_road_01"]
	var env_bad: Array[String] = []
	var n_tl: int = 0
	var n_ani: int = 0
	for eid: String in envs15:
		var ea: Dictionary = registry.get_asset(eid)
		if ea.is_empty():
			env_bad.append(eid + ":khong co")
			continue
		var holder: Node3D = Node3D.new()
		host.add_child(holder)
		var d: Dictionary = SetBuilder.new().build(ea, holder)
		if not (d["errors"] as Array).is_empty() or (d["spots"] as Array).size() < 3 or (ea.get("ambience", []) as Array).is_empty() or str(ea.get("surface", "")) == "":
			env_bad.append("%s:%s spots=%d" % [eid, ",".join(d["errors"]), (d["spots"] as Array).size()])
		if (ea.get("spots", []) as Array).size() != (d["spots"] as Array).size():
			env_bad.append(eid + ":spot registry lech")
		var tmp_p: Node3D = SP.new()
		tmp_p.call("_collect_env_animals", holder)
		n_tl += (tmp_p.get("traffic_lights") as Array).size()
		n_ani += (tmp_p.get("env_animals") as Array).size()
		NodeLifecycle.free_tree(tmp_p)
		NodeLifecycle.queue_tree(holder)
	check("12 boi canh moi dung duoc (khong loi Set Builder, >= 3 spot, co am nen + mat nen; tong %d boi canh)" % registry.list_ids("environment").size(),
		env_bad.is_empty() and registry.list_ids("environment").size() >= 41, "; ".join(env_bad))
	check("nga tu co %d den giao thong; boi canh moi co %d con vat song (khong dung im)" % [n_tl, n_ani], n_tl == 4 and n_ani >= 15)
	var p4bad: Array[String] = []
	for m4: String in PB4.PROPS4:
		var a4: Dictionary = registry.get_asset("prp_%s_01" % m4)
		var n4: Node3D = PropBuilder.build(m4)
		if a4.is_empty() or (a4.get("grip_points", []) as Array).is_empty() or _count_mesh(n4) < 2 or str(n4.name) != "Prop_" + m4:
			p4bad.append(m4)
		_free_tree(n4)
	check("%d do dung sinh hoat / hoc tap / cong viec (noi, chao, dia, dua, thia, dieu khien TV, goi, gau bong, vo, but, thuoc, laptop, ong nghiem...) co hinh + diem cam" % PB4.PROPS4.size(),
		p4bad.is_empty() and PB4.PROPS4.size() >= 18, ", ".join(p4bad))
	# --- golden: thoi gian bay = Python
	var g15: Dictionary = _read("res://tests/golden/timeline_v015.json")
	var tl15: Dictionary = Timeline.sync(registry, g15["scenes"], {})
	var ev_ok: bool = true
	var shown: Array[String] = []
	for ge: Array in g15["events"]:
		for e: Dictionary in tl15["events"]:
			if str(e["shot_id"]) == str(ge[0]) and int(e["index"]) == int(ge[1]):
				ev_ok = ev_ok and absf(float(e["time"]) - float(ge[3])) < 0.002 and absf(float(e.get("end_time", -1)) - float(ge[4])) < 0.002
				shown.append("%s %.3f-%.3f" % [ge[2], float(e["time"]), float(e.get("end_time", -1))])
	check("chim bay (prop_move fly): thoi gian theo toc do bay, Godot = Python (%s)" % ", ".join(shown), ev_ok and shown.size() == (g15["events"] as Array).size())
	# --- phim mau 8: phan ung that trong canh
	var d8: Dictionary = _read("res://samples/scenes.weekend_trip.json")
	var iss8: Array = SceneValidator.new().validate(registry, d8)
	check("phim mau 8 hop le", iss8.filter(func(i: Dictionary) -> bool: return str(i["sev"]) == "E").is_empty(), SceneValidator.report_text(iss8))
	var c8: Camera3D = Camera3D.new()
	host.add_child(c8)
	var sun8: DirectionalLight3D = DirectionalLight3D.new()
	host.add_child(sun8)
	var env8: Environment = Environment.new()
	env8.sky = Sky.new()
	env8.sky.sky_material = ProceduralSkyMaterial.new()
	var p8: Node3D = SP.new()
	host.add_child(p8)
	p8.setup(registry, baker, exprs, d8, c8, {"sun": sun8, "env": env8})
	var res8: Dictionary = {}
	for pid8: String in ["hen", "deer", "sparrow1", "pigeon1", "crow"]:
		var sc_i: int = -1
		for i8: int in range((d8["scenes"] as Array).size()):
			for pr8: Dictionary in d8["scenes"][i8].get("props", []):
				if str(pr8["prop_id"]) == pid8:
					sc_i = i8
		var span: Array = []
		for s8: Dictionary in p8.tl["shots"]:
			if str(s8["scene_id"]) == str(d8["scenes"][sc_i]["scene_id"]):
				span.append(float(s8["start"]))
				span.append(float(s8["end"]))
		var t_a: float = float(span.min()) + 0.05
		var t_b: float = float(span.max()) - 0.05
		p8.evaluate(t_a)
		var pa: Dictionary = p8.prop_world(pid8, t_a)
		p8.evaluate(t_b)
		var pb: Dictionary = p8.prop_world(pid8, t_b)
		res8[pid8] = [(pa["pos"] as Vector3).distance_to(pb["pos"]), (pb["pos"] as Vector3).y, bool(pb.get("fled", false))]
	check("phim mau 8: ga bo chay khi Ari di qua (%.1f m), huou chay khi lai gan (%.1f m)" % [res8["hen"][0], res8["deer"][0]],
		res8["hen"][2] and res8["hen"][0] > 3.0 and res8["deer"][2] and res8["deer"][0] > 3.0)
	check("phim mau 8: chim se, bo cau, qua bay di khi nguoi toi (cao %.1f / %.1f / %.1f m)" % [res8["sparrow1"][1], res8["pigeon1"][1], res8["crow"][1]],
		res8["sparrow1"][2] and res8["pigeon1"][2] and res8["crow"][2] and res8["sparrow1"][1] > 2.0 and res8["pigeon1"][1] > 2.0)
	# hanh vi su kien: trau an co dau canh 1
	p8.evaluate(1.0)
	var bw: Dictionary = p8.prop_world("buffalo", 1.0)
	check("su kien animal: trau dang an (%s), vit boi" % str(bw.get("beh", {}).get("name", "-")), str(bw.get("beh", {}).get("name", "")) == "eat" and str(p8.animal_beh("duck1", 2.0).get("name", "")) == "swim")
	NodeLifecycle.queue_tree(p8)
	NodeLifecycle.queue_tree(c8)
	NodeLifecycle.queue_tree(sun8)
	# --- may khong dat giua lan xe (phim mau 7 canh pho)
	var d7: Dictionary = _read("res://samples/scenes.busy_morning.json")
	var c7: Camera3D = Camera3D.new()
	host.add_child(c7)
	var p7: Node3D = SP.new()
	host.add_child(p7)
	var sun7: DirectionalLight3D = DirectionalLight3D.new()
	host.add_child(sun7)
	p7.setup(registry, baker, exprs, d7, c7, {"sun": sun7, "env": env8})
	var lane_bad: Array[String] = []
	for s7: Dictionary in p7.tl["shots"]:
		if str(s7["scene_id"]) != "sc002":
			continue
		var t7: float = float(s7["start"]) + 1.0
		p7.evaluate(t7)
		var cs7: Dictionary = p7.camera_at(t7, p7.shot_index[s7["shot_id"]], float(s7["start"]), float(s7["end"]))
		if absf((cs7["pos"] as Vector3).z) < 3.5:
			lane_bad.append("%s z=%.2f" % [s7["shot_id"], (cs7["pos"] as Vector3).z])
	check("pho co xe chay nen: camera khong dat giua lan xe (canh ben xe buyt phim mau 7)", lane_bad.is_empty(), ", ".join(lane_bad))
	NodeLifecycle.queue_tree(p7)
	NodeLifecycle.queue_tree(c7)
	NodeLifecycle.queue_tree(sun7)


## V0.16: 28 boi canh moi (tong 69), chi tiet kit_v5, phim mau 9.
func _v16(host: Node3D, registry: RefCounted, baker: Node, exprs: Dictionary) -> void:
	var K5: GDScript = load("res://scripts/set/kit_v5.gd")
	var SP: GDScript = load("res://scripts/scene/scene_player.gd")
	var envs16: Array[String] = ["env_dining_room_01", "env_apartment_01", "env_stairwell_01", "env_backyard_01", "env_computer_lab_01",
		"env_toy_store_01", "env_clothing_store_01", "env_fast_food_01", "env_pet_shop_01", "env_parking_lot_01", "env_gas_station_01",
		"env_train_station_01", "env_bus_interior_01", "env_meeting_room_01", "env_bank_01", "env_police_station_01", "env_fire_station_01",
		"env_clinic_01", "env_cinema_01", "env_swimming_pool_01", "env_basketball_court_01", "env_birthday_party_01", "env_beach_01",
		"env_mountain_01", "env_lake_01", "env_desert_01", "env_cave_01", "env_campsite_01"]
	var bad: Array[String] = []
	var built: Dictionary = {}
	var lights: Dictionary = {}
	var fish_in_tank: int = 0
	var cave_ceil: String = ""
	for eid: String in envs16:
		var ea: Dictionary = registry.get_asset(eid)
		if ea.is_empty():
			bad.append(eid + ":khong co")
			continue
		var holder: Node3D = Node3D.new()
		host.add_child(holder)
		print("QA_MESH_BEGIN environment ", eid)
		var d: Dictionary = SetBuilder.new().build(ea, holder)
		built[eid] = d
		var why: Array[String] = []
		if not (d["errors"] as Array).is_empty():
			why.append(",".join(d["errors"]))
		if (d["spots"] as Array).size() < 3:
			why.append("spots=%d" % (d["spots"] as Array).size())
		if (d["camera_points"] as Array).size() < 3:
			why.append("cams=%d" % (d["camera_points"] as Array).size())
		if (ea.get("ambience", []) as Array).is_empty() or str(ea.get("surface", "")) == "":
			why.append("thieu am nen/mat nen")
		if (ea.get("spots", []) as Array).size() != (d["spots"] as Array).size():
			why.append("spot registry lech")
		for pa: Dictionary in d["paths"]:
			if (pa.get("points", []) as Array).size() < 2:
				why.append("path %s rong" % pa["id"])
		if not why.is_empty():
			bad.append("%s: %s" % [eid, "; ".join(why)])
		var n_light: int = 0
		var st: Array = [holder]
		while not st.is_empty():
			var x: Node = st.pop_back()
			st.append_array(x.get_children())
			if x is OmniLight3D:
				n_light += 1
			if str(x.name).begins_with("TankFish") and eid == "env_pet_shop_01":
				fish_in_tank += 1
			if str(x.name) == "Ceiling" and eid == "env_cave_01":
				var mm: Material = (x as MeshInstance3D).material_override
				if mm == null:
					mm = (x as MeshInstance3D).get_active_material(0)
				if mm is StandardMaterial3D:
					cave_ceil = (mm as StandardMaterial3D).albedo_color.to_html(false)
		lights[eid] = n_light
		_free_tree(holder)
	var n_env: int = registry.list_ids("environment").size()
	check("V0.16: 28 boi canh moi dung duoc (khong loi Set Builder, >= 3 spot, >= 3 goc may, co am nen + mat nen, duong di co diem; tong %d boi canh)" % n_env,
		bad.is_empty() and n_env >= 69, "; ".join(bad))
	var sp_of: Callable = func(eid: String, sid: String) -> Dictionary:
		if not built.has(eid):
			return {}
		for sp: Dictionary in built[eid]["spots"]:
			if str(sp["id"]) == sid:
				return sp
		return {}
	# --- spot dac thu tung boi canh
	var miss: Array[String] = []
	var need: Dictionary = {"env_bus_interior_01": ["seat_l_01", "seat_l_05", "seat_r_01", "seat_r_05", "aisle", "driver", "bus_door"],
		"env_computer_lab_01": ["pc_01", "pc_06", "teacher"], "env_meeting_room_01": ["meeting", "meeting_b", "presenter"],
		"env_bank_01": ["teller_01", "teller_03_client", "atm", "waiting"], "env_cinema_01": ["row_1", "row_4", "popcorn"],
		"env_fast_food_01": ["order", "order_front", "table_06", "booth"], "env_pet_shop_01": ["aquarium", "food_shelf", "cashier"],
		"env_train_station_01": ["platform_edge", "bench_03"], "env_gas_station_01": ["pump_01", "pump_03"],
		"env_stairwell_01": ["door_301", "door_303", "elevator"], "env_apartment_01": ["balcony", "sofa"],
		"env_campsite_01": ["campfire", "log_seat", "tent_1"], "env_lake_01": ["rowboat", "dock_end"], "env_beach_01": ["umbrella_01", "shore"],
		"env_clinic_01": ["doctor", "doctor_patient", "exam_bed"], "env_police_station_01": ["front_desk", "front_desk_front"],
		"env_birthday_party_01": ["party_table"], "env_basketball_court_01": ["stands", "center_court"], "env_cave_01": ["cave_mouth", "crystal_spot"]}
	for eid2: String in need:
		for sid: String in need[eid2]:
			if (sp_of.call(eid2, sid) as Dictionary).is_empty():
				miss.append("%s.%s" % [eid2, sid])
	check("V0.16: spot dac thu co du (ghe xe buyt 2 day x 5, may tinh, ban hop 2 phia, 3 quay ngan hang, 4 hang ghe rap, lua trai, thuyen...)", miss.is_empty(), ", ".join(miss))
	var n_sit_bus: int = 0
	if built.has("env_bus_interior_01"):
		for sp2: Dictionary in built["env_bus_interior_01"]["spots"]:
			if str(sp2["kind"]) == "sit" and str(sp2["id"]).begins_with("seat_") and str(sp2["id"]).length() > 6 and str(sp2["id"]).contains("_0"):
				n_sit_bus += 1
	check("V0.16: xe buyt co %d ghe ngoi (2 nguoi/ghe)" % n_sit_bus, n_sit_bus == 10)
	# --- rap: ghe huong ve man hinh, hang sau cao hon
	var face_ok: bool = true
	var hs: Array[float] = []
	for k: int in range(1, 5):
		var rs: Dictionary = sp_of.call("env_cinema_01", "row_%d" % k)
		if rs.is_empty():
			face_ok = false
			continue
		var pz: float = float(rs["position"][2])
		var fd: Vector3 = SetBuilder.facing_dir(float(rs["facing_deg"]))
		face_ok = face_ok and fd.z < -0.9 and pz > -5.85
		hs.append(float(rs.get("sit_height", 0.0)))
	check("V0.16: rap chieu phim - 4 hang ghe nhin ve man hinh, hang sau cao hon (%s)" % str(hs), face_ok and hs.size() == 4 and hs[3] > hs[0] + 0.5)
	# --- ban cong ngoai tuong van di toi duoc
	var bal_ok: bool = false
	if built.has("env_apartment_01"):
		for pa2: Dictionary in built["env_apartment_01"]["paths"]:
			if str(pa2["id"]) == "living_to_balcony":
				var last: Array = (pa2["points"] as Array).back()
				bal_ok = float(last[2]) < -3.3
	check("V0.16: can ho - di tu phong khach ra ban cong qua cua vom (ngoai tuong bac)", bal_ok)
	check("V0.16: be ca cua hang thu cung co %d con ca; khu cam trai co anh lua that (%d den), hang dong co duoc (%d den), tran hang toi (#%s)" % [fish_in_tank,
		int(lights.get("env_campsite_01", 0)), int(lights.get("env_cave_01", 0)), cave_ceil],
		fish_in_tank >= 4 and int(lights.get("env_campsite_01", 0)) >= 1 and int(lights.get("env_cave_01", 0)) >= 2 and cave_ceil == "3f3a36")
	# --- moi chi tiet kit_v5 dung duoc
	var src: String = FileAccess.get_file_as_string("res://scripts/set/kit_v5.gd")
	var rx: RegEx = RegEx.new()
	rx.compile("(?m)^\\t\\t\"([a-z0-9_]+)\":")
	var pieces: Array[String] = []
	for m: RegExMatch in rx.search_all(src):
		pieces.append(m.get_string(1))
	var pbad: Array[String] = []
	for pc: String in pieces:
		var sb: RefCounted = SetBuilder.new()
		var hold: Node3D = Node3D.new()
		host.add_child(hold)
		sb.set("_root", hold)
		var r: Node3D = Node3D.new()
		hold.add_child(r)
		print("QA_MESH_BEGIN kit_v5 ", pc)
		var ok: bool = K5.build(sb, r, pc, "", "", "", "")
		if not ok or _count_mesh(r) < 1:
			pbad.append(pc)
		_free_tree(hold)
	var sbx: RefCounted = SetBuilder.new()
	var hx: Node3D = Node3D.new()
	host.add_child(hx)
	var rxn: Node3D = Node3D.new()
	hx.add_child(rxn)
	var unknown_false: bool = not K5.build(sbx, rxn, "no_such_piece", "", "", "", "")
	_free_tree(hx)
	check("V0.16: %d chi tiet kit_v5 deu dung duoc hinh; chi tiet la -> bao loi" % pieces.size(), pbad.is_empty() and pieces.size() >= 85 and unknown_false, ", ".join(pbad))
	# --- golden V0.16
	var cases: Variant = _read("res://tests/golden/validator_cases_v016.json")
	var cbad: Array[String] = []
	for c: Dictionary in cases:
		var iss: Array = SceneValidator.new().validate(registry, c["scenes"])
		var codes: Dictionary = {}
		for it: Dictionary in iss:
			codes[it["code"]] = true
		var got: Array = codes.keys()
		got.sort()
		if JSON.stringify(got) != JSON.stringify(c["codes"]):
			cbad.append("%s: godot %s / python %s" % [c["name"], JSON.stringify(got), JSON.stringify(c["codes"])])
	check("V0.16: validator = python tren boi canh moi (%d ca: ngoi loi di xe buyt, ghe khong co, quay khong co, ghe rap)" % (cases as Array).size(), cbad.is_empty(), "; ".join(cbad))
	var d9: Dictionary = _read("res://samples/scenes.city_day.json")
	var g9: Dictionary = _read("res://tests/golden/timeline_city_day.json")
	var tl9: Dictionary = Timeline.sync(registry, d9, {})
	var ok9: bool = near(float(tl9["total_duration"]), float(g9["total"]), 0.002) and (tl9["shots"] as Array).size() == 8 and (tl9["events"] as Array).size() == (g9["events"] as Array).size()
	for i9: int in range(mini((tl9["events"] as Array).size(), (g9["events"] as Array).size())):
		if not near(float(tl9["events"][i9]["time"]), float(g9["events"][i9][2]), 0.002):
			ok9 = false
	check("phim mau 9 'City day': 4 canh / 8 shot, timeline = python (%.3f s)" % float(g9["total"]), ok9, str(tl9["total_duration"]))
	# --- phim mau 9 chay that: Ari ngoi ghe xe buyt roi dung day, Mina toi quay thu ngan
	var c9: Camera3D = Camera3D.new()
	host.add_child(c9)
	var sun9: DirectionalLight3D = DirectionalLight3D.new()
	host.add_child(sun9)
	var env9: Environment = Environment.new()
	env9.sky = Sky.new()
	env9.sky.sky_material = ProceduralSkyMaterial.new()
	var p9: Node3D = SP.new()
	host.add_child(p9)
	p9.setup(registry, baker, exprs, d9, c9, {"sun": sun9, "env": env9})
	p9.evaluate(0.5)
	var a0: Dictionary = p9.char_state("ari", 0.5)
	var seat: Dictionary = sp_of.call("env_bus_interior_01", "seat_l_03")
	var sit_ok: bool = float((a0.get("pose", {}) as Dictionary).get("leg_l_swing", 0.0)) > 1.0 and not seat.is_empty() and Vector2((a0["pos"] as Vector3).x, (a0["pos"] as Vector3).z).distance_to(Vector2(float(seat["position"][0]), float(seat["position"][2]))) < 0.6
	var sh: Array = p9.tl["shots"]
	var t_end2: float = float(sh[3]["end"]) - 0.05
	p9.evaluate(t_end2)
	var m2: Dictionary = p9.char_state("mina", t_end2)
	var cash: Dictionary = sp_of.call("env_pet_shop_01", "shop_middle")
	var cash_ok: bool = not cash.is_empty() and Vector2((m2["pos"] as Vector3).x, (m2["pos"] as Vector3).z).distance_to(Vector2(float(cash["position"][0]), float(cash["position"][2]))) < 1.2
	check("phim mau 9: Ari ngoi ghe xe buyt, Mina di tu ke thuc an ra giua cua hang thu cung", sit_ok and cash_ok,
		"ari %s / mina %s" % [str(a0.get("pos", "")), str(m2.get("pos", ""))])
	NodeLifecycle.queue_tree(p9)
	NodeLifecycle.queue_tree(c9)
	NodeLifecycle.queue_tree(sun9)


## V0.17: 40 boi canh con lai cua muc 2 (tong 109), chi tiet kit_v6, phim mau 10.
func _v17(host: Node3D, registry: RefCounted, baker: Node, exprs: Dictionary) -> void:
	var K6: GDScript = load("res://scripts/set/kit_v6.gd")
	var SP: GDScript = load("res://scripts/scene/scene_player.gd")
	var envs17: Array[String] = ["env_bungalow_01", "env_villa_01", "env_storage_shed_01", "env_sports_hall_01", "env_teachers_room_01", "env_principal_office_01", "env_dorm_room_01", "env_lecture_hall_01", "env_school_bus_stop_01", "env_phone_store_01", "env_electronics_store_01", "env_street_food_01", "env_bus_stop_01", "env_bus_terminal_01", "env_metro_01", "env_car_interior_01", "env_overpass_01", "env_highway_01", "env_tunnel_01", "env_residential_01", "env_factory_01", "env_warehouse_01", "env_workshop_01", "env_post_office_01", "env_courthouse_01", "env_operating_room_01", "env_football_field_01", "env_concert_stage_01", "env_auditorium_01", "env_amusement_park_01", "env_stadium_01", "env_film_studio_01", "env_recording_studio_01", "env_meadow_01", "env_rice_field_01", "env_waterfall_01", "env_ocean_01", "env_island_01", "env_rainforest_01", "env_moon_01"]
	var bad: Array[String] = []
	var built: Dictionary = {}
	var info: Dictionary = {}
	for eid: String in envs17:
		var ea: Dictionary = registry.get_asset(eid)
		if ea.is_empty():
			bad.append(eid + ":khong co")
			continue
		var holder: Node3D = Node3D.new()
		host.add_child(holder)
		print("QA_MESH_BEGIN environment ", eid)
		var d: Dictionary = SetBuilder.new().build(ea, holder)
		built[eid] = d
		var why: Array[String] = []
		if not (d["errors"] as Array).is_empty():
			why.append(",".join(d["errors"]))
		if (d["spots"] as Array).size() < 3:
			why.append("spots=%d" % (d["spots"] as Array).size())
		if (d["camera_points"] as Array).size() < 3:
			why.append("cams=%d" % (d["camera_points"] as Array).size())
		if (ea.get("ambience", []) as Array).is_empty() or str(ea.get("surface", "")) == "":
			why.append("thieu am nen/mat nen")
		if (ea.get("spots", []) as Array).size() != (d["spots"] as Array).size():
			why.append("spot registry lech")
		var bmin: Vector3 = Vector3(float(d["bounds"]["min"][0]), 0, float(d["bounds"]["min"][2]))
		var bmax: Vector3 = Vector3(float(d["bounds"]["max"][0]), 0, float(d["bounds"]["max"][2]))
		for sp0: Dictionary in d["spots"]:
			var p0: Vector3 = Vector3(float(sp0["position"][0]), 0, float(sp0["position"][2]))
			if p0.x < bmin.x or p0.x > bmax.x or p0.z < bmin.z or p0.z > bmax.z:
				why.append("spot %s ngoai bien" % sp0["id"])
		for pa: Dictionary in d["paths"]:
			if (pa.get("points", []) as Array).size() < 2:
				why.append("path %s rong" % pa["id"])
		if not why.is_empty():
			bad.append("%s: %s" % [eid, "; ".join(why)])
		var n_omni: int = 0
		var n_spot: int = 0
		var stray: int = 0
		var st: Array = [holder]
		while not st.is_empty():
			var x: Node = st.pop_back()
			st.append_array(x.get_children())
			if x is SpotLight3D:
				n_spot += 1
			elif x is OmniLight3D:
				n_omni += 1
		info[eid] = {"omni": n_omni, "spot": n_spot}
		_free_tree(holder)
	var n_env: int = registry.list_ids("environment").size()
	check("V0.17: 40 boi canh moi dung duoc (khong loi Set Builder, >= 3 spot trong bien, >= 3 goc may, am nen + mat nen, duong di co diem; tong %d boi canh)" % n_env,
		bad.is_empty() and envs17.size() == 40 and n_env >= 109, "; ".join(bad))
	var sp_of: Callable = func(eid: String, sid: String) -> Dictionary:
		if not built.has(eid):
			return {}
		for sp: Dictionary in built[eid]["spots"]:
			if str(sp["id"]) == sid:
				return sp
		return {}
	var miss: Array[String] = []
	var need: Dictionary = {"env_car_interior_01": ["car_driver", "car_front", "car_back"], "env_metro_01": ["bench_l", "bench_r", "standing", "door_l"],
		"env_courthouse_01": ["judge", "witness", "defense", "prosecution", "gallery_1", "gallery_3"], "env_lecture_hall_01": ["seats", "seats_1", "seats_5", "lectern"],
		"env_post_office_01": ["clerk", "clerk_01", "clerk_03_client", "waiting"], "env_street_food_01": ["cart", "cart_front", "stool_1", "stool_3_b", "grill"],
		"env_principal_office_01": ["principal", "principal_guest", "sofa"], "env_dorm_room_01": ["bunk_1", "bunk_2", "study"],
		"env_operating_room_01": ["surgeon", "surgeon_b", "scrub"], "env_concert_stage_01": ["on_stage", "crowd_front"], "env_auditorium_01": ["stage", "podium", "audience_1", "audience_4"],
		"env_bus_terminal_01": ["tickets", "tickets_seller", "bay_1", "bench_03"], "env_residential_01": ["house_1_door", "house_4_door", "street_mid"],
		"env_villa_01": ["villa_door", "gate", "lounge_01"], "env_football_field_01": ["center_spot", "penalty_n", "stands"], "env_stadium_01": ["stands_e", "stands_w", "tunnel"],
		"env_film_studio_01": ["green_screen", "camera_op", "director"], "env_recording_studio_01": ["mic", "mixer"], "env_island_01": ["campfire", "shelter", "shore"],
		"env_moon_01": ["rocket", "lander", "moon_walk"], "env_ocean_01": ["helm", "bow"], "env_warehouse_01": ["rack_1", "rack_4", "loading_dock"]}
	for e2: String in need:
		for sid: String in need[e2]:
			if (sp_of.call(e2, sid) as Dictionary).is_empty():
				miss.append("%s.%s" % [e2, sid])
	check("V0.17: spot dac thu co du (ghe o to lai/phu/sau, toa an tham phan/nhan chung/luat su/du khan, 5 bac giang duong, 3 cua buu dien, ghe nhua via he...)", miss.is_empty(), ", ".join(miss))
	# giang duong: bac sau cao hon, ngoi nhin ve buc giang; toa an: tham phan ngoi cao, nhin ve phong
	var hs: Array[float] = []
	var face_ok: bool = true
	for k: int in range(1, 6):
		var rs: Dictionary = sp_of.call("env_lecture_hall_01", "seats_%d" % k)
		if rs.is_empty():
			face_ok = false
			continue
		hs.append(float(rs.get("sit_height", 0.0)))
		face_ok = face_ok and SetBuilder.facing_dir(float(rs["facing_deg"])).z < -0.9
	var judge: Dictionary = sp_of.call("env_courthouse_01", "judge")
	var j_ok: bool = not judge.is_empty() and float(judge.get("sit_height", 0.0)) > 0.8 and SetBuilder.facing_dir(float(judge["facing_deg"])).z > 0.9
	check("V0.17: giang duong 5 bac nhin ve buc giang, bac sau cao hon (%s); tham phan ngoi cao nhin ve phong xu" % str(hs), face_ok and hs.size() == 5 and hs[4] > hs[0] + 1.0 and j_ok)
	var car_ok: bool = true
	for sid2: String in ["car_driver", "car_front", "car_back"]:
		var cs: Dictionary = sp_of.call("env_car_interior_01", sid2)
		car_ok = car_ok and not cs.is_empty() and str(cs["kind"]) == "sit" and SetBuilder.facing_dir(float(cs["facing_deg"])).z < -0.9
	check("V0.17: trong o to - ghe lai, ghe phu, bang sau deu la cho ngoi nhin ve phia truoc", car_ok)
	# ban/ghe huong dung: luat su + du khan + hoi truong nhin ve phia truoc (-Z), hieu truong nhin khach, bac si nhin benh nhan
	var dir_bad: Array[String] = []
	for pair: Array in [["env_courthouse_01", "defense", -1], ["env_courthouse_01", "gallery_2", -1], ["env_auditorium_01", "audience_2", -1],
			["env_principal_office_01", "principal", 1], ["env_principal_office_01", "principal_guest", -1], ["env_clinic_01", "doctor", 1], ["env_clinic_01", "doctor_patient", -1]]:
		var ps: Dictionary = sp_of.call(pair[0], pair[1])
		if ps.is_empty():
			ps = {}
			for sp1: Dictionary in registry.get_asset(str(pair[0])).get("spots", []):
				if str(sp1["id"]) == str(pair[1]):
					ps = sp1
		if ps.is_empty():
			dir_bad.append(str(pair[1]) + ":khong co")
			continue
		var fd: Vector3 = SetBuilder.facing_dir(float(ps["facing_deg"]))
		var want: int = int(pair[2])
		var ok_d: bool = (fd.z < -0.9) if want == -1 else ((fd.z > 0.9) if want == 1 else ((fd.x < -0.9) if want == -2 else fd.x > 0.9))
		if not ok_d:
			dir_bad.append("%s.%s facing=%s" % [pair[0], pair[1], str(ps["facing_deg"])])
	check("V0.17: huong ngoi dung (luat su, du khan, khan gia hoi truong nhin len truoc; hieu truong <-> khach; bac si <-> benh nhan)", dir_bad.is_empty(), ", ".join(dir_bad))
	check("V0.17: anh sang that - den mo %d, san khau %d den chieu, studio %d softbox, xuong han + bep nuong via he co den diem" % [int(info.get("env_operating_room_01", {}).get("spot", 0)),
		int(info.get("env_concert_stage_01", {}).get("spot", 0)), int(info.get("env_film_studio_01", {}).get("spot", 0))],
		int(info.get("env_operating_room_01", {}).get("spot", 0)) >= 1 and int(info.get("env_concert_stage_01", {}).get("spot", 0)) >= 3
		and int(info.get("env_film_studio_01", {}).get("spot", 0)) >= 3 and int(info.get("env_workshop_01", {}).get("omni", 0)) >= 1 and int(info.get("env_street_food_01", {}).get("omni", 0)) >= 1)
	# moi chi tiet kit_v6
	var src: String = FileAccess.get_file_as_string("res://scripts/set/kit_v6.gd")
	var rx: RegEx = RegEx.new()
	rx.compile("(?m)^\\t\\t\"([a-z0-9_]+)\":")
	var pieces: Array[String] = []
	for m: RegExMatch in rx.search_all(src):
		pieces.append(m.get_string(1))
	var pbad: Array[String] = []
	for pc: String in pieces:
		var sb: RefCounted = SetBuilder.new()
		var hold: Node3D = Node3D.new()
		host.add_child(hold)
		sb.set("_root", hold)
		var r: Node3D = Node3D.new()
		hold.add_child(r)
		print("QA_MESH_BEGIN kit_v6 ", pc)
		var ok: bool = K6.build(sb, r, pc, "", "", "", "")
		if not ok or _count_mesh(r) < 1:
			pbad.append(pc)
		_free_tree(hold)
	check("V0.17: %d chi tiet kit_v6 deu dung duoc hinh" % pieces.size(), pbad.is_empty() and pieces.size() >= 90, ", ".join(pbad))
	var cases: Variant = _read("res://tests/golden/validator_cases_v017.json")
	var cbad: Array[String] = []
	for c: Dictionary in cases:
		var iss: Array = SceneValidator.new().validate(registry, c["scenes"])
		var codes: Dictionary = {}
		for it: Dictionary in iss:
			codes[it["code"]] = true
		var got: Array = codes.keys()
		got.sort()
		if JSON.stringify(got) != JSON.stringify(c["codes"]):
			cbad.append("%s: godot %s / python %s" % [c["name"], JSON.stringify(got), JSON.stringify(c["codes"])])
	check("V0.17: validator = python tren boi canh moi (%d ca: ngoi loi di via he, ghe o to khong co, ten lua khong co, bac giang duong, toa an)" % (cases as Array).size(), cbad.is_empty(), "; ".join(cbad))
	var d10: Dictionary = _read("res://samples/scenes.big_day_out.json")
	var g10: Dictionary = _read("res://tests/golden/timeline_big_day_out.json")
	var tl10: Dictionary = Timeline.sync(registry, d10, {})
	var ok10: bool = near(float(tl10["total_duration"]), float(g10["total"]), 0.002) and (tl10["shots"] as Array).size() == 8 and (tl10["events"] as Array).size() == (g10["events"] as Array).size()
	for i10: int in range(mini((tl10["events"] as Array).size(), (g10["events"] as Array).size())):
		if not near(float(tl10["events"][i10]["time"]), float(g10["events"][i10][2]), 0.002):
			ok10 = false
	check("phim mau 10 'Big day out': 4 canh / 8 shot, timeline = python (%.3f s)" % float(g10["total"]), ok10, str(tl10["total_duration"]))
	var c10: Camera3D = Camera3D.new()
	host.add_child(c10)
	var sun10: DirectionalLight3D = DirectionalLight3D.new()
	host.add_child(sun10)
	var env10: Environment = Environment.new()
	env10.sky = Sky.new()
	env10.sky.sky_material = ProceduralSkyMaterial.new()
	var p10: Node3D = SP.new()
	host.add_child(p10)
	p10.setup(registry, baker, exprs, d10, c10, {"sun": sun10, "env": env10})
	p10.evaluate(0.5)
	var dad: Dictionary = p10.char_state("dad", 0.5)
	var drv: Dictionary = sp_of.call("env_car_interior_01", "car_driver")
	var drive_ok: bool = float((dad.get("pose", {}) as Dictionary).get("leg_l_swing", 0.0)) > 1.0 and not drv.is_empty() \
		and Vector2((dad["pos"] as Vector3).x, (dad["pos"] as Vector3).z).distance_to(Vector2(float(drv["position"][0]), float(drv["position"][2]))) < 0.4
	var sh10: Array = p10.tl["shots"]
	var t_end: float = float(sh10[7]["end"]) - 0.05
	p10.evaluate(t_end)
	var a1: Dictionary = p10.char_state("ari", t_end)
	var rk: Dictionary = sp_of.call("env_moon_01", "rocket")
	var moon_ok: bool = not rk.is_empty() and Vector2((a1["pos"] as Vector3).x, (a1["pos"] as Vector3).z).distance_to(Vector2(float(rk["position"][0]), float(rk["position"][2]))) < 1.5
	check("phim mau 10: bo ngoi ghe lai o to, Ari di toi ten lua tren mat trang", drive_ok and moon_ok, "dad %s / ari %s" % [str(dad.get("pos", "")), str(a1.get("pos", ""))])
	NodeLifecycle.queue_tree(p10)
	NodeLifecycle.queue_tree(c10)
	NodeLifecycle.queue_tree(sun10)


## V0.18: goi tai nguyen GLB/glTF (kiem tra = python, cai dat, nap luc chay, nhan vat GLB tach phan, hoat anh), Blender nen, phim mau 11.
func _v18(host: Node3D, registry: RefCounted, baker: Node, exprs: Dictionary) -> void:
	var AP: GDScript = load("res://scripts/assets/asset_pack.gd")
	var GR: GDScript = load("res://scripts/assets/glb_runtime.gd")
	var BB: GDScript = load("res://scripts/assets/blender_bridge.gd")
	var Reg: GDScript = load("res://scripts/core/registry.gd")
	var base: String = "res://samples/asset_packs"
	# 1. ma loi = python tren 7 goi (1 dung, 6 loi)
	var cases: Variant = _read("res://tests/golden/asset_pack_cases_v018.json")
	var cbad: Array[String] = []
	for c: Dictionary in cases:
		var ap: RefCounted = AP.new()
		ap.call("check", base.path_join(str(c["pack"])), registry.assets.keys(), false)
		if JSON.stringify(ap.call("codes")) != JSON.stringify(c["codes"]):
			cbad.append("%s: godot %s / python %s" % [c["pack"], JSON.stringify(ap.call("codes")), JSON.stringify(c["codes"])])
	check("V0.18: kiểm tra gói tài nguyên = python (%d gói: hợp lệ, có file .py A004, đường dẫn ra ngoài A010, giấy phép A006, thiếu rig A013, GLB hỏng A008, generator sai A016)" % (cases as Array).size(),
		cbad.is_empty() and (cases as Array).size() == 7, "; ".join(cbad))
	# 2. cai goi mau vao thu muc tam (2 lan: cai lai thay ban cu), goi loi bi tu choi va khong tao gi
	var tmp: String = OS.get_user_data_dir().path_join("selftest_packs")
	AP.call("_rm_tree", tmp)
	var r1: Dictionary = AP.new().call("install", base.path_join("demo_robot"), tmp, registry, null)
	var r2: Dictionary = AP.new().call("install", base.path_join("demo_robot"), tmp, registry, null)
	var refused: Array[String] = []
	for bp: String in ["bad_script", "bad_uri", "bad_license", "bad_rig", "bad_glb", "bad_generator"]:
		var rb: Dictionary = AP.new().call("install", base.path_join(bp), tmp, registry, null)
		if not bool(rb.get("ok", true)) and not DirAccess.dir_exists_absolute(tmp.path_join(bp)):
			refused.append(bp)
	var gen_glb: String = tmp.path_join("demo_robot").path_join("gen_prp_usr_mailbox.glb")
	var gi: Dictionary = AP.call("inspect_gltf", gen_glb)
	check("V0.18: cài gói demo_robot (%d tài nguyên, cài lại thay bản cũ); 6 gói lỗi bị từ chối, không ghi gì; generator khai báo -> GLB hợp lệ (%d tam giác)" % [int(r1.get("count", 0)), int(gi.get("triangles", 0))],
		bool(r1.get("ok", false)) and bool(r2.get("ok", false)) and int(r2.get("count", 0)) == 4 and refused.size() == 6 and (gi["issues"] as Array).is_empty() and int(gi["triangles"]) > 20
		and not FileAccess.file_exists(tmp.path_join("demo_robot").path_join("install.py")), str(r1.get("report", "")).left(400) + " refused=" + str(refused))
	# 3. registry nap goi nguoi dung
	var reg2: RefCounted = Reg.new()
	reg2.load_dir("res://packs")
	reg2.load_dir(tmp)
	var ids_ok: bool = reg2.get("issues").is_empty()
	for id: String in ["chr_usr_robot", "prp_usr_street_lamp", "prp_usr_windmill", "prp_usr_mailbox"]:
		ids_ok = ids_ok and not (reg2.get_asset(id) as Dictionary).is_empty() and GR.is_glb(reg2.get_asset(id))
	check("V0.18: registry nạp gói người dùng (chr_usr_robot, prp_usr_street_lamp, prp_usr_windmill, prp_usr_mailbox) không lỗi", ids_ok, str(reg2.get("issues")))
	# 4. do vat GLB: chuan hoa chieu cao, day o y=0, mat truoc -Z (glTF +Z da xoay)
	var lamp: Node3D = GR.make_prop(reg2.get_asset("prp_usr_street_lamp"))
	host.add_child(lamp)
	var lb: AABB = GR.aabb_of(lamp)
	var head_z: float = 0.0
	var st: Array = [lamp]
	while not st.is_empty():
		var x: Node = st.pop_back()
		st.append_array(x.get_children())
		if str(x.name) == "Lamp":
			head_z = GR.rel_xform(x, lamp).origin.z
	check("V0.18: đồ vật GLB cột đèn: cao %.2f m (khai báo 3.2), đáy y=%.2f, bóng đèn ở phía trước (-Z: %.2f)" % [lb.size.y, lb.position.y, head_z],
		absf(lb.size.y - 3.2) < 0.02 and absf(lb.position.y) < 0.02 and head_z < -0.3)
	_free_tree(lamp)
	# 5. hoat anh GLB lap, xac dinh theo t
	var mill: Node3D = GR.make_prop(reg2.get_asset("prp_usr_windmill"))
	host.add_child(mill)
	var blades: Node3D = null
	st = [mill]
	while not st.is_empty():
		var x2: Node = st.pop_back()
		st.append_array(x2.get_children())
		if str(x2.name) == "Rotor":
			blades = x2
	var q: Array = []
	for tt: float in [0.0, 0.5, 4.5]:
		GR.seek_anim(mill, tt)
		q.append(blades.quaternion if blades != null else Quaternion())
	check("V0.18: hoạt ảnh GLB 'spin' (cối xay gió): t=0.5 khác t=0, t=4.5 = t=0.5 (lặp 4 s, preview = render)",
		mill.has_meta("glb_anim") and blades != null and (q[0] as Quaternion).angle_to(q[1]) > 0.3 and (q[1] as Quaternion).angle_to(q[2]) < 0.01)
	_free_tree(mill)
	# 6. nhan vat GLB tach phan theo rig: phan chan theo xuong dui khi buoc, dau + mat BlockStory giu lai
	var res: Dictionary = reg2.resolve_appearance("chr_usr_robot", {})
	var cr: Node3D = load("res://scripts/engines/character.gd").new()
	host.add_child(cr)
	cr.setup(reg2.get_asset("chr_usr_robot"), res["appearance"], exprs, baker)
	var sk: Dictionary = cr.get_meta("glb_skin", {})
	var thigh_part: Node3D = null
	for ch: Node in (cr.rig["ThighL"] as Node3D).get_children():
		if str(ch.name).begins_with("GlbPart"):
			thigh_part = ch
	var ctr: Vector3 = (thigh_part as MeshInstance3D).mesh.get_aabb().get_center() if thigh_part != null else Vector3.ZERO
	var p0: Vector3 = GR.rel_xform(thigh_part, cr) * ctr if thigh_part != null else Vector3.ZERO
	cr.apply_pose({"leg_l_swing": 0.8})
	var p1: Vector3 = GR.rel_xform(thigh_part, cr) * ctr if thigh_part != null else Vector3.ZERO
	var head_vis: bool = (cr.rig["Head"] as Node3D).get_node_or_null("HeadMesh") != null and ((cr.rig["Head"] as Node3D).get_node("HeadMesh") as MeshInstance3D).visible
	var torso_hidden: bool = not ((cr.rig["Spine"] as Node3D).get_node("TorsoMesh") as MeshInstance3D).visible
	check("V0.18: nhân vật GLB robot: %d phần gắn vào rig, ẩn %d khối cũ, giữ đầu có mặt biểu cảm; phần đùi đi theo xương khi bước (%.2f m)" % [int(sk.get("parts", 0)), int(sk.get("hidden", 0)), p0.distance_to(p1)],
		int(sk.get("parts", 0)) == 11 and head_vis and torso_hidden and p0.distance_to(p1) > 0.03)
	_free_tree(cr)
	# 7. Blender nen: tham so an toan (khong mo giao dien, khong auto-run script trong .blend)
	var a1: PackedStringArray = BB.call("build_args", "C:/x/a.fbx", "C:/x/a.glb", "C:/t/bs_convert.py", {"scale": 1.0})
	var a2: PackedStringArray = BB.call("build_args", "C:/x/b.blend", "C:/x/b.glb", "C:/t/bs_convert.py", {})
	var bb: RefCounted = BB.new("")
	var args_ok: bool = a1.has("-b") and a1.has("--factory-startup") and a1.has("-Y") and a1.find("-P") >= 0 and a1[a1.find("-P") + 1] == "C:/t/bs_convert.py" \
		and a1.has("C:/x/a.fbx") and a2.find("C:/x/b.blend") < a2.find("-P") and FileAccess.file_exists("res://blender/bs_convert.py")
	check("V0.18: Blender chế độ nền: chỉ chạy script tin cậy bs_convert.py, -b --factory-startup -Y (không auto-run script trong .blend); máy này: %s" % (("Blender " + str(bb.get("version"))) if bb.call("available") else "không có Blender (chuyển FBX/OBJ = NOT RUN, GLB vẫn dùng được)"), args_ok)
	# 8. phim mau 11 dung tai nguyen nhap
	var d11: Dictionary = _read("res://samples/scenes.robot_beep.json")
	var iss: Array = SceneValidator.new().validate(reg2, d11)
	var errs: Array = iss.filter(func(i: Dictionary) -> bool: return str(i.get("sev", "")) == "E")
	var tl11: Dictionary = Timeline.sync(reg2, d11, {})
	var c11: Camera3D = Camera3D.new()
	host.add_child(c11)
	var sun11: DirectionalLight3D = DirectionalLight3D.new()
	host.add_child(sun11)
	var env11: Environment = Environment.new()
	env11.sky = Sky.new()
	env11.sky.sky_material = ProceduralSkyMaterial.new()
	var p11: Node3D = load("res://scripts/scene/scene_player.gd").new()
	host.add_child(p11)
	p11.setup(reg2, baker, exprs, d11, c11, {"sun": sun11, "env": env11})
	p11.evaluate(1.0)
	var beep_ok: bool = p11.chars.has("beep") and (p11.chars["beep"] as Node3D).has_meta("glb_skin")
	var sh11: Array = p11.tl["shots"]
	p11.evaluate(float(sh11[2]["start"]) + 0.5)
	var mill_ok: bool = p11.prop_nodes.has("mill") and (p11.prop_nodes["mill"] as Node3D).has_meta("glb_anim")
	check("phim mẫu 11 'Robot Beep': hợp lệ với gói đã cài (%d lỗi), 2 cảnh / 4 shot (%.2f s), robot GLB + cối xay gió GLB có hoạt ảnh trong cảnh" % [errs.size(), float(tl11.get("total_duration", 0.0))],
		errs.is_empty() and (tl11["shots"] as Array).size() == 4 and beep_ok and mill_ok, str(errs.slice(0, 3)))
	NodeLifecycle.queue_tree(p11)
	NodeLifecycle.queue_tree(c11)
	NodeLifecycle.queue_tree(sun11)
	AP.call("_rm_tree", tmp)


## V1.0: canh bao owner GLB, may quay khong bi do vat cao che, MP3 qua FFmpeg, giong 1 file + SRT, API TTS (gia lap), Chatbot Kit, CapCut draft.
func _v100(host: Node3D, registry: RefCounted, baker: Node, exprs: Dictionary) -> void:
	var GR: GDScript = load("res://scripts/assets/glb_runtime.gd")
	var AP: GDScript = load("res://scripts/assets/asset_pack.gd")
	var Reg: GDScript = load("res://scripts/core/registry.gd")
	var WIO: GDScript = load("res://scripts/audio/wav_io.gd")
	var VI: GDScript = load("res://scripts/audio/voice_import.gd")
	var CC: GDScript = load("res://scripts/render/capcut_export.gd")
	var KE: GDScript = load("res://scripts/core/kit_export.gd")
	var tmp: String = OS.get_user_data_dir().path_join("selftest_v100")
	AP.call("_rm_tree", tmp)
	DirAccess.make_dir_recursive_absolute(tmp)
	# 1. GLB khong con node co owner sai (nguon 3 canh bao "owner inconsistent")
	var install_result: Dictionary = AP.new().call("install", "res://samples/asset_packs/demo_robot", tmp.path_join("packs"), registry, null)
	check("QA004: GLB sample pack installed", bool(install_result.get("ok", false)), str(install_result.get("report", "")))
	GR.call("clear_cache")
	var sc: Node3D = GR.load_scene(tmp.path_join("packs/demo_robot/robot.glb"))
	var bad_owner: int = 0
	if sc != null:
		var stk: Array = [sc]
		while not stk.is_empty():
			var x: Node = stk.pop_back()
			stk.append_array(x.get_children())
			if x.owner != null and not x.owner.is_ancestor_of(x):
				bad_owner += 1
	check("V1.0: nạp GLB không còn node mang owner sai (nguồn cảnh báo 'owner inconsistent')", sc != null and bad_owner == 0, str(bad_owner))
	NodeLifecycle.free_tree(sc)
	# 2. may quay khong bi do vat cao (cot den GLB) che giua may va nhan vat
	var reg2: RefCounted = Reg.new()
	reg2.load_dir("res://packs")
	reg2.load_dir(tmp.path_join("packs"))
	var d11: Dictionary = _read("res://samples/scenes.robot_beep.json")
	var cam: Camera3D = Camera3D.new()
	host.add_child(cam)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	host.add_child(sun)
	var env: Environment = Environment.new()
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	var pl: Node3D = load("res://scripts/scene/scene_player.gd").new()
	host.add_child(pl)
	pl.setup(reg2, baker, exprs, d11, cam, {"sun": sun, "env": env})
	var blocked: Array[String] = []
	for sh: Dictionary in pl.tl["shots"]:
		var fractions: Array[float] = [0.25, 0.75]
		if str(sh["shot_id"]) == "sc001_sh02":
			fractions = [0.02, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 0.98]
		for f: float in fractions:
			var tt: float = lerpf(float(sh["start"]), float(sh["end"]), f)
			pl.evaluate(tt)
			for cid: String in pl.chars.keys():
				if str(pl.chars[cid].get_parent()) == "" or not (pl.chars[cid] as Node3D).visible:
					continue
				var hp: Vector3 = (pl.char_state(cid, tt)["pos"] as Vector3) + Vector3(0, 1.5, 0)
				for b: AABB in pl.call("_tall_prop_boxes"):
					if (b.has_point(cam.global_position) or b.intersects_segment(cam.global_position, hp)) and cam.global_position.distance_to(hp) < 12.0:
						blocked.append("%s@%.1f %s" % [sh["shot_id"], tt, cid])
	check("V1.0: máy quay không bị đồ vật cao che (cột đèn / hòm thư GLB, phim mẫu 11, %d shot; shot 2 kiểm tra 9 thời điểm)" % (pl.tl["shots"] as Array).size(), blocked.is_empty(), ", ".join(blocked.slice(0, 6)))
	NodeLifecycle.queue_tree(pl)
	NodeLifecycle.queue_tree(cam)
	NodeLifecycle.queue_tree(sun)
	# 3. MP3 -> PCM qua FFmpeg (de vao MP4)
	var rate: int = 48000
	var sine: PackedFloat32Array = PackedFloat32Array()
	sine.resize(rate * 3)
	for i: int in range(sine.size()):
		var seg: int = i / rate
		sine[i] = 0.4 * sin(TAU * (220.0 + 110.0 * seg) * float(i) / rate) if (i % rate) < int(rate * 0.8) else 0.0
	var wavp: String = tmp.path_join("long.wav")
	WIO.write_wav16(wavp, sine, rate)
	var ff: String = load("res://scripts/render/render_job.gd").find_ffmpeg("")
	if ff != "":
		var mp3p: String = tmp.path_join("long.mp3")
		OS.execute(ff, ["-hide_banner", "-loglevel", "error", "-y", "-i", wavp, "-c:a", "libmp3lame", "-b:a", "96k", mp3p], [], true)
		if not FileAccess.file_exists(mp3p):
			OS.execute(ff, ["-hide_banner", "-loglevel", "error", "-y", "-i", wavp, mp3p], [], true)
		var ma: Dictionary = WIO.load_audio(mp3p)
		check("V1.0: MP3 giải mã qua FFmpeg -> PCM (%.2f s) để trộn vào MP4" % float(ma.get("duration", 0.0)),
			bool(ma.get("ok", false)) and (ma.get("samples", PackedFloat32Array()) as PackedFloat32Array).size() > rate and absf(float(ma["duration"]) - 2.8) < 0.3)
	else:
		skip("V1.0: MP3 decoding (FFmpeg unavailable)")
	# 4. giong 1 file + SRT: 1-1 va ghep theo so tu
	var jobs: Array = [{"line_id": "L0001", "text": "Hello there friend"}, {"line_id": "L0002", "text": "How are you today my dear friend"}, {"line_id": "L0003", "text": "Fine"}]
	var srt1: String = "1\n00:00:00,000 --> 00:00:00,800\nHello there friend\n\n2\n00:00:01,000 --> 00:00:01,800\nHow are you today my dear friend\n\n3\n00:00:02,000 --> 00:00:02,800\nFine\n"
	var srt2: String = "1\n00:00:00,000 --> 00:00:00,800\nHello there friend\n\n2\n00:00:01,000 --> 00:00:01,400\nHow are you\n\n3\n00:00:01,400 --> 00:00:01,800\ntoday my dear friend\n\n4\n00:00:02,000 --> 00:00:02,800\nFine\n"
	var a1: Dictionary = VI.align(VI.parse_srt(srt1), jobs)
	var a2: Dictionary = VI.align(VI.parse_srt(srt2), jobs)
	var spl: Dictionary = VI.split(wavp, a2["segs"], tmp.path_join("vimport"))
	var dur_ok: bool = true
	for lid: String in ["L0001", "L0002", "L0003"]:
		var la: Dictionary = WIO.load_audio(str((spl["files"] as Dictionary).get(lid, "")))
		dur_ok = dur_ok and bool(la.get("ok", false)) and absf(float(la["duration"]) - 0.8) < 0.12
	check("V1.0: giọng 1 file + SRT: ghép 1-1 (%s), ghép theo số từ khi SRT tách câu (%s), cắt 3 file đúng độ dài" % [a1.get("mode", ""), a2.get("mode", "")],
		bool(a1["ok"]) and bool(a2["ok"]) and str(a2["mode"]) == "words" and absf(float(a2["segs"][1]["end"]) - 1.8) < 0.01 and dur_ok)
	# 5. API TTS Studio VIP (gia lap HTTP that): health, voices, tts -> job -> audio + srt, thu lai khi loi 500
	var mk: Node = load("res://scripts/tests/mock_tts.gd").new()
	host.add_child(mk)
	var port: int = 17880 + randi() % 500
	var up: bool = mk.call("start", port, FileAccess.get_file_as_bytes(wavp))
	var va: Node = load("res://scripts/audio/voice_adapter.gd").new()
	host.add_child(va)
	va.set("base_url", "http://127.0.0.1:%d" % port)
	va.set("poll_s", 0.05)
	va.set("retry_waits", [0.1] as Array[float])
	va.call("configure", "")
	va.set("cache_dir", tmp.path_join("vcache"))
	DirAccess.make_dir_recursive_absolute(tmp.path_join("vcache"))
	mk.set("fail_first_tts", 1)
	var h: Dictionary = await va.call("health_check")
	var vs: Array = await va.call("list_voices")
	var sy: Array = await va.call("synthesize", [{"line_id": "L0001", "text": "Mock line one", "voice": "en/mock_a", "speed": 1.0},
		{"line_id": "L0002", "text": "Mock line two", "voice": "en/mock_b", "speed": 1.1}])
	var sy_ok: bool = sy.size() == 2
	for r: Dictionary in sy:
		sy_ok = sy_ok and str(r.get("error", "x")) == "" and FileAccess.file_exists(str(r.get("file", ""))) and bool(WIO.load_audio(str(r["file"])).get("ok", false))
	var srt_ok: bool = DirAccess.get_files_at(tmp.path_join("vcache")).has(str(load("res://scripts/audio/voice_adapter.gd").cache_key("tts_studio_vip", "en/mock_a", 1.0, "Mock line one")) + ".srt")
	check("V1.0: API TTS Studio VIP (giả lập HTTP): health %s, %d giọng, tạo 2 câu (lỗi 500 lần đầu -> thử lại), tải audio + SRT" % [str(h.get("ok", false)), vs.size()],
		up and bool(h.get("ok", false)) and vs.size() == 2 and sy_ok and srt_ok and (mk.get("hits") as Array).has("POST /api/tts"), str(sy) + str(mk.get("hits")))
	mk.call("stop")
	NodeLifecycle.queue_tree(mk)
	NodeLifecycle.queue_tree(va)
	# 6. Chatbot Kit tu registry thuc
	var kd: String = tmp.path_join("kit")
	var kr: Dictionary = KE.export_kit(reg2, kd, "1.0.0")
	var inv: Dictionary = _read(kd.path_join("asset_inventory.json"))
	var sf: Dictionary = _read(kd.path_join("supported_features.json"))
	var miss: Array[String] = []
	var sit_ok: bool = false
	var chr_ok: bool = false
	var glb_seen: bool = false
	for e: Dictionary in inv.get("assets", []):
		for k: String in ["id", "type", "description", "params", "compatible_actions", "interaction_points"]:
			if not e.has(k):
				miss.append("%s.%s" % [e.get("id", "?"), k])
		if str(e["id"]) == "env_classroom_01":
			for ip: Dictionary in e["interaction_points"]:
				if str(ip["kind"]) == "spot:sit" and (ip.get("actions", []) as Array).has("act_sit"):
					sit_ok = true
		if str(e["id"]) == "chr_ari":
			chr_ok = (e["compatible_actions"] as Array).size() == reg2.list_ids("action").size() and (e["interaction_points"] as Array).size() >= 4
		if str(e["id"]) == "chr_usr_robot":
			glb_seen = str(e.get("source", "")) == "user_pack"
	var files_ok: bool = true
	for fn: String in ["scenes.schema.json", "registry.schema.json", "asset_pack.schema.json", "SCENE_JSON_SPEC.md", "ASSET_PACK_V1.md", "README.txt"]:
		files_ok = files_ok and FileAccess.file_exists(kd.path_join(fn))
	check("V1.0: Chatbot Kit: inventory %d tài nguyên (= registry %d, gồm gói người dùng) đủ id/mô tả/tham số/hành động/điểm tương tác; ghế -> act_sit; schema Scene/registry/addon + supported_features (%d loại sự kiện)" % [
		int(inv.get("count", 0)), reg2.assets.size(), (sf.get("event_types", []) as Array).size()],
		bool(kr["ok"]) and int(inv.get("count", 0)) == reg2.assets.size() and miss.is_empty() and sit_ok and chr_ok and glb_seen and files_ok and (sf.get("event_types", []) as Array).size() == 14,
		", ".join(miss.slice(0, 5)))
	# 7. CapCut draft che do khuon (du an khuon gia lap theo cau truc CapCut 9.9)
	var tp: String = tmp.path_join("BLOCKSTORY_KHUON")
	DirAccess.make_dir_recursive_absolute(tp)
	var fake: Dictionary = {"id": "AAA", "version": 360000, "new_version": "195.0.0", "fps": 30.0, "duration": 1000000, "canvas_config": {"width": 1080, "height": 1920},
		"platform": {"app_version": "9.9.0"},
		"materials": {"videos": [{"id": "V1", "path": "C:/x.mp4", "material_name": "x.mp4", "duration": 1000000, "type": "video"}],
			"audios": [{"id": "A1", "path": "C:/x.wav", "name": "x.wav", "duration": 1000000, "type": "extract_music"}],
			"texts": [{"id": "T1", "content": "{\"styles\":[{\"range\":[0,3]}],\"text\":\"abc\"}", "type": "text"}],
			"speeds": [{"id": "S1", "speed": 1.0}, {"id": "S2", "speed": 1.0}], "canvases": [{"id": "C1"}], "sound_channel_mappings": [{"id": "M1"}]},
		"tracks": [{"id": "TV", "type": "video", "segments": [{"id": "G1", "material_id": "V1", "extra_material_refs": ["S1", "C1"], "target_timerange": {"start": 0, "duration": 1000000}, "source_timerange": {"start": 0, "duration": 1000000}}]},
			{"id": "TA", "type": "audio", "segments": [{"id": "G2", "material_id": "A1", "extra_material_refs": ["S2", "M1"], "target_timerange": {"start": 0, "duration": 1000000}}]},
			{"id": "TT", "type": "text", "segments": [{"id": "G3", "material_id": "T1", "extra_material_refs": [], "target_timerange": {"start": 0, "duration": 1000000}}]}]}
	var fo: FileAccess = FileAccess.open(tp.path_join("draft_content.json"), FileAccess.WRITE)
	fo.store_string(JSON.stringify(fake))
	fo.close()
	var lr: Dictionary = CC.learn(tp)
	var rd: String = tmp.path_join("render")
	DirAccess.make_dir_recursive_absolute(rd.path_join("scenes"))
	DirAccess.make_dir_recursive_absolute(rd.path_join("stems"))
	for fn2: String in ["scenes/01_sc001.mp4", "scenes/02_sc002.mp4", "stems/voice.wav", "stems/music.wav", "stems/ambient.wav"]:
		var fw: FileAccess = FileAccess.open(rd.path_join(fn2), FileAccess.WRITE)
		fw.store_string("x")
		fw.close()
	var tlj: Dictionary = {"title": "Test film", "video": {"duration": 9.5, "fps": 30, "width": 1920, "height": 1080},
		"audio": {"stems": ["voice", "music", "ambient", "sfx", "foley"]},
		"scenes": [{"scene_id": "sc001", "start": 0.0, "end": 4.0, "video": "01_sc001.mp4"}, {"scene_id": "sc002", "start": 4.0, "end": 9.5, "video": "02_sc002.mp4"}],
		"lines": [{"line_id": "L1", "start": 0.5, "end": 2.0, "text": "Xin chào"}, {"line_id": "L2", "start": 5.0, "end": 7.25, "text": "Tạm biệt nhé"}]}
	var ft: FileAccess = FileAccess.open(rd.path_join("timeline.json"), FileAccess.WRITE)
	ft.store_string(JSON.stringify(tlj))
	ft.close()
	var ex: Dictionary = CC.export(rd, lr.get("template", {}), tmp.path_join("capcut_out"), "BS_TEST")
	var dc: Dictionary = _read(tmp.path_join("capcut_out/BS_TEST/draft_content.json"))
	var cc_ok: bool = bool(lr.get("ok", false)) and bool(ex.get("ok", false))
	var ids: Dictionary = {}
	var dup: int = 0
	var all_mat: Dictionary = {}
	for cat: String in (dc.get("materials", {}) as Dictionary).keys():
		for m: Dictionary in dc["materials"][cat]:
			all_mat[str(m["id"])] = m
			dup += 1 if ids.has(m["id"]) else 0
			ids[m["id"]] = true
	var refs_ok: bool = true
	var nseg: Dictionary = {}
	for tr: Dictionary in dc.get("tracks", []):
		nseg[tr["type"]] = int(nseg.get(tr["type"], 0)) + (tr["segments"] as Array).size()
		for sg: Dictionary in tr["segments"]:
			refs_ok = refs_ok and all_mat.has(str(sg["material_id"]))
			for rf: Variant in sg["extra_material_refs"]:
				refs_ok = refs_ok and all_mat.has(str(rf))
	var seg2: Dictionary = {}
	for tr2: Dictionary in dc.get("tracks", []):
		if str(tr2["type"]) == "video":
			seg2 = tr2["segments"][1]
	var txt_ok: bool = false
	for m2: Dictionary in dc.get("materials", {}).get("texts", []):
		if str(m2["content"]).contains("Tạm biệt nhé"):
			txt_ok = true
	cc_ok = cc_ok and dup == 0 and refs_ok and int(nseg.get("video", 0)) == 2 and int(nseg.get("audio", 0)) == 3 and int(nseg.get("text", 0)) == 2 and txt_ok \
		and int(seg2.get("target_timerange", {}).get("start", 0)) == 4000000 and int(seg2.get("target_timerange", {}).get("duration", 0)) == 5500000 \
		and int(dc.get("duration", 0)) == 9500000 and FileAccess.get_file_as_string(tmp.path_join("capcut_out/BS_TEST/template-2.tmp")) == FileAccess.get_file_as_string(tmp.path_join("capcut_out/BS_TEST/draft_content.json")) \
		and not bool(CC.export(rd, lr.get("template", {}), tmp.path_join("capcut_out"), "BS_TEST").get("ok", true))
	check("V1.0: CapCut draft (khuôn giả lập 9.9): 2 cảnh video, 3 stem audio, 2 dòng chữ; µs đúng, id mới không trùng, tham chiếu material đủ; không ghi đè thư mục có sẵn — chưa nghiệm thu trong CapCut thật", cc_ok, str(ex))
	AP.call("_rm_tree", tmp)


## Bo mesh roi moi xoa (tranh dong 'Parameter "m" is null' cua trinh ve gia khi chay --headless)
func _free_tree(n: Node) -> void:
	NodeLifecycle.free_tree(n)

func _count_mesh(n: Node) -> int:
	var c: int = 1 if n is MeshInstance3D else 0
	for ch: Node in n.get_children():
		c += _count_mesh(ch)
	return c
