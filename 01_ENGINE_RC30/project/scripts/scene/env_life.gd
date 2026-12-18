extends Node3D
## V0.11 Environmental Animation + anh sang/thoi tiet. Moi thu la HAM THUAN cua t (va seed) -> tua di tua lai, xem truoc va
## render lai giong het nhau. Tao boi ScenePlayer khi dung canh; update(t, cam_pos) moi khung.
##  - Anh sang: preset lgt_* (mat troi, troi, ambient, suong, den duong) + light_change (chuyen dan) + set theo gio (time_of_day).
##  - Thoi tiet wth_*: mua / tuyet (MultiMesh quanh camera), set chop, suong, may troi, gio.
##  - Song dong: cay lac theo gio, chim bay vong, nguoi di duong (background.pedestrians), xe chay nen (background.traffic).

const Poses: GDScript = preload("res://scripts/engines/poses.gd")
const SetBuilder: GDScript = preload("res://scripts/set/set_builder.gd")
const PB: GDScript = preload("res://scripts/set/prop_builder.gd")
const CinemaLight: GDScript = preload("res://scripts/scene/cinematic_lighting.gd")
const LivingWorld: GDScript = preload("res://scripts/scene/living_world.gd")

const TOD_LIGHT: Dictionary = {"dawn": "lgt_dawn", "morning": "lgt_day_soft", "noon": "lgt_noon_bright", "afternoon": "lgt_day_soft",
	"sunset": "lgt_sunset", "evening": "lgt_evening_warm", "night": "lgt_night_street"}
const MAX_LAMP_LIGHTS: int = 10
const RAIN_MAX: int = 1400
const SNOW_MAX: int = 900

var player: Node3D
var registry: RefCounted
var hooks: Dictionary = {}
var sc: Dictionary = {}
var env_asset: Dictionary = {}
var set_root: Node3D
var seed_v: int = 1
var exterior: bool = true
var base_light: String = "lgt_day_soft"
var light_events: Array = []          # [{t, id, fade}]
var weather: Dictionary = {}
var wind: float = 0.2
var sway: Array = []                  # [[node, rest_rotation, phase]]
var lamps: Array = []                 # [[MeshInstance3D, base_energy]]
var night_fog: float = 0.0           # RC29: 0 ngay .. 1 dem (suong toi mau)
var city_windows: Array = []          # RC26: facade materials (window emission follows night level)
var lamp_lights: Array = []           # OmniLight3D
var rain_mm: MultiMeshInstance3D
var rain_n: int = 0
var rain_seed: PackedFloat32Array = PackedFloat32Array()
var clouds: Array = []                # [[node, x0, z, y, speed]]
var cloud_mats: Array = []            # RC26: tinted with the night level (unshaded clouds were white at night)
var birds: Array = []                 # [[node, center, radii, rate, angle, phase, model]]
var waterbirds: Array = []
var ripples: Array = []
var walkers: Array = []               # [{node, pts, len, offset, speed, phase}]
var cars: Array = []                  # [{node, z, dir, x0, speed}]
var span_x: Vector2 = Vector2(-30, 30)
# V0.12 chuyen canh ngay -> dem / tua nhanh thoi gian: anh sang chuyen tu canh truoc sang canh nay trong [from_t0, from_t0 + from_d]
var from_light: String = ""
var from_t0: float = 0.0
var from_d: float = 0.0
var timelapse: bool = false


func setup(p: Node3D, reg: RefCounted, stage_hooks: Dictionary, scene: Dictionary, env: Dictionary, root: Node3D, events: Array) -> void:
	player = p
	registry = reg
	hooks = stage_hooks
	sc = scene
	env_asset = env
	set_root = root
	exterior = not bool(env.get("interior", false))
	var bg: Dictionary = scene.get("background", {})
	seed_v = int(bg.get("seed", abs(str(scene.get("scene_id", "")).hash()) % 100000))
	base_light = scene_light(registry, scene, env)
	for ev: Dictionary in events:
		if str(ev["type"]) == "light_change":
			light_events.append({"t": float(ev["time"]), "id": str(ev["lighting"]), "fade": float(ev.get("fade", 1.0))})
	weather = registry.get_asset(str(scene.get("weather", "wth_clear")))
	if not exterior:
		weather = {}                       # trong nha: khong mua/tuyet/may
	wind = float(bg.get("wind", weather.get("wind", 0.2)))
	if root != null:
		_scan(root)
	_build_lamp_lights()
	var b: Dictionary = env.get("bounds", {})
	span_x = Vector2(float(b.get("min", [-30, 0, -30])[0]) - 8.0, float(b.get("max", [30, 0, 30])[0]) + 8.0)
	# RC26: long city boulevard -> cars enter/leave far beyond the set (no pop-in near the camera)
	var tspan: float = float(env.get("builder", {}).get("layout", {}).get("street", {}).get("traffic_span", 0.0))
	if tspan > 0.0:
		span_x = Vector2(-tspan, tspan)
	if exterior:
		_build_rain()
		_build_clouds()
		_build_birds(clampi(int(bg.get("birds", 6)), 0, 20))
		_build_traffic(clampi(int(bg.get("traffic", 0)), 0, 8))
		_build_waterlife(clampi(int(bg.get("waterbirds", 0)), 0, 6), bool(bg.get("water_ripples", false)))
	# Explicit extras work inside suitable buildings. No indoor weather.
	_build_walkers(clampi(int(bg.get("pedestrians", 0)), 0, 12))


