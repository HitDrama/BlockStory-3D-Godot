extends Node3D

const MotionQuality: GDScript = preload("res://scripts/engines/motion_quality.gd")
const CollisionCore: GDScript = preload("res://scripts/engines/collision_core.gd")
var _route_failures: Dictionary = {}
var _arm_review: Dictionary = {}
const ArmContinuity: GDScript = preload("res://scripts/engines/arm_continuity.gd")
var _arm_continuity: RefCounted = ArmContinuity.new()
const MotionBake: GDScript = preload("res://scripts/engines/motion_bake.gd")
var bake_enabled: bool = true
var foot_lock_enabled: bool = true
const LayerMixer: GDScript = preload("res://scripts/engines/layer_mixer.gd")
const AutoActingLib: GDScript = preload("res://scripts/engines/auto_acting.gd")
var layers_enabled: bool = true    # RC19: concurrent action layers
var lens_guard_enabled: bool = true    # RC21: camera never inside walls/furniture, no one in front of the lens
const LEG_KEYS: Array[String] = ["hips_y", "hips_pitch", "hips_roll", "leg_l_swing", "knee_l", "leg_r_swing", "knee_r", "foot_l_pitch", "foot_r_pitch", "leg_l_roll", "leg_r_roll", "leg_l_twist", "leg_r_twist"]    # RC18X: whole-shot deterministic arm solve (seek == render)
var _bake: Dictionary = {}
const ContactMotion: GDScript = preload("res://scripts/engines/contact_motion.gd")
var _uses: Array = []
const WorldFactory: GDScript = preload("res://scripts/set/world_factory.gd")
## Scene Player V0.5: dung boi canh + nhan vat theo Scene JSON, tinh trang thai tai thoi diem t (ham thuan cua t).
## evaluate(t) -> {shot, scene, overlays, subtitle, fade, camera{pos, look, fov}}

const NodeLifecycle: GDScript = preload("res://scripts/core/node_lifecycle.gd")
const Wardrobe: GDScript = preload("res://scripts/engines/wardrobe.gd")
const Character: GDScript = preload("res://scripts/engines/character.gd")
const Poses: GDScript = preload("res://scripts/engines/poses.gd")
const FilmDirector: GDScript = preload("res://scripts/scene/film_director.gd")
const ActingDirector: GDScript = preload("res://scripts/engines/acting_director.gd")
const PropInteraction: GDScript = preload("res://scripts/engines/prop_interaction.gd")
const SetBuilder: GDScript = preload("res://scripts/set/set_builder.gd")
const GlbRuntime: GDScript = preload("res://scripts/assets/glb_runtime.gd")
const Timeline: GDScript = preload("res://scripts/scene/timeline.gd")
const PropBuilder: GDScript = preload("res://scripts/set/prop_builder.gd")
const ActionsLib: GDScript = preload("res://scripts/engines/actions_lib.gd")
const EnvLife: GDScript = preload("res://scripts/scene/env_life.gd")
const VfxLayer: GDScript = preload("res://scripts/scene/vfx_layer.gd")
const PB4: GDScript = preload("res://scripts/set/prop_builder4.gd")

signal scene_changed(scene_id: String)

var registry: RefCounted
var baker: Node
var exprs: Dictionary = {}
var scenes: Dictionary = {}
var tl: Dictionary = {}
var cam: Camera3D
var stage_hooks: Dictionary = {}      # {"sun": DirectionalLight3D, "env": Environment, "ground": Node3D}
var cur_scene: int = -1
var env_root: Node3D
var env_asset: Dictionary = {}
var spots: Dictionary = {}
var chars: Dictionary = {}           # cast_id -> Character
var prop_nodes: Dictionary = {}      # prop_id -> Node3D
var wardrobe_by_shot: Dictionary = {}
var _wardrobe_active_shot: String = ""
var cast_map: Dictionary = {}        # cast_id -> cast entry
var scene_events: Array = []
var auto_acting_count: int = 0
var scene_lines: Array = []
var shot_index: Dictionary = {}      # shot_id -> shot dict (scenes.json)
var life: Node3D = null              # V0.11: anh sang / thoi tiet / song dong cua canh hien tai
var vfx: Node3D = null               # V0.12: hieu ung ke chuyen 3D cua canh hien tai
var _cam_attr: CameraAttributesPractical = null
# Set only by interactive Studio; render retains authored camera transitions and DOF.
var clean_preview: bool = false
var _evaluated_prop_time: float = -1e10
var line_audio: Dictionary = {}      # V0.9: line_id -> {stream, env, env_fps}
## V0.9: va cham / cho dung
var set_b: RefCounted = null         # SetBuilder cua canh hien tai (vat can + A*)
var _slot_cache: Dictionary = {}     # "spot|cid" -> Vector3 vi tri da chia cho
var _slot_face: Dictionary = {}     # "spot|cid" -> huong cua cho do (ghe doi dien quay nguoc)
var _stand_cache: Dictionary = {}    # "spot|cid" -> Vector3 cho dung khong cham vat can
var _route_cache: Dictionary = {}    # khoa su kien -> Array duong di da tranh vat can
const SLOT_GAP_STAND: float = 1.05
const SLOT_GAP_SIT: float = 1.1
const STAND_OUT: float = 0.5         # dung day khoi ghe: buoc ra phia truoc
const FALLBACK_BODY_R: float = 0.62 # procedural default when actor has not been built


## voice (V0.9): {"durations": {line_id: giay}, "audio": {line_id: {stream, env, env_fps}}} - do dai WAV that thay cho uoc luong.
func setup(reg: RefCounted, face_baker: Node, expressions: Dictionary, sc: Dictionary, camera: Camera3D, hooks: Dictionary, voice: Dictionary = {}) -> void:
	registry = reg
	baker = face_baker
	exprs = expressions
	scenes = sc
	cam = camera
	stage_hooks = hooks
	aspect = 9.0 / 16.0 if str(sc.get("project", {}).get("aspect", "16:9")) == "9:16" else 16.0 / 9.0
	line_audio = voice.get("audio", {})
	tl = Timeline.sync(registry, scenes, voice.get("durations", {}))
	cast_map.clear()
	for c: Dictionary in scenes.get("cast", []):
		cast_map[c["cast_id"]] = c
	wardrobe_by_shot = Wardrobe.plan(scenes)
	_wardrobe_active_shot = ""
	shot_index.clear()
	for s: Dictionary in scenes.get("scenes", []):
		for sh: Dictionary in s.get("shots", []):
			shot_index[sh["shot_id"]] = sh
	cur_scene = -1
	_arm_continuity.reset()
	_bake.clear()
	_lens_cache.clear()
	_pace_cache.clear()
	_vert_cache.clear()
	_vert_presets.clear()
	_evaluated_prop_time = -1e10
	_angle_cache.clear()
	_angle_dist.clear()
	_fit_cache.clear()
	_axis_cache.clear()
	_track_side.clear()
	_line_times.clear()
	_tl_shot_idx.clear()
	_prev_light.clear()


## RC30: bo the gioi 3D xem truoc (giu timeline). Lan evaluate sau se dung lai canh.
func drop_world() -> void:
	_clear_scene()
	cur_scene = -1


func total() -> float:
	return float(tl.get("total_duration", 0.0))


func shot_at(t: float) -> int:
	var shots: Array = tl.get("shots", [])
	for i: int in range(shots.size()):
		if t < float(shots[i]["end"]) or i == shots.size() - 1:
			return i
	return 0


func _scene_idx(scene_id: String) -> int:
	var arr: Array = scenes.get("scenes", [])
	for i: int in range(arr.size()):
		if str(arr[i]["scene_id"]) == scene_id:
			return i
	return 0


static func v3(a: Variant) -> Vector3:
	return Timeline.v3(a)


# ================================================================ dung scene
func _clear_scene() -> void:
	for c: Node in chars.values():
		NodeLifecycle.queue_tree(c)
	chars.clear()
	for p: Node in prop_nodes.values():
		NodeLifecycle.queue_tree(p)
	prop_nodes.clear()
	if env_root != null:
		NodeLifecycle.queue_tree(env_root)
		env_root = null
	env_animals.clear()
	_react_cache.clear()
	traffic_lights.clear()
	if life != null:
		life.restore()
		NodeLifecycle.queue_tree(life)
		life = null
	if vfx != null:
		NodeLifecycle.queue_tree(vfx)
		vfx = null


func ensure_scene(idx: int) -> void:
	if idx == cur_scene:
		return
	_clear_scene()
	_wardrobe_active_shot = ""
	_evaluated_prop_time = -1e10
	cur_scene = idx
	var sc: Dictionary = scenes["scenes"][idx]
	env_asset = WorldFactory.resolve(registry.get_asset(str(sc["environment"])), sc)
	spots.clear()
	for s: Dictionary in env_asset.get("spots", []):
		spots[s["id"]] = s
	env_root = Node3D.new()
	env_root.name = "Env"
	add_child(env_root)
	set_b = null
	_slot_cache.clear()
	_slot_face.clear()
	_stand_cache.clear()
	_route_cache.clear()
	_route_failures.clear()
	_arm_review.clear()
	if env_asset.has("builder"):
		var sb: RefCounted = SetBuilder.new()
		sb.build(env_asset, env_root)
		set_b = sb
		# Camera collision checks use the newly built world, not only the stock asset.
		if sc.has("world"):
			env_asset["obstacles"] = sb.obstacles.duplicate(true)
		_collect_env_animals(env_root)
	if stage_hooks.has("ground"):
		(stage_hooks["ground"] as Node3D).visible = not env_asset.has("builder")
	for p: Dictionary in sc.get("placements", []):
		var ce: Dictionary = cast_map.get(p["cast_id"], {})
		if ce.is_empty():
			continue
		var first_id: String = str(sc["shots"][0]["shot_id"])
		var app: Dictionary = wardrobe_by_shot.get(first_id, {}).get(str(p["cast_id"]), ce.get("appearance", {}))
		var res: Dictionary = registry.resolve_appearance(str(ce["character"]), app)
		var c: Node3D = Character.new()
		add_child(c)
		c.setup(registry.get_asset(str(ce["character"])), res["appearance"], exprs, baker)
		chars[p["cast_id"]] = c
	for pr: Dictionary in sc.get("props", []):
		var n: Node3D = _make_prop(pr)
		prop_nodes[pr["prop_id"]] = n
	scene_events.clear()
	for e: Dictionary in tl.get("events", []):
		if str(e["scene_id"]) == str(sc["scene_id"]):
			scene_events.append(e)
	scene_events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["time"]) < float(b["time"]))
	# do vat dat san va KHONG di chuyen trong canh (xe dau, con vat dung yen) la vat can cho nguoi va xe khac
	if set_b != null:
		var movers: Dictionary = {}
		for e2: Dictionary in scene_events:
			if str(e2["type"]) in ["prop_move", "prop_attach", "prop_throw", "sit"]:
				movers[str(e2.get("prop_id", ""))] = true
		for pid: String in prop_nodes.keys():
			var pn: Node3D = prop_nodes[pid]
			var pa: Dictionary = pn.get_meta("asset", {})
			if str(pa.get("motion", {}).get("kind", "")) == "animal":
				var psz: Array = pa.get("size_m", [1, 1, 1])
				if maxf(float(psz[0]), float(psz[2])) < 0.6 or float(pa.get("motion", {}).get("react_m", 0.0)) > 0.0:
					continue
			if pn.has_meta("spot_placed") and not movers.has(pid):
				set_b.obstacles.append(_prop_box(pid, pn.position, pn.rotation.y))
	scene_lines.clear()
	for l: Dictionary in tl.get("lines", []):
		if str(l["scene_id"]) == str(sc["scene_id"]):
			scene_lines.append(l)
	# RC22.1: characters act during narration and listeners react (authored events always win)
	var shot_defs: Dictionary = {}
	for shd: Dictionary in sc.get("shots", []):
		shot_defs[str(shd["shot_id"])] = shd
	var auto_evs: Array = AutoActingLib.build(scenes, sc, scene_lines, scene_events, shot_defs, chars.keys(), registry)
	if not auto_evs.is_empty():
		scene_events.append_array(auto_evs)
		scene_events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["time"]) < float(b["time"]))
	auto_acting_count = auto_evs.size()
	_build_interactions()
	life = EnvLife.new()
	life.name = "EnvLife"
	add_child(life)
	life.setup(self, registry, stage_hooks, sc, env_asset, env_root, scene_events)
	_setup_light_transition(sc)
	vfx = VfxLayer.new()
	vfx.name = "Vfx"
	add_child(vfx)
	vfx.setup(self, registry, scene_events)
	scene_changed.emit(str(sc["scene_id"]))


func sync_render_faces() -> void:
	for c: Node in chars.values():
		await c.sync_render_face()


func prebake() -> void:
	var used: Dictionary = {"exp_neutral": true}
	var txt: String = JSON.stringify(scenes)
	var re: RegEx = RegEx.create_from_string("exp_[a-z_]+")
	for m: RegExMatch in re.search_all(txt):
		used[m.get_string()] = true
	for c: Node in chars.values():
		await c.prebake_faces(used.keys())


func _make_prop(pr: Dictionary) -> Node3D:
	var asset: Dictionary = registry.get_asset(str(pr["prop"]))
	var model: String = str(asset.get("builder", {}).get("model", str(pr["prop"]).trim_prefix("prp_").trim_suffix("_01")))
	var n: Node3D = GlbRuntime.make_prop(asset) if GlbRuntime.is_glb(asset) else PropBuilder.build(model, str(pr.get("color", "")))
	n.set_meta("asset", asset)
	n.set_meta("prop_id", str(pr["prop_id"]))
	if pr.has("spot"):
		add_child(n)
		var sp0: Dictionary = spots.get(str(pr["spot"]), {})
		n.position = v3(sp0.get("position", [0, 0, 0]))
		if pr.has("offset"):
			n.position += Vector3(float(pr["offset"][0]), 0.0, float(pr["offset"][1]))
		n.rotation.y = SetBuilder.yaw_of_facing(float(pr.get("facing_deg", sp0.get("facing_deg", 0.0))))
		n.set_meta("home", n.position)
		n.set_meta("home_yaw", n.rotation.y)
		n.set_meta("spot_placed", true)
	elif pr.has("slot"):
		add_child(n)
		for s: Dictionary in env_asset.get("prop_slots", []):
			if str(s["id"]) == str(pr["slot"]):
				n.position = v3(s["position"])
		n.set_meta("home", n.position)
		n.set_meta("home_yaw", 0.0)
	elif pr.has("held_by") and chars.has(pr["held_by"]):
		var c: Node3D = chars[pr["held_by"]]
		var grip: Node3D = c.rig["GripL" if str(pr.get("hand", "right")) == "left" else "GripR"]
		grip.add_child(n)
		var inv_scale: float = 1.0 / maxf(0.01, float(c.get("height_m")) / 1.9)
		n.scale = Vector3.ONE * inv_scale
		n.position = -PropInteraction.grip_local(asset, str(pr.get("hand", "right"))) * inv_scale
		n.set_meta("home", Vector3.ZERO)
		n.set_meta("home_yaw", 0.0)
	else:
		add_child(n)
	return n


func _apply_lighting(lgt: String, tod: String) -> void:
	var a: Dictionary = registry.get_asset(lgt)
	var p: Dictionary = a.get("params", {})
	var sun: DirectionalLight3D = stage_hooks.get("sun", null)
	var env: Environment = stage_hooks.get("env", null)
	if sun != null:
		var warm: bool = lgt.contains("evening") or tod == "evening"
		sun.light_color = Color(str(p.get("sun_color", "#fff4e0")))
		sun.light_energy = 0.8 if warm else 0.95
		sun.rotation_degrees = Vector3(-22, 115, 0) if warm else Vector3(-50, 150, 0)
	if env != null:
		var warm2: bool = lgt.contains("evening") or tod == "evening"
		env.ambient_light_color = Color("#d8b9a0") if warm2 else Color("#b8c8e0")
		env.ambient_light_energy = 0.5 if warm2 else 0.55
		var sm: ProceduralSkyMaterial = env.sky.sky_material as ProceduralSkyMaterial if env.sky != null else null
		if sm != null:
			sm.sky_top_color = Color("#5d7fb8") if warm2 else Color("#6fa8e8")
			sm.sky_horizon_color = Color("#f2b98a") if warm2 else Color("#cfe3f5")
			sm.ground_horizon_color = sm.sky_horizon_color


# ================================================================ trang thai nhan vat (ham thuan cua t)
func _base_state(cid: String) -> Dictionary:
	var sc: Dictionary = scenes["scenes"][cur_scene]
	for p: Dictionary in sc.get("placements", []):
		if str(p["cast_id"]) != cid:
			continue
		var sp: Dictionary = spots.get(p["spot"], {})
		var pos: Vector3 = spot_slot(str(p["spot"]), cid)
		var facing: float = spot_facing(str(p["spot"]), cid)
		var f: Dictionary = p.get("facing", {})
		if f.has("angle_deg"):
			facing = float(f["angle_deg"])
		elif f.has("spot") and spots.has(f["spot"]):
			facing = SetBuilder.facing_of_dir(v3(spots[f["spot"]]["position"]) - pos)
		elif f.has("cast_id"):
			var other: Vector3 = _placement_pos(str(f["cast_id"]))
			if other.distance_to(pos) > 0.05:
				facing = SetBuilder.facing_of_dir(other - pos)
		var pose: String = str(p.get("pose", "act_idle"))
		return {"pos": pos, "facing": facing, "sitting": pose == "act_sit", "sit_height": float(sp.get("sit_height", 0.42)),
			"expr": str(p.get("expression", "exp_neutral")), "spot": str(p["spot"])}
	return {"pos": Vector3.ZERO, "facing": 0.0, "sitting": false, "sit_height": 0.42, "expr": "exp_neutral", "spot": ""}


func _placement_pos(cid: String) -> Vector3:
	var sc: Dictionary = scenes["scenes"][cur_scene]
	for p: Dictionary in sc.get("placements", []):
		if str(p["cast_id"]) == cid:
			var sp1: Dictionary = spots.get(p["spot"], {})
			if str(p.get("pose", "")) == "act_sit" or str(sp1.get("kind", "")) != "sit":
				return spot_slot(str(p["spot"]), cid)
			return stand_point(str(p["spot"]), cid)
	return Vector3.ZERO


func _body_radius(cid: String) -> float:
	var c: Node3D = chars.get(cid, null)
	if c == null:
		return FALLBACK_BODY_R
	var app: Dictionary = c.get("appearance")
	return CollisionCore.body_radius(float(c.get("height_m")), str(app.get("body_type", "standard")))


func _path_points(ev: Dictionary, from: Vector3) -> Array:
	var key: String = "m|%s|%s|%.2f|%.2f|%.2f" % [ev.get("target", ""), ev.get("to", ""), float(ev["time"]), from.x, from.z]
	if _route_cache.has(key):
		return _route_cache[key]
	var pts: Array = []
	for p: Dictionary in env_asset.get("paths", []):
		if str(p["id"]) == str(ev.get("path", "")):
			for q: Variant in p["points"]:
				pts.append(v3(q))
	var to_id: String = str(ev.get("to", ""))
	var dest: Vector3 = stand_point(to_id, str(ev.get("target", ""))) if spots.has(to_id) else from
	var radius: float = _body_radius(str(ev.get("target", "")))
	if not pts.is_empty():
		if (pts[0] as Vector3).distance_to(from) > 0.001:
			pts.push_front(from)
		if (pts[pts.size() - 1] as Vector3).distance_to(dest) > 0.001:
			pts.append(dest)
	if not CollisionCore.route_clear(pts, set_b, radius):
		pts = _route(from, dest, radius)
	if pts.size() < 2:
		_route_failures[key] = {"time": float(ev["time"]), "message": "RC17C BLOCKED_ROUTE %s -> %s" % [ev.get("target", ""), to_id]}
	_route_cache[key] = pts
	return pts


# ---------------------------------------------------------------- V0.9: cho dung, ghe, vat can
## Vi tri cua nhan vat trong mot spot co nhieu nguoi: chia deu theo chieu ngang spot (khong chong len nhau).
func spot_slot(spot_id: String, cid: String) -> Vector3:
	var key: String = spot_id + "|" + cid
	if _slot_cache.has(key):
		return _slot_cache[key]
	var sp: Dictionary = spots.get(spot_id, {})
	var base: Vector3 = v3(sp.get("position", [0, 0, 0]))
	var occ: Array[String] = []
	var sc: Dictionary = scenes["scenes"][cur_scene] if cur_scene >= 0 else {}
	for p: Dictionary in sc.get("placements", []):
		if str(p.get("spot", "")) == spot_id and not occ.has(str(p["cast_id"])):
			occ.append(str(p["cast_id"]))
	for ev: Dictionary in scene_events:
		var sid: String = str(ev.get("to", ev.get("spot", "")))
		var who: String = str(ev.get("target", ""))
		if str(ev["type"]) in ["move", "sit"] and sid == spot_id and who != "" and not occ.has(who):
			occ.append(who)
	var idx: int = occ.find(cid)
	var n: int = occ.size()
	var res: Vector3 = base
	_slot_face[key] = float(sp.get("facing_deg", 0.0))
	var seats: Array = sp.get("seats", [])
	if idx >= 0 and n > 1 and idx < seats.size():
		res = v3(seats[idx]["position"])
		_slot_face[key] = float(seats[idx]["facing_deg"])
	elif idx >= 0 and n > 1:
		var f: float = deg_to_rad(float(sp.get("facing_deg", 0.0)))
		var right: Vector3 = Vector3(cos(f), 0.0, sin(f))
		var gap: float = SLOT_GAP_SIT if str(sp.get("kind", "")) == "sit" else SLOT_GAP_STAND
		if str(sp.get("kind", "")) != "sit":
			for actor: String in occ:
				gap = maxf(gap, 2.0 * _body_radius(actor) + 0.05)
		res = base + right * (float(idx) - float(n - 1) * 0.5) * gap
	_slot_cache[key] = res
	return res


func spot_facing(spot_id: String, cid: String) -> float:
	spot_slot(spot_id, cid)
	return float(_slot_face.get(spot_id + "|" + cid, spots.get(spot_id, {}).get("facing_deg", 0.0)))


## Cho DUNG cua nhan vat tai spot: spot ghe -> buoc ra truoc ghe; khong nam trong vat can.
func stand_point(spot_id: String, cid: String) -> Vector3:
	var key: String = spot_id + "|" + cid
	if _stand_cache.has(key):
		return _stand_cache[key]
	var sp: Dictionary = spots.get(spot_id, {})
	var p: Vector3 = spot_slot(spot_id, cid)
	if str(sp.get("kind", "")) == "sit" or sp.has("sit_height"):
		p += SetBuilder.facing_dir(spot_facing(spot_id, cid)) * STAND_OUT
	p = free_point(p, _body_radius(cid))
	_stand_cache[key] = p
	return p


## Diem trong gan nhat (khong cham vat can) quanh p; khong co set -> giu nguyen.
func free_point(p: Vector3, r: float) -> Vector3:
	if set_b == null or not set_b._blocked(p.x, p.z, r):
		return p
	var best: Vector3 = p
	var best_d: float = 1e9
	for ring: int in range(1, 16):
		var rad: float = ring * 0.1
		for k: int in range(16):
			var a: float = TAU * float(k) / 16.0
			var q: Vector3 = p + Vector3(cos(a), 0.0, sin(a)) * rad
			if not set_b._blocked(q.x, q.z, r) and rad < best_d:
				best = q
				best_d = rad
		if best_d < 1e8:
			return best
	return p


## Duong di tranh vat can: duong thang neu trong, khong thi A* cua Set Builder voi ban kinh r.
func _route(a: Vector3, b: Vector3, r: float) -> Array:
	if set_b == null or set_b._clear_line(a, b, r):
		return [a, b]
	var pts: Array = set_b.find_path(a, b, r, true)
	return pts if CollisionCore.route_clear(pts, set_b, r) else []


## Hop vat can cua mot do vat dat trong canh (theo size_m [rong, cao, dai] va huong).
func _prop_box(pid: String, pos: Vector3, yaw: float) -> Dictionary:
	var asset: Dictionary = (prop_nodes[pid] as Node3D).get_meta("asset", {})
	var sz: Array = asset.get("size_m", [0.5, 0.5, 0.5])
	var w: float = float(sz[0])
	var l: float = float(sz[2])
	var wx: float = absf(cos(yaw)) * w + absf(sin(yaw)) * l
	var wz: float = absf(sin(yaw)) * w + absf(cos(yaw)) * l
	return {"id": "prop:" + pid, "center": [pos.x, pos.y + float(sz[1]) * 0.5, pos.z], "size": [wx, float(sz[1]), wz]}


static func _along(pts: Array, d: float) -> Array:
	# -> [pos, dir]
	var rest: float = d
	for i: int in range(pts.size() - 1):
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var l: float = a.distance_to(b)
		if rest <= l or i == pts.size() - 2:
			var k: float = clampf(rest / maxf(l, 0.0001), 0.0, 1.0)
			return [a.lerp(b, k), (b - a).normalized()]
		rest -= l
	return [pts[pts.size() - 1], Vector3(0, 0, -1)]


const UPPER_OLD: Array[String] = ["act_wave", "act_point", "act_shrug", "act_talk_gesture"]
const BLEND: float = 0.28


static func _layer_of(aid: String) -> String:
	if aid in UPPER_OLD:
		return "upper"
	return ActionsLib.layer(aid)


## Khau hinh theo chu cua cau thoai (chua co audio): nguyen am mo rong, m/b/p ngam lai, giua cac tu khep mieng.
## Khau hinh: hinh mieng theo chu (nguyen am mo to, m/b/p ngam) x do lon cua audio that (neu co).
## Audio im (ngat hoi giua cau) -> ngam mieng du chu chua het.
func _mouth(l: Dictionary, t: float) -> float:
	var v: float = _viseme(l, t)
	var au: Dictionary = line_audio.get(str(l.get("line_id", "")), {})
	var env: PackedFloat32Array = au.get("env", PackedFloat32Array())
	if env.is_empty():
		return v
	var fi: float = (t - float(l["start"])) * float(au.get("env_fps", 60.0))
	var i0: int = clampi(int(fi), 0, env.size() - 1)
	var a: float = lerpf(env[i0], env[mini(i0 + 1, env.size() - 1)], fi - float(i0))
	if a < 0.08:
		return 0.0
	return clampf(maxf(v, 0.2) * (0.35 + 0.85 * a), 0.0, 1.0)


static func _viseme(l: Dictionary, t: float) -> float:
	var words: Array = l.get("words", [])
	for w: Dictionary in words:
		var s0: float = float(w["start"])
		var e0: float = float(w["end"])
		if t >= s0 and t < e0:
			var txt: String = str(w["w"]).to_lower()
			var u: float = (t - s0) / maxf(0.01, e0 - s0)
			if u > 0.88:
				return 0.1
			var ch: String = txt.substr(clampi(int(u * txt.length()), 0, maxi(0, txt.length() - 1)), 1)
			if ch in ["a", "o", "á", "à", "ả", "ã", "ạ", "ơ", "ô", "ó", "ò"]:
				return 0.95
			if ch in ["e", "i", "u", "y", "ư", "ê", "é", "è", "í", "ì", "ú", "ù"]:
				return 0.55
			if ch in ["m", "b", "p"]:
				return 0.05
			return 0.35
	return 0.0


