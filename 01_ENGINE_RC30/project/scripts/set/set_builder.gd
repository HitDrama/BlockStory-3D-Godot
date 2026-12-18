extends RefCounted
## Set Builder V1 (SET_BUILDER_SPEC): dung boi canh tu kit + layout + seed, tat dinh.
## build(env, parent) -> {"spots", "prop_slots", "camera_points", "obstacles", "paths", "bounds", "interior"}
## Quy uoc: nhin -Z khi facing_deg = 0, goc tang theo chieu kim dong ho nhin tu tren (90 = +X).

const CollisionCore: GDScript = preload("res://scripts/engines/collision_core.gd")
const WorldDetail: GDScript = preload("res://scripts/set/world_detail.gd")
const RoomDresser: GDScript = preload("res://scripts/set/room_dresser.gd")
const Kit2: GDScript = preload("res://scripts/set/kit_v2.gd")
const Kit3: GDScript = preload("res://scripts/set/kit_v3.gd")
const Kit4: GDScript = preload("res://scripts/set/kit_v4.gd")
const Kit5: GDScript = preload("res://scripts/set/kit_v5.gd")
const Kit6: GDScript = preload("res://scripts/set/kit_v6.gd")
const Kit7: GDScript = preload("res://scripts/set/kit_v7.gd")   # RC26 city_v1
const Kit8: GDScript = preload("res://scripts/set/kit_v8.gd")   # RC29 oldtown_v1
const PropBuilder: GDScript = preload("res://scripts/set/prop_builder.gd")
const WALL_T: float = 0.15
## Chi tiet khong tinh vat can (phang, treo cao, hoac tren mat nuoc)
const NO_OBSTACLE: Array[String] = ["road_strip", "terminal_canopy", "tunnel_view", "car_cabin", "overpass", "highway", "sign_gantry", "tunnel_lights", "tunnel_arch", "floor_lines", "football_pitch", "concert_stage", "podium_stage", "flower_patch", "tall_grass", "picnic_blanket", "dyke_path", "ship_deck", "island_sea", "sos_rocks", "mist", "moon_ground_craters", "earth_in_sky", "street_lights_string", "metro_fittings", "green_screen", "acoustic_panels", "fuel_canopy", "platform", "platform_canopy", "cave_rocks", "bus_fittings", "balcony_railing", "mountain_peak", "parking_lines", "court_lines", "sea", "rail_track", "road_scroll", "family_photo", "curtains", "ceiling_fan", "wall_ac", "wanted_board", "city_backdrop", "stalactites", "bath_mat", "exercise_mat", "zebra_crossing", "road_cross", "soft_floor", "kids_poster", "wall_mirror", "rug", "lily_pad", "duck", "string_lights", "pendant_lamp", "wall_clock", "bunting", "dock", "bridge", "runway_marks", "red_lanterns", "garden_rows", "crop_rows"]
## Cong trinh lon: spot cua (door) dat truoc cua, kieu "door"
const BUILDINGS: Dictionary = {"town_hall": -1.9, "school_building": -2.4, "library_building": -1.6, "clinic_building": -1.7,
	"radio_station": -1.6, "gym_building": -1.6, "mansion": -4.6, "house_porch": -2.0, "lighthouse": -4.4,
	"hospital_building": -3.4, "terminal_building": -1.6, "barn": -1.5}

var _cur_text: String = ""
var env_interior: bool = false
var wall_open: Dictionary = {}   # RC23: side -> [[a0, a1, y0, y1, kind, walkthrough]]
var dressing_count: int = 0
var _cur_scale: float = 1.0
var cur_item: Dictionary = {}       # RC26: extra item params for kit_v7 (floors, w, d, style...)
var _solid: Dictionary = {}          # RC26: margin -> PackedByteArray rasterised obstacle grid
const GRID: float = 0.25

var _mats: Dictionary = {}
var _meshes: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _root: Node3D
var spots: Array = []
var slots: Array = []
var cams: Array = []
var obstacles: Array = []
var contact_meshes: Dictionary = {} # narrow phase; broad navigation obstacles unchanged
var paths: Array = []
var errors: Array[String] = []
var bounds_min: Vector3
var bounds_max: Vector3


static func facing_dir(deg: float) -> Vector3:
	var r: float = deg_to_rad(deg)
	return Vector3(sin(r), 0.0, -cos(r))


static func yaw_of_facing(deg: float) -> float:
	return -deg_to_rad(deg)


static func norm_deg(d: float) -> float:
	var f: float = fposmod(d, 360.0)
	return f - 360.0 if f > 180.0 + 0.0001 else f


static func facing_of_dir(d: Vector3) -> float:
	return fposmod(rad_to_deg(atan2(d.x, -d.z)), 360.0)


static func expand_name(tpl: String, n: int) -> String:
	var re: RegEx = RegEx.create_from_string("\\{n(?::(\\d+))?\\}")
	var m: RegExMatch = re.search(tpl)
	if m == null:
		return tpl
	var width: int = int(m.get_string(1)) if m.get_string(1) != "" else 0
	var num: String = str(n).pad_zeros(width)
	return tpl.substr(0, m.get_start()) + num + tpl.substr(m.get_end())


# ================================================================ entry
func build(env: Dictionary, parent: Node3D) -> Dictionary:
	spots.clear(); slots.clear(); cams.clear(); obstacles.clear(); paths.clear(); errors.clear()
	_solid.clear()
	wall_open.clear()
	dressing_count = 0
	contact_meshes.clear()
	_meshes.clear()
	_mats.clear()
	var b: Dictionary = env.get("builder", {})
	var layout: Dictionary = b.get("layout", {})
	_rng.seed = int(b.get("seed", 1))
	_root = Node3D.new()
	_root.name = str(env.get("id", "env"))
	if parent != null:
		parent.add_child(_root)
	var kit: String = str(b.get("kit", ""))
	env_interior = str(layout.get("type", "")) == "interior"
	if str(layout.get("type", "")) == "interior":
		_build_interior(layout, kit)
	elif str(layout.get("type", "")) == "exterior":
		_build_exterior(layout, kit)
	else:
		errors.append("Layout type khong hop le: " + str(layout.get("type", "")))
	for sp: Dictionary in layout.get("extra_spots", []):
		var e: Dictionary = sp.duplicate(true)
		if not e.has("capacity"):
			e["capacity"] = 1
		spots.append(e)
	if env_interior:
		# RC23: lived-in rooms (wall decor, curtains, rug, corner props); deterministic per environment id
		dressing_count = RoomDresser.dress(self, layout, str(env.get("id", "env")), kit, wall_open)
	_auto_cameras(layout)
	var drop: Array = layout.get("drop_camera_points", [])
	if not drop.is_empty():
		cams = cams.filter(func(cp: Dictionary) -> bool: return not drop.has(str(cp["id"])))
	for cp: Dictionary in layout.get("extra_camera_points", []):
		cams.append(cp.duplicate(true))
	_fix_cameras()
	for pd: Dictionary in layout.get("paths", []):
		_make_path(pd)
	return {"spots": spots, "prop_slots": slots, "camera_points": cams, "obstacles": obstacles, "paths": paths,
		"bounds": {"min": _v3a(bounds_min), "max": _v3a(bounds_max)}, "interior": str(layout.get("type", "")) == "interior",
		"root": _root, "errors": errors}


# ================================================================ helpers
func _mat(c: String, rough: float = 0.85, alpha: float = 1.0, emit: float = 0.0) -> StandardMaterial3D:
	var k: String = "%s|%s|%s|%s" % [c, rough, alpha, emit]
	if _mats.has(k):
		return _mats[k]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color(c)
	m.roughness = rough
	m.metallic_specular = 0.2
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = alpha
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = Color(c)
		m.emission_energy_multiplier = emit
	_mats[k] = m
	return m


func _box(parent: Node3D, size: Vector3, center: Vector3, color: String, shadow: bool = true, rough: float = 0.85) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = _meshes.get(size) as BoxMesh
	if bm == null:
		bm = BoxMesh.new()
		bm.size = size
		_meshes[size] = bm
	mi.mesh = bm
	mi.position = center
	mi.material_override = _mat(color, rough)
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, r_top: float, r_bot: float, h: float, center: Vector3, color: String, segs: int = 12) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.position = center
	mi.material_override = _mat(color)
	parent.add_child(mi)
	return mi


func _sphere(parent: Node3D, r: float, center: Vector3, color: String) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	mi.position = center
	mi.material_override = _mat(color)
	parent.add_child(mi)
	return mi


func _label(parent: Node3D, text: String, pos: Vector3, size_px: int, color: String) -> Label3D:
	var l: Label3D = Label3D.new()
	l.text = text
	l.position = pos
	l.font_size = size_px
	l.pixel_size = 0.006
	l.modulate = Color(color)
	l.outline_size = 0
	l.double_sided = false
	parent.add_child(l)
	return l


func _v3(a: Variant) -> Vector3:
	if a is Array and (a as Array).size() >= 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.ZERO


static func _v3a(v: Vector3) -> Array:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]


func _r(v: float) -> float:
	return snappedf(v, 0.001)


