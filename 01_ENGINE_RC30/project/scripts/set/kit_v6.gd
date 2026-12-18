extends RefCounted
## Thu vien chi tiet V0.17 (40 boi canh con lai cua muc 2): nha cap bon, biet thu, nha kho, nha thi dau, ky tuc xa, giang duong,
## cua hang dien thoai / dien may, quan via he, ben xe, tau dien, trong o to, cau vuot, cao toc, duong ham, nha may, kho hang,
## xuong co khi, buu dien, toa an, phong mo, san bong da, san khau, hoi truong, cong vien giai tri, san van dong, studio,
## phong thu am, dong co, canh dong, thac nuoc, dai duong, dao hoang, rung nhiet doi, mat trang.
## Quy uoc nhu kit_v2..v5: mat truoc chi tiet huong -Z cuc bo; spot "dung truoc" nhin ve chi tiet (rot + 180).

const K2: GDScript = preload("res://scripts/set/kit_v2.gd")
const PB: GDScript = preload("res://scripts/set/prop_builder.gd")
const METAL: String = "#9aa4ad"
const DARK: String = "#2b2f36"
const WHITE: String = "#f4f6f8"
const WOOD: String = "#8a5a34"


static func _prop(r: Node3D, model: String, pos: Vector3, yaw: float = 0.0, col: String = "") -> void:
	if not PB.all_models().has(model):
		return
	var n: Node3D = PB.build(model, col)
	n.position = pos
	n.rotation.y = yaw
	r.add_child(n)


static func _still(r: Node3D, model: String, pos: Vector3, yaw: float = 0.0, col: String = "", nm: String = "Still") -> void:
	# do vat / con vat dung yen (khong phai "Prop_<loai>" -> khong bi cho di lang thang)
	if not PB.all_models().has(model):
		return
	var n: Node3D = PB.build(model, col)
	n.position = pos
	n.rotation.y = yaw
	n.name = nm
	r.add_child(n)


static func _stand(sb: RefCounted, r: Node3D, spot_id: String, local: Vector3, cap: int = 1) -> void:
	if spot_id != "":
		sb._add_spot(spot_id, "stand", sb._local_to_world(r, local), K2._rot(r) + 180.0, cap)


static func _stand_back(sb: RefCounted, r: Node3D, spot_id: String, local: Vector3, cap: int = 1) -> void:
	# dung phia sau chi tiet, nhin ra phia truoc (nguoi ban hang, tham phan...)
	if spot_id != "":
		sb._add_spot(spot_id, "stand", sb._local_to_world(r, local), K2._rot(r), cap)


static func _sit(sb: RefCounted, r: Node3D, spot_id: String, local: Vector3, cap: int, h: float, face_back: bool = false) -> void:
	if spot_id != "":
		sb._add_spot(spot_id, "sit", sb._local_to_world(r, local), K2._rot(r) + (180.0 if face_back else 0.0), cap, h)


static func _slot(sb: RefCounted, r: Node3D, slot_id: String, local: Vector3, tags: Array) -> void:
	if slot_id != "":
		sb._add_slot(slot_id, sb._local_to_world(r, local), tags)


static func _glow(sb: RefCounted, mi: MeshInstance3D, col: String, e: float = 0.8) -> void:
	mi.material_override = sb._mat(col, 0.4, 1.0, e)


static func _glass(sb: RefCounted, mi: MeshInstance3D, col: String = "#cfe8f5", a: float = 0.35) -> void:
	mi.material_override = sb._mat(col, 0.05, a)


static func _light(r: Node3D, pos: Vector3, col: String, energy: float, rng: float) -> void:
	var lt: OmniLight3D = OmniLight3D.new()
	lt.light_color = Color(col)
	lt.light_energy = energy
	lt.omni_range = rng
	lt.position = pos
	r.add_child(lt)


static func _spot_light(r: Node3D, pos: Vector3, col: String, energy: float, rng: float, pitch: float) -> void:
	var sl: SpotLight3D = SpotLight3D.new()
	sl.light_color = Color(col)
	sl.light_energy = energy
	sl.spot_range = rng
	sl.spot_angle = 35.0
	sl.position = pos
	sl.rotation.x = pitch
	r.add_child(sl)


static func _seat_row(sb: RefCounted, r: Node3D, n: int, z: float, y0: float, col: String, gap: float = 0.6) -> void:
	for k: int in range(n):
		var p: Vector3 = Vector3((float(k) - float(n - 1) * 0.5) * gap, y0, z)
		sb._box(r, Vector3(gap * 0.85, 0.1, 0.45), p + Vector3(0, 0.45, 0), col)
		sb._box(r, Vector3(gap * 0.85, 0.5, 0.08), p + Vector3(0, 0.72, 0.22), col)