func char_state(cid: String, t: float, depth: int = 0) -> Dictionary:
	var st: Dictionary = _base_state(cid)
	var pos: Vector3 = st["pos"]
	var facing: float = st["facing"]
	var sitting: bool = st["sitting"]
	var lying: bool = false
	var sit_h: float = st["sit_height"]
	var expr: String = st["expr"]
	var expr_k: float = 1.0
	var expr_t: float = -100.0
	var authored_look_t: float = -100.0
	var at_spot: String = str(st["spot"])
	var one: Dictionary = {}          # hanh dong: {id, start, dur}
	var move: Dictionary = {}
	var changes: Array[float] = []
	for ev: Dictionary in scene_events:
		var et: float = float(ev["time"])
		if et > t:
			break
		if str(ev.get("target", "")) != cid:
			continue
		match str(ev["type"]):
			"action":
				if ev.has("layer"):
					continue      # RC19: concurrent layered action, handled by LayerMixer
				var aid: String = str(ev["action"])
				var a: Dictionary = registry.get_asset(aid)
				var rate: float = clampf(float(ev.get("speed", 1.0)), 0.25, 3.0)
				var natural: float = float(a.get("natural_duration", 1.0))
				var dur: float = natural / rate
				if bool(ev.get("loop", false)) or (bool(a.get("loop", false)) and aid != "act_idle"):
					dur = float(ev.get("until_time", 1e9)) - et
				elif ev.has("until_time"):
					dur = minf(dur, maxf(0.0, float(ev["until_time"]) - et))
				one = {"id": aid, "start": et, "dur": dur, "rate": rate, "natural": natural, "repeat": bool(ev.get("loop", false))}
				changes.append(et)
				if et + dur <= t:
					changes.append(et + dur)
				if aid == "act_sit":
					sitting = true
				elif aid == "act_stand_up":
					sitting = false
				elif aid == "act_lie_sleep" or aid == "act_wake_up":
					lying = aid == "act_lie_sleep"
			"expression":
				expr = str(ev["expression"])
				expr_k = float(ev.get("intensity", 1.0))
				expr_t = et
			"look_at":
				authored_look_t = et
				var lk: Dictionary = ev.get("look", {})
				var tgt: Variant = null
				if lk.has("cast_id"):
					tgt = _pos_of(str(lk["cast_id"]), et, depth)
				elif lk.has("spot") and spots.has(lk["spot"]):
					tgt = v3(spots[lk["spot"]]["position"])
				elif lk.has("angle_deg"):
					facing = float(lk["angle_deg"])
				if tgt != null and (tgt as Vector3).distance_to(pos) > 0.05:
					facing = SetBuilder.facing_of_dir((tgt as Vector3) - pos)
				changes.append(et)
			"move":
				var from: Vector3 = stand_point(at_spot, cid) if spots.has(at_spot) else pos
				if not move.is_empty():
					from = _along(move["pts"], MotionQuality.move_distance(move, et))[0]
				var pts: Array = _path_points(ev, from)
				if pts.size() < 2:
					# Fail closed. Never update destination spot on a rejected move.
					if not move.is_empty():
						pos = from
						at_spot = ""
					move = {}
					continue
				var gait: String = str(ev.get("gait", "act_walk"))
				var spd: float = float(registry.get_asset(gait).get("speed_m_s", 1.3))
				# duong da tranh vat can co the dai hon duong timeline tinh -> di nhanh hon chut de toi dung luc
				var span: float = float(ev.get("end_time", et)) - et
				var nominal_speed: float = maxf(0.1, spd)
				# Match gait phase to actual route distance; do not keep walking at the destination.
				if span > 0.05:
					spd = Timeline.path_len(pts) / span
				move = {"pts": pts, "start": et, "end": float(ev.get("end_time", et)), "gait": gait, "speed": spd, "nominal_speed": nominal_speed, "to": str(ev["to"])}
				at_spot = str(ev["to"])
				sitting = false
				lying = false
				changes.append(et)
				if t >= float(move["end"]):
					changes.append(float(move["end"]))
					var full: float = Timeline.path_len(pts)
					var done: float = (float(move["end"]) - et) * spd
					if done >= full - 0.01:
						pos = pts[pts.size() - 1]
						facing = spot_facing(str(move["to"]), cid) if spots.has(move["to"]) else facing
					else:
						var r: Array = _along(pts, done)
						pos = r[0]
						facing = SetBuilder.facing_of_dir(r[1])
					move = {}
			"sit":
				if not ev.has("spot"):
					continue      # sit + prop_id = len xe: xu ly trong _interaction_state
				var sp: Dictionary = spots.get(str(ev["spot"]), {})
				pos = spot_slot(str(ev["spot"]), cid)
				at_spot = str(ev["spot"])
				facing = spot_facing(str(ev["spot"]), cid)
				sit_h = float(sp.get("sit_height", 0.42))
				sitting = true
				one = {"id": "act_sit", "start": et, "dur": 0.8}
				changes.append(et)
			"stand":
				sitting = false
				lying = false
				one = {"id": "act_stand_up", "start": et, "dur": 0.8}
				changes.append(et)
	# V0.9: cho dung / ghe khong cham vat can; dung day thi buoc ra truoc ghe (chuyen muot theo dong tac)
	if move.is_empty() and spots.has(at_spot) and not lying:
		var seat: Vector3 = spot_slot(at_spot, cid)
		var stand: Vector3 = stand_point(at_spot, cid)
		var w_seat: float = 1.0 if sitting else 0.0
		if not one.is_empty() and str(one["id"]) in ["act_sit", "act_stand_up"]:
			var u: float = clampf((t - float(one["start"])) / maxf(0.1, float(one["dur"])), 0.0, 1.0)
			u = u * u * (3.0 - 2.0 * u)
			w_seat = u if str(one["id"]) == "act_sit" else 1.0 - u
		var seat_kind: bool = str(spots[at_spot].get("kind", "")) == "sit" or spots[at_spot].has("sit_height")
		pos = stand.lerp(seat, w_seat) if seat_kind or sitting else stand
	var phase: float = float(cid.hash() % 97) * 0.13
	var pose: Dictionary
	var moving: bool = false
	if not move.is_empty() and t < float(move["end"]):
		var travel: float = MotionQuality.move_distance(move, t)
		var r2: Array = _along(move["pts"], travel)
		pos = r2[0]
		var ahead: Array = _along(move["pts"], travel + 0.16)
		var behind: Array = _along(move["pts"], maxf(0.0, travel - 0.16))
		var heading: Vector3 = (ahead[0] as Vector3) - (behind[0] as Vector3)
		facing = SetBuilder.facing_of_dir(heading if heading.length_squared() > 0.00001 else r2[1])
		if str(move["gait"]) == "act_walk_back":
			facing = SetBuilder.norm_deg(facing + 180.0)
		pose = Poses.evaluate(str(move["gait"]), travel / maxf(0.1, float(move["nominal_speed"])))
		var motion_actor: Node3D = chars.get(cid, null)
		var motion_asset: Dictionary = registry.get_asset(str(cast_map.get(cid, {}).get("character", "")))
		if motion_actor != null and not GlbRuntime.is_glb(motion_asset) and str(move["gait"]) in ["act_walk", "act_walk_slow", "act_walk_fast"]:
			pose = MotionQuality.walk_pose(travel, float(motion_actor.get("height_m"))/1.9, str(move["gait"]), Poses.zero())
			if foot_lock_enabled:
				_foot_lock(pose, move, travel, float(motion_actor.get("height_m"))/1.9, pos, facing, float((motion_actor.rig["ThighR"] as Node3D).position.x))
		var mw: float = MotionQuality.motion_weight(t-float(move["start"]),float(move["end"])-float(move["start"]))
		pose = Poses.blend(Poses.idle(t+phase), pose, mw)
		moving = float(move["speed"]) > 0.02
		if not moving:
			pose = Poses.idle(t + phase)
	# loi thoai
	var talking: bool = false
	var speaker_now: String = ""
	var my_line: Dictionary = {}
	for l: Dictionary in scene_lines:
		if t >= float(l["start"]) - 0.25 and t <= float(l["end"]) + 0.25 and str(l["speaker"]) == cid:
			changes.append(float(l["start"]) if t >= float(l["start"]) else -1.0)
			if t > float(l["end"]):
				changes.append(float(l["end"]))
		elif str(l["speaker"]) != cid and t >= float(l["start"]):
			# nguoi nghe quay dau theo nguoi noi -> cung chuyen muot
			changes.append(float(l["start"]))
			if t > float(l["end"]):
				changes.append(float(l["end"]))
		if t >= float(l["start"]) and t <= float(l["end"]):
			speaker_now = str(l["speaker"])
			if str(l["speaker"]) == cid:
				talking = true
				my_line = l
				if str(l.get("emotion", "")) != "" and expr_t <= float(l["start"]):
					expr = str(l["emotion"])
					expr_k = 1.0
					expr_t = float(l["start"])
	var one_active: bool = not one.is_empty() and t < float(one["start"]) + float(one["dur"])
	var one_layer: String = _layer_of(str(one.get("id", ""))) if one_active else ""
	if not moving:
		if lying:
			pose = Poses.evaluate("act_lie_sleep", t + phase)
		elif sitting:
			pose = Poses.sit(1.0 + t)
		else:
			pose = Poses.idle(t + phase)
			pose["hips_roll"] = sin(t * 0.37 + phase) * 0.022
			pose["neck_yaw"] = sin(t * 0.21 + phase) * 0.12
		if one_active:
			var lt: float = _action_clock(one, t)
			if one_layer == "upper":
				pose = Poses.layer_upper(pose, str(one["id"]), lt)
			elif sitting and not (str(one["id"]) in ["act_sit", "act_stand_up"]):
				pose = _merge_sit(Poses.evaluate(str(one["id"]), lt), t)
			else:
				pose = Poses.evaluate(str(one["id"]), lt)
	elif one_active and one_layer == "upper":
		pose = Poses.layer_upper(pose, str(one["id"]), _action_clock(one, t))
	# vua di/ngoi vua noi: chong cu chi noi len than tren neu khong co hanh dong than tren khac
	var layered: Array = LayerMixer.collect(scene_events, cid, t, registry) if layers_enabled else []
	if talking and not (one_active and one_layer == "upper") and not (one_active and not moving and one_layer == "full") and not LayerMixer.any_arm_layer(layered, t):
		pose = ActingDirector.gesture(pose, my_line, t, moving)
	if not layered.is_empty():
		pose = LayerMixer.apply(pose, layered, t)
		if OS.has_environment("LAYER_DEBUG") and absf(t - float(OS.get_environment("LAYER_DEBUG"))) < 0.009:
			for trd: Dictionary in layered:
				print("LAYERDBG %s t=%.2f %s %s start=%.2f dur=%.2f w=%.2f arm_l=%.2f/%.2f" % [cid, t, trd["id"], trd["layer"], trd["start"], trd["dur"], LayerMixer.weight_at(trd, t), pose["arm_l_swing"], pose["arm_l_out"]])
	if talking:
		pose["mouth"] = _mouth(my_line, t)
	elif not moving and not (one_active and float(ActionsLib.channels(str(one.get("id", "")), 0.0).get("mouth", -1.0)) >= 0.0):
		pose["mouth"] = 0.0
	# RC09: gaze and reaction are tied to actual dialogue beats, not a global sine loop.
	var eye: float = 0.0
	var focus: Dictionary = ActingDirector.focus_line(scene_lines, chars.keys(), t)
	var partner_id: String = ActingDirector.partner(scene_lines, chars.keys(), cid, focus)
	var focus_w: float = 0.0
	var gaze_diff: float = 0.0
	if not focus.is_empty() and partner_id != "" and depth == 0 and not moving and not lying and not one_active:
		var fs: float = float(focus["start"])
		var fe: float = float(focus["end"])
		if authored_look_t < fs - 0.20:
			var other: Vector3 = _pos_of(partner_id, t, depth)
			var d: Vector3 = other - pos
			if Vector2(d.x, d.z).length() > 0.1:
				focus_w = ActingDirector.envelope(t, fs - 0.20, fe + 0.55)
				gaze_diff = wrapf(deg_to_rad(SetBuilder.facing_of_dir(d) - facing), -PI, PI)
				pose["neck_yaw"] = lerpf(float(pose.get("neck_yaw", 0.0)), clampf(-gaze_diff, -1.05, 1.05), focus_w)
				eye = clampf(-gaze_diff * 0.60, -0.6, 0.6) * focus_w if absf(gaze_diff) > 0.35 else 0.0
		if str(focus["speaker"]) != cid:
			var reaction: float = ActingDirector.reaction(focus, t)
			var mood: String = str(focus.get("emotion", ""))
			if mood in ["exp_angry", "exp_furious", "exp_shocked", "exp_scared", "exp_terrified"]:
				pose["neck_pitch"] = float(pose.get("neck_pitch", 0.0)) - 0.09 * reaction
				pose["neck_roll"] = float(pose.get("neck_roll", 0.0)) + 0.10 * reaction
			else:
				pose["neck_pitch"] = float(pose.get("neck_pitch", 0.0)) + 0.16 * reaction
			# Do not override a scripted expression or a non-neutral placement.
			if expr == "exp_neutral" and expr_t < -90.0 and reaction > 0.20:
				expr = "exp_curious"
				if mood in ["exp_angry", "exp_furious", "exp_sad", "exp_very_sad", "exp_worried"]:
					expr = "exp_worried"
				elif mood in ["exp_excited", "exp_surprised", "exp_shocked"]:
					expr = "exp_surprised"
				expr_k = reaction * 0.65
	# Retain the last spoken emotion briefly when a line ends; authored events win.
	if not talking:
		for previous: Dictionary in scene_lines:
			var pe: float = float(previous["end"])
			if str(previous["speaker"]) == cid and t >= pe and t < pe + 0.50 and expr_t <= float(previous["start"]) and str(previous.get("emotion", "")) != "":
				expr = str(previous["emotion"])
				expr_t = float(previous["start"])
				expr_k = 1.0 - smoothstep(0.0, 0.50, t - pe)
	# bieu cam: tu the co the di kem (nghieng dau, cui, khom) theo cuong do, chuyen tu tu
	var ek: float = expr_k * clampf((t - expr_t) / 0.25, 0.0, 1.0)
	var body: Dictionary = registry.get_asset(expr).get("params", {}).get("body", {})
	for bk: String in body.keys():
		pose[bk] = float(pose.get(bk, 0.0)) + float(body[bk]) * ek
	# do cao khi ngoi / nam
	var k: float = clampf(-float(pose.get("hips_y", 0.0)) / 0.22, 0.0, 1.0)
	var lift: float = 0.0
	var c: Node3D = chars.get(cid, null)
	var s: float = (float(c.get("height_m")) / 1.9) if c != null else 1.0
	if lying:
		lift = maxf(0.0, sit_h - 0.55 * s)
	elif sitting or str(one.get("id", "")) in ["act_sit", "act_stand_up"]:
		lift = maxf(0.0, sit_h - 0.325 * s) * k
	var ik: Dictionary = {}
	var riding: bool = false
	pos += Vector3(0, lift, 0)
	if _rides.has(cid) or depth == 0:
		var rd: Dictionary = _riding(cid, t)
		if depth == 0 or not rd.is_empty():
			var ist: Dictionary = _interaction_state(cid, t, pos, facing, pose, moving)
			pos = ist["pos"]
			facing = float(ist["facing"])
			pose = ist["pose"]
			ik = ist["ik"]
			riding = bool(ist["riding"])
			if not rd.is_empty():
				changes.append(float(rd["on"]))
				sitting = false
	if focus_w > 0.0 and not sitting and not moving and not riding and ik.is_empty() and absf(gaze_diff) > 0.6:
		var turn: float = clampf(gaze_diff * 0.55, -0.78, 0.78) * focus_w
		facing = SetBuilder.norm_deg(facing + rad_to_deg(turn))
		pose["neck_yaw"] = clampf(float(pose.get("neck_yaw", 0.0)) + turn, -1.05, 1.05)
	var ts: float = -1.0
	for ch: float in changes:
		if ch <= t and ch > ts:
			ts = ch
	return {"pos": pos, "facing": facing, "pose": pose, "expr": expr, "ik": ik, "riding": riding or not _riding(cid, t).is_empty(),
		"sitting": sitting, "lying": lying, "moving": moving, "spot": at_spot,
		"seat_anim": one_active and str(one.get("id", "")) in ["act_sit", "act_stand_up"], "expr_k": snappedf(clampf(ek, 0.0, 1.0), 0.25),
		"talking": talking, "eye": snappedf(eye, 0.6), "change_t": ts,
		"blink": fmod(t + phase * 2.0, 3.7 + fmod(phase, 1.3)) < 0.12}


## RC08: elapsed time in the action's own clock; pure function for seek/render.
static func _action_clock(one: Dictionary, t: float) -> float:
	var age: float = maxf(0.0, t - float(one["start"])) * float(one.get("rate", 1.0))
	if bool(one.get("repeat", false)):
		age = fposmod(age, maxf(0.001, float(one.get("natural", 1.0))))
	return age


## Trang thai co tron chuyen tiep (crossfade) giua hanh dong cu va moi -> khong giat tu the.
## Chuyen muot: tron tu tu the ngay truoc lan doi gan nhat. Neu luc do cung dang chuyen do
## (hai thay doi sat nhau) thi lay tu the da tron o thoi diem do (de quy co gioi han).
func char_state_blended(cid: String, t: float, depth: int = 0) -> Dictionary:
	var cur: Dictionary = char_state(cid, t)
	var ts: float = float(cur["change_t"])
	if ts >= 0.0 and t - ts < BLEND and t - ts >= 0.0:
		var prev: Dictionary = char_state_blended(cid, ts - 0.001, depth + 1) if depth < 3 else char_state(cid, ts - 0.001)
		var w: float = clampf((t - ts) / BLEND, 0.0, 1.0)
		w = w * w * (3.0 - 2.0 * w)
		var m: float = float(cur["pose"].get("mouth", 0.0))
		var cur_pose: Dictionary = cur["pose"]
		cur["pose"] = Poses.blend(prev["pose"], cur_pose, w)
		cur["pose"]["mouth"] = m
		# RC18X: while walking, legs/pelvis come from the current distance-driven gait (foot lock);
		# crossfading against a frozen earlier gait phase made the swing leg jump and planted feet slide.
		if bool(cur.get("moving", false)) and bool(prev.get("moving", false)):
			for lk: String in LEG_KEYS:
				cur["pose"][lk] = float(cur_pose.get(lk, 0.0))
		if not bool(cur["riding"]) and not bool(prev["riding"]) and (cur["ik"] as Dictionary).is_empty() and (prev["ik"] as Dictionary).is_empty():
			var a: float = deg_to_rad(float(prev["facing"]))
			var b: float = deg_to_rad(float(cur["facing"]))
			cur["facing"] = SetBuilder.norm_deg(rad_to_deg(lerp_angle(a, b, w)))
	return cur


## Vi tri hien tai cua nhan vat khac (gioi han do sau de hai nguoi nhin nhau khong de quy vo han).
func _pos_of(cid: String, t: float, depth: int) -> Vector3:
	if depth >= 1:
		return _placement_pos(cid)
	return char_state(cid, t, depth + 1)["pos"]


func _merge_sit(upper: Dictionary, t: float) -> Dictionary:
	var s: Dictionary = Poses.sit(1.0 + t)
	for k: String in ["hips_y", "leg_l_swing", "leg_r_swing", "knee_l", "knee_r"]:
		upper[k] = s[k]
	return upper


# ================================================================ camera (V0.12: 33 preset, 21 kieu chuyen dong, bo cuc tu dong)
const SIZES_FIT: Array[String] = ["wide", "full", "medium", "medium_close", "close", "extreme_close", "two_shot", "three_shot", "tracking", "follow", "over_shoulder"]
const MOVES_LATE: Array[String] = ["pan_left", "pan_right", "tilt_up", "tilt_down", "reveal", "crane_up", "crane_down"]
const ASPECT: float = 16.0 / 9.0
var aspect: float = 16.0 / 9.0   # RC24: 9/16 for vertical Shorts (project.aspect)
var _angle_cache: Dictionary = {}
var _fit_cache: Dictionary = {}
var _axis_cache: Dictionary = {}
var _track_side: Dictionary = {}
var _line_times: Dictionary = {}
var _tl_shot_idx: Dictionary = {}
var _no_axis: bool = false


## cast / prop / spot -> {pos (chan / day), facing, h, kind, size, center}
func _target_info(id: String, t: float) -> Dictionary:
	if chars.has(id):
		var st: Dictionary = char_state(id, t)
		var h: float = float(chars[id].get("height_m"))
		if float(st["pose"].get("hips_y", 0.0)) < -0.1:
			h *= 0.72
		var p: Vector3 = st["pos"]
		return {"pos": p, "facing": st["facing"], "h": h, "kind": "cast", "size": 0.6, "center": p + Vector3(0, h * 0.86, 0)}
	if prop_nodes.has(id):
		var pw: Dictionary = prop_world(id, t)
		var asset: Dictionary = (prop_nodes[id] as Node3D).get_meta("asset", {})
		var sz: Array = asset.get("size_m", [0.3, 0.3, 0.3])
		var pp: Vector3 = pw.get("pos", (prop_nodes[id] as Node3D).position)
		var hh: float = float(sz[1])
		if absf(t - _evaluated_prop_time) < 0.0001 and str(pw.get("mode", "")) == "hand":
			var actual: Node3D = prop_nodes[id]
			if actual.is_inside_tree():
				var center: Vector3 = to_local(actual.to_global(Vector3(0, hh * 0.5, 0)))
				pp = center - Vector3.UP * hh * 0.5
		return {"pos": pp, "facing": -rad_to_deg(float(pw.get("yaw", 0.0))), "h": hh, "kind": "prop",
			"size": maxf(float(sz[0]), maxf(hh, float(sz[2]))), "center": pp + Vector3(0, hh * 0.5, 0)}
	if spots.has(id):
		var sp: Vector3 = v3(spots[id]["position"])
		return {"pos": sp, "facing": float(spots[id].get("facing_deg", 0.0)), "h": 1.9, "kind": "spot", "size": 1.0, "center": sp + Vector3(0, 1.0, 0)}
	return {"pos": Vector3.ZERO, "facing": 0.0, "h": 1.9, "kind": "none", "size": 1.0, "center": Vector3(0, 1.0, 0)}


## Chieu diem p qua camera (pos nhin look, fov doc, nghieng roll) -> Vector3(x_ndc, y_ndc, do sau). |x|,|y| <= 1 la trong khung.
## RC24: instance projection with the film's aspect (16:9 or 9:16).
func projectv(pos: Vector3, look: Vector3, fov: float, roll: float, p: Vector3) -> Vector3:
	return project(pos, look, fov, roll, p, aspect)


static func project(pos: Vector3, look: Vector3, fov: float, roll: float, p: Vector3, asp: float = 16.0 / 9.0) -> Vector3:
	var fwd: Vector3 = (look - pos).normalized()
	var upv: Vector3 = Vector3.UP if absf(fwd.y) < 0.999 else Vector3.FORWARD
	var right: Vector3 = fwd.cross(upv).normalized()
	var up: Vector3 = right.cross(fwd).normalized()
	if absf(roll) > 0.0001:
		var r2: Vector3 = right * cos(roll) + up * sin(roll)
		up = up * cos(roll) - right * sin(roll)
		right = r2
	var d: Vector3 = p - pos
	var z: float = d.dot(fwd)
	if z < 0.01:
		return Vector3(9, 9, z)
	var th: float = tan(deg_to_rad(fov) * 0.5)
	return Vector3(d.dot(right) / (z * th * asp), d.dot(up) / (z * th), z)


func _tl_shot(shot_id: String) -> Dictionary:
	if _tl_shot_idx.is_empty():
		var shots: Array = tl.get("shots", [])
		for i: int in range(shots.size()):
			_tl_shot_idx[str(shots[i]["shot_id"])] = i
	var i2: int = int(_tl_shot_idx.get(shot_id, -1))
	return tl["shots"][i2] if i2 >= 0 else {}


## Camera dang hieu luc tai t: camera cua shot hoac camera_cut gan nhat -> [camera, thoi diem bat dau doan]
func _cam_seg(t: float, shot: Dictionary, sh_start: float) -> Array:
	var c: Dictionary = shot.get("camera", {})
	var s0: float = sh_start
	var authored: bool = false
	for ev: Dictionary in scene_events:
		if str(ev["shot_id"]) == str(shot.get("shot_id", "")) and str(ev["type"]) == "camera_cut":
			authored = true
			if float(ev["time"]) <= t:
				c = ev["camera"]
				s0 = float(ev["time"])
	if not authored:
		for cut: Array in _pace_cuts(shot):
			if float(cut[0]) <= t + 0.000001:
				c = cut[1]
				s0 = float(cut[0])
	if aspect < 1.0:
		c = _vert_cam(c)
	return [c, s0]


## RC26 vertical (9:16) director: side-by-side framings do not fit a tall frame. Two-shots become a medium single
## of the target and over-shoulders a medium close-up (the partner stays in "with" so the 180-degree side is kept).
## Keyframed shots and fixed camera points are left exactly as authored.
const VERT_MAP: Dictionary = {"cam_two_shot": "cam_medium", "cam_over_shoulder": "cam_medium_close", "cam_reverse_shot": "cam_medium_close",
	"cam_rack_focus": "cam_medium_close"}
var _vert_cache: Dictionary = {}

func _vert_cam(c: Dictionary) -> Dictionary:
	if c.has("keyframes") or c.has("camera_point"):
		return c
	var pid: String = str(c.get("preset", "cam_medium"))
	if not VERT_MAP.has(pid) or str(c.get("target", "")) == "":
		return c
	var k: int = c.hash()
	if _vert_cache.has(k):
		return _vert_cache[k]
	var c2: Dictionary = c.duplicate()
	c2["preset"] = VERT_MAP[pid]
	c2["vertical_from"] = pid
	_vert_cache[k] = c2
	return c2


## Wider lens for wide / group framings in 9:16 (the horizontal angle is ~44 % of the 16:9 one).
const VERT_WIDE: Array[String] = ["wide", "establishing", "extreme_wide", "three_shot", "two_shot", "birds_eye"]
var _vert_presets: Dictionary = {}

func _vert_preset(preset: Dictionary) -> Dictionary:
	if aspect >= 1.0 or not VERT_WIDE.has(str(preset.get("shot_size", ""))):
		return preset
	var id: String = str(preset.get("id", ""))
	if not _vert_presets.has(id):
		var p2: Dictionary = preset.duplicate()
		p2["fov"] = minf(75.0, float(preset.get("fov", 45.0)) * 1.3)
		_vert_presets[id] = p2
	return _vert_presets[id]


## RC22 fast pacing: [segment camera, segment start, segment end] at t (shot bounds when no cut).
func _seg_bounds(t: float, shot: Dictionary, sh_start: float, sh_end: float) -> Array:
	var seg: Array = _cam_seg(t, shot, sh_start)
	var s1: float = sh_end
	var times: Array[float] = []
	var authored: bool = false
	for ev: Dictionary in scene_events:
		if str(ev["shot_id"]) == str(shot.get("shot_id", "")) and str(ev["type"]) == "camera_cut":
			authored = true
			times.append(float(ev["time"]))
	if not authored:
		for cut: Array in _pace_cuts(shot):
			times.append(float(cut[0]))
	for tt: float in times:
		if tt > float(seg[1]) + 0.000001 and tt < s1:
			s1 = tt
	return [seg[0], seg[1], s1]


var _pace_cache: Dictionary = {}

func _pace_mode(shot: Dictionary) -> String:
	var p: String = str(shot.get("pace", ""))
	if p.is_empty():
		var dr: Dictionary = scenes.get("director", {})
		# RC26: Shorts (9:16) cut fast by default unless the director chose a pace
		p = str(dr.get("pace", "fast" if aspect < 1.0 else "normal"))
	return p


## RC22: automatic coverage cuts inside a shot (director.pace = "fast"). Pure function of the timeline:
## cuts land on line starts or word starts roughly every director.cut_every seconds, never shorter than 1.1 s.
## Each segment frames the current speaker (or the hero during narration); every third segment is a
## reaction shot of the listener; segments alternate shot sizes and always use shallow depth of field.
func _pace_cuts(shot: Dictionary) -> Array:
	var sid: String = str(shot.get("shot_id", ""))
	var ck: String = "%s#%d" % [sid, cur_scene]
	if _pace_cache.has(ck):
		return _pace_cache[ck]
	var out: Array = []
	_pace_cache[ck] = out
	if _pace_mode(shot) != "fast":
		return out
	var base: Dictionary = shot.get("camera", {})
	if base.has("keyframes") or bool(shot.get("hold", false)):
		return out
	var so: Dictionary = _tl_shot(sid)
	if so.is_empty():
		return out
	var a: float = float(so["start"])
	var b: float = float(so["end"])
	var dir: Dictionary = scenes.get("director", {})
	var every: float = clampf(float(dir.get("cut_every", 1.9)) / clampf(float(scenes.get("project", {}).get("scene_speed", 1.0)), 0.5, 2.0), 1.1, 6.0)   # RC28 nhip canh
	var min_seg: float = minf(1.1, every * 0.75)
	var hero: String = str(dir.get("hero", base.get("target", "")))
	var lines: Array = []
	for l: Dictionary in tl.get("lines", []):
		if str(l["shot_id"]) == sid:
			lines.append(l)
	var bounds: Array = []     # [time, is_line_start]
	for l: Dictionary in lines:
		bounds.append([float(l["start"]), true])
		for w: Dictionary in l.get("words", []):
			bounds.append([float(w["start"]), false])
	var cuts: Array[float] = []
	var last: float = a
	while true:
		var want: float = last + every
		if want > b - min_seg:
			break
		var pick: float = -1.0
		# prefer a new line (speaker change) close to the target time
		for bd: Array in bounds:
			var tt: float = float(bd[0])
			if bool(bd[1]) and tt >= last + min_seg and tt <= want + 0.6 and tt <= b - min_seg:
				pick = tt
				break
		if pick < 0.0:
			for bd2: Array in bounds:
				var t2: float = float(bd2[0])
				if t2 >= want - 0.25 and t2 <= b - min_seg:
					pick = t2
					break
		if pick < 0.0:
			pick = want
		cuts.append(pick)
		last = pick
	if cuts.is_empty():
		return out
	var cast_ids: Array = []
	for cid: String in chars.keys():
		cast_ids.append(cid)
	var rot: Array = ["cam_medium_close", "cam_close_up", "cam_medium", "cam_low_angle", "cam_medium_close", "cam_over_shoulder"]
	if aspect < 1.0:
		rot = ["cam_medium_close", "cam_close_up", "cam_medium", "cam_low_angle", "cam_medium_close", "cam_close_up"]
	var off: int = absi(sid.hash()) % rot.size()
	var prev_preset: String = str(base.get("preset", ""))
	var prev_target: String = str(base.get("target", ""))
	for i: int in range(cuts.size()):
		var t0: float = cuts[i]
		var t1: float = cuts[i + 1] if i + 1 < cuts.size() else b
		var mid: float = (t0 + t1) * 0.5
		var speaker: String = ""
		var listener: String = ""
		for l2: Dictionary in lines:
			if float(l2["start"]) <= mid + 0.05 and float(l2["end"]) >= t0 - 0.05:
				speaker = str(l2["speaker"])
		var subj: String = speaker if chars.has(speaker) else hero
		if not chars.has(subj):
			subj = str(base.get("target", ""))
		# listener: the other speaking cast member of this shot, else the nearest other actor
		var dialog_partner: String = ""
		for l3: Dictionary in lines:
			var sp3: String = str(l3["speaker"])
			if chars.has(sp3) and sp3 != subj:
				listener = sp3
				if chars.has(speaker):
					dialog_partner = sp3
		if listener.is_empty() and str(base.get("with", "")) != "" and str(base.get("with", "")) != subj:
			listener = str(base.get("with", ""))
		if listener.is_empty() and chars.has(subj):
			var best: float = 4.0
			for oc: String in cast_ids:
				if oc == subj or not (chars[oc] as Node3D).visible:
					continue
				var dd: float = _pos_of(oc, mid, 0).distance_to(_pos_of(subj, mid, 0))
				if dd < best:
					best = dd
					listener = oc
		var cam_d: Dictionary = {"depth_of_field": true, "auto": "rc22_pace"}
		if (i % 3) == 2 and listener != "" and chars.has(listener):
			cam_d["preset"] = "cam_reaction"
			cam_d["target"] = listener
			cam_d["move"] = "static"
		else:
			var pr: String = rot[(i + off) % rot.size()]
			if pr == prev_preset and subj == prev_target:
				pr = rot[(i + off + 1) % rot.size()]
			if pr == "cam_over_shoulder" and dialog_partner.is_empty():
				pr = "cam_medium"
			cam_d["preset"] = pr
			cam_d["target"] = subj
			if pr == "cam_over_shoulder":
				cam_d["with"] = dialog_partner
		if not chars.has(str(cam_d["target"])):
			continue
		prev_preset = str(cam_d["preset"])
		prev_target = str(cam_d["target"])
		out.append([t0, cam_d])
	return out