## Node goc cho mot chi tiet: dat o pos, xoay theo rotation_deg (cung quy uoc facing).
func _piece_root(pos: Vector3, rot_deg: float, pname: String) -> Node3D:
	var n: Node3D = Node3D.new()
	n.name = pname
	n.position = pos
	n.rotation.y = yaw_of_facing(rot_deg)
	_root.add_child(n)
	return n


func _local_to_world(n: Node3D, local: Vector3) -> Vector3:
	return n.position + local.rotated(Vector3.UP, n.rotation.y)


func _add_obstacle(id: String, n: Node3D, local_center: Vector3, size: Vector3) -> void:
	var c: Vector3 = _local_to_world(n, local_center)
	var sz: Vector3 = size
	var q: float = fposmod(rad_to_deg(n.rotation.y), 180.0)
	if absf(q - 90.0) < 45.0:
		sz = Vector3(size.z, size.y, size.x)
	obstacles.append({"id": id, "center": _v3a(c), "size": _v3a(sz)})


func _add_spot(id: String, kind: String, pos: Vector3, facing_deg: float, capacity: int = 1, sit_height: float = -1.0, seats: Array = []) -> void:
	if id == "":
		return
	var s: Dictionary = {"id": id, "kind": kind, "position": _v3a(Vector3(pos.x, 0.0, pos.z)), "facing_deg": _r(norm_deg(facing_deg)), "capacity": capacity}
	if sit_height > 0.0:
		s["sit_height"] = _r(sit_height)
	if not seats.is_empty():
		var arr: Array = []
		for st: Array in seats:
			var q: Vector3 = st[0]
			arr.append({"position": _v3a(Vector3(q.x, 0.0, q.z)), "facing_deg": _r(norm_deg(float(st[1])))})
		s["seats"] = arr
	spots.append(s)


func _add_slot(id: String, pos: Vector3, accepts: Array) -> void:
	if id == "":
		return
	slots.append({"id": id, "position": _v3a(pos), "accepts": accepts})


# ================================================================ interior
func _build_interior(L: Dictionary, kit: String) -> void:
	var size: Vector3 = _v3(L.get("size", [10, 3, 8]))
	var W: float = size.x
	var H: float = size.y
	var D: float = size.z
	bounds_min = Vector3(-W / 2.0, 0, -D / 2.0)
	bounds_max = Vector3(W / 2.0, H, D / 2.0)
	# V0.16: vung ngoai tuong van thuoc boi canh (ban cong): mo rong bien [x, z]
	var ext: Dictionary = L.get("extend_bounds", {})
	if ext.has("min"):
		bounds_min = Vector3(minf(bounds_min.x, float(ext["min"][0])), 0, minf(bounds_min.z, float(ext["min"][1])))
	if ext.has("max"):
		bounds_max = Vector3(maxf(bounds_max.x, float(ext["max"][0])), H, maxf(bounds_max.z, float(ext["max"][1])))
	var fl: Dictionary = L.get("floor", {})
	var fcol: String = str(fl.get("color", "#b98a5a"))
	_box(_root, Vector3(W + 0.6, 0.1, D + 0.6), Vector3(0, -0.05, 0), fcol)
	if str(fl.get("material", "")) == "checker":
		var c2: String = str(fl.get("color2", "#2b2f36"))
		var tile: float = 0.6
		var ix: int = 0
		var xx: float = -W / 2.0
		while xx < W / 2.0:
			var iz: int = 0
			var zz: float = -D / 2.0
			while zz < D / 2.0:
				if (ix + iz) % 2 == 0:
					var tw: float = minf(tile, W / 2.0 - xx)
					var td: float = minf(tile, D / 2.0 - zz)
					_box(_root, Vector3(tw, 0.004, td), Vector3(xx + tw / 2.0, 0.002, zz + td / 2.0), c2, false)
				zz += tile
				iz += 1
			xx += tile
			ix += 1
	if str(fl.get("material", "")) == "tile":
		var grout: String = "#" + Color(fcol).darkened(0.13).to_html(false)
		var step: float = maxf(0.75, maxf(W, D) / 36.0)
		var gx: float = -W / 2.0 + step
		while gx < W / 2.0:
			_box(_root, Vector3(0.015, 0.003, D), Vector3(gx, 0.002, 0), grout, false)
			gx += step
		var gz: float = -D / 2.0 + step
		while gz < D / 2.0:
			_box(_root, Vector3(W, 0.003, 0.015), Vector3(0, 0.002, gz), grout, false)
			gz += step
	if str(fl.get("material", "")) == "wood":
		var plank: Color = Color(fcol).darkened(0.12)
		var x: float = -W / 2.0 + 0.6
		while x < W / 2.0:
			_box(_root, Vector3(0.012, 0.004, D), Vector3(x, 0.002, 0), "#" + plank.to_html(false), false)
			x += 0.6
	var walls: Dictionary = L.get("walls", {})
	for side: String in ["north", "south", "east", "west"]:
		var wd: Dictionary = walls.get(side, {})
		_build_wall(side, wd, W, H, D)
	# tran: khong do bong de nang van chieu vao (xem trong phong qua mat troi + ambient)
	var ceil: MeshInstance3D = _box(_root, Vector3(W + 0.3, 0.12, D + 0.3), Vector3(0, H + 0.06, 0), str(L.get("ceiling", {}).get("color", "#f2efe8")), false)
	ceil.name = "Ceiling"
	var lights: String = str(L.get("ceiling", {}).get("lights", "none"))
	if lights == "panel":
		for ix: int in [-1, 1]:
			for iz: int in [-1, 1]:
				var pm: MeshInstance3D = _box(_root, Vector3(1.2, 0.03, 0.6), Vector3(ix * W * 0.22, H - 0.015, iz * D * 0.2), "#fffbe8", false)
				pm.material_override = _mat("#fffbe8", 0.5, 1.0, 1.5)
		var omni: OmniLight3D = OmniLight3D.new()
		omni.position = Vector3(0, H - 0.4, 0)
		omni.omni_range = maxf(W, D) * 0.9
		omni.light_energy = 0.6
		omni.light_color = Color("#fff4dc")
		_root.add_child(omni)
	elif lights == "candle":
		# RC29: den chum nen sat (nha co): anh sang am, yeu, de goc phong toi
		var ring: MeshInstance3D = _cyl(_root, 0.45, 0.45, 0.04, Vector3(0, H - 0.75, 0), "#2a2420", 16)
		ring.name = "Chandelier"
		_cyl(_root, 0.015, 0.015, 0.7, Vector3(0, H - 0.37, 0), "#2a2420", 6)
		for k: int in range(5):
			var ang: float = float(k) / 5.0 * TAU
			var cp: Vector3 = Vector3(cos(ang) * 0.42, H - 0.66, sin(ang) * 0.42)
			_cyl(_root, 0.025, 0.025, 0.14, cp, "#efe6d0", 8)
			var flame: MeshInstance3D = _sphere(_root, 0.022, cp + Vector3(0, 0.09, 0), "#ffcf80")
			flame.material_override = _mat("#ffcf80", 0.4, 1.0, 3.0)
		var co: OmniLight3D = OmniLight3D.new()
		co.position = Vector3(0, H - 0.8, 0)
		co.omni_range = maxf(W, D) * 0.75
		co.light_energy = 0.55
		co.light_color = Color("#ffb35c")
		co.omni_attenuation = 1.6
		_root.add_child(co)
	# baseboard
	_box(_root, Vector3(W, 0.1, 0.03), Vector3(0, 0.05, -D / 2.0 + 0.015), "#6b4e35", false)
	_box(_root, Vector3(W, 0.1, 0.03), Vector3(0, 0.05, D / 2.0 - 0.015), "#6b4e35", false)
	_box(_root, Vector3(0.03, 0.1, D), Vector3(-W / 2.0 + 0.015, 0.05, 0), "#6b4e35", false)
	_box(_root, Vector3(0.03, 0.1, D), Vector3(W / 2.0 - 0.015, 0.05, 0), "#6b4e35", false)
	for it: Dictionary in L.get("items", []):
		_place_item(it, kit)


## Toa do doc tuong -> the gioi. offset tinh tu dau TRAI khi dung trong phong nhin vao tuong.
func _wall_point(side: String, offset: float, W: float, D: float) -> Vector3:
	match side:
		"north": return Vector3(-W / 2.0 + offset, 0, -D / 2.0)
		"south": return Vector3(W / 2.0 - offset, 0, D / 2.0)
		"east": return Vector3(W / 2.0, 0, -D / 2.0 + offset)
		"west": return Vector3(-W / 2.0, 0, D / 2.0 - offset)
	return Vector3.ZERO


func _inward(side: String) -> Vector3:
	match side:
		"north": return Vector3(0, 0, 1)
		"south": return Vector3(0, 0, -1)
		"east": return Vector3(-1, 0, 0)
		"west": return Vector3(1, 0, 0)
	return Vector3.ZERO


