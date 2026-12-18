extends RefCounted
## Thu vien chi tiet V0.16 (28 boi canh): nha o / chung cu, phong may, cua hang, giao thong, cong viec, giai tri, thien nhien.
## Quy uoc nhu kit_v2..v4: mat truoc chi tiet huong -Z cuc bo; spot "dung truoc" nhin ve chi tiet (rot + 180).

const K2: GDScript = preload("res://scripts/set/kit_v2.gd")
const PB: GDScript = preload("res://scripts/set/prop_builder.gd")
const METAL: String = "#9aa4ad"
const DARK: String = "#2b2f36"
const WHITE: String = "#f4f6f8"
const WOOD: String = "#8a5a34"


static func _prop(r: Node3D, model: String, pos: Vector3, yaw: float = 0.0, col: String = "") -> void:
	var n: Node3D = PB.build(model, col)
	n.position = pos
	n.rotation.y = yaw
	r.add_child(n)


static func _prop_if(r: Node3D, model: String, pos: Vector3, yaw: float = 0.0) -> void:
	if PB.all_models().has(model):
		_prop(r, model, pos, yaw)


static func _stand(sb: RefCounted, r: Node3D, spot_id: String, local: Vector3, cap: int = 1) -> void:
	if spot_id != "":
		sb._add_spot(spot_id, "stand", sb._local_to_world(r, local), K2._rot(r) + 180.0, cap)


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


