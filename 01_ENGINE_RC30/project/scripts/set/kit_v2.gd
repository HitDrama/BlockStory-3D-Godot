extends RefCounted
## Thu vien chi tiet V0.6 (school_v1, home_v1, shop_v1, park_v1, town_v1). Tat ca dung bang khoi + tru + cau,
## mau phang cung phong cach nhan vat BlockStory. Chi tiet nhin -Z cuc bo (mat truoc), goc o day (y = 0).
## build(sb, r, piece, col, text, spot_id, slot_id) -> true neu biet chi tiet nay. Vat can tu tinh tu hop bao.

const AUTUMN: Array[String] = ["#e2733a", "#f0b43c", "#c9452e", "#86b24f", "#e09a2f", "#b9562e"]
const BOOKS: Array[String] = ["#c0392b", "#2e86c1", "#27ae60", "#f1c40f", "#8e44ad", "#e67e22", "#16a085", "#d35490"]
const WOOD: String = "#a8774b"
const DARK_WOOD: String = "#6e4a2f"
const METAL: String = "#5d6670"


static func _sign(sb: RefCounted, r: Node3D, text: String, center: Vector3, w: float, h: float, bg: String, fg: String, px: int = 64) -> void:
	sb._box(r, Vector3(w, h, 0.06), center, bg)
	if text == "":
		return
	var lb: Label3D = sb._label(r, text, center + Vector3(0, 0, -0.035), px, fg)
	lb.rotation.y = PI
	# chon so dong + co chu de vua khung, khong cat giua tu
	var words: PackedStringArray = text.split(" ", false)
	var longest: int = 1
	for wd: String in words:
		longest = maxi(longest, wd.length())
	var best_ps: float = 0.0
	for lines: int in range(1, 5):
		var per: int = maxi(longest, int(ceil(float(text.length()) / float(lines))) + 2)
		var by_w: float = w * 0.9 / (float(per) * 0.62 * float(px))
		var by_h: float = h * 0.82 / (float(lines) * 1.3 * float(px))
		best_ps = maxf(best_ps, minf(by_w, by_h))
	lb.pixel_size = clampf(best_ps, 0.0008, 0.03)
	lb.width = w * 0.94 / lb.pixel_size
	lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


static func _window(sb: RefCounted, r: Node3D, c: Vector3, w: float, h: float, frame: String) -> void:
	sb._box(r, Vector3(w, h, 0.04), c, "#bfe3f5", false).material_override = sb._mat("#9fcbe6", 0.15, 0.9)
	sb._box(r, Vector3(w + 0.12, 0.08, 0.1), c + Vector3(0, -h / 2.0, -0.03), frame)
	sb._box(r, Vector3(w + 0.12, 0.08, 0.1), c + Vector3(0, h / 2.0, -0.03), frame)
	for sx: float in [-1.0, 0.0, 1.0]:
		sb._box(r, Vector3(0.06, h, 0.08), c + Vector3(sx * w / 2.0, 0, -0.03), frame)
	sb._box(r, Vector3(w, 0.05, 0.08), c + Vector3(0, 0, -0.03), frame)


static func _door(sb: RefCounted, r: Node3D, c: Vector3, w: float, h: float, col: String, frame: String) -> void:
	sb._box(r, Vector3(w, h, 0.08), c + Vector3(0, h / 2.0, 0), col)
	sb._box(r, Vector3(w + 0.2, 0.12, 0.12), c + Vector3(0, h + 0.06, -0.02), frame)
	for sx: float in [-1.0, 1.0]:
		sb._box(r, Vector3(0.1, h, 0.12), c + Vector3(sx * (w / 2.0 + 0.05), h / 2.0, -0.02), frame)
	sb._sphere(r, 0.05, c + Vector3(w * 0.32, h * 0.48, -0.08), "#e8c24a")


static func _tree_crown(sb: RefCounted, r: Node3D, base: Vector3, size: float, col: String, rng: RandomNumberGenerator) -> void:
	var c2: Color = Color(col)
	sb._sphere(r, size, base, col)
	for i: int in range(4):
		var a: float = float(i) * TAU / 4.0 + rng.randf() * 0.8
		var off: Vector3 = Vector3(cos(a) * size * 0.65, rng.randf_range(-0.15, 0.35) * size, sin(a) * size * 0.65)
		var shade: Color = c2.lightened(0.12) if i % 2 == 0 else c2.darkened(0.1)
		sb._sphere(r, size * rng.randf_range(0.55, 0.72), base + off, "#" + shade.to_html(false))


static func _building(sb: RefCounted, r: Node3D, w: float, h: float, d: float, wall: String, trim: String, roof: String, floors: int,
		text: String, sign_bg: String, door_col: String, cols: int = 3) -> void:
	sb._box(r, Vector3(w, h, d), Vector3(0, h / 2.0, d / 2.0), wall)
	sb._box(r, Vector3(w + 0.3, 0.3, d + 0.3), Vector3(0, h + 0.15, d / 2.0), roof)
	sb._box(r, Vector3(w + 0.1, 0.25, 0.1), Vector3(0, 0.12, -0.03), trim)
	for f: int in range(floors):
		sb._box(r, Vector3(w + 0.06, 0.12, 0.12), Vector3(0, (f + 1) * h / floors - 0.06, -0.04), trim)
	var fh: float = h / floors
	for f2: int in range(floors):
		for i: int in range(cols):
			var x: float = -w / 2.0 + w * (i + 0.5) / cols
			if f2 == 0 and absf(x) < 0.9:
				continue
			_window(sb, r, Vector3(x, f2 * fh + fh * 0.55, -0.02), minf(1.3, w / cols * 0.55), fh * 0.45, trim)
	_door(sb, r, Vector3(0, 0, -0.04), 1.4, 2.3, door_col, trim)
	sb._box(r, Vector3(2.6, 0.15, 1.2), Vector3(0, 0.075, -0.6), "#c8c2b8")
	if text != "":
		_sign(sb, r, text, Vector3(0, minf(h - 0.5, 3.1), -0.1), minf(w * 0.7, 6.0), 0.6, sign_bg, "#ffffff", 72)