func _rng(k: int) -> RandomNumberGenerator:
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = seed_v * 7919 + k * 104729
	return r


# ---------------------------------------------------------------- quet boi canh: cay, den
func _scan(n: Node) -> void:
	for ch: Node in n.get_children():
		var nm: String = str(ch.name)
		if ch is Node3D and (nm.begins_with("tree_") or nm.begins_with("bush_") or nm.begins_with("palm") or nm.begins_with("plant_pot_")):
			sway.append([ch, (ch as Node3D).rotation, float(abs(nm.hash()) % 1000) * 0.0063])
		if ch is MeshInstance3D and ch.has_meta("city_windows"):
			var wm: Material = (ch as MeshInstance3D).material_override
			if wm is StandardMaterial3D and not city_windows.has(wm):
				city_windows.append(wm)
			_scan(ch)
			continue
		if ch is MeshInstance3D:
			var m: Material = (ch as MeshInstance3D).material_override
			if m is StandardMaterial3D and (m as StandardMaterial3D).emission_enabled:
				var sm: StandardMaterial3D = m
				var c: Color = sm.albedo_color
				if c.r > 0.85 and c.g > 0.8 and c.b > 0.55 and c.b < 0.95:     # den vang/trang am
					lamps.append([ch, sm.emission_energy_multiplier])
		_scan(ch)


func _build_lamp_lights() -> void:
	# chi gan OmniLight cho toi da MAX_LAMP_LIGHTS den (gioi han bong/den de giu hieu nang)
	var picked: Array = []
	for l: Array in lamps:
		var p: Vector3 = (l[0] as MeshInstance3D).global_position if (l[0] as Node3D).is_inside_tree() else Vector3.ZERO
		var dup: bool = false
		for q: Vector3 in picked:
			if q.distance_to(p) < 2.5:
				dup = true
		if not dup and picked.size() < MAX_LAMP_LIGHTS:
			picked.append(p)
	for p2: Vector3 in picked:
		var o: OmniLight3D = OmniLight3D.new()
		o.light_color = Color("#ffd9a0")
		o.omni_range = 9.0
		o.omni_attenuation = 1.2
		o.light_energy = 0.0
		o.shadow_enabled = false
		o.position = p2 + Vector3(0, -0.25, 0)
		add_child(o)
		lamp_lights.append(o)


# ---------------------------------------------------------------- mua / tuyet
func _build_rain() -> void:
	var kind: String = str(weather.get("particles", "none"))
	if kind != "rain" and kind != "snow" and kind != "leaves":
		return
	var k: float = float(weather.get("intensity", 0.5))
	rain_n = int((RAIN_MAX if kind == "rain" else (SNOW_MAX if kind == "snow" else 700)) * clampf(k, 0.1, 1.0))
	var mesh: Mesh
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if kind == "rain":
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(0.015, 0.55, 0.015)
		mesh = bm
		mat.albedo_color = Color(0.78, 0.85, 0.95, 0.45)
	elif kind == "snow":
		var sp: SphereMesh = SphereMesh.new()
		sp.radius = 0.035
		sp.height = 0.07
		sp.radial_segments = 6
		sp.rings = 3
		mesh = sp
		mat.albedo_color = Color(1, 1, 1, 0.95)
	else:
		var lm: BoxMesh = BoxMesh.new()
		lm.size = Vector3(0.16, 0.012, 0.11)
		mesh = lm
		mat.albedo_color = Color("#d9822b")
	mesh.surface_set_material(0, mat)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = rain_n
	rain_mm = MultiMeshInstance3D.new()
	rain_mm.multimesh = mm
	rain_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain_mm)
	var r: RandomNumberGenerator = _rng(11)
	rain_seed.resize(rain_n * 3)
	for i: int in range(rain_n):
		rain_seed[i * 3] = r.randf()
		rain_seed[i * 3 + 1] = r.randf()
		rain_seed[i * 3 + 2] = r.randf()