func _build_wall(side: String, wd: Dictionary, W: float, H: float, D: float) -> void:
	var mat: String = str(wd.get("material", "paint"))
	if mat == "none":
		return
	var col: String = str(wd.get("color", "#e9dcc7"))
	var along_x: bool = side == "north" or side == "south"
	var length: float = W if along_x else D
	var inw: Vector3 = _inward(side)
	var plane: Vector3 = _wall_point(side, 0.0, W, D)
	var fixed: float = plane.z if along_x else plane.x
	var fixed_c: float = fixed - (inw.z if along_x else inw.x) * WALL_T / 2.0
	# lo tuong (cua ra vao, cua so, vom); "board" khong khoet lo
	var holes: Array = []
	var gaps: Array = []         # V0.16: lo "walkthrough" (ra ban cong) -> vat can tuong bi cat
	for o: Dictionary in wd.get("openings", []):
		var kind: String = str(o.get("kind", "window"))
		var off: float = float(o.get("offset", 0.0))
		var w: float = float(o.get("width", 1.0))
		var h: float = float(o.get("height", 2.0))
		var sill: float = float(o.get("sill", 0.0 if kind == "door" or kind == "arch" else 0.9))
		var cpt: Vector3 = _wall_point(side, off, W, D)
		var a: float = cpt.x if along_x else cpt.z
		if not wall_open.has(side):
			wall_open[side] = []
		(wall_open[side] as Array).append([a - w / 2.0, a + w / 2.0, sill, sill + h, kind, bool(o.get("walkthrough", false))])
		if kind != "board":
			holes.append({"a0": a - w / 2.0, "a1": a + w / 2.0, "y0": sill, "y1": sill + h})
		if bool(o.get("walkthrough", false)):
			gaps.append([a - w / 2.0 + 0.1, a + w / 2.0 - 0.1])
		_build_opening(kind, cpt, inw, along_x, w, h, sill, col)
		if o.has("spot") and str(o["spot"]) != "":
			var sk: String = "door" if kind == "door" or kind == "arch" else kind
			var spos: Vector3 = cpt + inw * 0.6
			_add_spot(str(o["spot"]), sk, spos, facing_of_dir(inw))
	holes.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["a0"]) < float(y["a0"]))
	var lo: float = -length / 2.0 - WALL_T
	var hi: float = length / 2.0 + WALL_T
	var cur: float = lo
	var segs: Array = []
	for hdef: Dictionary in holes:
		var a0: float = float(hdef["a0"])
		var a1: float = float(hdef["a1"])
		if a0 > cur:
			segs.append([cur, a0, 0.0, H])
		if float(hdef["y0"]) > 0.0:
			segs.append([a0, a1, 0.0, float(hdef["y0"])])
		if float(hdef["y1"]) < H:
			segs.append([a0, a1, float(hdef["y1"]), H])
		cur = maxf(cur, a1)
	if cur < hi:
		segs.append([cur, hi, 0.0, H])
	for s: Array in segs:
		var len_a: float = float(s[1]) - float(s[0])
		var mid_a: float = (float(s[0]) + float(s[1])) / 2.0
		var hh: float = float(s[3]) - float(s[2])
		if len_a <= 0.001 or hh <= 0.001:
			continue
		var c: Vector3 = Vector3(mid_a, float(s[2]) + hh / 2.0, fixed_c) if along_x else Vector3(fixed_c, float(s[2]) + hh / 2.0, mid_a)
		var sz: Vector3 = Vector3(len_a, hh, WALL_T) if along_x else Vector3(WALL_T, hh, len_a)
		_box(_root, sz, c, col)
	# vat can tuong (ca chieu dai, tru lo cua ra vao)
	var wc: Vector3 = Vector3(0, H / 2.0, fixed_c) if along_x else Vector3(fixed_c, H / 2.0, 0)
	var wsz: Vector3 = Vector3(length, H, WALL_T) if along_x else Vector3(WALL_T, H, length)
	if gaps.is_empty():
		obstacles.append({"id": "wall_" + side, "center": _v3a(wc), "size": _v3a(wsz), "wall": true})
	else:
		var wcur: float = -length / 2.0
		var wi: int = 0
		gaps.append([length / 2.0, length / 2.0])
		for gp: Array in gaps:
			var g0: float = float(gp[0])
			if g0 - wcur > 0.05:
				var ma: float = (wcur + g0) / 2.0
				var cc: Vector3 = Vector3(ma, H / 2.0, fixed_c) if along_x else Vector3(fixed_c, H / 2.0, ma)
				var ss: Vector3 = Vector3(g0 - wcur, H, WALL_T) if along_x else Vector3(WALL_T, H, g0 - wcur)
				obstacles.append({"id": "wall_%s_%d" % [side, wi], "center": _v3a(cc), "size": _v3a(ss), "wall": true})
				wi += 1
			wcur = maxf(wcur, float(gp[1]))


func _build_opening(kind: String, cpt: Vector3, inw: Vector3, along_x: bool, w: float, h: float, sill: float, wall_col: String) -> void:
	var n: Node3D = Node3D.new()
	n.name = "Opening_" + kind
	n.position = cpt
	n.rotation.y = yaw_of_facing(facing_of_dir(inw))   # -Z cuc bo = huong vao phong
	_root.add_child(n)
	var frame: String = "#f7f3ea"
	match kind:
		"board":
			_box(n, Vector3(w + 0.16, h + 0.16, 0.04), Vector3(0, sill + h / 2.0, -0.02), "#7a5a3a")
			_box(n, Vector3(w, h, 0.05), Vector3(0, sill + h / 2.0, -0.04), "#2f4a3a", true, 0.95)
			_box(n, Vector3(w, 0.04, 0.08), Vector3(0, sill - 0.02, -0.08), "#7a5a3a")
			# phan viet
			_box(n, Vector3(0.6, 0.012, 0.01), Vector3(-w * 0.25, sill + h * 0.7, -0.068), "#e8e8e0", false)
			_box(n, Vector3(0.9, 0.012, 0.01), Vector3(-w * 0.18, sill + h * 0.55, -0.068), "#e8e8e0", false)
			_box(n, Vector3(0.5, 0.012, 0.01), Vector3(w * 0.2, sill + h * 0.62, -0.068), "#e8e8e0", false)
		"window":
			_box(n, Vector3(w, h, 0.02), Vector3(0, sill + h / 2.0, 0.0), "#bfe3f5", false).material_override = _mat("#bfe3f5", 0.1, 0.35)
			for fx: float in [-w / 2.0, 0.0, w / 2.0]:
				_box(n, Vector3(0.06, h, WALL_T + 0.04), Vector3(fx, sill + h / 2.0, 0), frame)
			for fy: float in [sill, sill + h]:
				_box(n, Vector3(w + 0.06, 0.06, WALL_T + 0.04), Vector3(0, fy, 0), frame)
			_box(n, Vector3(w + 0.1, 0.04, 0.22), Vector3(0, sill - 0.02, -0.08), frame)
		"door", "arch":
			for fx: float in [-w / 2.0 - 0.04, w / 2.0 + 0.04]:
				_box(n, Vector3(0.08, h + 0.04, WALL_T + 0.06), Vector3(fx, h / 2.0, 0), frame)
			_box(n, Vector3(w + 0.16, 0.08, WALL_T + 0.06), Vector3(0, h + 0.02, 0), frame)
			if kind == "door":
				_box(n, Vector3(w - 0.04, h - 0.02, 0.05), Vector3(0, h / 2.0, 0.02), "#8a5a34")
				_box(n, Vector3(0.05, 0.05, 0.08), Vector3(w / 2.0 - 0.14, 1.0, -0.03), "#d9b44a")
				_box(n, Vector3(w * 0.6, 0.5, 0.012), Vector3(0, h * 0.72, -0.004), "#a8d4e8", false)


# ================================================================ items
func _place_item(it: Dictionary, kit: String) -> void:
	var piece: String = str(it.get("piece", ""))
	var rot: float = float(it.get("rotation_deg", 0.0))
	var col: String = str(it.get("color", ""))
	var positions: Array = []
	if it.has("grid"):
		var g: Dictionary = it["grid"]
		var o: Vector3 = _v3(g.get("origin", [0, 0, 0]))
		var sp: Array = g.get("spacing", [1, 1])
		for r: int in range(int(g.get("rows", 1))):
			for c: int in range(int(g.get("cols", 1))):
				positions.append(o + Vector3(c * float(sp[0]), 0, r * float(sp[1])))
	else:
		positions.append(_v3(it.get("position", [0, 0, 0])))
	var n: int = 1
	for p: Vector3 in positions:
		var spot_id: String = expand_name(str(it.get("spot", "")), n)
		var slot_id: String = expand_name(str(it.get("slot", "")), n)
		_cur_text = str(it.get("text", ""))
		_cur_scale = float(it.get("scale", 1.0))
		cur_item = it
		_piece(piece, p, rot, col, spot_id, slot_id, kit, n)
		cur_item = {}
		_cur_text = ""
		_cur_scale = 1.0
		n += 1


