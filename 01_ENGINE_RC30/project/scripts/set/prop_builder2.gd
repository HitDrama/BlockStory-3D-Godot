extends RefCounted
## V0.7: phuong tien, dong vat, mon an — dung bang khoi/tru/cau, phong cach BlockStory.
## Quy uoc: dau xe / dau con vat huong -Z, mat dat y = 0.
## Node dong: "Wheel*" (quay quanh X), "Leg*" (vung quanh X), "Tail", "Head", "Rotor" (quay quanh Y), "Propeller" (quay quanh Z).

const PB: GDScript = preload("res://scripts/set/prop_builder.gd")

const VEHICLES: Array[String] = ["car_sedan", "taxi", "police_car", "ambulance", "fire_truck", "city_bus", "school_bus", "truck",
	"pickup", "motorbike", "scooter", "bicycle", "airplane", "helicopter", "boat", "excavator", "bulldozer", "dump_truck",
	"cement_mixer", "tractor"]
const ANIMALS: Array[String] = ["dog", "cat", "pig", "chicken", "cow", "horse", "sheep", "rabbit", "buffalo", "goat", "duck", "bird"]
const FOODS: Array[String] = ["pho_bowl", "banh_mi", "pizza", "burger", "fries", "rice_bowl", "ice_cream", "donut", "boba_tea",
	"watermelon", "sushi_plate", "drumstick", "fried_egg", "bread_loaf", "soda_can", "spring_rolls"]


## V0.10 diem tuong tac cua xe (toa do cuc bo): seat = cho hong nguoi lai (y = mat ghe), hands = 2 diem tay
## (vo lang / ghi dong), exit = cho dung khi xuong xe, ride = "sit" (o to) | "straddle" (xe 2 banh).
const VEH_ANCHORS: Dictionary = {
	"car_sedan": {"seat": Vector3(-0.4, 0.45, 0.46), "hands": [Vector3(-0.54, 0.98, 0.1), Vector3(-0.26, 0.98, 0.1)], "exit": Vector3(-1.45, 0, 0.3), "ride": "sit"},
	"taxi": {"seat": Vector3(-0.4, 0.45, 0.46), "hands": [Vector3(-0.54, 0.98, 0.1), Vector3(-0.26, 0.98, 0.1)], "exit": Vector3(-1.45, 0, 0.3), "ride": "sit"},
	"police_car": {"seat": Vector3(-0.41, 0.45, 0.47), "hands": [Vector3(-0.55, 0.98, 0.1), Vector3(-0.27, 0.98, 0.1)], "exit": Vector3(-1.5, 0, 0.3), "ride": "sit"},
	"bicycle": {"seat": Vector3(0, 0.9, 0.25), "hands": [Vector3(-0.24, 0.96, -0.5), Vector3(0.24, 0.96, -0.5)], "exit": Vector3(-0.75, 0, 0.0), "ride": "straddle"},
	"motorbike": {"seat": Vector3(0, 0.89, 0.25), "hands": [Vector3(-0.3, 1.1, -0.62), Vector3(0.3, 1.1, -0.62)], "exit": Vector3(-0.8, 0, 0.0), "ride": "straddle"},
	"scooter": {"seat": Vector3(0, 0.89, 0.25), "hands": [Vector3(-0.3, 1.1, -0.62), Vector3(0.3, 1.1, -0.62)], "exit": Vector3(-0.8, 0, 0.0), "ride": "straddle"},
}


static func kind_of(model: String) -> String:
	if VEHICLES.has(model):
		return "vehicle"
	if ANIMALS.has(model):
		return "animal"
	if FOODS.has(model):
		return "food"
	return ""


static func _pivot(n: Node3D, name: String, pos: Vector3) -> Node3D:
	var p: Node3D = Node3D.new()
	p.name = name
	p.position = pos
	n.add_child(p)
	return p


static func _wheel(n: Node3D, idx: int, pos: Vector3, r: float, w: float, hub: String = "#c9d3dc") -> void:
	var p: Node3D = _pivot(n, "Wheel%d" % idx, pos)
	PB.cyl(p, r, r, w, Vector3.ZERO, "#222222", Vector3(0, 0, PI / 2.0))
	PB.cyl(p, r * 0.5, r * 0.5, w + 0.01, Vector3.ZERO, hub, Vector3(0, 0, PI / 2.0))
	PB.box(p, Vector3(w + 0.02, r * 0.3, r * 0.08), Vector3.ZERO, "#8d969e")