func _update_rain(t: float, cam: Vector3) -> void:
	if rain_mm == null:
		return
	var kind: String = str(weather.get("particles", "none"))
	var R: float = 14.0
	var H: float = 12.0
	var fall: float = 9.0 if kind == "rain" else (1.1 if kind == "snow" else 1.6)
	var slant: Vector3 = Vector3(wind * (2.5 if kind == "rain" else 1.2), 0, wind * 0.6)
	var cx: float = snappedf(cam.x, 2.0)
	var cz: float = snappedf(cam.z, 2.0)
	var mm: MultiMesh = rain_mm.multimesh
	var tilt: Basis = Basis(Vector3(0, 0, 1), -atan2(slant.x, fall)) if kind == "rain" else Basis()
	for i: int in range(rain_n):
		var a: float = rain_seed[i * 3]
		var b: float = rain_seed[i * 3 + 1]
		var c: float = rain_seed[i * 3 + 2]
		var y: float = H - fposmod(t * fall * (0.85 + 0.3 * c) + c * H, H)
		var drift: Vector3 = slant * ((H - y) / fall)
		var x: float = cx + (a - 0.5) * 2.0 * R + drift.x
		var z: float = cz + (b - 0.5) * 2.0 * R + drift.z
		if kind != "rain":
			x += sin(t * (0.8 + c) + c * 20.0) * 0.4
			z += cos(t * (0.7 + a) + a * 20.0) * 0.4
		var dc: Vector2 = Vector2(x - cam.x, z - cam.z)
		if dc.length() < 1.6:
			var push: Vector2 = (dc.normalized() if dc.length() > 0.01 else Vector2(1, 0)) * 1.6
			x = cam.x + push.x
			z = cam.z + push.y
		var bas: Basis = tilt if kind == "rain" else Basis(Vector3(0.3, 1, 0.2).normalized(), t * 2.0 + c * 10.0)
		mm.set_instance_transform(i, Transform3D(bas, Vector3(x, y, z)))


# ---------------------------------------------------------------- may, chim
func _build_clouds() -> void:
	var cl: float = float(weather.get("cloud", 0.3))
	var n: int = int(round(6 + cl * 16))
	var dark: float = float(weather.get("darken", 0.0))
	var r: RandomNumberGenerator = _rng(21)
	for i: int in range(n):
		var c: Node3D = Node3D.new()
		var col: String = Color(1, 1, 1).lerp(Color("#7c8696"), dark).to_html(false)
		for k: int in range(4):
			var s: MeshInstance3D = PB.ball(c, r.randf_range(2.2, 3.6), Vector3(k * 2.6 - 3.9, r.randf_range(-0.6, 0.6), r.randf_range(-1.2, 1.2)), "#" + col)
			s.scale = Vector3(1.4, 0.65, 1.0)
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var m: StandardMaterial3D = s.material_override
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			if not cloud_mats.has(m):
				m.set_meta("base", m.albedo_color)
				cloud_mats.append(m)
		add_child(c)
		var ang: float = r.randf() * TAU
		# RC26: tall sets (city skyline) push clouds above the roofs and further out
		var top: float = maxf(0.0, float(env_asset.get("bounds", {}).get("max", [0, 14, 0])[1]) - 14.0)
		var rad: float = r.randf_range(22.0, 70.0) * (1.0 + top / 30.0)
		clouds.append([c, cos(ang) * rad, sin(ang) * rad, r.randf_range(18, 28) + top, r.randf_range(0.4, 1.0)])


func _build_birds(n: int) -> void:
	var r: RandomNumberGenerator = _rng(31)
	var bb: Dictionary = env_asset.get("bounds", {})
	var lo: Vector3 = SceneHelpers.v3(bb.get("min", [-20, 0, -20]))
	var hi: Vector3 = SceneHelpers.v3(bb.get("max", [20, 12, 20]))
	var mid: Vector3 = (lo + hi) * 0.5
	var radii: Vector2 = Vector2(maxf(2.0, (hi.x - lo.x) * 0.28), maxf(2.0, (hi.z - lo.z) * 0.28))
	var group_count: int = ceili(float(n) / 4.0)
	for group: int in range(group_count):
		var angle: float = r.randf() * TAU
		var rate: float = r.randf_range(0.32, 0.46) * (1.0 if group % 2 == 0 else -1.0)
		var altitude: float = r.randf_range(7.0, 10.0)
		for member: int in range(mini(4, n - group * 4)):
			var model: String = "pigeon" if group % 2 == 0 else "sparrow"
			var b: Node3D = PB.build(model)
			b.scale = Vector3.ONE * (1.55 if model == "pigeon" else 1.75)
			add_child(b)
			var center: Vector3 = Vector3(mid.x, altitude + float(member % 2) * 0.35, mid.z)
			birds.append([b, center, radii + Vector2.ONE * float(member) * 0.32, rate, angle + float(member) * 0.14, r.randf() * TAU, model])