static func build(sb: RefCounted, r: Node3D, piece: String, col: String, text: String, spot_id: String, slot_id: String) -> bool:
	var rng: RandomNumberGenerator = sb._rng
	var c: String = col
	match piece:
		# ============================================================ truong hoc (school_v1)
		"whiteboard":
			_sign(sb, r, text, Vector3(0, 1.55, -0.04), 2.8, 1.2, "#f7f7f2", "#2a4b8d", 48)
			sb._box(r, Vector3(2.95, 1.32, 0.04), Vector3(0, 1.55, -0.005), "#b8bfc6")
			sb._box(r, Vector3(2.6, 0.05, 0.12), Vector3(0, 0.92, -0.07), "#b8bfc6")
		"bulletin_board":
			sb._box(r, Vector3(1.6, 1.0, 0.04), Vector3(0, 1.6, -0.02), "#7a5a3a")
			sb._box(r, Vector3(1.48, 0.88, 0.05), Vector3(0, 1.6, -0.03), "#d9a865")
			for i: int in range(6):
				var pc: String = ["#ffffff", "#ffe27a", "#9fd8ff", "#ffb0c8"][i % 4]
				sb._box(r, Vector3(0.28, 0.22, 0.01), Vector3(-0.5 + (i % 3) * 0.5 + rng.randf_range(-0.05, 0.05), 1.75 - (i / 3) * 0.35, -0.06), pc, false)
			if text != "":
				_sign(sb, r, text, Vector3(0, 2.2, -0.04), 1.4, 0.25, "#c0392b", "#ffffff", 40)
		"trophy_case":
			sb._box(r, Vector3(1.6, 1.8, 0.45), Vector3(0, 0.9, 0), DARK_WOOD)
			sb._box(r, Vector3(1.45, 1.4, 0.02), Vector3(0, 1.05, -0.235), "#cfe8f5").material_override = sb._mat("#cfe8f5", 0.1, 0.35)
			for sy: float in [0.6, 1.1, 1.55]:
				sb._box(r, Vector3(1.45, 0.03, 0.38), Vector3(0, sy, 0), "#e9e2d0")
				for i2: int in range(3):
					sb._cyl(r, 0.06, 0.04, 0.18, Vector3(-0.45 + i2 * 0.45, sy + 0.1, 0), "#e8c24a", 8)
					sb._sphere(r, 0.06, Vector3(-0.45 + i2 * 0.45, sy + 0.22, 0), "#e8c24a")
		"water_fountain":
			sb._box(r, Vector3(0.5, 0.8, 0.4), Vector3(0, 0.4, 0), "#c9d3dc")
			sb._box(r, Vector3(0.5, 0.1, 0.45), Vector3(0, 0.85, -0.02), "#aab6c1")
		"lunch_table":
			var tc: String = c if c != "" else "#8fa8c8"
			sb._box(r, Vector3(2.4, 0.06, 0.8), Vector3(0, 0.74, 0), tc)
			for lx: float in [-1.0, 1.0]:
				sb._box(r, Vector3(0.08, 0.72, 0.6), Vector3(lx, 0.36, 0), METAL)
			for sz: float in [-0.75, 0.75]:
				sb._box(r, Vector3(2.4, 0.05, 0.32), Vector3(0, 0.42, sz), "#3d6fb5")
				sb._box(r, Vector3(0.08, 0.4, 0.08), Vector3(-1.0, 0.2, sz), METAL)
				sb._box(r, Vector3(0.08, 0.4, 0.08), Vector3(1.0, 0.2, sz), METAL)
			for i3: int in range(3):
				sb._box(r, Vector3(0.35, 0.03, 0.25), Vector3(-0.7 + i3 * 0.7, 0.785, 0.1), ["#f2f2f2", "#ffd27a", "#9be09b"][i3])
			sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3(0, 0, 0.75)), _rot(r) + 0.0, 3, 0.44)
			sb._add_slot(slot_id, sb._local_to_world(r, Vector3(0, 0.77, 0)), ["small", "food", "book"])
		"serving_counter":
			sb._box(r, Vector3(3.6, 0.95, 0.8), Vector3(0, 0.475, 0), "#b8c3cc")
			sb._box(r, Vector3(3.7, 0.05, 0.9), Vector3(0, 0.97, 0), "#e3e7ea")
			for i4: int in range(4):
				sb._box(r, Vector3(0.7, 0.12, 0.5), Vector3(-1.2 + i4 * 0.8, 1.05, 0), ["#e2733a", "#86b24f", "#f0d36b", "#c9452e"][i4])
			sb._box(r, Vector3(3.6, 0.04, 0.5), Vector3(0, 1.35, 0.05), "#cfe8f5").material_override = sb._mat("#cfe8f5", 0.1, 0.3)
			for lx2: float in [-1.75, 1.75]:
				sb._box(r, Vector3(0.04, 0.4, 0.04), Vector3(lx2, 1.17, 0.05), METAL)
			sb._add_spot(spot_id, "counter", sb._local_to_world(r, Vector3(0, 0, -0.8)), _rot(r) + 180.0)
		"menu_board", "chalk_menu":
			sb._box(r, Vector3(1.5, 1.0, 0.05), Vector3(0, 2.0, -0.02), DARK_WOOD)
			_sign(sb, r, text if text != "" else "TODAY", Vector3(0, 2.0, -0.05), 1.36, 0.86, "#2b3a33", "#f2f2e8", 44)
		"library_shelf":
			var sc: String = c if c != "" else DARK_WOOD
			sb._box(r, Vector3(2.0, 2.3, 0.04), Vector3(0, 1.15, 0.2), sc)
			for sx2: float in [-0.98, 0.98]:
				sb._box(r, Vector3(0.05, 2.3, 0.44), Vector3(sx2, 1.15, 0), sc)
			for shelf: int in range(6):
				var y: float = 0.06 + shelf * 0.44
				sb._box(r, Vector3(1.96, 0.04, 0.42), Vector3(0, y, 0), sc)
				if shelf < 5:
					var x: float = -0.92
					while x < 0.88:
						var bw: float = rng.randf_range(0.05, 0.1)
						var bh: float = rng.randf_range(0.26, 0.37)
						sb._box(r, Vector3(bw, bh, 0.28), Vector3(x + bw / 2.0, y + 0.02 + bh / 2.0, 0.03), BOOKS[rng.randi() % BOOKS.size()])
						x += bw + 0.008
			sb._box(r, Vector3(2.04, 0.1, 0.46), Vector3(0, 2.33, 0), sc)
		"reading_table":
			sb._box(r, Vector3(1.8, 0.06, 0.9), Vector3(0, 0.75, 0), c if c != "" else DARK_WOOD)
			for lx3: float in [-0.8, 0.8]:
				for lz3: float in [-0.38, 0.38]:
					sb._box(r, Vector3(0.07, 0.72, 0.07), Vector3(lx3, 0.36, lz3), DARK_WOOD)
			sb._cyl(r, 0.02, 0.02, 0.35, Vector3(0.6, 0.95, 0), "#2f6b4f", 6)
			var lamp: MeshInstance3D = sb._box(r, Vector3(0.3, 0.1, 0.16), Vector3(0.6, 1.13, -0.05), "#2f8f5f")
			lamp.rotation.x = 0.3
			sb._box(r, Vector3(0.3, 0.05, 0.22), Vector3(-0.3, 0.8, 0), BOOKS[rng.randi() % BOOKS.size()])
			_chair(sb, r, Vector3(-0.45, 0, 0.6), "#3f6f9f", 0.0)
			_chair(sb, r, Vector3(0.45, 0, -0.6), "#3f6f9f", 180.0)
			sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3(-0.45, 0, 0.6)), _rot(r), 1, 0.42)
			sb._add_slot(slot_id, sb._local_to_world(r, Vector3(0, 0.78, 0)), ["small", "book"])
		"librarian_desk":
			sb._box(r, Vector3(2.2, 1.0, 0.7), Vector3(0, 0.5, 0), c if c != "" else "#8a5a34")
			sb._box(r, Vector3(2.3, 0.05, 0.8), Vector3(0, 1.02, 0), "#c99a64")
			sb._box(r, Vector3(0.45, 0.32, 0.05), Vector3(0.5, 1.22, 0.1), "#2b2f36")
			sb._box(r, Vector3(0.4, 0.27, 0.01), Vector3(0.5, 1.22, 0.07), "#7fb7e6", false)
			for i5: int in range(4):
				sb._box(r, Vector3(0.25, 0.06, 0.32), Vector3(-0.6, 1.08 + i5 * 0.06, 0), BOOKS[i5])
			sb._add_spot(spot_id, "counter", sb._local_to_world(r, Vector3(0, 0, -0.75)), _rot(r) + 180.0)
		"globe":
			sb._cyl(r, 0.12, 0.18, 0.08, Vector3(0, 0.04, 0), DARK_WOOD, 10)
			sb._cyl(r, 0.025, 0.025, 0.85, Vector3(0, 0.45, 0), DARK_WOOD, 6)
			sb._sphere(r, 0.26, Vector3(0, 1.05, 0), "#4f9ad9")
			sb._sphere(r, 0.12, Vector3(0.12, 1.12, -0.18), "#6cbf5a")
			sb._sphere(r, 0.1, Vector3(-0.17, 0.95, -0.12), "#6cbf5a")
		"lab_bench":
			sb._box(r, Vector3(2.4, 0.9, 0.9), Vector3(0, 0.45, 0), c if c != "" else "#c4a477")
			sb._box(r, Vector3(2.5, 0.06, 1.0), Vector3(0, 0.93, 0), "#22262b")
			sb._box(r, Vector3(0.5, 0.04, 0.4), Vector3(0.7, 0.965, 0), "#9aa4ad")
			sb._cyl(r, 0.02, 0.02, 0.35, Vector3(0.7, 1.13, 0.22), "#c9d3dc", 6)
			sb._box(r, Vector3(0.03, 0.03, 0.18), Vector3(0.7, 1.3, 0.14), "#c9d3dc")
			for i6: int in range(3):
				sb._cyl(r, 0.05, 0.05, 0.16, Vector3(-0.8 + i6 * 0.2, 1.04, -0.1), ["#7fd6ff", "#a6f28a", "#ffb37a"][i6], 8).material_override = sb._mat(["#7fd6ff", "#a6f28a", "#ffb37a"][i6], 0.1, 0.7)
			sb._add_slot(slot_id, sb._local_to_world(r, Vector3(-0.5, 0.96, 0)), ["small"])
			sb._add_spot(spot_id, "stand", sb._local_to_world(r, Vector3(-0.4, 0, -0.85)), _rot(r) + 180.0, 2)
		"stool":
			sb._cyl(r, 0.18, 0.18, 0.06, Vector3(0, 0.62, 0), c if c != "" else "#2f8f9f", 12)
			sb._cyl(r, 0.03, 0.03, 0.6, Vector3(0, 0.3, 0), METAL, 6)
			sb._cyl(r, 0.18, 0.2, 0.03, Vector3(0, 0.015, 0), METAL, 12)
			sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3.ZERO), _rot(r), 1, 0.64)
		"poster_text", "safety_poster":
			_sign(sb, r, text, Vector3(0, 1.7, -0.02), 1.2, 0.8, c if c != "" else "#f6d55c", "#7a1f1f", 40)
		"wall_clock":
			var ck: MeshInstance3D = sb._cyl(r, 0.22, 0.22, 0.05, Vector3(0, 2.35, -0.03), "#ffffff", 20)
			ck.rotation.x = PI / 2.0
			sb._box(r, Vector3(0.025, 0.15, 0.01), Vector3(0, 2.41, -0.06), "#222222", false)
			sb._box(r, Vector3(0.11, 0.025, 0.01), Vector3(0.05, 2.35, -0.06), "#222222", false)
		"window_wall":
			_window(sb, r, Vector3(0, 1.5, -0.02), 1.4, 1.1, "#ffffff")
		# ============================================================ nha o (home_v1)
		"bed":
			var bc: String = c if c != "" else "#d24b3e"
			sb._box(r, Vector3(1.1, 0.35, 2.0), Vector3(0, 0.25, 0), DARK_WOOD)
			sb._box(r, Vector3(1.04, 0.18, 1.94), Vector3(0, 0.5, 0), "#f4f1e8")
			sb._box(r, Vector3(1.08, 0.12, 1.3), Vector3(0, 0.6, -0.32), bc)
			sb._box(r, Vector3(0.7, 0.14, 0.35), Vector3(0, 0.66, 0.72), "#ffffff")
			sb._box(r, Vector3(1.1, 0.9, 0.08), Vector3(0, 0.45, 0.98), DARK_WOOD)
			sb._add_spot(spot_id, "bed", sb._local_to_world(r, Vector3(0, 0, -0.2)), _rot(r) + 90.0, 1, 0.55)
		"wardrobe":
			sb._box(r, Vector3(1.2, 2.0, 0.6), Vector3(0, 1.0, 0), c if c != "" else "#c99a64")
			sb._box(r, Vector3(0.02, 1.9, 0.02), Vector3(0, 1.0, -0.31), DARK_WOOD)
			for sx3: float in [-0.08, 0.08]:
				sb._box(r, Vector3(0.03, 0.2, 0.04), Vector3(sx3, 1.05, -0.32), "#e8c24a")
		"desk_home":
			sb._box(r, Vector3(1.2, 0.05, 0.6), Vector3(0, 0.74, 0), c if c != "" else "#c99a64")
			sb._box(r, Vector3(0.4, 0.72, 0.58), Vector3(0.38, 0.36, 0), c if c != "" else "#c99a64")
			for lz4: float in [-0.25, 0.25]:
				sb._box(r, Vector3(0.05, 0.72, 0.05), Vector3(-0.55, 0.36, lz4), DARK_WOOD)
			sb._cyl(r, 0.02, 0.02, 0.3, Vector3(-0.4, 0.92, 0.15), "#2b2f36", 6)
			sb._sphere(r, 0.09, Vector3(-0.4, 1.08, 0.08), "#f2d14a")
			sb._box(r, Vector3(0.3, 0.04, 0.22), Vector3(0, 0.78, 0), BOOKS[rng.randi() % BOOKS.size()])
			_chair(sb, r, Vector3(-0.1, 0, 0.55), "#3d6fb5", 0.0)
			sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3(-0.1, 0, 0.55)), _rot(r), 1, 0.42)
			sb._add_slot(slot_id, sb._local_to_world(r, Vector3(0.1, 0.77, 0)), ["small", "book"])
		"rug":
			sb._box(r, Vector3(2.6, 0.015, 1.8), Vector3(0, 0.008, 0), c if c != "" else "#2b4fa0", false)
			sb._box(r, Vector3(2.3, 0.018, 1.5), Vector3(0, 0.01, 0), "#e9dcc7", false)
			sb._box(r, Vector3(2.1, 0.02, 1.3), Vector3(0, 0.012, 0), c if c != "" else "#2b4fa0", false)
		"wall_shelf":
			sb._box(r, Vector3(1.2, 0.04, 0.25), Vector3(0, 1.5, -0.12), DARK_WOOD)
			sb._sphere(r, 0.09, Vector3(-0.35, 1.61, -0.12), "#e8c24a")
			sb._box(r, Vector3(0.15, 0.2, 0.12), Vector3(0, 1.62, -0.12), "#9fd8ff")
			sb._box(r, Vector3(0.22, 0.12, 0.15), Vector3(0.35, 1.58, -0.12), "#e2733a")
		"sofa":
			var so: String = c if c != "" else "#2f5fb8"
			sb._box(r, Vector3(2.2, 0.42, 0.9), Vector3(0, 0.21, 0), so)
			sb._box(r, Vector3(2.2, 0.6, 0.22), Vector3(0, 0.6, 0.34), so)
			for sx4: float in [-1.0, 1.0]:
				sb._box(r, Vector3(0.22, 0.6, 0.9), Vector3(sx4 * 1.0, 0.3, 0), so)
			for i7: int in range(3):
				sb._box(r, Vector3(0.58, 0.1, 0.6), Vector3(-0.62 + i7 * 0.62, 0.47, -0.05), "#" + Color(so).lightened(0.15).to_html(false))
			sb._box(r, Vector3(0.35, 0.3, 0.12), Vector3(-0.65, 0.65, 0.18), "#f0b43c")
			sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3(0, 0, -0.1)), _rot(r), 3, 0.5)
		"armchair":
			var ac: String = c if c != "" else "#8a5a34"
			sb._box(r, Vector3(0.9, 0.42, 0.85), Vector3(0, 0.21, 0), ac)
			sb._box(r, Vector3(0.9, 0.6, 0.2), Vector3(0, 0.6, 0.32), ac)
			for sx5: float in [-0.4, 0.4]:
				sb._box(r, Vector3(0.14, 0.58, 0.85), Vector3(sx5, 0.3, 0), ac)
			sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3(0, 0, -0.05)), _rot(r), 1, 0.5)
		"coffee_table":
			sb._box(r, Vector3(1.2, 0.06, 0.6), Vector3(0, 0.42, 0), c if c != "" else DARK_WOOD)
			for lx5: float in [-0.52, 0.52]:
				for lz5: float in [-0.24, 0.24]:
					sb._box(r, Vector3(0.06, 0.4, 0.06), Vector3(lx5, 0.2, lz5), DARK_WOOD)
			sb._cyl(r, 0.05, 0.04, 0.1, Vector3(0.3, 0.5, 0), "#ffffff", 8)
			sb._add_slot(slot_id, sb._local_to_world(r, Vector3(-0.2, 0.45, 0)), ["small", "book", "food"])
		"tv_stand":
			sb._box(r, Vector3(1.6, 0.5, 0.45), Vector3(0, 0.25, 0), c if c != "" else "#3a3f45")
			sb._box(r, Vector3(1.3, 0.75, 0.06), Vector3(0, 0.95, 0.05), "#16181c")
			sb._box(r, Vector3(1.2, 0.66, 0.01), Vector3(0, 0.95, 0.015), "#2a5f8f", false)
		"floor_lamp":
			sb._cyl(r, 0.18, 0.2, 0.04, Vector3(0, 0.02, 0), "#2b2f36", 12)
			sb._cyl(r, 0.025, 0.025, 1.5, Vector3(0, 0.77, 0), "#2b2f36", 6)
			var sh: MeshInstance3D = sb._cyl(r, 0.18, 0.28, 0.3, Vector3(0, 1.6, 0), "#f6e6c0", 14)
			sh.material_override = sb._mat("#f6e6c0", 0.6, 1.0, 0.6)
			var ol: OmniLight3D = OmniLight3D.new()
			ol.position = Vector3(0, 1.5, 0)
			ol.omni_range = 4.0
			ol.light_energy = 0.5
			ol.light_color = Color("#ffd9a0")
			r.add_child(ol)
		"picture_frames":
			var labels: PackedStringArray = text.split("|") if text != "" else PackedStringArray(["", "", ""])
			for i8: int in range(labels.size()):
				_sign(sb, r, labels[i8], Vector3(-0.6 + i8 * 0.6, 1.75 + (0.1 if i8 % 2 == 0 else -0.05), -0.03), 0.45, 0.35, "#1f2a24", "#f2f2e8", 36)
		"bean_bag":
			sb._sphere(r, 0.42, Vector3(0, 0.3, 0), c if c != "" else "#4a3fb5").scale = Vector3(1.0, 0.7, 1.0)
			sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3.ZERO), _rot(r), 1, 0.42)
		"string_lights":
			var n: int = 12
			for i9: int in range(n):
				var x2: float = -2.0 + 4.0 * float(i9) / float(n - 1)
				var sag: float = 0.18 * sin(PI * float(i9) / float(n - 1))
				var bulb: MeshInstance3D = sb._sphere(r, 0.05, Vector3(x2, 2.6 - sag, -0.05), "#fff1b0")
				bulb.material_override = sb._mat("#fff1b0", 0.4, 1.0, 2.5)
				bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"case_board":
			sb._box(r, Vector3(2.0, 1.3, 0.05), Vector3(0, 1.55, -0.02), "#6e3b2f")
			sb._box(r, Vector3(1.86, 1.16, 0.05), Vector3(0, 1.55, -0.04), "#d9a865")
			var pins: Array = []
			for i10: int in range(6):
				var p: Vector3 = Vector3(-0.65 + (i10 % 3) * 0.65 + rng.randf_range(-0.1, 0.1), 1.8 - (i10 / 3) * 0.5 + rng.randf_range(-0.05, 0.05), -0.08)
				sb._box(r, Vector3(0.3, 0.24, 0.01), p, ["#ffffff", "#ffe27a", "#9fd8ff", "#ffb0c8"][i10 % 4], false)
				pins.append(p)
			for k: int in range(pins.size() - 1):
				var a: Vector3 = pins[k]
				var b: Vector3 = pins[k + 1]
				var line: MeshInstance3D = sb._box(r, Vector3(a.distance_to(b), 0.012, 0.005), (a + b) * 0.5 + Vector3(0, 0, -0.01), "#d0322b", false)
				line.rotation.z = atan2(b.y - a.y, b.x - a.x)
			if text != "":
				_sign(sb, r, text, Vector3(0, 2.32, -0.04), 1.3, 0.24, "#ffffff", "#c0392b", 40)
		"cardboard_boxes":
			sb._box(r, Vector3(0.6, 0.45, 0.5), Vector3(0, 0.225, 0), "#c99a5a")
			sb._box(r, Vector3(0.45, 0.35, 0.4), Vector3(0.05, 0.625, 0.03), "#d4a868")
			sb._box(r, Vector3(0.5, 0.4, 0.45), Vector3(0.6, 0.2, 0.1), "#c4924f")
		"workbench":
			sb._box(r, Vector3(2.0, 0.08, 0.7), Vector3(0, 0.9, 0), c if c != "" else WOOD)
			for lx6: float in [-0.9, 0.9]:
				sb._box(r, Vector3(0.08, 0.88, 0.6), Vector3(lx6, 0.44, 0), DARK_WOOD)
			sb._box(r, Vector3(1.8, 0.04, 0.6), Vector3(0, 0.25, 0), DARK_WOOD)
			sb._box(r, Vector3(0.4, 0.15, 0.25), Vector3(-0.5, 1.0, 0), "#2e6db4")
			sb._box(r, Vector3(0.3, 0.12, 0.2), Vector3(0.4, 0.99, 0.1), "#d24b3e")
			sb._add_slot(slot_id, sb._local_to_world(r, Vector3(0, 0.95, 0)), ["small"])
			sb._add_spot(spot_id, "stand", sb._local_to_world(r, Vector3(0, 0, -0.7)), _rot(r) + 180.0)
		"pegboard":
			sb._box(r, Vector3(2.0, 1.0, 0.04), Vector3(0, 1.6, -0.02), "#c9a676")
			for i11: int in range(6):
				var tc2: String = ["#d24b3e", "#2e6db4", "#f0b43c", "#27ae60", "#8e44ad", "#5d6670"][i11]
				sb._box(r, Vector3(0.05, rng.randf_range(0.25, 0.45), 0.04), Vector3(-0.8 + i11 * 0.32, 1.6, -0.06), tc2)
		"storage_rack":
			for sx6: float in [-0.7, 0.7]:
				sb._box(r, Vector3(0.05, 1.9, 0.5), Vector3(sx6, 0.95, 0), METAL)
			for sy2: float in [0.3, 0.8, 1.3, 1.8]:
				sb._box(r, Vector3(1.45, 0.04, 0.5), Vector3(0, sy2, 0), METAL)
				for i12: int in range(3):
					sb._box(r, Vector3(0.35, 0.28, 0.4), Vector3(-0.45 + i12 * 0.45, sy2 + 0.16, 0), ["#f0d36b", "#86b2e0", "#e2733a"][(i12 + int(sy2 * 10)) % 3])
		"garage_door":
			sb._box(r, Vector3(2.8, 2.3, 0.08), Vector3(0, 1.15, -0.02), "#e9eef2")
			for i13: int in range(5):
				sb._box(r, Vector3(2.8, 0.03, 0.1), Vector3(0, 0.4 + i13 * 0.45, -0.04), "#c4ccd2", false)
		# ============================================================ cua hang (shop_v1)
		"shop_counter":
			sb._box(r, Vector3(2.6, 1.0, 0.7), Vector3(0, 0.5, 0), c if c != "" else "#d8c9a8")
			sb._box(r, Vector3(2.7, 0.06, 0.8), Vector3(0, 1.03, 0), "#8a5a34")
			sb._box(r, Vector3(0.4, 0.25, 0.35), Vector3(0.8, 1.19, 0.05), "#2b2f36")
			sb._box(r, Vector3(0.3, 0.15, 0.02), Vector3(0.8, 1.38, 0.15), "#7fe0c0", false)
			sb._cyl(r, 0.18, 0.12, 0.05, Vector3(-0.6, 1.09, 0), "#ffffff", 14)
			sb._add_spot(spot_id, "counter", sb._local_to_world(r, Vector3(0, 0, -0.75)), _rot(r) + 180.0)
			sb._add_slot(slot_id, sb._local_to_world(r, Vector3(-0.2, 1.06, 0)), ["small", "food"])
		"display_case":
			sb._box(r, Vector3(2.2, 0.8, 0.8), Vector3(0, 0.4, 0), c if c != "" else "#b5653c")
			sb._box(r, Vector3(2.2, 0.6, 0.8), Vector3(0, 1.1, 0), "#cfe8f5").material_override = sb._mat("#dff1fa", 0.08, 0.28)
			for sy3: float in [0.85, 1.12]:
				sb._box(r, Vector3(2.1, 0.02, 0.7), Vector3(0, sy3, 0), "#e8edf0")
				for i14: int in range(6):
					var food: MeshInstance3D = sb._sphere(r, 0.09, Vector3(-0.85 + i14 * 0.34, sy3 + 0.06, rng.randf_range(-0.1, 0.1)), ["#e0a050", "#c97a3a", "#f2d27a", "#a0522d", "#f5b8c8"][rng.randi() % 5])
					food.scale = Vector3(1.4, 0.6, 1.0)
			sb._box(r, Vector3(2.24, 0.04, 0.84), Vector3(0, 1.42, 0), "#8a5a34")
		"booth":
			var bo: String = c if c != "" else "#b83a32"
			sb._box(r, Vector3(1.0, 0.06, 0.8), Vector3(0, 0.75, 0), "#e8e0d0")
			sb._cyl(r, 0.05, 0.05, 0.72, Vector3(0, 0.36, 0), METAL, 8)
			for sz2: float in [-1.0, 1.0]:
				sb._box(r, Vector3(1.2, 0.45, 0.5), Vector3(0, 0.225, sz2 * 0.75), bo)
				sb._box(r, Vector3(1.2, 0.75, 0.15), Vector3(0, 0.82, sz2 * 0.98), bo)
			sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3(0, 0, 0.75)), _rot(r), 2, 0.45)
			sb._add_slot(slot_id, sb._local_to_world(r, Vector3(0, 0.78, 0)), ["small", "food"])
		"cafe_table":
			sb._cyl(r, 0.4, 0.4, 0.04, Vector3(0, 0.74, 0), c if c != "" else "#ffffff", 16)
			sb._cyl(r, 0.04, 0.04, 0.72, Vector3(0, 0.36, 0), METAL, 6)
			sb._cyl(r, 0.25, 0.25, 0.03, Vector3(0, 0.015, 0), METAL, 12)
			_chair(sb, r, Vector3(0, 0, 0.6), "#2f8f6b", 0.0)
			_chair(sb, r, Vector3(0, 0, -0.6), "#2f8f6b", 180.0)
			sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3(0, 0, 0.6)), _rot(r), 1, 0.42)
			sb._add_slot(slot_id, sb._local_to_world(r, Vector3(0, 0.77, 0)), ["small", "food"])
		"pendant_lamp":
			sb._cyl(r, 0.01, 0.01, 0.8, Vector3(0, 2.6, 0), "#2b2f36", 4)
			var pl: MeshInstance3D = sb._cyl(r, 0.06, 0.28, 0.22, Vector3(0, 2.1, 0), c if c != "" else "#d9532b", 14)
			pl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var bl: MeshInstance3D = sb._sphere(r, 0.08, Vector3(0, 1.98, 0), "#fff1b0")
			bl.material_override = sb._mat("#fff1b0", 0.4, 1.0, 3.0)
			bl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"brick_wall_panel":
			sb._box(r, Vector3(2.4, 2.6, 0.06), Vector3(0, 1.3, -0.03), "#b5523b")
			for row: int in range(13):
				sb._box(r, Vector3(2.4, 0.02, 0.07), Vector3(0, 0.2 * row + 0.1, -0.035), "#e9dcc7", false)
		# ============================================================ cong vien (park_v1)
		"tree_autumn":
			var tc3: String = c if c != "" else AUTUMN[rng.randi() % AUTUMN.size()]
			sb._cyl(r, 0.16, 0.24, 2.4, Vector3(0, 1.2, 0), "#6b4630", 8)
			_tree_crown(sb, r, Vector3(0, 3.3, 0), 1.25, tc3, rng)
		"tree_willow":
			sb._cyl(r, 0.2, 0.28, 2.6, Vector3(0, 1.3, 0), "#6b4630", 8)
			sb._sphere(r, 1.6, Vector3(0, 3.2, 0), "#7fa64a").scale = Vector3(1.0, 0.75, 1.0)
			for i15: int in range(14):
				var a2: float = float(i15) * TAU / 14.0
				sb._box(r, Vector3(0.35, 2.2, 0.12), Vector3(cos(a2) * 1.45, 2.0, sin(a2) * 1.45), "#8fb85a").rotation.y = -a2
		"bush":
			_tree_crown(sb, r, Vector3(0, 0.4, 0), 0.45, c if c != "" else "#4f9a45", rng)
		"flower_bed":
			sb._box(r, Vector3(2.4, 0.3, 0.8), Vector3(0, 0.15, 0), c if c != "" else "#8a5a34")
			sb._box(r, Vector3(2.3, 0.05, 0.7), Vector3(0, 0.31, 0), "#5a3d26")
			for i16: int in range(14):
				var fc: String = ["#ff5d73", "#ffd23f", "#ffffff", "#c86bff", "#ff8c3a"][rng.randi() % 5]
				var fx: float = -1.0 + float(i16) * 0.155
				var fz: float = rng.randf_range(-0.22, 0.22)
				var _unused_z: float = rng.randf_range(-0.22, 0.22) # Preserve original seed sequence for subsequent pieces.
				sb._cyl(r, 0.01, 0.01, 0.2, Vector3(fx, 0.42, fz), "#3f8f3f", 4)
				for j: int in range(5):
					var angle: float = float(j) * TAU / 5.0
					sb._sphere(r, 0.033, Vector3(fx + cos(angle) * 0.047, 0.54, fz + sin(angle) * 0.047), fc).scale = Vector3(1.0, 0.55, 1.0)
				sb._sphere(r, 0.033, Vector3(fx, 0.55, fz), "#e5b53a").scale = Vector3(1, 0.65, 1)
				sb._sphere(r, 0.045, Vector3(fx + 0.028, 0.43, fz), "#569354").scale = Vector3(1.2, 0.3, 0.65)
		"rock":
			var rk: MeshInstance3D = sb._sphere(r, 0.5, Vector3(0, 0.25, 0), c if c != "" else "#8d9196")
			rk.scale = Vector3(rng.randf_range(0.8, 1.4), rng.randf_range(0.5, 0.8), rng.randf_range(0.8, 1.2))
		"duck":
			sb._sphere(r, 0.16, Vector3(0, 0.08, 0), "#ffffff").scale = Vector3(1.0, 0.7, 1.4)
			sb._sphere(r, 0.09, Vector3(0, 0.24, -0.16), "#ffffff")
			sb._box(r, Vector3(0.06, 0.03, 0.08), Vector3(0, 0.23, -0.27), "#f0a030")
		"lily_pad":
			sb._cyl(r, 0.3, 0.3, 0.02, Vector3(0, 0.03, 0), "#4f9a45", 10)
			if rng.randf() < 0.5:
				sb._sphere(r, 0.07, Vector3(0.08, 0.08, 0), "#ffb0c8")
		"dock":
			for i17: int in range(8):
				sb._box(r, Vector3(1.6, 0.06, 0.24), Vector3(0, 0.25, -0.15 - i17 * 0.27), WOOD)
			for px: float in [-0.75, 0.75]:
				for pz: float in [-0.1, -2.1]:
					sb._cyl(r, 0.08, 0.08, 1.0, Vector3(px, 0.0, pz), DARK_WOOD, 8)
		"swing_set":
			var sc2: String = c if c != "" else "#2e6db4"
			for sx7: float in [-1.6, 1.6]:
				for sz3: float in [-0.6, 0.6]:
					var leg: MeshInstance3D = sb._box(r, Vector3(0.1, 2.6, 0.1), Vector3(sx7, 1.25, sz3 * 0.6), sc2)
					leg.rotation.x = sz3 * 0.35
			sb._cyl(r, 0.06, 0.06, 3.3, Vector3(0, 2.45, 0), sc2, 8).rotation.z = PI / 2.0
			for sx8: float in [-0.7, 0.7]:
				for rx: float in [-0.22, 0.22]:
					sb._box(r, Vector3(0.02, 1.9, 0.02), Vector3(sx8 + rx, 1.5, 0), "#c9d3dc")
				sb._box(r, Vector3(0.55, 0.05, 0.25), Vector3(sx8, 0.55, 0), "#2b2f36")
			sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3(-0.7, 0, 0)), _rot(r), 1, 0.57)
		"slide":
			sb._box(r, Vector3(0.9, 1.6, 0.9), Vector3(0, 0.8, 1.0), c if c != "" else "#f0b43c")
			var sl: MeshInstance3D = sb._box(r, Vector3(0.7, 0.06, 2.4), Vector3(0, 0.85, -0.45), "#d24b3e")
			sl.rotation.x = -0.6
			for i18: int in range(4):
				sb._box(r, Vector3(0.6, 0.05, 0.2), Vector3(0, 0.3 + i18 * 0.4, 1.55 + i18 * 0.0), "#2e6db4")
		"seesaw":
			sb._box(r, Vector3(0.3, 0.45, 0.3), Vector3(0, 0.22, 0), "#2e6db4")
			var plank: MeshInstance3D = sb._box(r, Vector3(3.0, 0.08, 0.3), Vector3(0, 0.5, 0), c if c != "" else "#27ae60")
			plank.rotation.z = 0.15
		"sandbox":
			sb._box(r, Vector3(2.4, 0.25, 2.4), Vector3(0, 0.125, 0), WOOD)
			sb._box(r, Vector3(2.2, 0.27, 2.2), Vector3(0, 0.13, 0), "#ead39a")
		"picnic_table":
			sb._box(r, Vector3(1.8, 0.06, 0.8), Vector3(0, 0.75, 0), c if c != "" else WOOD)
			for sz4: float in [-0.65, 0.65]:
				sb._box(r, Vector3(1.8, 0.05, 0.28), Vector3(0, 0.44, sz4), WOOD)
			for lx7: float in [-0.7, 0.7]:
				sb._box(r, Vector3(0.08, 0.8, 1.6), Vector3(lx7, 0.4, 0), DARK_WOOD).rotation.x = 0.0
			sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3(0, 0, 0.65)), _rot(r), 2, 0.46)
			sb._add_slot(slot_id, sb._local_to_world(r, Vector3(0, 0.78, 0)), ["small", "food", "bag"])
		"treehouse":
			sb._cyl(r, 0.4, 0.55, 4.5, Vector3(0, 2.25, 0), "#6b4630", 10)
			sb._box(r, Vector3(3.0, 0.15, 3.0), Vector3(0, 3.0, 0), WOOD)
			sb._box(r, Vector3(2.4, 1.8, 2.4), Vector3(0, 3.95, 0.1), "#8a5a34")
			var tr: MeshInstance3D = MeshInstance3D.new()
			var pm: PrismMesh = PrismMesh.new()
			pm.size = Vector3(2.9, 1.1, 2.9)
			tr.mesh = pm
			tr.position = Vector3(0, 5.4, 0.1)
			tr.material_override = sb._mat("#3f5f7f")
			r.add_child(tr)
			_window(sb, r, Vector3(0.5, 4.1, -1.12), 0.6, 0.5, "#f4f1e8")
			for i19: int in range(9):
				sb._box(r, Vector3(0.5, 0.05, 0.05), Vector3(-0.9, 0.3 + i19 * 0.32, -1.55), WOOD)
			for sx9: float in [-1.15, -0.65]:
				sb._box(r, Vector3(0.06, 3.0, 0.06), Vector3(sx9, 1.5, -1.55), WOOD)
			_tree_crown(sb, r, Vector3(0.6, 6.4, 0.8), 1.6, c if c != "" else "#e2733a", rng)
			_sign(sb, r, text, Vector3(-0.5, 4.4, -1.1), 0.9, 0.3, "#f4f1e8", "#c0392b", 32)
		"basketball_hoop":
			sb._cyl(r, 0.08, 0.08, 3.0, Vector3(0, 1.5, 0.3), "#2b2f36", 8)
			sb._box(r, Vector3(1.4, 0.9, 0.06), Vector3(0, 3.2, 0.1), "#ffffff")
			sb._box(r, Vector3(0.5, 0.4, 0.07), Vector3(0, 3.05, 0.09), "#d24b3e")
			var ring: MeshInstance3D = MeshInstance3D.new()
			var tm: TorusMesh = TorusMesh.new()
			tm.inner_radius = 0.2
			tm.outer_radius = 0.23
			ring.mesh = tm
			ring.position = Vector3(0, 3.0, -0.2)
			ring.material_override = sb._mat("#f07a2a")
			r.add_child(ring)
		# ============================================================ thi tran (town_v1)
		"town_hall":
			_building(sb, r, 14.0, 6.0, 8.0, c if c != "" else "#e6d8bf", "#ffffff", "#5a5a5a", 2, text, "#1f3a5f", "#3a5f8f", 5)
			for sx10: float in [-2.0, -0.7, 0.7, 2.0]:
				sb._cyl(r, 0.22, 0.25, 3.0, Vector3(sx10, 1.5, -1.2), "#f4f1e8", 12)
			sb._box(r, Vector3(5.2, 0.35, 1.6), Vector3(0, 3.15, -0.6), "#f4f1e8")
			sb._box(r, Vector3(3.0, 5.0, 3.0), Vector3(0, 8.5, 3.0), "#c9a676")
			var face: MeshInstance3D = sb._cyl(r, 0.9, 0.9, 0.1, Vector3(0, 9.5, 1.45), "#ffffff", 24)
			face.rotation.x = PI / 2.0
			sb._box(r, Vector3(0.08, 0.7, 0.05), Vector3(0, 9.75, 1.38), "#222222", false)
			sb._box(r, Vector3(0.5, 0.08, 0.05), Vector3(0.22, 9.5, 1.38), "#222222", false)
			var spire: MeshInstance3D = MeshInstance3D.new()
			var pm2: PrismMesh = PrismMesh.new()
			pm2.size = Vector3(3.4, 2.2, 3.4)
			spire.mesh = pm2
			spire.position = Vector3(0, 12.1, 3.0)
			spire.material_override = sb._mat("#3a4a6a")
			r.add_child(spire)
		"school_building":
			_building(sb, r, 16.0, 7.0, 9.0, c if c != "" else "#c4623e", "#f4f1e8", "#4a4a4a", 2, text, "#1f2a24", "#2f3a45", 6)
			for sx11: float in [-1.6, 1.6]:
				sb._box(r, Vector3(0.5, 3.2, 0.5), Vector3(sx11, 1.6, -1.3), "#e9e2d0")
			sb._box(r, Vector3(4.4, 0.4, 1.8), Vector3(0, 3.3, -0.8), "#e9e2d0")
			var ck2: MeshInstance3D = sb._cyl(r, 0.6, 0.6, 0.1, Vector3(0, 6.2, -0.08), "#ffffff", 20)
			ck2.rotation.x = PI / 2.0
			for i20: int in range(3):
				sb._box(r, Vector3(4.0 - i20 * 0.4, 0.15, 0.4), Vector3(0, 0.075 + i20 * 0.15, -1.9 + i20 * 0.4), "#c8c2b8")
		"library_building":
			_building(sb, r, 12.0, 6.0, 8.0, c if c != "" else "#b5523b", "#f4f1e8", "#3a3f45", 2, text, "#1f3a5f", "#22262b", 4)
			for sx12: float in [-1.4, 1.4]:
				sb._box(r, Vector3(0.6, 3.0, 0.6), Vector3(sx12, 1.5, -0.9), "#e9e2d0")
			sb._box(r, Vector3(3.8, 0.4, 1.4), Vector3(0, 3.2, -0.6), "#e9e2d0")
		"clinic_building":
			_building(sb, r, 8.0, 6.0, 7.0, c if c != "" else "#dfe6ee", "#ffffff", "#5a5a5a", 2, "", "#2f8f8f", "#2f6f8f", 3)
			for i21: int in range(8):
				var aw: MeshInstance3D = sb._box(r, Vector3(1.0, 0.05, 1.1), Vector3(-3.5 + i21 * 1.0, 2.75, -0.5), "#2fa09a" if i21 % 2 == 0 else "#ffffff")
				aw.rotation.x = -0.35
			_sign(sb, r, text, Vector3(0, 3.35, -0.1), 6.0, 0.6, "#2fa09a", "#ffffff", 72)
		"radio_station":
			_building(sb, r, 8.0, 3.6, 6.0, c if c != "" else "#9aa4ad", "#e9eef2", "#4a4f55", 1, text, "#1f3a5f", "#2e6db4", 3)
			for k2: int in range(10):
				var y2: float = 3.8 + k2 * 0.9
				for sx13: float in [-0.35, 0.35]:
					sb._box(r, Vector3(0.06, 0.9, 0.06), Vector3(sx13 * (1.0 - k2 * 0.07), y2 + 0.45, 4.0), "#d24b3e" if k2 % 2 == 0 else "#ffffff")
				sb._box(r, Vector3(0.7 * (1.0 - k2 * 0.07), 0.05, 0.05), Vector3(0, y2, 4.0), "#d24b3e")
			var beacon: MeshInstance3D = sb._sphere(r, 0.15, Vector3(0, 12.9, 4.0), "#ff4040")
			beacon.material_override = sb._mat("#ff4040", 0.4, 1.0, 2.0)
		"gym_building":
			_building(sb, r, 12.0, 5.0, 10.0, c if c != "" else "#8d969e", "#e9eef2", "#4a4f55", 1, text, "#1f2a24", "#2f3a45", 4)
		"mansion":
			_building(sb, r, 10.0, 8.0, 8.0, c if c != "" else "#d8d0c0", "#ffffff", "#4a4a4a", 3, "", "", "#22262b", 4)
			for sx14: float in [-6.0, 6.0]:
				sb._box(r, Vector3(1.0, 2.4, 1.0), Vector3(sx14, 1.2, -4.0), "#c9b8a0")
				sb._sphere(r, 0.45, Vector3(sx14, 2.85, -4.0), "#e8c24a")
			for i22: int in range(22):
				var gx: float = -5.3 + i22 * 0.5
				if absf(gx) < 1.4:
					continue
				sb._box(r, Vector3(0.05, 1.8, 0.05), Vector3(gx, 0.9, -4.0), "#22262b")
			sb._box(r, Vector3(11.0, 0.06, 0.06), Vector3(0, 1.6, -4.0), "#22262b")
			sb._box(r, Vector3(11.0, 0.06, 0.06), Vector3(0, 0.3, -4.0), "#22262b")
		"house_porch":
			var hc: String = c if c != "" else ["#4a6fa5", "#e8b4b8", "#f2d0a4", "#b8d8e8", "#9fc29a"][rng.randi() % 5]
			_building(sb, r, 7.0, 5.6, 7.0, hc, "#ffffff", "#5a3d2e", 2, "", "", "#c0392b", 3)
			var roof: MeshInstance3D = MeshInstance3D.new()
			var pm3: PrismMesh = PrismMesh.new()
			pm3.size = Vector3(7.6, 2.0, 7.6)
			roof.mesh = pm3
			roof.position = Vector3(0, 6.7, 3.5)
			roof.material_override = sb._mat("#5a3d2e")
			r.add_child(roof)
			sb._box(r, Vector3(3.2, 0.3, 1.6), Vector3(0, 0.15, -0.8), "#f4f1e8")
			for sx15: float in [-1.5, 1.5]:
				sb._box(r, Vector3(0.15, 2.6, 0.15), Vector3(sx15, 1.4, -1.5), "#ffffff")
			sb._box(r, Vector3(3.4, 0.15, 1.8), Vector3(0, 2.75, -0.75), "#5a3d2e")
			for i23: int in range(3):
				sb._sphere(r, 0.2, Vector3(-1.1 + i23 * 0.25, 0.5, -1.4), "#f07a2a").scale = Vector3(1.0, 0.8, 1.0)
		"lighthouse":
			sb._sphere(r, 4.0, Vector3(0, -1.2, 0), "#7d8288").scale = Vector3(1.0, 0.6, 1.0)
			for k3: int in range(6):
				sb._cyl(r, 1.3 - k3 * 0.08, 1.38 - k3 * 0.08, 1.6, Vector3(0, 1.2 + k3 * 1.6, 0), "#d24b3e" if k3 % 2 == 0 else "#ffffff", 16)
			sb._cyl(r, 1.0, 1.0, 0.15, Vector3(0, 10.9, 0), "#2b2f36", 16)
			var lamp2: MeshInstance3D = sb._cyl(r, 0.75, 0.75, 1.1, Vector3(0, 11.5, 0), "#fff6c4", 16)
			lamp2.material_override = sb._mat("#fff6c4", 0.3, 0.85, 1.8)
			sb._cyl(r, 0.2, 1.0, 0.7, Vector3(0, 12.4, 0), "#d24b3e", 16)
			sb._box(r, Vector3(3.6, 2.6, 3.0), Vector3(3.4, 1.3, 1.0), "#e9e2d0")
			var hr: MeshInstance3D = MeshInstance3D.new()
			var pm4: PrismMesh = PrismMesh.new()
			pm4.size = Vector3(4.0, 1.3, 3.4)
			hr.mesh = pm4
			hr.position = Vector3(3.4, 3.25, 1.0)
			hr.material_override = sb._mat("#3a4a6a")
			r.add_child(hr)
			_door(sb, r, Vector3(3.4, 0, -0.52), 0.9, 2.0, "#3a5f8f", "#ffffff")
		"fountain":
			sb._cyl(r, 3.0, 3.1, 0.6, Vector3(0, 0.3, 0), "#b8b2a6", 24)
			var wtr: MeshInstance3D = sb._cyl(r, 2.75, 2.75, 0.05, Vector3(0, 0.55, 0), "#4fa3d9", 24)
			wtr.material_override = sb._mat("#4fa3d9", 0.05, 0.85)
			sb._cyl(r, 0.35, 0.5, 1.6, Vector3(0, 1.0, 0), "#b8b2a6", 12)
			sb._cyl(r, 1.2, 0.9, 0.25, Vector3(0, 1.9, 0), "#b8b2a6", 18)
			sb._cyl(r, 0.2, 0.25, 0.8, Vector3(0, 2.4, 0), "#b8b2a6", 10)
			for k4: int in range(8):
				var a3: float = float(k4) * TAU / 8.0
				var jet: MeshInstance3D = sb._box(r, Vector3(0.05, 0.9, 0.05), Vector3(cos(a3) * 0.75, 1.65, sin(a3) * 0.75), "#bfe8ff", false)
				jet.material_override = sb._mat("#cfeeff", 0.1, 0.55, 0.3)
				jet.rotation = Vector3(sin(a3) * 0.5, 0, -cos(a3) * 0.5)
		"flag_pole":
			sb._cyl(r, 0.06, 0.08, 7.0, Vector3(0, 3.5, 0), "#c9d3dc", 8)
			sb._box(r, Vector3(1.6, 1.0, 0.03), Vector3(0.85, 6.3, 0), c if c != "" else "#2e6db4")
			sb._box(r, Vector3(1.6, 0.3, 0.035), Vector3(0.85, 6.3, 0), "#f0b43c")
		"school_bus":
			sb._box(r, Vector3(2.4, 2.2, 8.0), Vector3(0, 1.5, 0), "#f2b51c")
			sb._box(r, Vector3(2.42, 0.6, 7.0), Vector3(0, 2.0, 0.4), "#bfe3f5", false).material_override = sb._mat("#9fcbe6", 0.15, 1.0)
			for i24: int in range(7):
				sb._box(r, Vector3(2.44, 0.6, 0.08), Vector3(0, 2.0, -2.8 + i24 * 1.0), "#f2b51c")
			sb._box(r, Vector3(2.44, 0.12, 8.0), Vector3(0, 1.0, 0), "#22262b")
			sb._box(r, Vector3(2.3, 1.0, 1.4), Vector3(0, 0.9, -4.6), "#f2b51c")
			for wx: float in [-1.1, 1.1]:
				for wz: float in [-3.0, 2.6]:
					sb._cyl(r, 0.5, 0.5, 0.3, Vector3(wx, 0.5, wz), "#222222", 12).rotation.z = PI / 2.0
			_sign(sb, r, text if text != "" else "SCHOOL BUS", Vector3(0, 2.45, -4.02), 2.0, 0.35, "#f2b51c", "#22262b", 40)
		"bunting":
			var cols2: Array[String] = ["#d24b3e", "#f0b43c", "#2e6db4", "#27ae60", "#8e44ad"]
			for sx16: float in [-4.0, 4.0]:
				sb._cyl(r, 0.06, 0.06, 4.0, Vector3(sx16, 2.0, 0), "#2b2f36", 6)
			for k5: int in range(16):
				var x3: float = -3.8 + 7.6 * float(k5) / 15.0
				var sag2: float = 0.5 * sin(PI * float(k5) / 15.0)
				var fl: MeshInstance3D = MeshInstance3D.new()
				var pm5: PrismMesh = PrismMesh.new()
				pm5.size = Vector3(0.35, 0.4, 0.02)
				fl.mesh = pm5
				fl.rotation.z = PI
				fl.position = Vector3(x3, 3.6 - sag2, 0)
				fl.material_override = sb._mat(cols2[k5 % cols2.size()])
				fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				r.add_child(fl)
		"banner_sign":
			for sx17: float in [-2.2, 2.2]:
				sb._cyl(r, 0.06, 0.06, 3.2, Vector3(sx17, 1.6, 0), "#2b2f36", 6)
			_sign(sb, r, text, Vector3(0, 2.6, 0), 4.2, 0.9, c if c != "" else "#d9532b", "#ffffff", 72)
		"street_sign":
			sb._cyl(r, 0.04, 0.04, 2.8, Vector3(0, 1.4, 0), "#2b2f36", 6)
			_sign(sb, r, text, Vector3(0, 2.6, 0), 1.3, 0.3, "#2f7d4a", "#ffffff", 40)
		"mailbox":
			sb._box(r, Vector3(0.08, 1.0, 0.08), Vector3(0, 0.5, 0), DARK_WOOD)
			sb._box(r, Vector3(0.3, 0.3, 0.5), Vector3(0, 1.15, 0), c if c != "" else "#2b2f36")
			sb._box(r, Vector3(0.03, 0.18, 0.06), Vector3(0.17, 1.25, 0.1), "#d24b3e")
		"trash_can":
			sb._cyl(r, 0.28, 0.25, 0.9, Vector3(0, 0.45, 0), c if c != "" else "#2f7d4a", 12)
			sb._cyl(r, 0.31, 0.31, 0.06, Vector3(0, 0.93, 0), "#2b2f36", 12)
		"planter":
			sb._box(r, Vector3(1.2, 0.5, 0.5), Vector3(0, 0.25, 0), c if c != "" else "#8a5a34")
			for i25: int in range(5):
				sb._sphere(r, 0.14, Vector3(-0.45 + i25 * 0.22, 0.6, 0), ["#ff5d73", "#ffd23f", "#c86bff"][i25 % 3])
		"lamp_lantern":
			sb._cyl(r, 0.06, 0.1, 3.2, Vector3(0, 1.6, 0), "#22262b", 8)
			sb._box(r, Vector3(0.35, 0.45, 0.35), Vector3(0, 3.45, 0), "#22262b")
			var lt: MeshInstance3D = sb._box(r, Vector3(0.28, 0.36, 0.28), Vector3(0, 3.45, 0), "#fff1b0", false)
			lt.material_override = sb._mat("#fff1b0", 0.4, 1.0, 1.6)
			sb._box(r, Vector3(0.45, 0.08, 0.45), Vector3(0, 3.72, 0), "#22262b")
		"picket_fence":
			for i26: int in range(10):
				sb._box(r, Vector3(0.12, 1.0, 0.04), Vector3(-1.35 + i26 * 0.3, 0.5, 0), c if c != "" else "#f7f5ef")
			for fy: float in [0.3, 0.75]:
				sb._box(r, Vector3(3.0, 0.08, 0.05), Vector3(0, fy, 0.04), c if c != "" else "#f7f5ef")
		"railing":
			for i27: int in range(9):
				sb._box(r, Vector3(0.06, 1.0, 0.06), Vector3(-2.0 + i27 * 0.5, 0.5, 0), "#22262b")
			sb._box(r, Vector3(4.1, 0.06, 0.08), Vector3(0, 1.0, 0), "#22262b")
		"bridge":
			sb._box(r, Vector3(3.2, 0.3, 9.0), Vector3(0, 0.45, 0), c if c != "" else "#b5653c")
			for sx18: float in [-1.55, 1.55]:
				sb._box(r, Vector3(0.25, 0.8, 9.0), Vector3(sx18, 0.95, 0), "#9b4f35")
			for sz5: float in [-3.0, 3.0]:
				sb._box(r, Vector3(3.4, 1.2, 0.6), Vector3(0, -0.2, sz5), "#9b8f80")
		"bus_shelter":
			return false
		"parked_car":
			return false
		_:
			return false
	return true


static func _rot(r: Node3D) -> float:
	return -rad_to_deg(r.rotation.y)


static func _chair(sb: RefCounted, r: Node3D, at: Vector3, c: String, face_deg: float) -> void:
	var n: Node3D = Node3D.new()
	n.position = at
	n.rotation.y = -deg_to_rad(face_deg)
	r.add_child(n)
	sb._box(n, Vector3(0.44, 0.04, 0.42), Vector3(0, 0.40, 0), c)
	sb._box(n, Vector3(0.44, 0.4, 0.04), Vector3(0, 0.66, 0.2), c)
	for lx: float in [-0.19, 0.19]:
		for lz: float in [-0.18, 0.18]:
			sb._box(n, Vector3(0.035, 0.4, 0.035), Vector3(lx, 0.2, lz), "#5a5f66")