func _kf_time(a: Dictionary, sh_start: float, sh_end: float) -> float:
	if _line_times.is_empty():
		for l: Dictionary in tl.get("lines", []):
			_line_times[str(l["line_id"])] = [float(l["start"]), float(l["end"]), l.get("words", [])]
	return Timeline._resolve(a, sh_start, sh_end, _line_times)


func camera_at(t: float, shot: Dictionary, sh_start: float, sh_end: float) -> Dictionary:
	var seg: Array = _cam_seg(t, shot, sh_start)
	var c: Dictionary = seg[0]
	var s0: float = seg[1]
	var preset: Dictionary = _vert_preset(registry.get_asset(str(c.get("preset", "cam_medium"))))
	var key: String = "%s|%s|%.3f" % [shot.get("shot_id", ""), c.get("preset", ""), s0]
	var out: Dictionary
	if c.has("keyframes") and not (c["keyframes"] as Array).is_empty():
		out = _keyframed(c, t, sh_start, sh_end, preset)
	elif c.has("camera_point"):
		out = {"pos": Vector3.ZERO, "look": Vector3.FORWARD, "fov": float(preset.get("fov", 40.0)), "roll": 0.0, "subj": []}
		for cp: Dictionary in env_asset.get("camera_points", []):
			if str(cp["id"]) == str(c["camera_point"]):
				out["pos"] = v3(cp["position"])
				out["look"] = v3(cp["look_at"])
				out["fov"] = float(cp.get("fov", out["fov"]))
		if aspect < 1.0:
			out["fov"] = minf(80.0, float(out["fov"]) * 1.3)
		out = _apply_move(out, c, preset, t, s0, sh_end, key)
	else:
		var k: float = _fit_k(c, preset, key, s0, sh_end)
		out = _apply_move(_frame(c, preset, t, key, s0, k, sh_end), c, preset, t, s0, sh_end, key)
	if c.has("fov"):
		out["fov"] = float(c["fov"]) * float(out.get("fov_mul", 1.0))
	var pos: Vector3 = out["pos"]
	var look: Vector3 = out["look"]
	for ev2: Dictionary in scene_events:
		if str(ev2["type"]) == "camera_shake":
			var st0: float = float(ev2["time"])
			var du: float = float(ev2.get("duration", 0.5))
			if t >= st0 and t < st0 + du:
				var amp: float = float(ev2.get("intensity", 0.5)) * 0.06 * (1.0 - (t - st0) / du)
				pos += Vector3(sin(t * 47.0), sin(t * 53.0 + 1.0), cos(t * 41.0)) * amp
	var d_before: float = pos.distance_to(look)
	pos = _keep_in_room(pos)
	pos = _push_out(pos, look)
	var d_after: float = pos.distance_to(look)
	if d_after < d_before * 0.98 and d_after > 0.1:
		# may phai tien lai gan (tranh vat the) -> mo rong goc ong kinh de giu nguyen co hinh
		out["fov"] = minf(90.0, rad_to_deg(2.0 * atan(tan(deg_to_rad(float(out["fov"])) * 0.5) * d_before / d_after)))
	var tr: Dictionary = {"pos": pos, "look": look, "fov": float(out["fov"]), "yaw_off": 0.0}
	if not clean_preview:
		tr = _trans_camera(t, str(shot.get("shot_id", "")), pos, look, float(out["fov"]))
	pos = tr["pos"]
	look = tr["look"]
	var res: Dictionary = {"pos": pos, "look": look, "fov": float(tr["fov"]), "yaw_off": float(tr["yaw_off"]), "roll": float(out.get("roll", 0.0)),
		"subj": out.get("subj", []), "dof": {}}
	# do sau truong anh: preset co dof / depth_of_field / rack_focus
	var dof_on: bool = bool(c.get("depth_of_field", preset.get("dof", false)))
	if not clean_preview and dof_on and not (out.get("subj", []) as Array).is_empty():
		var fd: float = pos.distance_to(_target_info(str(out["subj"][0]), t)["center"])
		if out.has("focus"):
			fd = float(out["focus"])
		res["dof"] = {"focus": fd, "amount": 0.11 if fd < 3.0 else 0.06}
	return res


## Camera khong nam trong vat the (cay, cot, nha...): truot dan ve phia diem nhin cho toi khi ra ngoai.
func _push_out(pos: Vector3, look: Vector3) -> Vector3:
	if not _cam_inside(pos):
		return pos
	# vat thap (ban, ghe, xe): nang may len truoc; vat cao (nha, cay): truot ve phia diem nhin
	for i: int in range(1, 6):
		var up: Vector3 = pos + Vector3(0, 0.3 * float(i), 0)
		if not _cam_inside(up):
			return up
	var d: float = pos.distance_to(look)
	var step: float = 0.2
	var k: float = step
	while k < d - 0.3:
		var q: Vector3 = pos.lerp(look, k / d)
		if not _cam_inside(q):
			return q
		k += step
	return pos + Vector3(0, 0.0, 0)


func _keep_in_room(pos: Vector3) -> Vector3:
	if bool(env_asset.get("interior", false)):
		var bmin: Vector3 = v3(env_asset.get("bounds", {}).get("min", [-50, 0, -50]))
		var bmax: Vector3 = v3(env_asset.get("bounds", {}).get("max", [50, 10, 50]))
		return Vector3(clampf(pos.x, bmin.x + 0.3, bmax.x - 0.3), clampf(pos.y, 0.3, bmax.y - 0.25), clampf(pos.z, bmin.z + 0.3, bmax.z - 0.3))
	return Vector3(pos.x, maxf(pos.y, 0.08), pos.z)


func _keyframed(c: Dictionary, t: float, sh_start: float, sh_end: float, preset: Dictionary) -> Dictionary:
	var kfs: Array = c["keyframes"]
	var pts: Array = []
	for kf: Dictionary in kfs:
		var kt: float = _kf_time(kf["at"], sh_start, sh_end)
		var lk: Variant = kf.get("look_at", null)
		var lp: Vector3
		if lk is Array:
			lp = v3(lk)
		elif lk != null:
			lp = _target_info(str(lk), t)["center"]
		else:
			lp = Vector3.INF
		pts.append([kt, v3(kf["position"]) if kf.has("position") else Vector3.INF, lp, float(kf.get("fov", preset.get("fov", 40.0))), str(kf.get("ease", "in_out"))])
	pts.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	# vi tri / huong nhin bi thieu o keyframe -> lay keyframe gan nhat co gia tri
	for i: int in range(pts.size()):
		for j: int in [1, 2]:
			if pts[i][j] == Vector3.INF:
				for d: int in range(1, pts.size()):
					for q: int in [i - d, i + d]:
						if q >= 0 and q < pts.size() and pts[q][j] != Vector3.INF and pts[i][j] == Vector3.INF:
							pts[i][j] = pts[q][j]
				if pts[i][j] == Vector3.INF:
					pts[i][j] = Vector3(0, 1.6, 6) if j == 1 else Vector3(0, 1.2, 0)
	var a0: Array = pts[0]
	var a1: Array = pts[0]
	var u: float = 0.0
	if t >= float(pts[pts.size() - 1][0]):
		a0 = pts[pts.size() - 1]
		a1 = a0
	else:
		for i2: int in range(pts.size() - 1):
			if t >= float(pts[i2][0]) and t < float(pts[i2 + 1][0]):
				a0 = pts[i2]
				a1 = pts[i2 + 1]
				var span: float = maxf(0.001, float(a1[0]) - float(a0[0]))
				u = (t - float(a0[0])) / span
	match str(a1[4]):
		"linear":
			pass
		"in":
			u = u * u
		"out":
			u = 1.0 - (1.0 - u) * (1.0 - u)
		_:
			u = _ease(u)
	var subj: Array = []
	if c.has("target"):
		subj.append(str(c["target"]))
	return {"pos": (a0[1] as Vector3).lerp(a1[1], u), "look": (a0[2] as Vector3).lerp(a1[2], u), "fov": lerpf(float(a0[3]), float(a1[3]), u),
		"roll": deg_to_rad(float(c.get("roll", 0.0))), "subj": subj}


## Khung hinh co ban (chua chuyen dong) tai t. k = he so lui may de khong cat dau (tinh truoc, co dinh ca doan).
func _frame(c: Dictionary, preset: Dictionary, t: float, key: String, s0: float, k: float, sh_end: float = -1.0) -> Dictionary:
	var size: String = str(preset.get("shot_size", "medium"))
	var tid: String = str(c.get("target", ""))
	var ti: Dictionary = _target_info(tid, t)
	var h: float = ti["h"]
	var tp: Vector3 = ti["pos"]
	var fdir: Vector3 = SetBuilder.facing_dir(float(ti["facing"]))
	var is_prop: bool = str(ti["kind"]) == "prop"
	var dist: float = float(preset.get("dist_m", float(preset.get("distance_factor", 1.6)) * (maxf(0.35, float(ti["size"])) if is_prop else 1.9)))
	var cam_y: float = float(preset.get("height_m", h * float(preset.get("height_ratio", 0.85))))
	var look: Vector3 = tp + Vector3(0, h * float(preset.get("look_ratio", 0.75)), 0)
	var fov: float = float(preset.get("fov", 40.0))
	var roll: float = deg_to_rad(float(c.get("roll", preset.get("roll_deg", 0.0))))
	var side: float = float(c.get("side", 1.0))
	var subj: Array = [tid]
	var pos: Vector3
	match size:
		"two_shot":
			var wid: String = str(c.get("with", ""))
			var wi: Dictionary = _target_info(wid, t)
			var wp: Vector3 = wi["pos"]
			var mid: Vector3 = (tp + wp) * 0.5
			var line: Vector3 = wp - tp
			line.y = 0
			var perp: Vector3 = Vector3(-line.z, 0, line.x).normalized()
			var avg_face: Vector3 = fdir + SetBuilder.facing_dir(float(wi["facing"]))
			if perp.dot(avg_face) < 0:
				perp = -perp
			if perp.length() < 0.1:
				perp = fdir
			if avg_face.length() > 0.5:
				perp = (perp + avg_face.normalized() * 1.2).normalized()
			var hh: float = maxf(h, float(wi["h"]))
			var dd: float = maxf(dist, line.length() * 1.25 + 1.2)
			look = mid + Vector3(0, hh * float(preset.get("look_ratio", 0.7)), 0)
			var k2: String = "2|" + key
			if sh_end > s0 and chars.has(tid) and chars.has(wid) and (not (env_asset.get("obstacles", []) as Array).is_empty() or not _tall_prop_boxes().is_empty() or _director_camera()) and str(c.get("move", preset.get("default_move", "static"))) == "static":
				# One stable world-space azimuth for the whole shot; avoid flipping when actors turn.
				var safe_key: String = "2safe|%s|%.5f" % [key, k]
				if not _angle_cache.has(safe_key):
					_angle_cache[safe_key] = _pick_two_safe(tid, wid, preset, s0, sh_end, dist, k)
				var safe: Vector3 = _angle_cache[safe_key]
				pos = mid + Vector3.FORWARD.rotated(Vector3.UP, safe.x) * dd * k * safe.y + Vector3(0, hh * float(preset.get("height_ratio", 0.85)) + safe.z, 0)
				pos = _keep_in_room(pos)
			else:
				if not _angle_cache.has(k2):
					_angle_cache[k2] = _pick_two(mid, perp, dd, hh, preset, look, tid, wid, s0)
				var pk: Vector2 = _angle_cache[k2]
				pos = mid + perp.rotated(Vector3.UP, pk.x) * dd * pk.y * k + Vector3(0, hh * float(preset.get("height_ratio", 0.85)), 0)
			subj = [tid, wid]
		"three_shot":
			var ids: Array = [tid] if tid != "" else []
			for g: Variant in c.get("group", []):
				if not ids.has(str(g)):
					ids.append(str(g))
			var mid3: Vector3 = Vector3.ZERO
			var face3: Vector3 = Vector3.ZERO
			var hh3: float = 0.0
			var pts3: Array = []
			for g2: String in ids:
				var gi: Dictionary = _target_info(g2, t)
				mid3 += gi["pos"]
				pts3.append(gi["pos"])
				face3 += SetBuilder.facing_dir(float(gi["facing"]))
				hh3 = maxf(hh3, float(gi["h"]))
			mid3 /= float(maxi(1, ids.size()))
			var spread: float = 0.0
			for q3: Vector3 in pts3:
				spread = maxf(spread, Vector2(q3.x - mid3.x, q3.z - mid3.z).length())
			var dir3: Vector3 = face3.normalized() if face3.length() > 0.3 else fdir
			look = mid3 + Vector3(0, hh3 * float(preset.get("look_ratio", 0.68)), 0)
			var k3: String = "3|" + key
			var dd3: float = maxf(dist, spread * 2.2 + 1.5)
			if not _angle_cache.has(k3):
				_angle_cache[k3] = _pick_group(ids, mid3, dd3, hh3, preset, look, s0)
			pos = mid3 + Vector3(0, 0, 1).rotated(Vector3.UP, float(_angle_cache[k3])) * dd3 * k + Vector3(0, hh3 * float(preset.get("height_ratio", 0.85)), 0)
			subj = ids
		"over_shoulder":
			var wid2: String = str(c.get("with", ""))
			var wi2: Dictionary = _target_info(wid2, t)
			var wp2: Vector3 = wi2["pos"]
			var dirv: Vector3 = tp - wp2
			dirv.y = 0
			dirv = dirv.normalized() if dirv.length() > 0.01 else fdir
			var sgn: float = side
			var ax: int = _axis_side(tid, wid2)
			if ax != 0:
				# quy tac 180 do: may nam cung phia truc noi hai nguoi voi shot dau tien cua cap nay
				var trial: Vector3 = wp2 - dirv * 1.5 + Vector3(-dirv.z, 0, dirv.x) * 0.75
				sgn = 1.0 if _side_of(tid, wid2, tp, wp2, trial) == ax else -1.0
			var sidev: Vector3 = Vector3(-dirv.z, 0, dirv.x) * sgn
			look = tp + Vector3(0, h * float(preset.get("look_ratio", 0.9)), 0)
			# vai nguoi nghe o mot ben khung (khong che mat nguoi noi): tang do lech ngang tu 0.6 m cho toi khi dat
			var kl: String = "os|" + key
			if not _angle_cache.has(kl):
				var lat: float = 1.2
				var whead: Vector3 = wp2 + Vector3(0, float(wi2["h"]) * 0.86, 0)
				for li: int in range(12):
					var la: float = 0.5 + 0.09 * float(li)
					var cp: Vector3 = wp2 - dirv * 1.0 + sidev * la + Vector3(0, float(wi2["h"]) * 0.9, 0)
					var pw: Vector3 = projectv(cp, look, float(preset.get("fov", 40.0)), 0.0, whead)
					var pt: Vector3 = projectv(cp, look, float(preset.get("fov", 40.0)), 0.0, tp + Vector3(0, h * 0.86, 0))
					lat = la
					if absf(pw.x - pt.x) > 0.5 and absf(pt.x) < 0.45:
						break
				_angle_cache[kl] = lat
			# lui may (k) thi lech ngang theo cung ti le -> vai nguoi nghe van o mep khung
			pos = wp2 - dirv * 1.0 * k + sidev * float(_angle_cache[kl]) * k + Vector3(0, float(wi2["h"]) * 0.9, 0)
		"pov":
			pos = tp + Vector3(0, h * 0.86, 0) + fdir * 0.3
			if c.has("with"):
				look = _target_info(str(c["with"]), t)["center"]
			else:
				look = pos + fdir * 6.0 - Vector3(0, 0.4, 0)
			subj = [str(c["with"])] if c.has("with") else []
		"birds_eye":
			pos = tp + Vector3(0, float(preset.get("height_m", 8.5)) * k, 0) + fdir * 0.6
			look = tp + Vector3(0, 0.4, 0)
		"worms_eye":
			var aw: float = _pick_angle(tid, key, s0, dist, cam_y, look, side, ti)
			pos = tp + fdir.rotated(Vector3.UP, aw) * dist * k + Vector3(0, cam_y, 0)
			look = tp + Vector3(0, h, 0)
		"insert", "object":
			var ctr: Vector3 = ti["center"]
			var ai: float = _pick_angle(tid, key, s0, dist, 0.0, ctr, side, ti)
			var dv: Vector3 = fdir.rotated(Vector3.UP, ai)
			if size == "insert":
				pos = ctr + (dv * 0.72 + Vector3(0, 0.7, 0)) * dist * k
			else:
				pos = ctr + dv * dist * k + Vector3(0, float(ti["size"]) * 0.25, 0)
			look = ctr
		"tracking", "follow":
			var vel: Vector3 = _velocity(tid, t)
			var mdir: Vector3 = Vector3(vel.x, 0, vel.z).normalized() if Vector2(vel.x, vel.z).length() > 0.25 else fdir
			if size == "tracking":
				# giu cung mot phia so voi huong chuyen dong trong ca canh (lien tuc huong chuyen dong giua cac shot)
				var ts: float = float(c.get("side", _track_side.get(tid, 1.0)))
				_track_side[tid] = ts
				var latv: Vector3 = Vector3(-mdir.z, 0, mdir.x) * ts
				pos = tp + latv * dist * k + mdir * 0.6 + Vector3(0, cam_y, 0)
				look = tp + mdir * 0.5 + Vector3(0, h * float(preset.get("look_ratio", 0.6)), 0)
			else:
				var avg: Vector3 = Vector3.ZERO
				for i: int in range(6):
					avg += _target_info(tid, maxf(s0, t - float(i) * 0.1))["pos"]
				avg /= 6.0
				pos = avg - mdir * dist * k + Vector3(0, cam_y, 0)
				look = tp + mdir * 1.2 + Vector3(0, h * float(preset.get("look_ratio", 0.75)), 0)
		_:
			# 1 nguoi / 1 cho: chon goc khong bi che, dung phia truc 180 do neu co nguoi doi thoai (with)
			var a: float = _pick_angle(tid, key, s0, dist, cam_y, look, side, ti, str(c.get("with", "")))
			var dv2: Vector3 = fdir.rotated(Vector3.UP, a)
			var fdist: float = float(_angle_dist.get("a|" + key, 1.0))
			pos = tp + dv2 * dist * k * fdist + Vector3(0, cam_y, 0)
			if fdist < 0.99:
				fov = minf(75.0, rad_to_deg(2.0 * atan(tan(deg_to_rad(fov) * 0.5) / fdist)))
			# khoang nhin: nhan vat nhin sang ben nao thi chua khoang trong ben do
			if str(ti["kind"]) == "cast" and size in ["full", "medium", "medium_close", "close"]:
				var fw: Vector3 = (look - pos).normalized()
				var rt: Vector3 = fw.cross(Vector3.UP).normalized()
				look += rt * fdir.dot(rt) * 0.1 * dist * k * tan(deg_to_rad(fov) * 0.5) * 2.0
			if is_prop:
				look = ti["center"]
	return {"pos": pos, "look": look, "fov": fov, "roll": roll, "subj": subj}


func _velocity(id: String, t: float) -> Vector3:
	if not chars.has(id) and not prop_nodes.has(id):
		return Vector3.ZERO
	var a: Vector3 = _target_info(id, t - 0.1)["pos"]
	var b: Vector3 = _target_info(id, t + 0.1)["pos"]
	return (b - a) / 0.2


## Chuyen dong may theo tien do u cua doan [s0, sh_end].
func _apply_move(f: Dictionary, c: Dictionary, preset: Dictionary, t: float, s0: float, sh_end: float, key: String) -> Dictionary:
	var mv: String = str(c.get("move", preset.get("default_move", "static")))
	var amt: float = float(c.get("move_amount", preset.get("move_amount", 1.0)))
	var u: float = clampf((t - s0) / maxf(0.01, sh_end - s0), 0.0, 1.0)
	var e: float = _ease(u)
	var pos: Vector3 = f["pos"]
	var look: Vector3 = f["look"]
	var off: Vector3 = pos - look
	var fw: Vector3 = (look - pos).normalized()
	var right: Vector3 = fw.cross(Vector3.UP).normalized() if absf(fw.y) < 0.999 else Vector3.RIGHT
	match mv:
		"locked", "pan_follow":
			if not _angle_cache.has("lk|" + key):
				var f0: Dictionary = _frame(c, preset, s0, key, s0, _fit_k(c, preset, key, s0, sh_end), sh_end)
				_angle_cache["lk|" + key] = [f0["pos"], f0["look"]]
			var lk: Array = _angle_cache["lk|" + key]
			pos = lk[0]
			if mv == "locked":
				look = lk[1]
		"push_in":
			pos = look + off * lerpf(1.0, 1.0 - 0.18 * amt, e)
		"pull_out":
			pos = look + off * lerpf(1.0 - 0.18 * amt, 1.0, e)
		"dolly_in":
			pos = look + off * lerpf(1.0, maxf(0.35, 1.0 - 0.4 * amt), e)
		"dolly_out":
			pos = look + off * lerpf(maxf(0.35, 1.0 - 0.4 * amt), 1.0, e)
		"orbit_left":
			pos = look + off.rotated(Vector3.UP, -0.35 * amt * e)
		"orbit_right":
			pos = look + off.rotated(Vector3.UP, 0.35 * amt * e)
		"pan_left", "pan_right":
			var pa: float = (0.5 if mv == "pan_right" else -0.5) * amt * (1.0 - _ease(minf(1.0, u / 0.7)))
			look = pos + (look - pos).rotated(Vector3.UP, pa)
		"tilt_up", "tilt_down":
			var dy: float = off.length() * 0.7 * amt * (1.0 - _ease(minf(1.0, u / 0.7)))
			look += Vector3(0, -dy if mv == "tilt_up" else dy * 1.4, 0)
		"crane_up":
			pos += Vector3(0, -minf(pos.y - 0.4, 1.6 * amt) * (1.0 - e), 0)
		"crane_down":
			pos += Vector3(0, 3.0 * amt * (1.0 - e), 0)
		"track_left", "track_right":
			var sh: Vector3 = right * (e - 0.5) * 1.6 * amt * (1.0 if mv == "track_right" else -1.0)
			pos += sh
			look += sh * 0.5
		"handheld":
			pos += Vector3(sin(t * 1.7) * 0.025, sin(t * 2.3) * 0.02, cos(t * 1.3) * 0.02) * amt
			look += Vector3(sin(t * 1.1 + 0.4) * 0.02, sin(t * 1.9) * 0.015, 0) * amt
		"punch_zoom":
			var tp0: float = s0 + (sh_end - s0) * float(c.get("punch_at", 0.3))
			var kz: float = clampf((t - tp0) / 0.12, 0.0, 1.0)
			f["fov_mul"] = 1.0 - minf(0.6, 0.42 * amt) * kz
		"rack_focus":
			if c.has("with") and c.has("target"):
				var near_d: float = pos.distance_to(_target_info(str(c["with"]), t)["center"])
				var far_d: float = pos.distance_to(_target_info(str(c["target"]), t)["center"])
				f["focus"] = lerpf(near_d, far_d, _ease((u - 0.35) / 0.3))
		"reveal":
			var e2: float = _ease(minf(1.0, u / 0.6))
			var lk0: Vector3 = pos + (look - pos).rotated(Vector3.UP, 0.75 * amt) + Vector3(0, 0.6, 0)
			look = lk0.lerp(look, e2)
			pos += right * 1.0 * amt * (1.0 - e2)
	f["fov"] = float(f["fov"]) * float(f.get("fov_mul", 1.0))
	f["pos"] = pos
	f["look"] = look
	return f


## He so lui may: tang dan cho toi khi dau/chan (tuy co shot) cua moi nhan vat trong khung o 3 thoi diem cua doan.
func _fit_k(c: Dictionary, preset: Dictionary, key: String, s0: float, sh_end: float) -> float:
	if _fit_cache.has(key):
		return _fit_cache[key]
	_fit_cache[key] = 1.0
	var size: String = str(preset.get("shot_size", "medium"))
	if not size in SIZES_FIT or c.has("camera_point"):
		return 1.0
	var mv: String = str(c.get("move", preset.get("default_move", "static")))
	var times: Array = [s0 + 0.05, (s0 + sh_end) * 0.5, sh_end - 0.05]
	if mv in MOVES_LATE:
		times = [sh_end - 0.05]
	for ev: Dictionary in scene_events:
		if str(ev["type"]) == "vfx" and float(ev["time"]) >= s0 - 0.01 and float(ev["time"]) < sh_end and VFX_TOP.has(str(registry.get_asset(str(ev["vfx"])).get("kind", ""))):
			times.append(minf(sh_end - 0.05, float(ev["time"]) + 0.6))
	var k: float = 1.0
	for it: int in range(16):
		var ok: bool = true
		for tt: float in times:
			var f: Dictionary = _apply_move(_frame(c, preset, tt, key, s0, k, sh_end), c, preset, tt, s0, sh_end, key)
			if not _frame_ok(f, size, tt).is_empty():
				ok = false
				break
		if ok:
			break
		var nk: float = k * 1.08
		var ft: Dictionary = _frame(c, preset, s0 + 0.05, key, s0, nk, sh_end)
		if _cam_inside(ft["pos"]) or _out_of_room(ft["pos"]):
			break
		k = nk
		if k > 2.6:
			break
	_fit_cache[key] = k
	return k


## Hieu ung tren dau can cho trong khung: kind -> do cao dinh hieu ung tren dinh dau (m)
const VFX_TOP: Dictionary = {"thought_bubble": 1.25, "speech_bubble": 0.95, "question": 0.75, "exclaim": 0.75, "idea": 0.7, "arrow": 1.0,
	"zzz": 0.9, "heart": 0.85, "anger": 0.3, "text_3d": 0.85}


## Kiem tra bo cuc -> "" neu dat, nguoc lai mo ta loi (dau bi cat, ra ngoai khung...)
func _frame_ok(f: Dictionary, size: String, t: float) -> String:
	var subj: Array = f.get("subj", [])
	for ev: Dictionary in scene_events:
		if str(ev["type"]) != "vfx" or not subj.has(str(ev.get("target", ""))) or not chars.has(str(ev.get("target", ""))):
			continue
		var kind: String = str(registry.get_asset(str(ev["vfx"])).get("kind", ""))
		var d: float = float(ev.get("duration", 2.0))
		if not VFX_TOP.has(kind) or t < float(ev["time"]) or t > float(ev["time"]) + d:
			continue
		var ti0: Dictionary = _target_info(str(ev["target"]), t)
		var vtop: Vector3 = (ti0["pos"] as Vector3) + Vector3(0, float(ti0["h"]) + float(VFX_TOP[kind]) * float(ev.get("scale", 1.0)), 0)
		var pv: Vector3 = projectv(f["pos"], f["look"], float(f["fov"]), float(f.get("roll", 0.0)), vtop)
		if pv.y > 0.97 or absf(pv.x) > 0.97:
			return "hiệu ứng %s trên đầu %s bị cắt" % [ev["vfx"], ev["target"]]
	for sid: Variant in subj:
		if not chars.has(str(sid)):
			continue
		var ti: Dictionary = _target_info(str(sid), t)
		var top: Vector3 = (ti["pos"] as Vector3) + Vector3(0, float(ti["h"]) + 0.06, 0)
		var hc: Vector3 = ti["center"]
		var pt: Vector3 = projectv(f["pos"], f["look"], float(f["fov"]), float(f.get("roll", 0.0)), top)
		var pc: Vector3 = projectv(f["pos"], f["look"], float(f["fov"]), float(f.get("roll", 0.0)), hc)
		if pc.z < 0.2 or absf(pc.x) > 0.9 or absf(pc.y) > 0.95:
			return "%s ngoài khung" % sid
		if pt.y > 0.95 or absf(pt.x) > 0.95:
			return "đầu %s bị cắt" % sid
		if size in ["wide", "full", "three_shot", "tracking"]:
			var pf: Vector3 = projectv(f["pos"], f["look"], float(f["fov"]), float(f.get("roll", 0.0)), ti["pos"])
			if pf.y < -0.98:
				return "chân %s bị cắt" % sid
	return ""