## Water effects only on explicitly registered water areas; no arbitrary ground spawn.
func _build_waterlife(count: int, enable_ripples: bool) -> void:
	if count == 0 and not enable_ripples:
		return
	var areas: Array = env_asset.get("builder", {}).get("layout", {}).get("areas", [])
	var remaining: int = count
	var rng: RandomNumberGenerator = _rng(61)
	var ripple_mesh: TorusMesh = TorusMesh.new()
	ripple_mesh.inner_radius = 0.94
	ripple_mesh.outer_radius = 1.0
	var ripple_budget: int = 8
	for area: Dictionary in areas:
		if str(area.get("material", "")) != "water":
			continue
		var c: Array = area.get("center", [0, 0])
		var circle: bool = str(area.get("shape", "rect")) == "circle"
		var sz: Array = area.get("size", [4, 4])
		var rad: float = float(area.get("radius", 3.0))
		var half: Vector2 = Vector2(rad, rad) if circle else Vector2(float(sz[0]), float(sz[1])) * 0.5
		if minf(half.x, half.y) < 1.15:
			continue
		var yaw: float = SetBuilder.yaw_of_facing(float(area.get("rotation_deg", 0.0))) if not circle else 0.0
		var center: Vector3 = Vector3(float(c[0]), 0.17 if circle else 0.016, float(c[1]))
		var water_radii: Vector2 = half * 0.57
		var capacity: int = maxi(1, floori(TAU * minf(water_radii.x, water_radii.y) / 0.85))
		var on_this_area: int = mini(remaining, mini(6, capacity))
		# When explicitly adding swimming ducks, replace the static ducks on this pond only.
		if on_this_area > 0:
			for animal: Dictionary in player.env_animals:
				if str(animal.get("model", "")) != "duck":
					continue
				var stock: Node3D = animal["node"]
				var local: Vector3 = Basis(Vector3.UP, -yaw) * (to_local(stock.global_position) - center)
				var uv: Vector2 = Vector2(local.x / half.x, local.z / half.y)
				if (circle and uv.length() < 1.0) or (not circle and absf(uv.x) < 1.0 and absf(uv.y) < 1.0):
					stock.visible = false
		for i: int in range(on_this_area):
			var duck: Node3D = PB.build("duck")
			add_child(duck)
			waterbirds.append({"node": duck, "center": center, "radii": water_radii, "yaw": yaw, "phase": TAU * float(i) / float(maxi(1, on_this_area)), "rate": 0.22, "seed": rng.randf() * TAU})
		remaining -= on_this_area
		if enable_ripples:
			for j: int in range(mini(4, ripple_budget)):
				var ring: MeshInstance3D = MeshInstance3D.new()
				ring.mesh = ripple_mesh
				ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var material: StandardMaterial3D = StandardMaterial3D.new()
				material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				material.albedo_color = Color(0.65, 0.9, 0.94, 0.22)
				ring.material_override = material
				add_child(ring)
				var ang: float = rng.randf() * TAU
				ring.position = LivingWorld.orbit_point(center + Vector3(0, 0.012, 0), half * rng.randf_range(0.15, 0.4), ang, yaw)
				ripples.append({"node": ring, "material": material, "max_radius": minf(half.x, half.y) * 0.36, "phase": rng.randf()})
				ripple_budget -= 1


func _update_waterlife(t: float) -> void:
	for w: Dictionary in waterbirds:
		var duck: Node3D = w["node"]
		var rate: float = float(w["rate"])
		var angle: float = float(w["phase"]) + t * rate
		var radii: Vector2 = w["radii"]
		var yaw: float = float(w["yaw"])
		duck.position = LivingWorld.orbit_point(w["center"], radii, angle, yaw) + Vector3(0, -0.1 + sin(t * 2.1 + float(w["seed"])) * 0.014, 0)
		var direction: Vector3 = LivingWorld.orbit_direction(radii, angle, rate, yaw)
		duck.rotation = Vector3(0, SetBuilder.yaw_of_facing(SetBuilder.facing_of_dir(direction)), 0)
		player._pose_animal(duck, "duck", t, {"cls": "bird", "seed": w["seed"], "moving": true, "beh": {"name": "swim"}})
		# _pose_animal lowers the body for swimming. Keep its body above the water plane.
		duck.position.y += 0.09
	for wave: Dictionary in ripples:
		var ring: MeshInstance3D = wave["node"]
		var u: float = LivingWorld.ripple_phase(t, float(wave["phase"]))
		var radius: float = lerpf(0.12, float(wave["max_radius"]), u)
		ring.scale = Vector3(radius, 0.04, radius)
		var mat: StandardMaterial3D = wave["material"]
		mat.albedo_color = Color(0.68, 0.9, 0.94, sin(PI * u) * 0.24)