func _piece(piece: String, pos: Vector3, rot: float, col: String, spot_id: String, slot_id: String, kit: String, n: int) -> void:
	var r: Node3D = _piece_root(pos, rot, piece + "_" + str(n))
	var oid: String = piece + "_" + str(n)
	match piece:
		"world_table":
			var table_col: String = col if col != "" else "#a46e40"
			_box(r, Vector3(1.8, 0.08, 0.9), Vector3(0, 0.76, 0), table_col)
			for xx: float in [-0.79, 0.79]:
				for zz: float in [-0.34, 0.34]:
					_box(r, Vector3(0.09, 0.72, 0.09), Vector3(xx, 0.36, zz), "#65432e")
			_add_obstacle(oid, r, Vector3(0, 0.4, 0), Vector3(1.8, 0.8, 0.9))
		"world_sign":
			var board_col: String = col if col != "" else "#3e536c"
			_box(r, Vector3(1.8, 0.58, 0.1), Vector3(0, 1.65, 0), board_col)
			for xx: float in [-0.68, 0.68]:
				_box(r, Vector3(0.08, 1.4, 0.08), Vector3(xx, 0.7, 0), "#594433")
			var sign_label: Label3D = _label(r, _cur_text, Vector3(0, 1.65, -0.061), 36, "#ffffff")
			sign_label.rotation.y = PI
			sign_label.pixel_size = minf(0.005, 1.5 / maxf(1.0, float(_cur_text.length()) * 23.0))
			_add_obstacle(oid, r, Vector3(0, 0.98, 0), Vector3(1.8, 1.96, 0.16))
		# ---------------- school_v1
		"desk_student":
			var c: String = col if col != "" else "#c99a64"
			_box(r, Vector3(0.9, 0.05, 0.5), Vector3(0, 0.74, 0), c)
			for lx: float in [-0.4, 0.4]:
				for lz: float in [-0.2, 0.2]:
					_box(r, Vector3(0.05, 0.72, 0.05), Vector3(lx, 0.36, lz), "#5a5f66")
			_box(r, Vector3(0.84, 0.18, 0.04), Vector3(0, 0.62, -0.22), c)
			_chair(r, Vector3(0, 0, 0.5), "#4f7fbf")
			_add_obstacle(oid, r, Vector3(0, 0.38, 0.15), Vector3(0.95, 0.76, 1.1))
			_add_spot(spot_id, "sit", _local_to_world(r, Vector3(0, 0, 0.5)), rot, 1, 0.42)
			_add_slot(slot_id, _local_to_world(r, Vector3(0, 0.77, 0)), ["small", "book", "bag"])
		"chair":
			_chair(r, Vector3.ZERO, col if col != "" else "#4f7fbf")
			_add_obstacle(oid, r, Vector3(0, 0.4, 0), Vector3(0.5, 0.8, 0.5))
			_add_spot(spot_id, "sit", pos, rot, 1, 0.42)
		"teacher_desk":
			var c2: String = col if col != "" else "#8a5a34"
			_box(r, Vector3(1.6, 0.06, 0.75), Vector3(0, 0.76, 0), c2)
			_box(r, Vector3(0.5, 0.73, 0.7), Vector3(-0.52, 0.365, 0), c2)
			_box(r, Vector3(0.5, 0.73, 0.7), Vector3(0.52, 0.365, 0), c2)
			_box(r, Vector3(0.6, 0.5, 0.03), Vector3(0, 0.45, 0.33), c2.substr(0, 7))
			_box(r, Vector3(0.3, 0.05, 0.22), Vector3(0.35, 0.815, 0.05), "#d24b3e")
			_box(r, Vector3(0.28, 0.04, 0.2), Vector3(0.35, 0.86, 0.05), "#3e7bd2")
			_add_obstacle(oid, r, Vector3(0, 0.4, 0), Vector3(1.6, 0.8, 0.75))
			_add_slot(slot_id, _local_to_world(r, Vector3(-0.3, 0.79, 0)), ["small", "book", "bag"])
			_add_spot(spot_id, "stand", _local_to_world(r, Vector3(0, 0, 0.8)), rot + 180.0)
		"bookshelf":
			var c3: String = col if col != "" else "#7a5233"
			_box(r, Vector3(1.6, 1.9, 0.04), Vector3(0, 0.95, 0.18), c3)
			for sx: float in [-0.78, 0.78]:
				_box(r, Vector3(0.04, 1.9, 0.4), Vector3(sx, 0.95, 0), c3)
			var book_cols: Array[String] = ["#c0392b", "#2e86c1", "#27ae60", "#f1c40f", "#8e44ad", "#e67e22", "#16a085"]
			for shelf: int in range(5):
				var y: float = 0.05 + shelf * 0.44
				_box(r, Vector3(1.56, 0.03, 0.38), Vector3(0, y, 0), c3)
				if shelf < 4:
					var x: float = -0.72
					while x < 0.68:
						var bw: float = _rng.randf_range(0.05, 0.1)
						var bh: float = _rng.randf_range(0.26, 0.36)
						_box(r, Vector3(bw, bh, 0.26), Vector3(x + bw / 2.0, y + 0.015 + bh / 2.0, 0.02), book_cols[_rng.randi() % book_cols.size()])
						x += bw + 0.01
						if _rng.randf() < 0.08:
							x += 0.12
			_add_obstacle(oid, r, Vector3(0, 0.95, 0), Vector3(1.62, 1.9, 0.42))
		"locker_row":
			for i: int in range(4):
				var lx2: float = -0.75 + i * 0.5
				_box(r, Vector3(0.48, 1.8, 0.45), Vector3(lx2, 0.9, 0), col if col != "" else "#5d8aa8")
				_box(r, Vector3(0.04, 0.12, 0.02), Vector3(lx2 + 0.15, 1.0, -0.23), "#d0d0d0")
				for vy: float in [1.5, 1.55, 1.6]:
					_box(r, Vector3(0.3, 0.015, 0.01), Vector3(lx2, vy, -0.226), "#3c5e75", false)
			_add_obstacle(oid, r, Vector3(0, 0.9, 0), Vector3(2.0, 1.8, 0.45))
		"plant_pot":
			_cyl(r, 0.2, 0.15, 0.4, Vector3(0, 0.2, 0), col if col != "" else "#b5653c")
			_cyl(r, 0.185, 0.185, 0.025, Vector3(0, 0.399, 0), "#705039", 14)
			for i: int in range(7):
				var angle: float = float(i) * TAU / 7.0
				var leaf: MeshInstance3D = _sphere(r, 0.13, Vector3(cos(angle) * 0.15, 0.66 + 0.055 * float(i % 3), sin(angle) * 0.15), "#3e784e" if i % 2 == 0 else "#6e9d58")
				leaf.scale = Vector3(0.55, 1.65, 0.23)
				leaf.rotation = Vector3(0, -angle, -0.55)
			_cyl(r, 0.012, 0.018, 0.40, Vector3(0, 0.60, 0), "#5e7642", 8)
			_sphere(r, 0.12, Vector3(0, 0.85, 0), "#7eac68").scale = Vector3(0.55, 1.15, 0.45)
			_add_obstacle(oid, r, Vector3(0, 0.5, 0), Vector3(0.6, 1.0, 0.6))
		"trash_bin":
			_cyl(r, 0.18, 0.15, 0.45, Vector3(0, 0.225, 0), col if col != "" else "#6b7b8c")
			_add_obstacle(oid, r, Vector3(0, 0.25, 0), Vector3(0.4, 0.5, 0.4))
		"clock":
			var ck: MeshInstance3D = _cyl(r, 0.2, 0.2, 0.05, Vector3(0, 2.3, 0), "#ffffff", 20)
			ck.rotation.x = PI / 2.0
			_box(r, Vector3(0.02, 0.14, 0.01), Vector3(0, 2.35, -0.03), "#222222", false)
			_box(r, Vector3(0.1, 0.02, 0.01), Vector3(0.04, 2.3, -0.03), "#222222", false)
		"poster":
			var pc: Array[String] = ["#f6d55c", "#ed553b", "#3caea3", "#20639b"]
			_box(r, Vector3(0.6, 0.8, 0.01), Vector3(0, 1.6, 0), col if col != "" else pc[_rng.randi() % pc.size()], false)
			_box(r, Vector3(0.4, 0.3, 0.012), Vector3(0, 1.7, -0.002), "#ffffff", false)
		# ---------------- town_v1
		"house_a", "house_b", "house_c":
			_house(r, piece, col)
			_add_obstacle(oid, r, Vector3(0, 2.0, 3.0), Vector3(7.0, 4.0, 6.0))
		"shop_bakery", "shop_post_office", "shop_cafe":
			_shop(r, piece, col)
			_add_obstacle(oid, r, Vector3(0, 2.0, 3.0), Vector3(8.0, 4.0, 6.0))
			var dspot: String = spot_id if spot_id != "" else piece + "_door"
			_add_spot(dspot, "door", _local_to_world(r, Vector3(0, 0, -0.6)), rot + 180.0)
		"lamp_post":
			_cyl(r, 0.06, 0.09, 4.0, Vector3(0, 2.0, 0), "#2f3a45", 8)
			_box(r, Vector3(0.12, 0.08, 0.7), Vector3(0, 3.95, -0.3), "#2f3a45")
			var lamp: MeshInstance3D = _box(r, Vector3(0.3, 0.12, 0.3), Vector3(0, 3.85, -0.6), "#fff1c4", false)
			lamp.material_override = _mat("#fff1c4", 0.4, 1.0, 1.2)
			_add_obstacle(oid, r, Vector3(0, 2.0, 0), Vector3(0.3, 4.0, 0.3))
		"bench":
			_bench(r, Vector3.ZERO, col if col != "" else "#9a6a3e")
			_add_obstacle(oid, r, Vector3(0, 0.45, 0.05), Vector3(1.8, 0.9, 0.6))
			_add_spot(spot_id, "sit", pos, rot, 3, 0.42)
			_add_slot(slot_id, _local_to_world(r, Vector3(0.6, 0.44, 0.05)), ["small", "bag"])
		"bus_stop":
			_bench(r, Vector3(0, 0, 0.0), "#9a6a3e")
			for px: float in [-1.4, 1.4]:
				_box(r, Vector3(0.08, 2.4, 0.08), Vector3(px, 1.2, 0.35), "#b9c2c9")
			_box(r, Vector3(3.0, 0.08, 1.0), Vector3(0, 2.44, 0.05), "#4a8ad4")
			_box(r, Vector3(2.8, 1.8, 0.03), Vector3(0, 1.3, 0.4), "#cfe8f5", false).material_override = _mat("#cfe8f5", 0.1, 0.35)
			_box(r, Vector3(0.5, 0.5, 0.05), Vector3(1.7, 2.3, 0.2), "#2e86c1")
			_label(r, "BUS", Vector3(1.7, 2.3, 0.17), 48, "#ffffff").rotation.y = PI
			_add_obstacle(oid, r, Vector3(0, 1.2, 0.2), Vector3(3.0, 2.4, 0.6))
			_add_spot(spot_id, "sit", pos, rot, 3, 0.42)
			_add_slot(slot_id, _local_to_world(r, Vector3(0.6, 0.44, 0.05)), ["small", "bag"])
		"tree_round":
			_cyl(r, 0.14, 0.2, 2.2, Vector3(0, 1.1, 0), "#7a5233", 8)
			_sphere(r, 1.3, Vector3(0, 3.0, 0), "#4f9a45")
			_sphere(r, 0.9, Vector3(0.7, 2.6, 0.3), "#5bb04f")
			_add_obstacle(oid, r, Vector3(0, 1.1, 0), Vector3(0.5, 2.2, 0.5))
		"tree_pine":
			_cyl(r, 0.12, 0.16, 1.2, Vector3(0, 0.6, 0), "#7a5233", 8)
			_cyl(r, 0.0, 1.2, 1.8, Vector3(0, 1.9, 0), "#2f7d4a", 8)
			_cyl(r, 0.0, 0.9, 1.4, Vector3(0, 2.9, 0), "#3a8f57", 8)
			_add_obstacle(oid, r, Vector3(0, 0.6, 0), Vector3(0.4, 1.2, 0.4))
		"car_parked":
			var cc: String = col if col != "" else ["#d9534f", "#5bc0de", "#f0ad4e", "#5cb85c"][_rng.randi() % 4]
			_box(r, Vector3(1.8, 0.6, 4.0), Vector3(0, 0.55, 0), cc)
			_box(r, Vector3(1.6, 0.55, 2.0), Vector3(0, 1.12, 0.2), cc)
			_box(r, Vector3(1.62, 0.4, 1.9), Vector3(0, 1.12, 0.2), "#bfe3f5", false)
			for wx: float in [-0.85, 0.85]:
				for wz: float in [-1.3, 1.3]:
					var wh: MeshInstance3D = _cyl(r, 0.32, 0.32, 0.22, Vector3(wx, 0.32, wz), "#222222", 12)
					wh.rotation.z = PI / 2.0
			_add_obstacle(oid, r, Vector3(0, 0.75, 0), Vector3(1.9, 1.5, 4.1))
		"fence":
			for i: int in range(6):
				_box(r, Vector3(0.08, 0.9, 0.08), Vector3(-1.25 + i * 0.5, 0.45, 0), col if col != "" else "#f4f1e8")
			for fy2: float in [0.3, 0.7]:
				_box(r, Vector3(2.6, 0.08, 0.04), Vector3(0, fy2, 0), col if col != "" else "#f4f1e8")
			_add_obstacle(oid, r, Vector3(0, 0.45, 0), Vector3(2.6, 0.9, 0.12))
		"hydrant":
			_cyl(r, 0.12, 0.14, 0.6, Vector3(0, 0.3, 0), "#d33a3a", 10)
			_sphere(r, 0.13, Vector3(0, 0.62, 0), "#d33a3a")
			_add_obstacle(oid, r, Vector3(0, 0.35, 0), Vector3(0.35, 0.7, 0.35))
		_:
			if _cur_scale != 1.0:
				r.scale = Vector3.ONE * _cur_scale
			var door_spot: String = spot_id
			if BUILDINGS.has(piece):
				spot_id = ""
			var ok: bool = Kit7.build(self, r, piece, col, _cur_text, spot_id, slot_id) if piece.begins_with("city_") else false
			if not ok and piece.begins_with("ot_"):
				ok = Kit8.build(self, r, piece, col, _cur_text, spot_id, slot_id)
			if not ok:
				ok = Kit2.build(self, r, piece, col, _cur_text, spot_id, slot_id)
			if not ok:
				ok = Kit3.build(self, r, piece, col, _cur_text, spot_id, slot_id)
			if not ok:
				ok = Kit4.build(self, r, piece, col, _cur_text, spot_id, slot_id)
			if not ok:
				ok = Kit5.build(self, r, piece, col, _cur_text, spot_id, slot_id)
			if not ok:
				ok = Kit6.build(self, r, piece, col, _cur_text, spot_id, slot_id)
			if not ok and piece.begins_with("obj_") and PropBuilder.all_models().has(piece.substr(4)):
				r.add_child(PropBuilder.build(piece.substr(4), col))
				ok = true
				piece = "rug"
			if not ok and (piece.begins_with("veh_") or piece.begins_with("ani_") or piece.begins_with("food_")):
				var model: String = piece.substr(piece.find("_") + 1)
				if PropBuilder.all_models().has(model):
					r.add_child(PropBuilder.build(model, col))
					ok = true
					if piece.begins_with("food_"):
						piece = "rug"
			if ok:
				if not NO_OBSTACLE.has(piece) and not Kit7.SELF_OBST.has(piece) and not Kit8.SELF_OBST.has(piece):
					_auto_obstacle(oid, r)
				if BUILDINGS.has(piece) and door_spot != "":
					_add_spot(door_spot, "door", _local_to_world(r, Vector3(0, 0, float(BUILDINGS[piece]))), rot + 180.0)
			else:
				errors.append("Kit %s khong co chi tiet '%s'" % [kit, piece])

	# Use actual individual table meshes for narrow-phase audit/arm avoidance.
	# A single floor-to-tabletop AABB incorrectly fills the leg room.
	if piece in ["world_table", "dining_table", "steel_table_low"]:
		var meshes: Array = contact_meshes.get(oid, [])
		for mesh_node: Node in r.find_children("*", "MeshInstance3D", true, false):
			var mesh: MeshInstance3D = mesh_node as MeshInstance3D
			if mesh != null and mesh.mesh != null and mesh.visible:
				meshes.append(mesh)
		contact_meshes[oid] = meshes
	WorldDetail.dress(self, r, piece, n)