func _cam_inside(pos: Vector3) -> bool:
	for o: Dictionary in env_asset.get("obstacles", []):
		var c: Vector3 = v3(o["center"])
		var sz: Vector3 = v3(o["size"])
		if absf(pos.x - c.x) < sz.x * 0.5 + 0.1 and absf(pos.z - c.z) < sz.z * 0.5 + 0.1 and pos.y < c.y + sz.y * 0.5 + 0.05 and pos.y > c.y - sz.y * 0.5 - 0.05:
			return true
	return false


## Quy tac 180 do: phia cua camera so voi truc noi a-b (sap xep theo id de on dinh).
func _side_of(a: String, b: String, pa: Vector3, pb: Vector3, cam_pos: Vector3) -> int:
	var p0: Vector3 = pa if a < b else pb
	var p1: Vector3 = pb if a < b else pa
	var cr: float = (p1 - p0).cross(cam_pos - p0).y
	return 1 if cr >= 0.0 else -1


## Phia da chon cho cap a-b trong canh hien tai: lay tu shot dau tien (theo thu tu phim) co ca hai nguoi. 0 = chua co.
func _axis_side(a: String, b: String) -> int:
	if _no_axis or a == "" or b == "" or not chars.has(a) or not chars.has(b) or cur_scene < 0:
		return 0
	var key: String = "%d|%s|%s" % [cur_scene, a if a < b else b, b if a < b else a]
	if _axis_cache.has(key):
		return int(_axis_cache[key])
	_axis_cache[key] = 0
	var sid: String = str(scenes["scenes"][cur_scene]["scene_id"])
	for so: Dictionary in tl.get("shots", []):
		if str(so["scene_id"]) != sid:
			continue
		var sh: Dictionary = shot_index.get(so["shot_id"], {})
		var cams: Array = [[sh.get("camera", {}), float(so["start"])]]
		for ev: Dictionary in scene_events:
			if str(ev["shot_id"]) == str(so["shot_id"]) and str(ev["type"]) == "camera_cut":
				cams.append([ev["camera"], float(ev["time"])])
		for cc: Array in cams:
			var cam_d: Dictionary = cc[0]
			var pr: Array = [str(cam_d.get("target", "")), str(cam_d.get("with", ""))]
			if pr.has(a) and pr.has(b):
				_no_axis = true
				var cs: Dictionary = camera_at(float(cc[1]) + 0.06, sh, float(so["start"]), float(so["end"]))
				_no_axis = false
				var side: int = _side_of(a, b, char_state(a, float(cc[1]) + 0.06)["pos"], char_state(b, float(cc[1]) + 0.06)["pos"], cs["pos"])
				_axis_cache[key] = side
				return side
	return 0


func _blocked_view(from: Vector3, to: Vector3, skip: String, t: float, skip2: String = "", skips: Array = []) -> bool:
	for cid: String in chars.keys():
		if cid == skip or cid == skip2 or skips.has(cid):
			continue
		var st: Dictionary = char_state(cid, t)
		var hh: float = float(chars[cid].get("height_m"))
		for y: float in [hh * 0.5, hh * 0.85]:
			var p: Vector3 = (st["pos"] as Vector3) + Vector3(0, y, 0)
			var seg: Vector3 = to - from
			var k: float = clampf((p - from).dot(seg) / maxf(seg.length_squared(), 0.0001), 0.0, 1.0)
			if k > 0.03 and k < 0.97 and (from + seg * k).distance_to(p) < 0.42:
				return true
	for o: Dictionary in env_asset.get("obstacles", []):
		var c: Vector3 = v3(o["center"])
		var sz: Vector3 = v3(o["size"])
		var y0: float = c.y - sz.y * 0.5
		var top: float = minf(c.y + sz.y * 0.5, float(o.get("view_h", c.y + sz.y * 0.5)))
		if top - y0 < 1.2 or str(o["id"]).begins_with("wall_"):
			continue
		var box: AABB = AABB(Vector3(c.x - sz.x * 0.5, y0, c.z - sz.z * 0.5), Vector3(sz.x, top - y0, sz.z))
		if box.has_point(to):
			continue
		if box.intersects_segment(from, to):
			return true
	for box2: AABB in _tall_prop_boxes(skip, skip2):
		if box2.has_point(to):
			continue
		if box2.grow(0.08).intersects_segment(from, to):
			return true
	return _pole_blocks(from, to)


## V1.0: do vat cao dat trong canh (cot den, hom thu, coi xay gio, GLB...) cung che duong nhin cua may quay.
func _tall_prop_boxes(skip: String = "", skip2: String = "") -> Array[AABB]:
	var out: Array[AABB] = []
	for pid: String in prop_nodes.keys():
		if pid == skip or pid == skip2:
			continue
		var n: Node3D = prop_nodes[pid]
		if not is_instance_valid(n) or not n.visible:
			continue
		var a: Dictionary = n.get_meta("asset", {})
		if str(a.get("motion", {}).get("kind", "")) == "animal":
			continue      # con vat: di chuyen, da tinh rieng
		var sz: Array = a.get("size_m", [])
		var h: float = float(sz[1]) if sz.size() == 3 else float(a.get("builder", {}).get("height_m", 0.0))
		if h < 1.0:
			continue
		var w: float = maxf(float(sz[0]) if sz.size() == 3 else 0.4, 0.15)
		var d: float = maxf(float(sz[2]) if sz.size() == 3 else 0.4, 0.15)
		var gp: Vector3 = n.global_position if n.is_inside_tree() else n.position
		var m: float = maxf(w, d)
		out.append(AABB(Vector3(gp.x - m * 0.5, gp.y, gp.z - m * 0.5), Vector3(m, h, m)))
	return out


## V0.15: pho co xe chay nen (background.traffic): khong dat may giua lan xe (xe di xuyen qua ong kinh).
func _in_lane(pos: Vector3) -> bool:
	var L: Dictionary = env_asset.get("builder", {}).get("layout", {})
	if not L.has("street") or cur_scene < 0:
		return false
	if int(scenes["scenes"][cur_scene].get("background", {}).get("traffic", 0)) <= 0:
		return false
	return absf(pos.z) < float(L["street"].get("road_width", 7.0)) * 0.5 + 0.3


## V0.14: may sat canh vat cao (dau ke hang, tu...) -> vat chiem ca mang hinh. Bo qua tuong va vat thap (ban, quay).
func _near_tall(pos: Vector3, r: float) -> bool:
	for o: Dictionary in env_asset.get("obstacles", []):
		if str(o["id"]).begins_with("wall_"):
			continue
		var c: Vector3 = v3(o["center"])
		var sz: Vector3 = v3(o["size"])
		var y0: float = c.y - sz.y * 0.5
		var top: float = minf(c.y + sz.y * 0.5, float(o.get("view_h", c.y + sz.y * 0.5)))
		if top - y0 < 1.2:
			continue
		if bool(env_asset.get("interior", false)):
			# do sat tuong (bep, tu ap tuong): may dung canh do khong bi che ca khung
			var bmn: Vector3 = v3(env_asset.get("bounds", {}).get("min", [-50, 0, -50]))
			var bmx: Vector3 = v3(env_asset.get("bounds", {}).get("max", [50, 10, 50]))
			if c.x - sz.x * 0.5 < bmn.x + 0.4 or c.x + sz.x * 0.5 > bmx.x - 0.4 or c.z - sz.z * 0.5 < bmn.z + 0.4 or c.z + sz.z * 0.5 > bmx.z - 0.4:
				continue
		if absf(pos.x - c.x) < sz.x * 0.5 + r and absf(pos.z - c.z) < sz.z * 0.5 + r:
			return true
	for b: AABB in _tall_prop_boxes():
		if absf(pos.x - b.get_center().x) < b.size.x * 0.5 + r and absf(pos.z - b.get_center().z) < b.size.z * 0.5 + r:
			return true
	return false


## V0.14: cot manh (bien so quay, cot den...) nam tren duong nhin -> che mat nhan vat.
func _pole_blocks(from: Vector3, to: Vector3) -> bool:
	var a2: Vector2 = Vector2(from.x, from.z)
	var b2: Vector2 = Vector2(to.x, to.z)
	var ab: Vector2 = b2 - a2
	var l2: float = maxf(ab.length_squared(), 0.0001)
	for o: Dictionary in env_asset.get("obstacles", []):
		for pl: Variant in o.get("poles", []):
			var p: Array = pl
			var c2: Vector2 = Vector2(float(p[0]), float(p[1]))
			var k: float = clampf((c2 - a2).dot(ab) / l2, 0.0, 1.0)
			if k < 0.05 or k > 0.95:
				continue
			var y: float = lerpf(from.y, to.y, k)
			if y < float(p[2]) - 0.05 or y > float(p[3]) + 0.05:
				continue
			if (a2 + ab * k).distance_to(c2) < float(p[4]) + 0.09:
				return true
	return false


## Nguoi khac che mat target (o gan may hon, chieu vao gan dau target) o dau shot va sau 1 giay?
func _occluded(pos: Vector3, look: Vector3, tid: String, s0: float, ti: Dictionary) -> bool:
	return _occlusion(pos, look, tid, s0, ti) > 0


func _occlusion(pos: Vector3, look: Vector3, tid: String, s0: float, ti: Dictionary) -> int:
	var n: int = 0
	if str(ti.get("kind", "")) != "cast":
		return 0
	for tt: float in [s0 + 0.05, s0 + 1.0]:
		var th: Vector3 = _target_info(tid, tt)["center"]
		var pt: Vector3 = projectv(pos, look, 40.0, 0.0, th)
		for cid: String in chars.keys():
			if cid == tid:
				continue
			var oi: Dictionary = _target_info(cid, tt)
			var fo: Vector3 = SetBuilder.facing_dir(float(oi["facing"]))
			var ro: Vector3 = Vector3(-fo.z, 0, fo.x)
			for q: Vector3 in [Vector3(0, 0.86, 0), Vector3(0, 0.6, 0), Vector3(0.4, 0.9, 0), Vector3(-0.4, 0.9, 0), Vector3(0, 1.1, 0)]:
				var po: Vector3 = projectv(pos, look, 40.0, 0.0, (oi["pos"] as Vector3) + Vector3(0, float(oi["h"]) * q.y, 0) + ro * q.x)
				if po.z > 0.05 and po.z < pt.z - 0.2 and absf(po.x - pt.x) < 0.34 and absf(po.y - pt.y) < 0.5:
					n += 1
	return n


## Co nguoi khac dung sat cho dat may (che gan ong kinh)?
func _someone_at(pos: Vector3, skip: String, t: float) -> bool:
	for cid: String in chars.keys():
		if cid == skip:
			continue
		var p: Vector3 = char_state(cid, t)["pos"]
		if Vector2(p.x - pos.x, p.z - pos.z).length() < 0.75 and pos.y < p.y + float(chars[cid].get("height_m")) + 0.2:
			return true
	return false


func _out_of_room(pos: Vector3) -> bool:
	if not bool(env_asset.get("interior", false)):
		return false
	var bmin: Vector3 = v3(env_asset.get("bounds", {}).get("min", [-50, 0, -50]))
	var bmax: Vector3 = v3(env_asset.get("bounds", {}).get("max", [50, 10, 50]))
	return pos.x < bmin.x + 0.3 or pos.x > bmax.x - 0.3 or pos.z < bmin.z + 0.3 or pos.z > bmax.z - 0.3


## Goc quanh huong mat cua target (rad). Uu tien phia truoc mat; bi che thi vong ra hai ben, ra sau.
## partner != "": chi nhan goc nam cung phia truc 180 do (neu tim duoc).
var _angle_dist: Dictionary = {}   # V0.14: "a|key" -> he so khoang cach (may lai gan khi nhan vat quay vao tuong)


func _pick_angle(tid: String, key: String, s0: float, dist: float, cam_y: float, look: Vector3, side: float, ti: Dictionary, partner: String = "") -> float:
	var ck: String = "a|" + key
	if _angle_cache.has(ck):
		return _angle_cache[ck]
	var tp: Vector3 = ti["pos"]
	var fdir: Vector3 = SetBuilder.facing_dir(float(ti["facing"]))
	var ax: int = _axis_side(tid, partner) if partner != "" else 0
	var pp: Vector3 = _target_info(partner, s0 + 0.05)["pos"] if ax != 0 else Vector3.ZERO
	var best: float = deg_to_rad(18.0 * side)
	var found: bool = false
	var fb_cost: float = 1e9
	var behind: float = INF
	var behind_axis: bool = false
	for pass_i: int in range(3):
		if pass_i == 1 and behind_axis:
			continue
		for deg: float in [18.0, -18.0, 35.0, -35.0, 0.0, 55.0, -55.0, 75.0, -75.0, 100.0, -100.0, 130.0, -130.0, 160.0, -160.0]:
			var a: float = deg_to_rad(deg * side)
			var pos: Vector3 = tp + fdir.rotated(Vector3.UP, a) * dist + Vector3(0, cam_y, 0)
			if pass_i == 2:
				# V0.14: nhan vat quay mat vao tuong/bep: may gan hon o goc cheo/ngang mat (ong kinh rong hon) thay vi sau lung
				if absf(deg) < 50.0 or absf(deg) > 80.0:
					continue
				var ok2: bool = false
				for fk: float in [0.7, 0.55, 0.42]:
					var p2: Vector3 = tp + fdir.rotated(Vector3.UP, a) * dist * fk + Vector3(0, cam_y, 0)
					if Vector2(p2.x - tp.x, p2.z - tp.z).length() < 0.9 or _out_of_room(p2) or _cam_inside(p2) or _near_tall(p2, 0.6):
						continue
					if ax != 0 and behind_axis and _side_of(tid, partner, tp, pp, p2) != ax:
						continue
					if _occlusion(p2, look, tid, s0, ti) == 0 and not _someone_at(p2, tid, s0 + 0.05) and not _blocked_view(p2, look, tid, s0 + 0.05):
						best = a
						_angle_dist[ck] = fk
						ok2 = true
						break
				if ok2:
					found = true
					break
				continue
			if _out_of_room(pos) or _cam_inside(pos) or _in_lane(pos):
				continue
			if pass_i == 0 and ax != 0 and _side_of(tid, partner, tp, pp, pos) != ax:
				continue
			var occ: int = _occlusion(pos, look, tid, s0, ti)
			var near: bool = _someone_at(pos, tid, s0 + 0.05)
			var blk: bool = _blocked_view(pos, look, tid, s0 + 0.05) or FilmDirector.background_blocked(pos, ti["center"], _background_boxes(s0 + 0.05))
			if occ == 0 and not near and not blk:
				if absf(deg) > 80.0 and pass_i < 2:
					# goc sach nhung sau lung: giu lai, thu tiep goc sat tuong phia truoc
					if behind == INF:
						behind = a
						behind_axis = pass_i == 0 and ax != 0
					continue
				best = a
				found = true
				break
			# khong co goc sach: nho goc it bi che nhat (uu tien phia truoc mat)
			var cost: float = float(occ) + (3.0 if near else 0.0) + (2.0 if blk else 0.0) + (1.5 if absf(deg) > 110.0 else 0.0) + (0.5 if pass_i == 1 else 0.0)
			if cost < fb_cost:
				fb_cost = cost
				best = a
		if found:
			break
	if not found and behind != INF:
		best = behind
	_angle_cache[ck] = best
	return best


## Huong may cho nhom (>= 3 nguoi): thu 24 huong quanh trung diem, chon huong thay nhieu mat nhat va dau khong che nhau.
func _pick_group(ids: Array, mid: Vector3, dd: float, hh: float, preset: Dictionary, look: Vector3, s0: float) -> float:
	var best: float = 0.0
	var best_score: float = -1e9
	for i: int in range(24):
		var a: float = float(i) * TAU / 24.0
		var dirc: Vector3 = Vector3(0, 0, 1).rotated(Vector3.UP, a)
		var cand: Vector3 = mid + dirc * dd + Vector3(0, hh * float(preset.get("height_ratio", 0.85)), 0)
		if _out_of_room(cand) or _cam_inside(cand) or _in_lane(cand):
			continue
		var score: float = 0.0
		var xs: Array = []
		for g: Variant in ids:
			var gi: Dictionary = _target_info(str(g), s0 + 0.05)
			var to_cam: Vector3 = cand - (gi["pos"] as Vector3)
			to_cam.y = 0
			score += SetBuilder.facing_dir(float(gi["facing"])).dot(to_cam.normalized())
			var pr: Vector3 = projectv(cand, look, float(preset.get("fov", 45.0)), 0.0, gi["center"])
			xs.append(pr.x)
		for p1: int in range(xs.size()):
			for p2: int in range(p1 + 1, xs.size()):
				if absf(float(xs[p1]) - float(xs[p2])) < 0.22:
					score -= 3.0
		if _blocked_view(cand, look, "", s0 + 0.05, "", ids):
			score -= 2.0
		if score > best_score:
			best_score = score
			best = a
	return best


## Goc cho khung 2-3 nguoi (xoay quanh trung diem) -> Vector2(goc, he so khoang cach)
func _pick_two(mid: Vector3, perp: Vector3, dd: float, hh: float, preset: Dictionary, look: Vector3, tid: String, wid: String, s0: float, group: Array = []) -> Vector2:
	var ax: int = _axis_side(tid, wid) if wid != "" else 0
	var tp: Vector3 = _target_info(tid, s0 + 0.05)["pos"]
	var wp: Vector3 = _target_info(wid, s0 + 0.05)["pos"] if wid != "" else Vector3.ZERO
	for pass_i: int in range(2):
		for fk: float in [1.0, 0.75]:
			for dg: float in [0.0, 25.0, -25.0, 50.0, -50.0, 80.0, -80.0, 115.0, -115.0, 150.0, -150.0, 180.0]:
				var cand: Vector3 = mid + perp.rotated(Vector3.UP, deg_to_rad(dg)) * dd * fk + Vector3(0, hh * float(preset.get("height_ratio", 0.85)), 0)
				if _out_of_room(cand) or _cam_inside(cand) or _in_lane(cand):
					continue
				if pass_i == 0 and ax != 0 and _side_of(tid, wid, tp, wp, cand) != ax:
					continue
				if not _blocked_view(cand, look, tid, s0 + 0.05, wid, group):
					return Vector2(deg_to_rad(dg), fk)
	return Vector2(0.0, 1.0)


## QA003: rank a fixed azimuth, distance and height across the full static two-shot.
## The camera follows the pair midpoint without rotating when their facing changes.
## Candidates are ranked, not declared guaranteed clear; impossible views remain QA failures.
func _director_camera() -> bool:
	return bool(scenes.get("director", {}).get("camera_safety", false))


func _background_boxes(t: float) -> Array[AABB]:
	if life == null or not _director_camera():
		return []
	return FilmDirector.background_boxes(life.extras_at(t))


func _pick_two_safe(tid: String, wid: String, preset: Dictionary, s0: float, sh_end: float, dist: float, k: float) -> Vector3:
	var samples: Array[Dictionary] = []
	var end: float = sh_end
	# Stop at an explicit camera cut in this segment.
	for ev: Dictionary in scene_events:
		if str(ev.get("type", "")) == "camera_cut" and float(ev["time"]) > s0 + 0.001 and float(ev["time"]) < end:
			end = float(ev["time"])
	var span: float = maxf(0.001, end - s0)
	var count: int = clampi(int(ceil(span / 0.5)) + 1, 5, 21)
	for i: int in range(count):
		var tt: float = lerpf(s0 + minf(0.01, span * 0.1), end - minf(0.01, span * 0.1), float(i) / float(count - 1))
		var a: Dictionary = _target_info(tid, tt)
		var b: Dictionary = _target_info(wid, tt)
		var ap: Vector3 = a["pos"]
		var bp: Vector3 = b["pos"]
		var mid: Vector3 = (ap + bp) * 0.5
		var hh: float = maxf(float(a["h"]), float(b["h"]))
		var line: Vector3 = bp - ap
		line.y = 0.0
		var dd: float = maxf(dist, line.length() * 1.25 + 1.2)
		samples.append({"t": tt, "a": a, "b": b, "mid": mid, "hh": hh, "dd": dd, "look": mid + Vector3(0, hh * float(preset.get("look_ratio", 0.7)), 0), "background_boxes": _background_boxes(tt)})
	var best: Vector3 = Vector3(0, 1, 0)
	var best_cost: float = INF
	var boxes: Array[AABB] = _tall_prop_boxes(tid, wid)
	var fov: float = float(preset.get("fov", 42.0))
	# Preserve existing axis when available; do not call _axis_side here (it re-enters camera_at).
	var axis_key: String = "%d|%s|%s" % [cur_scene, tid if tid < wid else wid, wid if tid < wid else tid]
	var ax: int = int(_axis_cache.get(axis_key, 0))
	for i: int in range(24):
		var angle: float = TAU * float(i) / 24.0
		var direction: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, angle)
		for fk: float in [1.0, 0.8, 1.2, 0.65, 0.5]:
			for lift: float in [0.0, 0.45, 0.9, 1.5]:
				var cost: float = lift * 1.2 + absf(fk - 1.0) * 4.0
				for sm: Dictionary in samples:
					var tt: float = sm["t"]
					var a: Dictionary = sm["a"]
					var b: Dictionary = sm["b"]
					var mid: Vector3 = sm["mid"]
					var hh: float = sm["hh"]
					var look: Vector3 = sm["look"]
					var cp: Vector3 = _keep_in_room(mid + direction * float(sm["dd"]) * k * fk + Vector3(0, hh * float(preset.get("height_ratio", 0.85)) + lift, 0))
					if _cam_inside(cp) or _in_lane(cp):
						cost += 1000.0
					if ax != 0 and _side_of(tid, wid, a["pos"], b["pos"], cp) != ax:
						cost += 20.0
					var heads: Array[Vector3] = []
					for info: Dictionary in [a, b]:
						var p: Vector3 = info["pos"]
						var head: Vector3 = info["center"]
						var pr: Vector3 = projectv(cp, look, fov, 0.0, head)
						heads.append(pr)
						var top: Vector3 = projectv(cp, look, fov, 0.0, p + Vector3(0, float(info["h"]) + 0.06, 0))
						if pr.z < 0.2 or absf(pr.x) > 0.87 or absf(pr.y) > 0.9 or top.y > 0.93 or absf(top.x) > 0.93:
							cost += 120.0
						if _blocked_view(cp, head, tid, tt, wid):
							cost += 90.0
						if FilmDirector.background_blocked(cp, head, sm["background_boxes"]):
							cost += 130.0
						# Include the original QA ray at 1.5m and upper torso (not just the midpoint).
						for box: AABB in boxes:
							if box.grow(0.05).has_point(cp):
								cost += 200.0
							for aim: Vector3 in [head, p + Vector3(0, 1.5, 0), p + Vector3(0, float(info["h"]) * 0.62, 0)]:
								if box.grow(0.05).intersects_segment(cp, aim):
									cost += 100.0
						var facing: Vector3 = SetBuilder.facing_dir(float(info["facing"]))
						var to_cam: Vector3 = cp - p
						to_cam.y = 0.0
						var front: float = facing.dot(to_cam.normalized())
						cost += (1.0 - front) * 4.0
						if front < -0.35:
							cost += 8.0
					if absf(heads[0].x - heads[1].x) < 0.25 and absf(heads[0].y - heads[1].y) < 0.30:
						cost += 100.0
					if cost >= best_cost:
						break
				if cost < best_cost:
					best_cost = cost
					best = Vector3(angle, fk, lift)
	return best


## Xe chay / con vat di theo prop_move; banh xe quay, chan buoc, duoi vay, canh quat quay (ham thuan cua t).
## Vi tri do vat tu chay (prop_move) tai t -> {pos, yaw, dist, moving}. Ham thuan cua t.
func _prop_motion(pid: String, t: float, with_animal: bool = true) -> Dictionary:
	var n: Node3D = prop_nodes[pid]
	var asset: Dictionary = n.get_meta("asset", {})
	var motion: Dictionary = asset.get("motion", {})
	var pos: Vector3 = n.get_meta("home", n.position)
	var yaw: float = n.get_meta("home_yaw", 0.0)
	var dist: float = 0.0
	var moving: bool = false
	var flying: bool = false
	var fly_h: float = 0.0
	for ev: Dictionary in scene_events:
		if str(ev["type"]) != "prop_move" or str(ev.get("prop_id", "")) != pid or float(ev["time"]) > t:
			continue
		var pts: Array = _prop_route(pid, ev, pos)
		if pts.size() < 2:
			continue
		var fl: bool = _flies(asset, ev, pos, pts[pts.size() - 1] if not pts.is_empty() else pos)
		var spd: float = float(motion.get("fly_speed_m_s" if fl else "speed_m_s", 1.3)) * float(ev.get("speed", 1.0))
		var span: float = float(ev.get("end_time", ev["time"])) - float(ev["time"])
		if span > 0.05:
			spd = maxf(spd, Timeline.path_len(pts) / span)
		var d: float = (minf(t, float(ev.get("end_time", t))) - float(ev["time"])) * spd
		var r: Array = _along(pts, d)
		pos = r[0]
		# huong xe: nhin truoc mot doan -> re cua muot, khong quay goc dot ngot
		var ahead: Vector3 = (_along(pts, d + 1.2)[0] as Vector3) - (_along(pts, maxf(0.0, d - 0.6))[0] as Vector3)
		if ahead.length() > 0.05:
			yaw = SetBuilder.yaw_of_facing(SetBuilder.facing_of_dir(ahead))
		elif (r[1] as Vector3).length() > 0.01:
			yaw = SetBuilder.yaw_of_facing(SetBuilder.facing_of_dir(r[1]))
		dist += d
		var mv: bool = t < float(ev.get("end_time", t)) and d < Timeline.path_len(pts) - 0.001
		moving = moving or t < float(ev.get("end_time", t))
		if fl:
			# bay vong cung: cat canh 1.5 m dau, ha canh 1.5 m cuoi
			var L: float = Timeline.path_len(pts)
			var hh: float = float(motion.get("fly_height_m", 2.0))
			var k: float = smoothstep(0.0, minf(1.5, L * 0.4), d) * smoothstep(0.0, minf(1.5, L * 0.4), L - d)
			pos.y += hh * k
			flying = mv or k > 0.01
			fly_h = hh * k
	var out: Dictionary = {"pos": pos, "yaw": yaw, "dist": dist, "moving": moving, "flying": flying, "fly_h": fly_h}
	if with_animal and str(motion.get("kind", "")) == "animal":
		_animal_extra(pid, n, asset, t, out)
	return out


func _animate_props(t: float) -> void:
	for pid: String in prop_nodes.keys():
		var n: Node3D = prop_nodes[pid]
		if not n.has_meta("home"):
			continue
		var asset: Dictionary = n.get_meta("asset", {})
		var motion: Dictionary = asset.get("motion", {})
		var pw: Dictionary = prop_world(pid, t)
		pw["eval_time"] = t
		if str(pw.get("mode", "")) == "hand":
			for usage: Dictionary in _uses:
				if str(usage["pid"]) == pid:
					pw["use_controlled"] = true
					if t >= float(usage["start"]) and t < float(usage["end"]):
						pw["use_pitch"] = ContactMotion.use_pitch(str(usage["kind"]), _use_weight(usage, t), t-float(usage["start"]), float(usage["end"])-float(usage["start"]))
		_place_prop_node(pid, pw)
		var dist: float = float(pw.get("dist", 0.0))
		var moving: bool = bool(pw.get("moving", false))
		var kind: String = str(motion.get("kind", ""))
		if kind == "animal":
			if str(pw.get("mode", "")) == "fixed":
				_pose_animal(n, str(asset.get("builder", {}).get("model", "")), t, pw)
			continue
		for ch: Node in n.get_children():
			var nm: String = str(ch.name)
			if nm.begins_with("Wheel"):
				(ch as Node3D).rotation.x = -dist / 0.4
			elif nm == "Rotor":
				(ch as Node3D).rotation.y = t * 18.0
			elif nm == "Drum":
				(ch as Node3D).rotation.y = t * 2.0
			elif nm.begins_with("Leg"):
				var ph: float = 0.0 if nm.ends_with("FL") or nm.ends_with("BR") or nm == "LegL" else PI
				(ch as Node3D).rotation.x = sin(t * 9.0 + ph) * 0.55 if moving else 0.0
			elif nm == "Tail":
				(ch as Node3D).rotation.y = sin(t * (10.0 if kind == "animal" else 4.0)) * 0.4
			elif nm == "Head" and kind == "animal":
				(ch as Node3D).rotation.x = (sin(t * 1.3 + float(pid.hash() % 7)) * 0.12) if not moving else sin(t * 9.0) * 0.06