# ---------------------------------------------------------------- nguoi di duong + xe nen
func _build_walkers(n: int) -> void:
	if n <= 0 or player.set_b == null:
		return
	var used: Dictionary = {}
	for p: Dictionary in sc.get("placements", []):
		used[str(p["spot"])] = true
	for sh: Dictionary in sc.get("shots", []):
		for ev: Dictionary in sh.get("events", []):
			for k: String in ["to", "spot"]:
				if ev.has(k):
					used[str(ev[k])] = true
	var pts: Array = []
	var L: Dictionary = env_asset.get("builder", {}).get("layout", {})
	var road_half: float = float(L["street"].get("road_width", 7.0)) / 2.0 + 0.3 if L.has("street") else -1.0
	for s: Dictionary in env_asset.get("spots", []):
		if not used.has(str(s["id"])) and str(s.get("kind", "")) in ["stand", "door", "enter", "exit", "lookout", "counter"]:
			var sp0: Vector3 = SceneHelpers.v3(s["position"])
			if road_half > 0.0 and absf(sp0.z) < road_half:
				continue          # khong cho nguoi nen di xuong long duong
			pts.append(player.free_point(sp0, 0.3))
	if L.has("street"):
		var st: Dictionary = L["street"]
		var zs: float = float(st.get("road_width", 7.0)) / 2.0 + float(st.get("sidewalk_width", 2.5)) / 2.0
		for sd: float in [-1.0, 1.0]:
			for xx: float in [span_x.x + 10.0, span_x.y - 10.0]:
				pts.append(player.free_point(Vector3(xx, 0, sd * zs), 0.3))
	if pts.size() < 2:
		return
	# tranh cho dung / duong di cua nhan vat chinh: them vat can tam thoi quanh ho khi tinh duong
	var tmp: Array = []
	for p2: Dictionary in sc.get("placements", []):
		var sp: Dictionary = player.spots.get(str(p2["spot"]), {})
		if not sp.is_empty():
			var c: Vector3 = SceneHelpers.v3(sp["position"])
			tmp.append({"id": "cast_tmp", "center": [c.x, 0.9, c.z], "size": [1.6, 1.8, 1.6]})
	if road_half > 0.0:
		tmp.append({"id": "road_tmp", "center": [0.0, 0.5, 0.0], "size": [400.0, 1.0, road_half * 2.0]})
	player.set_b.obstacles.append_array(tmp)
	# Free-point search may return the original blocked endpoint; reject it.
	var safe_pts: Array = []
	for pt: Vector3 in pts:
		if not player.set_b._blocked(pt.x, pt.z, 0.3):
			safe_pts.append(pt)
	pts = safe_pts
	var r: RandomNumberGenerator = _rng(41)
	var ids: Array[String] = registry.list_ids("character")
	if pts.size() < 2 or ids.is_empty():
		for obstacle: Dictionary in tmp:
			player.set_b.obstacles.erase(obstacle)
		return
	# pho co long duong: moi nguoi nen chi di tren mot via he (khong bang qua duong)
	var groups: Array = [pts]
	if road_half > 0.0:
		var g0: Array = []
		var g1: Array = []
		for q: Vector3 in pts:
			if q.z < 0.0:
				g0.append(q)
			else:
				g1.append(q)
		groups = []
		for g: Array in [g1, g0]:
			if g.size() >= 2:
				groups.append(g)
		if groups.is_empty():
			for obstacle: Dictionary in tmp:
				player.set_b.obstacles.erase(obstacle)
			return
	for i: int in range(n):
		var full: Array = []
		var length: float = 0.0
		for attempt: int in range(6):
			var gp: Array = groups[(i + attempt) % groups.size()]
			var k: int = 3 if gp.size() >= 3 else 2
			var route: Array = []
			var start: int = r.randi() % gp.size()
			for j: int in range(k):
				route.append(gp[(start + j * (1 + r.randi() % maxi(1, gp.size() - 1))) % gp.size()])
			route.append(route[0])
			full = []
			var bad: bool = false
			for j2: int in range(route.size() - 1):
				if (route[j2] as Vector3).distance_to(route[j2 + 1]) < 0.5:
					continue
				var seg: Array = player.set_b.find_path(route[j2], route[j2 + 1], 0.3, true)
				if seg.size() < 2 or (seg[seg.size() - 1] as Vector3).distance_to(route[j2 + 1]) > 1.0:
					bad = true
					break
				if not full.is_empty():
					seg = seg.slice(1)
				full.append_array(seg)
			length = 0.0
			for j3: int in range(full.size() - 1):
				length += (full[j3] as Vector3).distance_to(full[j3 + 1])
			# A* may snap endpoints; reject any final segment through an obstacle.
			for j4: int in range(full.size() - 1):
				if not player.set_b._clear_line(full[j4], full[j4 + 1], 0.27):
					bad = true
					break
			if not bad and length >= 2.0:
				break
			full = []
		if full.is_empty():
			continue
		var cid: String = ids[(i + 3) % ids.size()]
		var ch: Node3D = player.make_extra(cid, self)
		walkers.append({"node": ch, "pts": full, "len": length, "offset": r.randf() * length, "speed": r.randf_range(0.9, 1.3), "phase": r.randf() * 3.0})
	for o: Dictionary in tmp:
		player.set_b.obstacles.erase(o)


