extends RefCounted
## RC29 kit "oldtown_v1": thi tran co kieu trung co cho truyen kinh di "In This Town".
## Nha khung go (tang tret da, tang tren vua trang + dam go toi), mai doc, ong khoi, cua so sang den ban dem,
## thap dong ho giua quang truong, nha nguyen co gac chuong, tuong thanh + cong, nghia dia, cay chet, xe go, sap cho.
## Quy uoc nhu kit_v7: mat truoc huong -Z cuc bo, than nha tu z = 0 toi z = d. Tham so them doc tu sb.cur_item.

const K2: GDScript = preload("res://scripts/set/kit_v2.gd")
const SELF_OBST: Array[String] = ["ot_house", "ot_clock_tower", "ot_chapel", "ot_wall", "ot_gate", "ot_market_stall", "ot_dead_tree",
	"ot_cart", "ot_gravestone", "ot_iron_fence", "ot_statue_base", "ot_signpost", "ot_hay", "ot_barrel"]
const BEAM: String = "#3a281c"
const STONE: String = "#8a8379"
const STONE_DARK: String = "#6c665e"

static var _win_mat: StandardMaterial3D
static var _win_dark: StandardMaterial3D


static func _p(sb: RefCounted, k: String, d: Variant) -> Variant:
	var it: Dictionary = sb.get("cur_item") if sb.get("cur_item") != null else {}
	return it.get(k, d)


## Kinh cua so am: sang len ban dem (env_life dieu khien qua meta city_windows)
static func _window_mat(lit: bool) -> StandardMaterial3D:
	if lit and _win_mat != null:
		return _win_mat
	if not lit and _win_dark != null:
		return _win_dark
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color("#2d3440") if lit else Color("#1f242c")
	m.roughness = 0.3
	m.metallic_specular = 0.6
	if lit:
		m.emission_enabled = true
		m.emission = Color("#ffb45a")
		m.emission_energy_multiplier = 0.05
		_win_mat = m
	else:
		_win_dark = m
	return m


static func _window(sb: RefCounted, r: Node3D, x: float, y: float, z: float, w: float, h: float, lit: bool) -> void:
	sb._box(r, Vector3(w + 0.16, h + 0.16, 0.08), Vector3(x, y, z), BEAM)
	var g: MeshInstance3D = sb._box(r, Vector3(w, h, 0.05), Vector3(x, y, z - 0.03), "#2d3440", false)
	g.material_override = _window_mat(lit)
	if lit:
		g.set_meta("city_windows", true)
	sb._box(r, Vector3(0.05, h, 0.06), Vector3(x, y, z - 0.05), BEAM)
	sb._box(r, Vector3(w, 0.05, 0.06), Vector3(x, y, z - 0.05), BEAM)
	sb._box(r, Vector3(w + 0.3, 0.08, 0.18), Vector3(x, y - h / 2.0 - 0.08, z - 0.06), STONE_DARK)


## Mai hai mai doc, nep chay doc theo truc X (song song mat tien)
static func _gable_roof(sb: RefCounted, r: Node3D, w: float, d: float, h: float, rise: float, col: String) -> void:
	var half: float = d / 2.0 + 0.45
	var slope: float = sqrt(half * half + rise * rise)
	var ang: float = atan2(rise, half)
	for s: float in [-1.0, 1.0]:
		var p: MeshInstance3D = sb._box(r, Vector3(w + 0.7, 0.22, slope), Vector3(0, h + rise / 2.0, d / 2.0 + s * half / 2.0), col)
		p.rotation.x = s * ang
	# dau hoi tam giac (xep bac)
	var steps: int = 6
	for i: int in range(steps):
		var t: float = float(i) / float(steps)
		var hw: float = d * (1.0 - t) / 2.0
		for sx: float in [-1.0, 1.0]:
			sb._box(r, Vector3(0.1, rise / float(steps), hw * 2.0), Vector3(sx * (w / 2.0 - 0.02), h + rise * (t + 0.5 / float(steps)), d / 2.0), "#e2d6bb")
	sb._box(r, Vector3(w + 0.8, 0.18, 0.3), Vector3(0, h + rise + 0.05, d / 2.0), "#2b1f18")