static func build(sb: RefCounted, r: Node3D, piece: String, col: String, text: String, spot_id: String, slot_id: String) -> bool:
	var c: String = col
	match piece:
		# ============================================================ nha o
		"china_cabinet":
			sb._box(r, Vector3(1.2, 1.9, 0.45), Vector3(0, 0.95, 0), c if c != "" else "#6e4a2f")
			_glass(sb, sb._box(r, Vector3(1.05, 0.9, 0.02), Vector3(0, 1.4, -0.23), "#cfe8f5", false))
			for k: int in range(4):
				var _t1: MeshInstance3D = sb._cyl(r, 0.1, 0.08, 0.02, Vector3(-0.38 + float(k) * 0.25, 1.25, -0.05), WHITE, 12)
				_t1.rotation.x = -1.2
			_prop(r, "plate", Vector3(0, 1.62, -0.05), 0.0)
		"family_photo":
			for k2: int in range(3):
				sb._box(r, Vector3(0.38, 0.3, 0.03), Vector3(-0.45 + float(k2) * 0.45, 1.65 + float(k2 % 2) * 0.12, 0), "#6e4a2f", false)
				sb._box(r, Vector3(0.3, 0.22, 0.01), Vector3(-0.45 + float(k2) * 0.45, 1.65 + float(k2 % 2) * 0.12, -0.018), ["#f2c9a0", "#9fcbe6", "#c9e6a0"][k2], false)
		"curtains":
			sb._box(r, Vector3(2.2, 0.04, 0.06), Vector3(0, 2.3, 0), METAL)
			for sx: float in [-1.0, 1.0]:
				for k3: int in range(4):
					sb._box(r, Vector3(0.14, 2.0, 0.06), Vector3(sx * (0.65 + float(k3) * 0.13), 1.28, sin(float(k3) * 1.9) * 0.04), c if c != "" else "#c9a0c4", false)
		"ceiling_fan":
			sb._cyl(r, 0.02, 0.02, 0.4, Vector3(0, 2.6, 0), DARK, 6)
			sb._cyl(r, 0.12, 0.1, 0.12, Vector3(0, 2.38, 0), c if c != "" else WHITE, 12)
			for k4: int in range(4):
				var bl: MeshInstance3D = sb._box(r, Vector3(0.7, 0.015, 0.14), Vector3(0, 2.36, 0), "#8a6a48")
				bl.rotation.y = float(k4) * PI / 2.0
				bl.position = Vector3(cos(float(k4) * PI / 2.0) * 0.42, 2.36, -sin(float(k4) * PI / 2.0) * 0.42)
		"wall_ac":
			sb._box(r, Vector3(0.9, 0.3, 0.22), Vector3(0, 2.25, 0), WHITE, false)
			sb._box(r, Vector3(0.8, 0.03, 0.02), Vector3(0, 2.13, -0.11), "#c9d3dc", false)
			_glow(sb, sb._box(r, Vector3(0.05, 0.02, 0.01), Vector3(0.35, 2.3, -0.115), "#3fd08f", false), "#3fd08f")
		"balcony_railing":
			sb._box(r, Vector3(4.0, 0.06, 0.08), Vector3(0, 1.05, 0), METAL)
			for k5: int in range(21):
				sb._box(r, Vector3(0.03, 1.0, 0.03), Vector3(-2.0 + float(k5) * 0.2, 0.52, 0), METAL)
			sb._box(r, Vector3(4.0, 0.15, 1.4), Vector3(0, -0.07, 0.65), "#c9c6bf")
		"city_backdrop":
			for k6: int in range(7):
				var bh: float = 8.0 + fmod(float(k6) * 3.7, 9.0)
				sb._box(r, Vector3(4.0, bh, 4.0), Vector3(-15.0 + float(k6) * 5.0, bh * 0.5 - 4.0, 0), ["#b8c4cf", "#c9b8a8", "#a8b4c0", "#d0c4b0"][k6 % 4])
				for wy: int in range(int(bh / 1.6)):
					_glow(sb, sb._box(r, Vector3(3.2, 0.5, 0.05), Vector3(-15.0 + float(k6) * 5.0, -3.0 + float(wy) * 1.6, -2.03), "#e8f2fa", false), "#e8f2fa", 0.15)
		"laundry_rack":
			for sx2: float in [-0.5, 0.5]:
				var leg: MeshInstance3D = sb._box(r, Vector3(0.03, 1.2, 0.03), Vector3(sx2, 0.6, 0), METAL)
				leg.rotation.z = sx2 * 0.2
			for k7: int in range(3):
				sb._box(r, Vector3(1.0, 0.02, 0.02), Vector3(0, 1.05 - float(k7) * 0.05, -0.15 + float(k7) * 0.15), METAL)
				sb._box(r, Vector3(0.35, 0.45, 0.02), Vector3(-0.25 + float(k7) * 0.25, 0.8, -0.15 + float(k7) * 0.15), ["#d0322b", "#2e86c1", "#f2b51c"][k7], false)
		"sliding_door":
			_glass(sb, sb._box(r, Vector3(2.4, 2.2, 0.04), Vector3(0, 1.1, 0), "#cfe8f5", false))
			for sx3: float in [-1.2, 0.0, 1.2]:
				sb._box(r, Vector3(0.06, 2.2, 0.08), Vector3(sx3, 1.1, 0), WHITE)
		"stairs_flight":
			for k8: int in range(10):
				sb._box(r, Vector3(1.4, 0.18, 0.3), Vector3(0, 0.09 + float(k8) * 0.18, -float(k8) * 0.3), c if c != "" else "#c9c6bf")
				sb._box(r, Vector3(1.4, 0.18 * float(k8), 0.3), Vector3(0, 0.09 * float(k8), -float(k8) * 0.3), "#b8b4ad")
			var rail: MeshInstance3D = sb._box(r, Vector3(0.05, 0.05, 3.3), Vector3(0.72, 1.8, -1.35), METAL)
			rail.rotation.x = atan2(1.8, 3.0)
			for k9: int in range(5):
				sb._box(r, Vector3(0.03, 0.9, 0.03), Vector3(0.72, 0.6 + float(k9) * 0.36, -float(k9) * 0.65), METAL)
		"apartment_door":
			K2._door(sb, r, Vector3(0, 1.05, 0), 1.0, 2.1, c if c != "" else "#7a4e2c", "#4a3020")
			K2._sign(sb, r, text if text != "" else "301", Vector3(0, 2.3, -0.03), 0.3, 0.14, "#2b2f36", "#ffffff", 32)
			sb._box(r, Vector3(0.5, 0.02, 0.35), Vector3(0, 0.01, -0.35), "#9fd8d0", false)
			_stand(sb, r, spot_id, Vector3(0, 0, -0.7), 2)
		"elevator":
			sb._box(r, Vector3(1.6, 2.4, 0.1), Vector3(0, 1.2, 0), "#c9d3dc")
			for sx4: float in [-0.36, 0.36]:
				var _t2: MeshInstance3D = sb._box(r, Vector3(0.7, 2.1, 0.03), Vector3(sx4, 1.05, -0.06), "#e0e5ea")
				_t2.material_override = sb._mat("#e0e5ea", 0.25)
			_glow(sb, sb._box(r, Vector3(0.3, 0.12, 0.02), Vector3(0, 2.25, -0.07), "#ffb347", false), "#ffb347")
			_glow(sb, sb._sphere(r, 0.03, Vector3(0.95, 1.2, -0.06), "#ffe08a"), "#ffe08a")
			_stand(sb, r, spot_id, Vector3(0, 0, -0.8), 3)
		"mailboxes":
			sb._box(r, Vector3(1.2, 1.0, 0.3), Vector3(0, 1.3, 0), METAL)
			for i: int in range(12):
				sb._box(r, Vector3(0.26, 0.2, 0.02), Vector3(-0.42 + float(i % 4) * 0.28, 1.0 + float(i / 4) * 0.28, -0.16), "#7d8790")
		"bbq_grill":
			sb._cyl(r, 0.35, 0.3, 0.25, Vector3(0, 0.85, 0), DARK, 16)
			for k10: int in range(3):
				sb._cyl(r, 0.02, 0.02, 0.75, Vector3(cos(float(k10) * 2.1) * 0.22, 0.37, sin(float(k10) * 2.1) * 0.22), DARK, 6)
			for k11: int in range(6):
				sb._box(r, Vector3(0.6, 0.01, 0.01), Vector3(0, 0.99, -0.25 + float(k11) * 0.1), METAL)
			for k12: int in range(3):
				_prop_if(r, ["sausage", "corn", "sausage"][k12], Vector3(-0.15 + float(k12) * 0.15, 1.0, 0.0), 0.3)
			_stand(sb, r, spot_id, Vector3(0, 0, -0.8))
		"vegetable_bed":
			sb._box(r, Vector3(2.4, 0.25, 1.0), Vector3(0, 0.125, 0), "#7a4e2c")
			sb._box(r, Vector3(2.3, 0.02, 0.9), Vector3(0, 0.25, 0), "#5a3a22", false)
			for i2: int in range(12):
				sb._sphere(r, 0.12, Vector3(-1.0 + float(i2 % 6) * 0.4, 0.33, -0.22 + float(i2 / 6) * 0.44), ["#5fae3a", "#7cc84a"][i2 % 2])
		"garden_chair":
			K2._chair(sb, r, Vector3.ZERO, c if c != "" else WHITE, 0.0)
			_sit(sb, r, spot_id, Vector3.ZERO, 1, 0.45)
		"patio_umbrella":
			sb._cyl(r, 0.03, 0.03, 2.3, Vector3(0, 1.15, 0), METAL, 6)
			sb._cyl(r, 0.0, 1.3, 0.45, Vector3(0, 2.3, 0), c if c != "" else "#d0322b", 12)
			sb._cyl(r, 0.5, 0.5, 0.05, Vector3(0, 0.72, 0), WHITE, 16)
			sb._cyl(r, 0.04, 0.04, 0.7, Vector3(0, 0.35, 0), METAL, 6)
		# ============================================================ phong may / phong hop
		"computer_desk":
			sb._box(r, Vector3(2.4, 0.04, 0.7), Vector3(0, 0.74, 0), c if c != "" else "#e8e2d6")
			sb._box(r, Vector3(2.4, 0.7, 0.04), Vector3(0, 0.37, 0.33), "#c9c6bf")
			for sx5: float in [-0.6, 0.6]:
				sb._box(r, Vector3(0.48, 0.3, 0.03), Vector3(sx5, 1.0, 0.18), DARK)
				_glow(sb, sb._box(r, Vector3(0.44, 0.26, 0.01), Vector3(sx5, 1.0, 0.163), "#3f8fd0", false), "#3f8fd0", 0.5)
				sb._box(r, Vector3(0.05, 0.12, 0.05), Vector3(sx5, 0.82, 0.2), DARK)
				sb._box(r, Vector3(0.4, 0.02, 0.13), Vector3(sx5, 0.77, -0.08), "#c9d3dc")
				K2._chair(sb, r, Vector3(sx5, 0, -0.55), "#2e86c1", 180.0)
			_sit(sb, r, spot_id, Vector3(0, 0, -0.55), 2, 0.45, true)
			_slot(sb, r, slot_id, Vector3(0, 0.76, -0.1), ["small", "paper", "device"])
		"projector_screen":
			sb._box(r, Vector3(2.6, 0.08, 0.1), Vector3(0, 2.55, 0), DARK)
			_glow(sb, sb._box(r, Vector3(2.4, 1.5, 0.02), Vector3(0, 1.75, 0), "#eef3f7", false), "#eef3f7", 0.25)
			if text != "":
				K2._sign(sb, r, text, Vector3(0, 1.9, -0.02), 2.0, 0.5, "#eef3f7", "#2e86c1", 64)
		"conference_table":
			sb._box(r, Vector3(3.6, 0.06, 1.3), Vector3(0, 0.75, 0), c if c != "" else "#6e4a2f")
			for sx6: float in [-1.4, 1.4]:
				sb._box(r, Vector3(0.12, 0.72, 0.9), Vector3(sx6, 0.36, 0), DARK)
			for sz: float in [-1.0, 1.0]:
				for k13: int in range(4):
					K2._chair(sb, r, Vector3(-1.2 + float(k13) * 0.8, 0, sz * 0.95), "#22262b", 0.0 if sz > 0 else 180.0)
			for k14: int in range(3):
				_prop(r, "laptop", Vector3(-0.9 + float(k14) * 0.9, 0.78, -0.35), PI)
			_sit(sb, r, spot_id, Vector3(0, 0, -0.95), 4, 0.45, true)
			if spot_id != "":
				sb._add_spot(spot_id + "_b", "sit", sb._local_to_world(r, Vector3(0, 0, 0.95)), K2._rot(r), 4, 0.45)
			_slot(sb, r, slot_id, Vector3(0, 0.78, 0.1), ["small", "paper", "device", "drink"])
		"wall_tv":
			sb._box(r, Vector3(1.9, 1.1, 0.06), Vector3(0, 1.6, 0), DARK)
			_glow(sb, sb._box(r, Vector3(1.8, 1.0, 0.01), Vector3(0, 1.6, -0.035), "#4f9fd8", false), "#4f9fd8", 0.5)
			if text != "":
				K2._sign(sb, r, text, Vector3(0, 1.65, -0.045), 1.5, 0.3, "#4f9fd8", "#ffffff", 40)
		# ============================================================ cua hang
		"clothes_rack":
			for sx7: float in [-0.75, 0.75]:
				sb._box(r, Vector3(0.04, 1.6, 0.04), Vector3(sx7, 0.8, 0), METAL)
			sb._box(r, Vector3(1.6, 0.03, 0.03), Vector3(0, 1.55, 0), METAL)
			for k15: int in range(8):
				var shirt: MeshInstance3D = sb._box(r, Vector3(0.06, 0.65, 0.45), Vector3(-0.6 + float(k15) * 0.17, 1.2, 0), ["#d0322b", "#2e86c1", "#f2b51c", "#27ae60", "#8e44ad", WHITE, "#e2733a", DARK][k15], false)
				shirt.rotation.y = 0.0
				sb._box(r, Vector3(0.06, 0.12, 0.6), Vector3(-0.6 + float(k15) * 0.17, 1.42, 0), ["#d0322b", "#2e86c1", "#f2b51c", "#27ae60", "#8e44ad", WHITE, "#e2733a", DARK][k15], false)
			_stand(sb, r, spot_id, Vector3(0, 0, -0.8))
		"mannequin":
			sb._cyl(r, 0.2, 0.2, 0.03, Vector3(0, 0.015, 0), DARK, 12)
			sb._cyl(r, 0.02, 0.02, 0.9, Vector3(0, 0.45, 0), METAL, 6)
			sb._box(r, Vector3(0.45, 0.6, 0.25), Vector3(0, 1.2, 0), c if c != "" else "#2e86c1")
			sb._sphere(r, 0.12, Vector3(0, 1.65, 0), "#e8dccb")
			sb._box(r, Vector3(0.4, 0.5, 0.22), Vector3(0, 0.75, 0), "#3a4a6a")
		"fitting_room":
			sb._box(r, Vector3(1.2, 2.2, 0.05), Vector3(-0.6, 1.1, 0.6), "#e8e2d6")
			sb._box(r, Vector3(0.05, 2.2, 1.2), Vector3(-1.2, 1.1, 0), "#e8e2d6")
			sb._box(r, Vector3(0.05, 2.2, 1.2), Vector3(0.0, 1.1, 0), "#e8e2d6")
			for k16: int in range(5):
				sb._box(r, Vector3(0.22, 1.8, 0.04), Vector3(-1.05 + float(k16) * 0.22, 1.25, -0.6 + sin(float(k16)) * 0.03), c if c != "" else "#8e44ad", false)
			sb._box(r, Vector3(1.25, 0.03, 0.03), Vector3(-0.6, 2.18, -0.6), METAL)
		"fold_table":
			sb._box(r, Vector3(1.4, 0.8, 0.8), Vector3(0, 0.4, 0), c if c != "" else "#e8e2d6")
			for k17: int in range(6):
				sb._box(r, Vector3(0.35, 0.08, 0.3), Vector3(-0.45 + float(k17 % 3) * 0.45, 0.84 + float(k17 / 3) * 0.08, -0.1 + float(k17 / 3) * 0.05), ["#d0322b", "#2e86c1", "#f2b51c", "#27ae60", "#8e44ad", WHITE][k17], false)
			_stand(sb, r, spot_id, Vector3(0, 0, -0.75))
		"order_counter":
			sb._box(r, Vector3(3.0, 1.05, 0.7), Vector3(0, 0.525, 0), c if c != "" else "#d0322b")
			sb._box(r, Vector3(3.05, 0.05, 0.75), Vector3(0, 1.07, 0), "#e8e2d6")
			for k18: int in range(2):
				sb._box(r, Vector3(0.35, 0.3, 0.3), Vector3(-0.8 + float(k18) * 1.6, 1.25, 0), DARK)
				_glow(sb, sb._box(r, Vector3(0.3, 0.2, 0.01), Vector3(-0.8 + float(k18) * 1.6, 1.28, -0.155), "#3fd08f", false), "#3fd08f", 0.5)
			for k19: int in range(3):
				_glow(sb, sb._box(r, Vector3(0.95, 0.55, 0.04), Vector3(-1.0 + float(k19), 2.4, 0.45), ["#ffd166", "#ff8c66", "#7fd1ff"][k19], false), ["#ffd166", "#ff8c66", "#7fd1ff"][k19], 0.6)
			K2._sign(sb, r, text if text != "" else "BURGER 39K", Vector3(0, 2.4, 0.42), 2.8, 0.25, "#ffd166", "#22262b", 40)
			_prop(r, "burger", Vector3(0.3, 1.1, -0.1))
			_prop_if(r, "fries", Vector3(0.55, 1.1, -0.1))
			if spot_id != "":
				sb._add_spot(spot_id, "stand", sb._local_to_world(r, Vector3(0, 0, 0.75)), K2._rot(r), 2)
				sb._add_spot(spot_id + "_front", "stand", sb._local_to_world(r, Vector3(0, 0, -0.8)), K2._rot(r) + 180.0, 3)
			_slot(sb, r, slot_id, Vector3(-0.3, 1.1, -0.15), ["small", "food", "drink"])
		"soda_fountain":
			sb._box(r, Vector3(0.9, 0.9, 0.6), Vector3(0, 1.35, 0), METAL)
			sb._box(r, Vector3(0.9, 0.9, 0.6), Vector3(0, 0.45, 0), "#7d8790")
			for k20: int in range(4):
				_glow(sb, sb._box(r, Vector3(0.18, 0.25, 0.01), Vector3(-0.3 + float(k20) * 0.2, 1.5, -0.305), ["#d0322b", "#27ae60", "#f2b51c", "#2e86c1"][k20], false), ["#d0322b", "#27ae60", "#f2b51c", "#2e86c1"][k20], 0.4)
		"aquarium":
			sb._box(r, Vector3(1.6, 0.8, 0.5), Vector3(0, 0.4, 0), DARK)
			_glass(sb, sb._box(r, Vector3(1.5, 0.75, 0.45), Vector3(0, 1.2, 0), "#7fc6ea"), "#7fc6ea", 0.45)
			sb._box(r, Vector3(1.48, 0.06, 0.43), Vector3(0, 0.86, 0), "#e8d6a8")
			for k21: int in range(4):
				sb._box(r, Vector3(0.03, 0.3 + float(k21 % 2) * 0.15, 0.03), Vector3(-0.6 + float(k21) * 0.38, 1.05, 0.1), "#27ae60")
			for k22: int in range(4):
				var fsh: Node3D = PB.build("fish", ["#f07a2a", "#f2b51c", "#2e86c1", "#d0322b"][k22])
				fsh.position = Vector3(-0.5 + float(k22) * 0.33, 1.1 + float(k22 % 2) * 0.15, -0.05)
				fsh.rotation.y = PI / 2.0 if k22 % 2 == 0 else -PI / 2.0
				fsh.name = "TankFish%d" % k22      # khong phai "Prop_": con vat nhot trong be, khong boi ra ngoai
				r.add_child(fsh)
			_stand(sb, r, spot_id, Vector3(0, 0, -0.8), 2)
		"pet_cage":
			sb._box(r, Vector3(0.9, 0.05, 0.6), Vector3(0, 0.8, 0), "#d9dde2")
			sb._box(r, Vector3(0.9, 0.8, 0.6), Vector3(0, 0.4, 0), WOOD)
			for k23: int in range(10):
				sb._box(r, Vector3(0.015, 0.6, 0.015), Vector3(-0.42 + float(k23) * 0.094, 1.12, -0.3), METAL)
				sb._box(r, Vector3(0.015, 0.6, 0.015), Vector3(-0.42 + float(k23) * 0.094, 1.12, 0.3), METAL)
			sb._box(r, Vector3(0.9, 0.02, 0.6), Vector3(0, 1.42, 0), METAL)
			var pet: Node3D = PB.build(text if text != "" else "rabbit")
			pet.position = Vector3(0, 0.83, 0)
			pet.rotation.y = PI
			pet.name = "CagedPet"
			r.add_child(pet)
		"pet_food_shelf":
			sb._box(r, Vector3(1.6, 1.6, 0.4), Vector3(0, 0.8, 0.05), "#d9dde2")
			for k24: int in range(3):
				for j: int in range(5):
					var bag: MeshInstance3D = sb._box(r, Vector3(0.24, 0.32, 0.12), Vector3(-0.6 + float(j) * 0.3, 0.2 + float(k24) * 0.52, -0.22), ["#f2b51c", "#d0322b", "#27ae60"][k24])
					bag.rotation.x = 0.0
					sb._box(r, Vector3(0.16, 0.08, 0.005), Vector3(-0.6 + float(j) * 0.3, 0.24 + float(k24) * 0.52, -0.282), WHITE, false)
			_stand(sb, r, spot_id, Vector3(0, 0, -0.75))
		"dog_bed":
			sb._cyl(r, 0.45, 0.45, 0.14, Vector3(0, 0.07, 0), c if c != "" else "#8e44ad", 18)
			sb._cyl(r, 0.36, 0.36, 0.04, Vector3(0, 0.12, 0), "#d9c8e8", 18)
		# ============================================================ giao thong
		"parking_lines":
			for k25: int in range(8):
				sb._box(r, Vector3(0.1, 0.02, 5.0), Vector3(-7.0 + float(k25) * 2.6, 0.012, 0), WHITE, false)
			sb._box(r, Vector3(18.3, 0.02, 0.1), Vector3(0.1, 0.012, -2.5), WHITE, false)
		"barrier_gate":
			sb._box(r, Vector3(0.4, 1.1, 0.4), Vector3(0, 0.55, 0), "#f2b51c")
			var arm: MeshInstance3D = sb._box(r, Vector3(3.5, 0.08, 0.08), Vector3(1.85, 1.0, 0), "#d0322b")
			for k26: int in range(4):
				sb._box(r, Vector3(0.35, 0.085, 0.085), Vector3(0.6 + float(k26) * 0.8, 1.0, 0), WHITE)
			arm.position.y = 1.0
			_glow(sb, sb._box(r, Vector3(0.22, 0.15, 0.02), Vector3(0, 0.95, -0.21), "#3fd08f", false), "#3fd08f", 0.5)
			_stand(sb, r, spot_id, Vector3(-0.8, 0, -0.6))
		"fuel_pump":
			sb._box(r, Vector3(0.8, 0.15, 1.4), Vector3(0, 0.075, 0), "#c9c6bf")
			sb._box(r, Vector3(0.6, 1.7, 0.4), Vector3(0, 1.0, 0), c if c != "" else "#d0322b")
			_glow(sb, sb._box(r, Vector3(0.45, 0.3, 0.01), Vector3(0, 1.45, -0.205), "#9fe0ff", false), "#9fe0ff", 0.5)
			for sx8: float in [-0.25, 0.25]:
				sb._box(r, Vector3(0.08, 0.2, 0.08), Vector3(sx8, 0.95, -0.24), DARK)
			sb._box(r, Vector3(0.62, 0.25, 0.42), Vector3(0, 1.95, 0), WHITE)
			_stand(sb, r, spot_id, Vector3(0, 0, -1.0))
		"fuel_canopy":
			for sx9: float in [-5.0, 5.0]:
				sb._box(r, Vector3(0.35, 4.5, 0.35), Vector3(sx9, 2.25, 0), WHITE)
			sb._box(r, Vector3(14.0, 0.7, 7.0), Vector3(0, 4.85, 0), WHITE)
			sb._box(r, Vector3(14.05, 0.3, 7.05), Vector3(0, 4.6, 0), c if c != "" else "#d0322b")
			K2._sign(sb, r, text if text != "" else "PETRO", Vector3(0, 4.85, -3.52), 3.0, 0.5, WHITE, "#d0322b", 64)
		"price_sign":
			sb._box(r, Vector3(0.2, 3.5, 0.2), Vector3(0, 1.75, 0), METAL)
			sb._box(r, Vector3(1.6, 2.0, 0.25), Vector3(0, 4.2, 0), "#d0322b")
			for k27: int in range(3):
				K2._sign(sb, r, ["RON95 23.400", "E5 22.100", "DO 20.900"][k27], Vector3(0, 4.7 - float(k27) * 0.5, -0.13), 1.4, 0.35, "#22262b", "#ffd166", 36)
		"rail_track":
			sb._box(r, Vector3(40.0, 0.15, 3.0), Vector3(0, 0.0, 0), "#8a8580", false)
			for k28: int in range(40):
				sb._box(r, Vector3(0.25, 0.08, 2.6), Vector3(-19.5 + float(k28), 0.1, 0), "#6e4a2f", false)
			for sz2: float in [-0.72, 0.72]:
				sb._box(r, Vector3(40.0, 0.12, 0.08), Vector3(0, 0.2, sz2), METAL, false)
		"train":
			for k29: int in range(3):
				var x0: float = -10.0 + float(k29) * 10.2
				sb._box(r, Vector3(10.0, 2.8, 3.0), Vector3(x0, 1.85, 0), c if c != "" else WHITE)
				sb._box(r, Vector3(10.0, 0.35, 3.02), Vector3(x0, 1.2, 0), "#2e86c1")
				for w: int in range(6):
					_glass(sb, sb._box(r, Vector3(1.1, 0.8, 3.04), Vector3(x0 - 3.8 + float(w) * 1.5, 2.35, 0), "#3a4a5a"), "#3a4a5a", 0.85)
				for sd: float in [-1.0, 1.0]:
					sb._box(r, Vector3(1.1, 1.9, 3.05), Vector3(x0 + sd * 4.4, 1.6, 0), "#d9dde2")
			sb._box(r, Vector3(1.0, 2.4, 2.8), Vector3(-15.4, 1.65, 0), "#2e86c1")
		"platform":
			sb._box(r, Vector3(40.0, 0.05, 5.0), Vector3(0, 0.025, 0), "#c9c6bf", false)
			sb._box(r, Vector3(40.0, 0.02, 0.4), Vector3(0, 0.06, -2.3), "#f2d27a", false)
			sb._box(r, Vector3(40.0, 0.3, 0.2), Vector3(0, 0.15, -2.6), "#9b9a96", false)
		"platform_canopy":
			for k30: int in range(5):
				sb._box(r, Vector3(0.2, 3.4, 0.2), Vector3(-12.0 + float(k30) * 6.0, 2.7, 0.8), METAL)
			sb._box(r, Vector3(30.0, 0.2, 3.6), Vector3(0, 4.4, 0), c if c != "" else "#7f9aa8")
		"departure_board":
			sb._box(r, Vector3(0.12, 2.4, 0.12), Vector3(0, 2.2, 0), METAL)
			sb._box(r, Vector3(2.4, 0.9, 0.2), Vector3(0, 3.6, 0), DARK)
			for k31: int in range(3):
				K2._sign(sb, r, ["08:15  HA NOI    1", "08:40  HAI PHONG 2", "09:05  DA NANG   1"][k31], Vector3(0, 3.85 - float(k31) * 0.25, -0.11), 2.2, 0.22, DARK, "#ffd166", 28)
		"bus_fittings":
			# trang bi trong xe buyt (dung trong phong 2.6 x 10 m): cot vin, tay nam tren, ghe + vo lang tai xe, bang dong ho
			for k33: int in range(5):
				sb._cyl(r, 0.025, 0.025, 2.3, Vector3(0.45, 1.15, -3.2 + float(k33) * 1.6), "#f2b51c", 8)
			sb._box(r, Vector3(0.04, 0.04, 9.0), Vector3(0.45, 2.05, 0), METAL)
			sb._box(r, Vector3(0.04, 0.04, 9.0), Vector3(-0.45, 2.05, 0), METAL)
			sb._box(r, Vector3(2.5, 0.9, 0.5), Vector3(0, 0.45, -4.7), "#4a4d52")
			_glow(sb, sb._box(r, Vector3(0.5, 0.12, 0.02), Vector3(-0.6, 0.92, -4.44), "#3fd08f", false), "#3fd08f", 0.4)
			var whl: MeshInstance3D = sb._cyl(r, 0.22, 0.22, 0.04, Vector3(-0.7, 1.05, -4.25), DARK, 16)
			whl.rotation.x = 1.1
			sb._box(r, Vector3(0.5, 0.45, 0.5), Vector3(-0.7, 0.42, -3.7), DARK)
			sb._box(r, Vector3(0.5, 0.6, 0.1), Vector3(-0.7, 0.85, -3.45), DARK)
			sb._box(r, Vector3(0.9, 1.6, 0.05), Vector3(-0.85, 0.8, -3.1), "#c9a63c")
			_glow(sb, sb._box(r, Vector3(1.2, 0.18, 0.04), Vector3(0, 2.25, -4.9), "#ff9a3c", false), "#ff9a3c", 0.8)
			K2._sign(sb, r, text if text != "" else "32  BEN XE", Vector3(0, 2.25, -4.86), 1.1, 0.16, "#22262b", "#ff9a3c", 30)
		"cave_rocks":
			# da lom chom ap sat tuong hang (phong 14 x 12 m) de che duong vien hop
			var W2: float = 7.0
			var D2: float = 6.0
			for k60: int in range(28):
				var a: float = float(k60) / 28.0 * TAU
				var px: float = clampf(cos(a) * 9.0, -W2 + 0.4, W2 - 0.4)
				var pz: float = clampf(sin(a) * 9.0, -D2 + 0.4, D2 - 0.4)
				if pz > D2 - 0.5 and absf(px) < 2.2:
					continue
				if pz > 3.0 and px > 3.5:
					continue
				var rs2: float = 1.0 + fmod(float(k60) * 0.61, 1.3)
				var rk2: MeshInstance3D = sb._box(r, Vector3(rs2 * 1.3, rs2 * 1.8, rs2), Vector3(px, rs2 * 0.7, pz), ["#5a5550", "#4f4a45", "#66605a"][k60 % 3])
				rk2.rotation = Vector3(0.2 * sin(float(k60)), float(k60) * 0.9, 0.15 * cos(float(k60) * 2.0))
		"bus_seat_row":
			for k34: int in range(5):
				var z: float = -2.6 + float(k34) * 1.0
				sb._box(r, Vector3(0.9, 0.12, 0.45), Vector3(0, 0.48, z), c if c != "" else "#2e86c1")
				sb._box(r, Vector3(0.9, 0.55, 0.08), Vector3(0, 0.8, z + 0.24), c if c != "" else "#2e86c1")
				sb._box(r, Vector3(0.08, 0.42, 0.08), Vector3(0, 0.21, z), METAL)
			if spot_id != "":
				sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3(0, 0, -2.62)), K2._rot(r), 2, 0.5)
				for k35: int in range(5):
					sb._add_spot("%s_%02d" % [spot_id, k35 + 1], "sit", sb._local_to_world(r, Vector3(0, 0, -2.62 + float(k35) * 1.0)), K2._rot(r), 2, 0.5)
		"road_scroll":
			# canh ngoai cua so xe buyt (duong pho, cay, nha) - dung yen
			sb._box(r, Vector3(60.0, 0.02, 12.0), Vector3(0, -0.6, 0), "#6aa85a", false)
			sb._box(r, Vector3(60.0, 0.03, 6.0), Vector3(0, -0.58, 0), "#4a4d52", false)
			for k36: int in range(10):
				sb._cyl(r, 0.15, 0.2, 2.0, Vector3(-27.0 + float(k36) * 6.0, 0.4, -5.0), "#6e4a2f", 8)
				sb._sphere(r, 1.2, Vector3(-27.0 + float(k36) * 6.0, 2.0, -5.0), "#5fae3a")
				sb._box(r, Vector3(4.0, 3.0 + float(k36 % 3), 3.0), Vector3(-24.0 + float(k36) * 6.0, 1.0, 6.0), ["#e9d8c0", "#c9d8e0", "#f2d0b0"][k36 % 3])
		# ============================================================ cong viec
		"bank_counter":
			sb._box(r, Vector3(5.0, 1.1, 0.7), Vector3(0, 0.55, 0), c if c != "" else "#6e4a2f")
			sb._box(r, Vector3(5.05, 0.05, 0.75), Vector3(0, 1.12, 0), "#e8e2d6")
			for k37: int in range(3):
				_glass(sb, sb._box(r, Vector3(1.5, 0.9, 0.03), Vector3(-1.65 + float(k37) * 1.65, 1.6, 0), "#cfe8f5"), "#cfe8f5", 0.3)
				K2._sign(sb, r, "%d" % (k37 + 1), Vector3(-1.65 + float(k37) * 1.65, 2.2, -0.03), 0.25, 0.2, "#2e86c1", "#ffffff", 32)
				sb._box(r, Vector3(0.4, 0.25, 0.03), Vector3(-1.65 + float(k37) * 1.65, 1.3, 0.2), DARK)
			if spot_id != "":
				sb._add_spot(spot_id, "stand", sb._local_to_world(r, Vector3(0, 0, -1.6)), K2._rot(r) + 180.0, 3)
			for k38: int in range(3):
				var id2: String = "%s_%02d" % [spot_id, k38 + 1] if spot_id != "" else ""
				if id2 != "":
					sb._add_spot(id2, "stand", sb._local_to_world(r, Vector3(-1.65 + float(k38) * 1.65, 0, 0.75)), K2._rot(r), 1)
					sb._add_spot(id2 + "_client", "stand", sb._local_to_world(r, Vector3(-1.65 + float(k38) * 1.65, 0, -0.75)), K2._rot(r) + 180.0, 1)
			_slot(sb, r, slot_id, Vector3(0, 1.15, -0.2), ["small", "paper", "money"])
		"queue_posts":
			for k39: int in range(4):
				sb._cyl(r, 0.04, 0.04, 0.95, Vector3(-1.5 + float(k39), 0.48, 0), "#c9a63c", 8)
				sb._cyl(r, 0.15, 0.15, 0.03, Vector3(-1.5 + float(k39), 0.015, 0), "#c9a63c", 12)
			sb._box(r, Vector3(3.0, 0.04, 0.03), Vector3(0, 0.88, 0), "#d0322b")
		"police_desk":
			sb._box(r, Vector3(2.4, 1.1, 0.7), Vector3(0, 0.55, 0), "#2b3a5a")
			sb._box(r, Vector3(2.45, 0.05, 0.75), Vector3(0, 1.12, 0), "#e8e2d6")
			K2._sign(sb, r, text if text != "" else "POLICE", Vector3(0, 0.7, -0.36), 1.6, 0.3, "#2b3a5a", "#ffffff", 44)
			sb._box(r, Vector3(0.5, 0.32, 0.04), Vector3(0.6, 1.3, 0.15), DARK)
			if spot_id != "":
				sb._add_spot(spot_id, "stand", sb._local_to_world(r, Vector3(0, 0, 0.75)), K2._rot(r), 1)
				sb._add_spot(spot_id + "_front", "stand", sb._local_to_world(r, Vector3(0, 0, -0.8)), K2._rot(r) + 180.0, 2)
		"holding_cell":
			sb._box(r, Vector3(3.0, 0.05, 2.2), Vector3(0, 0.025, 0), "#9b9a96", false)
			for k40: int in range(16):
				sb._cyl(r, 0.025, 0.025, 2.4, Vector3(-1.5 + float(k40) * 0.2, 1.2, -1.1), METAL, 6)
			sb._box(r, Vector3(3.0, 0.08, 0.08), Vector3(0, 2.4, -1.1), METAL)
			sb._box(r, Vector3(1.8, 0.45, 0.6), Vector3(0, 0.225, 0.7), "#7d8790")
		"wanted_board":
			sb._box(r, Vector3(1.6, 1.0, 0.04), Vector3(0, 1.6, 0), "#c9a46a", false)
			for k41: int in range(4):
				sb._box(r, Vector3(0.3, 0.4, 0.01), Vector3(-0.55 + float(k41) * 0.37, 1.6, -0.025), "#f4ecd8", false)
			K2._sign(sb, r, "WANTED", Vector3(0, 2.0, -0.03), 0.8, 0.15, "#c9a46a", "#7a2a1a", 32)
		"pole_slide":
			sb._cyl(r, 0.05, 0.05, 3.8, Vector3(0, 1.9, 0), "#c9a63c", 10)
			sb._cyl(r, 0.6, 0.6, 0.12, Vector3(0, 0.06, 0), "#d0322b", 16)
		"helmet_rack":
			sb._box(r, Vector3(1.8, 0.05, 0.35), Vector3(0, 1.5, 0), WOOD)
			for k42: int in range(4):
				var _t3: MeshInstance3D = sb._sphere(r, 0.16, Vector3(-0.6 + float(k42) * 0.4, 1.66, 0), "#f2b51c")
				_t3.scale = Vector3(1.0, 0.8, 1.1)
				sb._box(r, Vector3(0.3, 0.9, 0.12), Vector3(-0.6 + float(k42) * 0.4, 0.75, 0.05), "#c9a63c")
		"exam_bed":
			sb._box(r, Vector3(0.7, 0.7, 1.9), Vector3(0, 0.35, 0), "#d9dde2")
			sb._box(r, Vector3(0.72, 0.1, 1.92), Vector3(0, 0.75, 0), c if c != "" else "#7fb8d0")
			var bk: MeshInstance3D = sb._box(r, Vector3(0.72, 0.1, 0.6), Vector3(0, 0.95, 0.75), c if c != "" else "#7fb8d0")
			bk.rotation.x = -0.6
			sb._box(r, Vector3(0.6, 0.01, 1.2), Vector3(0, 0.81, -0.3), WHITE, false)
			_sit(sb, r, spot_id, Vector3(0, 0, -0.2), 1, 0.78)
		"medicine_cabinet":
			sb._box(r, Vector3(1.0, 1.8, 0.4), Vector3(0, 0.9, 0), WHITE)
			_glass(sb, sb._box(r, Vector3(0.9, 1.0, 0.02), Vector3(0, 1.25, -0.21), "#cfe8f5"))
			for k43: int in range(9):
				sb._cyl(r, 0.04, 0.04, 0.12, Vector3(-0.3 + float(k43 % 3) * 0.3, 0.95 + float(k43 / 3) * 0.3, -0.05), ["#d0322b", "#f2b51c", "#27ae60"][k43 % 3], 8)
			sb._box(r, Vector3(0.3, 0.3, 0.01), Vector3(0, 0.45, -0.205), "#d0322b", false)
		"doctor_desk":
			sb._box(r, Vector3(1.4, 0.04, 0.7), Vector3(0, 0.74, 0), "#e8e2d6")
			for sx11: float in [-0.66, 0.66]:
				sb._box(r, Vector3(0.05, 0.72, 0.62), Vector3(sx11, 0.36, 0), METAL)
			sb._box(r, Vector3(0.45, 0.3, 0.03), Vector3(0.3, 0.98, 0.2), DARK)
			K2._chair(sb, r, Vector3(0, 0, 0.6), "#22262b", 180.0)
			K2._chair(sb, r, Vector3(0, 0, -0.65), "#7fb8d0", 0.0)
			if spot_id != "":
				sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3(0, 0, 0.6)), K2._rot(r), 1, 0.45)
				sb._add_spot(spot_id + "_patient", "sit", sb._local_to_world(r, Vector3(0, 0, -0.65)), K2._rot(r) + 180.0, 1, 0.45)
		"scale":
			sb._box(r, Vector3(0.4, 0.06, 0.4), Vector3(0, 0.03, 0), WHITE)
			sb._box(r, Vector3(0.05, 1.5, 0.05), Vector3(0, 0.78, 0.18), METAL)
			sb._box(r, Vector3(0.3, 0.2, 0.05), Vector3(0, 1.5, 0.18), WHITE)
		# ============================================================ giai tri
		"cinema_screen":
			sb._box(r, Vector3(9.0, 4.4, 0.1), Vector3(0, 3.0, 0), DARK)
			_glow(sb, sb._box(r, Vector3(8.6, 4.0, 0.02), Vector3(0, 3.0, -0.06), c if c != "" else "#bfe3ff", false), c if c != "" else "#bfe3ff", 1.2)
			for sx12: float in [-4.8, 4.8]:
				sb._box(r, Vector3(0.6, 5.0, 0.4), Vector3(sx12, 2.6, -0.1), "#7a1f2a")
		"cinema_seats":
			for row: int in range(4):
				for k44: int in range(8):
					var p: Vector3 = Vector3(-2.8 + float(k44) * 0.8, 0.3 * float(row), float(row) * 1.1)
					sb._box(r, Vector3(0.65, 0.12, 0.5), p + Vector3(0, 0.45, 0), c if c != "" else "#b02a3a")
					sb._box(r, Vector3(0.65, 0.65, 0.12), p + Vector3(0, 0.8, 0.26), c if c != "" else "#b02a3a")
					sb._box(r, Vector3(0.06, 0.45, 0.4), p + Vector3(0.36, 0.5, 0), DARK)
				sb._box(r, Vector3(6.6, 0.3 * float(row) + 0.02, 1.1), Vector3(0, 0.15 * float(row), float(row) * 1.1), "#3a2a2a")
			if spot_id != "":
				sb._add_spot(spot_id, "stand", sb._local_to_world(r, Vector3(0, 0, -1.0)), K2._rot(r) + 180.0, 3)
				for row2: int in range(4):
					sb._add_spot("%s_%d" % [spot_id, row2 + 1], "sit", sb._local_to_world(r, Vector3(0, 0.3 * float(row2), float(row2) * 1.1 - 0.05)), K2._rot(r), 4, 0.5 + 0.3 * float(row2))
		"popcorn_stand":
			sb._box(r, Vector3(1.4, 1.0, 0.6), Vector3(0, 0.5, 0), "#d0322b")
			_glass(sb, sb._box(r, Vector3(0.8, 0.7, 0.5), Vector3(-0.2, 1.4, 0), "#fff4c2"), "#fff4c2", 0.4)
			for k45: int in range(20):
				sb._sphere(r, 0.04, Vector3(-0.5 + fmod(float(k45) * 0.37, 0.6), 1.1 + float(k45 % 4) * 0.04, -0.15 + fmod(float(k45) * 0.23, 0.3)), "#fff4c2")
			_stand(sb, r, spot_id, Vector3(0, 0, -0.75), 2)
		"pool":
			sb._box(r, Vector3(12.4, 0.3, 0.4), Vector3(0, 0.15, -3.2), "#e8ecef")
			sb._box(r, Vector3(12.4, 0.3, 0.4), Vector3(0, 0.15, 3.2), "#e8ecef")
			sb._box(r, Vector3(0.4, 0.3, 6.0), Vector3(-6.0, 0.15, 0), "#e8ecef")
			sb._box(r, Vector3(0.4, 0.3, 6.0), Vector3(6.0, 0.15, 0), "#e8ecef")
			var water: MeshInstance3D = sb._box(r, Vector3(11.6, 0.05, 6.0), Vector3(0, 0.2, 0), "#4fb8e0", false)
			water.material_override = sb._mat("#4fb8e0", 0.05, 0.85)
			for k46: int in range(5):
				sb._box(r, Vector3(11.6, 0.04, 0.06), Vector3(0, 0.23, -2.4 + float(k46) * 1.2), ["#d0322b", WHITE][k46 % 2], false)
			sb._box(r, Vector3(11.6, 0.05, 6.0), Vector3(0, -0.9, 0), "#7fd0ea", false)
		"diving_board":
			sb._box(r, Vector3(0.5, 0.5, 0.6), Vector3(0, 0.25, 0.6), "#e8ecef")
			sb._box(r, Vector3(0.45, 0.06, 2.2), Vector3(0, 0.55, -0.4), "#2e86c1")
		"lifeguard_chair":
			for sx13: float in [-0.4, 0.4]:
				var lg: MeshInstance3D = sb._box(r, Vector3(0.08, 2.0, 0.08), Vector3(sx13, 1.0, 0), WHITE)
				lg.rotation.z = sx13 * 0.15
			sb._box(r, Vector3(0.7, 0.08, 0.6), Vector3(0, 1.9, 0), "#d0322b")
			sb._box(r, Vector3(0.7, 0.6, 0.08), Vector3(0, 2.2, 0.3), "#d0322b")
		"deck_chair":
			sb._box(r, Vector3(0.65, 0.3, 1.6), Vector3(0, 0.15, 0), WHITE)
			var dbk: MeshInstance3D = sb._box(r, Vector3(0.65, 0.06, 0.7), Vector3(0, 0.55, 0.6), c if c != "" else "#2e86c1")
			dbk.rotation.x = -0.9
			sb._box(r, Vector3(0.62, 0.05, 1.0), Vector3(0, 0.32, -0.25), c if c != "" else "#2e86c1")
			_sit(sb, r, spot_id, Vector3(0, 0, -0.1), 1, 0.35)
		"court_lines":
			sb._box(r, Vector3(15.0, 0.015, 26.0), Vector3(0, 0.008, 0), c if c != "" else "#c97a3c", false)
			for sz3: float in [-13.0, 0.0, 13.0]:
				sb._box(r, Vector3(15.0, 0.02, 0.08), Vector3(0, 0.012, sz3), WHITE, false)
			for sx14: float in [-7.5, 7.5]:
				sb._box(r, Vector3(0.08, 0.02, 26.0), Vector3(sx14, 0.012, 0), WHITE, false)
			sb._cyl(r, 1.8, 1.8, 0.016, Vector3(0, 0.01, 0), "#e0a060", 24)
			for sz4: float in [-1.0, 1.0]:
				sb._box(r, Vector3(4.9, 0.018, 5.8), Vector3(0, 0.011, sz4 * 10.1), "#b5653c", false)
		"bleachers":
			for row3: int in range(4):
				sb._box(r, Vector3(8.0, 0.45, 0.8), Vector3(0, 0.225 + float(row3) * 0.45, float(row3) * 0.8), c if c != "" else "#2e86c1")
				sb._box(r, Vector3(8.0, 0.45 * float(row3), 0.8), Vector3(0, 0.225 * float(row3), float(row3) * 0.8), "#7d8790")
			if spot_id != "":
				sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3(0, 0, 0)), K2._rot(r), 4, 0.45)
		"party_table":
			sb._box(r, Vector3(2.0, 0.05, 1.0), Vector3(0, 0.75, 0), WHITE)
			sb._box(r, Vector3(2.04, 0.35, 1.04), Vector3(0, 0.6, 0), c if c != "" else "#f6a6c1")
			for sx15: float in [-0.9, 0.9]:
				sb._box(r, Vector3(0.06, 0.72, 0.06), Vector3(sx15, 0.36, 0), METAL)
			_prop(r, "cake", Vector3(0, 0.78, 0))
			for k47: int in range(5):
				sb._cyl(r, 0.006, 0.006, 0.08, Vector3(-0.08 + float(k47) * 0.04, 0.98, 0), ["#2e86c1", "#d0322b", "#f2b51c", "#27ae60", "#8e44ad"][k47], 6)
				_glow(sb, sb._sphere(r, 0.012, Vector3(-0.08 + float(k47) * 0.04, 1.03, 0), "#ffcc33"), "#ffcc33", 2.0)
			for k48: int in range(4):
				_prop_if(r, "cup", Vector3(-0.8 + float(k48) * 0.5, 0.78, 0.3))
			if spot_id != "":
				sb._add_spot(spot_id, "stand", sb._local_to_world(r, Vector3(0, 0, -0.85)), K2._rot(r) + 180.0, 4)
			_slot(sb, r, slot_id, Vector3(0.6, 0.78, -0.1), ["small", "food", "drink"])
		"balloons":
			for k49: int in range(6):
				var bp: Vector3 = Vector3(sin(float(k49) * 2.3) * 0.25, 1.9 + float(k49 % 3) * 0.22, cos(float(k49) * 1.7) * 0.2)
				var _t4: MeshInstance3D = sb._sphere(r, 0.16, bp, ["#d0322b", "#2e86c1", "#f2b51c", "#27ae60", "#8e44ad", "#f6a6c1"][k49])
				_t4.scale = Vector3(1.0, 1.2, 1.0)
				var str_: MeshInstance3D = sb._box(r, Vector3(0.005, bp.y - 0.9, 0.005), Vector3(bp.x * 0.5, (bp.y + 0.9) * 0.5 - 0.1, bp.z * 0.5), WHITE, false)
				str_.rotation.z = -bp.x * 0.3
			sb._box(r, Vector3(0.2, 0.15, 0.2), Vector3(0, 0.75, 0), c if c != "" else "#f2b51c")
		"gift_pile":
			for k50: int in range(5):
				var gs: float = 0.2 + fmod(float(k50) * 0.13, 0.15)
				var gp: Vector3 = Vector3(-0.4 + float(k50) * 0.2, gs * 0.5 + float(k50 / 3) * 0.25, sin(float(k50)) * 0.15)
				sb._box(r, Vector3(gs, gs, gs), gp, ["#d0322b", "#2e86c1", "#f2b51c", "#27ae60", "#8e44ad"][k50])
				sb._box(r, Vector3(gs + 0.01, gs + 0.01, 0.04), gp, "#ffffff")
		# ============================================================ thien nhien
		"beach_umbrella":
			var pole: MeshInstance3D = sb._cyl(r, 0.03, 0.03, 2.4, Vector3(0, 1.1, 0), WHITE, 6)
			pole.rotation.z = 0.12
			for k51: int in range(8):
				var seg: MeshInstance3D = sb._box(r, Vector3(1.3, 0.04, 0.5), Vector3(0, 2.2, 0), ["#d0322b", WHITE][k51 % 2])
				seg.rotation = Vector3(0, float(k51) * PI / 4.0, -0.3)
				seg.position = Vector3(cos(float(k51) * PI / 4.0) * 0.6 + 0.13, 2.1, -sin(float(k51) * PI / 4.0) * 0.6)
			sb._box(r, Vector3(0.8, 0.02, 1.8), Vector3(0.6, 0.01, 0.4), c if c != "" else "#2e86c1", false)
			_sit(sb, r, spot_id, Vector3(0.6, 0, 0.4), 2, 0.05)
		"sandcastle":
			sb._box(r, Vector3(0.8, 0.25, 0.8), Vector3(0, 0.125, 0), "#e0c784")
			for sx16: float in [-0.3, 0.3]:
				for sz5: float in [-0.3, 0.3]:
					sb._cyl(r, 0.1, 0.12, 0.45, Vector3(sx16, 0.35, sz5), "#e0c784", 10)
					sb._cyl(r, 0.0, 0.12, 0.15, Vector3(sx16, 0.65, sz5), "#d9bd74", 10)
			sb._box(r, Vector3(0.3, 0.3, 0.3), Vector3(0, 0.4, 0), "#e0c784")
			_prop_if(r, "bucket", Vector3(0.6, 0, 0.3))
		"palm_tree":
			for k52: int in range(6):
				var tr: MeshInstance3D = sb._cyl(r, 0.14 - float(k52) * 0.01, 0.16 - float(k52) * 0.01, 0.75, Vector3(float(k52) * 0.08, 0.37 + float(k52) * 0.72, 0), "#9a7a4a", 8)
				tr.rotation.z = -0.1
			for k53: int in range(7):
				var lf: MeshInstance3D = sb._box(r, Vector3(1.8, 0.04, 0.35), Vector3(0, 0, 0), "#3fae4a")
				lf.rotation = Vector3(0, float(k53) * TAU / 7.0, -0.35)
				lf.position = Vector3(0.45 + cos(float(k53) * TAU / 7.0) * 0.8, 4.35, -sin(float(k53) * TAU / 7.0) * 0.8)
			for k54: int in range(3):
				sb._sphere(r, 0.12, Vector3(0.4 + float(k54) * 0.1, 4.2, 0.05 * float(k54)), "#7a5a2a")
		"sea":
			var sw: MeshInstance3D = sb._box(r, Vector3(80.0, 0.05, 40.0), Vector3(0, 0.03, 0), "#3fa0d8", false)
			sw.material_override = sb._mat("#3fa0d8", 0.05, 0.9)
			for k55: int in range(5):
				sb._box(r, Vector3(80.0, 0.04, 0.4), Vector3(0, 0.06, -19.0 + float(k55) * 0.9), WHITE, false)
		"lifeguard_tower":
			for sx17: float in [-0.8, 0.8]:
				for sz6: float in [-0.8, 0.8]:
					sb._box(r, Vector3(0.12, 2.2, 0.12), Vector3(sx17, 1.1, sz6), WHITE)
			sb._box(r, Vector3(2.0, 0.1, 2.0), Vector3(0, 2.2, 0), WHITE)
			sb._box(r, Vector3(2.0, 1.3, 2.0), Vector3(0, 2.9, 0), "#f2b51c")
			sb._box(r, Vector3(2.4, 0.12, 2.4), Vector3(0, 3.6, 0), "#d0322b")
			var ramp: MeshInstance3D = sb._box(r, Vector3(0.8, 0.08, 3.0), Vector3(0, 1.1, -2.2), WHITE)
			ramp.rotation.x = -0.7
		"mountain_peak":
			var h3: float = 14.0 if text == "" else text.to_float()
			sb._cyl(r, 0.0, h3 * 0.75, h3, Vector3(0, h3 * 0.5 - 0.2, 0), c if c != "" else "#8a8580", 7)
			sb._cyl(r, 0.0, h3 * 0.22, h3 * 0.3, Vector3(0, h3 * 0.85 - 0.2, 0), "#f4f8fb", 7)
		"cliff_rocks":
			for k56: int in range(6):
				var rs: float = 0.8 + fmod(float(k56) * 0.47, 1.2)
				var rk: MeshInstance3D = sb._box(r, Vector3(rs * 1.4, rs, rs), Vector3(-3.0 + float(k56) * 1.2, rs * 0.45, sin(float(k56) * 1.3) * 0.8), c if c != "" else "#8a8580")
				rk.rotation = Vector3(0.2 * sin(float(k56)), float(k56) * 0.7, 0.15 * cos(float(k56)))
		"viewpoint_railing":
			for k57: int in range(8):
				sb._box(r, Vector3(0.1, 1.1, 0.1), Vector3(-3.5 + float(k57), 0.55, 0), WOOD)
			for y2: float in [0.55, 1.05]:
				sb._box(r, Vector3(7.2, 0.08, 0.08), Vector3(0, y2, 0), WOOD)
			_stand(sb, r, spot_id, Vector3(0, 0, -0.7), 3)
		"trail_sign":
			sb._box(r, Vector3(0.1, 1.6, 0.1), Vector3(0, 0.8, 0), WOOD)
			for k58: int in range(2):
				var bd: MeshInstance3D = sb._box(r, Vector3(0.8, 0.2, 0.04), Vector3(0.3 - float(k58) * 0.6, 1.4 - float(k58) * 0.3, 0), "#a8774b")
				bd.rotation.y = float(k58) * 0.4
			K2._sign(sb, r, text if text != "" else "PEAK 2.1 KM", Vector3(0.3, 1.4, -0.03), 0.7, 0.15, "#a8774b", "#ffffff", 28)
		"reeds":
			for k59: int in range(14):
				var rp: Vector3 = Vector3(sin(float(k59) * 2.7) * 0.6, 0, cos(float(k59) * 1.9) * 0.4)
				var rd: MeshInstance3D = sb._box(r, Vector3(0.03, 1.3, 0.03), rp + Vector3(0, 0.6, 0), "#7a9a3a")
				rd.rotation.z = sin(float(k59)) * 0.15
				sb._cyl(r, 0.035, 0.035, 0.2, rp + Vector3(sin(float(k59)) * -0.09, 1.2, 0), "#6e4a2f", 6)
		"rowboat":
			sb._box(r, Vector3(1.1, 0.4, 3.0), Vector3(0, 0.25, 0), c if c != "" else "#c97a3c")
			sb._box(r, Vector3(0.9, 0.05, 2.7), Vector3(0, 0.45, 0), "#a8774b")
			for sz7: float in [-0.6, 0.5]:
				sb._box(r, Vector3(1.0, 0.06, 0.25), Vector3(0, 0.5, sz7), "#8a5a34")
			for sx18: float in [-1.0, 1.0]:
				var oar: MeshInstance3D = sb._box(r, Vector3(1.6, 0.04, 0.06), Vector3(sx18 * 0.9, 0.55, 0), "#8a5a34")
				oar.rotation.y = sx18 * 0.3
			_sit(sb, r, spot_id, Vector3(0, 0, -0.6), 2, 0.5)
		"dune":
			var dn: MeshInstance3D = sb._sphere(r, 4.0, Vector3(0, -1.6, 0), c if c != "" else "#e6c27a")
			dn.scale = Vector3(2.0, 0.7, 1.2)
		"cactus":
			sb._cyl(r, 0.22, 0.25, 2.6, Vector3(0, 1.3, 0), "#4f9a4a", 10)
			sb._sphere(r, 0.22, Vector3(0, 2.6, 0), "#4f9a4a")
			for sx19: float in [-1.0, 1.0]:
				var _t5: MeshInstance3D = sb._cyl(r, 0.13, 0.13, 0.5, Vector3(sx19 * 0.38, 1.2 + (0.3 if sx19 > 0 else 0.0), 0), "#4f9a4a", 8)
				_t5.rotation.z = PI / 2.0
				sb._cyl(r, 0.13, 0.13, 0.7, Vector3(sx19 * 0.6, 1.5 + (0.3 if sx19 > 0 else 0.0), 0), "#4f9a4a", 8)
				sb._sphere(r, 0.13, Vector3(sx19 * 0.6, 1.85 + (0.3 if sx19 > 0 else 0.0), 0), "#4f9a4a")
		"stalactites":
			for k61: int in range(9):
				var sp: Vector3 = Vector3(sin(float(k61) * 2.3) * 4.0, 0, cos(float(k61) * 1.7) * 3.0)
				var sh: float = 0.8 + fmod(float(k61) * 0.4, 1.0)
				var top: float = 4.5 if text == "" else text.to_float()
				sb._cyl(r, 0.2, 0.0, sh, sp + Vector3(0, top - sh * 0.5, 0), "#7a7068", 6)
				sb._cyl(r, 0.0, 0.25, 0.8, sp * 0.8 + Vector3(0.5, 0.4, 0), "#7a7068", 6)
		"crystals":
			for k62: int in range(7):
				var cp: Vector3 = Vector3(sin(float(k62) * 1.9) * 0.6, 0, cos(float(k62) * 2.4) * 0.4)
				var cr: MeshInstance3D = sb._cyl(r, 0.0, 0.14, 0.6 + fmod(float(k62) * 0.21, 0.5), cp + Vector3(0, 0.3, 0), c if c != "" else "#8fd8ff", 6)
				cr.rotation = Vector3(sin(float(k62)) * 0.4, 0, cos(float(k62)) * 0.4)
				_glow(sb, cr, c if c != "" else "#8fd8ff", 1.5)
		"torch":
			sb._cyl(r, 0.03, 0.04, 1.0, Vector3(0, 1.4, 0), WOOD, 6)
			_glow(sb, sb._sphere(r, 0.12, Vector3(0, 1.95, 0), "#ff9a3c"), "#ff9a3c", 3.0)
			var lt: OmniLight3D = OmniLight3D.new()
			lt.light_color = Color("#ffb066")
			lt.light_energy = 2.0
			lt.omni_range = 6.0
			lt.position = Vector3(0, 2.0, 0)
			r.add_child(lt)
		"tent":
			var t1: MeshInstance3D = sb._box(r, Vector3(2.2, 0.06, 1.7), Vector3(0, 0.75, -0.58), c if c != "" else "#e2733a")
			t1.rotation.x = -0.75
			var t2: MeshInstance3D = sb._box(r, Vector3(2.2, 0.06, 1.7), Vector3(0, 0.75, 0.58), c if c != "" else "#e2733a")
			t2.rotation.x = 0.75
			var _t6: MeshInstance3D = sb._box(r, Vector3(0.05, 0.05, 2.2), Vector3(0, 1.38, 0), "#5a3a22")
			_t6.rotation.y = PI / 2.0
			sb._box(r, Vector3(0.7, 0.9, 0.02), Vector3(-1.1, 0.45, 0), "#3a2a1a")
			_stand(sb, r, spot_id, Vector3(0, 0, -1.6), 2)
		"campfire":
			for k63: int in range(8):
				var a2: float = float(k63) / 8.0 * TAU
				sb._sphere(r, 0.12, Vector3(cos(a2) * 0.45, 0.06, sin(a2) * 0.45), "#8a8580")
			for k64: int in range(4):
				var lg2: MeshInstance3D = sb._cyl(r, 0.05, 0.05, 0.7, Vector3(0, 0.15, 0), "#6e4a2f", 6)
				lg2.rotation = Vector3(0, float(k64) * PI / 4.0, PI / 2.0 - 0.3)
			_glow(sb, sb._cyl(r, 0.0, 0.2, 0.5, Vector3(0, 0.4, 0), "#ff8a2a", 8), "#ff8a2a", 3.0)
			_glow(sb, sb._cyl(r, 0.0, 0.12, 0.35, Vector3(0.05, 0.38, 0.05), "#ffd84a", 8), "#ffd84a", 3.0)
			var lt2: OmniLight3D = OmniLight3D.new()
			lt2.light_color = Color("#ffa24a")
			lt2.light_energy = 2.5
			lt2.omni_range = 7.0
			lt2.position = Vector3(0, 0.8, 0)
			r.add_child(lt2)
			if spot_id != "":
				sb._add_spot(spot_id, "stand", sb._local_to_world(r, Vector3(0, 0, -1.3)), K2._rot(r) + 180.0, 3)
		"log_seat":
			var ls: MeshInstance3D = sb._cyl(r, 0.2, 0.2, 1.8, Vector3(0, 0.2, 0), "#7a5235", 10)
			ls.rotation.z = PI / 2.0
			_sit(sb, r, spot_id, Vector3(0, 0, 0), 2, 0.4)
		"lantern_post":
			sb._box(r, Vector3(0.06, 1.5, 0.06), Vector3(0, 0.75, 0), WOOD)
			_glow(sb, sb._box(r, Vector3(0.18, 0.25, 0.18), Vector3(0.12, 1.4, 0), "#ffd88a"), "#ffd88a", 2.0)
		_:
			return false
	return true