func _build_traffic(n: int) -> void:
	var L: Dictionary = env_asset.get("builder", {}).get("layout", {})
	if n <= 0 or not L.has("street") or player.set_b == null:
		return
	var rw: float = float(L["street"].get("road_width", 7.0))
	if rw < 5.0:
		return
	var lanes: Array = []
	for zl: float in [rw / 4.0, -rw / 4.0]:
		var free: bool = true
		for o: Dictionary in player.set_b.obstacles:
			var c: Vector3 = SceneHelpers.v3(o["center"])
			var s: Vector3 = SceneHelpers.v3(o["size"])
			if absf(c.z - zl) < s.z / 2.0 + 1.1 and c.x + s.x / 2.0 > span_x.x and c.x - s.x / 2.0 < span_x.y and s.y > 0.3:
				free = false
		if free:
			lanes.append(zl)
	if lanes.is_empty():
		return
	var models: Array[String] = ["car_sedan", "taxi", "pickup", "car_sedan"]
	var r: RandomNumberGenerator = _rng(51)
	var length: float = span_x.y - span_x.x
	for lane_index: int in range(lanes.size()):
		var want: int = ceili(float(n - lane_index) / float(lanes.size()))
		var count: int = LivingWorld.lane_count(want, length)
		var zl2: float = float(lanes[lane_index])
		var speed: float = r.randf_range(5.0, 7.5)
		var shift: float = r.randf() * length
		for i: int in range(count):
			var car: Node3D = PB.build(models[r.randi() % models.size()], ["", "#2e86c1", "#27ae60", "#ffffff", ""][r.randi() % 5])
			add_child(car)
			cars.append({"node": car, "z": zl2, "dir": 1.0 if zl2 > 0 else -1.0, "x0": LivingWorld.lane_offset(i, count, length, shift), "speed": speed})


# ---------------------------------------------------------------- anh sang
## Preset anh sang goc cua mot canh: lighting -> theo time_of_day -> mac dinh cua boi canh.
static func scene_light(reg: RefCounted, scene: Dictionary, env: Dictionary) -> String:
	var tod: String = str(scene.get("time_of_day", ""))
	var bl: String = str(scene.get("lighting", ""))
	if bl == "" or reg.get_asset(bl).is_empty():
		bl = str(TOD_LIGHT.get(tod, env.get("defaults", {}).get("lighting", "lgt_day_soft")))
		if bool(env.get("interior", false)) and tod in ["evening", "night"]:
			bl = "lgt_indoor_warm"
	return bl


## V0.12: chuyen canh trn_day_to_night / trn_timelapse bat dau o t0, keo dai d giay.
func set_transition(from_id: String, t0: float, d: float, lapse: bool) -> void:
	if registry.get_asset(from_id).is_empty() or d <= 0.0:
		return
	from_light = from_id
	from_t0 = t0
	from_d = d
	timelapse = lapse


## Thoi gian "song" cua canh: khi tua nhanh, may/chim/nguoi/xe chay nhanh gap ~25 lan giua chung (ham thuan, khong giat o cuoi).
func life_time(t: float) -> float:
	if not timelapse or t <= from_t0:
		return t
	var u: float = clampf((t - from_t0) / from_d, 0.0, 1.0)
	return t + 24.0 * from_d / PI * (1.0 - cos(PI * u))


func _mix(cur: Dictionary, nxt: Dictionary, w: float) -> Dictionary:
	var mix: Dictionary = {}
	for k: String in ["sun_energy", "sun_pitch_deg", "sun_yaw_deg", "ambient_energy", "exposure", "lamps", "fog_density"]:
		mix[k] = lerpf(float(cur.get(k, 0.0)), float(nxt.get(k, 0.0)), w)
	for kc: String in ["sun_color", "ambient_color", "sky_top", "sky_horizon", "fog_color"]:
		mix[kc] = "#" + _mixc(str(cur.get(kc, "")), str(nxt.get(kc, "")), w, "#ffffff").to_html(false)
	CinemaLight.mix_into(mix, cur, nxt, w)
	return mix


func _preset(id: String) -> Dictionary:
	return registry.get_asset(id).get("params", {})


static func _mixc(a: String, b: String, w: float, dflt: String) -> Color:
	return Color(a if a != "" else dflt).lerp(Color(b if b != "" else dflt), w)


## Tham so anh sang dang dung tai t (preset goc -> cac light_change, chuyen dan trong `fade` giay).
func light_at(t: float) -> Dictionary:
	var cur: Dictionary = _preset(base_light).duplicate()
	if from_light != "" and t < from_t0 + from_d:
		var wf: float = clampf((t - from_t0) / maxf(0.01, from_d), 0.0, 1.0)
		cur = _mix(_preset(from_light), cur, wf * wf * (3.0 - 2.0 * wf))
	for le: Dictionary in light_events:
		if t < float(le["t"]):
			break
		var nxt: Dictionary = _preset(str(le["id"]))
		var w: float = clampf((t - float(le["t"])) / maxf(0.01, float(le["fade"])), 0.0, 1.0)
		cur = _mix(cur, nxt, w)
	return cur


## Thoi diem set chop (theo seed): moi 5-11 s mot lan, 2 nhay sang.
func lightning_at(t: float) -> float:
	if not bool(weather.get("lightning", false)):
		return 0.0
	var r: RandomNumberGenerator = _rng(61)
	var tt: float = r.randf_range(1.5, 4.0)
	while tt < t + 1.0:
		var d: float = t - tt
		if d >= 0.0 and d < 0.45:
			return maxf(exp(-d * 18.0), exp(-maxf(0.0, d - 0.18) * 22.0) * 0.8 if d >= 0.18 else 0.0)
		tt += r.randf_range(5.0, 11.0)
	return 0.0


