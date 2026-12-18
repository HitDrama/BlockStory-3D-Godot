extends RefCounted
## Thu vien chi tiet V0.15: phong tam, phong tre em, cua hang tien loi, quan ca phe, tiem cat toc, van phong, phong gym,
## khu vui choi, nga tu (den giao thong chay theo thoi gian), rung, vung tuyet, duong lang.
## Quy uoc nhu kit_v2/v3: mat truoc chi tiet huong -Z cuc bo; spot dung "truoc" chi tiet nhin ve chi tiet (rot + 180).

const K2: GDScript = preload("res://scripts/set/kit_v2.gd")
const PB: GDScript = preload("res://scripts/set/prop_builder.gd")
const METAL: String = "#9aa4ad"
const DARK: String = "#2b2f36"
const WHITE: String = "#f4f6f8"


static func _prop(r: Node3D, model: String, pos: Vector3, yaw: float = 0.0, col: String = "") -> void:
	var n: Node3D = PB.build(model, col)
	n.position = pos
	n.rotation.y = yaw
	r.add_child(n)


static func _stand(sb: RefCounted, r: Node3D, spot_id: String, local: Vector3, cap: int = 1) -> void:
	if spot_id != "":
		sb._add_spot(spot_id, "stand", sb._local_to_world(r, local), K2._rot(r) + 180.0, cap)