## Duong di cua do vat chuyen dong (xe, con vat): theo path neu co; khong thi tranh vat can
## (xe dau trong boi canh, do vat khac) voi ban kinh = nua be rong + 0.25 m. Xe bay / thuyen giu duong thang.
func _prop_route(pid: String, ev: Dictionary, from: Vector3) -> Array:
	var key: String = "p|%s|%s|%.2f" % [pid, ev.get("to", ""), float(ev["time"])]
	if _route_cache.has(key):
		return _route_cache[key]
	var pts: Array = []
	for p: Dictionary in env_asset.get("paths", []):
		if str(p["id"]) == str(ev.get("path", "")):
			for q: Variant in p["points"]:
				pts.append(v3(q))
	var dest: Vector3 = v3(spots.get(str(ev["to"]), {}).get("position", [0, 0, 0]))
	var asset: Dictionary = (prop_nodes[pid] as Node3D).get_meta("asset", {})
	var model: String = str(asset.get("id", ""))
	var ground: bool = not (model in ["prp_airplane_01", "prp_helicopter_01", "prp_boat_01"]) and not _flies(asset, ev, from, dest)
	if not pts.is_empty():
		if (pts[0] as Vector3).distance_to(from) > 0.001:
			pts.push_front(from)
		if (pts[pts.size() - 1] as Vector3).distance_to(dest) > 0.001:
			pts.append(dest)
	if ground and set_b != null:
		var own: Array = []
		for o: Dictionary in set_b.obstacles:
			if str(o["id"]) == "prop:" + pid:
				own.append(o)
		for o2: Dictionary in own:
			set_b.obstacles.erase(o2)
		var sz: Array = asset.get("size_m", [0.5, 0.5, 0.5])
		var radius: float = maxf(float(sz[0]), float(sz[2])) * 0.5 + 0.05
		if not CollisionCore.route_clear(pts, set_b, radius):
			pts = _route(from, dest, radius)
		set_b.obstacles.append_array(own)
		if pts.size() < 2:
			_route_failures[key] = {"time": float(ev["time"]), "message": "RC17C BLOCKED_PROP_ROUTE %s -> %s" % [pid, ev.get("to", "")]}
	elif pts.is_empty():
		pts = [from, dest]
	_route_cache[key] = pts
	return pts