## V0.13: cac thoi diem set chop trong [t0, t1) (cung lich voi lightning_at) -> Audio Director dat tieng sam.
func lightning_times(t0: float, t1: float) -> Array:
	var out: Array = []
	if not bool(weather.get("lightning", false)):
		return out
	var r: RandomNumberGenerator = _rng(61)
	var tt: float = r.randf_range(1.5, 4.0)
	while tt < t1:
		if tt >= t0:
			out.append(tt)
		tt += r.randf_range(5.0, 11.0)
	return out


func _apply_light(t: float) -> void:
	var p: Dictionary = light_at(t)
	var dark: float = float(weather.get("darken", 0.0))
	var flash: float = lightning_at(t)
	var sun: DirectionalLight3D = hooks.get("sun", null)
	var env: Environment = hooks.get("env", null)
	if sun != null:
		sun.light_color = Color(str(p.get("sun_color", "#fff4e0"))).lerp(Color("#dfe8ff"), flash)
		sun.light_energy = float(p.get("sun_energy", 0.95)) * (1.0 - dark * 0.7) + flash * 2.2
		sun.rotation_degrees = Vector3(float(p.get("sun_pitch_deg", -50)), float(p.get("sun_yaw_deg", 150)), 0)
	if env != null:
		env.ambient_light_color = Color(str(p.get("ambient_color", "#b8c8e0"))).lerp(Color("#8c95a3"), dark * 0.6)
		env.ambient_light_energy = float(p.get("ambient_energy", 0.55)) * (1.0 - dark * clampf(CinemaLight.value(p, "rain_ambient"), 0.0, 0.8)) + flash * 0.8
		env.tonemap_exposure = CinemaLight.exposure_at(p, dark)
		var sm: ProceduralSkyMaterial = env.sky.sky_material as ProceduralSkyMaterial if env.sky != null else null
		if sm != null:
			var grey: Color = Color("#5f6672")
			sm.sky_top_color = Color(str(p.get("sky_top", "#6fa8e8"))).lerp(grey, dark).lerp(Color("#e8eeff"), flash * 0.7)
			sm.sky_horizon_color = Color(str(p.get("sky_horizon", "#cfe3f5"))).lerp(Color("#8a919c"), dark).lerp(Color("#ffffff"), flash * 0.7)
			sm.ground_horizon_color = sm.sky_horizon_color
			sm.ground_bottom_color = sm.sky_horizon_color.darkened(0.5)
		var fd: float = maxf(float(p.get("fog_density", 0.0)), float(weather.get("fog_density", 0.0))) * clampf(CinemaLight.value(p, "fog_scale"), 0.0, 1.5)
		night_fog = 0.0 if p.has("fog_color") else clampf((0.5 - float(p.get("sun_energy", 0.95))) / 0.25, 0.0, 1.0)
		env.fog_enabled = fd > 0.0005
		if env.fog_enabled:
			env.fog_density = fd
			env.fog_light_color = Color(str(p.get("fog_color", "#c9d1dc"))).lerp(Color("#8a919c"), dark)
			env.fog_sky_affect = 0.25
			# RC29: suong dem phai toi (truoc day suong trang xoa luc nua dem, mat het khong khi kinh di)
			if night_fog > 0.0:
				env.fog_light_color = env.fog_light_color.lerp(Color(str(p.get("sky_horizon", "#1b2550"))).darkened(0.35), night_fog)
				env.fog_density = fd * (1.0 - 0.3 * night_fog)
	CinemaLight.apply(p, hooks, dark, flash)
	if env != null and env.fog_enabled and night_fog > 0.0:
		env.fog_light_energy *= 1.0 - 0.55 * night_fog
	var lv: float = clampf(float(p.get("lamps", 0.0)) + dark * 0.6, 0.0, 1.0)
	for l: Array in lamps:
		var m: StandardMaterial3D = (l[0] as MeshInstance3D).material_override
		m.emission_energy_multiplier = float(l[1]) * (0.5 + 5.0 * lv)
	for cm: StandardMaterial3D in cloud_mats:
		cm.albedo_color = Color(cm.get_meta("base", cm.albedo_color)).lerp(Color("#2c3450"), clampf(lv, 0.0, 1.0) * 0.85)
	for wm2: StandardMaterial3D in city_windows:
		wm2.emission_energy_multiplier = 0.02 + 1.2 * lv
	for o: OmniLight3D in lamp_lights:
		o.light_energy = 3.0 * lv
		o.visible = lv > 0.05