static func build(sb: RefCounted, r: Node3D, piece: String, col: String, text: String, spot_id: String, slot_id: String) -> bool:
	var c: String = col
	match piece:
		# ============================================================ phong tam
		"bathtub":
			sb._box(r, Vector3(1.6, 0.55, 0.75), Vector3(0, 0.275, 0), c if c != "" else WHITE)
			sb._box(r, Vector3(1.45, 0.06, 0.6), Vector3(0, 0.5, 0), "#bfe3f2").material_override = sb._mat("#bfe3f2", 0.1, 0.7)
			sb._cyl(r, 0.025, 0.025, 0.25, Vector3(0.7, 0.68, 0.25), METAL, 8)
			sb._box(r, Vector3(0.03, 0.03, 0.15), Vector3(0.7, 0.8, 0.18), METAL)
			sb._box(r, Vector3(1.7, 0.03, 0.03), Vector3(0, 2.0, -0.38), METAL)
			for i: int in range(6):
				sb._box(r, Vector3(0.12, 1.3, 0.03), Vector3(-0.8 + float(i) * 0.12, 1.35, -0.38 + sin(float(i) * 1.7) * 0.03), "#9fd8d0")
			_stand(sb, r, spot_id, Vector3(0.3, 0, -0.75))
		"toilet":
			sb._box(r, Vector3(0.4, 0.7, 0.2), Vector3(0, 0.75, 0.25), c if c != "" else WHITE)
			sb._cyl(r, 0.16, 0.13, 0.38, Vector3(0, 0.19, -0.05), c if c != "" else WHITE, 14)
			sb._cyl(r, 0.2, 0.2, 0.04, Vector3(0, 0.4, -0.08), "#e8ecef", 14)
			sb._box(r, Vector3(0.08, 0.02, 0.04), Vector3(0.12, 1.0, 0.2), METAL)
			if spot_id != "":
				sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3(0, 0, -0.32)), K2._rot(r), 1, 0.42)
		"sink_vanity":
			sb._box(r, Vector3(0.9, 0.8, 0.5), Vector3(0, 0.4, 0), c if c != "" else "#8a6a48")
			sb._box(r, Vector3(0.95, 0.05, 0.55), Vector3(0, 0.83, 0), "#eef0f2")
			sb._cyl(r, 0.17, 0.14, 0.06, Vector3(0, 0.86, -0.02), WHITE, 14)
			sb._cyl(r, 0.015, 0.015, 0.18, Vector3(0, 0.95, 0.15), METAL, 8)
			sb._box(r, Vector3(0.03, 0.03, 0.1), Vector3(0, 1.03, 0.1), METAL)
			var mir: MeshInstance3D = sb._box(r, Vector3(0.8, 0.7, 0.02), Vector3(0, 1.55, 0.25), "#cfe6f2", false)
			mir.material_override = sb._mat("#cfe6f2", 0.05)
			sb._box(r, Vector3(0.84, 0.74, 0.015), Vector3(0, 1.55, 0.265), "#8a6a48", false)
			_prop(r, "toothbrush", Vector3(0.32, 0.86, 0.12), 0.3)
			_stand(sb, r, spot_id, Vector3(0, 0, -0.65))
			if slot_id != "":
				sb._add_slot(slot_id, sb._local_to_world(r, Vector3(-0.3, 0.86, 0.1)), ["small", "bathroom"])
		"towel_rack":
			for sx: float in [-0.3, 0.3]:
				sb._cyl(r, 0.015, 0.015, 1.2, Vector3(sx, 0.6, 0), METAL, 6)
			sb._box(r, Vector3(0.6, 0.02, 0.02), Vector3(0, 1.1, 0), METAL)
			sb._box(r, Vector3(0.5, 0.6, 0.04), Vector3(0, 0.82, 0), c if c != "" else "#9fd8d0")
		"washing_machine":
			sb._box(r, Vector3(0.6, 0.85, 0.6), Vector3(0, 0.425, 0), WHITE)
			var _t1: MeshInstance3D = sb._cyl(r, 0.2, 0.2, 0.03, Vector3(0, 0.45, -0.3), "#9fcbe6", 18)
			_t1.rotation.x = PI / 2.0
			sb._box(r, Vector3(0.5, 0.1, 0.02), Vector3(0, 0.75, -0.305), "#c9d3dc")
		"bath_mat":
			sb._box(r, Vector3(0.8, 0.015, 0.5), Vector3(0, 0.008, 0), c if c != "" else "#9fd8d0", false)
		# ============================================================ phong tre em
		"toy_shelf":
			var tc: String = c if c != "" else "#f2d27a"
			sb._box(r, Vector3(1.2, 1.2, 0.04), Vector3(0, 0.6, 0.155), tc)
			for sx: float in [-0.58, 0.58]:
				sb._box(r, Vector3(0.04, 1.2, 0.35), Vector3(sx, 0.6, 0.0), tc)
			sb._box(r, Vector3(1.2, 0.04, 0.35), Vector3(0, 1.2, 0.0), tc)
			for y: float in [0.05, 0.45, 0.85]:
				sb._box(r, Vector3(1.12, 0.03, 0.33), Vector3(0, y + 0.02, -0.02), "#ffffff")
			_prop(r, "teddy_bear", Vector3(-0.35, 0.87, -0.05), PI)
			_prop(r, "toy_car", Vector3(0.25, 0.48, -0.05), PI + 0.3)
			_prop(r, "basketball", Vector3(0.3, 0.08, -0.05))
			for i2: int in range(3):
				sb._box(r, Vector3(0.12, 0.12, 0.12), Vector3(-0.35 + float(i2) * 0.14, 0.53, -0.05), ["#d0322b", "#2e86c1", "#27ae60"][i2])
			_stand(sb, r, spot_id, Vector3(0, 0, -0.7))
		"toy_box":
			sb._box(r, Vector3(0.7, 0.45, 0.45), Vector3(0, 0.225, 0), c if c != "" else "#e2733a")
			var lid: MeshInstance3D = sb._box(r, Vector3(0.72, 0.04, 0.47), Vector3(0, 0.6, 0.2), "#f2b51c")
			lid.rotation.x = -1.2
			sb._sphere(r, 0.09, Vector3(-0.15, 0.47, 0), "#27ae60")
			sb._box(r, Vector3(0.12, 0.12, 0.12), Vector3(0.15, 0.48, 0.02), "#2e86c1")
		"kids_poster":
			K2._sign(sb, r, text if text != "" else "ABC 123", Vector3(0, 1.6, 0), 0.9, 0.6, c if c != "" else "#ffe08a", "#2e86c1", 48)
		# ============================================================ cua hang tien loi
		"snack_rack":
			sb._box(r, Vector3(1.0, 1.1, 0.4), Vector3(0, 0.55, 0.05), "#d9dde2")
			for k: int in range(3):
				for j: int in range(4):
					_prop(r, ["chips_bag", "cookie_box", "chocolate_bar"][k], Vector3(-0.36 + float(j) * 0.24, 0.12 + float(k) * 0.36, -0.12), PI)
			_stand(sb, r, spot_id, Vector3(0, 0, -0.75))
		"atm":
			sb._box(r, Vector3(0.7, 1.6, 0.6), Vector3(0, 0.8, 0), c if c != "" else "#2e86c1")
			var scr: MeshInstance3D = sb._box(r, Vector3(0.4, 0.3, 0.02), Vector3(0, 1.25, -0.31), "#9fe0ff", false)
			scr.material_override = sb._mat("#9fe0ff", 0.4, 1.0, 0.8)
			sb._box(r, Vector3(0.3, 0.12, 0.15), Vector3(0, 0.95, -0.35), DARK)
			K2._sign(sb, r, "ATM", Vector3(0, 1.75, -0.31), 0.6, 0.18, "#22262b", "#ffffff", 40)
			_stand(sb, r, spot_id, Vector3(0, 0, -0.75))
		"coffee_machine_bar":
			sb._box(r, Vector3(2.4, 1.0, 0.6), Vector3(0, 0.5, 0), c if c != "" else "#6e4a2f")
			sb._box(r, Vector3(2.45, 0.05, 0.65), Vector3(0, 1.02, 0), "#e8e2d6")
			sb._box(r, Vector3(0.6, 0.45, 0.4), Vector3(-0.6, 1.27, 0.05), "#c9d3dc").material_override = sb._mat("#c9d3dc", 0.25)
			sb._box(r, Vector3(0.5, 0.06, 0.1), Vector3(-0.6, 1.15, -0.18), DARK)
			for i3: int in range(4):
				sb._cyl(r, 0.04, 0.035, 0.09, Vector3(0.1 + float(i3) * 0.12, 1.09, -0.1), WHITE, 10)
			var glass: MeshInstance3D = sb._box(r, Vector3(0.7, 0.35, 0.45), Vector3(0.75, 1.22, 0), "#dff1fa")
			glass.material_override = sb._mat("#dff1fa", 0.05, 0.35)
			_prop(r, "donut", Vector3(0.6, 1.06, 0))
			_prop(r, "cake", Vector3(0.88, 1.06, 0))
			if spot_id != "":
				sb._add_spot(spot_id, "stand", sb._local_to_world(r, Vector3(0, 0, 0.75)), K2._rot(r), 1)
			if slot_id != "":
				sb._add_slot(slot_id, sb._local_to_world(r, Vector3(0.0, 1.05, -0.2)), ["small", "food", "drink"])
		# ============================================================ tiem cat toc
		"barber_chair":
			sb._cyl(r, 0.25, 0.3, 0.08, Vector3(0, 0.04, 0), METAL, 14)
			sb._cyl(r, 0.06, 0.06, 0.4, Vector3(0, 0.25, 0), METAL, 8)
			sb._box(r, Vector3(0.6, 0.12, 0.55), Vector3(0, 0.5, 0), c if c != "" else "#d0322b")
			sb._box(r, Vector3(0.6, 0.7, 0.1), Vector3(0, 0.9, 0.25), c if c != "" else "#d0322b")
			sb._box(r, Vector3(0.3, 0.15, 0.08), Vector3(0, 1.35, 0.27), DARK)
			for sx2: float in [-1.0, 1.0]:
				sb._box(r, Vector3(0.08, 0.06, 0.45), Vector3(sx2 * 0.32, 0.72, -0.02), DARK)
			sb._box(r, Vector3(0.4, 0.04, 0.2), Vector3(0, 0.2, -0.45), METAL)
			if spot_id != "":
				sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3(0, 0, -0.05)), K2._rot(r), 1, 0.56)
		"barber_mirror":
			var m2: MeshInstance3D = sb._box(r, Vector3(1.1, 1.0, 0.03), Vector3(0, 1.55, 0), "#cfe6f2", false)
			m2.material_override = sb._mat("#cfe6f2", 0.05)
			sb._box(r, Vector3(1.16, 1.06, 0.02), Vector3(0, 1.55, 0.02), DARK, false)
			sb._box(r, Vector3(1.1, 0.04, 0.25), Vector3(0, 1.0, -0.12), "#e8e2d6")
			for i4: int in range(4):
				_prop(r, "shampoo", Vector3(-0.4 + float(i4) * 0.22, 1.02, -0.12), PI, ["", "#d0322b", "#27ae60", "#8e44ad"][i4])
			_prop(r, "scissors", Vector3(0.4, 1.025, -0.15))
		"hair_pole":
			sb._cyl(r, 0.08, 0.08, 0.7, Vector3(0, 1.8, 0), WHITE, 14)
			for i5: int in range(5):
				var st: MeshInstance3D = sb._box(r, Vector3(0.17, 0.05, 0.17), Vector3(0, 1.52 + float(i5) * 0.14, 0), ["#d0322b", "#2e86c1"][i5 % 2])
				st.rotation = Vector3(0.35, float(i5) * 0.6, 0)
			sb._sphere(r, 0.09, Vector3(0, 2.2, 0), METAL)
			sb._sphere(r, 0.09, Vector3(0, 1.42, 0), METAL)
		# ============================================================ van phong
		"office_desk":
			sb._box(r, Vector3(1.4, 0.04, 0.7), Vector3(0, 0.74, 0), c if c != "" else "#e8e2d6")
			for sx3: float in [-0.66, 0.66]:
				sb._box(r, Vector3(0.05, 0.72, 0.62), Vector3(sx3, 0.36, 0), METAL)
			sb._box(r, Vector3(0.55, 0.34, 0.03), Vector3(0, 1.0, 0.2), DARK)
			var mon: MeshInstance3D = sb._box(r, Vector3(0.5, 0.29, 0.01), Vector3(0, 1.0, 0.184), "#3f8fd0", false)
			mon.material_override = sb._mat("#3f8fd0", 0.4, 1.0, 0.6)
			sb._box(r, Vector3(0.05, 0.12, 0.05), Vector3(0, 0.82, 0.22), DARK)
			sb._box(r, Vector3(0.42, 0.02, 0.14), Vector3(0, 0.77, -0.05), "#c9d3dc")
			sb._box(r, Vector3(0.06, 0.02, 0.1), Vector3(0.32, 0.77, -0.05), "#c9d3dc")
			# ghe van phong phia nguoi ngoi (-Z)
			sb._cyl(r, 0.28, 0.28, 0.04, Vector3(0, 0.06, -0.55), DARK, 10)
			sb._cyl(r, 0.03, 0.03, 0.35, Vector3(0, 0.25, -0.55), METAL, 6)
			sb._box(r, Vector3(0.5, 0.08, 0.48), Vector3(0, 0.46, -0.55), "#22262b")
			sb._box(r, Vector3(0.48, 0.55, 0.07), Vector3(0, 0.78, -0.8), "#22262b")
			if spot_id != "":
				sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3(0, 0, -0.55)), K2._rot(r) + 180.0, 1, 0.5)
			if slot_id != "":
				sb._add_slot(slot_id, sb._local_to_world(r, Vector3(-0.45, 0.76, -0.05)), ["small", "paper", "device", "drink"])
		"filing_cabinet":
			sb._box(r, Vector3(0.45, 1.3, 0.6), Vector3(0, 0.65, 0), c if c != "" else "#8d969e")
			for i6: int in range(4):
				sb._box(r, Vector3(0.12, 0.03, 0.02), Vector3(0, 0.25 + float(i6) * 0.3, -0.31), DARK)
		"water_cooler":
			sb._box(r, Vector3(0.35, 1.0, 0.35), Vector3(0, 0.5, 0), WHITE)
			var bot: MeshInstance3D = sb._cyl(r, 0.14, 0.14, 0.4, Vector3(0, 1.2, 0), "#7fc6ea", 14)
			bot.material_override = sb._mat("#7fc6ea", 0.1, 0.6)
			sb._box(r, Vector3(0.06, 0.06, 0.05), Vector3(-0.07, 0.8, -0.19), "#2e86c1")
			sb._box(r, Vector3(0.06, 0.06, 0.05), Vector3(0.07, 0.8, -0.19), "#d0322b")
		"printer":
			sb._box(r, Vector3(0.6, 0.7, 0.5), Vector3(0, 0.35, 0), "#d9dde2")
			sb._box(r, Vector3(0.62, 0.3, 0.52), Vector3(0, 0.85, 0), "#c9ced4")
			sb._box(r, Vector3(0.35, 0.02, 0.25), Vector3(0, 1.01, -0.05), WHITE)
		"office_partition":
			sb._box(r, Vector3(1.6, 1.25, 0.06), Vector3(0, 0.625, 0), c if c != "" else "#7f9aa8")
			sb._box(r, Vector3(1.62, 0.04, 0.08), Vector3(0, 1.26, 0), METAL)
		# ============================================================ phong gym
		"treadmill":
			sb._box(r, Vector3(0.75, 0.2, 1.8), Vector3(0, 0.1, 0), DARK)
			sb._box(r, Vector3(0.55, 0.02, 1.5), Vector3(0, 0.21, 0.05), "#3a3f46")
			for sx4: float in [-0.33, 0.33]:
				sb._box(r, Vector3(0.05, 1.1, 0.05), Vector3(sx4, 0.75, -0.8), METAL)
			sb._box(r, Vector3(0.7, 0.25, 0.12), Vector3(0, 1.3, -0.82), DARK)
			sb._box(r, Vector3(0.4, 0.15, 0.01), Vector3(0, 1.33, -0.89), "#3fd08f").material_override = sb._mat("#3fd08f", 0.4, 1.0, 0.6)
			if spot_id != "":
				sb._add_spot(spot_id, "stand", sb._local_to_world(r, Vector3(0, 0.0, 0.1)), K2._rot(r), 1)
		"bench_press":
			sb._box(r, Vector3(0.32, 0.45, 1.2), Vector3(0, 0.225, 0), "#22262b")
			for sx5: float in [-0.5, 0.5]:
				sb._box(r, Vector3(0.05, 1.1, 0.05), Vector3(sx5, 0.55, -0.45), METAL)
			var _t2: MeshInstance3D = sb._cyl(r, 0.02, 0.02, 1.6, Vector3(0, 1.05, -0.45), METAL, 8)
			_t2.rotation.z = PI / 2.0
			for sx6: float in [-0.7, 0.7]:
				var _t3: MeshInstance3D = sb._cyl(r, 0.2, 0.2, 0.06, Vector3(sx6, 1.05, -0.45), DARK, 16)
				_t3.rotation.z = PI / 2.0
		"dumbbell_rack":
			sb._box(r, Vector3(1.6, 0.6, 0.4), Vector3(0, 0.3, 0), "#3a3f46")
			for i7: int in range(5):
				_prop(r, "dumbbell", Vector3(-0.6 + float(i7) * 0.3, 0.62, 0), PI / 2.0, ["", "#d0322b", "#2e86c1", "", "#27ae60"][i7])
			_stand(sb, r, spot_id, Vector3(0, 0, -0.8))
		"exercise_mat":
			sb._box(r, Vector3(0.65, 0.015, 1.8), Vector3(0, 0.008, 0), c if c != "" else "#8e44ad", false)
		"punching_bag":
			sb._box(r, Vector3(0.05, 0.05, 0.9), Vector3(0, 2.6, 0.35), METAL)
			sb._cyl(r, 0.005, 0.005, 0.6, Vector3(0, 2.3, 0), DARK, 4)
			sb._cyl(r, 0.18, 0.18, 1.0, Vector3(0, 1.5, 0), c if c != "" else "#d0322b", 14)
		"wall_mirror":
			var wm: MeshInstance3D = sb._box(r, Vector3(3.0, 1.8, 0.03), Vector3(0, 1.3, 0), "#cfe6f2", false)
			wm.material_override = sb._mat("#cfe6f2", 0.05)
		# ============================================================ khu vui choi tre em
		"merry_go_round":
			sb._cyl(r, 1.2, 1.2, 0.12, Vector3(0, 0.25, 0), c if c != "" else "#e2733a", 24)
			sb._cyl(r, 0.08, 0.08, 0.3, Vector3(0, 0.1, 0), METAL, 8)
			for i8: int in range(6):
				var a: float = float(i8) * TAU / 6.0
				var bar: MeshInstance3D = sb._box(r, Vector3(0.04, 0.6, 0.04), Vector3(cos(a) * 0.9, 0.6, sin(a) * 0.9), "#f2b51c")
				bar.rotation.y = a
			sb._cyl(r, 0.9, 0.9, 0.04, Vector3(0, 0.9, 0), "#f2b51c", 24)
		"climbing_frame":
			for sx7: float in [-1.0, 1.0]:
				for sz7: float in [-1.0, 1.0]:
					sb._cyl(r, 0.05, 0.05, 2.0, Vector3(sx7 * 1.0, 1.0, sz7 * 0.7), c if c != "" else "#2e86c1", 8)
			for y2: float in [0.6, 1.2, 1.8]:
				for sz8: float in [-0.7, 0.7]:
					sb._box(r, Vector3(2.0, 0.04, 0.04), Vector3(0, y2, sz8), "#f2b51c")
				for k2: int in range(5):
					sb._box(r, Vector3(0.04, 0.04, 1.4), Vector3(-0.8 + float(k2) * 0.4, y2, 0), "#f2b51c")
			sb._box(r, Vector3(2.1, 0.05, 1.5), Vector3(0, 2.0, 0), "#d0322b")
		"soft_floor":
			sb._box(r, Vector3(6.0, 0.02, 5.0), Vector3(0, 0.01, 0), c if c != "" else "#d9534f", false)
		# ============================================================ nga tu
		"traffic_light":
			sb._cyl(r, 0.07, 0.08, 3.2, Vector3(0, 1.6, 0), "#3a3f46", 10)
			var head: Node3D = Node3D.new()
			head.name = "TrafficLight"
			head.position = Vector3(0, 2.9, 0)
			head.set_meta("tl_phase", float(text.to_float()) if text != "" else 0.0)
			r.add_child(head)
			sb._box(head, Vector3(0.32, 0.9, 0.3), Vector3(0, 0, 0), "#22262b")
			for k3: int in range(3):
				var lamp: MeshInstance3D = sb._sphere(head, 0.1, Vector3(0, 0.28 - float(k3) * 0.28, -0.16), ["#ff3b30", "#ffcc00", "#34c759"][k3])
				lamp.name = ["LampR", "LampY", "LampG"][k3]
				lamp.material_override = sb._mat(["#ff3b30", "#ffcc00", "#34c759"][k3], 0.4, 1.0, 0.0)
				sb._box(head, Vector3(0.26, 0.03, 0.12), Vector3(0, 0.4 - float(k3) * 0.28, -0.2), "#22262b")
		"zebra_crossing":
			for k4: int in range(8):
				sb._box(r, Vector3(0.5, 0.012, 3.0), Vector3(-1.75 + float(k4) * 0.5, 0.02, 0), WHITE if k4 % 2 == 0 else "#4a4d52", false)
		"road_cross":
			sb._box(r, Vector3(60.0, 0.02, 7.0), Vector3(0, 0.004, 0), "#4a4d52", false)
			sb._box(r, Vector3(7.0, 0.021, 60.0), Vector3(0, 0.005, 0), "#4a4d52", false)
			for k5: int in range(-14, 15):
				if absi(k5) < 3:
					continue
				sb._box(r, Vector3(1.2, 0.025, 0.12), Vector3(float(k5) * 2.0, 0.006, 0), "#f2d27a", false)
				sb._box(r, Vector3(0.12, 0.025, 1.2), Vector3(0, 0.006, float(k5) * 2.0), "#f2d27a", false)
		"stop_sign":
			sb._cyl(r, 0.035, 0.035, 2.2, Vector3(0, 1.1, 0), METAL, 8)
			var sg: MeshInstance3D = sb._cyl(r, 0.32, 0.32, 0.03, Vector3(0, 2.2, -0.04), "#d0322b", 8)
			sg.rotation.x = PI / 2.0
			K2._sign(sb, r, text if text != "" else "STOP", Vector3(0, 2.2, -0.065), 0.42, 0.14, "#d0322b", "#ffffff", 40)
		# ============================================================ rung / tuyet / lang que
		"fallen_log":
			var lg: MeshInstance3D = sb._cyl(r, 0.25, 0.28, 3.0, Vector3(0, 0.27, 0), "#7a5235", 12)
			lg.rotation.z = PI / 2.0
			for sx8: float in [-1.5, 1.5]:
				var cut: MeshInstance3D = sb._cyl(r, 0.24, 0.24, 0.02, Vector3(sx8, 0.27, 0), "#d9b38a", 12)
				cut.rotation.z = PI / 2.0
			sb._sphere(r, 0.12, Vector3(0.4, 0.5, 0.1), "#6cbf5a")
		"mushrooms":
			for k6: int in range(4):
				var mp: Vector3 = Vector3(float(k6 % 2) * 0.25 - 0.1, 0, float(k6 / 2) * 0.2 - 0.1)
				sb._cyl(r, 0.025, 0.03, 0.12, mp + Vector3(0, 0.06, 0), "#f4f1e8", 8)
				var _t4: MeshInstance3D = sb._sphere(r, 0.07, mp + Vector3(0, 0.13, 0), "#d0322b")
				_t4.scale = Vector3(1.0, 0.5, 1.0)
		"tree_pine_snow":
			sb._cyl(r, 0.16, 0.2, 1.2, Vector3(0, 0.6, 0), "#6e4a2f", 8)
			for k7: int in range(3):
				var h2: float = 1.0 + float(k7) * 0.9
				var rr: float = 1.4 - float(k7) * 0.4
				sb._cyl(r, 0.02, rr, 1.3, Vector3(0, h2 + 0.5, 0), "#2f6f4f", 10)
				sb._cyl(r, 0.02, rr * 0.92, 0.35, Vector3(0, h2 + 0.95, 0), "#f4f8fb", 10)
		"snowman":
			sb._sphere(r, 0.45, Vector3(0, 0.42, 0), "#f4f8fb")
			sb._sphere(r, 0.33, Vector3(0, 1.05, 0), "#f4f8fb")
			sb._sphere(r, 0.23, Vector3(0, 1.52, 0), "#f4f8fb")
			var _t5: MeshInstance3D = sb._cyl(r, 0.0, 0.04, 0.22, Vector3(0, 1.52, -0.3), "#f07a2a", 8)
			_t5.rotation.x = -PI / 2.0
			for sx9: float in [-0.08, 0.08]:
				sb._sphere(r, 0.03, Vector3(sx9, 1.6, -0.2), DARK)
			sb._cyl(r, 0.2, 0.2, 0.25, Vector3(0, 1.82, 0), DARK, 12)
			sb._box(r, Vector3(0.5, 0.06, 0.12), Vector3(0, 1.3, -0.15), "#d0322b")
		"log_cabin":
			for k8: int in range(8):
				sb._box(r, Vector3(5.0, 0.3, 4.0), Vector3(0, 0.15 + float(k8) * 0.3, 0), "#8a5a34" if k8 % 2 == 0 else "#7a4e2c")
			var roof1: MeshInstance3D = sb._box(r, Vector3(5.6, 0.15, 2.6), Vector3(0, 3.0, -1.0), "#f4f8fb")
			roof1.rotation.x = 0.6
			var roof2: MeshInstance3D = sb._box(r, Vector3(5.6, 0.15, 2.6), Vector3(0, 3.0, 1.0), "#f4f8fb")
			roof2.rotation.x = -0.6
			K2._door(sb, r, Vector3(0, 1.05, -2.02), 1.0, 2.1, "#5a3a22", "#3a2a1a")
			K2._window(sb, r, Vector3(1.5, 1.4, -2.02), 0.9, 0.8, "#3a2a1a")
			sb._box(r, Vector3(0.5, 1.2, 0.5), Vector3(1.6, 3.4, 0.8), "#9b9a96")
			if spot_id != "":
				sb._add_spot(spot_id, "door", sb._local_to_world(r, Vector3(0, 0, -2.6)), K2._rot(r) + 180.0, 2)
		"rice_paddy":
			sb._box(r, Vector3(8.0, 0.04, 6.0), Vector3(0, 0.02, 0), "#6fae8f", false).material_override = sb._mat("#6fae8f", 0.1, 0.9)
			for i9: int in range(16):
				for j9: int in range(12):
					sb._box(r, Vector3(0.12, 0.35, 0.12), Vector3(-3.6 + float(i9) * 0.48, 0.2, -2.6 + float(j9) * 0.47), "#7cc84a")
			for sz9: float in [-3.05, 3.05]:
				sb._box(r, Vector3(8.2, 0.2, 0.3), Vector3(0, 0.1, sz9), "#8a6a48")
		"bamboo":
			for k9: int in range(7):
				var bp: Vector3 = Vector3(sin(float(k9) * 2.1) * 0.5, 0, cos(float(k9) * 1.7) * 0.5)
				var hb: float = 4.0 + fmod(float(k9) * 0.73, 1.5)
				var stalk: MeshInstance3D = sb._cyl(r, 0.05, 0.06, hb, bp + Vector3(0, hb * 0.5, 0), "#7fae3a", 8)
				stalk.rotation.z = sin(float(k9)) * 0.08
				for l2: int in range(3):
					var leaf: MeshInstance3D = sb._box(r, Vector3(0.6, 0.02, 0.15), bp + Vector3(0.2, hb * (0.6 + float(l2) * 0.15), 0), "#5f9e3a")
					leaf.rotation = Vector3(0.3, float(k9 + l2) * 1.3, 0.4)
		"banana_tree":
			sb._cyl(r, 0.14, 0.18, 2.4, Vector3(0, 1.2, 0), "#8ab05a", 10)
			for k10: int in range(6):
				var lf: MeshInstance3D = sb._box(r, Vector3(1.6, 0.03, 0.45), Vector3(0, 2.4, 0), "#5fae3a")
				lf.rotation = Vector3(0, float(k10) * TAU / 6.0, -0.5)
				lf.position = Vector3(cos(float(k10) * TAU / 6.0) * 0.6, 2.25, -sin(float(k10) * TAU / 6.0) * 0.6)
			sb._sphere(r, 0.16, Vector3(0.25, 1.9, 0), "#d9c84a")
		"village_house":
			sb._box(r, Vector3(7.0, 2.8, 5.0), Vector3(0, 1.4, 0), c if c != "" else "#f2e0b0")
			var rf1: MeshInstance3D = sb._box(r, Vector3(7.8, 0.15, 3.3), Vector3(0, 3.35, -1.35), "#b5533c")
			rf1.rotation.x = 0.55
			var rf2: MeshInstance3D = sb._box(r, Vector3(7.8, 0.15, 3.3), Vector3(0, 3.35, 1.35), "#b5533c")
			rf2.rotation.x = -0.55
			sb._box(r, Vector3(7.4, 0.12, 1.6), Vector3(0, 2.7, -3.2), "#a54a34")
			for sx10: float in [-3.4, -1.2, 1.2, 3.4]:
				sb._cyl(r, 0.08, 0.08, 2.7, Vector3(sx10, 1.35, -3.85), "#7a4e2c", 8)
			K2._door(sb, r, Vector3(0, 1.05, -2.52), 1.4, 2.1, "#7a4e2c", "#5a3a22")
			for sx11: float in [-2.4, 2.4]:
				K2._window(sb, r, Vector3(sx11, 1.5, -2.52), 1.0, 0.9, "#5a3a22")
			if spot_id != "":
				sb._add_spot(spot_id, "door", sb._local_to_world(r, Vector3(0, 0, -4.4)), K2._rot(r) + 180.0, 3)
		"village_well":
			sb._cyl(r, 0.6, 0.65, 0.7, Vector3(0, 0.35, 0), "#9b9a96", 16)
			sb._cyl(r, 0.5, 0.5, 0.02, Vector3(0, 0.6, 0), "#3f7fa8", 16)
			for sx12: float in [-0.6, 0.6]:
				sb._box(r, Vector3(0.08, 1.4, 0.08), Vector3(sx12, 1.0, 0), "#7a4e2c")
			sb._box(r, Vector3(1.4, 0.08, 0.08), Vector3(0, 1.7, 0), "#7a4e2c")
			sb._cyl(r, 0.12, 0.1, 0.2, Vector3(0, 1.3, 0), "#a8774b", 10)
			_stand(sb, r, spot_id, Vector3(0, 0, -1.1))
		_:
			return false
	return true