static func build(sb: RefCounted, r: Node3D, piece: String, col: String, text: String, spot_id: String, slot_id: String) -> bool:
	var rng: RandomNumberGenerator = sb.get("_rng")
	var oid: String = piece + "_" + str(r.get_index())
	match piece:
		"ot_house":
			var w: float = float(_p(sb, "w", 8.0))
			var d: float = float(_p(sb, "d", 7.0))
			var plaster: String = col if col != "" else ["#e6dcc2", "#d9cdb0", "#e8d9c4", "#cfc3a8"][rng.randi() % 4]
			var roofc: String = str(_p(sb, "roof", ["#5a2e24", "#3f4650", "#4a3326", "#5b3a2a"][rng.randi() % 4]))
			var lean: float = float(_p(sb, "lean", rng.randf_range(-0.03, 0.03)))
			var h1: float = 3.2
			var h2: float = 3.0
			var body: Node3D = Node3D.new()
			body.rotation.z = lean
			r.add_child(body)
			sb._box(body, Vector3(w, h1, d), Vector3(0, h1 / 2.0, d / 2.0), STONE)
			# da xep o tang tret
			for k: int in range(int(w / 1.1)):
				for row: int in range(3):
					var sx0: float = -w / 2.0 + 0.55 + float(k) * 1.1 + (0.55 if row % 2 == 1 else 0.0)
					if sx0 < w / 2.0 - 0.3:
						sb._box(body, Vector3(1.0, 0.04, 0.04), Vector3(sx0, 0.55 + row * 0.95, -0.02), STONE_DARK, false)
			sb._box(body, Vector3(w + 0.3, h2, d + 0.3), Vector3(0, h1 + h2 / 2.0, d / 2.0), plaster)
			# khung go: cot doc, xa ngang, giang cheo
			var nb: int = int(w / 2.0)
			for i: int in range(nb + 1):
				var x: float = -w / 2.0 - 0.15 + float(i) * (w + 0.3) / float(nb)
				sb._box(body, Vector3(0.18, h2, 0.08), Vector3(x, h1 + h2 / 2.0, -0.18), BEAM)
			for yy: float in [h1 + 0.1, h1 + h2 - 0.1]:
				sb._box(body, Vector3(w + 0.4, 0.2, 0.1), Vector3(0, yy, -0.19), BEAM)
			for i2: int in range(nb):
				if i2 % 2 == 0:
					var x0: float = -w / 2.0 - 0.15 + (float(i2) + 0.5) * (w + 0.3) / float(nb)
					var br: MeshInstance3D = sb._box(body, Vector3(0.14, h2 * 1.05, 0.06), Vector3(x0, h1 + h2 / 2.0, -0.2), BEAM)
					br.rotation.z = 0.55 if i2 % 4 == 0 else -0.55
			for sx: float in [-1.0, 1.0]:
				sb._box(body, Vector3(0.1, h2, d + 0.3), Vector3(sx * (w / 2.0 + 0.16), h1 + h2 / 2.0, d / 2.0), BEAM)
			# cua go + mai che cua
			var door_x: float = float(_p(sb, "door_x", 0.0))
			sb._box(body, Vector3(1.4, 2.3, 0.1), Vector3(door_x, 1.15, -0.03), "#4a3020")
			for pl: int in range(4):
				sb._box(body, Vector3(0.03, 2.2, 0.03), Vector3(door_x - 0.5 + pl * 0.33, 1.15, -0.09), "#2b1d14")
			sb._box(body, Vector3(0.12, 0.12, 0.08), Vector3(door_x + 0.45, 1.15, -0.12), "#b99545")
			sb._box(body, Vector3(1.9, 0.18, 0.9), Vector3(door_x, 2.55, -0.45), BEAM)
			# cua so
			var lit_p: float = float(_p(sb, "lit", 0.65))
			var wx: Array = []
			var nwin: int = maxi(1, int((w - 1.0) / 2.6))
			for j: int in range(nwin):
				wx.append(-w / 2.0 + (float(j) + 0.5) * w / float(nwin))
			for x2: float in wx:
				if absf(x2 - door_x) > 1.3:
					_window(sb, body, x2, 1.7, -0.06, 1.0, 1.1, rng.randf() < lit_p)
				_window(sb, body, x2, h1 + 1.5, -0.24, 0.9, 1.1, rng.randf() < lit_p)
			# cua so mat sau / hong de nhin tu goc nao cung co nha
			for x3: float in wx:
				_window(sb, body, x3, h1 + 1.5, d + 0.24, 0.9, 1.1, rng.randf() < lit_p * 0.6)
			_gable_roof(sb, body, w + 0.3, d + 0.3, h1 + h2, float(_p(sb, "rise", 2.6)), roofc)
			# ong khoi
			var cx: float = w * (0.28 if rng.randf() < 0.5 else -0.28)
			sb._box(body, Vector3(0.8, 2.6, 0.8), Vector3(cx, h1 + h2 + 1.9, d * 0.65), STONE_DARK)
			sb._box(body, Vector3(1.0, 0.2, 1.0), Vector3(cx, h1 + h2 + 3.25, d * 0.65), "#4a453f")
			# bang hieu treo
			if text != "":
				sb._box(body, Vector3(0.08, 0.08, 1.2), Vector3(door_x + 1.6, 2.9, -0.6), "#1d1a18")
				var board: MeshInstance3D = sb._box(body, Vector3(1.9, 0.75, 0.07), Vector3(door_x + 1.6, 2.35, -1.05), "#6b4a2c")
				board.rotation.y = PI / 2.0
				for side: float in [-1.0, 1.0]:
					var lb: Label3D = sb._label(body, text, Vector3(door_x + 1.6 + side * 0.045, 2.35, -1.05), 64, "#f1dfb2")
					lb.rotation.y = side * PI / 2.0
					lb.pixel_size = clampf(1.7 / (float(text.length()) * 0.62 * 64.0), 0.003, 0.01)
					lb.outline_size = 6
					lb.outline_modulate = Color(0.15, 0.08, 0.04)
			sb._add_obstacle(oid, r, Vector3(0, (h1 + h2) / 2.0, d / 2.0), Vector3(w + 0.4, h1 + h2, d + 0.4))
			if spot_id != "":
				sb._add_spot(spot_id, "door", sb._local_to_world(r, Vector3(door_x, 0, -1.3)), K2._rot(r) + 180.0, 3)
		"ot_clock_tower":
			var tw: float = 5.0
			var th: float = float(_p(sb, "h", 17.0))
			sb._box(r, Vector3(tw + 1.0, 1.2, tw + 1.0), Vector3(0, 0.6, tw / 2.0), STONE_DARK)
			sb._box(r, Vector3(tw, th, tw), Vector3(0, th / 2.0, tw / 2.0), "#9a9286")
			for sx: float in [-1.0, 1.0]:
				for sz: float in [0.0, 1.0]:
					sb._box(r, Vector3(0.6, th, 0.6), Vector3(sx * tw / 2.0, th / 2.0, sz * tw), STONE_DARK)
			for yb: float in [5.0, 10.0]:
				sb._box(r, Vector3(tw + 0.3, 0.3, tw + 0.3), Vector3(0, yb, tw / 2.0), STONE_DARK)
			# cua vom
			sb._box(r, Vector3(1.8, 3.0, 0.12), Vector3(0, 1.5 + 1.2 - 1.2, -0.04), "#3b2a1e")
			sb._cyl(r, 0.9, 0.9, 0.12, Vector3(0, 3.0, -0.04), "#3b2a1e", 16).rotation.x = PI / 2.0
			# mat dong ho 4 phia
			var face_y: float = th - 3.2
			for k2: int in range(4):
				var a: float = float(k2) * PI / 2.0
				var fn: Node3D = Node3D.new()
				fn.position = Vector3(0, face_y, tw / 2.0)
				fn.rotation.y = a
				r.add_child(fn)
				var disc: MeshInstance3D = sb._cyl(fn, 1.6, 1.6, 0.1, Vector3(0, 0, -tw / 2.0 - 0.06), "#ece3cc", 28)
				disc.rotation.x = PI / 2.0
				var rim: MeshInstance3D = sb._cyl(fn, 1.75, 1.75, 0.06, Vector3(0, 0, -tw / 2.0 - 0.02), "#2b2420", 28)
				rim.rotation.x = PI / 2.0
				for hh: int in range(12):
					var ha: float = float(hh) / 12.0 * TAU
					sb._box(fn, Vector3(0.1, 0.28, 0.04), Vector3(sin(ha) * 1.3, cos(ha) * 1.3, -tw / 2.0 - 0.13), "#2b2420", false).rotation.z = -ha
				var hand1: MeshInstance3D = sb._box(fn, Vector3(0.12, 1.1, 0.04), Vector3(0.18, 0.42, -tw / 2.0 - 0.15), "#1a1614", false)
				hand1.rotation.z = -0.42
				var hand2: MeshInstance3D = sb._box(fn, Vector3(0.1, 0.75, 0.04), Vector3(-0.26, 0.2, -tw / 2.0 - 0.16), "#1a1614", false)
				hand2.rotation.z = 1.15
				var ctr: MeshInstance3D = sb._cyl(fn, 0.12, 0.12, 0.06, Vector3(0, 0, -tw / 2.0 - 0.17), "#1a1614", 10)
				ctr.rotation.x = PI / 2.0
			# gac chuong mo + chuong
			sb._box(r, Vector3(tw + 0.4, 0.4, tw + 0.4), Vector3(0, th + 0.2, tw / 2.0), STONE_DARK)
			for sx2: float in [-1.0, 1.0]:
				for sz2: float in [0.0, 1.0]:
					sb._box(r, Vector3(0.6, 3.0, 0.6), Vector3(sx2 * (tw / 2.0 - 0.1), th + 1.9, sz2 * tw + (0.1 if sz2 < 0.5 else -0.1)), "#9a9286")
			sb._cyl(r, 0.35, 1.0, 1.3, Vector3(0, th + 2.2, tw / 2.0), "#a9813a", 16)
			sb._box(r, Vector3(tw + 0.6, 0.35, tw + 0.6), Vector3(0, th + 3.5, tw / 2.0), STONE_DARK)
			var spire: MeshInstance3D = sb._cyl(r, 0.0, (tw + 0.6) * 0.72, 6.0, Vector3(0, th + 6.6, tw / 2.0), "#3b414b", 4)
			spire.rotation.y = PI / 4.0
			sb._cyl(r, 0.05, 0.05, 1.6, Vector3(0, th + 10.2, tw / 2.0), "#2b2420", 6)
			sb._add_obstacle(oid, r, Vector3(0, th / 2.0, tw / 2.0), Vector3(tw + 1.0, th, tw + 1.0))
			if spot_id != "":
				sb._add_spot(spot_id, "door", sb._local_to_world(r, Vector3(0, 0, -1.4)), K2._rot(r) + 180.0, 3)
		"ot_chapel":
			var cw: float = 7.0
			var cd: float = 11.0
			var ch: float = 6.0
			sb._box(r, Vector3(cw, ch, cd), Vector3(0, ch / 2.0, cd / 2.0), "#a39b8f")
			for sx3: float in [-1.0, 1.0]:
				for i3: int in range(4):
					sb._box(r, Vector3(0.5, ch, 0.5), Vector3(sx3 * (cw / 2.0), ch / 2.0, 0.5 + i3 * 3.3), STONE_DARK)
				for i4: int in range(3):
					var gw: MeshInstance3D = sb._box(r, Vector3(0.1, 2.6, 0.9), Vector3(sx3 * (cw / 2.0 + 0.02), 3.2, 2.2 + i4 * 3.3), "#2d3440", false)
					gw.material_override = _window_mat(true)
					gw.set_meta("city_windows", true)
			_gable_roof(sb, r, cw, cd, ch, 3.6, "#3b414b")
			sb._box(r, Vector3(1.8, 3.0, 0.12), Vector3(0, 1.5, -0.04), "#3b2a1e")
			sb._cyl(r, 0.9, 0.9, 0.12, Vector3(0, 3.0, -0.04), "#3b2a1e", 16).rotation.x = PI / 2.0
			var rose: MeshInstance3D = sb._cyl(r, 0.9, 0.9, 0.08, Vector3(0, 4.8, -0.05), "#2d3440", 16)
			rose.rotation.x = PI / 2.0
			rose.material_override = _window_mat(true)
			rose.set_meta("city_windows", true)
			# thap chuong nho phia truoc
			sb._box(r, Vector3(2.4, 3.2, 2.4), Vector3(0, ch + 3.6 + 1.6, 1.2), "#a39b8f")
			var sp2: MeshInstance3D = sb._cyl(r, 0.0, 1.9, 3.2, Vector3(0, ch + 3.6 + 4.8, 1.2), "#3b414b", 4)
			sp2.rotation.y = PI / 4.0
			sb._box(r, Vector3(0.12, 1.2, 0.12), Vector3(0, ch + 3.6 + 7.0, 1.2), "#2b2420")
			sb._box(r, Vector3(0.7, 0.12, 0.12), Vector3(0, ch + 3.6 + 7.2, 1.2), "#2b2420")
			sb._add_obstacle(oid, r, Vector3(0, ch / 2.0, cd / 2.0), Vector3(cw + 0.5, ch, cd))
			if spot_id != "":
				sb._add_spot(spot_id, "door", sb._local_to_world(r, Vector3(0, 0, -1.4)), K2._rot(r) + 180.0, 3)
		"ot_wall":
			var ln: float = float(_p(sb, "w", 12.0))
			var wh: float = 4.2
			sb._box(r, Vector3(ln, wh, 1.4), Vector3(0, wh / 2.0, 0), "#7f786e")
			var nm: int = int(ln / 1.2)
			for i5: int in range(nm):
				if i5 % 2 == 0:
					sb._box(r, Vector3(0.7, 0.7, 1.5), Vector3(-ln / 2.0 + 0.35 + i5 * 1.2, wh + 0.35, 0), "#7f786e")
			for k3: int in range(int(ln / 1.6)):
				sb._box(r, Vector3(1.4, 0.05, 0.05), Vector3(-ln / 2.0 + 0.8 + k3 * 1.6, 1.4 + (k3 % 3) * 0.9, -0.72), STONE_DARK, false)
			sb._add_obstacle(oid, r, Vector3(0, wh / 2.0, 0), Vector3(ln, wh, 1.4))
		"ot_gate":
			for sx4: float in [-1.0, 1.0]:
				sb._box(r, Vector3(3.0, 8.0, 3.0), Vector3(sx4 * 3.6, 4.0, 0), "#857e73")
				var tr: MeshInstance3D = sb._cyl(r, 0.0, 2.4, 2.4, Vector3(sx4 * 3.6, 9.2, 0), "#3b414b", 4)
				tr.rotation.y = PI / 4.0
				sb._add_obstacle(oid + ("_l" if sx4 < 0 else "_r"), r, Vector3(sx4 * 3.6, 4.0, 0), Vector3(3.0, 8.0, 3.0))
			sb._box(r, Vector3(4.6, 1.6, 1.6), Vector3(0, 6.2, 0), "#857e73")
			sb._box(r, Vector3(4.2, 0.18, 0.3), Vector3(0, 5.3, -0.7), STONE_DARK)
			if text != "":
				var gl: Label3D = sb._label(r, text, Vector3(0, 6.2, -0.82), 72, "#e8dcc0")
				gl.rotation.y = PI
				gl.pixel_size = clampf(4.0 / (float(text.length()) * 0.62 * 72.0), 0.004, 0.012)
				gl.outline_size = 6
			# canh cong go mo
			for sx5: float in [-1.0, 1.0]:
				var leaf: MeshInstance3D = sb._box(r, Vector3(2.0, 4.6, 0.15), Vector3(sx5 * 2.6, 2.3, -1.2), "#4a3020")
				leaf.rotation.y = sx5 * 1.2
			if spot_id != "":
				sb._add_spot(spot_id, "stand", sb._local_to_world(r, Vector3(0, 0, -2.2)), K2._rot(r) + 180.0, 3)
		"ot_market_stall":
			var aw: String = col if col != "" else ["#8e2b2b", "#2b5d8e", "#6b7a2b"][rng.randi() % 3]
			sb._box(r, Vector3(3.2, 1.0, 1.2), Vector3(0, 0.5, 0), "#6b4a2c")
			for sx6: float in [-1.5, 1.5]:
				for sz6: float in [-0.5, 0.5]:
					sb._box(r, Vector3(0.12, 2.4, 0.12), Vector3(sx6, 1.2, sz6), "#4a3020")
			var cn: MeshInstance3D = sb._box(r, Vector3(3.6, 0.1, 1.8), Vector3(0, 2.45, -0.1), aw)
			cn.rotation.x = -0.18
			for i6: int in range(5):
				sb._sphere(r, 0.16, Vector3(-1.1 + i6 * 0.55, 1.12, -0.2), "#c98a3e")
			if text != "":
				var sl: Label3D = sb._label(r, text, Vector3(0, 1.95, -0.75), 64, "#f1dfb2")
				sl.rotation.y = PI
				sl.pixel_size = clampf(2.8 / (float(text.length()) * 0.62 * 64.0), 0.003, 0.009)
				sl.outline_size = 6
			sb._add_obstacle(oid, r, Vector3(0, 0.6, 0), Vector3(3.3, 1.2, 1.3))
			if spot_id != "":
				sb._add_spot(spot_id, "stand", sb._local_to_world(r, Vector3(0, 0, -1.3)), K2._rot(r) + 180.0, 2)
		"ot_dead_tree":
			var sc2: float = float(_p(sb, "s", rng.randf_range(0.85, 1.25)))
			sb._cyl(r, 0.18 * sc2, 0.32 * sc2, 4.2 * sc2, Vector3(0, 2.1 * sc2, 0), "#3a2f28", 8)
			for b: int in range(6):
				var by: float = (2.2 + float(b) * 0.45) * sc2
				var ba: float = float(b) * 2.1 + rng.randf() * 0.5
				var ln2: float = (1.8 - float(b) * 0.18) * sc2
				var brn: Node3D = Node3D.new()
				brn.position = Vector3(0, by, 0)
				brn.rotation = Vector3(0, ba, 0.9 + rng.randf() * 0.3)
				r.add_child(brn)
				sb._cyl(brn, 0.04 * sc2, 0.1 * sc2, ln2, Vector3(0, ln2 / 2.0, 0), "#3a2f28", 6)
				var twig: MeshInstance3D = sb._cyl(brn, 0.02, 0.05, ln2 * 0.5, Vector3(0.2, ln2 * 0.9, 0), "#3a2f28", 5)
				twig.rotation.z = -0.7
			sb._add_obstacle(oid, r, Vector3(0, 1.0, 0), Vector3(0.7 * sc2, 2.0, 0.7 * sc2))
		"ot_gravestone":
			var kind: int = rng.randi() % 3
			var gc: String = ["#8d8a84", "#7a7770", "#9b968c"][rng.randi() % 3]
			var tilt: Node3D = Node3D.new()
			tilt.rotation = Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.1, 0.1))
			r.add_child(tilt)
			if kind == 0:
				sb._box(tilt, Vector3(0.8, 1.1, 0.2), Vector3(0, 0.55, 0), gc)
				sb._cyl(tilt, 0.4, 0.4, 0.2, Vector3(0, 1.1, 0), gc, 14).rotation.x = PI / 2.0
			elif kind == 1:
				sb._box(tilt, Vector3(0.2, 1.5, 0.2), Vector3(0, 0.75, 0), gc)
				sb._box(tilt, Vector3(0.8, 0.2, 0.2), Vector3(0, 1.1, 0), gc)
			else:
				sb._box(tilt, Vector3(0.9, 0.8, 0.25), Vector3(0, 0.4, 0), gc)
			sb._box(r, Vector3(0.9, 0.06, 1.7), Vector3(0, 0.03, 1.0), "#5d5248", false)
			sb._add_obstacle(oid, r, Vector3(0, 0.6, 0), Vector3(0.9, 1.2, 0.3))
		"ot_iron_fence":
			var fl: float = float(_p(sb, "w", 8.0))
			for i7: int in range(int(fl / 0.3)):
				sb._box(r, Vector3(0.05, 1.5, 0.05), Vector3(-fl / 2.0 + i7 * 0.3, 0.75, 0), "#1c1c20")
				sb._box(r, Vector3(0.09, 0.12, 0.09), Vector3(-fl / 2.0 + i7 * 0.3, 1.55, 0), "#1c1c20")
			for fy: float in [0.2, 1.3]:
				sb._box(r, Vector3(fl, 0.06, 0.06), Vector3(0, fy, 0), "#1c1c20")
			sb._add_obstacle(oid, r, Vector3(0, 0.75, 0), Vector3(fl, 1.5, 0.15))
		"ot_statue_base":
			sb._cyl(r, 1.0, 1.15, 0.12, Vector3(0, 0.06, 0), "#6f6a63", 20)
			sb._cyl(r, 1.3, 1.3, 0.04, Vector3(0, 0.02, 0), "#5e5a54", 20)
			if spot_id != "":
				sb._add_spot(spot_id, "stand", sb._local_to_world(r, Vector3(0, 0, 0)), K2._rot(r) + 180.0, 1)
		"ot_cart":
			sb._box(r, Vector3(1.6, 0.5, 2.4), Vector3(0, 0.9, 0), "#7a5532")
			for sx7: float in [-1.0, 1.0]:
				sb._box(r, Vector3(0.08, 0.5, 2.4), Vector3(sx7 * 0.8, 1.3, 0), "#6b4a2c")
				var wh2: MeshInstance3D = sb._cyl(r, 0.55, 0.55, 0.12, Vector3(sx7 * 0.92, 0.55, 0.3), "#4a3020", 12)
				wh2.rotation.z = PI / 2.0
			sb._box(r, Vector3(0.1, 0.1, 1.6), Vector3(-0.25, 0.7, -1.9), "#6b4a2c")
			sb._box(r, Vector3(0.1, 0.1, 1.6), Vector3(0.25, 0.7, -1.9), "#6b4a2c")
			sb._box(r, Vector3(1.4, 0.4, 1.8), Vector3(0, 1.3, 0), "#c9a86a")
			sb._add_obstacle(oid, r, Vector3(0, 0.8, 0), Vector3(1.8, 1.6, 2.6))
		"ot_barrel":
			sb._cyl(r, 0.42, 0.42, 1.0, Vector3(0, 0.5, 0), "#7a5532", 12)
			for by2: float in [0.2, 0.8]:
				sb._cyl(r, 0.44, 0.44, 0.06, Vector3(0, by2, 0), "#2b2420", 12)
			sb._add_obstacle(oid, r, Vector3(0, 0.5, 0), Vector3(0.85, 1.0, 0.85))
		"ot_hay":
			sb._box(r, Vector3(1.4, 0.8, 1.0), Vector3(0, 0.4, 0), "#c9a74e")
			sb._box(r, Vector3(1.4, 0.04, 1.02), Vector3(0, 0.6, 0), "#9d8238", false)
			sb._add_obstacle(oid, r, Vector3(0, 0.4, 0), Vector3(1.4, 0.8, 1.0))
		"ot_signpost":
			sb._box(r, Vector3(0.16, 2.6, 0.16), Vector3(0, 1.3, 0), "#4a3020")
			var b1: MeshInstance3D = sb._box(r, Vector3(1.6, 0.36, 0.06), Vector3(0.5, 2.2, 0), "#6b4a2c")
			b1.rotation.z = 0.06
			var b2: MeshInstance3D = sb._box(r, Vector3(1.4, 0.32, 0.06), Vector3(-0.45, 1.75, 0), "#6b4a2c")
			b2.rotation.z = -0.08
			if text != "":
				var lt: Label3D = sb._label(r, text, Vector3(0.5, 2.2, -0.04), 48, "#f1dfb2")
				lt.rotation.y = PI
				lt.pixel_size = clampf(1.4 / (float(text.length()) * 0.62 * 48.0), 0.003, 0.008)
			sb._add_obstacle(oid, r, Vector3(0, 1.3, 0), Vector3(0.3, 2.6, 0.3))
		_:
			return false
	return true