## Goi khi roi canh: tra anh sang/suong ve mac dinh de man hinh nhan vat khong bi toi.
func restore() -> void:
	CinemaLight.apply({}, hooks, 0.0, 0.0)
	var env: Environment = hooks.get("env", null)
	if env != null:
		env.fog_enabled = false
		env.tonemap_exposure = 1.0
		env.ambient_light_color = Color("#b8c8e0")
		env.ambient_light_energy = 0.55
		var sm: ProceduralSkyMaterial = env.sky.sky_material as ProceduralSkyMaterial if env.sky != null else null
		if sm != null:
			sm.sky_top_color = Color("#6fa8e8")
			sm.sky_horizon_color = Color("#cfe3f5")
			sm.ground_horizon_color = sm.sky_horizon_color
	var sun: DirectionalLight3D = hooks.get("sun", null)
	if sun != null:
		sun.light_color = Color("#fff4e0")
		sun.light_energy = 0.9
		sun.rotation_degrees = Vector3(-45, 160, 0)


# ---------------------------------------------------------------- moi khung
func update(t0: float, cam: Vector3) -> void:
	_apply_light(t0)
	var t: float = life_time(t0)
	var gust: float = wind * (0.6 + 0.4 * sin(t * 0.7))
	for s: Array in sway:
		var n: Node3D = s[0]
		var rest: Vector3 = s[1]
		var ph: float = float(s[2])
		var a: float = (0.012 + 0.05 * gust) * sin(t * (1.1 + wind) + ph)
		n.rotation = rest + Vector3(a * 0.6, 0.0, a)
	_update_rain(t, cam)
	for c: Array in clouds:
		var span: float = 160.0
		var x: float = fposmod(float(c[1]) + 80.0 + t * float(c[4]) * (0.6 + wind * 2.0), span) - 80.0
		(c[0] as Node3D).position = Vector3(x, float(c[3]), float(c[2]))
	for b: Array in birds:
		var nb: Node3D = b[0]
		var rate: float = float(b[3])
		var ang: float = float(b[4]) + t * rate
		var radii: Vector2 = b[2]
		var phase: float = float(b[5])
		nb.position = LivingWorld.orbit_point(b[1], radii, ang) + Vector3(0, sin(t * 0.8 + phase) * 0.22, 0)
		var direction: Vector3 = LivingWorld.orbit_direction(radii, ang, rate)
		nb.rotation = Vector3(0, SetBuilder.yaw_of_facing(SetBuilder.facing_of_dir(direction)), 0)
		player._pose_animal(nb, str(b[6]), t, {"cls": "bird", "seed": phase, "flying": true})
		nb.rotation.z = 0.12 * signf(rate)
	_update_waterlife(t)
	for w: Dictionary in walkers:
		var d: float = fposmod(float(w["offset"]) + t * float(w["speed"]), float(w["len"]))
		var r: Array = player._along(w["pts"], d)
		var ch: Node3D = w["node"]
		ch.position = r[0]
		if (r[1] as Vector3).length() > 0.01:
			ch.rotation.y = SetBuilder.yaw_of_facing(SetBuilder.facing_of_dir(r[1]))
		ch.apply_pose(Poses.evaluate("act_walk", t * float(w["speed"]) / 1.3 + float(w["phase"])))
		# RC26: a background walker never fills the lens (close tight Shorts framings)
		ch.visible = Vector2(ch.position.x - cam.x, ch.position.z - cam.z).length() > 2.8
	for c2: Dictionary in cars:
		var span2: float = span_x.y - span_x.x
		var xx: float = fposmod(float(c2["x0"]) + t * float(c2["speed"]), span2)
		var nc: Node3D = c2["node"]
		nc.position = Vector3((span_x.x + xx) if float(c2["dir"]) > 0 else (span_x.y - xx), 0, float(c2["z"]))
		nc.rotation.y = SetBuilder.yaw_of_facing(90.0 if float(c2["dir"]) > 0 else -90.0)
		for ch2: Node in nc.get_children():
			if str(ch2.name).begins_with("Wheel"):
				(ch2 as Node3D).rotation.x = -(t * float(c2["speed"])) / 0.4


## Vi tri nguoi/xe nen tai t (cho kiem tra va cham).
func extras_at(t0: float) -> Array:
	var t: float = life_time(t0)
	var out: Array = []
	for w: Dictionary in walkers:
		var d: float = fposmod(float(w["offset"]) + t * float(w["speed"]), float(w["len"]))
		out.append({"kind": "walker", "pos": player._along(w["pts"], d)[0], "r": 0.25})
	for c2: Dictionary in cars:
		var span2: float = span_x.y - span_x.x
		var xx: float = fposmod(float(c2["x0"]) + t * float(c2["speed"]), span2)
		out.append({"kind": "car", "pos": Vector3((span_x.x + xx) if float(c2["dir"]) > 0 else (span_x.y - xx), 0, float(c2["z"])), "r": 1.2})
	return out


class SceneHelpers:
	static func v3(a: Variant) -> Vector3:
		if a is Array and (a as Array).size() >= 3:
			return Vector3(float(a[0]), float(a[1]), float(a[2]))
		return Vector3.ZERO