## V0.10: cabin = cot + kinh trong (thay khoi dac) de thay nguoi lai ben trong; co ghe va vo lang (VEH_ANCHORS).
static func _car_body(n: Node3D, len: float, wid: float, col: String, cab_col: String, roof: float = 1.95) -> void:
	PB.box(n, Vector3(wid, 0.55, len), Vector3(0, 0.6, 0), col)
	var cz: float = len * 0.05
	var cl: float = len * 0.5
	for px: float in [-wid * 0.45, wid * 0.45]:
		for pz: float in [cz - cl * 0.48, cz + cl * 0.48]:
			PB.box(n, Vector3(0.07, roof - 0.87, 0.07), Vector3(px, (roof + 0.87) * 0.5, pz), col)
	var glass: MeshInstance3D = PB.box(n, Vector3(wid * 0.93, roof - 0.9, cl * 0.98), Vector3(0, (roof + 0.86) * 0.5, cz), "#9fcbe6")
	var gm: StandardMaterial3D = PB._m("#9fcbe6")
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color = Color(0.62, 0.8, 0.9, 0.32)
	gm.roughness = 0.08
	glass.material_override = gm
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	PB.box(n, Vector3(wid * 0.96, 0.06, cl), Vector3(0, roof - 0.03, cz), cab_col)
	# ghe + vo lang (nguoi lai ngoi ben trai, xe huong -Z)
	for sx2: float in [-wid * 0.22, wid * 0.22]:
		PB.box(n, Vector3(0.48, 0.1, 0.45), Vector3(sx2, 0.4, cz + 0.25), "#3a3f46")
		PB.box(n, Vector3(0.48, 0.85, 0.1), Vector3(sx2, 0.85, cz + 0.5), "#3a3f46")
	PB.box(n, Vector3(wid * 0.9, 0.2, 0.35), Vector3(0, 0.95, cz - cl * 0.42), "#2b2f36")
	var sw: MeshInstance3D = PB.cyl(n, 0.17, 0.17, 0.03, Vector3(-wid * 0.22, 0.97, cz - 0.12), "#22262b")
	sw.rotation.x = PI / 2.0 - 0.45
	for sx: float in [-wid * 0.33, wid * 0.33]:
		PB.box(n, Vector3(0.28, 0.12, 0.04), Vector3(sx, 0.7, -len / 2.0 - 0.01), "#fff6c4").material_override = PB._m("#fff6c4", 1.2)
		PB.box(n, Vector3(0.28, 0.12, 0.04), Vector3(sx, 0.7, len / 2.0 + 0.01), "#d0322b")
	PB.box(n, Vector3(wid * 0.6, 0.15, 0.06), Vector3(0, 0.45, -len / 2.0 - 0.02), "#8d969e")
	var k: int = 0
	for wz: float in [-len * 0.32, len * 0.32]:
		for wx: float in [-wid / 2.0, wid / 2.0]:
			_wheel(n, k, Vector3(wx, 0.33, wz), 0.33, 0.24)
			k += 1


static func _quad(n: Node3D, body: Vector3, leg_h: float, head: Vector3, col: String, legcol: String) -> Dictionary:
	# than + 4 chan + dau + duoi; tra ve cac pivot de them chi tiet
	var by: float = leg_h + body.y / 2.0
	PB.box(n, body, Vector3(0, by, 0), col)
	var k: int = 0
	for sz: float in [-1.0, 1.0]:
		for sx: float in [-1.0, 1.0]:
			var nm: String = "Leg%s%s" % ["F" if sz < 0 else "B", "L" if sx < 0 else "R"]
			var p: Node3D = _pivot(n, nm, Vector3(sx * body.x * 0.32, leg_h, sz * body.z * 0.36))
			PB.box(p, Vector3(body.x * 0.24, leg_h, body.x * 0.24), Vector3(0, -leg_h / 2.0, 0), legcol)
			k += 1
	var hp: Node3D = _pivot(n, "Head", Vector3(0, by + body.y * 0.25, -body.z / 2.0))
	PB.box(hp, head, Vector3(0, head.y * 0.3, -head.z * 0.45), col)
	for sx2: float in [-1.0, 1.0]:
		PB.box(hp, Vector3(head.x * 0.14, head.x * 0.14, 0.02), Vector3(sx2 * head.x * 0.26, head.y * 0.45, -head.z * 0.96), "#1a1a1a")
		PB.box(hp, Vector3(head.x * 0.05, head.x * 0.05, 0.022), Vector3(sx2 * head.x * 0.26 - head.x * 0.03, head.y * 0.5, -head.z * 0.965), "#ffffff")
	var tp: Node3D = _pivot(n, "Tail", Vector3(0, by + body.y * 0.3, body.z / 2.0))
	return {"head": hp, "tail": tp, "by": by}