## Vat can = hop bao cua moi mesh trong chi tiet (theo truc the gioi). Bo qua phan treo cao hon 1.9 m.
func _auto_obstacle(oid: String, r: Node3D) -> void:
	var have: bool = false
	var lo: Vector3 = Vector3.ZERO
	var hi: Vector3 = Vector3.ZERO
	var parts: Array = []        # [the tich, dinh] cua tung khoi -> view_h
	var poles: Array = []        # [x, z, y0, y1, ban kinh] chi tiet manh dung (V0.14)
	var stack: Array = [[r, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var it: Array = stack.pop_back()
		var node: Node3D = it[0]
		var xf: Transform3D = it[1]
		for ch: Node in node.get_children():
			if not (ch is Node3D):
				continue
			var cx: Transform3D = xf * (ch as Node3D).transform
			stack.append([ch, cx])
			if ch is MeshInstance3D:
				var bb: AABB = (ch as MeshInstance3D).get_aabb()
				var wb: AABB = r.transform * (cx * bb)
				parts.append([wb.size.x * wb.size.y * wb.size.z, wb.end.y])
				# V0.14: chi tiet manh dung cao (cot bien, cot den, chan bien so): camera tranh de khong che mat nhan vat
				if wb.size.x * wb.size.z < 0.05 and wb.size.y > 0.12 and wb.end.y > 1.0 and wb.position.y < 2.2:
					poles.append([_r(wb.get_center().x), _r(wb.get_center().z), _r(maxf(wb.position.y, 0.0)), _r(wb.end.y), _r(maxf(wb.size.x, wb.size.z) * 0.5)])
				for k: int in range(8):
					var wp: Vector3 = r.transform * (cx * bb.get_endpoint(k))
					if wp.y > 1.9 and not have:
						pass
					if not have:
						lo = wp
						hi = wp
						have = true
					else:
						lo = lo.min(wp)
						hi = hi.max(wp)
	if not have or hi.y - maxf(lo.y, 0.0) < 0.12 or lo.y > 1.9:
		return
	lo.y = maxf(lo.y, 0.0)
	var vmax: float = 0.0
	for pa: Array in parts:
		vmax = maxf(vmax, float(pa[0]))
	var vh: float = 0.0
	for pa2: Array in parts:
		if float(pa2[0]) >= vmax * 0.15:
			vh = maxf(vh, float(pa2[1]))
	var od: Dictionary = {"id": oid, "center": _v3a((lo + hi) * 0.5), "size": _v3a(hi - lo), "view_h": _r(minf(vh, hi.y))}
	if not poles.is_empty() and minf(vh, hi.y) < hi.y - 0.1:
		od["poles"] = _merge_poles(poles)
	obstacles.append(od)


## Gop cac khoi manh chong nhau (cot + bien tren dinh) thanh tung cot dung.
func _merge_poles(ps: Array) -> Array:
	var out: Array = []
	for p: Array in ps:
		var merged: bool = false
		for q: Array in out:
			if Vector2(float(p[0]) - float(q[0]), float(p[1]) - float(q[1])).length() < 0.25:
				q[2] = minf(float(q[2]), float(p[2]))
				q[3] = maxf(float(q[3]), float(p[3]))
				q[4] = maxf(float(q[4]), float(p[4]))
				merged = true
				break
		if not merged:
			out.append(p.duplicate())
	return out.slice(0, 6)


func _chair(r: Node3D, at: Vector3, c: String) -> void:
	_box(r, Vector3(0.44, 0.04, 0.42), at + Vector3(0, 0.40, 0), c)
	_box(r, Vector3(0.44, 0.4, 0.04), at + Vector3(0, 0.66, 0.2), c)
	for lx: float in [-0.19, 0.19]:
		for lz: float in [-0.18, 0.18]:
			_box(r, Vector3(0.035, 0.4, 0.035), at + Vector3(lx, 0.2, lz), "#5a5f66")


func _bench(r: Node3D, at: Vector3, c: String) -> void:
	for i: int in range(3):
		_box(r, Vector3(1.8, 0.04, 0.12), at + Vector3(0, 0.40, -0.12 + i * 0.13), c)
	for i: int in range(2):
		_box(r, Vector3(1.8, 0.1, 0.04), at + Vector3(0, 0.6 + i * 0.15, 0.26), c)
	for lx: float in [-0.8, 0.8]:
		_box(r, Vector3(0.06, 0.4, 0.5), at + Vector3(lx, 0.2, 0.05), "#3a3f45")
		_box(r, Vector3(0.06, 0.45, 0.06), at + Vector3(lx, 0.6, 0.26), "#3a3f45")


## Nha: mat tien o z cuc bo = 0, than nha keo ve +z cuc bo (sau). Chi tiet nhin -Z cuc bo.
func _house(r: Node3D, kind: String, col: String) -> void:
	var walls: Dictionary = {"house_a": "#f2d0a4", "house_b": "#b8d8e8", "house_c": "#e8b4b8"}
	var roofs: Dictionary = {"house_a": "#b5523b", "house_b": "#4a5a6a", "house_c": "#6a4a3a"}
	var wc: String = col if col != "" else str(walls[kind])
	var h: float = 3.4 if kind != "house_b" else 4.2
	_box(r, Vector3(6.5, h, 6.0), Vector3(0, h / 2.0, 3.0), wc)
	var roof: MeshInstance3D = MeshInstance3D.new()
	var pm: PrismMesh = PrismMesh.new()
	pm.size = Vector3(7.0, 1.6, 6.6)
	roof.mesh = pm
	roof.position = Vector3(0, h + 0.8, 3.0)
	roof.material_override = _mat(str(roofs[kind]))
	r.add_child(roof)
	_box(r, Vector3(1.0, 2.1, 0.08), Vector3(0, 1.05, -0.02), "#7a4a2a")
	_box(r, Vector3(0.06, 0.06, 0.06), Vector3(0.35, 1.0, -0.08), "#d9b44a")
	for wx: float in [-2.0, 2.0]:
		_box(r, Vector3(1.2, 1.0, 0.06), Vector3(wx, 1.6, -0.02), "#bfe3f5", false)
		_box(r, Vector3(1.3, 0.08, 0.12), Vector3(wx, 1.06, -0.04), "#ffffff")
		_box(r, Vector3(0.05, 1.0, 0.08), Vector3(wx, 1.6, -0.04), "#ffffff")
	if kind == "house_b":
		for wx2: float in [-2.0, 0.0, 2.0]:
			_box(r, Vector3(1.0, 0.8, 0.06), Vector3(wx2, 3.1, -0.02), "#bfe3f5", false)
	_box(r, Vector3(1.6, 0.15, 0.8), Vector3(0, 0.075, -0.4), "#c8c2b8")


func _shop(r: Node3D, kind: String, col: String) -> void:
	var info: Dictionary = {
		"shop_bakery": ["#f6e0b5", "#d9822b", "BAKERY"],
		"shop_post_office": ["#dfe6ee", "#2e6db4", "POST OFFICE"],
		"shop_cafe": ["#e8d6c8", "#3f8f6b", "CAFE"],
	}
	var d: Array = info[kind]
	var wc: String = col if col != "" else str(d[0])
	_box(r, Vector3(8.0, 4.0, 6.0), Vector3(0, 2.0, 3.0), wc)
	_box(r, Vector3(8.2, 0.3, 6.2), Vector3(0, 4.15, 3.0), "#5a5a5a")
	# mai hien soc
	for i: int in range(8):
		var sc: String = str(d[1]) if i % 2 == 0 else "#ffffff"
		var aw: MeshInstance3D = _box(r, Vector3(1.0, 0.05, 1.1), Vector3(-3.5 + i * 1.0, 2.75, -0.5), sc)
		aw.rotation.x = -0.35
	# bien ten
	_box(r, Vector3(4.6, 0.7, 0.1), Vector3(0, 3.4, -0.05), str(d[1]))
	var lb: Label3D = _label(r, str(d[2]), Vector3(0, 3.4, -0.11), 72, "#ffffff")
	lb.rotation.y = PI
	lb.pixel_size = 0.0085
	# cua kinh + cua so trung bay
	_box(r, Vector3(1.4, 2.2, 0.06), Vector3(0, 1.1, -0.02), "#a8d4e8", false).material_override = _mat("#a8d4e8", 0.1, 0.55)
	_box(r, Vector3(1.6, 0.1, 0.1), Vector3(0, 2.25, -0.04), "#333333")
	for wx: float in [-2.6, 2.6]:
		_box(r, Vector3(2.0, 1.6, 0.06), Vector3(wx, 1.4, -0.02), "#a8d4e8", false).material_override = _mat("#a8d4e8", 0.1, 0.55)
		_box(r, Vector3(2.1, 0.12, 0.25), Vector3(wx, 0.55, -0.1), "#333333")


# ================================================================ exterior
func _build_exterior(L: Dictionary, kit: String) -> void:
	var size: Vector3 = _v3(L.get("size", [50, 12, 24]))
	bounds_min = Vector3(-size.x / 2.0, 0, -size.z / 2.0)
	bounds_max = Vector3(size.x / 2.0, size.y, size.z / 2.0)
	var fl: Dictionary = L.get("floor", {})
	var gx: float = float(L.get("ground_extra", 40.0))   # RC26: city ground reaches the skyline ring
	_box(_root, Vector3(size.x + gx, 0.1, size.z + gx), Vector3(0, -0.06, 0), str(fl.get("color", "#7cc46a")))
	for ar: Dictionary in L.get("areas", []):
		_build_area(ar)
	if not L.has("street"):
		for it0: Dictionary in L.get("items", []):
			_place_item(it0, kit)
		return
	var st: Dictionary = L.get("street", {})
	var rw: float = float(st.get("road_width", 7.0))
	var sw: float = float(st.get("sidewalk_width", 2.5))
	var long: float = maxf(size.x + 40.0, float(st.get("length", 0.0)))
	_box(_root, Vector3(long, 0.02, rw), Vector3(0, 0.0, 0), "#4a4d52", true, 0.95)
	for sd: float in [-1.0, 1.0]:
		_box(_root, Vector3(long, 0.06, sw), Vector3(0, 0.01, sd * (rw / 2.0 + sw / 2.0)), "#c9c6bf")
		_box(_root, Vector3(long, 0.1, 0.15), Vector3(0, 0.03, sd * (rw / 2.0 + 0.075)), "#e2e0da")
		var x: float = -long / 2.0
		while x < long / 2.0:
			_box(_root, Vector3(0.02, 0.005, sw), Vector3(x, 0.043, sd * (rw / 2.0 + sw / 2.0)), "#aeaaa2", false)
			x += 1.5
	var xd: float = -long / 2.0
	var cw: Array = st.get("crosswalks", [])
	while xd < long / 2.0:
		var near_cw: bool = false
		for cx: Variant in cw:
			if absf(xd - float(cx)) < 2.5:
				near_cw = true
		if not near_cw:
			_box(_root, Vector3(1.6, 0.005, 0.14), Vector3(xd, 0.012, 0), "#f2f2e8", false)
		xd += 3.5
	for cx2: Variant in cw:
		var zz: float = -rw / 2.0 + 0.4
		while zz < rw / 2.0 - 0.3:
			_box(_root, Vector3(2.4, 0.006, 0.4), Vector3(float(cx2), 0.013, zz + 0.2), "#f2f2e8", false)
			zz += 0.8
	# day nha hai ben duong
	for row: Dictionary in L.get("rows", []):
		var side: String = str(row.get("side", "north"))
		var sgn: float = -1.0 if side == "north" else 1.0
		var front_z: float = sgn * (rw / 2.0 + sw + float(row.get("setback", 1.0)))
		var pieces: Array = row.get("pieces", [])
		var spacing: float = float(row.get("spacing", 9.0))
		var start: float = float(row.get("start", -float(pieces.size() - 1) * spacing / 2.0))
		var used: Dictionary = {}
		for i: int in range(pieces.size()):
			var pc: String = str(pieces[i])
			used[pc] = int(used.get(pc, 0)) + 1
			# chi tiet nhin -Z cuc bo; mat tien huong ve duong
			var face_rot: float = 0.0 if side == "south" else 180.0
			var sid: String = ""
			if pc.begins_with("shop_"):
				sid = pc + "_door" + ("" if int(used[pc]) == 1 else "_" + str(used[pc]))
			_piece(pc, Vector3(start + i * spacing, 0, front_z), face_rot, "", sid, "", kit, i + 1)
	for it: Dictionary in L.get("items", []):
		_place_item(it, kit)


## Vung mat dat ngoai troi: rect/circle; water khong di qua duoc (vat can thap).
func _build_area(ar: Dictionary) -> void:
	var mat: String = str(ar.get("material", "pavers"))
	var cols: Dictionary = {"snow": "#eef3f7", "mud": "#8a6a48", "pavers": "#c9c1b3", "grass": "#7cc46a", "sand": "#ead39a", "water": "#4fa3d9", "court": "#3f6fa8",
		"path": "#d8c9a8", "asphalt": "#4a4d52", "dirt": "#a7825a", "stone": "#9b9a96"}
	var col: String = str(ar.get("color", cols.get(mat, "#c9c1b3")))
	var c: Array = ar.get("center", [0, 0])
	var center: Vector3 = Vector3(float(c[0]), 0.0, float(c[1]))
	var y: float = 0.012 + float(ar.get("layer", 0)) * 0.006
	var mi: MeshInstance3D
	if str(ar.get("shape", "rect")) == "circle":
		var rad: float = float(ar.get("radius", 3.0))
		mi = _cyl(_root, rad, rad, 0.02, center + Vector3(0, y, 0), col, 32)
		if mat == "water":
			_cyl(_root, rad + 0.35, rad + 0.35, 0.18, center + Vector3(0, 0.06, 0), "#9b9a96", 32)
			mi.position.y = 0.16
			obstacles.append({"id": str(ar.get("id", "water")), "center": _v3a(center + Vector3(0, 0.1, 0)), "size": _v3a(Vector3(rad * 1.6, 0.2, rad * 1.6))})
	else:
		var sz: Array = ar.get("size", [4, 4])
		mi = _box(_root, Vector3(float(sz[0]), 0.02, float(sz[1])), center + Vector3(0, y, 0), col, false)
		mi.rotation.y = yaw_of_facing(float(ar.get("rotation_deg", 0.0)))
		if mat == "water":
			mi.position.y = 0.006
			obstacles.append({"id": str(ar.get("id", "water")), "center": _v3a(center + Vector3(0, 0.1, 0)), "size": _v3a(Vector3(float(sz[0]), 0.2, float(sz[1])))})
		if mat == "court":
			for k: Array in [[0.0, 0.0, float(sz[0]) * 0.9, 0.08], [0.0, -float(sz[1]) * 0.3, float(sz[0]) * 0.4, 0.08], [0.0, float(sz[1]) * 0.3, float(sz[0]) * 0.4, 0.08]]:
				_box(_root, Vector3(float(k[2]), 0.005, float(k[3])), center + Vector3(float(k[0]), y + 0.012, float(k[1])), "#ffffff", false)
	if mat == "water":
		mi.material_override = _mat(col, 0.05, 0.88)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ================================================================ cameras
func _auto_cameras(L: Dictionary) -> void:
	if str(L.get("type", "")) == "interior":
		var s: Vector3 = _v3(L.get("size", [10, 3, 8]))
		cams.append({"id": "establishing_back", "position": _v3a(Vector3(s.x / 2.0 - 0.7, minf(2.6, s.y - 0.3), s.z / 2.0 - 0.5)),
			"look_at": _v3a(Vector3(0, 1.0, -s.z / 4.0)), "fov": 55, "shot": "establishing"})
		cams.append({"id": "front_wide", "position": _v3a(Vector3(0, 1.7, -s.z / 2.0 + 0.5)),
			"look_at": _v3a(Vector3(0, 1.0, s.z / 4.0)), "fov": 50, "shot": "wide"})
		for sp: Dictionary in spots:
			if str(sp.get("kind", "")) == "door":
				var p: Vector3 = _v3(sp["position"])
				var f: Vector3 = facing_dir(float(sp.get("facing_deg", 0.0)))
				var side: Vector3 = Vector3(-f.z, 0, f.x)
				var cp: Vector3 = p + f * 3.0 + side * 1.2 + Vector3(0, 1.6, 0)
				cp.x = clampf(cp.x, -s.x / 2.0 + 0.4, s.x / 2.0 - 0.4)
				cp.z = clampf(cp.z, -s.z / 2.0 + 0.4, s.z / 2.0 - 0.4)
				cams.append({"id": str(sp["id"]) + "_view", "position": _v3a(cp), "look_at": _v3a(p + Vector3(0, 1.3, 0)), "fov": 45, "shot": "medium"})
	elif not L.has("street"):
		var s3: Vector3 = _v3(L.get("size", [40, 12, 30]))
		cams.append({"id": "establishing_high", "position": _v3a(Vector3(-s3.x * 0.38, 7.0, s3.z * 0.42)),
			"look_at": _v3a(Vector3(0, 1.0, -s3.z * 0.05)), "fov": 50, "shot": "establishing"})
		cams.append({"id": "ground_wide", "position": _v3a(Vector3(s3.x * 0.3, 1.6, s3.z * 0.3)),
			"look_at": _v3a(Vector3(0, 1.5, 0)), "fov": 50, "shot": "wide"})
		cams.append({"id": "reverse_high", "position": _v3a(Vector3(s3.x * 0.38, 5.0, -s3.z * 0.4)),
			"look_at": _v3a(Vector3(0, 1.0, s3.z * 0.1)), "fov": 50, "shot": "establishing"})
		for sp4: Dictionary in spots:
			if str(sp4.get("kind", "")) == "door":
				var p4: Vector3 = _v3(sp4["position"])
				var f4: Vector3 = facing_dir(float(sp4.get("facing_deg", 0.0)))
				cams.append({"id": str(sp4["id"]).trim_suffix("_door") + "_front", "position": _v3a(p4 - f4 * 9.0 + Vector3(0, 1.7, 0)),
					"look_at": _v3a(p4 + f4 * 0.6 + Vector3(0, 2.0, 0)), "fov": 50, "shot": "medium"})
	else:
		var s2: Vector3 = _v3(L.get("size", [50, 12, 24]))
		cams.append({"id": "street_establishing", "position": _v3a(Vector3(-s2.x * 0.5, 4.5, -1.5)),
			"look_at": _v3a(Vector3(-s2.x * 0.16, 1.0, 3.5)), "fov": 50, "shot": "establishing"})
		cams.append({"id": "street_low", "position": _v3a(Vector3(s2.x * 0.3, 1.5, 0.0)),
			"look_at": _v3a(Vector3(0, 1.4, 0.0)), "fov": 45, "shot": "wide"})
		for sp2: Dictionary in spots:
			if str(sp2.get("kind", "")) == "door":
				var p2: Vector3 = _v3(sp2["position"])
				var f2: Vector3 = facing_dir(float(sp2.get("facing_deg", 0.0)))
				cams.append({"id": str(sp2["id"]).replace("_door", "") + "_front", "position": _v3a(p2 - f2 * 9.0 + Vector3(0, 1.7, 0)),
					"look_at": _v3a(p2 + f2 * 0.6 + Vector3(0, 1.5, 0)), "fov": 45, "shot": "medium"})


## Camera khong duoc nam trong vat can (do dac, cay, nha): truot dan ve phia diem nhin cho toi khi trong.
func _cam_blocked(p: Vector3) -> bool:
	for o: Dictionary in obstacles:
		if o.has("wall"):
			continue
		var c: Vector3 = _v3(o["center"])
		var s: Vector3 = _v3(o["size"]) * 0.5 + Vector3(0.35, 0.35, 0.35)
		if absf(p.x - c.x) < s.x and absf(p.y - c.y) < s.y and absf(p.z - c.z) < s.z:
			return true
	return false


## Duong nhin tu may toi diem nhin bi do vat (khong tinh tuong, khong tinh vat chua diem nhin) che?
func _los_blocked(p: Vector3, look: Vector3) -> bool:
	for o: Dictionary in obstacles:
		if o.has("wall"):
			continue
		var c: Vector3 = _v3(o["center"])
		var sz: Vector3 = _v3(o["size"])
		var box: AABB = AABB(c - sz * 0.5, sz)
		if box.grow(0.3).has_point(look):
			continue
		if box.intersects_segment(p, p.lerp(look, 0.9)):
			return true
	return false


func _fix_cameras() -> void:
	for cp: Dictionary in cams:
		var pos: Vector3 = _v3(cp["position"])
		var look: Vector3 = _v3(cp["look_at"])
		if not _cam_blocked(pos) and not _los_blocked(pos, look):
			continue
		# thu lui sang hai ben truoc, roi moi tien lai gan
		var found: bool = false
		for ang: float in [0.35, -0.35, 0.7, -0.7]:
			var q0: Vector3 = look + (pos - look).rotated(Vector3.UP, ang)
			if bool(env_interior) and (q0.x < bounds_min.x + 0.3 or q0.x > bounds_max.x - 0.3 or q0.z < bounds_min.z + 0.3 or q0.z > bounds_max.z - 0.3):
				continue
			if not _cam_blocked(q0) and not _los_blocked(q0, look):
				pos = q0
				found = true
				break
		if found:
			cp["position"] = _v3a(pos)
			continue
		var moved: bool = false
		var dir: Vector3 = (look - pos)
		dir.y = 0.0
		if dir.length() > 0.01:
			dir = dir.normalized()
			for k: int in range(1, 31):
				var q: Vector3 = pos + dir * (0.5 * k)
				if not _cam_blocked(q) and not _los_blocked(q, look):
					pos = q
					moved = true
					break
		if not moved:
			pos.y += 3.0
		cp["position"] = _v3a(pos)


# ================================================================ paths (A* tren luoi 0.25 m)
func _spot_pos(id: String) -> Variant:
	for s: Dictionary in spots:
		if str(s["id"]) == id:
			return _v3(s["position"])
	return null


func _make_path(pd: Dictionary) -> void:
	var a: Variant = _spot_pos(str(pd.get("from", "")))
	var b: Variant = _spot_pos(str(pd.get("to", "")))
	if a == null or b == null:
		errors.append("Path %s: khong co spot %s / %s" % [pd.get("id", "?"), pd.get("from", ""), pd.get("to", "")])
		return
	var pts: Array = find_path(a, b)
	if pts.is_empty():
		errors.append("Path %s: khong tim duoc duong di" % pd.get("id", "?"))
		return
	var arr: Array = []
	for p: Vector3 in pts:
		arr.append(_v3a(p))
	paths.append({"id": str(pd["id"]), "points": arr, "connects": [str(pd["from"]), str(pd["to"])]})


func _blocked(x: float, z: float, margin: float) -> bool:
	if x < bounds_min.x + margin or x > bounds_max.x - margin or z < bounds_min.z + margin or z > bounds_max.z - margin:
		return true
	for o: Dictionary in obstacles:
		var c: Vector3 = _v3(o["center"])
		var s: Vector3 = _v3(o["size"])
		if absf(x - c.x) < s.x / 2.0 + margin and absf(z - c.z) < s.z / 2.0 + margin:
			return true
	return false


func find_path(a: Vector3, b: Vector3, margin: float = 0.3, strict: bool = false) -> Array:
	if strict and (_blocked(a.x, a.z, margin) or _blocked(b.x, b.z, margin)):
		return []
	var nx: int = int(ceil((bounds_max.x - bounds_min.x) / GRID)) + 1
	var nz: int = int(ceil((bounds_max.z - bounds_min.z) / GRID)) + 1
	var to_cell: Callable = func(p: Vector3) -> Vector2i: return Vector2i(clampi(roundi((p.x - bounds_min.x) / GRID), 0, nx - 1), clampi(roundi((p.z - bounds_min.z) / GRID), 0, nz - 1))
	var ca: Vector2i = to_cell.call(a)
	var cb: Vector2i = to_cell.call(b)
	# diem dau/cuoi nam trong vat can (vd ghe cua ban hoc): di toi o trong gan nhat roi buoc vao
	ca = _nearest_free(ca, nx, nz, margin)
	cb = _nearest_free(cb, nx, nz, margin)
	if ca.x < 0 or cb.x < 0:
		return []
	var astar: AStarGrid2D = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, nx, nz)
	astar.cell_size = Vector2(GRID, GRID)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	var solid: PackedByteArray = _solid_grid(margin, nx, nz)
	for ix: int in range(nx):
		for iz: int in range(nz):
			if solid[ix * nz + iz] == 0:
				continue
			var c: Vector2i = Vector2i(ix, iz)
			if c == ca or c == cb:
				continue
			astar.set_point_solid(c, true)
	if ca.x < 0 or cb.x < 0:
		return []
	var cells: Array[Vector2i] = astar.get_id_path(ca, cb)
	if cells.is_empty():
		return []
	var raw: Array = []
	for c2: Vector2i in cells:
		raw.append(Vector3(bounds_min.x + c2.x * GRID, 0, bounds_min.z + c2.y * GRID))
	raw.push_front(Vector3(a.x, 0, a.z))
	raw.append(Vector3(b.x, 0, b.z))
	# rut gon: bo diem neu doan thang giua hai diem khong cham vat can
	var out: Array = [raw[0]]
	var i: int = 0
	while i < raw.size() - 1:
		var j: int = raw.size() - 1
		while j > i + 1 and not _clear_line(raw[i], raw[j], margin if strict else margin * 0.9):
			j -= 1
		if strict and not _clear_line(raw[i], raw[j], margin):
			return []
		out.append(raw[j])
		i = j
	return out


## RC26: obstacle grid rasterised once per margin (same test as _blocked, exact per cell) -> large city maps
## path in milliseconds instead of cells x obstacles checks. Rebuilt whenever the obstacle list changes size.
func _solid_grid(margin: float, nx: int, nz: int) -> PackedByteArray:
	var key: String = "%.3f|%d|%d|%d|%d" % [margin, nx, nz, obstacles.size(), hash(obstacles.hash())]
	if _solid.has(key):
		return _solid[key]
	var g: PackedByteArray = PackedByteArray()
	g.resize(nx * nz)
	g.fill(0)
	for ix: int in range(nx):
		var x: float = bounds_min.x + ix * GRID
		var out_x: bool = x < bounds_min.x + margin or x > bounds_max.x - margin
		for iz: int in range(nz):
			var z: float = bounds_min.z + iz * GRID
			if out_x or z < bounds_min.z + margin or z > bounds_max.z - margin:
				g[ix * nz + iz] = 1
	for o: Dictionary in obstacles:
		var c: Vector3 = _v3(o["center"])
		var sz: Vector3 = _v3(o["size"])
		var hx: float = sz.x / 2.0 + margin
		var hz: float = sz.z / 2.0 + margin
		var i0: int = maxi(0, int(floor((c.x - hx - bounds_min.x) / GRID)))
		var i1: int = mini(nx - 1, int(ceil((c.x + hx - bounds_min.x) / GRID)))
		var j0: int = maxi(0, int(floor((c.z - hz - bounds_min.z) / GRID)))
		var j1: int = mini(nz - 1, int(ceil((c.z + hz - bounds_min.z) / GRID)))
		for ix2: int in range(i0, i1 + 1):
			var x2: float = bounds_min.x + ix2 * GRID
			if absf(x2 - c.x) >= hx:
				continue
			for iz2: int in range(j0, j1 + 1):
				var z2: float = bounds_min.z + iz2 * GRID
				if absf(z2 - c.z) < hz:
					g[ix2 * nz + iz2] = 1
	if _solid.size() > 8:
		_solid.clear()
	_solid[key] = g
	return g


func _nearest_free(c: Vector2i, nx: int, nz: int, margin: float) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	var best_d: int = 1 << 30
	for r: int in range(0, 32):
		for dx: int in range(-r, r + 1):
			for dz: int in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var q: Vector2i = c + Vector2i(dx, dz)
				if q.x < 0 or q.y < 0 or q.x >= nx or q.y >= nz:
					continue
				if not _blocked(bounds_min.x + q.x * GRID, bounds_min.z + q.y * GRID, margin):
					var d2: int = dx * dx + dz * dz
					if d2 < best_d:
						best_d = d2
						best = q
		if best.x >= 0:
			return best
	return best


func _clear_line(p: Vector3, q: Vector3, margin: float) -> bool:
	if _blocked(p.x, p.z, margin) or _blocked(q.x, q.z, margin):
		return false
	var a: Vector2 = Vector2(p.x, p.z)
	var b: Vector2 = Vector2(q.x, q.z)
	for o: Dictionary in obstacles:
		var c: Vector3 = _v3(o["center"])
		var s: Vector3 = _v3(o["size"])
		var center: Vector2 = Vector2(c.x, c.z)
		var half: Vector2 = Vector2(s.x, s.z) * 0.5 + Vector2.ONE * margin
		if CollisionCore.segment_hits_rect(a, b, center - half, center + half):
			return false
	return true
