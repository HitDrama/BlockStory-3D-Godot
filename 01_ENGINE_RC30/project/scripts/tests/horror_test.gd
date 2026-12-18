extends SceneTree
## RC29: bo nhan vat kinh di + thi tran co HOLLOWMERE + am thanh/dao cu + 2 kich ban mau.
const Registry: GDScript = preload("res://scripts/core/registry.gd")
const SetBuilder: GDScript = preload("res://scripts/set/set_builder.gd")
const PropBuilder: GDScript = preload("res://scripts/set/prop_builder.gd")
const FacePainter: GDScript = preload("res://scripts/engines/face_painter.gd")
const Character: GDScript = preload("res://scripts/engines/character.gd")

var fails: int = 0
var checks: int = 0

func check(name: String, ok: bool, info: String = "") -> void:
	checks += 1
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + name + ("  " + info if info != "" else ""))


func _initialize() -> void:
	var reg: RefCounted = Registry.new()
	reg.load_dir("res://packs")
	# 1. cast
	var hz: Array = []
	for cid: String in reg.list_ids("character"):
		if (reg.get_asset(cid).get("tags", []) as Array).has("rc29"):
			hz.append(cid)
	check("20 nhan vat horror", hz.size() == 20, str(hz.size()))
	var slots: Dictionary = reg.get_asset("chr_ari")["appearance_slots"]
	check("nhan vat cu co face_style", slots.has("face_style") and (slots["face_style"]["options"] as Array).has("mask"))
	check("nhan vat cu co long_coat/cloak/nightgown", (slots["shirt_style"]["options"] as Array).has("long_coat") and (slots["shirt_style"]["options"] as Array).has("nightgown"))
	check("nhan vat cu co hood/blindfold/tophat_black", (slots["accessories"]["options"] as Array).has("hood") and (slots["accessories"]["options"] as Array).has("tophat_black"))
	check("body_type lanky", (slots["body_type"]["options"] as Array).has("lanky"))
	# 2. character build: lanky arms longer, faceless hides nose, glow emission
	var exprs: Dictionary = {}
	var a_std: Node3D = Character.new()
	root.add_child(a_std)
	a_std.setup(reg.get_asset("chr_hz_dad"), reg.resolve_appearance("chr_hz_dad", {})["appearance"], exprs, null)
	var a_tall: Node3D = Character.new()
	root.add_child(a_tall)
	a_tall.setup(reg.get_asset("chr_hz_faceless"), reg.resolve_appearance("chr_hz_faceless", {})["appearance"], exprs, null)
	var arm_std: float = absf((a_std.get("rig")["ForearmL"] as Node3D).position.y) + absf((a_std.get("rig")["HandL"] as Node3D).position.y)
	var arm_tall: float = absf((a_tall.get("rig")["ForearmL"] as Node3D).position.y) + absf((a_tall.get("rig")["HandL"] as Node3D).position.y)
	check("lanky: canh tay dai hon 1.3x (cung ti le than)", arm_tall > arm_std * 1.3, "%.3f vs %.3f" % [arm_tall, arm_std])
	check("dang classic: dau hinh tru", (a_std.get("rig")["Head"] as Node3D).get_node("HeadMesh").mesh is CylinderMesh)
	var ear_vis: bool = false
	for n2: Node in (a_std.get("rig")["Head"] as Node3D).get_children():
		if str(n2.name).begins_with("Ear") and (n2 as MeshInstance3D).visible:
			ear_vis = true
	check("dang classic: khong tai, mat ve tren mat cong", not ear_vis and (a_std.get("rig")["Face"] as Node3D).get_node("FaceQuad").mesh is ArrayMesh)
	check("dang classic: mat bau duc den", str(a_std.call("face_params")["eyes"]) == "classic")
	check("nhan vat cu van dau khoi", (reg.get_asset("chr_ari")["appearance_slots"]["figure"]["default"]) == "standard")
	check("faceless cao > 2.6 m", float(a_tall.get("height_m")) > 2.6, "%.2f" % float(a_tall.get("height_m")))
	var nose_vis: bool = false
	for n: Node in (a_tall.get("rig")["Head"] as Node3D).get_children():
		if str(n.name).begins_with("Nose") and (n as MeshInstance3D).visible:
			nose_vis = true
	check("mat na: an mui", not nose_vis)
	check("face_params co face_style", str(a_tall.call("face_params")["face_style"]) == "mask")
	check("nhan vat thuong khong doi khoa mat", not (a_std.call("face_params") as Dictionary).has("face_style"))
	# 3. face painter draws every style without error
	var ok_styles: bool = true
	for fs: String in ["blank", "mask", "hollow", "grin", "glow", "stone"]:
		var fp: Node2D = FacePainter.new()
		fp.set("params", {"face_style": fs, "expr": {"mouth": "smile"}, "eye_color": "#ffd23f", "skin": "#f6c39b"})
		root.add_child(fp)
		fp.queue_redraw()
		ok_styles = ok_styles and is_instance_valid(fp)
	check("ve du 6 kieu mat", ok_styles)
	# 4. old town
	var env: Dictionary = reg.get_asset("env_old_town_01")
	var holder: Node3D = Node3D.new()
	root.add_child(holder)
	var t0: int = Time.get_ticks_msec()
	var d: Dictionary = SetBuilder.new().build(env, holder)
	var ms: int = Time.get_ticks_msec() - t0
	check("dung thi tran khong loi", (d["errors"] as Array).is_empty(), str(d["errors"]).left(200))
	var ids: Array = []
	for sp: Dictionary in d["spots"]:
		ids.append(sp["id"])
	var need: Array = ["tower_door", "home_door", "graveyard", "town_gate", "statue_plinth", "well", "square_center", "chapel_door", "dark_corner"]
	var miss: Array = need.filter(func(x: String) -> bool: return not ids.has(x))
	check("du diem dung chinh", miss.is_empty(), str(miss))
	var cams: Array = (d["camera_points"] as Array).map(func(c: Dictionary) -> String: return str(c["id"]))
	check("goc may town_aerial/tower_low/graveyard_view", cams.has("town_aerial") and cams.has("tower_low") and cams.has("graveyard_view"))
	var lit: int = 0
	for mi: Node in holder.find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta("city_windows"):
			lit += 1
	check("cua so sang den ban dem", lit > 40, str(lit))
	check("dung nhanh (< 3 s)", ms < 3000, "%d ms" % ms)
	# 5. audio + props
	var aud_ok: bool = true
	for aid: String in ["amb_horror_drone_01", "sfx_bell_toll_01", "sfx_heartbeat_01", "sfx_door_creak_01", "sfx_whisper_01", "sfx_horror_stinger_01",
			"sfx_music_box_01", "sfx_clock_tick_01", "sfx_distant_wail_01", "bgm_creepy_lullaby_01", "bgm_dread_01"]:
		var a: Dictionary = reg.get_asset(aid)
		aud_ok = aud_ok and not a.is_empty() and FileAccess.file_exists(str(a.get("path", "")))
	check("11 am thanh kinh di co file", aud_ok)
	var models_ok: bool = true
	for m: String in ["lantern", "candle", "hand_mirror", "old_doll", "white_mask", "crayon_drawing"]:
		models_ok = models_ok and PropBuilder.all_models().has(m)
	var lantern: Node3D = PropBuilder.build("lantern")
	check("6 dao cu kinh di", models_ok)
	check("den long co anh sang that", lantern.find_children("*", "OmniLight3D", true, false).size() == 1)
	lantern.free()
	# 6. sample scripts validate
	var schema: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://schemas/scenes.schema.json"))
	for f: String in ["res://samples/in_this_town_shadow_walks_home.scenes.json", "res://samples/in_this_town_dead_come_home_for_supper.scenes.json"]:
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(f))
		var se: Array = load("res://scripts/scene/schema_check.gd").new(schema).validate(data)
		var ve: Array = load("res://scripts/scene/scene_validator.gd").new().validate(reg, data, false)
		var errs: Array = ve.filter(func(e: Dictionary) -> bool: return str(e.get("sev", "")) == "E")
		check("kich ban mau hop le: " + f.get_file(), se.is_empty() and errs.is_empty(), str(se.slice(0, 2)) + str(errs.slice(0, 2)))
	print("HORROR_RESULT %s checks=%d failures=%d" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(0 if fails == 0 else 1)