static func build(model: String, color: String = "") -> Node3D:
	var n: Node3D = Node3D.new()
	n.name = "Prop_" + model
	var c: String = color
	match model:
		# ============================================================ xe
		"car_sedan":
			_car_body(n, 4.2, 1.8, c if c != "" else "#d9534f", c if c != "" else "#d9534f")
		"taxi":
			_car_body(n, 4.2, 1.8, c if c != "" else "#f2c21c", "#f2c21c")
			PB.box(n, Vector3(0.6, 0.2, 0.3), Vector3(0, 2.03, 0.1), "#22262b")
			var tl: Label3D = Label3D.new()
			tl.text = "TAXI"
			tl.font_size = 40
			tl.pixel_size = 0.004
			tl.position = Vector3(0, 2.03, -0.06)
			tl.rotation.y = PI
			tl.modulate = Color("#f2c21c")
			n.add_child(tl)
		"police_car":
			_car_body(n, 4.4, 1.85, c if c != "" else "#ffffff", "#22262b")
			PB.box(n, Vector3(1.86, 0.3, 1.6), Vector3(0, 0.62, -0.2), "#1f3a8f")
			PB.box(n, Vector3(0.35, 0.15, 0.25), Vector3(-0.22, 2.03, 0.1), "#ff3030").material_override = PB._m("#ff3030", 2.0)
			PB.box(n, Vector3(0.35, 0.15, 0.25), Vector3(0.22, 2.03, 0.1), "#3070ff").material_override = PB._m("#3070ff", 2.0)
		"ambulance":
			PB.box(n, Vector3(2.1, 2.2, 3.6), Vector3(0, 1.4, 0.7), c if c != "" else "#ffffff")
			PB.box(n, Vector3(2.0, 1.4, 1.6), Vector3(0, 1.0, -1.7), c if c != "" else "#ffffff")
			PB.box(n, Vector3(1.9, 0.6, 0.05), Vector3(0, 1.4, -2.52), "#9fcbe6")
			PB.box(n, Vector3(2.12, 0.25, 5.2), Vector3(0, 0.8, 0), "#d0322b")
			for d: Vector3 in [Vector3(0.6, 0.15, 0.02), Vector3(0.15, 0.6, 0.02)]:
				PB.box(n, d, Vector3(1.07, 1.9, 0.7), "#d0322b").rotation.y = PI / 2.0
				PB.box(n, d, Vector3(-1.07, 1.9, 0.7), "#d0322b").rotation.y = PI / 2.0
			PB.box(n, Vector3(0.6, 0.15, 0.25), Vector3(0, 2.57, -0.8), "#ff3030").material_override = PB._m("#ff3030", 2.0)
			var k1: int = 0
			for wz: float in [-1.6, 1.6]:
				for wx: float in [-1.05, 1.05]:
					_wheel(n, k1, Vector3(wx, 0.38, wz), 0.38, 0.26)
					k1 += 1
		"fire_truck":
			PB.box(n, Vector3(2.4, 1.6, 6.5), Vector3(0, 1.3, 0.6), c if c != "" else "#d0322b")
			PB.box(n, Vector3(2.3, 1.9, 1.8), Vector3(0, 1.45, -3.2), c if c != "" else "#d0322b")
			PB.box(n, Vector3(2.2, 0.7, 0.05), Vector3(0, 1.9, -4.12), "#9fcbe6")
			PB.box(n, Vector3(0.5, 0.3, 5.5), Vector3(0, 2.3, 0.8), "#c9d3dc")
			for i: int in range(10):
				PB.box(n, Vector3(0.9, 0.05, 0.05), Vector3(0, 2.47, -1.6 + i * 0.55), "#e9eef2")
			PB.box(n, Vector3(1.6, 0.15, 0.25), Vector3(0, 2.47, -3.2), "#ff3030").material_override = PB._m("#ff3030", 2.0)
			var k2: int = 0
			for wz2: float in [-3.0, 1.0, 2.6]:
				for wx2: float in [-1.15, 1.15]:
					_wheel(n, k2, Vector3(wx2, 0.45, wz2), 0.45, 0.3)
					k2 += 1
		"city_bus", "school_bus":
			var bc: String = c if c != "" else ("#f2b51c" if model == "school_bus" else "#2e86c1")
			PB.box(n, Vector3(2.5, 2.6, 10.0), Vector3(0, 1.7, 0), bc)
			PB.box(n, Vector3(2.52, 0.9, 8.6), Vector3(0, 2.2, 0.5), "#9fcbe6")
			for i2: int in range(8):
				PB.box(n, Vector3(2.54, 0.9, 0.1), Vector3(0, 2.2, -3.4 + i2 * 1.1), bc)
			PB.box(n, Vector3(2.3, 1.2, 0.05), Vector3(0, 2.0, -5.01), "#9fcbe6")
			PB.box(n, Vector3(2.54, 0.15, 10.0), Vector3(0, 1.4, 0), "#ffffff" if model == "city_bus" else "#22262b")
			PB.box(n, Vector3(1.0, 2.0, 0.05), Vector3(1.26, 1.4, -3.8), "#22262b").rotation.y = PI / 2.0
			var bl: Label3D = Label3D.new()
			bl.text = "SCHOOL BUS" if model == "school_bus" else "BUS 12"
			bl.font_size = 48
			bl.pixel_size = 0.005
			bl.position = Vector3(0, 2.85, -5.03)
			bl.rotation.y = PI
			n.add_child(bl)
			var k3: int = 0
			for wz3: float in [-3.4, 3.4]:
				for wx3: float in [-1.2, 1.2]:
					_wheel(n, k3, Vector3(wx3, 0.5, wz3), 0.5, 0.32)
					k3 += 1
		"truck":
			PB.box(n, Vector3(2.3, 2.0, 1.8), Vector3(0, 1.5, -2.6), c if c != "" else "#2f7d4a")
			PB.box(n, Vector3(2.2, 0.7, 0.05), Vector3(0, 1.9, -3.52), "#9fcbe6")
			PB.box(n, Vector3(2.4, 2.6, 4.8), Vector3(0, 1.9, 0.8), "#e9eef2")
			PB.box(n, Vector3(2.42, 0.5, 2.0), Vector3(0, 2.2, 0.8), c if c != "" else "#2f7d4a")
			var k4: int = 0
			for wz4: float in [-2.4, 1.0, 2.4]:
				for wx4: float in [-1.1, 1.1]:
					_wheel(n, k4, Vector3(wx4, 0.45, wz4), 0.45, 0.3)
					k4 += 1
		"pickup":
			PB.box(n, Vector3(1.9, 0.6, 4.8), Vector3(0, 0.75, 0), c if c != "" else "#3f6fa8")
			PB.box(n, Vector3(1.85, 0.7, 1.8), Vector3(0, 1.4, -0.6), c if c != "" else "#3f6fa8")
			PB.box(n, Vector3(1.87, 0.45, 1.7), Vector3(0, 1.45, -0.6), "#9fcbe6")
			PB.box(n, Vector3(1.9, 0.4, 0.08), Vector3(0, 1.25, 2.36), c if c != "" else "#3f6fa8")
			var k5: int = 0
			for wz5: float in [-1.5, 1.5]:
				for wx5: float in [-0.95, 0.95]:
					_wheel(n, k5, Vector3(wx5, 0.4, wz5), 0.4, 0.28)
					k5 += 1
		"motorbike", "scooter":
			var mc: String = c if c != "" else ("#d0322b" if model == "motorbike" else "#7fc8b0")
			_wheel(n, 0, Vector3(0, 0.3, -0.62), 0.3, 0.1)
			_wheel(n, 1, Vector3(0, 0.3, 0.62), 0.3, 0.12)
			PB.box(n, Vector3(0.3, 0.35, 0.9), Vector3(0, 0.6, 0.05), mc)
			PB.box(n, Vector3(0.32, 0.1, 0.7), Vector3(0, 0.84, 0.25), "#22262b")
			PB.box(n, Vector3(0.06, 0.6, 0.06), Vector3(0, 0.8, -0.55), "#8d969e").rotation.x = -0.35
			PB.box(n, Vector3(0.7, 0.05, 0.05), Vector3(0, 1.1, -0.65), "#22262b")
			PB.box(n, Vector3(0.18, 0.12, 0.05), Vector3(0, 0.95, -0.75), "#fff6c4").material_override = PB._m("#fff6c4", 1.2)
			if model == "scooter":
				PB.box(n, Vector3(0.36, 0.06, 0.5), Vector3(0, 0.35, -0.15), mc)
		"bicycle":
			var bcol: String = c if c != "" else "#2e86c1"
			for wzb: float in [-0.5, 0.5]:
				var wp: Node3D = _pivot(n, "Wheel%d" % (0 if wzb < 0 else 1), Vector3(0, 0.34, wzb))
				var t: TorusMesh = TorusMesh.new()
				t.inner_radius = 0.3
				t.outer_radius = 0.34
				PB._add(wp, t, Vector3.ZERO, "#222222", Vector3(0, 0, PI / 2.0))
				PB.box(wp, Vector3(0.02, 0.6, 0.02), Vector3.ZERO, "#c9d3dc")
			PB.box(n, Vector3(0.05, 0.05, 0.75), Vector3(0, 0.65, 0), bcol).rotation.x = 0.1
			PB.box(n, Vector3(0.05, 0.55, 0.05), Vector3(0, 0.55, 0.2), bcol).rotation.x = -0.3
			PB.box(n, Vector3(0.05, 0.5, 0.05), Vector3(0, 0.6, -0.45), bcol).rotation.x = 0.3
			PB.box(n, Vector3(0.2, 0.06, 0.25), Vector3(0, 0.88, 0.25), "#22262b")
			PB.box(n, Vector3(0.55, 0.04, 0.04), Vector3(0, 0.95, -0.52), "#22262b")
		"airplane":
			var ac: String = c if c != "" else "#ffffff"
			PB.cyl(n, 1.1, 1.1, 16.0, Vector3(0, 2.8, 0), ac, Vector3(PI / 2.0, 0, 0))
			PB.ball(n, 1.1, Vector3(0, 2.8, -8.0), ac).scale = Vector3(1.0, 1.0, 1.6)
			PB.cyl(n, 1.1, 0.25, 3.0, Vector3(0, 3.2, 9.4), ac, Vector3(PI / 2.0, 0, 0))
			PB.box(n, Vector3(15.0, 0.25, 2.6), Vector3(0, 2.4, 0.5), ac)
			PB.box(n, Vector3(5.0, 0.2, 1.4), Vector3(0, 3.4, 9.8), ac)
			PB.box(n, Vector3(0.25, 2.6, 2.0), Vector3(0, 4.6, 10.0), c if c != "" else "#2e6db4")
			PB.box(n, Vector3(2.24, 0.25, 15.0), Vector3(0, 2.4, 0), "#2e6db4")
			for sx3: float in [-4.0, 4.0]:
				PB.cyl(n, 0.55, 0.55, 2.0, Vector3(sx3, 1.9, -0.3), "#c9d3dc", Vector3(PI / 2.0, 0, 0))
			for i3: int in range(12):
				PB.box(n, Vector3(2.24, 0.3, 0.3), Vector3(0, 3.25, -6.0 + i3 * 1.1), "#22262b")
			PB.box(n, Vector3(1.6, 0.6, 0.6), Vector3(0, 3.2, -8.9), "#22262b")
			var k6: int = 0
			for wp2: Vector3 in [Vector3(0, 0.4, -6.5), Vector3(-1.8, 0.4, 1.0), Vector3(1.8, 0.4, 1.0)]:
				PB.box(n, Vector3(0.12, 1.4, 0.12), wp2 + Vector3(0, 0.9, 0), "#8d969e")
				_wheel(n, k6, wp2, 0.4, 0.3)
				k6 += 1
		"helicopter":
			var hc: String = c if c != "" else "#d0322b"
			PB.ball(n, 1.2, Vector3(0, 1.6, 0), hc).scale = Vector3(1.0, 0.9, 1.4)
			PB.ball(n, 0.9, Vector3(0, 1.75, -0.7), "#9fcbe6").scale = Vector3(1.0, 0.8, 0.9)
			PB.box(n, Vector3(0.35, 0.35, 4.0), Vector3(0, 1.8, 3.0), hc)
			PB.box(n, Vector3(0.1, 1.0, 0.6), Vector3(0, 2.2, 4.9), hc)
			for sx4: float in [-0.8, 0.8]:
				PB.box(n, Vector3(0.1, 0.1, 2.8), Vector3(sx4, 0.15, 0), "#22262b")
				PB.box(n, Vector3(0.08, 0.6, 0.08), Vector3(sx4, 0.45, -0.6), "#22262b")
				PB.box(n, Vector3(0.08, 0.6, 0.08), Vector3(sx4, 0.45, 0.6), "#22262b")
			var rot: Node3D = _pivot(n, "Rotor", Vector3(0, 2.85, 0))
			PB.cyl(rot, 0.12, 0.12, 0.3, Vector3.ZERO, "#22262b")
			PB.box(rot, Vector3(8.0, 0.05, 0.3), Vector3(0, 0.12, 0), "#22262b")
			PB.box(rot, Vector3(0.3, 0.05, 8.0), Vector3(0, 0.12, 0), "#22262b")
		"boat":
			PB.box(n, Vector3(2.2, 0.9, 5.0), Vector3(0, 0.45, 0.3), c if c != "" else "#ffffff")
			PB.box(n, Vector3(2.0, 0.05, 4.6), Vector3(0, 0.88, 0.3), "#a8774b")
			var bow: MeshInstance3D = PB.cyl(n, 1.1, 0.01, 1.6, Vector3(0, 0.45, -2.9), c if c != "" else "#ffffff", Vector3(PI / 2.0, 0, 0))
			bow.scale = Vector3(1.0, 1.0, 0.82)
			PB.box(n, Vector3(1.4, 1.0, 1.4), Vector3(0, 1.4, 0.8), "#2e6db4")
			PB.box(n, Vector3(1.42, 0.4, 1.0), Vector3(0, 1.55, 0.6), "#9fcbe6")
			PB.box(n, Vector3(2.22, 0.15, 5.0), Vector3(0, 0.6, 0.3), "#d0322b")
		"excavator", "bulldozer", "dump_truck", "cement_mixer", "tractor":
			_machine(n, model, c)
		# ============================================================ dong vat
		"dog":
			var d1: Dictionary = _quad(n, Vector3(0.32, 0.3, 0.7), 0.3, Vector3(0.3, 0.3, 0.35), c if c != "" else "#c98a4b", c if c != "" else "#c98a4b")
			for sx5: float in [-1.0, 1.0]:
				PB.box(d1["head"], Vector3(0.08, 0.2, 0.12), Vector3(sx5 * 0.16, 0.1, -0.1), "#7a4a2a")
			PB.box(d1["head"], Vector3(0.14, 0.1, 0.12), Vector3(0, 0.0, -0.36), "#e9c9a0")
			PB.box(d1["head"], Vector3(0.06, 0.05, 0.03), Vector3(0, 0.06, -0.43), "#1a1a1a")
			PB.box(d1["tail"], Vector3(0.06, 0.06, 0.3), Vector3(0, 0.08, 0.12), c if c != "" else "#c98a4b").rotation.x = 0.7
			PB.box(n, Vector3(0.34, 0.06, 0.08), Vector3(0, 0.62, -0.3), "#d0322b")
		"cat":
			var d2: Dictionary = _quad(n, Vector3(0.24, 0.24, 0.5), 0.22, Vector3(0.26, 0.24, 0.24), c if c != "" else "#8d969e", c if c != "" else "#8d969e")
			for sx6: float in [-1.0, 1.0]:
				var ear: MeshInstance3D = PB.box(d2["head"], Vector3(0.07, 0.1, 0.03), Vector3(sx6 * 0.08, 0.24, -0.1), c if c != "" else "#8d969e")
				ear.rotation.z = sx6 * 0.3
				PB.box(d2["head"], Vector3(0.12, 0.008, 0.008), Vector3(sx6 * 0.1, 0.03, -0.24), "#ffffff")
			PB.box(d2["head"], Vector3(0.05, 0.04, 0.02), Vector3(0, 0.05, -0.23), "#f5b8c8")
			PB.box(d2["tail"], Vector3(0.05, 0.05, 0.45), Vector3(0, 0.15, 0.15), c if c != "" else "#8d969e").rotation.x = 0.9
		"pig":
			var d3: Dictionary = _quad(n, Vector3(0.5, 0.42, 0.85), 0.2, Vector3(0.4, 0.36, 0.3), c if c != "" else "#f5b0b8", c if c != "" else "#f5b0b8")
			PB.cyl(d3["head"], 0.1, 0.1, 0.1, Vector3(0, 0.07, -0.33), "#e8909c", Vector3(PI / 2.0, 0, 0))
			for sx7: float in [-1.0, 1.0]:
				PB.box(d3["head"], Vector3(0.03, 0.03, 0.02), Vector3(sx7 * 0.035, 0.07, -0.385), "#8a4a52")
				PB.box(d3["head"], Vector3(0.1, 0.1, 0.03), Vector3(sx7 * 0.14, 0.26, -0.05), "#e8909c").rotation.x = 0.4
			PB.box(d3["tail"], Vector3(0.04, 0.12, 0.04), Vector3(0, 0.03, 0.03), "#e8909c").rotation.z = 0.5
		"chicken":
			var cc: String = c if c != "" else "#ffffff"
			PB.box(n, Vector3(0.26, 0.26, 0.34), Vector3(0, 0.35, 0), cc)
			for sx8: float in [-1.0, 1.0]:
				var lp: Node3D = _pivot(n, "Leg%s" % ("L" if sx8 < 0 else "R"), Vector3(sx8 * 0.06, 0.22, 0))
				PB.box(lp, Vector3(0.03, 0.22, 0.03), Vector3(0, -0.11, 0), "#f0a030")
			var ch: Node3D = _pivot(n, "Head", Vector3(0, 0.5, -0.15))
			PB.box(ch, Vector3(0.16, 0.18, 0.16), Vector3(0, 0.06, -0.03), cc)
			PB.box(ch, Vector3(0.05, 0.04, 0.07), Vector3(0, 0.05, -0.14), "#f0a030")
			PB.box(ch, Vector3(0.04, 0.08, 0.1), Vector3(0, 0.18, -0.03), "#d0322b")
			PB.box(ch, Vector3(0.03, 0.05, 0.03), Vector3(0, 0.0, -0.12), "#d0322b")
			for sx9: float in [-1.0, 1.0]:
				PB.box(ch, Vector3(0.02, 0.03, 0.02), Vector3(sx9 * 0.08, 0.09, -0.08), "#1a1a1a")
			for sxw: float in [-1.0, 1.0]:
				var cw: Node3D = _pivot(n, "Wing%s" % ("L" if sxw < 0 else "R"), Vector3(sxw * 0.13, 0.42, 0))
				PB.box(cw, Vector3(0.12, 0.03, 0.24), Vector3(sxw * 0.05, 0, 0.02), cc)
			var tp2: Node3D = _pivot(n, "Tail", Vector3(0, 0.45, 0.17))
			PB.box(tp2, Vector3(0.18, 0.18, 0.06), Vector3(0, 0.06, 0.02), cc).rotation.x = -0.4
		"cow", "buffalo":
			var cow: bool = model == "cow"
			var col: String = c if c != "" else ("#ffffff" if cow else "#4a4f55")
			var d4: Dictionary = _quad(n, Vector3(0.7, 0.65, 1.5), 0.6, Vector3(0.45, 0.45, 0.5), col, col)
			if cow:
				PB.box(n, Vector3(0.71, 0.3, 0.4), Vector3(0, 1.0, 0.1), "#22262b")
				PB.box(n, Vector3(0.4, 0.25, 0.3), Vector3(0.15, 1.15, -0.4), "#22262b")
				PB.box(d4["head"], Vector3(0.3, 0.16, 0.06), Vector3(0, 0.02, -0.46), "#f5b8c8")
			for sx10: float in [-1.0, 1.0]:
				var horn: MeshInstance3D = PB.box(d4["head"], Vector3(0.06, 0.06, 0.22 if not cow else 0.1), Vector3(sx10 * 0.25, 0.32, -0.1), "#e9e2d0")
				horn.rotation.y = sx10 * (0.9 if not cow else 0.3)
				PB.box(d4["head"], Vector3(0.14, 0.08, 0.04), Vector3(sx10 * 0.29, 0.2, -0.12), col)
			PB.box(d4["tail"], Vector3(0.05, 0.6, 0.05), Vector3(0, -0.3, 0.03), col)
		"horse":
			var hcol: String = c if c != "" else "#8a5a34"
			var d5: Dictionary = _quad(n, Vector3(0.5, 0.6, 1.4), 0.85, Vector3(0.3, 0.6, 0.6), hcol, hcol)
			(d5["head"] as Node3D).rotation.x = -0.5
			PB.box(d5["head"], Vector3(0.1, 0.5, 0.5), Vector3(0, 0.3, 0.1), "#3a2a1a")
			PB.box(d5["tail"], Vector3(0.12, 0.6, 0.12), Vector3(0, -0.25, 0.08), "#3a2a1a").rotation.x = 0.3
		"sheep", "goat":
			var sheep: bool = model == "sheep"
			var scol: String = c if c != "" else ("#f4f1e8" if sheep else "#c9b8a0")
			var d6: Dictionary = _quad(n, Vector3(0.45, 0.4, 0.75), 0.35, Vector3(0.24, 0.26, 0.3), scol, "#2b2f36" if sheep else scol)
			if sheep:
				for i4: int in range(5):
					PB.ball(n, 0.2, Vector3(-0.12 + (i4 % 3) * 0.12, 0.8, -0.25 + i4 * 0.12), "#ffffff")
				PB.box(d6["head"], Vector3(0.2, 0.2, 0.22), Vector3(0, 0.05, -0.2), "#2b2f36")
			else:
				for sx11: float in [-1.0, 1.0]:
					PB.box(d6["head"], Vector3(0.04, 0.2, 0.04), Vector3(sx11 * 0.07, 0.3, 0.0), "#6b5a4a").rotation.x = 0.4
				PB.box(d6["head"], Vector3(0.05, 0.12, 0.05), Vector3(0, -0.12, -0.25), "#6b5a4a")
			PB.box(d6["tail"], Vector3(0.08, 0.08, 0.1), Vector3(0, 0.0, 0.05), scol)
		"rabbit":
			var rc: String = c if c != "" else "#f4f1e8"
			var d7: Dictionary = _quad(n, Vector3(0.2, 0.2, 0.32), 0.08, Vector3(0.18, 0.18, 0.18), rc, rc)
			for sx12: float in [-1.0, 1.0]:
				PB.box(d7["head"], Vector3(0.05, 0.22, 0.03), Vector3(sx12 * 0.05, 0.28, 0.0), rc).rotation.z = sx12 * 0.15
			PB.ball(d7["tail"], 0.05, Vector3(0, 0.0, 0.03), "#ffffff")
		"duck":
			PB.ball(n, 0.2, Vector3(0, 0.22, 0), c if c != "" else "#f4f1e8").scale = Vector3(1.0, 0.75, 1.4)
			var dh: Node3D = _pivot(n, "Head", Vector3(0, 0.38, -0.2))
			PB.ball(dh, 0.12, Vector3(0, 0.05, 0), "#2f8f4f" if c == "" else c)
			PB.box(dh, Vector3(0.08, 0.03, 0.12), Vector3(0, 0.03, -0.14), "#f0a030")
			for sx13: float in [-1.0, 1.0]:
				var dl: Node3D = _pivot(n, "Leg%s" % ("L" if sx13 < 0 else "R"), Vector3(sx13 * 0.07, 0.1, 0))
				PB.box(dl, Vector3(0.05, 0.1, 0.08), Vector3(0, -0.05, -0.02), "#f0a030")
				var dw: Node3D = _pivot(n, "Wing%s" % ("L" if sx13 < 0 else "R"), Vector3(sx13 * 0.16, 0.27, 0.02))
				PB.box(dw, Vector3(0.2, 0.03, 0.24), Vector3(sx13 * 0.09, 0, 0.02), c if c != "" else "#e6e2d8")
		"bird":
			# V0.15: chim co canh (bay, vo canh) - dung chung khuon voi chim se / bo cau
			load("res://scripts/set/prop_builder4.gd")._bird(n, 0.07, c if c != "" else "#3f8fd0", "#2f6fa8", "#f0a030")
		# ============================================================ mon an
		"pho_bowl", "rice_bowl", "noodles":
			PB.cyl(n, 0.11, 0.06, 0.08, Vector3(0, 0.04, 0), c if c != "" else "#ffffff")
			PB.cyl(n, 0.1, 0.1, 0.01, Vector3(0, 0.075, 0), "#e8c48a" if model == "pho_bowl" else "#ffffff")
			if model == "pho_bowl":
				for i5: int in range(3):
					PB.box(n, Vector3(0.06, 0.012, 0.04), Vector3(-0.04 + i5 * 0.04, 0.083, 0.02), "#b5653c")
				PB.box(n, Vector3(0.05, 0.012, 0.05), Vector3(0.03, 0.084, -0.04), "#6cbf5a")
				PB.cyl(n, 0.004, 0.004, 0.26, Vector3(0.06, 0.12, 0.0), "#c99a64", Vector3(0.4, 0, 1.2))
			else:
				PB.ball(n, 0.08, Vector3(0, 0.08, 0), "#ffffff").scale = Vector3(1.0, 0.4, 1.0)
				PB.box(n, Vector3(0.06, 0.02, 0.06), Vector3(0.02, 0.11, 0.01), "#e2733a")
		"banh_mi":
			PB.cyl(n, 0.04, 0.04, 0.26, Vector3(0, 0.04, 0), "#e0a050", Vector3(PI / 2.0, 0, 0)).scale = Vector3(1.2, 1.0, 0.8)
			PB.box(n, Vector3(0.04, 0.02, 0.22), Vector3(0, 0.07, 0), "#6cbf5a")
			PB.box(n, Vector3(0.05, 0.015, 0.2), Vector3(0, 0.06, 0), "#c9452e")
		"pizza":
			PB.cyl(n, 0.2, 0.2, 0.02, Vector3(0, 0.01, 0), "#e0a050")
			PB.cyl(n, 0.18, 0.18, 0.012, Vector3(0, 0.022, 0), "#d0322b")
			PB.cyl(n, 0.17, 0.17, 0.008, Vector3(0, 0.03, 0), "#f2d27a")
			for i6: int in range(6):
				var a: float = float(i6) * TAU / 6.0
				PB.cyl(n, 0.025, 0.025, 0.01, Vector3(cos(a) * 0.1, 0.036, sin(a) * 0.1), "#a0322b")
		"burger":
			PB.cyl(n, 0.08, 0.07, 0.03, Vector3(0, 0.015, 0), "#e0a050")
			PB.cyl(n, 0.08, 0.08, 0.025, Vector3(0, 0.045, 0), "#6b3f22")
			PB.cyl(n, 0.085, 0.085, 0.008, Vector3(0, 0.062, 0), "#f2c21c")
			PB.cyl(n, 0.085, 0.085, 0.008, Vector3(0, 0.07, 0), "#6cbf5a")
			PB.ball(n, 0.08, Vector3(0, 0.08, 0), "#e0a050").scale = Vector3(1.0, 0.55, 1.0)
		"fries":
			PB.box(n, Vector3(0.09, 0.1, 0.06), Vector3(0, 0.05, 0), c if c != "" else "#d0322b")
			for i7: int in range(7):
				PB.box(n, Vector3(0.012, 0.09, 0.012), Vector3(-0.03 + (i7 % 4) * 0.02, 0.12, -0.015 + (i7 / 4) * 0.03), "#f2d27a").rotation.z = (i7 - 3) * 0.06
		"ice_cream":
			PB.cyl(n, 0.035, 0.005, 0.12, Vector3(0, 0.06, 0), "#d9a865")
			PB.ball(n, 0.045, Vector3(0, 0.135, 0), c if c != "" else "#f5b8c8")
			PB.ball(n, 0.04, Vector3(0, 0.19, 0), "#fff1d0")
		"donut":
			var dt: TorusMesh = TorusMesh.new()
			dt.inner_radius = 0.025
			dt.outer_radius = 0.07
			PB._add(n, dt, Vector3(0, 0.025, 0), "#e0a050")
			var dt2: TorusMesh = TorusMesh.new()
			dt2.inner_radius = 0.03
			dt2.outer_radius = 0.068
			PB._add(n, dt2, Vector3(0, 0.035, 0), c if c != "" else "#f5b8c8").scale = Vector3(1.0, 0.6, 1.0)
		"boba_tea":
			PB.cyl(n, 0.045, 0.038, 0.15, Vector3(0, 0.075, 0), "#d9b38a").material_override = PB._m("#d9b38a")
			PB.cyl(n, 0.035, 0.03, 0.03, Vector3(0, 0.02, 0), "#3a2a1a")
			PB.cyl(n, 0.047, 0.047, 0.01, Vector3(0, 0.152, 0), "#ffffff")
			PB.cyl(n, 0.007, 0.007, 0.08, Vector3(0.01, 0.19, 0), c if c != "" else "#d0322b")
		"watermelon":
			PB.ball(n, 0.15, Vector3(0, 0.13, 0), "#3f8f3f").scale = Vector3(1.0, 0.85, 1.3)
			for i8: int in range(4):
				PB.box(n, Vector3(0.01, 0.2, 0.35), Vector3(-0.1 + i8 * 0.065, 0.13, 0), "#2f6f2f")
		"sushi_plate":
			PB.box(n, Vector3(0.3, 0.015, 0.14), Vector3(0, 0.008, 0), "#22262b")
			for i9: int in range(4):
				PB.cyl(n, 0.025, 0.025, 0.035, Vector3(-0.1 + i9 * 0.066, 0.033, 0), "#1f2a24")
				PB.cyl(n, 0.018, 0.018, 0.036, Vector3(-0.1 + i9 * 0.066, 0.034, 0), "#ffffff")
				PB.cyl(n, 0.01, 0.01, 0.037, Vector3(-0.1 + i9 * 0.066, 0.035, 0), ["#f07a5a", "#6cbf5a", "#f2c21c", "#f07a5a"][i9])
		"drumstick":
			PB.ball(n, 0.05, Vector3(0, 0.04, -0.03), "#b5653c").scale = Vector3(1.0, 0.8, 1.5)
			PB.cyl(n, 0.012, 0.012, 0.08, Vector3(0, 0.03, 0.07), "#f4f1e8", Vector3(PI / 2.0, 0, 0))
		"fried_egg":
			PB.cyl(n, 0.08, 0.08, 0.008, Vector3(0, 0.004, 0), "#ffffff")
			PB.ball(n, 0.03, Vector3(0.01, 0.01, 0), "#f2b51c").scale = Vector3(1.0, 0.5, 1.0)
		"bread_loaf":
			PB.box(n, Vector3(0.12, 0.08, 0.24), Vector3(0, 0.04, 0), "#c98a4b")
			PB.cyl(n, 0.06, 0.06, 0.24, Vector3(0, 0.08, 0), "#d9a060", Vector3(PI / 2.0, 0, 0))
		"soda_can":
			PB.cyl(n, 0.033, 0.033, 0.12, Vector3(0, 0.06, 0), c if c != "" else "#d0322b")
			PB.cyl(n, 0.03, 0.03, 0.005, Vector3(0, 0.122, 0), "#c9d3dc")
		"spring_rolls":
			PB.cyl(n, 0.13, 0.13, 0.01, Vector3(0, 0.005, 0), "#ffffff")
			for i10: int in range(4):
				PB.cyl(n, 0.022, 0.022, 0.12, Vector3(-0.06 + i10 * 0.04, 0.03, 0), "#e0a050", Vector3(PI / 2.0, 0, 0))
		_:
			n.free()
			return load("res://scripts/set/prop_builder3.gd").build(model, color)
	return n


