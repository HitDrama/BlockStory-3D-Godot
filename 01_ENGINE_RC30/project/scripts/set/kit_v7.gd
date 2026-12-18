extends RefCounted
## RC26 kit "city_v1": thanh pho Roblox dung san.
## Nha cao tang co mat dung bang texture cua so (1 mesh / khoi -> nhe), tang tret cua hang (kinh, mai hien, bien hieu),
## mai nha (may lanh, bon nuoc, ang-ten, bai dap truc thang), don canh sat, tram cuu hoa, bien quang cao, den pho doi,
## cay trong chau via he, toa nha nen xa (duong chan troi, khong la vat can).
## Quy uoc nhu kit_v2..v6: mat truoc huong -Z cuc bo, than nha tu z = 0 toi z = d. Tham so them doc tu sb.cur_item.

const K2: GDScript = preload("res://scripts/set/kit_v2.gd")
const PB: GDScript = preload("res://scripts/set/prop_builder.gd")
const FLOOR_H: float = 3.2
const CELL_W: float = 2.5
const TILE: int = 4                       # texture = 4 x 4 o cua so (cua so khac nhau, khong lap tung o)
const SELF_OBST: Array[String] = ["city_tower", "city_fire_station", "city_police", "city_skyline", "city_billboard", "city_lamp",
	"city_tree_planter", "city_kiosk", "city_bike_rack", "city_newsstand", "city_parking"]
const STYLE_WALL: Dictionary = {"office": "#e9edf1", "glass": "#ffffff", "brick": "#ffffff", "apartment": "#f3e6d0", "concrete": "#c9c6bf", "pastel": "#bfe3f5"}
const AWNINGS: Array[String] = ["#d0322b", "#2e86c1", "#27ae60", "#f2b51c", "#8e44ad", "#e2733a", "#16a085"]

static var _tex: Dictionary = {}
static var _facade_mats: Dictionary = {}


static func _p(sb: RefCounted, k: String, d: Variant) -> Variant:
	var it: Dictionary = sb.get("cur_item") if sb.get("cur_item") != null else {}
	return it.get(k, d)