static func build(sb: RefCounted, r: Node3D, piece: String, col: String, text: String, spot_id: String, slot_id: String) -> bool:
	var c: String = col
	match piece:
		# ============================================================ nha o
		"bungalow":
			# nha cap bon: 1 tang, mai ngoi do, hien truoc co cot
			var bw: String = c if c != "" else "#f2e2b8"
			sb._box(r, Vector3(9.0, 3.2, 6.0), Vector3(0, 1.6, 3.0), bw)
			for sz0: float in [-1.0, 1.0]:
				var roof0: MeshInstance3D = sb._box(r, Vector3(9.8, 0.15, 3.9), Vector3(0, 3.95, 3.0 + sz0 * 1.6), "#b5502e")
				roof0.rotation.x = sz0 * 0.42
			sb._box(r, Vector3(9.8, 0.3, 0.3), Vector3(0, 4.7, 3.0), "#8e3a22")
			sb._box(r, Vector3(9.0, 0.2, 2.0), Vector3(0, 0.1, -1.0), "#c9b48a")
			sb._box(r, Vector3(9.4, 0.12, 2.2), Vector3(0, 3.2, -1.0), "#b5502e")
			for sx0: float in [-4.3, -1.5, 1.5, 4.3]:
				sb._box(r, Vector3(0.22, 3.0, 0.22), Vector3(sx0, 1.6, -1.9), WHITE)
			K2._door(sb, r, Vector3(0, 0.2, -0.03), 1.6, 2.3, "#7a4e2c", "#5a3a22")
			for sx1: float in [-3.0, 3.0]:
				K2._window(sb, r, Vector3(sx1, 1.6, -0.03), 1.4, 1.2, "#5a3a22")
			if text != "":
				K2._sign(sb, r, text, Vector3(0, 2.75, -0.08), 1.2, 0.3, "#2e5ea8", "#ffffff", 40)
			_stand(sb, r, spot_id, Vector3(0, 0, -1.2), 3)
		"water_tank":
			for sx2: float in [-0.4, 0.4]:
				for sz2: float in [-0.4, 0.4]:
					sb._box(r, Vector3(0.06, 2.4, 0.06), Vector3(sx2, 1.2, sz2), METAL)
			var tk: MeshInstance3D = sb._cyl(r, 0.55, 0.55, 1.4, Vector3(0, 2.6, 0), c if c != "" else "#c9ced3", 16)
			tk.rotation.z = PI / 2.0
		"iron_gate":
			for sx3: float in [-1.8, 1.8]:
				sb._box(r, Vector3(0.35, 2.2, 0.35), Vector3(sx3, 1.1, 0), "#e8e2d6")
			for k3: int in range(14):
				sb._box(r, Vector3(0.04, 1.7, 0.04), Vector3(-1.5 + float(k3) * 0.23, 0.95, 0), c if c != "" else "#3a4a5a")
			for y3: float in [0.25, 1.75]:
				sb._box(r, Vector3(3.2, 0.06, 0.06), Vector3(0, y3, 0), c if c != "" else "#3a4a5a")
			_stand(sb, r, spot_id, Vector3(0, 0, -0.9), 2)
		"potted_plants":
			for k4: int in range(5):
				var px4: float = -1.2 + float(k4) * 0.6
				sb._cyl(r, 0.18, 0.14, 0.32, Vector3(px4, 0.16, 0), ["#b5653c", "#6e8a9a", "#c9a46a"][k4 % 3], 10)
				sb._sphere(r, 0.24 + float(k4 % 2) * 0.08, Vector3(px4, 0.5, 0), ["#4f9a4a", "#6fb85a", "#e86a8a"][k4 % 3])
		"hedge":
			sb._box(r, Vector3(6.0, 1.2, 0.8), Vector3(0, 0.6, 0), c if c != "" else "#3f8a3a")
			for k5: int in range(6):
				var _t1: MeshInstance3D = sb._sphere(r, 0.45, Vector3(-2.5 + float(k5), 1.15, 0), c if c != "" else "#4a9a44")
				_t1.scale = Vector3(1.0, 0.6, 1.0)
		"garden_light":
			sb._cyl(r, 0.05, 0.06, 0.9, Vector3(0, 0.45, 0), DARK, 8)
			_glow(sb, sb._sphere(r, 0.14, Vector3(0, 1.0, 0), "#fff2c4"), "#fff2c4", 1.5)
		"ladder":
			var l0: Node3D = Node3D.new()
			l0.rotation.x = -0.25
			r.add_child(l0)
			for sx6: float in [-0.25, 0.25]:
				sb._box(l0, Vector3(0.05, 2.6, 0.05), Vector3(sx6, 1.3, 0), c if c != "" else "#c9a63c")
			for k6: int in range(8):
				sb._box(l0, Vector3(0.5, 0.04, 0.04), Vector3(0, 0.3 + float(k6) * 0.3, 0), c if c != "" else "#c9a63c")
		"paint_cans":
			for k7: int in range(6):
				sb._cyl(r, 0.13, 0.13, 0.24, Vector3(-0.35 + float(k7 % 3) * 0.32, 0.12 + float(k7 / 3) * 0.25, float(k7 / 3) * 0.05), ["#d0322b", "#2e86c1", "#f2b51c", WHITE, "#27ae60", "#8e44ad"][k7], 12)
		"covered_furniture":
			sb._box(r, Vector3(1.8, 0.9, 0.9), Vector3(0, 0.45, 0), c if c != "" else "#e8e2d6")
			var _t2: MeshInstance3D = sb._sphere(r, 0.5, Vector3(-1.4, 0.45, 0.1), "#e2dcd0")
			_t2.scale = Vector3(1.0, 0.9, 1.0)
		"old_bicycle":
			for sx8: float in [-0.5, 0.5]:
				var wh8: MeshInstance3D = sb._cyl(r, 0.33, 0.33, 0.04, Vector3(sx8, 0.33, 0), DARK, 18)
				wh8.rotation.x = PI / 2.0
			var fr8: MeshInstance3D = sb._box(r, Vector3(1.0, 0.05, 0.05), Vector3(0, 0.6, 0), c if c != "" else "#7f3a2a")
			fr8.rotation.z = 0.1
			sb._box(r, Vector3(0.25, 0.06, 0.12), Vector3(-0.3, 0.85, 0), DARK)
			sb._box(r, Vector3(0.05, 0.05, 0.5), Vector3(0.45, 0.95, 0), METAL)
		# ============================================================ truong hoc
		"volleyball_net":
			for sx9: float in [-4.5, 4.5]:
				sb._cyl(r, 0.05, 0.05, 2.6, Vector3(sx9, 1.3, 0), METAL, 8)
			_glass(sb, sb._box(r, Vector3(9.0, 0.9, 0.02), Vector3(0, 2.05, 0), "#f4f6f8"), "#f4f6f8", 0.55)
			sb._box(r, Vector3(9.0, 0.06, 0.03), Vector3(0, 2.5, 0), WHITE)
		"scoreboard":
			sb._box(r, Vector3(3.2, 1.6, 0.25), Vector3(0, 0, 0), DARK)
			K2._sign(sb, r, text if text != "" else "HOME 24 : 21 GUEST", Vector3(0, 0.1, -0.14), 3.0, 0.7, DARK, "#ffb347", 48)
			_glow(sb, sb._box(r, Vector3(1.0, 0.25, 0.02), Vector3(0, -0.55, -0.135), "#ff4a3a", false), "#ff4a3a", 0.8)
		"executive_desk":
			sb._box(r, Vector3(2.0, 0.06, 0.9), Vector3(0, 0.76, 0), c if c != "" else "#5a3a22")
			sb._box(r, Vector3(2.0, 0.72, 0.06), Vector3(0, 0.37, -0.42), "#4a2e1a")
			for sx10: float in [-0.95, 0.95]:
				sb._box(r, Vector3(0.08, 0.72, 0.86), Vector3(sx10, 0.37, 0), "#4a2e1a")
			K2._sign(sb, r, text if text != "" else "HIỆU TRƯỞNG", Vector3(0, 0.84, -0.3), 0.55, 0.1, "#c9a63c", "#22262b", 24)
			_prop(r, "laptop", Vector3(0.45, 0.8, 0.05), PI)
			sb._box(r, Vector3(0.6, 0.06, 0.6), Vector3(0, 0.48, 0.75), DARK)
			sb._box(r, Vector3(0.6, 0.9, 0.12), Vector3(0, 0.95, 1.02), DARK)
			K2._chair(sb, r, Vector3(-0.4, 0, -0.85), "#7a4e2c", 180.0)
			K2._chair(sb, r, Vector3(0.4, 0, -0.85), "#7a4e2c", 180.0)
			if spot_id != "":
				sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3(0, 0, 0.75)), K2._rot(r), 1, 0.5)
				sb._add_spot(spot_id + "_guest", "sit", sb._local_to_world(r, Vector3(0, 0, -0.85)), K2._rot(r) + 180.0, 2, 0.42)
			_slot(sb, r, slot_id, Vector3(-0.3, 0.8, 0.0), ["small", "paper", "device", "drink"])
		"flag_stand":
			sb._cyl(r, 0.18, 0.2, 0.08, Vector3(0, 0.04, 0), "#c9a63c", 12)
			sb._cyl(r, 0.02, 0.02, 2.2, Vector3(0, 1.1, 0), "#c9a63c", 8)
			sb._box(r, Vector3(0.9, 0.6, 0.01), Vector3(0.46, 1.85, 0), c if c != "" else "#da251d")
			_glow(sb, sb._box(r, Vector3(0.16, 0.16, 0.012), Vector3(0.46, 1.85, 0), "#ffde00", false), "#ffde00", 0.2)
		"bunk_bed":
			for sx11: float in [-0.48, 0.48]:
				for sz11: float in [-1.0, 1.0]:
					sb._box(r, Vector3(0.06, 1.9, 0.06), Vector3(sx11, 0.95, sz11), METAL)
			for y11: float in [0.4, 1.5]:
				sb._box(r, Vector3(0.95, 0.08, 2.0), Vector3(0, y11, 0), METAL)
				sb._box(r, Vector3(0.9, 0.16, 1.95), Vector3(0, y11 + 0.12, 0), c if c != "" else "#6fa8dc")
				sb._box(r, Vector3(0.5, 0.1, 0.32), Vector3(0, y11 + 0.25, 0.75), WHITE)
			for k11: int in range(4):
				sb._box(r, Vector3(0.04, 0.04, 0.4), Vector3(0.5, 0.55 + float(k11) * 0.3, -0.7), METAL)
			_sit(sb, r, spot_id, Vector3(0, 0, -0.3), 2, 0.55, false)
		"study_desk_pair":
			sb._box(r, Vector3(2.2, 0.04, 0.6), Vector3(0, 0.74, 0), c if c != "" else "#d9c4a0")
			for sx12: float in [-1.05, 0.0, 1.05]:
				sb._box(r, Vector3(0.04, 0.72, 0.56), Vector3(sx12, 0.36, 0), "#a8906c")
			sb._box(r, Vector3(2.2, 0.5, 0.25), Vector3(0, 1.4, 0.2), "#d9c4a0")
			for sx13: float in [-0.55, 0.55]:
				_glow(sb, sb._cyl(r, 0.08, 0.1, 0.06, Vector3(sx13 + 0.3, 1.0, 0.1), "#fff2c4", 10), "#fff2c4", 1.2)
				sb._box(r, Vector3(0.25, 0.04, 0.32), Vector3(sx13 - 0.15, 0.78, -0.05), ["#2e86c1", "#d0322b"][0 if sx13 < 0 else 1])
				K2._chair(sb, r, Vector3(sx13, 0, -0.55), "#2e86c1", 180.0)
			_sit(sb, r, spot_id, Vector3(0, 0, -0.55), 2, 0.42, true)
			_slot(sb, r, slot_id, Vector3(0, 0.77, -0.05), ["small", "paper", "device"])
		"tiered_desks":
			# giang duong: 5 bac, moi bac ban dai + ghe
			for row: int in range(5):
				var zr: float = float(row) * 1.1
				var yr: float = float(row) * 0.32
				sb._box(r, Vector3(9.0, yr + 0.02, 1.1), Vector3(0, yr * 0.5, zr + 0.2), "#8a7a6a")
				sb._box(r, Vector3(8.4, 0.05, 0.4), Vector3(0, yr + 0.75, zr - 0.15), c if c != "" else "#c9a46a")
				sb._box(r, Vector3(8.4, 0.7, 0.04), Vector3(0, yr + 0.38, zr - 0.33), "#a8865a")
				_seat_row(sb, r, 12, zr + 0.3, yr, "#3a5a8a", 0.68)
			if spot_id != "":
				sb._add_spot(spot_id, "stand", sb._local_to_world(r, Vector3(0, 0, -1.0)), K2._rot(r) + 180.0, 3)
				for row2: int in range(5):
					sb._add_spot("%s_%d" % [spot_id, row2 + 1], "sit", sb._local_to_world(r, Vector3(0, float(row2) * 0.32, float(row2) * 1.1 + 0.3)), K2._rot(r), 6, 0.5 + float(row2) * 0.32)
		"lectern":
			var lt0: MeshInstance3D = sb._box(r, Vector3(0.7, 0.08, 0.5), Vector3(0, 1.15, 0.05), c if c != "" else "#6e4a2f")
			lt0.rotation.x = 0.25
			sb._box(r, Vector3(0.6, 1.1, 0.4), Vector3(0, 0.55, 0.1), c if c != "" else "#6e4a2f")
			sb._cyl(r, 0.01, 0.01, 0.35, Vector3(0.2, 1.35, -0.05), DARK, 6)
			sb._sphere(r, 0.04, Vector3(0.2, 1.53, -0.1), DARK)
			if text != "":
				K2._sign(sb, r, text, Vector3(0, 0.7, -0.11), 0.5, 0.3, "#2e5ea8", "#ffffff", 28)
			_stand_back(sb, r, spot_id, Vector3(0, 0, 0.6))
		# ============================================================ cua hang
		"phone_table":
			sb._box(r, Vector3(1.8, 0.9, 0.8), Vector3(0, 0.45, 0), c if c != "" else WHITE)
			sb._box(r, Vector3(1.82, 0.03, 0.82), Vector3(0, 0.915, 0), "#c9d3dc")
			for k14: int in range(6):
				var ph: MeshInstance3D = sb._box(r, Vector3(0.09, 0.17, 0.015), Vector3(-0.7 + float(k14) * 0.28, 1.0, 0.0), DARK)
				ph.rotation.x = -0.6
				var scr14: MeshInstance3D = sb._box(r, Vector3(0.08, 0.15, 0.005), Vector3(-0.7 + float(k14) * 0.28, 1.0, -0.008), ["#4f9fd8", "#9f7fd8", "#4fd8a0"][k14 % 3], false)
				scr14.rotation.x = -0.6
				_glow(sb, scr14, ["#4f9fd8", "#9f7fd8", "#4fd8a0"][k14 % 3], 0.6)
			_stand(sb, r, spot_id, Vector3(0, 0, -0.8), 2)
			_slot(sb, r, slot_id, Vector3(0, 0.95, 0.25), ["small", "device"])
		"phone_wall":
			sb._box(r, Vector3(3.6, 2.2, 0.15), Vector3(0, 1.3, 0.05), c if c != "" else "#22262b")
			for k15: int in range(15):
				var px15: float = -1.4 + float(k15 % 5) * 0.7
				var py15: float = 0.75 + float(k15 / 5) * 0.55
				sb._box(r, Vector3(0.18, 0.34, 0.02), Vector3(px15, py15, -0.04), "#3a3f46")
				_glow(sb, sb._box(r, Vector3(0.16, 0.3, 0.01), Vector3(px15, py15, -0.055), ["#4f9fd8", "#d87f9f", "#f2b51c", "#4fd8a0", "#9f7fd8"][k15 % 5], false), ["#4f9fd8", "#d87f9f", "#f2b51c", "#4fd8a0", "#9f7fd8"][k15 % 5], 0.5)
			K2._sign(sb, r, text if text != "" else "SMART PHONE", Vector3(0, 2.25, -0.04), 2.4, 0.3, "#22262b", "#ffffff", 40)
		"tv_wall":
			sb._box(r, Vector3(5.0, 2.6, 0.15), Vector3(0, 1.5, 0.05), "#3a3f46")
			for k16: int in range(6):
				var tx: float = -1.6 + float(k16 % 3) * 1.6
				var ty: float = 1.0 + float(k16 / 3) * 1.0
				sb._box(r, Vector3(1.45, 0.85, 0.05), Vector3(tx, ty, -0.05), DARK)
				_glow(sb, sb._box(r, Vector3(1.38, 0.78, 0.01), Vector3(tx, ty, -0.08), ["#3fa0d8", "#5fc878", "#e8a03a", "#d85f7f", "#7f8fe8", "#4fd8c8"][k16], false), ["#3fa0d8", "#5fc878", "#e8a03a", "#d85f7f", "#7f8fe8", "#4fd8c8"][k16], 0.7)
			_stand(sb, r, spot_id, Vector3(0, 0, -1.4), 3)
		"appliance_row":
			for k17: int in range(4):
				var ax: float = -2.1 + float(k17) * 1.4
				if k17 % 2 == 0:
					sb._box(r, Vector3(0.8, 1.8, 0.7), Vector3(ax, 0.9, 0), [WHITE, "#c9ced3"][k17 / 2])
					sb._box(r, Vector3(0.03, 0.5, 0.04), Vector3(ax + 0.32, 1.25, -0.37), METAL)
					sb._box(r, Vector3(0.78, 0.02, 0.02), Vector3(ax, 1.15, -0.36), "#b8c0c8")
				else:
					sb._box(r, Vector3(0.7, 0.9, 0.65), Vector3(ax, 0.45, 0), WHITE)
					var dr: MeshInstance3D = sb._cyl(r, 0.24, 0.24, 0.03, Vector3(ax, 0.45, -0.33), "#8fb8d0", 18)
					dr.rotation.x = PI / 2.0
				sb._box(r, Vector3(0.4, 0.15, 0.01), Vector3(ax, 0.06 + (1.8 if k17 % 2 == 0 else 0.9) - 0.2, -0.36), "#f2b51c", false)
			_stand(sb, r, spot_id, Vector3(0, 0, -1.0), 3)
		"laptop_table":
			sb._box(r, Vector3(2.0, 0.85, 0.8), Vector3(0, 0.425, 0), c if c != "" else "#e8e2d6")
			for k18: int in range(4):
				_prop(r, "laptop", Vector3(-0.75 + float(k18) * 0.5, 0.87, 0.0), PI)
			_stand(sb, r, spot_id, Vector3(0, 0, -0.8), 2)
		"food_cart":
			sb._box(r, Vector3(1.6, 0.9, 0.8), Vector3(0, 0.75, 0), c if c != "" else "#2e86c1")
			_glass(sb, sb._box(r, Vector3(1.5, 0.5, 0.7), Vector3(0, 1.45, 0), "#e8f4ff"), "#e8f4ff", 0.35)
			sb._box(r, Vector3(1.6, 0.05, 0.8), Vector3(0, 1.72, 0), WHITE)
			for k19: int in range(5):
				sb._box(r, Vector3(0.24, 0.08, 0.1), Vector3(-0.5 + float(k19) * 0.25, 1.25, -0.05), "#e0b060")
			for sx19: float in [-0.6, 0.6]:
				var wh19: MeshInstance3D = sb._cyl(r, 0.25, 0.25, 0.06, Vector3(sx19, 0.25, 0.42), DARK, 14)
				wh19.rotation.x = PI / 2.0
			K2._sign(sb, r, text if text != "" else "BÁNH MÌ", Vector3(0, 1.95, -0.02), 1.4, 0.35, "#d0322b", "#ffde00", 48)
			sb._box(r, Vector3(0.04, 0.45, 0.04), Vector3(-0.78, 1.95, 0), METAL)
			sb._box(r, Vector3(0.04, 0.45, 0.04), Vector3(0.78, 1.95, 0), METAL)
			_stand_back(sb, r, spot_id, Vector3(0, 0, 0.8))
			if spot_id != "":
				sb._add_spot(spot_id + "_front", "stand", sb._local_to_world(r, Vector3(0, 0, -0.9)), K2._rot(r) + 180.0, 3)
			_slot(sb, r, slot_id, Vector3(0.4, 1.22, -0.25), ["small", "food"])
		"plastic_stools":
			# ban + ghe nhua thap kieu via he
			sb._box(r, Vector3(0.7, 0.04, 0.7), Vector3(0, 0.45, 0), c if c != "" else "#2e86c1")
			for sx20: float in [-0.3, 0.3]:
				for sz20: float in [-0.3, 0.3]:
					sb._box(r, Vector3(0.04, 0.43, 0.04), Vector3(sx20, 0.215, sz20), c if c != "" else "#2e86c1")
			for k20: int in range(4):
				var a20: float = float(k20) * PI / 2.0
				var sp20: Vector3 = Vector3(cos(a20) * 0.65, 0, sin(a20) * 0.65)
				sb._cyl(r, 0.17, 0.15, 0.28, sp20 + Vector3(0, 0.14, 0), ["#d0322b", "#f2b51c", "#d0322b", "#27ae60"][k20], 12)
			_prop(r, "pho_bowl", Vector3(0.1, 0.47, 0.05))
			if spot_id != "":
				sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3(0, 0, -0.65)), K2._rot(r) + 180.0, 2, 0.28)
				sb._add_spot(spot_id + "_b", "sit", sb._local_to_world(r, Vector3(0, 0, 0.65)), K2._rot(r), 2, 0.28)
			_slot(sb, r, slot_id, Vector3(-0.15, 0.48, 0.0), ["small", "food", "drink"])
		"grill_stall":
			sb._box(r, Vector3(1.4, 0.8, 0.6), Vector3(0, 0.4, 0), "#7d8790")
			sb._box(r, Vector3(1.3, 0.12, 0.5), Vector3(0, 0.86, 0), DARK)
			_glow(sb, sb._box(r, Vector3(1.2, 0.02, 0.4), Vector3(0, 0.93, 0), "#ff6a2a", false), "#ff6a2a", 1.5)
			for k21: int in range(8):
				sb._box(r, Vector3(0.04, 0.03, 0.42), Vector3(-0.5 + float(k21) * 0.14, 0.96, 0), "#c9935f")
			_light(r, Vector3(0, 1.3, 0), "#ffa24a", 1.2, 3.0)
			_stand_back(sb, r, spot_id, Vector3(0, 0, 0.7))
		"street_lights_string":
			for k22: int in range(12):
				_glow(sb, sb._sphere(r, 0.07, Vector3(-5.5 + float(k22), 3.0 - absf(sin(float(k22) * 0.52)) * 0.4, 0), ["#ffd166", "#ff8c66", "#7fd1ff"][k22 % 3]), ["#ffd166", "#ff8c66", "#7fd1ff"][k22 % 3], 2.5)
			for sx22: float in [-6.0, 6.0]:
				sb._cyl(r, 0.05, 0.05, 3.2, Vector3(sx22, 1.6, 0), DARK, 6)
		# ============================================================ giao thong
		"road_strip":
			# duong 2 chieu 40 m (truc X): 2 lan + vach giua + via he 2 ben
			sb._box(r, Vector3(40.0, 0.02, 7.0), Vector3(0, 0.01, 0), "#4a4d52", false)
			for k23: int in range(14):
				sb._box(r, Vector3(1.6, 0.025, 0.12), Vector3(-19.0 + float(k23) * 3.0, 0.02, 0), WHITE, false)
			for sz23: float in [-1.0, 1.0]:
				sb._box(r, Vector3(40.0, 0.15, 2.6), Vector3(0, 0.075, sz23 * 4.8), "#c9c6bf", false)
				sb._box(r, Vector3(40.0, 0.16, 0.12), Vector3(0, 0.08, sz23 * 3.5), "#9b9a96", false)
		"terminal_canopy":
			for k24: int in range(6):
				sb._box(r, Vector3(0.3, 4.0, 0.3), Vector3(-12.5 + float(k24) * 5.0, 2.0, 3.0), METAL)
			sb._box(r, Vector3(28.0, 0.3, 8.0), Vector3(0, 4.15, 0), c if c != "" else "#e8ecef")
			sb._box(r, Vector3(28.0, 0.12, 8.0), Vector3(0, 3.95, 0), "#2e86c1")
			for k25: int in range(5):
				sb._box(r, Vector3(0.12, 0.02, 7.0), Vector3(-10.0 + float(k25) * 5.0, 0.02, 0), "#f2d27a", false)
				K2._sign(sb, r, "%d" % (k25 + 1), Vector3(-12.5 + float(k25) * 5.0, 3.6, 3.0 - 0.17), 0.5, 0.4, "#2e86c1", "#ffffff", 40)
		"ticket_booth":
			sb._box(r, Vector3(2.0, 2.4, 1.6), Vector3(0, 1.2, 0.4), c if c != "" else "#d0322b")
			sb._box(r, Vector3(2.2, 0.15, 1.8), Vector3(0, 2.47, 0.4), WHITE)
			_glass(sb, sb._box(r, Vector3(1.4, 0.8, 0.04), Vector3(0, 1.5, -0.41), "#cfe8f5"))
			sb._box(r, Vector3(1.5, 0.05, 0.3), Vector3(0, 1.05, -0.5), WHITE)
			K2._sign(sb, r, text if text != "" else "BÁN VÉ", Vector3(0, 2.15, -0.42), 1.6, 0.3, "#ffffff", "#d0322b", 40)
			_stand(sb, r, spot_id, Vector3(0, 0, -1.0), 3)
			if spot_id != "":
				sb._add_spot(spot_id + "_seller", "stand", sb._local_to_world(r, Vector3(0, 0, 0.4)), K2._rot(r), 1)
		"metro_bench":
			# ghe dai doc thanh tau dien (8 m)
			sb._box(r, Vector3(0.5, 0.45, 8.0), Vector3(0, 0.225, 0), "#7d8790")
			sb._box(r, Vector3(0.48, 0.08, 8.0), Vector3(0, 0.47, 0), c if c != "" else "#2e86c1")
			sb._box(r, Vector3(0.08, 0.5, 8.0), Vector3(0.22, 0.76, 0), c if c != "" else "#2e86c1")
			if spot_id != "":
				sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3(0, 0, 0)), K2._rot(r) - 90.0, 6, 0.5)
		"metro_fittings":
			for k26: int in range(6):
				sb._cyl(r, 0.025, 0.025, 2.2, Vector3(0, 1.1, -5.0 + float(k26) * 2.0), METAL, 8)
			for sx26: float in [-0.5, 0.5]:
				sb._box(r, Vector3(0.03, 0.03, 13.0), Vector3(sx26, 2.0, 0), METAL)
				for k27: int in range(10):
					sb._box(r, Vector3(0.02, 0.18, 0.02), Vector3(sx26, 1.88, -5.4 + float(k27) * 1.2), METAL)
					sb._box(r, Vector3(0.1, 0.02, 0.1), Vector3(sx26, 1.78, -5.4 + float(k27) * 1.2), "#f2b51c")
			K2._sign(sb, r, text if text != "" else "LINE 2: BẾN THÀNH - SUỐI TIÊN", Vector3(1.38, 1.9, 0), 3.0, 0.3, "#22262b", "#7fd1ff", 32)
			for k28: int in range(3):
				_glow(sb, sb._box(r, Vector3(0.5, 0.04, 3.6), Vector3(0, 2.33, -4.5 + float(k28) * 4.5), "#fffbe8", false), "#fffbe8", 1.2)
		"tunnel_view":
			# ngoai cua so tau dien: tuong ham toi + den chay
			for sx29: float in [-1.0, 1.0]:
				sb._box(r, Vector3(0.3, 4.0, 40.0), Vector3(sx29 * 3.2, 1.2, 0), "#3a3f46")
				for k29: int in range(10):
					_glow(sb, sb._box(r, Vector3(0.1, 0.1, 0.6), Vector3(sx29 * 3.0, 2.0, -18.0 + float(k29) * 4.0), "#ffd88a", false), "#ffd88a", 2.0)
		"car_cabin":
			# khoang o to nhin tu trong: tap-lo, vo lang, 2 ghe truoc, 1 ghe sau (o to dai 3.4 m, rong 1.7 m)
			sb._box(r, Vector3(1.7, 0.55, 0.5), Vector3(0, 0.75, -1.35), DARK)
			_glow(sb, sb._box(r, Vector3(0.35, 0.2, 0.02), Vector3(0.0, 0.95, -1.09), "#4f9fd8", false), "#4f9fd8", 0.6)
			_glow(sb, sb._box(r, Vector3(0.3, 0.1, 0.02), Vector3(-0.42, 0.98, -1.09), "#ffb347", false), "#ffb347", 0.4)
			var sw30: MeshInstance3D = sb._cyl(r, 0.19, 0.19, 0.03, Vector3(-0.42, 1.0, -0.98), DARK, 18)
			sw30.rotation.x = 1.2
			for sx30: float in [-0.42, 0.42]:
				sb._box(r, Vector3(0.5, 0.15, 0.5), Vector3(sx30, 0.4, -0.3), c if c != "" else "#4a4d52")
				var bk30: MeshInstance3D = sb._box(r, Vector3(0.5, 0.7, 0.12), Vector3(sx30, 0.8, -0.02), c if c != "" else "#4a4d52")
				bk30.rotation.x = 0.15
				sb._box(r, Vector3(0.28, 0.18, 0.1), Vector3(sx30, 1.25, 0.06), c if c != "" else "#4a4d52")
			sb._box(r, Vector3(1.5, 0.15, 0.55), Vector3(0, 0.42, 0.85), c if c != "" else "#4a4d52")
			sb._box(r, Vector3(1.5, 0.6, 0.12), Vector3(0, 0.8, 1.15), c if c != "" else "#4a4d52")
			sb._box(r, Vector3(0.18, 0.3, 0.5), Vector3(0, 0.55, -0.6), "#3a3f46")
			sb._box(r, Vector3(0.06, 0.06, 0.2), Vector3(0, 1.55, -1.25), DARK)
			sb._box(r, Vector3(0.22, 0.07, 0.02), Vector3(0, 1.5, -1.15), "#cfe8f5")
			if spot_id != "":
				sb._add_spot(spot_id + "_driver", "sit", sb._local_to_world(r, Vector3(-0.42, 0, -0.3)), K2._rot(r), 1, 0.48)
				sb._add_spot(spot_id + "_front", "sit", sb._local_to_world(r, Vector3(0.42, 0, -0.3)), K2._rot(r), 1, 0.48)
				sb._add_spot(spot_id + "_back", "sit", sb._local_to_world(r, Vector3(0, 0, 0.85)), K2._rot(r), 2, 0.5)
				sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3(-0.42, 0, -0.3)), K2._rot(r), 1, 0.48)
		"overpass":
			# cau vuot di bo: san 3 m o cao 5 m qua duong, 2 cau thang
			for sx31: float in [-5.0, 5.0]:
				for sz31: float in [-1.2, 1.2]:
					sb._box(r, Vector3(0.4, 5.0, 0.4), Vector3(sx31, 2.5, sz31), "#c9c6bf")
			sb._box(r, Vector3(14.0, 0.4, 3.0), Vector3(0, 5.2, 0), c if c != "" else "#d0d4d8")
			for sz32: float in [-1.45, 1.45]:
				sb._box(r, Vector3(14.0, 1.1, 0.08), Vector3(0, 5.95, sz32), "#2e86c1")
			K2._sign(sb, r, text if text != "" else "CẦU VƯỢT ĐI BỘ", Vector3(0, 5.6, -1.52), 3.0, 0.5, "#2e86c1", "#ffffff", 48)
			for sxs: float in [-1.0, 1.0]:
				for k32: int in range(16):
					sb._box(r, Vector3(0.3, 0.33 * float(k32 + 1), 2.0), Vector3(sxs * (7.15 + float(k32) * 0.3), 0.165 * float(k32 + 1), 0), "#b8b4ad")
		"highway":
			# cao toc 4 lan (truc X, 60 m) + dai phan cach + lan khan cap
			sb._box(r, Vector3(60.0, 0.02, 16.0), Vector3(0, 0.01, 0), "#45484d", false)
			sb._box(r, Vector3(60.0, 0.8, 0.5), Vector3(0, 0.4, 0), "#c9c6bf")
			for sz33: float in [-1.0, 1.0]:
				for ln: int in range(1, 2):
					for k33: int in range(20):
						sb._box(r, Vector3(2.0, 0.025, 0.12), Vector3(-29.0 + float(k33) * 3.0, 0.02, sz33 * (0.6 + float(ln) * 3.5)), WHITE, false)
				sb._box(r, Vector3(60.0, 0.025, 0.15), Vector3(0, 0.02, sz33 * 7.6), "#f2d27a", false)
				for k34: int in range(12):
					sb._box(r, Vector3(0.12, 0.7, 0.12), Vector3(-27.5 + float(k34) * 5.0, 0.35, sz33 * 8.3), METAL)
				sb._box(r, Vector3(60.0, 0.3, 0.06), Vector3(0, 0.6, sz33 * 8.3), METAL)
		"sign_gantry":
			for sz35: float in [-8.6, 8.6]:
				sb._box(r, Vector3(0.35, 6.5, 0.35), Vector3(0, 3.25, sz35), METAL)
			sb._box(r, Vector3(0.4, 0.4, 17.6), Vector3(0, 6.3, 0), METAL)
			for k35: int in range(2):
				sb._box(r, Vector3(0.12, 1.6, 4.5), Vector3(-0.25, 5.4, -4.0 + float(k35) * 8.0), "#1f7a3a")
				K2._sign(sb, r, ["HÀ NỘI 45 km", "HẢI PHÒNG 80 km"][k35], Vector3(-0.32, 5.4, -4.0 + float(k35) * 8.0), 4.0, 1.2, "#1f7a3a", "#ffffff", 64)
		"tunnel_lights":
			for k36: int in range(12):
				_glow(sb, sb._box(r, Vector3(0.3, 0.1, 1.2), Vector3(-2.5, 5.2, -16.5 + float(k36) * 3.0), "#ffd88a", false), "#ffd88a", 2.0)
				_glow(sb, sb._box(r, Vector3(0.3, 0.1, 1.2), Vector3(2.5, 5.2, -16.5 + float(k36) * 3.0), "#ffd88a", false), "#ffd88a", 2.0)
			for k37: int in range(4):
				_light(r, Vector3(0, 4.5, -13.5 + float(k37) * 9.0), "#ffd08a", 1.6, 10.0)
			for k38: int in range(8):
				sb._box(r, Vector3(0.2, 0.025, 2.0), Vector3(0, 0.02, -14.0 + float(k38) * 4.0), "#f2d27a", false)
			for sx38: float in [-1.0, 1.0]:
				sb._box(r, Vector3(0.6, 0.25, 34.0), Vector3(sx38 * 4.7, 0.125, 0), "#9b9a96")
				for k39: int in range(6):
					_glow(sb, sb._box(r, Vector3(0.05, 0.3, 0.2), Vector3(sx38 * 4.95, 1.0, -15.0 + float(k39) * 6.0), "#3fd08f", false), "#3fd08f", 1.0)
		"tunnel_arch":
			# vom ham (cung 7 doan) dat o hai dau
			for k40: int in range(9):
				var a40: float = float(k40) / 8.0 * PI
				var seg40: MeshInstance3D = sb._box(r, Vector3(2.2, 0.6, 0.8), Vector3(cos(a40) * 5.6, sin(a40) * 3.0 + 3.0, 0), "#7d8790")
				seg40.rotation.z = a40 + PI / 2.0
			K2._sign(sb, r, text if text != "" else "HẦM HẢI VÂN", Vector3(0, 6.6, -0.42), 3.5, 0.6, "#1f7a3a", "#ffffff", 56)
		# ============================================================ cong viec
		"conveyor":
			sb._box(r, Vector3(8.0, 0.12, 0.9), Vector3(0, 0.85, 0), DARK)
			for sz41: float in [-0.5, 0.5]:
				sb._box(r, Vector3(8.0, 0.18, 0.06), Vector3(0, 0.9, sz41), "#f2b51c")
			for k41: int in range(6):
				sb._box(r, Vector3(0.1, 0.8, 0.8), Vector3(-3.6 + float(k41) * 1.44, 0.4, 0), METAL)
			for k42: int in range(7):
				sb._box(r, Vector3(0.45, 0.35, 0.45), Vector3(-3.3 + float(k42) * 1.1, 1.09, 0), "#c9935f")
				sb._box(r, Vector3(0.46, 0.06, 0.1), Vector3(-3.3 + float(k42) * 1.1, 1.27, 0), "#a8774b")
			_stand(sb, r, spot_id, Vector3(0, 0, -1.0), 3)
		"factory_machine":
			sb._box(r, Vector3(2.2, 2.4, 1.8), Vector3(0, 1.2, 0), c if c != "" else "#2e86c1")
			sb._box(r, Vector3(1.6, 0.6, 1.0), Vector3(0, 2.7, 0), "#245f8c")
			_glass(sb, sb._box(r, Vector3(1.2, 0.7, 0.04), Vector3(0, 1.4, -0.92), "#cfe8f5"))
			_glow(sb, sb._box(r, Vector3(0.4, 0.25, 0.02), Vector3(0.7, 1.9, -0.92), "#3fd08f", false), "#3fd08f", 0.6)
			for k43: int in range(3):
				_glow(sb, sb._sphere(r, 0.05, Vector3(-0.8 + float(k43) * 0.15, 2.0, -0.92), ["#d0322b", "#f2b51c", "#27ae60"][k43]), ["#d0322b", "#f2b51c", "#27ae60"][k43], 1.5)
			sb._box(r, Vector3(2.6, 0.02, 2.2), Vector3(0, 0.011, 0), "#f2d27a", false)
			_stand(sb, r, spot_id, Vector3(0.3, 0, -1.4))
		"forklift":
			sb._box(r, Vector3(1.1, 0.8, 1.6), Vector3(0, 0.65, 0.2), c if c != "" else "#f2b51c")
			sb._box(r, Vector3(1.0, 0.06, 1.0), Vector3(0, 2.1, 0.3), DARK)
			for sx44: float in [-0.48, 0.48]:
				sb._box(r, Vector3(0.05, 1.5, 0.05), Vector3(sx44, 1.35, -0.15), DARK)
				sb._box(r, Vector3(0.05, 1.5, 0.05), Vector3(sx44, 1.35, 0.75), DARK)
				for sz44: float in [-0.35, 0.7]:
					var wh44: MeshInstance3D = sb._cyl(r, 0.25, 0.25, 0.2, Vector3(sx44 * 1.1, 0.25, sz44), DARK, 14)
					wh44.rotation.z = PI / 2.0
			sb._box(r, Vector3(0.9, 2.2, 0.1), Vector3(0, 1.1, -0.65), DARK)
			for sx45: float in [-0.3, 0.3]:
				sb._box(r, Vector3(0.12, 0.05, 1.1), Vector3(sx45, 0.12, -1.2), METAL)
			sb._box(r, Vector3(0.5, 0.4, 0.5), Vector3(0, 1.2, 0.4), DARK)
		"pallet_rack":
			for k46: int in range(3):
				sb._box(r, Vector3(0.12, 4.5, 0.12), Vector3(-2.4 + float(k46) * 2.4, 2.25, -0.5), "#e2733a")
				sb._box(r, Vector3(0.12, 4.5, 0.12), Vector3(-2.4 + float(k46) * 2.4, 2.25, 0.5), "#e2733a")
			for y46: float in [0.15, 1.6, 3.05]:
				sb._box(r, Vector3(4.9, 0.12, 0.1), Vector3(0, y46, -0.5), "#2e86c1")
				sb._box(r, Vector3(4.9, 0.12, 0.1), Vector3(0, y46, 0.5), "#2e86c1")
				for sx46: float in [-1.2, 1.2]:
					sb._box(r, Vector3(1.9, 0.12, 1.0), Vector3(sx46, y46 + 0.12, 0), "#c9a46a")
					sb._box(r, Vector3(1.7, 1.0, 0.9), Vector3(sx46, y46 + 0.68, 0), ["#c9935f", "#b5844f", "#d9a86a"][int(y46) % 3])
			_stand(sb, r, spot_id, Vector3(0, 0, -1.2), 2)
		"pallet_stack":
			for k47: int in range(3):
				sb._box(r, Vector3(1.2, 0.14, 1.0), Vector3(0, 0.07 + float(k47) * 0.16, 0), "#c9a46a")
			sb._box(r, Vector3(1.1, 0.9, 0.9), Vector3(0, 0.95, 0), c if c != "" else "#c9935f")
			_glass(sb, sb._box(r, Vector3(1.12, 0.92, 0.92), Vector3(0, 0.95, 0), "#e8f4ff"), "#e8f4ff", 0.25)
		"floor_lines":
			for sx48: float in [-1.0, 1.0]:
				sb._box(r, Vector3(0.12, 0.02, 20.0), Vector3(sx48 * 2.0, 0.012, 0), "#f2d27a", false)
			for k48: int in range(5):
				var ar: MeshInstance3D = sb._box(r, Vector3(0.5, 0.021, 0.12), Vector3(0, 0.013, -8.0 + float(k48) * 4.0), WHITE, false)
				ar.rotation.y = 0.0
		"lathe":
			sb._box(r, Vector3(2.0, 0.8, 0.6), Vector3(0, 0.4, 0), "#3f6a5a")
			sb._box(r, Vector3(2.1, 0.12, 0.5), Vector3(0, 0.86, 0), METAL)
			sb._box(r, Vector3(0.5, 0.5, 0.45), Vector3(-0.75, 1.15, 0), "#3f6a5a")
			var ch49: MeshInstance3D = sb._cyl(r, 0.12, 0.12, 0.15, Vector3(-0.42, 1.12, 0), METAL, 14)
			ch49.rotation.z = PI / 2.0
			var wp49: MeshInstance3D = sb._cyl(r, 0.05, 0.05, 0.6, Vector3(0.0, 1.12, 0), "#c9a63c", 10)
			wp49.rotation.z = PI / 2.0
			sb._box(r, Vector3(0.3, 0.35, 0.3), Vector3(0.55, 1.08, 0), "#3f6a5a")
			_stand(sb, r, spot_id, Vector3(0, 0, -0.8))
		"welding_station":
			sb._box(r, Vector3(1.4, 0.05, 0.8), Vector3(0, 0.85, 0), METAL)
			for sx50: float in [-0.65, 0.65]:
				sb._box(r, Vector3(0.05, 0.85, 0.75), Vector3(sx50, 0.42, 0), DARK)
			sb._box(r, Vector3(0.6, 0.06, 0.3), Vector3(0, 0.9, 0), "#7d8790")
			_glow(sb, sb._sphere(r, 0.06, Vector3(0.05, 0.96, 0), "#bfe8ff"), "#bfe8ff", 6.0)
			_light(r, Vector3(0.05, 1.1, 0), "#9fd8ff", 1.5, 4.0)
			for k50: int in range(6):
				_glow(sb, sb._box(r, Vector3(0.01, 0.01, 0.12), Vector3(0.05 + sin(float(k50)) * 0.1, 1.0 + float(k50 % 3) * 0.04, cos(float(k50) * 1.7) * 0.1), "#ffd84a", false), "#ffd84a", 4.0)
			sb._box(r, Vector3(0.5, 0.6, 0.4), Vector3(0.9, 0.3, 0.2), "#d0322b")
			_stand(sb, r, spot_id, Vector3(0, 0, -0.8))
		"toolbox":
			sb._box(r, Vector3(0.9, 1.1, 0.5), Vector3(0, 0.55, 0), c if c != "" else "#d0322b")
			for k51: int in range(5):
				sb._box(r, Vector3(0.84, 0.02, 0.01), Vector3(0, 0.25 + float(k51) * 0.18, -0.255), "#7a1f1a", false)
				sb._box(r, Vector3(0.3, 0.03, 0.03), Vector3(0, 0.3 + float(k51) * 0.18, -0.27), METAL)
			for k52: int in range(4):
				sb._cyl(r, 0.04, 0.04, 0.1, Vector3(-0.3 + float(k52) * 0.2, 0.1, 0.0), DARK, 8)
		"post_counter":
			sb._box(r, Vector3(5.0, 1.1, 0.7), Vector3(0, 0.55, 0), c if c != "" else "#f2b51c")
			sb._box(r, Vector3(5.05, 0.05, 0.75), Vector3(0, 1.12, 0), "#e8e2d6")
			for k53: int in range(3):
				K2._sign(sb, r, ["GỬI HÀNG", "TEM - THƯ", "NHẬN HÀNG"][k53], Vector3(-1.65 + float(k53) * 1.65, 1.8, 0.2), 1.3, 0.25, "#2e5ea8", "#ffffff", 32)
				sb._box(r, Vector3(0.35, 0.25, 0.3), Vector3(-1.65 + float(k53) * 1.65 + 0.4, 1.27, 0.15), DARK)
				if spot_id != "":
					sb._add_spot("%s_%02d" % [spot_id, k53 + 1], "stand", sb._local_to_world(r, Vector3(-1.65 + float(k53) * 1.65, 0, 0.75)), K2._rot(r), 1)
					sb._add_spot("%s_%02d_client" % [spot_id, k53 + 1], "stand", sb._local_to_world(r, Vector3(-1.65 + float(k53) * 1.65, 0, -0.75)), K2._rot(r) + 180.0, 1)
			_prop(r, "gift", Vector3(-1.2, 1.15, -0.15))
			if spot_id != "":
				sb._add_spot(spot_id, "stand", sb._local_to_world(r, Vector3(0, 0, -1.6)), K2._rot(r) + 180.0, 3)
			_slot(sb, r, slot_id, Vector3(0.3, 1.15, -0.2), ["small", "paper", "box", "money"])
		"parcel_shelf":
			sb._box(r, Vector3(3.0, 2.2, 0.5), Vector3(0, 1.1, 0.05), "#d9dde2")
			for k54: int in range(12):
				var ps: float = 0.25 + fmod(float(k54) * 0.17, 0.2)
				sb._box(r, Vector3(ps * 1.4, ps, ps), Vector3(-1.1 + float(k54 % 4) * 0.72, 0.1 + float(k54 / 4) * 0.7 + ps * 0.5, -0.1), ["#c9935f", "#b5844f", "#d9a86a"][k54 % 3])
				sb._box(r, Vector3(ps * 0.6, ps * 0.3, 0.005), Vector3(-1.1 + float(k54 % 4) * 0.72, 0.1 + float(k54 / 4) * 0.7 + ps * 0.5, -0.1 - ps * 0.5 - 0.003), WHITE, false)
		"judge_bench":
			sb._box(r, Vector3(4.0, 1.5, 1.0), Vector3(0, 0.75, 0), c if c != "" else "#5a3a22")
			sb._box(r, Vector3(4.1, 0.08, 1.1), Vector3(0, 1.54, 0), "#4a2e1a")
			sb._box(r, Vector3(4.0, 0.4, 1.2), Vector3(0, 0.2, 0.9), "#5a3a22")
			sb._box(r, Vector3(0.8, 1.6, 0.14), Vector3(0, 1.4, 1.3), "#3a2a1a")
			K2._sign(sb, r, text if text != "" else "TÒA ÁN NHÂN DÂN", Vector3(0, 3.1, 1.5), 3.6, 0.5, "#7a1f1a", "#ffde00", 48)
			sb._cyl(r, 0.04, 0.04, 0.16, Vector3(0.5, 1.6, 0.1), "#6e4a2f", 8)
			if spot_id != "":
				sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3(0, 0.4, 0.95)), K2._rot(r), 3, 0.9)
		"witness_stand":
			sb._box(r, Vector3(1.2, 1.1, 1.0), Vector3(0, 0.55, 0), c if c != "" else "#5a3a22")
			sb._box(r, Vector3(1.0, 0.2, 0.8), Vector3(0, 0.1, 0.1), "#4a2e1a")
			_stand_back(sb, r, spot_id, Vector3(0, 0, 0.75))
		"court_pews":
			for row3: int in range(3):
				var zp: float = float(row3) * 1.2
				sb._box(r, Vector3(4.5, 0.08, 0.5), Vector3(0, 0.45, zp), c if c != "" else "#6e4a2f")
				sb._box(r, Vector3(4.5, 0.6, 0.08), Vector3(0, 0.78, zp + 0.25), c if c != "" else "#6e4a2f")
				for sx55: float in [-2.2, 2.2]:
					sb._box(r, Vector3(0.08, 0.95, 0.6), Vector3(sx55, 0.47, zp), "#4a2e1a")
				if spot_id != "":
					sb._add_spot("%s_%d" % [spot_id, row3 + 1], "sit", sb._local_to_world(r, Vector3(0, 0, zp - 0.02)), K2._rot(r), 4, 0.48)
			if spot_id != "":
				sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3(0, 0, -0.02)), K2._rot(r), 4, 0.48)
		"lawyer_table":
			sb._box(r, Vector3(2.2, 0.05, 0.8), Vector3(0, 0.76, 0), c if c != "" else "#6e4a2f")
			for sx56: float in [-1.0, 1.0]:
				sb._box(r, Vector3(0.08, 0.74, 0.7), Vector3(sx56, 0.37, 0), "#4a2e1a")
			_prop(r, "notebook", Vector3(-0.4, 0.79, 0.0))
			for sx57: float in [-0.5, 0.5]:
				K2._chair(sb, r, Vector3(sx57, 0, 0.65), "#22262b", 0.0)
			_sit(sb, r, spot_id, Vector3(0, 0, 0.65), 2, 0.42)
			_slot(sb, r, slot_id, Vector3(0.3, 0.79, 0.0), ["small", "paper"])
		"operating_table":
			sb._cyl(r, 0.2, 0.3, 0.8, Vector3(0, 0.4, 0), METAL, 12)
			sb._box(r, Vector3(0.65, 0.12, 2.0), Vector3(0, 0.86, 0), "#3f8a8a")
			sb._box(r, Vector3(0.6, 0.02, 1.8), Vector3(0, 0.93, 0), "#7fc6c6", false)
			if spot_id != "":
				sb._add_spot(spot_id, "stand", sb._local_to_world(r, Vector3(0.75, 0, 0)), K2._rot(r) - 90.0, 2)
				sb._add_spot(spot_id + "_b", "stand", sb._local_to_world(r, Vector3(-0.75, 0, 0)), K2._rot(r) + 90.0, 2)
		"surgical_light":
			sb._cyl(r, 0.06, 0.06, 0.6, Vector3(0, 2.7, 0), METAL, 8)
			var arm58: MeshInstance3D = sb._box(r, Vector3(0.9, 0.06, 0.06), Vector3(0.4, 2.4, 0), METAL)
			arm58.rotation.z = 0.3
			sb._cyl(r, 0.45, 0.35, 0.15, Vector3(0.8, 2.15, 0), WHITE, 18)
			_glow(sb, sb._cyl(r, 0.3, 0.3, 0.02, Vector3(0.8, 2.07, 0), "#fffdf0", 18), "#fffdf0", 3.0)
			_spot_light(r, Vector3(0.8, 2.05, 0), "#fffdf0", 3.0, 4.0, -PI / 2.0)
		"instrument_tray":
			sb._box(r, Vector3(0.8, 0.04, 0.5), Vector3(0, 1.0, 0), METAL)
			sb._cyl(r, 0.02, 0.02, 1.0, Vector3(0, 0.5, 0.2), METAL, 6)
			for k59: int in range(6):
				sb._box(r, Vector3(0.015, 0.01, 0.18), Vector3(-0.3 + float(k59) * 0.12, 1.03, 0), "#d8e0e8")
		"scrub_sink":
			sb._box(r, Vector3(1.8, 0.9, 0.6), Vector3(0, 0.45, 0), METAL)
			sb._box(r, Vector3(1.6, 0.2, 0.45), Vector3(0, 0.85, -0.02), "#c9d3dc")
			for k60: int in range(2):
				sb._cyl(r, 0.02, 0.02, 0.35, Vector3(-0.4 + float(k60) * 0.8, 1.15, 0.2), METAL, 6)
			_stand(sb, r, spot_id, Vector3(0, 0, -0.6), 2)
		# ============================================================ the thao / giai tri
		"football_pitch":
			# san 68 x 40 (co rut gon), vach trang, 2 khung thanh
			sb._box(r, Vector3(40.0, 0.012, 64.0), Vector3(0, 0.006, 0), c if c != "" else "#4f9a4a", false)
			for k61: int in range(8):
				sb._box(r, Vector3(40.0, 0.014, 8.0), Vector3(0, 0.007, -28.0 + float(k61) * 8.0), "#5aa852" if k61 % 2 == 0 else "#4f9a4a", false)
			for sz61: float in [-32.0, 0.0, 32.0]:
				sb._box(r, Vector3(40.0, 0.02, 0.12), Vector3(0, 0.012, sz61), WHITE, false)
			for sx61: float in [-20.0, 20.0]:
				sb._box(r, Vector3(0.12, 0.02, 64.0), Vector3(sx61, 0.012, 0), WHITE, false)
			for k62: int in range(24):
				var a62: float = float(k62) / 24.0 * TAU
				var _t3: MeshInstance3D = sb._box(r, Vector3(1.6, 0.02, 0.1), Vector3(cos(a62) * 6.0, 0.013, sin(a62) * 6.0), WHITE, false)
				_t3.rotation.y = -a62 + PI / 2.0
			for sz63: float in [-1.0, 1.0]:
				sb._box(r, Vector3(16.0, 0.02, 0.12), Vector3(0, 0.012, sz63 * 24.0), WHITE, false)
				for sx63: float in [-8.0, 8.0]:
					sb._box(r, Vector3(0.12, 0.02, 8.0), Vector3(sx63, 0.012, sz63 * 28.0), WHITE, false)
				# khung thanh
				for sx64: float in [-3.6, 3.6]:
					sb._box(r, Vector3(0.12, 2.4, 0.12), Vector3(sx64, 1.2, sz63 * 32.0), WHITE)
				sb._box(r, Vector3(7.3, 0.12, 0.12), Vector3(0, 2.4, sz63 * 32.0), WHITE)
				_glass(sb, sb._box(r, Vector3(7.2, 2.4, 0.02), Vector3(0, 1.2, sz63 * 33.6), "#f4f6f8"), "#f4f6f8", 0.35)
				_glass(sb, sb._box(r, Vector3(7.2, 0.02, 1.6), Vector3(0, 2.4, sz63 * 32.8), "#f4f6f8"), "#f4f6f8", 0.35)
			for sx65: float in [-20.0, 20.0]:
				for sz65: float in [-32.0, 32.0]:
					sb._cyl(r, 0.02, 0.02, 1.4, Vector3(sx65, 0.7, sz65), "#f2b51c", 6)
					sb._box(r, Vector3(0.3, 0.2, 0.01), Vector3(sx65 + 0.15, 1.3, sz65), "#d0322b")
		"stadium_stands":
			# khan dai lon doc 1 canh: 8 bac, mau ghe xen ke
			for row4: int in range(8):
				var yy: float = float(row4) * 0.55
				sb._box(r, Vector3(50.0, yy + 0.4, 1.0), Vector3(0, (yy + 0.4) * 0.5, float(row4) * 1.0), "#8a8580")
				for seg: int in range(10):
					sb._box(r, Vector3(4.8, 0.3, 0.5), Vector3(-22.5 + float(seg) * 5.0, yy + 0.55, float(row4) * 1.0 - 0.1), ["#d0322b", "#f4f6f8", "#2e86c1"][(seg + row4) % 3])
			sb._box(r, Vector3(50.0, 0.4, 9.0), Vector3(0, 6.8, 4.0), WHITE)
			for k66: int in range(6):
				sb._box(r, Vector3(0.4, 6.6, 0.4), Vector3(-22.5 + float(k66) * 9.0, 3.3, 8.2), METAL)
			if spot_id != "":
				sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3(0, 0, -0.1)), K2._rot(r), 6, 0.55)
		"floodlight":
			sb._box(r, Vector3(0.5, 18.0, 0.5), Vector3(0, 9.0, 0), METAL)
			sb._box(r, Vector3(3.0, 2.0, 0.3), Vector3(0, 18.5, 0), DARK)
			for k67: int in range(6):
				_glow(sb, sb._box(r, Vector3(0.8, 0.6, 0.05), Vector3(-0.95 + float(k67 % 3) * 0.95, 18.0 + float(k67 / 3) * 0.95, -0.17), "#fffbe8", false), "#fffbe8", 3.0)
		"concert_stage":
			# san khau thap (0.05 m) + phong nen LED + gian den + loa
			sb._box(r, Vector3(14.0, 0.06, 7.0), Vector3(0, 0.03, 0), "#1a1c20", false)
			sb._box(r, Vector3(14.0, 0.3, 0.2), Vector3(0, 0.15, -3.5), "#2b2f36", false)
			sb._box(r, Vector3(12.0, 5.0, 0.3), Vector3(0, 2.6, 3.5), DARK)
			_glow(sb, sb._box(r, Vector3(11.4, 4.4, 0.02), Vector3(0, 2.7, 3.33), c if c != "" else "#7a3ad8", false), c if c != "" else "#7a3ad8", 1.2)
			K2._sign(sb, r, text if text != "" else "SUMMER LIVE", Vector3(0, 3.4, 3.31), 8.0, 1.4, c if c != "" else "#7a3ad8", "#ffffff", 96)
			for sx68: float in [-7.0, 7.0]:
				sb._box(r, Vector3(0.3, 7.0, 0.3), Vector3(sx68, 3.5, 0), METAL)
				sb._box(r, Vector3(1.4, 2.6, 1.0), Vector3(sx68 * 1.13, 1.3, -2.0), "#22262b")
				for k68: int in range(3):
					var _t4: MeshInstance3D = sb._cyl(r, 0.25 - float(k68) * 0.05, 0.25 - float(k68) * 0.05, 0.04, Vector3(sx68 * 1.13, 0.6 + float(k68) * 0.8, -2.52), "#4a4d52", 14)
					_t4.rotation.x = PI / 2.0
			sb._box(r, Vector3(14.3, 0.3, 0.3), Vector3(0, 7.0, 0), METAL)
			for k69: int in range(8):
				var lc: String = ["#ff4a8a", "#4ad8ff", "#ffd84a", "#8aff4a"][k69 % 4]
				_glow(sb, sb._cyl(r, 0.12, 0.18, 0.3, Vector3(-6.0 + float(k69) * 1.7, 6.7, 0), lc, 10), lc, 3.0)
			for k70: int in range(3):
				_spot_light(r, Vector3(-4.0 + float(k70) * 4.0, 6.6, -1.0), ["#ff4a8a", "#4ad8ff", "#ffd84a"][k70], 4.0, 12.0, -1.2)
			sb._cyl(r, 0.01, 0.01, 1.4, Vector3(0, 0.7, -1.5), DARK, 6)
			sb._sphere(r, 0.05, Vector3(0, 1.45, -1.5), DARK)
			if spot_id != "":
				sb._add_spot(spot_id, "stand", sb._local_to_world(r, Vector3(0, 0, -1.0)), K2._rot(r) + 180.0, 4)
		"crowd_barrier":
			for k71: int in range(10):
				var bx: float = -9.0 + float(k71) * 2.0
				sb._box(r, Vector3(1.9, 0.05, 0.05), Vector3(bx, 1.05, 0), METAL)
				sb._box(r, Vector3(1.9, 0.05, 0.05), Vector3(bx, 0.25, 0), METAL)
				for k72: int in range(8):
					sb._box(r, Vector3(0.02, 0.8, 0.02), Vector3(bx - 0.8 + float(k72) * 0.23, 0.65, 0), METAL)
		"podium_stage":
			# hoi truong: buc san khau 0.05 m, phong man nhung do, bang ron
			sb._box(r, Vector3(10.0, 0.06, 4.0), Vector3(0, 0.03, 0), c if c != "" else "#6e4a2f", false)
			for sx73: float in [-1.0, 1.0]:
				for k73: int in range(5):
					sb._box(r, Vector3(0.3, 4.2, 0.12), Vector3(sx73 * (4.8 - float(k73) * 0.28), 2.15, 1.85 + sin(float(k73)) * 0.05), "#9a1f2a", false)
			sb._box(r, Vector3(10.0, 0.6, 0.15), Vector3(0, 4.3, 1.85), "#9a1f2a", false)
			sb._box(r, Vector3(7.0, 3.6, 0.05), Vector3(0, 2.2, 2.0), "#2e5ea8")
			K2._sign(sb, r, text if text != "" else "LỄ TỔNG KẾT NĂM HỌC", Vector3(0, 3.2, 1.96), 6.5, 0.7, "#2e5ea8", "#ffde00", 64)
			for k74: int in range(4):
				sb._cyl(r, 0.25, 0.2, 0.45, Vector3(-4.2 + float(k74) * 2.8, 0.28, -1.7), "#c9a46a", 12)
				sb._sphere(r, 0.4, Vector3(-4.2 + float(k74) * 2.8, 0.8, -1.7), "#4f9a4a")
			if spot_id != "":
				sb._add_spot(spot_id, "stand", sb._local_to_world(r, Vector3(0, 0, 0.0)), K2._rot(r) + 180.0, 4)
		"chair_rows":
			for row5: int in range(4):
				for k75: int in range(10):
					K2._chair(sb, r, Vector3(-3.6 + float(k75) * 0.8, 0, float(row5) * 1.1), c if c != "" else "#2e5ea8", 0.0)
				if spot_id != "":
					sb._add_spot("%s_%d" % [spot_id, row5 + 1], "sit", sb._local_to_world(r, Vector3(0, 0, float(row5) * 1.1)), K2._rot(r), 6, 0.42)
			if spot_id != "":
				sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3(0, 0, 0)), K2._rot(r), 6, 0.42)
		"ferris_wheel":
			for sz76: float in [-0.8, 0.8]:
				for sx76: float in [-1.0, 1.0]:
					var lg76: MeshInstance3D = sb._box(r, Vector3(0.3, 9.6, 0.3), Vector3(sx76 * 2.2, 4.6, sz76), METAL)
					lg76.rotation.z = -sx76 * 0.25
				var hub: MeshInstance3D = sb._cyl(r, 0.4, 0.4, 0.3, Vector3(0, 9.0, sz76), WHITE, 16)
				hub.rotation.x = PI / 2.0
			for k77: int in range(12):
				var a77: float = float(k77) / 12.0 * TAU
				var spoke: MeshInstance3D = sb._box(r, Vector3(0.1, 7.0, 0.1), Vector3(cos(a77) * 3.5, 9.0 + sin(a77) * 3.5, 0), WHITE)
				spoke.rotation.z = a77 + PI / 2.0
				var rim: MeshInstance3D = sb._box(r, Vector3(0.12, 3.7, 0.12), Vector3(cos(a77 + PI / 12.0) * 7.0, 9.0 + sin(a77 + PI / 12.0) * 7.0, 0), "#f2b51c")
				rim.rotation.z = a77 + PI / 12.0
				var cp: Vector3 = Vector3(cos(a77) * 7.0, 9.0 + sin(a77) * 7.0 - 0.9, 0)
				sb._box(r, Vector3(1.1, 1.0, 1.1), cp, ["#d0322b", "#2e86c1", "#27ae60", "#f2b51c", "#8e44ad", "#e2733a"][k77 % 6])
				_glow(sb, sb._sphere(r, 0.1, Vector3(cos(a77) * 7.0, 9.0 + sin(a77) * 7.0, -0.2), "#fff2c4"), "#fff2c4", 2.0)
			sb._box(r, Vector3(5.0, 0.4, 2.4), Vector3(0, 0.2, 0), "#c9c6bf")
		"carousel":
			sb._cyl(r, 4.0, 4.0, 0.4, Vector3(0, 0.2, 0), "#e8d8b0", 24)
			sb._cyl(r, 0.3, 0.3, 4.0, Vector3(0, 2.2, 0), "#c9a63c", 12)
			sb._cyl(r, 0.0, 4.4, 1.4, Vector3(0, 4.9, 0), c if c != "" else "#d0322b", 24)
			sb._cyl(r, 4.4, 4.4, 0.4, Vector3(0, 4.0, 0), "#f4f6f8", 24)
			for k78: int in range(8):
				var a78: float = float(k78) / 8.0 * TAU
				var hp: Vector3 = Vector3(cos(a78) * 3.0, 0, sin(a78) * 3.0)
				sb._cyl(r, 0.03, 0.03, 3.6, hp + Vector3(0, 2.2, 0), "#c9a63c", 6)
				var horse: MeshInstance3D = sb._box(r, Vector3(0.3, 0.5, 1.0), hp + Vector3(0, 1.3 + 0.2 * sin(float(k78) * 1.3), 0), [WHITE, "#d9c4a0", "#8a5a34", "#2b2f36"][k78 % 4])
				horse.rotation.y = -a78
				var _t5: MeshInstance3D = sb._box(r, Vector3(0.22, 0.45, 0.3), hp + Vector3(0, 1.7 + 0.2 * sin(float(k78) * 1.3), 0) + Vector3(-sin(a78), 0, cos(a78)) * 0.45, [WHITE, "#d9c4a0", "#8a5a34", "#2b2f36"][k78 % 4])
				_t5.rotation.y = -a78
				_glow(sb, sb._sphere(r, 0.09, Vector3(cos(a78) * 4.4, 4.0, sin(a78) * 4.4), "#fff2c4"), "#fff2c4", 2.0)
			_stand(sb, r, spot_id, Vector3(0, 0, -5.0), 4)
		"film_camera":
			for k79: int in range(3):
				var a79: float = float(k79) / 3.0 * TAU
				var tl: MeshInstance3D = sb._box(r, Vector3(0.04, 1.4, 0.04), Vector3(cos(a79) * 0.3, 0.68, sin(a79) * 0.3), DARK)
				tl.rotation = Vector3(sin(a79) * 0.25, 0, -cos(a79) * 0.25)
			sb._box(r, Vector3(0.3, 0.3, 0.55), Vector3(0, 1.5, 0), c if c != "" else DARK)
			var lens: MeshInstance3D = sb._cyl(r, 0.1, 0.12, 0.25, Vector3(0, 1.5, -0.38), "#3a3f46", 14)
			lens.rotation.x = PI / 2.0
			_glow(sb, sb._sphere(r, 0.025, Vector3(0.12, 1.68, -0.2), "#ff3a3a"), "#ff3a3a", 3.0)
			sb._box(r, Vector3(0.22, 0.15, 0.02), Vector3(0.2, 1.55, 0.1), "#4f9fd8")
			_stand_back(sb, r, spot_id, Vector3(0, 0, 0.6))
		"softbox_light":
			sb._cyl(r, 0.02, 0.02, 1.8, Vector3(0, 0.9, 0), DARK, 6)
			for k80: int in range(3):
				var a80: float = float(k80) / 3.0 * TAU
				var tl80: MeshInstance3D = sb._box(r, Vector3(0.03, 0.6, 0.03), Vector3(cos(a80) * 0.2, 0.25, sin(a80) * 0.2), DARK)
				tl80.rotation = Vector3(sin(a80) * 0.4, 0, -cos(a80) * 0.4)
			sb._box(r, Vector3(0.8, 0.8, 0.4), Vector3(0, 1.9, 0.1), DARK)
			_glow(sb, sb._box(r, Vector3(0.75, 0.75, 0.02), Vector3(0, 1.9, -0.11), "#fffdf0", false), "#fffdf0", 2.5)
			_spot_light(r, Vector3(0, 1.9, -0.2), "#fff4e0", 2.5, 8.0, -0.15)
		"green_screen":
			sb._box(r, Vector3(7.0, 4.0, 0.1), Vector3(0, 2.0, 0), "#2ec84a")
			sb._box(r, Vector3(7.0, 0.05, 3.0), Vector3(0, 0.03, -1.5), "#2ec84a", false)
			_stand(sb, r, spot_id, Vector3(0, 0, -1.6), 3)
		"director_chair":
			for sx81: float in [-0.25, 0.25]:
				for sz81: float in [-0.2, 0.2]:
					var cl: MeshInstance3D = sb._box(r, Vector3(0.04, 0.9, 0.04), Vector3(sx81, 0.45, sz81), WOOD)
					cl.rotation.z = sx81 * 0.4
			sb._box(r, Vector3(0.55, 0.03, 0.42), Vector3(0, 0.7, 0), "#22262b")
			sb._box(r, Vector3(0.55, 0.3, 0.03), Vector3(0, 1.05, 0.22), "#22262b")
			K2._sign(sb, r, text if text != "" else "DIRECTOR", Vector3(0, 1.05, 0.24), 0.5, 0.12, "#22262b", "#ffffff", 20)
			_sit(sb, r, spot_id, Vector3.ZERO, 1, 0.7)
		"boom_mic":
			sb._cyl(r, 0.02, 0.02, 1.6, Vector3(0, 0.8, 0), DARK, 6)
			var bm: MeshInstance3D = sb._box(r, Vector3(0.04, 0.04, 2.6), Vector3(0, 1.8, -1.0), METAL)
			bm.rotation.x = -0.25
			var _t6: MeshInstance3D = sb._cyl(r, 0.06, 0.06, 0.35, Vector3(0, 2.15, -2.2), "#5a5f66", 10)
			_t6.rotation.x = PI / 2.0
		"mixing_desk":
			var md: MeshInstance3D = sb._box(r, Vector3(2.4, 0.12, 0.9), Vector3(0, 0.88, 0), DARK)
			md.rotation.x = -0.2
			sb._box(r, Vector3(2.4, 0.8, 0.8), Vector3(0, 0.4, 0.05), "#3a3f46")
			for k82: int in range(24):
				sb._box(r, Vector3(0.03, 0.02, 0.12), Vector3(-1.05 + float(k82) * 0.09, 0.96 + 0.06, -0.05), WHITE)
				_glow(sb, sb._sphere(r, 0.012, Vector3(-1.05 + float(k82) * 0.09, 0.98, -0.3), ["#3fd08f", "#f2b51c", "#d0322b"][k82 % 3]), ["#3fd08f", "#f2b51c", "#d0322b"][k82 % 3], 2.0)
			for sx82: float in [-0.7, 0.7]:
				sb._box(r, Vector3(0.6, 0.35, 0.04), Vector3(sx82, 1.3, 0.3), DARK)
				_glow(sb, sb._box(r, Vector3(0.56, 0.31, 0.01), Vector3(sx82, 1.3, 0.278), "#2a6a9a", false), "#2a6a9a", 0.5)
			K2._chair(sb, r, Vector3(0, 0, -0.75), "#22262b", 180.0)
			_sit(sb, r, spot_id, Vector3(0, 0, -0.75), 1, 0.45, true)
		"studio_monitor":
			sb._box(r, Vector3(0.35, 0.55, 0.35), Vector3(0, 1.3, 0), c if c != "" else DARK)
			var _t7: MeshInstance3D = sb._cyl(r, 0.11, 0.11, 0.02, Vector3(0, 1.2, -0.18), "#5a5f66", 14)
			_t7.rotation.x = PI / 2.0
			var _t8: MeshInstance3D = sb._cyl(r, 0.04, 0.04, 0.02, Vector3(0, 1.45, -0.18), "#5a5f66", 10)
			_t8.rotation.x = PI / 2.0
			sb._cyl(r, 0.03, 0.05, 1.0, Vector3(0, 0.5, 0), DARK, 8)
		"mic_stand":
			sb._cyl(r, 0.2, 0.2, 0.03, Vector3(0, 0.015, 0), DARK, 12)
			sb._cyl(r, 0.015, 0.015, 1.5, Vector3(0, 0.75, 0), DARK, 6)
			sb._cyl(r, 0.04, 0.04, 0.16, Vector3(0, 1.58, -0.05), "#c9ced3", 10)
			_glass(sb, sb._cyl(r, 0.14, 0.14, 0.01, Vector3(0, 1.58, -0.22), "#22262b", 16), "#22262b", 0.5)
			_stand(sb, r, spot_id, Vector3(0, 0, -0.5))
		"acoustic_panels":
			for k83: int in range(12):
				var ax83: float = -2.5 + float(k83 % 6)
				var ay83: float = 1.0 + float(k83 / 6) * 1.0
				sb._box(r, Vector3(0.9, 0.9, 0.08), Vector3(ax83, ay83, 0), ["#3a3f46", "#7a3a5a"][(k83 + k83 / 6) % 2], false)
				for k84: int in range(3):
					sb._box(r, Vector3(0.85, 0.08, 0.04), Vector3(ax83, ay83 - 0.3 + float(k84) * 0.3, -0.05), "#4a4d52", false)
		"booth_glass":
			sb._box(r, Vector3(4.0, 0.9, 0.15), Vector3(0, 0.45, 0), "#3a3f46")
			_glass(sb, sb._box(r, Vector3(3.6, 1.3, 0.04), Vector3(0, 1.6, 0), "#9fc8e0"), "#9fc8e0", 0.25)
			sb._box(r, Vector3(4.0, 0.6, 0.15), Vector3(0, 2.55, 0), "#3a3f46")
			_glow(sb, sb._box(r, Vector3(0.8, 0.2, 0.02), Vector3(0, 2.6, -0.09), "#ff3a3a", false), "#ff3a3a", 1.5)
			K2._sign(sb, r, "ON AIR", Vector3(0, 2.6, -0.1), 0.75, 0.18, "#ff3a3a", "#ffffff", 28)
		# ============================================================ thien nhien
		"flower_patch":
			for k85: int in range(40):
				var fp: Vector3 = Vector3(sin(float(k85) * 2.37) * 2.2, 0, cos(float(k85) * 1.73) * 1.6)
				sb._cyl(r, 0.01, 0.01, 0.3, fp + Vector3(0, 0.15, 0), "#4f8a3a", 4)
				sb._sphere(r, 0.06, fp + Vector3(0, 0.32, 0), c if c != "" else ["#f2d22a", "#e86a8a", WHITE, "#a86ae8", "#f28a2a"][k85 % 5])
		"tall_grass":
			for k86: int in range(30):
				var gp: Vector3 = Vector3(sin(float(k86) * 3.1) * 2.5, 0, cos(float(k86) * 2.2) * 1.5)
				var gb: MeshInstance3D = sb._box(r, Vector3(0.03, 0.7, 0.03), gp + Vector3(0, 0.33, 0), c if c != "" else "#8ab84a")
				gb.rotation = Vector3(sin(float(k86)) * 0.2, 0, cos(float(k86) * 1.3) * 0.2)
		"picnic_blanket":
			for k87: int in range(16):
				sb._box(r, Vector3(0.45, 0.01, 0.45), Vector3(-0.675 + float(k87 % 4) * 0.45, 0.006, -0.675 + float(k87 / 4) * 0.45), ["#d0322b", WHITE][(k87 + k87 / 4) % 2], false)
			sb._box(r, Vector3(0.45, 0.3, 0.3), Vector3(0.5, 0.15, -0.5), "#a8774b")
			_prop(r, "apple", Vector3(-0.3, 0.05, 0.2))
			_sit(sb, r, spot_id, Vector3(0, 0, 0), 3, 0.05)
			_slot(sb, r, slot_id, Vector3(-0.2, 0.02, -0.2), ["small", "food", "drink"])
		"scarecrow":
			sb._box(r, Vector3(0.08, 1.9, 0.08), Vector3(0, 0.95, 0), WOOD)
			sb._box(r, Vector3(1.3, 0.08, 0.08), Vector3(0, 1.45, 0), WOOD)
			sb._box(r, Vector3(0.5, 0.6, 0.3), Vector3(0, 1.35, 0), c if c != "" else "#2e5ea8")
			sb._sphere(r, 0.2, Vector3(0, 1.85, 0), "#e8d6a8")
			sb._cyl(r, 0.0, 0.38, 0.25, Vector3(0, 2.06, 0), "#e0c060", 12)
			for sx88: float in [-0.65, 0.65]:
				sb._box(r, Vector3(0.12, 0.2, 0.12), Vector3(sx88, 1.38, 0), "#e0c060")
		"field_hut":
			for sx89: float in [-1.2, 1.2]:
				for sz89: float in [-1.0, 1.0]:
					sb._box(r, Vector3(0.12, 2.0, 0.12), Vector3(sx89, 1.0, sz89), "#7a5235")
			sb._box(r, Vector3(2.6, 0.1, 2.2), Vector3(0, 0.6, 0), "#a8774b")
			for sz90: float in [-1.0, 1.0]:
				var thatch: MeshInstance3D = sb._box(r, Vector3(3.2, 0.15, 1.6), Vector3(0, 2.4, sz90 * 0.7), "#d9b46c")
				thatch.rotation.x = sz90 * 0.6
			_sit(sb, r, spot_id, Vector3(0, 0, -0.4), 2, 0.6)
		"dyke_path":
			sb._box(r, Vector3(1.4, 0.3, 30.0), Vector3(0, 0.15, 0), "#8a6a48")
			sb._box(r, Vector3(1.2, 0.02, 30.0), Vector3(0, 0.31, 0), "#7cb84a", false)
		"waterfall":
			# vach da cao 10 m + dong nuoc + ho
			sb._box(r, Vector3(14.0, 10.0, 3.0), Vector3(0, 5.0, 1.5), c if c != "" else "#6a6560")
			for k91: int in range(10):
				var rk91: MeshInstance3D = sb._box(r, Vector3(2.4, 2.0 + fmod(float(k91) * 0.7, 2.0), 1.8), Vector3(-6.0 + float(k91) * 1.35, 1.0 + fmod(float(k91) * 1.3, 8.0), -0.2), ["#5a5550", "#6e6862", "#4f4a45"][k91 % 3])
				rk91.rotation = Vector3(0.1 * sin(float(k91)), float(k91) * 0.5, 0.1 * cos(float(k91)))
			var fall: MeshInstance3D = sb._box(r, Vector3(3.0, 10.0, 0.3), Vector3(0, 5.0, -0.25), "#bfe8ff")
			fall.material_override = sb._mat("#cfeeff", 0.05, 0.7, 0.35)
			for k92: int in range(6):
				var st92: MeshInstance3D = sb._box(r, Vector3(0.12, 10.0, 0.05), Vector3(-1.3 + float(k92) * 0.52, 5.0, -0.42), WHITE)
				st92.material_override = sb._mat("#ffffff", 0.05, 0.55, 0.5)
			var pool92: MeshInstance3D = sb._cyl(r, 6.0, 6.0, 0.06, Vector3(0, 0.05, -5.0), "#3fa0d8", 28)
			pool92.material_override = sb._mat("#3fa0d8", 0.05, 0.85)
			for k93: int in range(10):
				var mist: MeshInstance3D = sb._sphere(r, 0.7 + fmod(float(k93) * 0.3, 0.6), Vector3(-1.5 + float(k93) * 0.35, 0.4, -1.2 - fmod(float(k93) * 0.7, 1.4)), WHITE)
				mist.material_override = sb._mat("#ffffff", 0.9, 0.35)
			for k94: int in range(14):
				var a94: float = float(k94) / 14.0 * PI
				var _t9: MeshInstance3D = sb._sphere(r, 0.6, Vector3(cos(a94) * 6.3, 0.15, -5.0 - sin(a94) * 6.3), "#7d7770")
				_t9.scale = Vector3(1.0, 0.5, 1.0)
		"ship_deck":
			# boong tau go 18 x 6 m o giua bien (khong vat can toan bo)
			sb._box(r, Vector3(18.0, 0.2, 6.0), Vector3(0, -0.1, 0), "#a8774b")
			for k95: int in range(12):
				sb._box(r, Vector3(18.0, 0.01, 0.02), Vector3(0, 0.005, -2.75 + float(k95) * 0.5), "#8a5a34", false)
			for sz95: float in [-1.0, 1.0]:
				sb._box(r, Vector3(18.0, 0.9, 0.12), Vector3(0, 0.45, sz95 * 3.0), WHITE)
			sb._box(r, Vector3(1.5, 1.4, 6.0), Vector3(9.0, 0.6, 0), WHITE)
			sb._box(r, Vector3(1.5, 0.9, 6.0), Vector3(-9.0, 0.45, 0), WHITE)
			sb._box(r, Vector3(-0.0 + 3.0, 2.4, 4.0), Vector3(-5.5, 1.2, 0), "#f2f0ea")
			sb._box(r, Vector3(3.2, 0.2, 4.2), Vector3(-5.5, 2.5, 0), "#2e5ea8")
			_glass(sb, sb._box(r, Vector3(0.05, 0.8, 3.2), Vector3(-3.98, 1.7, 0), "#9fc8e0"), "#9fc8e0", 0.4)
		"ship_mast":
			sb._cyl(r, 0.12, 0.15, 9.0, Vector3(0, 4.5, 0), "#7a5235", 10)
			sb._box(r, Vector3(0.12, 0.12, 4.0), Vector3(0, 7.5, 0), "#7a5235")
			var sail: MeshInstance3D = sb._box(r, Vector3(0.04, 5.0, 3.6), Vector3(0.2, 5.0, 0), "#f4ecd8")
			sail.rotation.z = 0.05
			sb._box(r, Vector3(0.6, 0.35, 0.02), Vector3(0, 9.1, 0.3), c if c != "" else "#d0322b")
		"ship_wheel":
			sb._box(r, Vector3(0.3, 1.0, 0.3), Vector3(0, 0.5, 0), "#7a5235")
			var whl2: MeshInstance3D = sb._cyl(r, 0.45, 0.45, 0.05, Vector3(0, 1.15, -0.2), "#8a5a34", 18)
			whl2.rotation.x = PI / 2.0
			for k96: int in range(8):
				var hd: MeshInstance3D = sb._box(r, Vector3(0.04, 1.15, 0.04), Vector3(0, 1.15, -0.24), "#6e4a2f")
				hd.rotation.z = float(k96) * PI / 8.0
			_stand(sb, r, spot_id, Vector3(0, 0, 0.6))
			if spot_id != "":
				pass
		"life_ring":
			var ring: MeshInstance3D = sb._cyl(r, 0.35, 0.35, 0.12, Vector3(0, 1.2, 0), "#e2733a", 16)
			ring.rotation.x = PI / 2.0
			var _t10: MeshInstance3D = sb._cyl(r, 0.2, 0.2, 0.13, Vector3(0, 1.2, 0), "#a8774b", 12)
			_t10.rotation.x = PI / 2.0
		"island_sea":
			# bien bao quanh dao (vong 4 khoi lon) + song trang ven bo
			for k97: int in range(4):
				var a97: float = float(k97) * PI / 2.0
				var sw97: MeshInstance3D = sb._box(r, Vector3(120.0, 0.05, 40.0), Vector3(cos(a97) * 40.0, 0.03, sin(a97) * 40.0), "#3fa0d8", false)
				sw97.rotation.y = a97 + PI / 2.0
				sw97.material_override = sb._mat("#3fa0d8", 0.05, 0.9)
			for k98: int in range(36):
				var a98: float = float(k98) / 36.0 * TAU
				var fo: MeshInstance3D = sb._box(r, Vector3(2.4, 0.04, 0.3), Vector3(cos(a98) * 20.5, 0.06, sin(a98) * 15.5), WHITE, false)
				fo.rotation.y = -a98 + PI / 2.0
		"raft_wreck":
			for k99: int in range(6):
				var lg99: MeshInstance3D = sb._cyl(r, 0.14, 0.14, 2.4, Vector3(-0.75 + float(k99) * 0.3, 0.14, 0), "#7a5235", 8)
				lg99.rotation.x = PI / 2.0
				lg99.rotation.y = sin(float(k99)) * 0.1
			var _t11: MeshInstance3D = sb._box(r, Vector3(0.08, 2.2, 0.08), Vector3(0.1, 1.2, 0.3), "#7a5235")
			_t11.rotation.z = 0.5
			var _t12: MeshInstance3D = sb._box(r, Vector3(1.2, 0.9, 0.02), Vector3(0.5, 1.5, 0.3), "#e8dcc0")
			_t12.rotation.z = 0.5
		"sos_rocks":
			var letters: Array = [[0, 0], [1, 0], [2, 0], [0, 1], [0, 2], [1, 2], [2, 2], [2, 3], [2, 4], [1, 4], [0, 4]]
			for ox: float in [-4.0, 0.0, 4.0]:
				var pts: Array = letters if ox != 0.0 else [[0, 0], [1, 0], [2, 0], [0, 1], [2, 1], [0, 2], [2, 2], [0, 3], [2, 3], [0, 4], [1, 4], [2, 4]]
				for pt: Array in pts:
					var _t13: MeshInstance3D = sb._sphere(r, 0.22, Vector3(ox - 1.0 + float(pt[0]) * 0.9, 0.08, -1.8 + float(pt[1]) * 0.9), "#d9d4c8")
					_t13.scale = Vector3(1.0, 0.5, 1.0)
		"jungle_tree":
			var th: float = 9.0 if text == "" else text.to_float()
			sb._cyl(r, 0.35, 0.55, th, Vector3(0, th * 0.5, 0), "#6a5238", 10)
			for k100: int in range(4):
				var rt: MeshInstance3D = sb._box(r, Vector3(0.2, 1.2, 0.2), Vector3(cos(float(k100) * 1.57) * 0.6, 0.4, sin(float(k100) * 1.57) * 0.6), "#6a5238")
				rt.rotation = Vector3(sin(float(k100) * 1.57) * 0.6, 0, -cos(float(k100) * 1.57) * 0.6)
			for k101: int in range(5):
				var _t14: MeshInstance3D = sb._sphere(r, 2.0 + fmod(float(k101) * 0.4, 0.8), Vector3(sin(float(k101) * 2.4) * 1.6, th + fmod(float(k101) * 0.7, 1.4), cos(float(k101) * 1.9) * 1.6), ["#2f7a3a", "#3a8a3f", "#28692f"][k101 % 3])
				_t14.scale = Vector3(1.0, 0.6, 1.0)
			for k102: int in range(5):
				var vine: MeshInstance3D = sb._box(r, Vector3(0.04, th * 0.6, 0.04), Vector3(sin(float(k102) * 1.3) * 1.8, th * 0.7, cos(float(k102) * 1.3) * 1.8), "#4f8a3a")
				vine.rotation.z = sin(float(k102)) * 0.05
		"giant_fern":
			for k103: int in range(9):
				var a103: float = float(k103) / 9.0 * TAU
				var fr: MeshInstance3D = sb._box(r, Vector3(0.35, 0.03, 1.6), Vector3(cos(a103) * 0.7, 0.55, sin(a103) * 0.7), c if c != "" else "#3f9a3a")
				fr.rotation = Vector3(0, -a103 + PI / 2.0, 0)
				fr.rotation.x = 0.0
				var fr2: Node3D = fr
				fr2.rotate_object_local(Vector3.RIGHT, -0.5)
		"mist":
			for k104: int in range(12):
				var mp: Vector3 = Vector3(sin(float(k104) * 2.3) * 12.0, 0.6 + fmod(float(k104) * 0.4, 1.2), cos(float(k104) * 1.7) * 10.0)
				var ms: MeshInstance3D = sb._sphere(r, 2.5 + fmod(float(k104) * 0.6, 1.5), mp, WHITE)
				ms.scale = Vector3(1.6, 0.35, 1.0)
				ms.material_override = sb._mat("#ffffff", 0.9, 0.18)
		"moon_ground_craters":
			for k105: int in range(10):
				var cpos: Vector3 = Vector3(sin(float(k105) * 2.9) * 14.0, 0, cos(float(k105) * 1.9) * 11.0)
				var cs: float = 1.0 + fmod(float(k105) * 0.53, 2.2)
				sb._cyl(r, cs, cs * 1.15, 0.25, cpos + Vector3(0, 0.12, 0), "#b8b8b4", 20)
				sb._cyl(r, cs * 0.85, cs * 0.85, 0.06, cpos + Vector3(0, 0.25, 0), "#8a8a86", 20)
			for k106: int in range(14):
				var _t15: MeshInstance3D = sb._sphere(r, 0.2 + fmod(float(k106) * 0.21, 0.4), Vector3(sin(float(k106) * 4.1) * 16.0, 0.1, cos(float(k106) * 3.3) * 13.0), "#9a9a96")
				_t15.scale = Vector3(1.0, 0.6, 1.0)
		"rocket":
			sb._cyl(r, 1.0, 1.0, 9.0, Vector3(0, 5.5, 0), WHITE, 18)
			sb._cyl(r, 0.0, 1.0, 2.5, Vector3(0, 11.25, 0), c if c != "" else "#d0322b", 18)
			for k107: int in range(4):
				var a107: float = float(k107) * PI / 2.0
				var fin: MeshInstance3D = sb._box(r, Vector3(0.12, 2.4, 1.2), Vector3(cos(a107) * 1.4, 1.6, sin(a107) * 1.4), c if c != "" else "#d0322b")
				fin.rotation.y = -a107
			for k108: int in range(3):
				var pw: MeshInstance3D = sb._cyl(r, 0.28, 0.28, 0.05, Vector3(0, 7.0 + float(k108) * 1.3, -1.0), "#7fc6ea", 14)
				pw.rotation.x = PI / 2.0
			sb._cyl(r, 0.6, 0.8, 1.0, Vector3(0, 0.5, 0), "#3a3f46", 14)
			K2._sign(sb, r, text if text != "" else "VN-1", Vector3(0, 4.0, -1.02), 1.2, 0.6, WHITE, "#2e5ea8", 64)
			var _t16: MeshInstance3D = sb._box(r, Vector3(1.2, 0.08, 3.0), Vector3(0, 0.6, -2.4), METAL)
			_t16.rotation.x = -0.3
			_stand(sb, r, spot_id, Vector3(0, 0, -4.2), 3)
		"lunar_flag":
			sb._cyl(r, 0.02, 0.02, 2.0, Vector3(0, 1.0, 0), "#d8e0e8", 6)
			sb._box(r, Vector3(0.9, 0.04, 0.04), Vector3(0.45, 1.95, 0), "#d8e0e8")
			sb._box(r, Vector3(0.9, 0.6, 0.01), Vector3(0.45, 1.62, 0), c if c != "" else "#da251d")
			_glow(sb, sb._box(r, Vector3(0.16, 0.16, 0.012), Vector3(0.45, 1.62, 0), "#ffde00", false), "#ffde00", 0.2)
		"earth_in_sky":
			var earth: MeshInstance3D = sb._sphere(r, 6.0, Vector3(0, 26.0, 0), "#3f7fd0")
			earth.material_override = sb._mat("#3f7fd0", 0.6, 1.0, 0.6)
			for k109: int in range(5):
				var land: MeshInstance3D = sb._sphere(r, 2.0 + fmod(float(k109) * 0.7, 1.2), Vector3(sin(float(k109) * 2.1) * 3.6, 26.0 + cos(float(k109) * 1.7) * 3.0, -4.4), "#4fa04a")
				land.scale = Vector3(1.0, 0.7, 0.3)
				land.material_override = sb._mat("#4fa04a", 0.6, 1.0, 0.5)
			for k110: int in range(60):
				var sp110: Vector3 = Vector3(sin(float(k110) * 7.3) * 60.0, 15.0 + fmod(float(k110) * 5.7, 35.0), cos(float(k110) * 3.1) * 60.0)
				_glow(sb, sb._sphere(r, 0.15, sp110, WHITE), "#ffffff", 4.0)
		"moon_lander":
			for k111: int in range(4):
				var a111: float = float(k111) * PI / 2.0 + PI / 4.0
				var lg111: MeshInstance3D = sb._box(r, Vector3(0.08, 1.8, 0.08), Vector3(cos(a111) * 1.3, 0.8, sin(a111) * 1.3), METAL)
				lg111.rotation = Vector3(sin(a111) * 0.4, 0, -cos(a111) * 0.4)
				sb._cyl(r, 0.25, 0.25, 0.05, Vector3(cos(a111) * 1.6, 0.03, sin(a111) * 1.6), METAL, 10)
			sb._box(r, Vector3(2.0, 1.0, 2.0), Vector3(0, 1.6, 0), "#c9a63c")
			sb._box(r, Vector3(1.6, 1.3, 1.6), Vector3(0, 2.75, 0), "#d8e0e8")
			_glass(sb, sb._box(r, Vector3(0.6, 0.4, 0.04), Vector3(0, 2.9, -0.82), "#3a4a5a"), "#3a4a5a", 0.8)
			var ldr: MeshInstance3D = sb._box(r, Vector3(0.5, 0.05, 1.6), Vector3(0, 0.6, -1.4), METAL)
			ldr.rotation.x = -0.75
			_stand(sb, r, spot_id, Vector3(0, 0, -2.4), 2)
		_:
			return false
	return true