static func _ease(x: float) -> float:
	var k: float = clampf(x, 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


# ================================================================ V0.12 chuyen canh
## Thoi luong chia hai phia vet cat: truoc (cuoi shot truoc) va sau (dau shot nay). Khong lam doi timeline / thoai.
const TRN_SPLIT: Dictionary = {"fade_in": [0.0, 1.0], "fade_out": [1.0, 0.0], "fade_black": [0.5, 0.5], "fade_white": [0.5, 0.5],
	"dissolve": [0.0, 1.0], "slide": [0.0, 1.0], "wipe": [0.0, 1.0], "motion": [0.0, 1.0], "zoom": [0.5, 0.5], "whip": [0.5, 0.5],
	"blur": [0.5, 0.5], "match_cut": [0.5, 0.5], "flashback": [0.5, 0.5], "dream": [0.5, 0.5], "iris": [0.5, 0.5],
	"day_night": [0.0, 1.0], "timelapse": [0.0, 1.0]}
const TRN_PREV_FRAME: Array[String] = ["dissolve", "slide", "wipe", "motion"]
var _prev_light: Dictionary = {}


## Chuyen canh vao shot i -> {kind, before, after, dir, tr} (before/after = so giay moi phia, da gioi han trong do dai shot)
func trn_info(i: int) -> Dictionary:
	var shots: Array = tl.get("shots", [])
	if i < 0 or i >= shots.size() or not (shots[i] as Dictionary).has("transition_in"):
		return {}
	var tr: Dictionary = shots[i]["transition_in"]
	var a: Dictionary = registry.get_asset(str(tr.get("id", "")))
	var kind: String = str(a.get("kind", "cut"))
	if not TRN_SPLIT.has(kind):
		return {}
	var d: float = float(tr.get("duration", a.get("default_duration", 0.5)))
	var sp: Array = TRN_SPLIT[kind]
	var len_i: float = float(shots[i]["end"]) - float(shots[i]["start"])
	var before: float = 0.0
	if i > 0:
		before = minf(d * float(sp[0]), (float(shots[i - 1]["end"]) - float(shots[i - 1]["start"])) * 0.5)
	var after: float = minf(d * float(sp[1]), len_i * 0.5)
	if i == 0 and float(sp[1]) < 0.01:
		after = minf(d, len_i * 0.5)          # shot dau phim: khong co shot truoc -> lam phan "sau"
	return {"kind": kind, "before": before, "after": after, "dir": int(a.get("dir", 1)), "tr": tr, "i": i, "start": float(shots[i]["start"])}


## Hieu ung chuyen canh dang chay tai t -> {} hoac trn_info + {phase: "before"/"after", k: tien do 0..1 trong phase}
func transition_at(t: float) -> Dictionary:
	var shots: Array = tl.get("shots", [])
	if shots.is_empty():
		return {}
	var si: int = shot_at(t)
	var cur: Dictionary = trn_info(si)
	if not cur.is_empty() and float(cur["after"]) > 0.001 and t - float(cur["start"]) < float(cur["after"]):
		cur["phase"] = "after"
		cur["k"] = clampf((t - float(cur["start"])) / float(cur["after"]), 0.0, 1.0)
		return cur
	var nx: Dictionary = trn_info(si + 1)
	if not nx.is_empty() and float(nx["before"]) > 0.001 and float(nx["start"]) - t <= float(nx["before"]):
		nx["phase"] = "before"
		nx["k"] = clampf(1.0 - (float(nx["start"]) - t) / float(nx["before"]), 0.0, 1.0)
		return nx
	return {}


## Thay doi camera do chuyen canh: zoom (fov), lia nhanh (xoay), cat khop (dua 2 vat ve cung vi tri khung hinh).
func _trans_camera(t: float, shot_id: String, pos: Vector3, look: Vector3, fov: float) -> Dictionary:
	var out: Dictionary = {"pos": pos, "look": look, "fov": fov, "yaw_off": 0.0}
	var tr: Dictionary = transition_at(t)
	if tr.is_empty():
		return out
	var k: float = float(tr["k"])
	var before: bool = str(tr["phase"]) == "before"
	match str(tr["kind"]):
		"zoom":
			out["fov"] = fov * (lerpf(1.0, 0.35, _ease(k)) if before else lerpf(0.35, 1.0, _ease(k)))
		"whip":
			out["yaw_off"] = (-0.9 * k * k) if before else 0.9 * (1.0 - _ease(k))
		"match_cut":
			var mid: String = str(tr["tr"].get("match_from" if before else "match_to", ""))
			if mid != "" and (chars.has(mid) or prop_nodes.has(mid) or spots.has(mid)):
				var ti: Dictionary = _target_info(mid, t)
				var ctr: Vector3 = ti["center"]
				var fd: Vector3 = SetBuilder.facing_dir(float(ti["facing"]))
				var dd: float = 1.7 if str(ti["kind"]) == "cast" else 1.4 * maxf(0.5, float(ti["size"]))
				# giu dung khung khop quanh vet cat (40% moi phia), chuyen mem o phan con lai
				var w: float = _ease(k / 0.6) if before else 1.0 - _ease((k - 0.4) / 0.6)
				out["pos"] = pos.lerp(ctr + fd * dd + Vector3(0, 0.08, 0), w)
				out["look"] = look.lerp(ctr, w)
				out["fov"] = lerpf(fov, 40.0, w)
	return out


## Thong so ve man hinh cho film_ui: lop phu toan man hinh + khung hinh cu (hoa tan / truot / gat).
func _screen_fx(t: float, si: int) -> Array:
	var sc: Dictionary = {"fade": 0.0, "fade_white": 0.0, "blur": 0.0, "blur_dir": Vector2.ZERO, "wave": 0.0, "sepia": 0.0, "desat": 0.0,
		"tint": Color(1, 1, 1, 0), "vignette": 0.0, "flash": 0.0, "iris": -1.0, "iris_pt": Vector3.ZERO, "grain": 0.0, "cloud": 0.0}
	var prev: Dictionary = {}
	var tr: Dictionary = transition_at(t)
	if not tr.is_empty():
		var k: float = float(tr["k"])
		var before: bool = str(tr["phase"]) == "before"
		var s: float = k if before else 1.0 - k       # 1 tai vet cat
		match str(tr["kind"]):
			"fade_in":
				sc["fade"] = 1.0 - k
			"fade_out":
				sc["fade"] = k
			"fade_black":
				sc["fade"] = s
			"fade_white":
				sc["fade"] = s
				sc["fade_white"] = 1.0
			"dissolve", "slide", "wipe", "motion":
				var shots: Array = tl["shots"]
				var ii: int = int(tr["i"])
				if ii > 0:
					var dirv: int = int(tr["dir"])
					if str(tr["kind"]) == "motion":
						dirv = _motion_dir(t, ii)
						sc["blur"] = 0.7 * (1.0 - k)
						sc["blur_dir"] = Vector2(1, 0)
					prev = {"key": str(shots[ii]["shot_id"]), "t": float(shots[ii - 1]["end"]) - 0.02, "mode": str(tr["kind"]), "k": _ease(k), "dir": dirv}
				else:
					sc["fade"] = 1.0 - k
			"zoom":
				sc["blur"] = 0.8 * s
			"whip":
				sc["blur"] = 1.0 * s
				sc["blur_dir"] = Vector2(1, 0)
			"blur":
				sc["blur"] = 1.0 * s
			"flashback":
				sc["wave"] = s
				sc["flash"] = s * s * 0.9
				sc["desat"] = s
			"dream":
				sc["blur"] = 0.45 * s
				sc["wave"] = 0.7 * s
				sc["tint"] = Color(1.0, 0.84, 0.95, 0.35 * s)
				sc["flash"] = 0.3 * s
			"iris":
				sc["iris"] = 1.3 * (1.0 - _ease(k)) if before else 1.3 * _ease(k)
				var shot_d: Dictionary = shot_index.get(tl["shots"][shot_at(t)]["shot_id"], {})
				var tid: String = str(shot_d.get("camera", {}).get("target", ""))
				sc["iris_pt"] = _target_info(tid, t)["center"] if tid != "" else Vector3.INF
	# loc mau hoi tuong / tuong tuong (vfx_flashback, vfx_imagination) trong suot doan duration
	for ev: Dictionary in scene_events:
		if str(ev["type"]) != "vfx":
			continue
		var kind: String = str(registry.get_asset(str(ev["vfx"])).get("kind", ""))
		if kind != "flashback" and kind != "imagination":
			continue
		var t0: float = float(ev["time"])
		var d: float = float(ev.get("duration", registry.get_asset(str(ev["vfx"])).get("default_duration", 2.0)))
		if t < t0 or t >= t0 + d:
			continue
		var a: float = clampf(minf((t - t0) / 0.4, (t0 + d - t) / 0.4), 0.0, 1.0)
		if kind == "flashback":
			sc["sepia"] = maxf(float(sc["sepia"]), a)
			sc["vignette"] = maxf(float(sc["vignette"]), 0.85 * a)
			sc["grain"] = 0.5 * a
		else:
			sc["tint"] = Color(0.86, 0.9, 1.0, 0.28 * a)
			sc["cloud"] = a
			sc["blur"] = maxf(float(sc["blur"]), 0.12 * a)
			sc["flash"] = maxf(float(sc["flash"]), 0.12 * a)
	return [sc, prev]


## Huong gat cua trn_motion: theo huong nhan vat (target camera shot moi) dang chay tren man hinh. -1 trai / 1 phai.
func _motion_dir(t: float, i: int) -> int:
	var sh: Dictionary = shot_index.get(tl["shots"][i]["shot_id"], {})
	var tid: String = str(sh.get("camera", {}).get("target", ""))
	if tid == "" or cam == null:
		return 1
	var v: Vector3 = _velocity(tid, t)
	var cs: Dictionary = camera_at(t, sh, float(tl["shots"][i]["start"]), float(tl["shots"][i]["end"]))
	var fw: Vector3 = ((cs["look"] as Vector3) - (cs["pos"] as Vector3)).normalized()
	var rt: Vector3 = fw.cross(Vector3.UP).normalized()
	return -1 if v.dot(rt) < -0.1 else 1


## Goi o ensure_scene: chuyen canh ngay -> dem / tua nhanh o shot dau cua canh nay lay anh sang cua canh truoc.
func _setup_light_transition(sc: Dictionary) -> void:
	var shots: Array = tl.get("shots", [])
	for i: int in range(shots.size()):
		if str(shots[i]["scene_id"]) != str(sc["scene_id"]):
			continue
		var info: Dictionary = trn_info(i)
		if i > 0 and not info.is_empty() and str(info["kind"]) in ["day_night", "timelapse"]:
			var prev_sc: Dictionary = scenes["scenes"][_scene_idx(str(shots[i - 1]["scene_id"]))]
			var from_id: String = EnvLife.scene_light(registry, prev_sc, registry.get_asset(str(prev_sc["environment"])))
			life.set_transition(from_id, float(shots[i]["start"]), float(info["after"]), str(info["kind"]) == "timelapse")
		return


# RC15: replace visual rig only on a changed look; preserve held props and stable cast ID.
func _apply_wardrobe(shot_id: String) -> void:
	if shot_id == _wardrobe_active_shot:
		return
	_wardrobe_active_shot = shot_id
	var desired: Dictionary = wardrobe_by_shot.get(shot_id, {})
	for cid: String in chars.keys():
		var old: Node3D = chars[cid]
		var ce: Dictionary = cast_map[cid]
		var asset: Dictionary = registry.get_asset(str(ce["character"]))
		var resolved: Dictionary = registry.resolve_appearance(str(ce["character"]), desired.get(cid, ce.get("appearance", {})))
		var app: Dictionary = resolved["appearance"]
		if not (resolved["errors"] as Array).is_empty() or old.appearance == app:
			continue
		var next: Node3D = Character.new()
		add_child(next)
		next.setup(asset, app, exprs, baker)
		next.transform = old.transform
		# Reparent direct grip props only. Nested contents travel with their container.
		for grip_name: String in ["GripL", "GripR"]:
			var old_grip: Node3D = old.rig[grip_name]
			var new_grip: Node3D = next.rig[grip_name]
			for child: Node in old_grip.get_children():
				if child is Node3D and prop_nodes.values().has(child):
					child.reparent(new_grip, false)
		chars[cid] = next
		old.hide()
		# Free immediately: seeking many times in one frame must not accumulate visible rigs.
		NodeLifecycle.free_tree(old)




## RC18X foot lock: during stance the foot stays at the world point where it touched down, even when the
## route turns (the RC18A distance-driven gait assumed a straight path). Deterministic: the touchdown
## distance is derived from the gait phase, the root at that distance from the route. 3-DOF hip (swing,
## roll, twist) + knee from 2-bone sagittal IK. Swing phase unchanged.
func _foot_lock(pose: Dictionary, move: Dictionary, travel: float, sc: float, pos_now: Vector3, facing_now: float, hip_off: float) -> void:
	var gait: String = str(move["gait"])
	var cycle: float = 1.00 if gait == "act_walk_fast" else (0.72 if gait == "act_walk_slow" else 0.88)
	var duty: float = 0.60
	var d: float = travel / maxf(0.1, sc)
	var hip: float = 0.70 + float(pose.get("hips_y", 0.0))
	var yaw_now: float = SetBuilder.yaw_of_facing(facing_now)
	var inv: Basis = Basis(Vector3.UP, yaw_now).inverse()
	var lean: float = float(pose.get("hips_pitch", 0.0))
	var aa: float = 0.5 * duty * cycle
	for side: String in ["l", "r"]:
		var sx: float = -1.0 if side == "l" else 1.0
		var p: float = fposmod(d / cycle + (0.0 if side == "l" else 0.5), 1.0)
		var ds: float = travel - p * cycle * sc
		var planted_l: Vector3 = _planted_local(move, ds, sx * absf(hip_off), aa, sc, pos_now, inv)
		var foot_l: Vector3
		var lift: float = 0.0
		var tw: float = 0.0
		if p < duty:
			foot_l = planted_l
			tw = wrapf(_route_yaw(move, maxf(0.0, ds)) - yaw_now, -PI, PI)
		else:
			# swing in world space: from this stance's touch-down point to the next one (one cycle later)
			var u: float = (p - duty) / (1.0 - duty)
			# RC18A swing profile expressed as world-space progress: identical to RC18A on a straight path
			var ft: Vector2 = MotionQuality.foot_track(d, cycle, 0.0 if side == "l" else 0.5, duty)
			var mj: float = clampf((u * (1.0 - duty) * cycle + ft.x + aa) / cycle, 0.0, 1.0)
			var ds2: float = ds + cycle * sc
			var w0: Vector3 = _planted_world(move, ds, sx * absf(hip_off), aa, sc)
			var w1: Vector3 = _planted_world(move, ds2, sx * absf(hip_off), aa, sc)
			foot_l = inv * (w0.lerp(w1, mj) - pos_now) / sc
			lift = ft.y
			var y0: float = _route_yaw(move, maxf(0.0, ds))
			var y1: float = _route_yaw(move, maxf(0.0, ds2))
			tw = wrapf(lerp_angle(y0, y1, mj) - yaw_now, -PI, PI)
		# Lock weight fades continuously with turn size and leg reach; beyond that the RC18A straight gait
		# is used (a pivoting step) instead of an over-stretched leg that snaps when it comes back in reach.
		var reach2: float = Vector2(foot_l.x - sx * absf(hip_off), foot_l.z).length()
		var w_lock: float = MotionQuality.smooth(clampf(1.0 - (absf(tw) - 0.15) / 0.45, 0.0, 1.0)) * MotionQuality.smooth(clampf((0.46 - reach2) / 0.18, 0.0, 1.0))
		tw = clampf(tw, -0.6, 0.6)
		# undo the outermost hip twist (Euler YXZ: Ry applied last) before solving roll/swing
		var v: Vector3 = Basis(Vector3.UP, -tw) * Vector3(foot_l.x - sx * absf(hip_off), 0.0, foot_l.z)
		var down: float = hip - 0.0125 - lift
		var roll: float = atan2(v.x, down)
		var ang: Vector2 = MotionQuality.leg_angles(-v.z, sqrt(down * down + v.x * v.x))
		var o_sw: float = float(pose.get("leg_" + side + "_swing", 0.0))
		var o_kn: float = float(pose.get("knee_" + side, 0.0))
		var o_fp: float = float(pose.get("foot_" + side + "_pitch", 0.0))
		pose["leg_" + side + "_swing"] = lerpf(o_sw, ang.x + lean, w_lock)
		pose["knee_" + side] = lerpf(o_kn, ang.y, w_lock)
		pose["foot_" + side + "_pitch"] = lerpf(o_fp, -(ang.x - ang.y), w_lock)
		pose["leg_" + side + "_roll"] = roll * w_lock
		pose["leg_" + side + "_twist"] = tw * w_lock


func _route_yaw(move: Dictionary, dist: float) -> float:
	var r0: Array = _along(move["pts"], dist)
	var ah: Array = _along(move["pts"], dist + 0.16)
	var bh: Array = _along(move["pts"], maxf(0.0, dist - 0.16))
	var hd: Vector3 = (ah[0] as Vector3) - (bh[0] as Vector3)
	return SetBuilder.yaw_of_facing(SetBuilder.facing_of_dir(hd if hd.length_squared() > 0.00001 else r0[1]))


## Touch-down point of a stance that began at route distance ds, expressed in a root frame (pos, inverse yaw), rig units.
func _planted_world(move: Dictionary, ds: float, lat: float, fwd: float, sc: float) -> Vector3:
	# stance that began before the walk: extrapolate the straight RC18A gait backwards along the first heading
	var back: float = minf(ds, 0.0)
	var r0: Array = _along(move["pts"], maxf(ds, 0.0))
	var yb: Basis = Basis(Vector3.UP, _route_yaw(move, maxf(ds, 0.0)))
	return (r0[0] as Vector3) + yb * (Vector3(lat * sc, 0.0, -fwd * sc - back))


func _planted_local(move: Dictionary, ds: float, lat: float, fwd: float, sc: float, pos: Vector3, inv: Basis) -> Vector3:
	return inv * (_planted_world(move, ds, lat, fwd, sc) - pos) / sc



# ================================================================ RC21 lens guard
## Final safety net for every camera (presets, camera points and fallbacks alike): the lens must be inside
## the room, not inside furniture, and no one but the subject may stand in front of the lens.
## If that fails at the start, middle or end of the shot, the camera dollies toward its look point and/or
## rises, choosing the smallest change that is clear at all three times. One decision per shot
## (cached), applied as a relative offset, so moving cameras keep their motion and seek == render.
var _lens_cache: Dictionary = {}


func _lens_blocked(pos: Vector3, look: Vector3, target: String, t: float, fov: float = 0.0, keep: Array = []) -> bool:
	if _out_of_room(pos) or _cam_inside(pos):
		return true
	if fov > 0.0 and _foreground_blocked(pos, look, fov, target, t, keep):
		return true
	# tall furniture, tall props (lamp posts, GLB mailboxes), poles and mid-frame people: existing checks
	if _blocked_view(pos, look, target, t):
		return true
	var fwd: Vector3 = (look - pos).normalized()
	var dist_look: float = pos.distance_to(look)
	for cid: String in chars.keys():
		if cid == target or keep.has(cid):
			continue
		var c: Node3D = chars[cid]
		if not c.visible:
			continue
		var st: Dictionary = char_state(cid, t)
		var hh: float = float(c.get("height_m"))
		for y: float in [hh * 0.45, hh * 0.8, hh * 0.95]:
			var p: Vector3 = (st["pos"] as Vector3) + Vector3(0, y, 0)
			var v: Vector3 = p - pos
			var along: float = v.dot(fwd)
			if along <= 0.05 or along >= dist_look - 0.3:
				continue
			var lateral: float = (v - fwd * along).length()
			# near the lens a body fills the frame: wider tolerance close up
			var tol: float = 0.45 if along > 1.5 else 0.75
			if lateral < tol:
				return true
			# anyone within 1.8 m of the lens and inside the picture (even at the edge) dominates the frame
			if along < 1.8 and atan2(maxf(0.0, lateral - 0.3), along) < 0.55:
				return true
	for o: Dictionary in env_asset.get("obstacles", []):
		if not str(o["id"]).begins_with("wall_"):
			continue
		var c2: Vector3 = v3(o["center"])
		var sz: Vector3 = v3(o["size"])
		var box: AABB = AABB(c2 - sz * 0.5, sz)
		if box.has_point(look):
			continue
		if box.intersects_segment(pos, look):
			return true
	return false


## RC22: anything close to the lens that shows up anywhere in the picture (corners included):
## other actors within 2.6 m, furniture boxes and loose props within 1.4 m (or 60% of the subject distance).
func _foreground_blocked(pos: Vector3, look: Vector3, fov: float, target: String, t: float, keep: Array) -> bool:
	var dl: float = pos.distance_to(look)
	var rgt: Vector3 = (look - pos).cross(Vector3.UP)
	rgt = rgt.normalized() if rgt.length() > 0.001 else Vector3.RIGHT
	# RC22: never frame the back of the subject's head when closer than 3.5 m
	if chars.has(target) and dl < 3.5:
		var ti: Dictionary = _target_info(target, t)
		var tc: Vector3 = pos - (ti["pos"] as Vector3)
		tc.y = 0.0
		if tc.length() > 0.05 and SetBuilder.facing_dir(float(ti["facing"])).dot(tc.normalized()) < -0.15:
			return true
	# RC23: the lens is never inside or touching anyone (hats and hair stick out of the body box)
	for ic: String in chars.keys():
		if not (chars[ic] as Node3D).visible:
			continue
		var ip: Vector3 = _pos_of(ic, t, 0)
		var ih: float = float((chars[ic] as Node3D).get("height_m"))
		if Vector2(pos.x - ip.x, pos.z - ip.z).length() < 0.6 and pos.y < ip.y + ih * 1.25:
			return true
	# RC23: even an intended over-shoulder partner must stay >= 1.0 m from the lens (no hat brim across the frame)
	for kc: String in chars.keys():
		if kc == target or not keep.has(kc) or not (chars[kc] as Node3D).visible:
			continue
		var kp: Vector3 = _pos_of(kc, t, 0)
		var kh: float = float((chars[kc] as Node3D).get("height_m"))
		for ky: float in [kh * 0.75, kh * 0.95, kh * 1.05, kh * 1.12]:
			for kx: float in [-0.3, 0.0, 0.3]:
				var kq: Vector3 = projectv(pos, look, fov, 0.0, kp + rgt * kx + Vector3(0, ky, 0))
				if kq.z > 0.02 and kq.z < 1.0 and absf(kq.x) < 1.1 and absf(kq.y) < 1.1:
					return true
	for cid: String in chars.keys():
		if cid == target or keep.has(cid):
			continue
		var c: Node3D = chars[cid]
		if not c.visible:
			continue
		var bp: Vector3 = _pos_of(cid, t, 0)
		var hh: float = float(c.get("height_m"))
		# RC22: a person sliced by the frame edge (body centre just outside, part of the body inside)
		# body or head straddles the left/right frame edge (blocky shoulders ~0.45 m, head ~0.3 m half width)
		for hk: Array in [[0.6, 0.6], [0.88, 0.45]]:
			var cq: Vector3 = projectv(pos, look, fov, 0.0, bp + Vector3(0, hh * float(hk[0]), 0))
			if cq.z > 0.05 and cq.z < dl + 1.5 and absf(cq.y) < 1.05:
				var hw: float = float(hk[1]) / (cq.z * tan(deg_to_rad(fov) * 0.5) * aspect)
				if absf(cq.x) + hw > 1.0 and absf(cq.x) - hw < 1.0 and absf(cq.x) > 0.35:
					return true
		for y: float in [0.15, hh * 0.5, hh * 0.72, hh * 0.9]:
			for dx: float in [-0.45, -0.25, 0.0, 0.25, 0.45]:
				var q: Vector3 = projectv(pos, look, fov, 0.0, bp + rgt * dx + Vector3(0, y, 0))
				if q.z > 0.05 and q.z < minf(2.6, dl - 0.4) and absf(q.x) < 1.02 and absf(q.y) < 1.02:
					return true
	var lim: float = minf(1.4, dl * 0.6)
	for o: Dictionary in env_asset.get("obstacles", []):
		if str(o["id"]).begins_with("wall_"):
			continue
		var c2: Vector3 = v3(o["center"])
		var sz: Vector3 = v3(o["size"])
		# RC22: end posts of nets/fences and other thin tall things must not split the picture
		if sz.y > 1.4 and (minf(sz.x, sz.z) < 0.35):
			var ends: Array[Vector3] = []
			if sz.x >= sz.z:
				ends = [c2 + Vector3(-sz.x * 0.5, 0, 0), c2 + Vector3(sz.x * 0.5, 0, 0)]
			else:
				ends = [c2 + Vector3(0, 0, -sz.z * 0.5), c2 + Vector3(0, 0, sz.z * 0.5)]
			if maxf(sz.x, sz.z) < 0.6:
				ends = [c2]
			for e0: Vector3 in ends:
				for py: float in [0.3, sz.y * 0.5, sz.y * 0.9]:
					var pq: Vector3 = projectv(pos, look, fov, 0.0, Vector3(e0.x, c2.y - sz.y * 0.5 + py, e0.z))
					# RC26: only posts near the lens split the picture (far city lamp posts are thin lines)
					if pq.z > 0.05 and pq.z < minf(dl + 0.6, 8.0) and absf(pq.x) < 0.8 and absf(pq.y) < 1.0:
						return true
		if sz.y < 0.25:
			continue
		for ix: int in [-1, 1]:
			for iy: int in [-1, 1]:
				for iz: int in [-1, 1]:
					var cp: Vector3 = c2 + Vector3(sz.x * 0.5 * ix, sz.y * 0.5 * iy, sz.z * 0.5 * iz)
					var q2: Vector3 = projectv(pos, look, fov, 0.0, cp)
					if q2.z > 0.02 and q2.z < lim and absf(q2.x) < 1.0 and absf(q2.y) < 1.0:
						return true
	for pid: String in prop_nodes.keys():
		if pid == target or keep.has(pid):
			continue
		var pn: Node3D = prop_nodes[pid]
		if not is_instance_valid(pn) or not pn.visible:
			continue
		var pw: Dictionary = prop_world(pid, t)
		if str(pw.get("mode", "")) in ["hand", "two"]:
			continue
		var asset: Dictionary = pn.get_meta("asset", {})
		var psz: Array = asset.get("size_m", [0.3, 0.3, 0.3])
		if maxf(float(psz[0]), maxf(float(psz[1]), float(psz[2]))) < 0.2:
			continue
		var pp: Vector3 = pw.get("pos", pn.position)
		var q3: Vector3 = projectv(pos, look, fov, 0.0, pp + Vector3(0, float(psz[1]) * 0.5, 0))
		if q3.z > 0.02 and q3.z < lim and absf(q3.x) < 1.05 and absf(q3.y) < 1.05:
			return true
	return false


func _lens_guard(cs: Dictionary, shot: Dictionary, sid0: String, sh0: float, sh1: float, t_now: float = -1.0) -> Dictionary:
	# RC22: one decision per camera segment (authored camera_cut or automatic fast-pace cut)
	var sb: Array = _seg_bounds(t_now if t_now >= 0.0 else sh0, shot, sh0, sh1)
	var s0: float = float(sb[1])
	var s1: float = float(sb[2])
	var sid: String = sid0 if absf(s0 - sh0) < 0.0005 else "%s@%.3f" % [sid0, s0]
	var target: String = str((sb[0] as Dictionary).get("target", ""))
	var keep: Array = [target, str((sb[0] as Dictionary).get("with", ""))]
	var partner: String = str((sb[0] as Dictionary).get("with", ""))
	var os_shot: bool = str((sb[0] as Dictionary).get("preset", "")).contains("shoulder")
	if not os_shot:
		keep = [target]      # RC26.1: only an over-shoulder may show the partner's back; singles never let the partner cover the lens
	for sj: Variant in cs.get("subj", []):
		if os_shot or str(sj) != partner or partner == "" or str((sb[0] as Dictionary).get("preset", "")) in ["cam_two_shot", "cam_three_shot"]:
			keep.append(str(sj))
	if not _lens_cache.has(sid):
		var times: Array[float] = []
		var n_s: int = 7 if s1 - s0 > 2.5 else 4
		for qi: int in range(n_s):
			times.append(lerpf(s0 + 0.04, maxf(s0 + 0.04, s1 - 0.06), float(qi) / float(n_s - 1)))
		var samples: Array = []
		for tt: float in times:
			samples.append(camera_at(tt, shot, sh0, sh1))
		var choice: Dictionary = {"k": 0.0, "y": 0.0, "clear": false}
		var first_bad: bool = false
		for i: int in range(samples.size()):
			if _lens_blocked(samples[i]["pos"], samples[i]["look"], target, times[i], float(samples[i]["fov"]), keep):
				first_bad = true
		if not first_bad:
			choice["clear"] = true
		else:
			# RC26.1: last three = rise over a partner standing in front / push in tighter (was: give up, keep the blocked shot)
			for cand: Array in [[0.0, 0.12, true], [0.0, 0.24, true], [0.0, 0.18, false], [0.0, 0.3, false], [0.0, 0.36, true], [0.35, 0.12, true], [0.35, 0.24, true], [0.7, 0.24, true], [0.7, 0.36, true],
					[1.1, 0.36, true], [1.1, 0.55, true], [0.0, 0.55, true]]:
				var y: float = float(cand[0])
				var k: float = float(cand[1])
				var widen: bool = bool(cand[2])
				if true:
					var ok: bool = true
					for j: int in range(samples.size()):
						var sp: Vector3 = (samples[j]["pos"] as Vector3).lerp(samples[j]["look"], k) + Vector3(0, y, 0)
						var fv: float = _dolly_fov(float(samples[j]["fov"]), (samples[j]["pos"] as Vector3).distance_to(samples[j]["look"]), sp.distance_to(samples[j]["look"])) if widen else float(samples[j]["fov"])
						if sp.distance_to(samples[j]["look"]) < 0.9 or _lens_blocked(sp, samples[j]["look"], target, times[j], fv, keep) or not _headroom_ok(sp, samples[j]["look"], fv, target, times[j], samples[j]):
							ok = false
							break
					if ok:
						choice = {"k": k, "y": y, "clear": true, "widen": widen}
						break
			if not bool(choice["clear"]):
				# orbit search around the look point (absolute position, same look), nearest distance first
				var lk: Vector3 = samples[0]["look"]
				var d0: float = (samples[0]["pos"] as Vector3).distance_to(lk)
				var yaw0: float = atan2((samples[0]["pos"] as Vector3).x - lk.x, (samples[0]["pos"] as Vector3).z - lk.z)
				for pass_i: int in range(2):
					if bool(choice["clear"]):
						break
					var front_min: float = 0.35 if pass_i == 0 else -0.05   # RC26.1: second pass accepts a profile view
					for dist: float in ([clampf(d0, 1.4, 4.0), 2.2, 3.0, 1.6] if pass_i == 0 else [3.0, 4.5, 6.0, 2.2]):
						for hy: float in ([0.35, 0.8] if pass_i == 0 else [0.8, 1.5]):
							for dy: float in [0.0, 30.0, -30.0, 60.0, -60.0, 90.0, -90.0, 120.0, -120.0, 150.0, -150.0, 180.0]:
								var a: float = yaw0 + deg_to_rad(dy)
								var cp: Vector3 = lk + Vector3(sin(a) * dist, hy, cos(a) * dist)
								var ok2: bool = true
								if chars.has(target):
									var tf: Dictionary = _target_info(target, times[0])
									var tcv: Vector3 = cp - (tf["pos"] as Vector3)
									tcv.y = 0.0
									if tcv.length() > 0.05 and SetBuilder.facing_dir(float(tf["facing"])).dot(tcv.normalized()) < front_min:
										continue
								for j2: int in range(samples.size()):
									if _lens_blocked(cp, samples[j2]["look"], target, times[j2], float(samples[j2]["fov"]), keep) or not _headroom_ok(cp, samples[j2]["look"], float(samples[j2]["fov"]), target, times[j2], samples[j2]):
										ok2 = false
										break
								if ok2:
									choice = {"k": 0.0, "y": 0.0, "clear": true, "orbit": [cp.x, cp.y, cp.z]}
									break
							if bool(choice["clear"]):
								break
						if bool(choice["clear"]):
							break
		if OS.has_environment("LENS_DEBUG"):
			print("LENSDBG %s target=%s pos=%s look=%s keep=%s bad=%s choice=%s" % [sid, target, samples[0]["pos"], samples[0]["look"], keep, first_bad, choice])
		_lens_cache[sid] = choice
	var ch: Dictionary = _lens_cache[sid]
	if ch.has("orbit"):
		var out0: Dictionary = cs.duplicate()
		out0["pos"] = Vector3(ch["orbit"][0], ch["orbit"][1], ch["orbit"][2])
		return out0
	if float(ch["k"]) > 0.0 or float(ch["y"]) > 0.0:
		var out: Dictionary = cs.duplicate()
		out["pos"] = (cs["pos"] as Vector3).lerp(cs["look"], float(ch["k"])) + Vector3(0, float(ch["y"]), 0)
		# RC22: widen the lens by the same ratio so the framing (headroom) stays as authored
		if bool(ch.get("widen", true)):
			out["fov"] = _dolly_fov(float(cs["fov"]), (cs["pos"] as Vector3).distance_to(cs["look"]), (out["pos"] as Vector3).distance_to(cs["look"]))
		return out
	return cs


static func _dolly_fov(fov: float, d_before: float, d_after: float) -> float:
	if d_after <= 0.1 or d_after >= d_before:
		return fov
	return minf(68.0, rad_to_deg(2.0 * atan(tan(deg_to_rad(fov) * 0.5) * d_before / d_after)))


## RC22: the target's head top stays inside the frame unless the authored camera already cropped it.
func _headroom_ok(pos: Vector3, look: Vector3, fov: float, target: String, t: float, orig: Dictionary) -> bool:
	if not chars.has(target):
		return true
	var ti: Dictionary = _target_info(target, t)
	var top: Vector3 = (ti["pos"] as Vector3) + Vector3(0, float(ti["h"]) * 1.02, 0)
	var o: Vector3 = projectv(orig["pos"], orig["look"], float(orig["fov"]), 0.0, top)
	if o.y > 0.96:
		return true
	var p: Vector3 = projectv(pos, look, fov, 0.0, top)
	return p.y <= 0.96 and absf(p.x) <= 1.0


func lens_report() -> Dictionary:
	return _lens_cache.duplicate(true)

# ================================================================ RC18X MotionBake
## Stateless per-actor pose: authored pose + contact/use IK + RC17C arm guard. Same for seek and render.
func _raw_actor(c: Node3D, cid: String, t: float) -> Dictionary:
	var st: Dictionary = char_state_blended(cid, t)
	c.position = st["pos"]
	c.rotation.y = SetBuilder.yaw_of_facing(float(st["facing"]))
	var use_now: Dictionary = _active_use(cid, t)
	if not use_now.is_empty() and not bool(st.get("talking", false)):
		st["pose"]["mouth"] = _use_weight(use_now, t) * (0.45 if str(use_now["kind"]) == "drink" else 0.72 * (0.65 + 0.35 * sin(t * 14.0)))
	c.apply_pose(st["pose"])
	var cw: float = 0.0
	var iks: Dictionary = st.get("ik", {})
	for k: String in iks.keys():
		cw = maxf(cw, float((iks[k] as Dictionary).get("w", 0.0)))
	if not iks.is_empty():
		_apply_contact_ik(c, cid, t, iks)
	if not use_now.is_empty():
		cw = maxf(cw, _use_weight(use_now, t))
		_apply_use_ik(c, use_now, t)
	var out: Dictionary = {"st": st, "contact_w": cw, "use": use_now}
	var actor_asset: Dictionary = registry.get_asset(str(cast_map[cid]["character"]))
	if not GlbRuntime.is_glb(actor_asset):
		var goals: Dictionary = {"L": (c.rig["GripL"] as Node3D).global_position, "R": (c.rig["GripR"] as Node3D).global_position}
		var nearby: Array = _near_contact_boxes(c)
		out["goals"] = goals
		out["nearby"] = nearby
		out["guard"] = CollisionCore.guard_arms(c.rig, nearby)
		# side-specific contact weight: which hand carries a contact this frame
		var side_w: Dictionary = {"L": 0.0, "R": 0.0}
		for k2: String in iks.keys():
			side_w["L" if k2 == "l" else "R"] = maxf(float(side_w["L" if k2 == "l" else "R"]), float((iks[k2] as Dictionary).get("w", 0.0)))
		if not use_now.is_empty():
			var us: String = "L" if str(use_now["hand"]) == "left" else "R"
			side_w[us] = maxf(float(side_w[us]), _use_weight(use_now, t))
		out["side_w"] = side_w
	return out


## Bake one shot for one actor at MotionBake.FPS. Deterministic; cached per (shot, actor instance).
func _ensure_bake(si: int, cid: String) -> void:
	var key: String = "%d|%s" % [si, cid]
	var c: Node3D = chars.get(cid, null)
	if c == null:
		return
	var sig: int = _bake_sig(c)
	if _bake.has(key) and int(_bake[key].get("sig", 0)) == sig:
		return
	var actor_asset: Dictionary = registry.get_asset(str(cast_map[cid]["character"]))
	if GlbRuntime.is_glb(actor_asset) or not c.rig.has("UpperArmL"):
		_bake[key] = {"sig": sig, "skip": true}
		return
	var so: Dictionary = tl["shots"][si]
	var f0: int = ceili(float(so["start"]) * MotionBake.FPS - 0.0001)
	var f1: int = ceili(float(so["end"]) * MotionBake.FPS - 0.0001)
	if f1 <= f0:
		f1 = f0 + 1
	var track: Array = []
	var pins: PackedFloat32Array = PackedFloat32Array()
	var fixed: PackedByteArray = PackedByteArray()
	var goals: Array = []
	var sidew: Array = []
	var solved: int = 0
	var unresolved_raw: int = 0
	var t_ms: int = Time.get_ticks_msec()
	var prev_sol: Dictionary = {}
	for fi: int in range(f0, f1):
		var tt: float = float(fi) / float(MotionBake.FPS)
		var raw: Dictionary = _raw_actor(c, cid, tt)
		var obst: Array = CollisionCore.body_boxes(c.rig)
		obst.append_array(raw["nearby"])
		var sw: Dictionary = raw["side_w"]
		var solved_now: Dictionary = {}
		for side: String in ["L", "R"]:
			if MotionBake.arm_pen(c.rig, side, obst) > 0.000001:
				unresolved_raw += 1
				MotionBake.solve_arm(c.rig, side, obst, raw["goals"][side], float(sw[side]), prev_sol.get(side, []))
				solved += 1
				solved_now[side] = true
		prev_sol.clear()
		for side_p: String in ["L", "R"]:
			if solved_now.has(side_p):
				var ur: Vector3 = (c.rig["UpperArm" + side_p] as Node3D).rotation
				prev_sol[side_p] = [ur.x, ur.y, ur.z, (c.rig["Forearm" + side_p] as Node3D).rotation.x]
		var row: Array = []
		for j: String in MotionBake.JOINTS:
			row.append((c.rig[j] as Node3D).quaternion.normalized())
		track.append(row)
		pins.append(float(raw["contact_w"]))
		fixed.append(0)
		goals.append(raw["goals"])
		sidew.append(sw)
	var rt: Dictionary = MotionBake.retime(track, pins, fixed)
	# Up to 3 rounds: re-check every frame of the re-timed track, re-solve penetrating frames warm-started
	# from their neighbour, pin them, re-time again. Remaining penetration is reported, not hidden.
	var after_pen: int = 0
	var pins2: PackedFloat32Array = pins.duplicate()
	for _round: int in range(3):
		after_pen = 0
		var changed_any: int = 0
		var prev2: Dictionary = {}
		for k: int in range(track.size()):
			var tt2: float = float(f0 + k) / float(MotionBake.FPS)
			_raw_actor(c, cid, tt2)
			for ji: int in range(MotionBake.JOINTS.size()):
				(c.rig[MotionBake.JOINTS[ji]] as Node3D).quaternion = track[k][ji]
			var obst2: Array = CollisionCore.body_boxes(c.rig)
			obst2.append_array(_near_contact_boxes(c))
			var now2: Dictionary = {}
			for side2: String in ["L", "R"]:
				if MotionBake.arm_pen(c.rig, side2, obst2) > 0.000001:
					MotionBake.solve_arm(c.rig, side2, obst2, goals[k][side2], float(sidew[k][side2]), prev2.get(side2, []))
					now2[side2] = true
					if MotionBake.arm_pen(c.rig, side2, obst2) > 0.000001:
						after_pen += 1
			prev2.clear()
			for side3: String in ["L", "R"]:
				var ur2: Vector3 = (c.rig["UpperArm" + side3] as Node3D).rotation
				prev2[side3] = [ur2.x, ur2.y, ur2.z, (c.rig["Forearm" + side3] as Node3D).rotation.x]
			if not now2.is_empty():
				changed_any += 1
				var row2: Array = []
				for j2: String in MotionBake.JOINTS:
					row2.append((c.rig[j2] as Node3D).quaternion.normalized())
				track[k] = row2
				pins2[k] = maxf(pins2[k], 0.75)
		if changed_any == 0 or _round == 2:
			break
		var fixed2: PackedByteArray = PackedByteArray()
		fixed2.resize(track.size())
		var rt2: Dictionary = MotionBake.retime(track, pins2, fixed2)
		rt["windows"] = int(rt["windows"]) + int(rt2["windows"])
		rt["pinned_windows"] = int(rt["pinned_windows"]) + int(rt2["pinned_windows"])
	# Final collision-aware re-timing of remaining speed spikes (cached torso + obstacles per frame).
	var chest_xf: Array = []
	var obst_k: Array = []
	for k4: int in range(track.size()):
		_raw_actor(c, cid, float(f0 + k4) / float(MotionBake.FPS))
		chest_xf.append((c.rig["Chest"] as Node3D).global_transform)
		var ob4: Array = CollisionCore.body_boxes(c.rig)
		ob4.append_array(_near_contact_boxes(c))
		obst_k.append(ob4)
	var pen_fn: Callable = func(k5: int, row5: Array) -> float:
		(c.rig["Chest"] as Node3D).global_transform = chest_xf[k5]
		for j5: int in range(MotionBake.JOINTS.size()):
			(c.rig[MotionBake.JOINTS[j5]] as Node3D).quaternion = row5[j5]
		return maxf(MotionBake.arm_pen(c.rig, "L", obst_k[k5]), MotionBake.arm_pen(c.rig, "R", obst_k[k5]))
	var project_fn: Callable = func(k7: int, row7: Array) -> Array:
		(c.rig["Chest"] as Node3D).global_transform = chest_xf[k7]
		for j7: int in range(MotionBake.JOINTS.size()):
			(c.rig[MotionBake.JOINTS[j7]] as Node3D).quaternion = row7[j7]
		for side7: String in ["L", "R"]:
			if MotionBake.arm_pen(c.rig, side7, obst_k[k7]) > 0.000001:
				var ur7: Vector3 = (c.rig["UpperArm" + side7] as Node3D).rotation
				MotionBake.solve_arm(c.rig, side7, obst_k[k7], goals[k7][side7], float(sidew[k7][side7]), [ur7.x, ur7.y, ur7.z, (c.rig["Forearm" + side7] as Node3D).rotation.x])
		var out7: Array = []
		for j8: String in MotionBake.JOINTS:
			out7.append((c.rig[j8] as Node3D).quaternion.normalized())
		return out7
	var sm: Dictionary = MotionBake.smooth_projected(track, pins, pen_fn, project_fn)
	rt["smoothed_frames"] = sm["moved"]
	var rs: Dictionary = MotionBake.retime_safe(track, pins, pen_fn)
	var final_pen: int = 0
	for k6: int in range(track.size()):
		if float(pen_fn.call(k6, track[k6])) > 0.002:
			final_pen += 1
	after_pen = final_pen
	rt["safe_windows"] = rs["windows"]
	rt["compromised_windows"] = rs["compromised"]
	_bake[key] = {"sig": sig, "f0": f0, "track": track, "pins": pins,
		"report": {"frames": track.size(), "raw_penetrating_arm_frames": unresolved_raw, "solved": solved, "retime_windows": rt["windows"],
			"pinned_windows": rt["pinned_windows"], "post_retime_unresolved": after_pen, "safe_windows": rt.get("safe_windows", 0), "smoothed_frames": rt.get("smoothed_frames", 0), "compromised_windows": rt.get("compromised_windows", 0), "ms": Time.get_ticks_msec() - t_ms}}


## Bake validity depends on the rig geometry (body type, height, appearance), not on the node instance:
## scenes rebuild actors when revisited, and re-baking each time made preview and render very slow.
func _bake_sig(c: Node3D) -> int:
	return hash([str(c.get("chr_id")), float(c.get("height_m")), JSON.stringify(c.get("appearance"))])


func _apply_bake(c: Node3D, bk: Dictionary, t: float, raw: Dictionary) -> Dictionary:
	var track: Array = bk["track"]
	var x: float = t * MotionBake.FPS - float(bk["f0"])
	var i0: int = clampi(floori(x + 0.0001), 0, track.size() - 1)
	var i1: int = mini(i0 + 1, track.size() - 1)
	var u: float = clampf(x - float(i0), 0.0, 1.0) if i1 != i0 else 0.0
	if u < 0.002:
		u = 0.0
	for ji: int in range(MotionBake.JOINTS.size()):
		var a: Quaternion = track[i0][ji]
		var b: Quaternion = track[i1][ji]
		(c.rig[MotionBake.JOINTS[ji]] as Node3D).quaternion = a if u == 0.0 else a.slerp(b, u)
	var body: Array = CollisionCore.body_boxes(c.rig)
	var guard: Dictionary = {"baked": true, "unresolved": 0, "world_unresolved": 0, "max_grip_shift_m": 0.0, "limited_joints": 0, "raw_joint_deg_s": 0.0}
	for side: String in ["L", "R"]:
		if body.size() == 2 and CollisionCore.arm_score(c.rig, side, body) > 0.000001:
			guard["unresolved"] = int(guard["unresolved"]) + 1
		if CollisionCore.arm_score(c.rig, side, raw["nearby"]) > 0.000001:
			guard["world_unresolved"] = int(guard["world_unresolved"]) + 1
		if float(raw["side_w"][side]) > 0.5:
			guard["max_grip_shift_m"] = maxf(float(guard["max_grip_shift_m"]), (c.rig["Grip" + side] as Node3D).global_position.distance_to(raw["goals"][side]))
	return guard


func bake_report() -> Dictionary:
	var out: Dictionary = {}
	for k: String in _bake.keys():
		if (_bake[k] as Dictionary).has("report"):
			out[k] = _bake[k]["report"]
	return out

# ================================================================ danh gia toan bo
## Narrow phase for nearby table parts; retain broad navigation separately.
func _near_contact_boxes(c: Node3D) -> Array:
	var boxes: Array = []
	if set_b == null:
		return boxes
	for nodes: Array in set_b.contact_meshes.values():
		for mesh: MeshInstance3D in nodes:
			if not is_instance_valid(mesh) or not mesh.is_inside_tree():
				continue
			var box: Dictionary = CollisionCore.box_for(mesh)
			var center: Vector3 = box["center"]
			var half: Vector3 = box["half"]
			if center.distance_to(c.global_position + Vector3.UP * float(c.height_m)*0.55) <= 1.25 + half.length():
				boxes.append(box)
	return boxes


func reset_motion_history() -> void:
	_arm_continuity.reset()


func evaluate(t: float, continuous: bool = false) -> Dictionary:
	var shots: Array = tl.get("shots", [])
	if shots.is_empty():
		return {}
	var si: int = shot_at(t)
	var so: Dictionary = shots[si]
	ensure_scene(_scene_idx(str(so["scene_id"])))
	_apply_wardrobe(str(so["shot_id"]))
	_arm_review.clear()
	if bake_enabled:
		for cid0: String in chars.keys():
			_ensure_bake(si, cid0)
	for cid: String in chars.keys():
		var c: Node3D = chars[cid]
		var raw: Dictionary = _raw_actor(c, cid, t)
		var st: Dictionary = raw["st"]
		if raw.has("guard"):
			var guard: Dictionary = raw["guard"]
			var bk: Dictionary = _bake.get("%d|%s" % [si, cid], {})
			if bake_enabled and bk.has("track") and int(bk.get("sig", 0)) == _bake_sig(c):
				guard = _apply_bake(c, bk, t, raw)
			elif continuous:
				guard = _arm_continuity.apply(c,cid,str(so["shot_id"]),t,raw["goals"],guard,raw["nearby"])
			guard["contact_active"] = float(raw["contact_w"]) > 0.0
			_arm_review[cid] = guard
		c.set_expression(str(st["expr"]), float(st["expr_k"]), float(st["eye"]))
		c.set_blink(bool(st["blink"]))
	_animate_props(t)
	for cid: String in _arm_review.keys():
		var active: Dictionary = _active_use(cid,t)
		if not active.is_empty() and _use_weight(active,t) > 0.90 and prop_nodes.has(str(active["pid"])):
			var actor: Node3D = chars[cid]
			var mouth: Vector3 = (actor.rig["Head"] as Node3D).to_global(Vector3(0,0.14,-0.28))
			var held: Node3D = prop_nodes[str(active["pid"])]
			var contact: Vector3 = held.to_global(_use_contact_local(actor,active,t))
			_arm_review[cid]["mouth_error_m"] = mouth.distance_to(contact)
	_evaluated_prop_time = t
	_animate_env_animals(t)
	_animate_traffic(t)
	for pn: Node3D in prop_nodes.values():
		if is_instance_valid(pn) and pn.has_meta("glb_anim"):
			GlbRuntime.seek_anim(pn, t)
	var shot: Dictionary = shot_index.get(so["shot_id"], {})
	var cs: Dictionary = camera_at(t, shot, float(so["start"]), float(so["end"]))
	# RC26: a fixed camera point (aerial, skyline view...) is an authored composition: keep it exactly
	if lens_guard_enabled and not (_cam_seg(t, shot, float(so["start"]))[0] as Dictionary).has("camera_point"):
		cs = _lens_guard(cs, shot, str(so["shot_id"]), float(so["start"]), float(so["end"]), t)
	if cam != null:
		cam.fov = clampf(float(cs["fov"]), 8.0, 120.0)
		cam.position = cs["pos"]
		var fwd: Vector3 = (cs["look"] as Vector3) - (cs["pos"] as Vector3)
		cam.look_at(cs["look"], Vector3.UP if absf(fwd.normalized().y) < 0.995 else Vector3.FORWARD)
		cam.rotate_y(float(cs["yaw_off"]))
		if absf(float(cs.get("roll", 0.0))) > 0.0001:
			cam.rotate_object_local(Vector3(0, 0, 1), float(cs["roll"]))
		_apply_dof(cs.get("dof", {}))
	if life != null:
		life.update(t, cam.global_position if cam != null and cam.is_inside_tree() else cs["pos"])
	if vfx != null and cam != null and cam.is_inside_tree():
		vfx.update(t, cam)
	# chu do hoa, phu de, mo den
	var overlays: Array = []
	for ev: Dictionary in scene_events:
		if str(ev["type"]) == "overlay":
			var d: float = float(ev.get("duration", registry.get_asset(str(ev["overlay"])).get("default_duration", 2.5)))
			if t >= float(ev["time"]) and t < float(ev["time"]) + d:
				overlays.append({"kind": str(registry.get_asset(str(ev["overlay"])).get("kind", "")), "text": str(ev.get("text", "")),
					"subtext": str(ev.get("subtext", "")), "age": t - float(ev["time"]), "duration": d})
	var sub: Dictionary = {}
	for l: Dictionary in tl.get("lines", []):
		if t >= float(l["start"]) and t <= float(l["end"]) + 0.15:
			var who: String = "narrator" if str(l["speaker"]) == "narrator" else str(cast_map.get(l["speaker"], {}).get("display_name", l["speaker"]))
			var wi: int = 0
			for i: int in range(l["words"].size()):
				if t >= float(l["words"][i]["start"]):
					wi = i
			sub = {"text": str(l["text"]), "speaker": who, "word_index": wi, "words": l["words"]}
	var fx: Array = _screen_fx(t, si)
	var screen: Dictionary = fx[0]
	# RC22: on-screen head positions (NDC) so 2D panels can avoid covering faces
	var faces: Array = []
	for fcid: String in chars.keys():
		var fc: Node3D = chars[fcid]
		if not fc.visible or not fc.get("rig") is Dictionary or not (fc.rig as Dictionary).has("Head"):
			continue
		var hp: Vector3 = to_local((fc.rig["Head"] as Node3D).global_position) if fc.is_inside_tree() else _target_info(fcid, t)["center"]
		var q: Vector3 = projectv(cs["pos"], cs["look"], float(cs["fov"]), float(cs.get("roll", 0.0)), hp)
		if q.z > 0.05 and absf(q.x) < 1.2 and absf(q.y) < 1.2:
			faces.append([q.x, q.y, clampf(0.32 / (q.z * tan(deg_to_rad(float(cs["fov"])) * 0.5)), 0.05, 1.2)])
	return {"shot_index": si, "shot_id": str(so["shot_id"]), "scene_id": str(so["scene_id"]), "overlays": overlays, "subtitle": sub, "faces": faces,
		"fade": float(screen["fade"]), "screen": screen, "prev": fx[1], "hud": hud_at(t), "t": t}


## V0.12 hieu ung HUD (2D tren man hinh) dang hien tai t
func hud_at(t: float) -> Array:
	var out: Array = []
	for ev: Dictionary in scene_events:
		if str(ev["type"]) != "vfx":
			continue
		var a: Dictionary = registry.get_asset(str(ev["vfx"]))
		if str(a.get("layer", "")) != "hud":
			continue
		var d: float = float(ev.get("duration", a.get("default_duration", 2.0)))
		var age: float = t - float(ev["time"])
		if age < 0.0 or age >= d:
			continue
		out.append({"kind": str(a.get("kind", "")), "age": age, "duration": d, "text": str(ev.get("text", "")), "lines": ev.get("lines", []),
			"values": ev.get("values", []), "labels": ev.get("labels", []), "value_from": ev.get("value_from", null), "value_to": ev.get("value_to", null),
			"position": str(ev.get("position", "")), "scale": float(ev.get("scale", 1.0)), "anim": str(ev.get("anim", "pop"))})
	return out


func _apply_dof(dof: Dictionary) -> void:
	if cam == null:
		return
	if dof.is_empty():
		if _cam_attr != null:
			_cam_attr.dof_blur_far_enabled = false
			_cam_attr.dof_blur_near_enabled = false
		return
	if _cam_attr == null:
		_cam_attr = CameraAttributesPractical.new()
		cam.attributes = _cam_attr
	var f: float = float(dof["focus"])
	_cam_attr.dof_blur_far_enabled = true
	_cam_attr.dof_blur_far_distance = f + 1.0 + f * 0.25
	_cam_attr.dof_blur_far_transition = 1.5 + f * 0.4
	_cam_attr.dof_blur_near_enabled = f > 1.1
	_cam_attr.dof_blur_near_distance = maxf(0.1, f - 0.7)
	_cam_attr.dof_blur_near_transition = 0.5
	_cam_attr.dof_blur_amount = float(dof.get("amount", 0.08))


## Per-frame data from the evaluated pose; no additional render or seek required.
func collision_frame_warnings(t: float) -> Array[String]:
	var out: Array[String] = []
	var sid: String = str(scenes["scenes"][cur_scene]["scene_id"]) if cur_scene >= 0 else ""
	for failure: Dictionary in _route_failures.values():
		if float(failure["time"]) <= t:
			out.append("%s: %s" % [sid, failure["message"]])
	for actor: String in _arm_review.keys():
		var g: Dictionary = _arm_review[actor]
		if int(g["unresolved"]) > 0:
			out.append("%s: RC17C ARM_OVERLAP_UNRESOLVED %s" % [sid, actor])
		if int(g.get("world_unresolved",0)) > 0:
			out.append("%s: RC18C ARM_TABLE_OVERLAP %s" % [sid,actor])
		if int(g.get("limited_joints",0)) > 0:
			out.append("%s: RC18C ARM_RATE_LIMITED %s" % [sid,actor])
		if float(g.get("mouth_error_m",0.0)) > 0.06:
			out.append("%s: RC18C USE_CONTACT_MISS %s (>6cm)" % [sid,actor])
		if bool(g["contact_active"]) and float(g["max_grip_shift_m"]) > 0.06:
			out.append("%s: RC17C CONTACT_SHIFT %s (>6cm; review contact)" % [sid, actor])
	return out


# ================================================================ V0.9: kiem tra va cham
## Quet ca phim (buoc step giay) -> danh sach loi xuyen vat the:
## nguoi chong len nguoi, nguoi dung trong vat can, xe/con vat chay xuyen vat can / xe khac / nguoi.
func collision_report(step: float = 0.1) -> Array[String]:
	var out: Array[String] = []
	var seen: Dictionary = {}
	var shots: Array = tl.get("shots", [])
	var t: float = 0.0
	var end_t: float = total()
	while t <= end_t:
		evaluate(t)
		var sid: String = str(scenes["scenes"][cur_scene]["scene_id"]) if cur_scene >= 0 else ""
		var st: Dictionary = {}
		for cid: String in chars.keys():
			st[cid] = char_state(cid, t)
		for warning: String in collision_frame_warnings(t):
			_issue(out, seen, warning, t)
		var ids: Array = st.keys()
		for i: int in range(ids.size()):
			var a: Dictionary = st[ids[i]]
			var pa: Vector3 = a["pos"]
			for j: int in range(i + 1, ids.size()):
				var pb: Vector3 = (st[ids[j]] as Dictionary)["pos"]
				if bool(a.get("riding", false)) or bool((st[ids[j]] as Dictionary).get("riding", false)):
					continue
				if Vector2(pa.x - pb.x, pa.z - pb.z).length() < _body_radius(str(ids[i])) + _body_radius(str(ids[j])):
					_issue(out, seen, "%s: nhan vat %s va %s chong len nhau" % [sid, ids[i], ids[j]], t)
			if set_b != null and not bool(a["sitting"]) and not bool(a["lying"]) and not bool(a["seat_anim"]) and not bool(a.get("riding", false)):
				if _blocked_except(pa, _body_radius(str(ids[i])), ""):
					_issue(out, seen, "%s: nhan vat %s dung trong vat can" % [sid, ids[i]], t)
		if life != null:
			var exl: Array = life.extras_at(t)
			for ia: int in range(exl.size()):
				for ib: int in range(ia + 1, exl.size()):
					if str(exl[ia]["kind"]) != str(exl[ib]["kind"]) and Vector2((exl[ia]["pos"] as Vector3).x - (exl[ib]["pos"] as Vector3).x, (exl[ia]["pos"] as Vector3).z - (exl[ib]["pos"] as Vector3).z).length() < 1.5:
						_issue(out, seen, "%s: người nền đi vào làn xe nền" % sid, t)
			for ex: Dictionary in life.extras_at(t):
				var pe: Vector3 = ex["pos"]
				for cid3: String in st.keys():
					if not _riding(cid3, t).is_empty():
						continue
					var pc3: Vector3 = (st[cid3] as Dictionary)["pos"]
					if Vector2(pc3.x - pe.x, pc3.z - pe.z).length() < float(ex["r"]) + 0.3:
						_issue(out, seen, "%s: %s nền đi xuyên qua nhân vật %s" % [sid, "người" if str(ex["kind"]) == "walker" else "xe", cid3], t)
		for pid: String in prop_nodes.keys():
			var n: Node3D = prop_nodes[pid]
			if not n.has_meta("home") or not n.is_inside_tree():
				continue
			var asset: Dictionary = n.get_meta("asset", {})
			if not asset.has("motion") or str(asset.get("id", "")) in ["prp_airplane_01", "prp_helicopter_01", "prp_boat_01", "prp_bird_01", "prp_duck_01"]:
				continue
			if str(_state_at(pid, t)["mode"]) != "fixed" or n.position.distance_to(n.get_meta("home")) < 0.05:
				continue
			var sz: Array = asset.get("size_m", [0.5, 0.5, 0.5])
			var r: float = float(sz[0]) * 0.5
			var half: float = maxf(0.0, float(sz[2]) * 0.5 - r)
			var fwd: Vector3 = Vector3(-sin(n.rotation.y), 0, -cos(n.rotation.y))
			for k: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
				var c: Vector3 = n.position + fwd * half * k
				if set_b != null and _blocked_except(c, r - 0.05, "prop:" + pid):
					_issue(out, seen, "%s: %s chay xuyen vat can" % [sid, pid], t)
				for cid2: String in st.keys():
					if not _riding(cid2, t).is_empty():
						continue
					var pc: Vector3 = (st[cid2] as Dictionary)["pos"]
					if Vector2(pc.x - c.x, pc.z - c.z).length() < r + 0.2:
						_issue(out, seen, "%s: %s dam vao nhan vat %s" % [sid, pid, cid2], t)
		t += step
	return out


## V0.12 kiem tra khung hinh ca phim: dau/chan bi cat, nhan vat ngoai khung, camera trong vat the, nguoi noi ngoai khung.
## Bo qua luc dang chuyen canh va phan dau cua cac chuyen dong co chu y lech khung (pan, tilt, reveal, crane).
func camera_report(step: float = 0.25) -> Array[String]:
	var out: Array[String] = []
	var seen: Dictionary = {}
	for so: Dictionary in tl.get("shots", []):
		var s0: float = float(so["start"])
		var s1: float = float(so["end"])
		var t: float = s0 + 0.05
		while t < s1 - 0.04:
			if not transition_at(t).is_empty():
				t += step
				continue
			evaluate(t)
			var shot: Dictionary = shot_index.get(so["shot_id"], {})
			var seg: Array = _cam_seg(t, shot, s0)
			var c: Dictionary = seg[0]
			var preset: Dictionary = registry.get_asset(str(c.get("preset", "cam_medium")))
			var mv: String = str(c.get("move", preset.get("default_move", "static")))
			var u: float = (t - float(seg[1])) / maxf(0.01, s1 - float(seg[1]))
			if mv in MOVES_LATE and u < 0.62:
				t += step
				continue
			var cs: Dictionary = camera_at(t, shot, s0, s1)
			var f: Dictionary = {"pos": cs["pos"], "look": cs["look"], "fov": cs["fov"], "roll": cs["roll"], "subj": cs["subj"]}
			var size: String = str(preset.get("shot_size", ""))
			if size in SIZES_FIT and not c.has("camera_point") and not c.has("keyframes"):
				var msg: String = _frame_ok(f, size, t)
				if msg != "":
					_issue(out, seen, "%s: %s" % [so["shot_id"], msg], t)
			if _cam_inside(cs["pos"]):
				_issue(out, seen, "%s: camera nằm trong vật thể" % so["shot_id"], t)
			# OTS and POV intentionally allow foreground actors. Do not judge these as obstructions.
			if _director_camera() and size in ["medium", "medium_close", "close", "two_shot", "three_shot", "full", "tracking", "follow"]:
				var bg_boxes: Array[AABB] = _background_boxes(t)
				for subject: Variant in cs.get("subj", []):
					var who: String = str(subject)
					if not chars.has(who):
						continue
					var head: Vector3 = _target_info(who, t)["center"]
					if FilmDirector.background_blocked(cs["pos"], head, bg_boxes):
						_issue(out, seen, "%s: background may obscure %s" % [so["shot_id"], who], t)
					if _blocked_view(cs["pos"], head, who, t):
						_issue(out, seen, "%s: possible foreground obstruction of %s" % [so["shot_id"], who], t)
			if not size in ["pov", "insert", "object", "establishing", "extreme_wide", "birds_eye"] and str(c.get("preset", "")) != "cam_reaction":
				for l: Dictionary in scene_lines:
					var spk: String = str(l["speaker"])
					if t < float(l["start"]) or t > float(l["end"]) or not chars.has(spk):
						continue
					var hc: Vector3 = _target_info(spk, t)["center"]
					var p: Vector3 = projectv(cs["pos"], cs["look"], float(cs["fov"]), float(cs["roll"]), hc)
					if p.z < 0.2 or absf(p.x) > 1.0 or absf(p.y) > 1.0:
						_issue(out, seen, "%s: người nói %s nằm ngoài khung (nếu cố ý quay người nghe, dùng cam_reaction)" % [so["shot_id"], spk], t)
			t += step
	return out


func _issue(out: Array[String], seen: Dictionary, msg: String, t: float) -> void:
	if seen.has(msg):
		return
	seen[msg] = true
	out.append("%s (t=%.1f s)" % [msg, t])


func _in_bounds_only(p: Vector3) -> bool:
	# chi cham mep boi canh (khong phai vat can that)
	if set_b == null:
		return false
	for o: Dictionary in set_b.obstacles:
		var c: Vector3 = v3(o["center"])
		var z: Vector3 = v3(o["size"])
		if absf(p.x - c.x) < z.x / 2.0 + 0.12 and absf(p.z - c.z) < z.z / 2.0 + 0.12:
			return false
	return true


func _blocked_except(p: Vector3, r: float, skip: String) -> bool:
	for o: Dictionary in set_b.obstacles:
		if str(o["id"]) == skip:
			continue
		var c: Vector3 = v3(o["center"])
		var z: Vector3 = v3(o["size"])
		if absf(p.x - c.x) < z.x / 2.0 + r and absf(p.z - c.z) < z.z / 2.0 + r:
			return true
	return false



# ================================================================ V0.10: tuong tac do vat + len xe
const PB2: GDScript = preload("res://scripts/set/prop_builder2.gd")
const PB3: GDScript = preload("res://scripts/set/prop_builder3.gd")
const REACH: float = 0.45      # tu luc bat dau voi tay toi luc cham do vat
const INTER: float = 0.9       # tong thoi gian mot lan voi (chuan bi - tiep can - tiep xuc - thu tay ve)
const BOARD: float = 0.8       # thoi gian len / xuong xe
var _tracks: Dictionary = {}   # prop_id -> [[t, trang thai]] trang thai: fixed | hand | two | push | at | in | ground | frozen
var _inters: Array = []        # [{cid, pid, t0, tc, t1, kind: take|give|place, hand}]
var _rides: Dictionary = {}    # cid -> [{pid, on, off}]


func _build_interactions() -> void:
	_tracks.clear()
	_uses.clear()
	_inters.clear()
	_rides.clear()
	var sc: Dictionary = scenes["scenes"][cur_scene]
	for pr: Dictionary in sc.get("props", []):
		var st0: Dictionary = {"mode": "fixed"}
		if pr.has("held_by"):
			st0 = {"mode": "two" if str(pr.get("hand", "right")) == "both" else "hand", "who": str(pr["held_by"]), "hand": str(pr.get("hand", "right"))}
		_tracks[str(pr["prop_id"])] = [[-1e9, st0]]
	var in_count: Dictionary = {}
	for ev: Dictionary in scene_events:
		var et: float = float(ev["time"])
		var ty: String = str(ev["type"])
		var who: String = str(ev.get("target", ""))
		var pid: String = str(ev.get("prop_id", ""))
		if ty == "prop_attach" and _tracks.has(pid):
			var tc: float = et + REACH
			var prev: Dictionary = _state_at(pid, tc - 0.001)
			if str(prev.get("mode", "")) == "flight":
				push_warning("RC10: catching a ball in flight is not yet supported: " + pid)
				continue
			var hand: String = str(ev.get("hand", "right"))
			var tags: Array = (prop_nodes[pid] as Node3D).get_meta("asset", {}).get("tags", [])
			var mode: String = "push" if tags.has("pushable") and hand == "both" else ("two" if hand == "both" else "hand")
			if str(prev["mode"]) in ["hand", "two"] and str(prev.get("who", "")) != who:
				_inters.append({"cid": str(prev["who"]), "pid": pid, "t0": et, "tc": tc, "t1": et + INTER, "kind": "give", "hand": str(prev.get("hand", "right")), "other": who})
				_inters.append({"cid": who, "pid": pid, "t0": et, "tc": tc, "t1": et + INTER, "kind": "take", "hand": hand, "other": str(prev["who"])})
			elif mode != "push":
				_inters.append({"cid": who, "pid": pid, "t0": et, "tc": tc, "t1": et + INTER, "kind": "take", "hand": hand})
			if str(prev["mode"]) == "in":
				in_count[str(prev["in"])] = maxi(0, int(in_count.get(str(prev["in"]), 1)) - 1)
			(_tracks[pid] as Array).append([tc if mode != "push" else et, {"mode": mode, "who": who, "hand": hand}])
		elif ty == "prop_throw" and _tracks.has(pid):
			var release: float = et + REACH
			var prior: Dictionary = _state_at(pid, release - 0.001)
			var dest_id: String = str(ev.get("to", ""))
			var ball_asset: Dictionary = (prop_nodes[pid] as Node3D).get_meta("asset", {})
			if str(ball_asset.get("id", "")) != "prp_basketball_01" or str(prior.get("mode", "")) != "hand" or str(prior.get("who", "")) != who or str(prior.get("hand", "")) != "right" or not spots.has(dest_id):
				push_warning("RC10: prop_throw requires basketball held in thrower's right hand and valid destination: " + pid)
				continue
			var duration: float = clampf(float(ev.get("duration", 0.8)), 0.4, 1.5)
			var landing: Vector3 = v3(spots[dest_id]["position"])
			_inters.append({"cid": who, "pid": pid, "t0": et, "tc": release, "t1": et + INTER, "kind": "throw", "hand": "right", "landing": landing})
			(_tracks[pid] as Array).append([release, {"mode": "flight", "who": who, "hand": "right", "t": release, "duration": duration, "landing": landing}])
			(_tracks[pid] as Array).append([release + duration, {"mode": "at", "pos": landing, "yaw": 0.0}])
		elif ty == "prop_detach" and _tracks.has(pid):
			var tc2: float = et + REACH
			var prev2: Dictionary = _state_at(pid, tc2 - 0.001)
			var to: String = str(ev.get("to", ""))
			var dest: Dictionary = {}
			if to == pid:
				push_warning("RC10: prop cannot contain itself: " + pid)
				continue
			if str(prev2.get("who", "")) != who or not (str(prev2.get("mode", "")) in ["hand", "two", "push"]):
				push_warning("RC10: detach ignored because actor is not holding prop: " + pid)
				continue
			# Prevent cyclic nesting of containers.
			var ancestor: String = to
			var visited: Dictionary = {}
			while _tracks.has(ancestor) and not visited.has(ancestor):
				visited[ancestor] = true
				var ancestor_state: Dictionary = _state_at(ancestor, tc2 - 0.001)
				ancestor = str(ancestor_state.get("in", ""))
			if visited.has(pid) or (ancestor != "" and visited.has(ancestor)):
				push_warning("RC10: cyclic container reference ignored: " + pid)
				continue
			var slot_pos: Variant = _slot_pos(to)
			if str(prev2["mode"]) == "push":
				dest = {"mode": "frozen", "t": et}
				tc2 = et
			elif slot_pos != null:
				dest = {"mode": "at", "pos": slot_pos, "yaw": 0.0}
			elif to != "" and prop_nodes.has(to):
				var k: int = int(in_count.get(to, 0))
				in_count[to] = k + 1
				dest = {"mode": "in", "in": to, "k": k}
			else:
				dest = {"mode": "ground", "who": who, "t": tc2}
			if str(prev2["mode"]) != "push":
				_inters.append({"cid": who, "pid": pid, "t0": et, "tc": tc2, "t1": et + INTER, "kind": "place", "hand": str(prev2.get("hand", "right"))})
			(_tracks[pid] as Array).append([tc2, dest])
		elif ty == "sit" and ev.has("prop_id") and prop_nodes.has(pid):
			if not _rides.has(who):
				_rides[who] = []
			(_rides[who] as Array).append({"pid": pid, "on": et, "off": 1e9})
		elif ty in ["stand", "move"] and _rides.has(who):
			var lst: Array = _rides[who]
			if not lst.is_empty() and float(lst[lst.size() - 1]["off"]) > 1e8 and float(lst[lst.size() - 1]["on"]) < et:
				lst[lst.size() - 1]["off"] = et

	# RC17: resolve use only after ownership tracks are complete. Invalid intervals are skipped.
	for use_ev: Dictionary in scene_events:
		if str(use_ev["type"]) != "prop_use":
			continue
		var use_pid: String = str(use_ev["prop_id"])
		var use_actor: String = str(use_ev["target"])
		var use_start: float = float(use_ev["time"])
		var use_end: float = use_start + float(use_ev["duration"])
		var use_kind: String = str(use_ev["use_kind"])
		if not _tracks.has(use_pid) or not chars.has(use_actor):
			continue
		var use_asset: Dictionary = (prop_nodes[use_pid] as Node3D).get_meta("asset", {})
		var use_owner: Dictionary = _state_at(use_pid, use_start)
		var valid: bool = ContactMotion.supports(str(use_asset.get("id", "")), use_kind) and str(use_owner.get("mode", "")) == "hand" and str(use_owner.get("who", "")) == use_actor
		for change: Array in _tracks[use_pid]:
			if float(change[0]) > use_start and float(change[0]) < use_end:
				valid = false
		for other: Dictionary in _uses:
			if str(other["cid"]) == use_actor and use_start < float(other["end"]) and use_end > float(other["start"]):
				valid = false
		for interaction: Dictionary in _inters:
			if str(interaction["cid"]) == use_actor and use_start < float(interaction["t1"]) and use_end > float(interaction["t0"]):
				valid = false
		for motion_ev: Dictionary in scene_events:
			if str(motion_ev.get("target", "")) != use_actor:
				continue
			var mt: float = float(motion_ev["time"])
			var mtype: String = str(motion_ev["type"])
			if mtype == "move" and mt < use_end and float(motion_ev.get("end_time", mt)) > use_start:
				valid = false
			elif mtype in ["sit", "stand"] and mt < use_end and mt + 0.8 > use_start:
				valid = false
		if not valid:
			push_warning("RC17 prop_use ignored (ownership, contact overlap or movement): " + use_pid)
			continue
		_uses.append({"cid": use_actor, "pid": use_pid, "hand": str(use_owner["hand"]), "kind": use_kind, "start": use_start, "end": use_end})


func _active_use(cid: String, t: float) -> Dictionary:
	for use: Dictionary in _uses:
		if str(use["cid"]) == cid and t >= float(use["start"]) and t < float(use["end"]):
			return use
	return {}


func _use_weight(use: Dictionary, t: float) -> float:
	return ContactMotion.weight(t - float(use["start"]), float(use["end"]) - float(use["start"]))


func _held_yaw(c: Node3D, pid: String, hand: String, t: float) -> float:
	var asset: Dictionary = (prop_nodes[pid] as Node3D).get_meta("asset", {})
	var yaw: float = PropInteraction.carry_yaw(asset,c.global_rotation.y,hand)
	if str(asset.get("id","")) not in ["prp_cup_01","prp_banana_01"]:
		return yaw
	for it: Dictionary in _inters:
		if str(it["pid"]) != pid or it.has("other") or str(it["hand"]) != hand:
			continue
		var tc: float = float(it["tc"])
		if str(it["kind"]) == "take" and t >= tc and t <= float(it["t1"]):
			var source: Dictionary = prop_world(pid,tc-0.001,1)
			yaw = lerp_angle(float(source.get("yaw",0.0)),yaw,ContactMotion.smooth((t-tc)/maxf(0.001,float(it["t1"])-tc)))
		elif str(it["kind"]) == "place" and t >= float(it["t0"]) and t <= tc:
			var dest: Dictionary = prop_world(pid,tc+0.001,1)
			yaw = lerp_angle(yaw,float(dest.get("yaw",0.0)),ContactMotion.smooth((t-float(it["t0"]))/maxf(0.001,tc-float(it["t0"]))))
	return yaw


func _held_basis(c: Node3D, pid: String, hand: String, t: float, pitch: float) -> Basis:
	var actor_yaw: float = c.global_rotation.y
	var yaw: float = _held_yaw(c,pid,hand,t)
	return Basis(Vector3.UP, actor_yaw) * Basis(Vector3.RIGHT,pitch) * Basis(Vector3.UP,yaw-actor_yaw)


func _use_contact_local(c: Node3D, use: Dictionary, t: float) -> Vector3:
	var kind: String = str(use["kind"])
	if kind == "drink":
		var delta: float = _held_yaw(c,str(use["pid"]),str(use["hand"]),t)-c.global_rotation.y
		return Vector3(-sin(delta)*0.043,0.11,cos(delta)*0.043)
	return ContactMotion.contact_local(kind)


func _apply_use_ik(c: Node3D, use: Dictionary, t: float) -> void:
	var w: float = _use_weight(use, t)
	if w <= 0.001:
		return
	var head: Node3D = c.rig["Head"]
	# Head pivot follows the actual pose, including seated/shorter characters.
	var mouth: Vector3 = head.to_global(Vector3(0, 0.14, -0.28))
	var asset: Dictionary = (prop_nodes[str(use["pid"])] as Node3D).get_meta("asset", {})
	var hand: String = str(use["hand"])
	var kind: String = str(use["kind"])
	var b: Basis = _held_basis(c,str(use["pid"]),hand,t,ContactMotion.use_pitch(kind,w,t-float(use["start"]),float(use["end"])-float(use["start"])))
	var target: Vector3 = ContactMotion.grip_target(mouth, b, PropInteraction.grip_local(asset, hand), _use_contact_local(c,use,t))
	var side: String = "l" if hand == "left" else "r"
	var use_ik: Dictionary = {}
	use_ik[side] = {"pos": target, "w": w}
	var grip: Node3D = c.rig["GripL" if hand == "left" else "GripR"]
	if PropInteraction.surface_supported(asset, grip, hand):
		_apply_surface_ik(c, hand, target, b, w)
	else:
		c.apply_ik(use_ik)


## Solve the surface target through the existing two-link arm solver without changing the rig.
## Keep the best candidate, then blend once with the original pose to preserve timing.
func _apply_surface_ik(c: Node3D, hand: String, target: Vector3, b: Basis, w: float) -> void:
	if w <= 0.001:
		return
	var suffix: String = "L" if hand == "left" else "R"
	var side: String = suffix.to_lower()
	var upper: Node3D = c.rig["UpperArm" + suffix]
	var fore: Node3D = c.rig["Forearm" + suffix]
	var grip: Node3D = c.rig["Grip" + suffix]
	var upper0: Vector3 = upper.rotation
	var fore0: Vector3 = fore.rotation
	var best_upper: Vector3 = upper0
	var best_fore: Vector3 = fore0
	var best_error: float = INF
	for step: int in range(5):
		var contact: Vector3 = PropInteraction.surface_contact(grip, b, hand)
		var delta: Vector3 = target - contact
		var err: float = delta.length()
		if err < best_error:
			best_error = err
			best_upper = upper.rotation
			best_fore = fore.rotation
		if err < 0.008 or step == 4:
			break
		var one: Dictionary = {}
		one[side] = {"pos": grip.global_position + delta * 0.85, "w": 1.0}
		c.apply_ik(one)
	upper.rotation = Vector3(lerp_angle(upper0.x, best_upper.x, w), lerp_angle(upper0.y, best_upper.y, w), lerp_angle(upper0.z, best_upper.z, w))
	fore.rotation = Vector3(lerp_angle(fore0.x, best_fore.x, w), lerp_angle(fore0.y, best_fore.y, w), lerp_angle(fore0.z, best_fore.z, w))


## Pick/place use the same surface contact when reaching a fixed slot. Hand-off choreography is unchanged.
func _apply_contact_ik(c: Node3D, cid: String, t: float, targets: Dictionary) -> void:
	var ordinary: Dictionary = targets.duplicate(true)
	for it: Dictionary in _inters:
		if str(it["cid"]) != cid or t < float(it["t0"]) or t > float(it["t1"]) or it.has("other") or str(it["kind"]) not in ["take", "place"]:
			continue
		var hand: String = str(it.get("hand", "right"))
		if hand not in ["left", "right"]:
			continue
		var side: String = "l" if hand == "left" else "r"
		var grip: Node3D = c.rig["GripL" if hand == "left" else "GripR"]
		var asset: Dictionary = (prop_nodes[str(it["pid"])] as Node3D).get_meta("asset", {})
		if not ordinary.has(side) or not PropInteraction.surface_supported(asset, grip, hand):
			continue
		var req: Dictionary = ordinary[side]
		var tc: float = float(it["tc"])
		var pw: Dictionary = prop_world(str(it["pid"]), tc + (-0.001 if str(it["kind"]) == "take" else 0.001), 1)
		var b: Basis = Basis(Vector3.UP, float(pw.get("yaw", c.global_rotation.y)))
		_apply_surface_ik(c, hand, req["pos"], b, float(req["w"]))
		ordinary.erase(side)
	if not ordinary.is_empty():
		c.apply_ik(ordinary)


func _slot_pos(id: String) -> Variant:
	if id == "":
		return null
	for s: Dictionary in env_asset.get("prop_slots", []):
		if str(s["id"]) == id:
			return v3(s["position"])
	return null


func _state_at(pid: String, t: float) -> Dictionary:
	var tr: Array = _tracks.get(pid, [[-1e9, {"mode": "fixed"}]])
	var cur: Dictionary = tr[0][1]
	var latest: float = -1e10
	for e: Array in tr:
		if float(e[0]) <= t and float(e[0]) >= latest:
			latest = float(e[0])
			cur = e[1]
	return cur


## Goc + huong cua nhan vat (khong tinh IK) - de dat do vat dang cam / xe day.
func _char_root(cid: String, t: float) -> Dictionary:
	if not chars.has(cid):
		return {"pos": Vector3.ZERO, "facing": 0.0, "s": 1.0}
	var cs: Dictionary = char_state(cid, t, 1)
	return {"pos": cs["pos"], "facing": float(cs["facing"]), "s": float((chars[cid] as Node3D).get("height_m")) / 1.9}


func _riding(cid: String, t: float) -> Dictionary:
	for r: Dictionary in _rides.get(cid, []):
		if t >= float(r["on"]) and t < float(r["off"]) + BOARD:
			return r
	return {}


## RC10: fixed release target used by both the arm IK and ball trajectory.
func _throw_grip(who: String, release: float, _landing: Vector3) -> Vector3:
	var r: Dictionary = _char_root(who, release)
	var base: Vector3 = r["pos"]
	var dir: Vector3 = SetBuilder.facing_dir(float(r["facing"]))
	var right: Vector3 = Vector3(-dir.z, 0, dir.x)
	var s: float = float(r["s"])
	return base + Vector3.UP * 1.15 * s + dir * 0.36 * s + right * 0.38 * s

## Vi tri do vat tai t (toa do the gioi) -> {pos, yaw, mode, dist, moving, who, hand}.
func prop_world(pid: String, t: float, depth: int = 0) -> Dictionary:
	var st: Dictionary = _state_at(pid, t)
	var mode: String = str(st["mode"])
	var n: Node3D = prop_nodes[pid]
	var asset: Dictionary = n.get_meta("asset", {})
	var sz: Array = asset.get("size_m", [0.2, 0.2, 0.2])
	var out: Dictionary = {"mode": mode, "who": str(st.get("who", "")), "hand": str(st.get("hand", "right")), "dist": 0.0, "moving": false}
	match mode:
		"fixed":
			var m: Dictionary = _prop_motion(pid, t)
			out.merge(m, true)
		"at":
			out["pos"] = st["pos"]
			out["yaw"] = float(st.get("yaw", 0.0))
		"hand", "two", "push", "ground":
			var tt: float = float(st.get("t", t)) if mode == "ground" else t
			var r: Dictionary = _char_root(str(st["who"]), tt) if depth < 3 else {"pos": _placement_pos(str(st["who"])), "facing": 0.0, "s": 1.0}
			var dir: Vector3 = SetBuilder.facing_dir(float(r["facing"]))
			var right: Vector3 = Vector3(-dir.z, 0.0, dir.x)
			var s: float = float(r["s"])
			var base: Vector3 = r["pos"]
			base.y = 0.0 if mode in ["push", "ground"] else base.y
			out["yaw"] = SetBuilder.yaw_of_facing(float(r["facing"]))
			match mode:
				"hand":
					var hnd: String = str(st.get("hand", "right"))
					var tags: Array = asset.get("tags", [])
					if tags.has("container") or tags.has("bag"):
						var carry: Vector3 = base + dir * 0.34 * s + Vector3.UP * 0.90 * s + right * (0.45 * s if hnd == "right" else -0.45 * s)
						out["pos"] = carry - Basis(Vector3.UP, float(out["yaw"])) * PropInteraction.grip_local(asset, hnd)
					else:
						out["pos"] = base + dir * 0.25 + Vector3(0, 0.62 * s, 0) + right * (0.26 * s if hnd == "right" else -0.26 * s)
				"two":
					out["pos"] = base + dir * (0.32 * s + float(sz[2]) * 0.5) + Vector3(0, 0.78 * s - float(sz[1]) * 0.5, 0)
				"push":
					out["pos"] = base + dir * float(PB3.ANCHORS.get(str(asset.get("builder", {}).get("model", "")), {}).get("push_dist", 0.9))
					out["moving"] = true
				"ground":
					out["pos"] = base + dir * 0.45
		"flight":
			var landing: Vector3 = st["landing"]
			var release: float = float(st["t"])
			var start: Vector3 = _throw_grip(str(st["who"]), release, landing) - PropInteraction.grip_local(asset, "right")
			out["pos"] = PropInteraction.ball_arc(start, landing, t - release, float(st["duration"]))
			out["yaw"] = 0.0
			out["moving"] = true
		"in":
			var c: Dictionary = prop_world(str(st["in"]), t, depth + 1)
			var cm: String = str((prop_nodes[str(st["in"])] as Node3D).get_meta("asset", {}).get("builder", {}).get("model", ""))
			var an: Dictionary = PB3.ANCHORS.get(cm, {})
			var ls: Vector3 = an.get("load_size", Vector3(0.3, 0, 0.3))
			var k: int = int(st["k"])
			var cols: int = 3
			var local: Vector3 = an.get("load", Vector3.ZERO) + Vector3((float(k % cols) - 1.0) * ls.x / 3.0, float(k / 6) * 0.12, (float((k / cols) % 2) - 0.5) * ls.z * 0.5)
			out["pos"] = (c["pos"] as Vector3) + Basis(Vector3.UP, float(c["yaw"])) * local
			out["yaw"] = float(c["yaw"])
			out["in"] = str(st["in"])
			out["local"] = local - (an.get("load", Vector3.ZERO) as Vector3)
			out["moving"] = bool(c.get("moving", false))
		"frozen":
			var f: Dictionary = prop_world(pid, float(st["t"]) - 0.001, depth + 1) if depth < 4 else {"pos": n.get_meta("home", Vector3.ZERO), "yaw": 0.0}
			out["pos"] = f["pos"]
			out["yaw"] = f["yaw"]
	return out


## Dat node do vat: dang cam 1 tay -> gan vao diem Grip cua tay; con lai -> dat theo prop_world.
func _place_prop_node(pid: String, pw: Dictionary) -> void:
	var n: Node3D = prop_nodes[pid]
	if str(pw["mode"]) == "hand" and chars.has(str(pw["who"])):
		var c: Node3D = chars[str(pw["who"])]
		var grip: Node3D = c.rig["GripL" if str(pw["hand"]) == "left" else "GripR"]
		if n.get_parent() != grip:
			n.get_parent().remove_child(n)
			grip.add_child(n)
		var inv_scale: float = 1.0 / maxf(0.01, float(c.get("height_m")) / 1.9)
		n.scale = Vector3.ONE * inv_scale
		n.position = -PropInteraction.grip_local(n.get_meta("asset", {}), str(pw["hand"])) * inv_scale
		n.rotation = Vector3.ZERO
		var tags: Array = n.get_meta("asset", {}).get("tags", [])
		if PropInteraction.surface_supported(n.get_meta("asset", {}), grip, str(pw["hand"])):
			# RC17B: use a world-scale prop and actual external hand surface, not palm center.
			var mount_basis: Basis = _held_basis(c,pid,str(pw["hand"]),float(pw.get("eval_time",0.0)),float(pw.get("use_pitch",0.0)))
			n.global_transform = PropInteraction.surface_mount(grip, mount_basis, n.get_meta("asset", {}), str(pw["hand"]))
		elif bool(pw.get("use_controlled", false)):
			var use_basis: Basis = Basis(Vector3.UP, c.global_rotation.y) * Basis(Vector3.RIGHT, float(pw.get("use_pitch", 0.0)))
			var use_anchor: Vector3 = PropInteraction.grip_local(n.get_meta("asset", {}), str(pw["hand"]))
			n.global_transform = Transform3D(use_basis, grip.global_position - use_basis * use_anchor)
		elif tags.has("container") or tags.has("bag"):
			# Keep the basket upright while its registered handle stays on the hand.
			var yaw: float = float(pw.get("yaw", 0.0))
			n.global_rotation = Vector3(0, yaw, 0)
			n.global_position = grip.global_position - Basis(Vector3.UP, yaw) * PropInteraction.grip_local(n.get_meta("asset", {}), str(pw["hand"]))
		return
	if str(pw["mode"]) == "in":
		var cont: String = str(pw.get("in", ""))
		if cont != "" and prop_nodes.has(cont):
			var cn: Node3D = prop_nodes[cont]
			var ld: Node3D = cn.get_node_or_null("Load")
			if ld != null:
				if n.get_parent() != ld:
					n.get_parent().remove_child(n)
					ld.add_child(n)
				# Restore original prop scale after leaving a hand.
				n.scale = Vector3.ONE
				n.position = pw.get("local", Vector3.ZERO)
				n.rotation = Vector3.ZERO
				return
	if n.get_parent() != self:
		n.get_parent().remove_child(n)
		add_child(n)
	n.scale = Vector3.ONE
	if pw.has("pos"):
		n.position = pw["pos"]
		n.rotation = Vector3(0, float(pw.get("yaw", 0.0)), 0)


## Tu the + IK cho tuong tac (chi tinh o do sau 0). Tra ve {pos, facing, pose, ik, riding}.
func _interaction_state(cid: String, t: float, pos: Vector3, facing: float, pose: Dictionary, moving: bool) -> Dictionary:
	var c: Node3D = chars.get(cid, null)
	var s: float = (float(c.get("height_m")) / 1.9) if c != null else 1.0
	var ik: Dictionary = {}
	var dir: Vector3 = SetBuilder.facing_dir(facing)
	var right: Vector3 = Vector3(-dir.z, 0.0, dir.x)
	# --- len / xuong xe
	var rd: Dictionary = _riding(cid, t)
	if not rd.is_empty():
		var vid: String = str(rd["pid"])
		var model: String = str((prop_nodes[vid] as Node3D).get_meta("asset", {}).get("builder", {}).get("model", ""))
		var an: Dictionary = PB2.VEH_ANCHORS.get(model, {})
		if not an.is_empty():
			var vw: Dictionary = _prop_motion(vid, t)
			var B: Basis = Basis(Vector3.UP, float(vw["yaw"]))
			var vp: Vector3 = vw["pos"]
			var seat: Vector3 = vp + B * (an["seat"] as Vector3)
			var root_seat: Vector3 = seat - Vector3(0, 0.325 * s, 0)
			var exitp: Vector3 = vp + B * (an["exit"] as Vector3)
			var u: float = 1.0
			if t < float(rd["on"]) + BOARD:
				u = clampf((t - float(rd["on"])) / BOARD, 0.0, 1.0)
			elif t >= float(rd["off"]):
				u = 1.0 - clampf((t - float(rd["off"])) / BOARD, 0.0, 1.0)
			u = u * u * (3.0 - 2.0 * u)
			var vfacing: float = SetBuilder.norm_deg(-rad_to_deg(float(vw["yaw"])))
			var ride_act: String = "act_drive" if str(an["ride"]) == "sit" else "act_ride"
			var rp: Dictionary = Poses.evaluate(ride_act, t)
			if str(an["ride"]) == "straddle" and bool(vw["moving"]) and model == "bicycle":
				var ph: float = float(vw["dist"]) * 2.6
				rp["leg_l_swing"] = 0.95 + 0.35 * sin(ph)
				rp["knee_l"] = 1.3 + 0.35 * cos(ph)
				rp["leg_r_swing"] = 0.95 + 0.35 * sin(ph + PI)
				rp["knee_r"] = 1.3 + 0.35 * cos(ph + PI)
			rp["mouth"] = pose.get("mouth", 0.0)
			rp["neck_yaw"] = pose.get("neck_yaw", 0.0)
			var hands: Array = an["hands"]
			ik = {"l": {"pos": vp + B * (hands[0] as Vector3), "w": u}, "r": {"pos": vp + B * (hands[1] as Vector3), "w": u}}
			var standing_pos: Vector3 = exitp
			return {"pos": standing_pos.lerp(root_seat, u), "facing": vfacing if u > 0.5 else SetBuilder.facing_of_dir(seat - exitp) if (seat - exitp).length() > 0.1 else vfacing,
				"pose": Poses.blend(pose, rp, u), "ik": ik, "riding": u > 0.99}
	# --- dang cam / day do vat (lien tuc)
	for pid: String in _tracks.keys():
		var st: Dictionary = _state_at(pid, t)
		if str(st.get("who", "")) != cid:
			continue
		var asset: Dictionary = (prop_nodes[pid] as Node3D).get_meta("asset", {})
		var sz: Array = asset.get("size_m", [0.2, 0.2, 0.2])
		match str(st["mode"]):
			"two":
				var cpos: Vector3 = Vector3(pos.x, pos.y, pos.z) + dir * (0.32 * s + float(sz[2]) * 0.5) + Vector3(0, 0.78 * s, 0)
				var half: float = float(sz[0]) * 0.5 + 0.02
				ik["r"] = {"pos": cpos + right * half, "w": 1.0}
				ik["l"] = {"pos": cpos - right * half, "w": 1.0}
			"push":
				var model2: String = str(asset.get("builder", {}).get("model", ""))
				var an2: Dictionary = PB3.ANCHORS.get(model2, {})
				var hp: Vector3 = Vector3(pos.x, 0.0, pos.z) + dir * (float(an2.get("push_dist", 0.9)) - 0.5) + Vector3(0, float((an2.get("handle", Vector3(0, 1, 0)) as Vector3).y), 0)
				ik["r"] = {"pos": hp + right * 0.2, "w": 1.0}
				ik["l"] = {"pos": hp - right * 0.2, "w": 1.0}
			"hand":
				var hold_hand: String = str(st.get("hand", "right"))
				var hk: String = "elbow_l" if hold_hand == "left" else "elbow_r"
				pose[hk] = maxf(float(pose.get(hk, 0.0)), 0.55)
				var hold_tags: Array = asset.get("tags", [])
				if hold_tags.has("container") or hold_tags.has("bag"):
					var carry: Vector3 = pos + dir * 0.34 * s + Vector3.UP * 0.90 * s + right * (0.45 * s if hold_hand == "right" else -0.45 * s)
					ik["l" if hold_hand == "left" else "r"] = {"pos": carry, "w": 1.0}
	# --- voi tay: lay / dua / dat
	for it: Dictionary in _inters:
		if str(it["cid"]) != cid or t < float(it["t0"]) or t > float(it["t1"]):
			continue
		var tc: float = float(it["tc"])
		var w: float = PropInteraction.reach_weight(t, float(it["t0"]), tc, float(it["t1"]))
		var target: Vector3
		var hand: String = str(it.get("hand", "right"))
		var contact_asset: Dictionary = (prop_nodes[str(it["pid"])] as Node3D).get_meta("asset", {})
		var anchor: Vector3 = PropInteraction.grip_local(contact_asset, hand)
		if str(it["kind"]) == "throw":
			target = _throw_grip(cid, tc, it["landing"])
		elif str(it["kind"]) in ["give", "take"] and it.has("other"):
			# Both actors target exactly the same point at contact time.
			var me: Dictionary = _char_root(cid, tc)
			var o: Dictionary = _char_root(str(it["other"]), tc)
			var avg_s: float = (float(me["s"]) + float(o["s"])) * 0.5
			target = ((me["pos"] as Vector3) + (o["pos"] as Vector3)) * 0.5 + Vector3.UP * 0.95 * avg_s
		elif str(it["kind"]) == "take":
			var pw0: Dictionary = prop_world(str(it["pid"]), tc - 0.001, 1)
			target = (pw0.get("pos", pos) as Vector3) + Basis(Vector3.UP, float(pw0.get("yaw", 0.0))) * anchor
		else:
			var pw1: Dictionary = prop_world(str(it["pid"]), tc + 0.001, 1)
			target = (pw1.get("pos", pos) as Vector3) + Basis(Vector3.UP, float(pw1.get("yaw", 0.0))) * anchor
		if hand == "both":
			ik["r"] = {"pos": target + right * 0.12, "w": w}
			ik["l"] = {"pos": target - right * 0.12, "w": w}
		else:
			ik["l" if hand == "left" else "r"] = {"pos": target, "w": w}
		# voi thap -> ngoi xom; voi xa -> nghieng nguoi
		var low: float = clampf((1.05 * s - (target.y - pos.y)) / (0.45 * s), 0.0, 1.0) * w
		if low > 0.01 and not moving and float(pose.get("hips_y", 0.0)) > -0.1:
			pose = Poses.blend(pose, Poses.evaluate("act_crouch_pickup", ActionsLib.duration("act_crouch_pickup") * 0.5), low)
		var flat: float = Vector2(target.x - pos.x, target.z - pos.z).length()
		pose["spine_pitch"] = float(pose.get("spine_pitch", 0.0)) + clampf((flat - 0.35) * 0.8, 0.0, 0.35) * w
	return {"pos": pos, "facing": facing, "pose": pose, "ik": ik, "riding": false}


## V0.11: nhan vat nen (nguoi di duong) - khong nam trong cast, khong co thoai.
func make_extra(char_id: String, parent: Node3D) -> Node3D:
	var c: Node3D = Character.new()
	parent.add_child(c)
	var res: Dictionary = registry.resolve_appearance(char_id, {})
	c.setup(registry.get_asset(char_id), res["appearance"], exprs, baker)
	c.set_expression("exp_neutral", 1.0, 0.0)
	return c



# ================================================================ V0.15 dong vat: hanh vi, nhan roi, phan ung
const LEG_H: Dictionary = {"dog": 0.3, "cat": 0.22, "pig": 0.2, "cow": 0.6, "buffalo": 0.6, "horse": 0.85, "sheep": 0.35, "goat": 0.35,
	"rabbit": 0.08, "chicken": 0.22, "duck": 0.1, "bird": 0.07}
const BEH_DUR: Dictionary = {"eat": 3.0, "sleep": 6.0, "sit": 4.0, "look": 2.0, "startle": 0.8, "flap": 1.5, "fly": 4.0, "swim": 4.0, "rest": 4.0}
const GRAZERS: Array[String] = ["cow", "buffalo", "horse", "sheep", "goat", "deer", "rabbit", "pig"]
const FLEE_FLY_S: float = 3.0
var env_animals: Array = []          # [{node, model, home, yaw, seed}] con vat dat san trong boi canh (ani_*)
var _react_cache: Dictionary = {}    # khoa -> [thoi diem, huong chay]
var traffic_lights: Array = []       # V0.15: dau den giao thong (LampR/LampY/LampG) doi mau theo t
const TL_CYCLE: float = 14.0         # xanh 6 s - vang 2 s - do 6 s


static func animal_class(model: String) -> String:
	return str(PB4.CLASS_OF.get(model, "quadruped"))


## Con vat/con trung co bay trong lan prop_move nay khong: con trung luon bay; chim bay khi ev.fly hoac quang duong > 4 m.
func _flies(asset: Dictionary, ev: Dictionary, from: Vector3, dest: Vector3) -> bool:
	var motion: Dictionary = asset.get("motion", {})
	if str(motion.get("kind", "")) != "animal" or float(motion.get("fly_speed_m_s", 0.0)) <= 0.0:
		return str(asset.get("id", "")) in ["prp_bird_01", "prp_duck_01"] and Vector2(dest.x - from.x, dest.z - from.z).length() > 4.0
	var cls: String = str(motion.get("class", ""))
	if cls == "insect":
		return true
	if ev.has("fly"):
		return bool(ev["fly"])
	return cls == "bird" and Vector2(dest.x - from.x, dest.z - from.z).length() > 4.0


## Hanh vi dang dien ra cua con vat (su kien "animal"): {name, age, dur} hoac {}.
func animal_beh(pid: String, t: float) -> Dictionary:
	var out: Dictionary = {}
	for ev: Dictionary in scene_events:
		if str(ev["type"]) != "animal" or str(ev.get("prop_id", "")) != pid:
			continue
		var t0: float = float(ev["time"])
		var b: String = str(ev.get("behavior", "eat"))
		var du: float = float(ev.get("duration", BEH_DUR.get(b, 3.0)))
		if t >= t0 and t < t0 + du:
			out = {"name": b, "age": t - t0, "dur": du}
	return out


func _scene_span_t() -> Vector2:
	var sid: String = str(scenes["scenes"][cur_scene]["scene_id"]) if cur_scene >= 0 else ""
	var a: float = INF
	var b: float = -INF
	for s: Dictionary in tl.get("shots", []):
		if str(s["scene_id"]) == sid:
			a = minf(a, float(s["start"]))
			b = maxf(b, float(s["end"]))
	return Vector2(a, b) if a < INF else Vector2(0, 0)


## Lan dau co nguoi toi gan hon react_m (quet 0.1 s tu dau canh): [thoi diem, huong chay xa nguoi]. Khong co -> [INF, 0].
func _react_time(key: String, react: float, pos_at: Callable) -> Array:
	if _react_cache.has(key):
		return _react_cache[key]
	var res: Array = [INF, Vector3.FORWARD]
	if react > 0.0 and not chars.is_empty():
		var sp: Vector2 = _scene_span_t()
		var tt: float = sp.x
		while tt <= sp.y and res[0] == INF:
			var p: Vector3 = pos_at.call(tt)
			for cid: String in chars.keys():
				var cp: Vector3 = char_state(cid, tt)["pos"]
				var dv: Vector3 = Vector3(p.x - cp.x, 0, p.z - cp.z)
				if dv.length() < react:
					res = [tt, dv.normalized() if dv.length() > 0.01 else Vector3.FORWARD]
					break
			tt += 0.1
	_react_cache[key] = res
	return res


## Dich chuyen khi bo chay/bay di (tinh tu luc phan ung), tra ve [offset, huong, dang bay, dang chay]
static func flee_offset(flee: String, age: float, dir: Vector3, spd: float, fly_h: float) -> Array:
	match flee:
		"fly":
			var u: float = clampf(age / FLEE_FLY_S, 0.0, 1.0)
			var e: float = u * u * (3.0 - 2.0 * u)
			return [dir * 12.0 * e + Vector3(0, maxf(fly_h, 3.0) * sin(minf(u, 1.0) * PI * 0.5) * 1.3, 0), dir, u < 1.0, false]
		"run":
			var dist: float = 5.0
			var du: float = dist / maxf(spd * 2.2, 0.5)
			var u2: float = clampf(age / du, 0.0, 1.0)
			return [dir * dist * u2, dir, false, u2 < 1.0]
		"dart":
			var u3: float = clampf(age / 0.4, 0.0, 1.0)
			return [dir * 1.2 * (1.0 - (1.0 - u3) * (1.0 - u3)), dir, false, u3 < 1.0]
	return [Vector3.ZERO, dir, false, false]


## Nhan roi tu nhien (khong co su kien): ca boi vong, con trung bay luon, chim mo, thu an co. Ham thuan cua t + seed.
static func idle_offset(cls: String, model: String, t: float, seed: float, fly_h: float) -> Vector3:
	match cls:
		"fish":
			var a: float = t * 0.8 + seed
			return Vector3(cos(a) * 0.35, sin(t * 1.7 + seed) * 0.03, sin(a) * 0.35)
		"insect":
			if model == "ladybug":
				return Vector3(sin(t * 0.3 + seed) * 0.05, 0, cos(t * 0.23 + seed) * 0.05)
			var b: float = t * 0.9 + seed
			return Vector3(cos(b) * 0.55, fly_h * 0.6 + sin(t * 2.3 + seed) * 0.18, sin(b * 1.3) * 0.4)
	return Vector3.ZERO


func _animal_extra(pid: String, n: Node3D, asset: Dictionary, t: float, out: Dictionary) -> void:
	var motion: Dictionary = asset.get("motion", {})
	var model: String = str(asset.get("builder", {}).get("model", ""))
	var cls: String = str(motion.get("class", animal_class(model)))
	var seed: float = float(absi(pid.hash()) % 1000) * 0.0137
	var beh: Dictionary = animal_beh(pid, t)
	var fly_h: float = float(motion.get("fly_height_m", 1.0))
	var pos: Vector3 = out["pos"]
	var yaw: float = float(out["yaw"])
	if not bool(out["moving"]) and not bool(out["flying"]):
		var off: Vector3 = idle_offset(cls, model, t, seed, fly_h)
		if cls in ["fish", "insect"] and str(beh.get("name", "")) in ["rest", "eat"]:
			off = Vector3.ZERO
		if off.length() > 0.001:
			var off2: Vector3 = idle_offset(cls, model, t + 0.05, seed, fly_h)
			var dv: Vector3 = off2 - off
			if Vector2(dv.x, dv.z).length() > 0.0005:
				yaw = SetBuilder.yaw_of_facing(SetBuilder.facing_of_dir(Vector3(dv.x, 0, dv.z)))
			pos += off
			out["flying"] = cls == "insect" and model != "ladybug"
		if str(beh.get("name", "")) == "fly" and cls == "bird":
			# bay vong tron tren cho dung, cat/ha canh 0.8 s
			var age: float = float(beh["age"])
			var du: float = float(beh["dur"])
			var k: float = smoothstep(0.0, 0.8, age) * smoothstep(0.0, 0.8, du - age)
			var ang: float = age * 1.4 + seed
			pos += Vector3(cos(ang) * 1.6 * k, fly_h * k, sin(ang) * 1.6 * k)
			yaw = SetBuilder.yaw_of_facing(SetBuilder.facing_of_dir(Vector3(-sin(ang), 0, cos(ang))))
			out["flying"] = k > 0.02
	var react: float = float(motion.get("react_m", 0.0))
	if react > 0.0:
		var rt: Array = _react_time("p|%s|%d" % [pid, cur_scene], react, func(tt: float) -> Vector3: return _prop_motion(pid, tt, false)["pos"])
		if t >= float(rt[0]):
			var base: Vector3 = _prop_motion(pid, float(rt[0]), false)["pos"]
			var fo: Array = flee_offset(str(motion.get("flee", "run")), t - float(rt[0]), rt[1], float(motion.get("speed_m_s", 1.0)), fly_h)
			pos = base + (fo[0] as Vector3)
			yaw = SetBuilder.yaw_of_facing(SetBuilder.facing_of_dir(fo[1]))
			out["flying"] = bool(fo[2]) or (str(motion.get("flee", "")) == "fly" and pos.y > base.y + 0.3)
			out["moving"] = bool(fo[3])
			out["fled"] = true
	# RC21: indoors an animal never leaves the room (a fleeing bird used to fly through the walls)
	if bool(env_asset.get("interior", false)):
		var bmin: Vector3 = v3(env_asset.get("bounds", {}).get("min", [-50, 0, -50]))
		var bmax: Vector3 = v3(env_asset.get("bounds", {}).get("max", [50, 10, 50]))
		pos = Vector3(clampf(pos.x, bmin.x + 0.35, bmax.x - 0.35), clampf(pos.y, bmin.y, bmax.y - 0.45), clampf(pos.z, bmin.z + 0.35, bmax.z - 0.35))
	out["pos"] = pos
	out["yaw"] = yaw
	out["beh"] = beh
	out["seed"] = seed
	out["cls"] = cls


## Tu the con vat theo hanh vi: chan buoc / gap, canh vo, dau cui an / ngang nhin, nam ngu, ngoi, giat minh.
func _pose_animal(n: Node3D, model: String, t: float, info: Dictionary) -> void:
	var cls: String = str(info.get("cls", animal_class(model)))
	var beh: Dictionary = info.get("beh", {})
	var bn: String = str(beh.get("name", ""))
	var age: float = float(beh.get("age", 0.0))
	var seed: float = float(info.get("seed", 0.0))
	var moving: bool = bool(info.get("moving", false))
	var flying: bool = bool(info.get("flying", false))
	var leg_h: float = float(n.get_meta("leg_h", LEG_H.get(model, 0.2)))
	var lower: float = 0.0
	var tilt: float = 0.0
	var head_x: float = 0.0
	var head_y: float = 0.0
	var leg_fold: float = 0.0
	var wing: float = 0.0
	var wing_rest: float = 1.4 if cls == "bird" else 0.0   # chim: canh xep doc than; con trung: canh ngang
	var tail_amp: float = 0.25
	match bn:
		"eat":
			head_x = -0.9 if cls == "quadruped" else (-1.1 * float(fmod(age * 2.5, 1.0) < 0.4))
		"sleep":
			lower = -leg_h * (0.85 if cls == "quadruped" else 0.5)
			leg_fold = 1.45
			head_x = -0.45
			tail_amp = 0.0
		"sit":
			lower = -leg_h * 0.35
			tilt = 0.3
			head_x = 0.15
		"look":
			head_y = sin(age * 2.2) * 0.75
		"startle":
			var u: float = clampf(age / 0.5, 0.0, 1.0)
			if cls in ["quadruped", "bird"]:
				lower = sin(u * PI) * maxf(0.08, leg_h * 0.6)
			head_x = 0.35
			if cls in ["bird", "insect"]:
				wing = 1.0
		"flap":
			wing = 1.0
			lower = absf(sin(age * 7.0)) * 0.04
		"swim":
			lower = -leg_h * 0.9
		"rest":
			wing_rest = (-1.25 + 0.25 * sin(t * 1.5 + seed)) if model == "butterfly" else 0.05
		_:
			if not moving and not flying:
				if cls == "quadruped" and GRAZERS.has(model) and fmod(t + seed * 7.0, 11.0 + fmod(seed * 3.0, 4.0)) < 2.5:
					head_x = -0.85
				elif cls == "quadruped":
					head_y = sin(t * 0.45 + seed) * 0.4
				elif cls == "bird" and fmod(t + seed * 5.0, 2.0 + fmod(seed, 1.0)) < 0.3:
					head_x = -1.0
	if flying:
		wing = 1.0
		leg_fold = 0.9
	var w_freq: float = 14.0 if cls == "bird" else (9.0 if model == "butterfly" else 45.0)
	var w_amp: float = 0.9 if cls == "bird" else 1.0
	if model in ["eagle", "seagull"] and flying and not (bn in ["startle", "flap"]):
		w_amp = 0.35 + 0.25 * float(fmod(t + seed, 3.0) < 1.0)
		w_freq = 5.0
	for ch: Node in n.get_children():
		var nm: String = str(ch.name)
		var c3: Node3D = ch as Node3D
		if nm.begins_with("Leg"):
			var ph: float = 0.0 if nm.ends_with("FL") or nm.ends_with("BR") or nm == "LegL" else PI
			c3.rotation.x = leg_fold if leg_fold > 0.0 else (sin(t * (14.0 if leg_h < 0.12 else 9.0) + ph) * 0.55 if moving else 0.0)
		elif nm.begins_with("Wing"):
			# goc "xuong" cua canh (canh trai: +z = ha xuong; canh phai: -z)
			var down: float = wing_rest
			if wing > 0.0:
				down = (0.25 + sin(t * w_freq + seed) * w_amp) if cls == "bird" else sin(t * w_freq + seed) * w_amp
			c3.rotation.z = down if nm == "WingL" else -down
			c3.scale.x = 0.55 if (cls == "bird" and wing <= 0.0) else 1.0
			if model == "ladybug":
				c3.visible = flying or bn == "startle"
		elif nm == "Tail":
			if cls == "fish":
				c3.rotation.y = sin(t * (18.0 if bn == "startle" else 9.0) + seed) * 0.5
			else:
				c3.rotation.y = sin(t * (10.0 if model in ["dog", "cat"] else 4.0) + seed) * tail_amp
		elif nm == "Head":
			c3.rotation.x = head_x if head_x != 0.0 else (sin(t * 9.0) * 0.06 if moving else sin(t * 1.3 + seed) * 0.08)
			c3.rotation.y = head_y
	n.position.y += lower
	n.rotation.x = tilt


## Con vat dat san trong boi canh (chi tiet ani_*): tim node mau trong cay boi canh.
func _collect_env_animals(root: Node) -> void:
	for ch: Node in root.get_children():
		var nm: String = str(ch.name)
		if nm == "TrafficLight":
			traffic_lights.append(ch)
			continue
		if ch is Node3D and nm.begins_with("Prop_") and PB4.CLASS_OF.has(nm.substr(5)):
			var n3: Node3D = ch
			env_animals.append({"node": n3, "model": nm.substr(5), "home": n3.position, "yaw": n3.rotation.y, "seed": float(env_animals.size()) * 1.37 + 0.5})
		else:
			_collect_env_animals(ch)


## Den giao thong: pha "tl_phase" (giay) lech nhau giua 2 huong -> mot huong xanh thi huong kia do.
static func traffic_state(t: float, phase: float) -> String:
	var u: float = fposmod(t + phase, TL_CYCLE)
	return "G" if u < 6.0 else ("Y" if u < 8.0 else "R")


func _animate_traffic(t: float) -> void:
	for h: Node in traffic_lights:
		if not is_instance_valid(h):
			continue
		var on: String = traffic_state(t, float(h.get_meta("tl_phase", 0.0)))
		for k: String in ["R", "Y", "G"]:
			var lamp: MeshInstance3D = h.get_node_or_null("Lamp" + k)
			if lamp == null:
				continue
			var m: StandardMaterial3D = lamp.material_override
			m.emission_enabled = k == on
			m.emission = m.albedo_color
			m.emission_energy_multiplier = 3.0 if k == on else 0.0


func _animate_env_animals(t: float) -> void:
	for e: Dictionary in env_animals:
		var n: Node3D = e["node"]
		if not is_instance_valid(n):
			continue
		var model: String = e["model"]
		var cls: String = animal_class(model)
		var off: Vector3 = idle_offset(cls, model, t, float(e["seed"]), 1.0)
		n.position = (e["home"] as Vector3) + (n.get_parent() as Node3D).global_transform.basis.inverse() * off if off.length() > 0.0 else e["home"]
		n.rotation = Vector3(0, float(e["yaw"]), 0)
		_pose_animal(n, model, t, {"cls": cls, "seed": float(e["seed"]), "flying": cls == "insect" and model != "ladybug"})