## Texture mat dung 4x4 o cua so: albedo (tuong + kinh) va phat sang (cua so bat den ban dem).
static func _facade_tex(style: String) -> Array:
	if _tex.has(style):
		return _tex[style]
	var S: int = 64
	var img: Image = Image.create(S * TILE, S * TILE, false, Image.FORMAT_RGBA8)
	var emi: Image = Image.create(S * TILE, S * TILE, false, Image.FORMAT_RGBA8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = style.hash()
	var wall: Color = Color(1, 1, 1)
	var line: Color = Color(0.82, 0.84, 0.86)
	if style == "brick":
		wall = Color("#b5523b")
		line = Color("#8e3d2c")
	elif style == "concrete":
		wall = Color(0.93, 0.93, 0.92)
	img.fill(wall)
	emi.fill(Color(0, 0, 0))
	for cy: int in range(TILE):
		for cx: int in range(TILE):
			var ox: int = cx * S
			var oy: int = cy * S
			# vach tang / gach
			if style == "brick":
				for yy: int in range(0, S, 8):
					for xx: int in range(S):
						img.set_pixel(ox + xx, oy + yy, line)
					var sh: int = 0 if (yy / 8) % 2 == 0 else 8
					for xb: int in range(sh, S, 16):
						for y2: int in range(8):
							if oy + yy + y2 < S * TILE:
								img.set_pixel(ox + xb, oy + yy + y2, line)
			else:
				for xx2: int in range(S):
					img.set_pixel(ox + xx2, oy + S - 1, line)
					img.set_pixel(ox + xx2, oy + S - 2, line)
			var x0: int = 10
			var x1: int = 54
			var y0: int = 12
			var y1: int = 52
			if style == "glass":
				x0 = 2
				x1 = 62
				y0 = 3
				y1 = 58
			elif style == "apartment":
				x0 = 14
				x1 = 50
			var lit: bool = rng.randf() < 0.42
			var blind: float = rng.randf()
			var g_top: Color = Color("#5b86ad") if style != "glass" else Color("#6fa6c9")
			var g_bot: Color = Color("#24384d") if style != "glass" else Color("#2c4f6b")
			var warm: Color = Color("#ffd58a") if rng.randf() < 0.75 else Color("#cfe6ff")
			for y: int in range(y0, y1):
				var v: float = float(y - y0) / float(maxi(1, y1 - y0))
				for x: int in range(x0, x1):
					var c: Color = g_top.lerp(g_bot, v)
					# phan chieu cheo
					var dg: int = (x - x0) + (y - y0)
					if dg % 37 < 5:
						c = c.lerp(Color(1, 1, 1), 0.28)
					if blind < 0.3 and v < 0.35:
						c = Color("#d9d2c3").lerp(Color("#bfb6a4"), float(y % 3) / 3.0)
					elif blind > 0.85:
						c = c.lerp(Color("#e8b87a"), 0.35)
					img.set_pixel(ox + x, oy + y, c)
					if lit:
						emi.set_pixel(ox + x, oy + y, warm * (0.65 + 0.35 * (1.0 - v)))
			# khung cua so
			var fr: Color = Color("#e9edf1") if style != "glass" else Color("#9aa4ad")
			if style == "brick":
				fr = Color("#f4f1e8")
			for x3: int in range(x0 - 2, x1 + 2):
				for t: int in range(2):
					img.set_pixel(ox + x3, oy + y0 - 1 - t, fr)
					img.set_pixel(ox + x3, oy + y1 + t, fr)
			for y3: int in range(y0, y1):
				for t2: int in range(2):
					img.set_pixel(ox + x0 - 1 - t2, oy + y3, fr)
					img.set_pixel(ox + x1 + t2, oy + y3, fr)
			if style == "glass":
				for y4: int in range(y0, y1):
					img.set_pixel(ox + 32, oy + y4, fr)
			if style == "apartment":
				# bau cua so + ban cong nho
				for x5: int in range(x0 - 4, x1 + 4):
					for t3: int in range(3):
						img.set_pixel(ox + x5, oy + y1 + 2 + t3, Color("#9aa4ad"))
	img.generate_mipmaps()
	emi.generate_mipmaps()
	var out: Array = [ImageTexture.create_from_image(img), ImageTexture.create_from_image(emi)]
	_tex[style] = out
	return out


static func facade_mat(style: String, tint: String) -> StandardMaterial3D:
	var k: String = style + "|" + tint
	if _facade_mats.has(k):
		return _facade_mats[k]
	var tx: Array = _facade_tex(style)
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_texture = tx[0]
	m.albedo_color = Color(tint)
	m.roughness = 0.35 if style == "glass" else 0.8
	m.metallic_specular = 0.6 if style == "glass" else 0.3
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(1.0 / (CELL_W * TILE), 1.0 / (FLOOR_H * TILE), 1.0 / (CELL_W * TILE))
	m.emission_enabled = true
	m.emission_texture = tx[1]
	m.emission = Color(0, 0, 0)        # ADD operator: emission = texture only (lit windows)
	m.emission_energy_multiplier = 0.05
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_facade_mats[k] = m
	return m


## Khoi mat dung co cua so (khong mau tang tret) -> MeshInstance3D co meta city_windows (env_life bat den ban dem).
static func _facade(sb: RefCounted, r: Node3D, size: Vector3, center: Vector3, style: String, tint: String) -> MeshInstance3D:
	var mi: MeshInstance3D = sb._box(r, size, center, "#ffffff")
	mi.material_override = facade_mat(style, tint)
	mi.set_meta("city_windows", true)
	return mi


static func _roof(sb: RefCounted, r: Node3D, w: float, d: float, h: float, kind: String, rng: RandomNumberGenerator, trim: String) -> void:
	sb._box(r, Vector3(w + 0.3, 0.45, d + 0.3), Vector3(0, h + 0.22, d / 2.0), trim)
	sb._box(r, Vector3(w - 0.4, 0.05, d - 0.4), Vector3(0, h + 0.46, d / 2.0), "#8d969e", false)
	for sx: float in [-1.0, 1.0]:
		sb._box(r, Vector3(0.25, 0.7, d + 0.3), Vector3(sx * (w / 2.0 + 0.02), h + 0.6, d / 2.0), trim)
	for sz: float in [0.0, 1.0]:
		sb._box(r, Vector3(w + 0.3, 0.7, 0.25), Vector3(0, h + 0.6, sz * d), trim)
	match kind:
		"helipad":
			sb._cyl(r, minf(w, d) * 0.38, minf(w, d) * 0.38, 0.12, Vector3(0, h + 0.52, d / 2.0), "#3a3f46", 24)
			sb._box(r, Vector3(0.35, 0.02, 2.4), Vector3(-0.7, h + 0.6, d / 2.0), "#f2d27a", false)
			sb._box(r, Vector3(0.35, 0.02, 2.4), Vector3(0.7, h + 0.6, d / 2.0), "#f2d27a", false)
			sb._box(r, Vector3(1.4, 0.02, 0.35), Vector3(0, h + 0.6, d / 2.0), "#f2d27a", false)
		"water_tank":
			var tx: float = rng.randf_range(-w * 0.25, w * 0.25)
			for lx: float in [-0.7, 0.7]:
				for lz: float in [-0.7, 0.7]:
					sb._box(r, Vector3(0.12, 1.6, 0.12), Vector3(tx + lx, h + 1.25, d * 0.55 + lz), "#5a4a3a")
			sb._cyl(r, 1.1, 1.1, 2.0, Vector3(tx, h + 3.05, d * 0.55), "#8a6a48", 14)
			sb._cyl(r, 0.0, 1.2, 0.7, Vector3(tx, h + 4.4, d * 0.55), "#5a4a3a", 14)
		"antenna":
			sb._cyl(r, 0.06, 0.12, 7.0, Vector3(w * 0.2, h + 3.9, d * 0.5), "#c9c6bf", 8)
			var tip: MeshInstance3D = sb._sphere(r, 0.16, Vector3(w * 0.2, h + 7.5, d * 0.5), "#ff3b30")
			tip.material_override = sb._mat("#ff3b30", 0.4, 1.0, 1.5)
		"crown":
			sb._box(r, Vector3(w * 0.7, 2.4, d * 0.7), Vector3(0, h + 1.65, d / 2.0), trim)
			sb._box(r, Vector3(w * 0.45, 2.0, d * 0.45), Vector3(0, h + 3.85, d / 2.0), trim)
			sb._cyl(r, 0.05, 0.1, 4.0, Vector3(0, h + 6.8, d / 2.0), "#c9c6bf", 8)
	# may lanh / quat thong gio tren mai (moi nha)
	for i: int in range(2 + rng.randi() % 3):
		var ax: float = rng.randf_range(-w / 2.0 + 1.0, w / 2.0 - 1.0)
		var az: float = rng.randf_range(1.0, d - 1.0)
		sb._box(r, Vector3(1.0, 0.8, 1.0), Vector3(ax, h + 0.85, az), "#b9c2c9")
		sb._cyl(r, 0.32, 0.32, 0.05, Vector3(ax, h + 1.27, az), "#5a5f66", 12)


## Tang tret cua hang: tuong + kinh lon + cua + mai hien soc + bien hieu. Tra ve chieu cao tang tret.
static func _storefront(sb: RefCounted, r: Node3D, w: float, text: String, awn: String, rng: RandomNumberGenerator, base: String) -> float:
	var gh: float = 4.2
	sb._box(r, Vector3(w, gh, 0.25), Vector3(0, gh / 2.0, -0.05), base)
	var glass_w: float = w - 1.0
	sb._box(r, Vector3(glass_w, 2.5, 0.05), Vector3(0, 1.45, -0.2), "#cfe8f5").material_override = sb._mat("#9fcbe6", 0.08, 0.55)
	for i: int in range(int(glass_w / 1.6) + 1):
		var x: float = -glass_w / 2.0 + float(i) * glass_w / maxf(1.0, floor(glass_w / 1.6))
		sb._box(r, Vector3(0.08, 2.5, 0.1), Vector3(x, 1.45, -0.22), "#3a3f46")
	sb._box(r, Vector3(glass_w + 0.1, 0.1, 0.12), Vector3(0, 0.2, -0.22), "#3a3f46")
	sb._box(r, Vector3(glass_w + 0.1, 0.1, 0.12), Vector3(0, 2.72, -0.22), "#3a3f46")
	# cua ra vao giua
	sb._box(r, Vector3(1.5, 2.4, 0.07), Vector3(0, 1.2, -0.25), "#a8d4e8").material_override = sb._mat("#a8d4e8", 0.1, 0.7)
	sb._box(r, Vector3(0.05, 0.5, 0.06), Vector3(0.12, 1.15, -0.3), "#d0d0d0")
	sb._box(r, Vector3(0.05, 0.5, 0.06), Vector3(-0.12, 1.15, -0.3), "#d0d0d0")
	# hang trong tu kinh
	var goods: Array[String] = ["#e74c3c", "#3498db", "#f1c40f", "#2ecc71", "#9b59b6", "#e67e22"]
	for k: int in range(int(glass_w)):
		var gx: float = -glass_w / 2.0 + 0.5 + float(k)
		if absf(gx) < 1.0:
			continue
		sb._box(r, Vector3(0.45, 0.5 + rng.randf() * 0.5, 0.35), Vector3(gx, 0.5, 0.25), goods[rng.randi() % goods.size()], false)
	# mai hien soc
	var n: int = int(w)
	for i2: int in range(n):
		var aw: MeshInstance3D = sb._box(r, Vector3(w / float(n), 0.05, 1.4), Vector3(-w / 2.0 + (float(i2) + 0.5) * w / float(n), 3.05, -0.75), awn if i2 % 2 == 0 else "#ffffff")
		aw.rotation.x = -0.32
	sb._box(r, Vector3(w, 0.22, 0.04), Vector3(0, 2.8, -1.42), awn)
	# bien hieu
	if text != "":
		K2._sign(sb, r, text, Vector3(0, 3.75, -0.22), minf(w * 0.8, 9.0), 0.75, awn, "#ffffff", 72)
	return gh


static func _spot_front(sb: RefCounted, r: Node3D, spot_id: String, dz: float) -> void:
	if spot_id != "":
		sb._add_spot(spot_id, "door", sb._local_to_world(r, Vector3(0, 0, dz)), K2._rot(r) + 180.0, 3)


static func build(sb: RefCounted, r: Node3D, piece: String, col: String, text: String, spot_id: String, slot_id: String) -> bool:
	var rng: RandomNumberGenerator = sb.get("_rng")
	match piece:
		"city_tower":
			var floors: int = int(_p(sb, "floors", 8))
			var w: float = float(_p(sb, "w", 10.0))
			var d: float = float(_p(sb, "d", 10.0))
			var style: String = str(_p(sb, "style", "office"))
			var tint: String = col if col != "" else str(STYLE_WALL.get(style, "#ffffff"))
			var trim: String = str(_p(sb, "trim", "#5a5f66" if style == "glass" else "#8d969e"))
			var shop: bool = bool(_p(sb, "shop", text != ""))
			var h: float = float(floors) * FLOOR_H
			var base_h: float = 0.0
			if shop:
				var awn: String = str(_p(sb, "awning", AWNINGS[absi(text.hash()) % AWNINGS.size()]))
				base_h = _storefront(sb, r, w, text, awn, rng, str(_p(sb, "base", "#e9e3d8")))
				sb._box(r, Vector3(w, base_h, d - 0.3), Vector3(0, base_h / 2.0, d / 2.0 + 0.15), str(_p(sb, "base", "#e9e3d8")))
			var top: float = h
			var tier2: bool = floors >= 14 and bool(_p(sb, "setback", true))
			if tier2:
				top = h * 0.68
			_facade(sb, r, Vector3(w, top - base_h, d), Vector3(0, base_h + (top - base_h) / 2.0, d / 2.0), style, tint)
			# go tang / tru goc
			for sx: float in [-1.0, 1.0]:
				sb._box(r, Vector3(0.35, top - base_h, 0.35), Vector3(sx * (w / 2.0 - 0.05), base_h + (top - base_h) / 2.0, -0.05), trim)
			if base_h > 0.0:
				sb._box(r, Vector3(w + 0.2, 0.35, 0.35), Vector3(0, base_h + 0.05, -0.05), trim)
			if tier2:
				sb._box(r, Vector3(w + 0.3, 0.4, d + 0.3), Vector3(0, top + 0.2, d / 2.0), trim)
				var w2: float = w * 0.72
				var d2: float = d * 0.72
				_facade(sb, r, Vector3(w2, h - top, d2), Vector3(0, top + (h - top) / 2.0, d / 2.0), style, tint)
				var r2: Node3D = Node3D.new()
				r2.position = Vector3(0, 0, (d - d2) / 2.0)
				r.add_child(r2)
				_roof(sb, r2, w2, d2, h, str(_p(sb, "roof", "antenna")), rng, trim)
			else:
				_roof(sb, r, w, d, h, str(_p(sb, "roof", ["ac", "water_tank", "antenna", "helipad"][rng.randi() % 4])), rng, trim)
			# bang ten toa nha tren dinh mat tien
			var title: String = str(_p(sb, "title", ""))
			if title != "":
				var lb: Label3D = sb._label(r, title, Vector3(0, top - 1.2, -0.08), 160, str(_p(sb, "title_color", "#ffffff")))
				lb.rotation.y = PI
				lb.pixel_size = clampf(w * 0.8 / (float(title.length()) * 0.62 * 160.0), 0.004, 0.02)
				lb.outline_size = 12
				lb.outline_modulate = Color(0, 0, 0, 0.6)
			sb._add_obstacle(piece + "_" + str(r.get_index()), r, Vector3(0, h / 2.0, d / 2.0), Vector3(w, h, d))
			_spot_front(sb, r, spot_id, -1.1 if shop else -0.7)
		"city_police":
			var w3: float = 16.0
			var d3: float = 11.0
			var h3: float = 3.0 * FLOOR_H
			_facade(sb, r, Vector3(w3, h3, d3), Vector3(0, h3 / 2.0, d3 / 2.0), "concrete", col if col != "" else "#eef2f6")
			sb._box(r, Vector3(w3 + 0.1, 0.6, 0.3), Vector3(0, 3.4, -0.1), "#1f4e9c")
			K2._sign(sb, r, text if text != "" else "POLICE", Vector3(0, 7.2, -0.08), 7.0, 1.3, "#1f4e9c", "#ffffff", 96)
			sb._box(r, Vector3(5.0, 3.2, 0.2), Vector3(0, 1.6, -0.08), "#1f4e9c")
			sb._box(r, Vector3(2.0, 2.5, 0.08), Vector3(0, 1.25, -0.22), "#a8d4e8").material_override = sb._mat("#a8d4e8", 0.1, 0.7)
			sb._box(r, Vector3(6.0, 0.25, 3.0), Vector3(0, 3.4, -1.5), "#e9eef2")
			for px: float in [-2.7, 2.7]:
				sb._box(r, Vector3(0.3, 3.3, 0.3), Vector3(px, 1.65, -2.8), "#e9eef2")
			for bx: float in [-1.0, 1.0]:
				var bl: MeshInstance3D = sb._box(r, Vector3(0.35, 0.25, 0.25), Vector3(bx * 0.4, 3.7, -2.9), "#ff3b30" if bx < 0 else "#2e86ff")
				bl.material_override = sb._mat("#ff3b30" if bx < 0 else "#2e86ff", 0.4, 1.0, 1.2)
			sb._box(r, Vector3(3.2, 0.15, 1.5), Vector3(0, 0.075, -0.8), "#c8c2b8")
			# cot co
			sb._cyl(r, 0.06, 0.08, 7.5, Vector3(w3 / 2.0 + 1.5, 3.75, -1.5), "#d0d4d8", 8)
			sb._box(r, Vector3(0.02, 1.0, 1.6), Vector3(w3 / 2.0 + 1.5, 6.9, -0.7), "#d0322b")
			_roof(sb, r, w3, d3, h3, "antenna", rng, "#8d969e")
			sb._add_obstacle(piece + "_" + str(r.get_index()), r, Vector3(0, h3 / 2.0, d3 / 2.0), Vector3(w3, h3, d3))
			sb._add_obstacle(piece + "_porch_" + str(r.get_index()), r, Vector3(-2.7, 1.65, -2.8), Vector3(0.3, 3.3, 0.3))
			sb._add_obstacle(piece + "_porch2_" + str(r.get_index()), r, Vector3(2.7, 1.65, -2.8), Vector3(0.3, 3.3, 0.3))
			_spot_front(sb, r, spot_id, -1.6)
		"city_fire_station":
			var w4: float = 16.0
			var d4: float = 12.0
			var h4: float = 2.0 * FLOOR_H + 1.6
			_facade(sb, r, Vector3(w4, h4 - 5.0, d4), Vector3(0, 5.0 + (h4 - 5.0) / 2.0, d4 / 2.0), "brick", "#ffffff")
			sb._box(r, Vector3(w4, 5.0, d4), Vector3(0, 2.5, d4 / 2.0), "#a8432f")
			for gx: float in [-4.0, 4.0]:
				sb._box(r, Vector3(5.6, 4.3, 0.1), Vector3(gx, 2.15, -0.04), "#f4f1e8")
				sb._box(r, Vector3(5.0, 4.0, 0.1), Vector3(gx, 2.0, -0.08), "#2b2f36")
				for k2: int in range(4):
					sb._box(r, Vector3(4.8, 0.06, 0.04), Vector3(gx, 2.6 + float(k2) * 0.38, -0.14), "#d9d9d9")
				for k3: int in range(4):
					sb._box(r, Vector3(1.0, 0.5, 0.03), Vector3(gx - 1.6 + float(k3) * 1.07, 3.55, -0.15), "#9fcbe6")
			K2._sign(sb, r, text if text != "" else "FIRE STATION 1", Vector3(0, 5.6, -0.08), 8.0, 0.9, "#f4f1e8", "#a8432f", 96)
			sb._box(r, Vector3(1.4, 2.3, 0.08), Vector3(0, 1.15, -0.1), "#8a5a34")
			sb._box(r, Vector3(w4 + 0.3, 0.5, d4 + 0.3), Vector3(0, h4 + 0.25, d4 / 2.0), "#5a5f66")
			# thap tap luyen
			sb._box(r, Vector3(3.0, 5.0, 3.0), Vector3(w4 / 2.0 - 1.5, h4 + 2.5, d4 - 1.5), "#a8432f")
			var bell: MeshInstance3D = sb._sphere(r, 0.35, Vector3(w4 / 2.0 - 1.5, h4 + 5.4, d4 - 1.5), "#f2b51c")
			bell.scale = Vector3(1, 0.8, 1)
			sb._box(r, Vector3(10.6, 0.02, 7.0), Vector3(0, 0.012, -3.5), "#6a6d72", false)
			sb._add_obstacle(piece + "_" + str(r.get_index()), r, Vector3(0, h4 / 2.0, d4 / 2.0), Vector3(w4, h4, d4))
			_spot_front(sb, r, spot_id, -1.0)
		"city_skyline":
			# toa nha nen xa: chi mat dung + mai, khong vat can, khong spot
			var fl: int = int(_p(sb, "floors", 12))
			var ws: float = float(_p(sb, "w", 12.0))
			var ds: float = float(_p(sb, "d", 12.0))
			var st: String = str(_p(sb, "style", ["glass", "office", "concrete", "glass", "brick", "apartment"][rng.randi() % 6]))
			var hs: float = float(fl) * FLOOR_H
			_facade(sb, r, Vector3(ws, hs, ds), Vector3(0, hs / 2.0, ds / 2.0), st, col if col != "" else str(STYLE_WALL.get(st, "#ffffff")))
			sb._box(r, Vector3(ws + 0.4, 0.6, ds + 0.4), Vector3(0, hs + 0.3, ds / 2.0), "#5a5f66")
			if fl > 18 and rng.randf() < 0.6:
				_facade(sb, r, Vector3(ws * 0.6, 3.0 * FLOOR_H, ds * 0.6), Vector3(0, hs + 1.5 * FLOOR_H, ds / 2.0), st, col if col != "" else str(STYLE_WALL.get(st, "#ffffff")))
				var tp: MeshInstance3D = sb._sphere(r, 0.25, Vector3(0, hs + 3.0 * FLOOR_H + 2.5, ds / 2.0), "#ff3b30")
				tp.material_override = sb._mat("#ff3b30", 0.4, 1.0, 1.5)
				sb._cyl(r, 0.08, 0.15, 5.0, Vector3(0, hs + 3.0 * FLOOR_H + 0.1, ds / 2.0), "#c9c6bf", 6)
		"city_billboard":
			var on_roof: float = float(_p(sb, "lift", 0.0))
			var bw: float = float(_p(sb, "w", 8.0))
			if on_roof <= 0.0:
				sb._cyl(r, 0.25, 0.3, 6.0, Vector3(0, 3.0, 0.4), "#7a828a", 10)
				on_roof = 6.0
			else:
				for lx2: float in [-bw * 0.3, bw * 0.3]:
					sb._box(r, Vector3(0.2, 1.5, 0.2), Vector3(lx2, on_roof + 0.75, 0.4), "#7a828a")
				on_roof += 1.5
			var bcol: String = col if col != "" else AWNINGS[absi(text.hash()) % AWNINGS.size()]
			sb._box(r, Vector3(bw + 0.3, 3.3, 0.3), Vector3(0, on_roof + 1.6, 0.4), "#3a3f46")
			K2._sign(sb, r, text if text != "" else "BLOCKVILLE", Vector3(0, on_roof + 1.6, 0.2), bw, 3.0, bcol, "#ffffff", 128)
			if float(_p(sb, "lift", 0.0)) <= 0.0:
				sb._add_obstacle(piece + "_" + str(r.get_index()), r, Vector3(0, 1.5, 0.4), Vector3(0.6, 3.0, 0.6))
		"city_lamp":
			sb._cyl(r, 0.08, 0.12, 5.5, Vector3(0, 2.75, 0), "#2f3a45", 8)
			for sxl: float in [-1.0, 1.0]:
				sb._box(r, Vector3(1.2, 0.08, 0.12), Vector3(sxl * 0.6, 5.4, 0), "#2f3a45")
				var lamp: MeshInstance3D = sb._box(r, Vector3(0.45, 0.12, 0.28), Vector3(sxl * 1.1, 5.3, 0), "#fff1c4", false)
				lamp.material_override = sb._mat("#fff1c4", 0.4, 1.0, 1.2)
			sb._add_obstacle(piece + "_" + str(r.get_index()), r, Vector3(0, 1.5, 0), Vector3(0.3, 3.0, 0.3))
		"city_tree_planter":
			sb._box(r, Vector3(1.4, 0.45, 1.4), Vector3(0, 0.225, 0), "#9b9a96")
			sb._box(r, Vector3(1.2, 0.04, 1.2), Vector3(0, 0.46, 0), "#5a4030", false)
			sb._cyl(r, 0.1, 0.14, 2.6, Vector3(0, 1.6, 0), "#7a5233", 8)
			var cc: String = col if col != "" else ["#4f9a45", "#5bb04f", "#3e8a4e"][rng.randi() % 3]
			sb._sphere(r, 1.15, Vector3(0, 3.3, 0), cc)
			sb._sphere(r, 0.8, Vector3(0.55, 3.0, 0.3), "#5bb04f")
			sb._sphere(r, 0.75, Vector3(-0.5, 3.5, -0.25), "#4a9440")
			sb._add_obstacle(piece + "_" + str(r.get_index()), r, Vector3(0, 0.9, 0), Vector3(1.4, 1.8, 1.4))
		"city_kiosk":
			# quay cafe / kem / hot dog nho tren via he (co spot nguoi ban o sau)
			var kc: String = col if col != "" else "#e2733a"
			sb._box(r, Vector3(2.4, 1.1, 1.4), Vector3(0, 0.55, 0), kc)
			sb._box(r, Vector3(2.5, 0.06, 1.5), Vector3(0, 1.13, 0), "#f4f1e8")
			for kx: float in [-1.1, 1.1]:
				sb._box(r, Vector3(0.08, 1.2, 0.08), Vector3(kx, 1.75, 0.6), "#d0d4d8")
			var roof2: MeshInstance3D = sb._box(r, Vector3(2.8, 0.08, 1.9), Vector3(0, 2.4, 0.1), kc)
			roof2.rotation.x = -0.15
			K2._sign(sb, r, text if text != "" else "COFFEE", Vector3(0, 2.15, -0.7), 2.0, 0.4, "#ffffff", kc, 48)
			sb._cyl(r, 0.12, 0.1, 0.25, Vector3(-0.6, 1.28, -0.2), "#ffffff", 10)
			sb._cyl(r, 0.12, 0.1, 0.25, Vector3(-0.3, 1.28, -0.2), "#ffffff", 10)
			sb._add_obstacle(piece + "_" + str(r.get_index()), r, Vector3(0, 0.6, 0.1), Vector3(2.5, 1.2, 1.6))
			_spot_front(sb, r, spot_id, -1.2)
			if slot_id != "":
				sb._add_slot(slot_id, sb._local_to_world(r, Vector3(0.5, 1.17, -0.3)), ["small", "food", "drink"])
		"city_newsstand":
			sb._box(r, Vector3(1.6, 2.2, 1.2), Vector3(0, 1.1, 0.2), col if col != "" else "#1f7a3a")
			sb._box(r, Vector3(1.7, 0.1, 1.4), Vector3(0, 2.25, 0.1), "#145a2a")
			for k4: int in range(6):
				sb._box(r, Vector3(0.22, 0.3, 0.02), Vector3(-0.6 + float(k4 % 3) * 0.6, 1.0 + float(k4 / 3) * 0.4, -0.41), ["#e74c3c", "#3498db", "#f1c40f"][k4 % 3], false)
			K2._sign(sb, r, text if text != "" else "NEWS", Vector3(0, 1.95, -0.42), 1.4, 0.3, "#ffffff", "#1f7a3a", 40)
			sb._add_obstacle(piece + "_" + str(r.get_index()), r, Vector3(0, 1.1, 0.2), Vector3(1.6, 2.2, 1.2))
		"city_bike_rack":
			for k5: int in range(4):
				var hoop: MeshInstance3D = sb._cyl(r, 0.35, 0.35, 0.04, Vector3(-0.9 + float(k5) * 0.6, 0.45, 0), "#9aa4ad", 12)
				hoop.rotation.x = PI / 2.0
			sb._box(r, Vector3(2.2, 0.05, 0.05), Vector3(0, 0.05, 0), "#9aa4ad")
			var bike: Node3D = null
			if PB.all_models().has("bicycle"):
				bike = PB.build("bicycle", "#d0322b")
				bike.position = Vector3(-0.6, 0, 0.0)
				bike.rotation.y = PI / 2.0
				r.add_child(bike)
			sb._add_obstacle(piece + "_" + str(r.get_index()), r, Vector3(0, 0.45, 0), Vector3(2.2, 0.9, 0.6))
		"city_parking":
			# bai do xe: vach ke + xe dau (xe la vat can rieng)
			var nslots: int = int(_p(sb, "slots", 6))
			sb._box(r, Vector3(float(nslots) * 2.8 + 0.4, 0.02, 6.0), Vector3(0, 0.012, 0), "#4a4d52", false)
			for k6: int in range(nslots + 1):
				sb._box(r, Vector3(0.12, 0.022, 5.0), Vector3(-float(nslots) * 1.4 + float(k6) * 2.8, 0.02, 0.4), "#f2f2e8", false)
			var cars: Array = _p(sb, "cars", [])
			var models: Array[String] = ["car_sedan", "taxi", "pickup", "car_sedan", "police_car"]
			for k7: int in range(nslots):
				var take: bool = cars.is_empty() and rng.randf() < 0.6
				var model: String = models[rng.randi() % 4]
				if not cars.is_empty() and k7 < cars.size() and str(cars[k7]) != "":
					take = true
					model = str(cars[k7])
				if not take or not PB.all_models().has(model):
					continue
				var car: Node3D = PB.build(model, ["", "#2e86c1", "#27ae60", "#ffffff", "#f2b51c"][rng.randi() % 5])
				car.name = "Still"
				car.position = Vector3(-float(nslots) * 1.4 + 1.4 + float(k7) * 2.8, 0, 0.5)
				r.add_child(car)
				sb._add_obstacle(piece + "_car%d_%d" % [k7, r.get_index()], r, car.position + Vector3(0, 0.75, 0), Vector3(2.0, 1.5, 4.4))
		_:
			return false
	return true