static func _machine(n: Node3D, model: String, c: String) -> void:
	var yc: String = c if c != "" else ("#f2b51c" if model != "tractor" else "#2f8f4f")
	match model:
		"excavator", "bulldozer":
			for sx: float in [-1.0, 1.0]:
				PB.box(n, Vector3(0.6, 0.7, 3.6), Vector3(sx * 1.1, 0.35, 0), "#2b2f36")
				for i: int in range(3):
					_wheel(n, i + (0 if sx < 0 else 3), Vector3(sx * 1.1, 0.35, -1.2 + i * 1.2), 0.3, 0.62, "#5d6670")
			PB.box(n, Vector3(2.4, 0.5, 2.8), Vector3(0, 0.95, 0.2), yc)
			PB.box(n, Vector3(1.2, 1.4, 1.2), Vector3(-0.5, 1.9, -0.2), yc)
			PB.box(n, Vector3(1.22, 0.9, 1.0), Vector3(-0.5, 2.0, -0.25), "#9fcbe6")
			PB.box(n, Vector3(1.0, 1.0, 1.4), Vector3(0.6, 1.7, 0.6), yc)
			if model == "excavator":
				var arm: MeshInstance3D = PB.box(n, Vector3(0.4, 0.4, 3.2), Vector3(0.4, 2.6, -1.6), yc)
				arm.rotation.x = 0.55
				var arm2: MeshInstance3D = PB.box(n, Vector3(0.35, 2.2, 0.35), Vector3(0.4, 2.2, -3.2), yc)
				arm2.rotation.x = -0.25
				PB.box(n, Vector3(1.0, 0.7, 0.8), Vector3(0.4, 0.8, -3.6), "#5d6670")
			else:
				PB.box(n, Vector3(3.2, 1.1, 0.25), Vector3(0, 0.6, -2.3), "#5d6670")
				for sx2: float in [-0.9, 0.9]:
					PB.box(n, Vector3(0.2, 0.2, 1.2), Vector3(sx2, 0.8, -1.6), yc)
		"dump_truck", "cement_mixer":
			PB.box(n, Vector3(2.4, 1.9, 1.8), Vector3(0, 1.6, -2.4), yc)
			PB.box(n, Vector3(2.3, 0.7, 0.05), Vector3(0, 2.0, -3.32), "#9fcbe6")
			PB.box(n, Vector3(2.4, 0.4, 5.0), Vector3(0, 0.9, 0.5), "#2b2f36")
			if model == "dump_truck":
				var bed: MeshInstance3D = PB.box(n, Vector3(2.5, 1.4, 3.6), Vector3(0, 1.9, 1.0), "#d97a2b")
				bed.rotation.x = -0.12
				PB.box(n, Vector3(2.3, 0.4, 3.2), Vector3(0, 2.5, 1.1), "#a7825a")
			else:
				var drum: MeshInstance3D = PB.cyl(n, 0.9, 1.2, 3.2, Vector3(0, 2.2, 1.1), "#e9eef2", Vector3(PI / 2.0 - 0.25, 0, 0))
				drum.name = "Drum"
				for i2: int in range(3):
					PB.box(n, Vector3(2.0, 0.08, 0.2), Vector3(0, 2.2 + 0.2 * i2, 0.4 + i2 * 0.6), "#d0322b").rotation.x = 0.8
			var k: int = 0
			for wz: float in [-2.2, 0.6, 2.2]:
				for wx: float in [-1.15, 1.15]:
					_wheel(n, k, Vector3(wx, 0.5, wz), 0.5, 0.35)
					k += 1
		"tractor":
			PB.box(n, Vector3(1.2, 1.0, 2.0), Vector3(0, 1.1, -0.4), yc)
			PB.box(n, Vector3(1.3, 1.3, 1.2), Vector3(0, 2.0, 0.6), yc)
			PB.box(n, Vector3(1.32, 0.9, 1.0), Vector3(0, 2.1, 0.6), "#9fcbe6")
			PB.cyl(n, 0.07, 0.07, 0.9, Vector3(0.35, 2.0, -1.0), "#2b2f36")
			_wheel(n, 0, Vector3(-0.9, 0.85, 0.6), 0.85, 0.5, "#f2b51c")
			_wheel(n, 1, Vector3(0.9, 0.85, 0.6), 0.85, 0.5, "#f2b51c")
			_wheel(n, 2, Vector3(-0.7, 0.45, -1.1), 0.45, 0.3, "#f2b51c")
			_wheel(n, 3, Vector3(0.7, 0.45, -1.1), 0.45, 0.3, "#f2b51c")
