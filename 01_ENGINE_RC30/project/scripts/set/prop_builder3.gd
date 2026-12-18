extends RefCounted
## V0.10: hang hoa sieu thi co hinh dang rieng (chai, hop, lon, goi, trai cay, khay thit/ca), xe day + gio hang.
## Quy uoc nhu prop_builder: goc o day vat, y = 0 la mat duoi.
## Node "Load" trong xe day / gio = cho dat hang (container_slot); "Handle" = tay nam (diem cam).

const PB: GDScript = preload("res://scripts/set/prop_builder.gd")

const GROCERY: Array[String] = ["water_bottle", "milk_carton", "juice_bottle", "chips_bag", "cereal_box", "canned_food", "instant_noodles",
	"chocolate_bar", "cookie_box", "banana", "orange", "tomato", "carrot", "cabbage", "egg_tray", "meat_tray", "fish_tray", "cooking_oil",
	"detergent", "shampoo"]
const CARRY: Array[String] = ["shopping_cart", "shopping_basket", "grocery_bag", "cash"]
const FOODS3: Array[String] = ["banh_chung"]

## Diem tuong tac (toa do cuc bo cua do vat). handle: cho tay nam; load: day thung chua (container_slot).
const ANCHORS: Dictionary = {
	"shopping_cart": {"handle": Vector3(0, 1.0, 0.5), "handle_w": 0.42, "load": Vector3(0, 0.6, -0.05), "load_size": Vector3(0.48, 0.0, 0.7), "push_dist": 0.95},
	"shopping_basket": {"handle": Vector3(0, 0.32, 0), "load": Vector3(0, 0.06, 0), "load_size": Vector3(0.34, 0.0, 0.22)},
	"grocery_bag": {"handle": Vector3(0, 0.42, 0), "load": Vector3(0, 0.05, 0), "load_size": Vector3(0.22, 0.0, 0.12)},
}


static func kind_of(model: String) -> String:
	if GROCERY.has(model):
		return "grocery"
	if CARRY.has(model):
		return "carry"
	return ""


static func _glass(c: String, a: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = PB._m(c)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(Color(c), a)
	m.roughness = 0.12
	return m


static func _label(n: Node3D, text: String, pos: Vector3, px: float, col: String, rot_y: float = PI) -> void:
	var l: Label3D = Label3D.new()
	l.text = text
	l.font_size = 32
	l.pixel_size = px
	l.position = pos
	l.rotation.y = rot_y
	l.modulate = Color(col)
	l.outline_size = 0
	n.add_child(l)


# RC05: reusable authored packaging. Small textures loaded by the resource cache.
static func _pack_mat(model: String) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_texture = load("res://art/packaging/" + model + ".png") as Texture2D
	m.roughness = 0.68
	return m


static func _pack_face(n: Node3D, model: String, pos: Vector3, dims: Vector2) -> void:
	var q: QuadMesh = QuadMesh.new()
	q.size = dims
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = _pack_mat(model)
	mi.position = pos
	mi.rotation.y = PI
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)


static func build(model: String, color: String = "") -> Node3D:
	var n: Node3D = Node3D.new()
	n.name = "Prop_" + model
	var c: String = color
	match model:
		"water_bottle":
			PB.cyl(n, 0.035, 0.035, 0.2, Vector3(0, 0.1, 0), "#cfe9f7").material_override = _glass("#bfe3f5", 0.55)
			PB.cyl(n, 0.036, 0.036, 0.06, Vector3(0, 0.11, 0), c if c != "" else "#2e86c1").material_override = _pack_mat(model)
			PB.cyl(n, 0.02, 0.035, 0.04, Vector3(0, 0.22, 0), "#cfe9f7").material_override = _glass("#bfe3f5", 0.55)
			PB.cyl(n, 0.016, 0.016, 0.02, Vector3(0, 0.25, 0), "#2e86c1")
		"juice_bottle":
			PB.cyl(n, 0.04, 0.04, 0.18, Vector3(0, 0.09, 0), c if c != "" else "#f07a2a").material_override = _glass(c if c != "" else "#f39c12", 0.85)
			PB.cyl(n, 0.041, 0.041, 0.07, Vector3(0, 0.1, 0), "#ffffff").material_override = _pack_mat(model)
			PB.cyl(n, 0.022, 0.04, 0.04, Vector3(0, 0.2, 0), "#f39c12").material_override = _glass("#f39c12", 0.85)
			PB.cyl(n, 0.02, 0.02, 0.025, Vector3(0, 0.235, 0), "#27ae60")
		"milk_carton":
			PB.box(n, Vector3(0.08, 0.17, 0.08), Vector3(0, 0.085, 0), "#ffffff")
			PB.box(n, Vector3(0.081, 0.06, 0.081), Vector3(0, 0.09, 0), c if c != "" else "#2e86c1")
			var roof: MeshInstance3D = PB.box(n, Vector3(0.08, 0.05, 0.05), Vector3(0, 0.19, 0), "#ffffff")
			roof.rotation.x = PI / 4.0
			roof.scale = Vector3(1, 0.8, 0.8)
			_pack_face(n, model, Vector3(0, 0.105, -0.042), Vector2(0.075, 0.12))
		"chips_bag":
			var bag: MeshInstance3D = PB.ball(n, 0.1, Vector3(0, 0.13, 0), c if c != "" else "#f2b51c")
			bag.scale = Vector3(0.9, 1.25, 0.38)
			PB.box(n, Vector3(0.17, 0.025, 0.04), Vector3(0, 0.255, 0), c if c != "" else "#f2b51c")
			PB.box(n, Vector3(0.17, 0.025, 0.04), Vector3(0, 0.012, 0), c if c != "" else "#f2b51c")
			PB.ball(n, 0.035, Vector3(0, 0.14, -0.04), "#d35400").scale = Vector3(1.4, 1, 0.3)
			_pack_face(n, model, Vector3(0, 0.15, -0.052), Vector2(0.115, 0.078))
		"cereal_box":
			PB.box(n, Vector3(0.19, 0.27, 0.07), Vector3(0, 0.135, 0), c if c != "" else "#d0322b")
			PB.box(n, Vector3(0.12, 0.08, 0.072), Vector3(0, 0.17, 0), "#f2b51c")
			PB.ball(n, 0.035, Vector3(0.03, 0.08, -0.03), "#f4d03f").scale = Vector3(1.3, 1, 0.3)
			_pack_face(n, model, Vector3(0, 0.14, -0.044), Vector2(0.17, 0.205))
		"canned_food":
			PB.cyl(n, 0.04, 0.04, 0.1, Vector3(0, 0.05, 0), "#c9d3dc")
			PB.cyl(n, 0.041, 0.041, 0.07, Vector3(0, 0.05, 0), c if c != "" else "#27ae60").material_override = _pack_mat(model)
		"instant_noodles":
			var cupn: MeshInstance3D = PB.cyl(n, 0.055, 0.042, 0.1, Vector3(0, 0.05, 0), c if c != "" else "#d0322b")
			cupn.rotation = Vector3.ZERO
			cupn.material_override = _pack_mat(model)
			PB.cyl(n, 0.057, 0.057, 0.006, Vector3(0, 0.103, 0), "#f4f1e8")
		"chocolate_bar":
			PB.box(n, Vector3(0.16, 0.015, 0.07), Vector3(0, 0.008, 0), c if c != "" else "#6e3b1e")
			PB.box(n, Vector3(0.08, 0.017, 0.071), Vector3(0.03, 0.009, 0), "#8e44ad")
		"cookie_box":
			PB.box(n, Vector3(0.18, 0.06, 0.12), Vector3(0, 0.03, 0), c if c != "" else "#2e86c1")
			_pack_face(n, model, Vector3(0, 0.03, -0.061), Vector2(0.16, 0.052))
			for cx: float in [-0.045, 0.045]:
				PB.cyl(n, 0.03, 0.03, 0.006, Vector3(cx, 0.063, 0), "#d9a066")
		"banana":
			for i: int in range(4):
				var bn: MeshInstance3D = PB.cyl(n, 0.018, 0.016, 0.17, Vector3(-0.03 + i * 0.02, 0.04, 0), c if c != "" else "#f4d03f")
				bn.rotation = Vector3(PI / 2.0 - 0.35, 0.12 * float(i - 1.5), 0.25)
			PB.box(n, Vector3(0.03, 0.03, 0.03), Vector3(0, 0.07, -0.07), "#6e4a2f")
		"orange":
			PB.ball(n, 0.042, Vector3(0, 0.042, 0), c if c != "" else "#f07a2a")
			PB.box(n, Vector3(0.012, 0.012, 0.012), Vector3(0, 0.085, 0), "#27ae60")
		"tomato":
			PB.ball(n, 0.035, Vector3(0, 0.033, 0), c if c != "" else "#d0322b").scale = Vector3(1, 0.85, 1)
			PB.cyl(n, 0.012, 0.002, 0.012, Vector3(0, 0.064, 0), "#27ae60")
		"carrot":
			var cr: MeshInstance3D = PB.cyl(n, 0.022, 0.004, 0.16, Vector3(0, 0.02, 0), c if c != "" else "#f07a2a")
			cr.rotation.z = PI / 2.0
			for k: int in range(3):
				PB.box(n, Vector3(0.008, 0.05, 0.008), Vector3(0.09, 0.03 + k * 0.006, -0.01 + k * 0.01), "#27ae60").rotation.z = 0.6
		"cabbage":
			PB.ball(n, 0.08, Vector3(0, 0.075, 0), c if c != "" else "#8bc34a").scale = Vector3(1, 0.9, 1)
			PB.ball(n, 0.085, Vector3(0, 0.06, 0), "#6fae3a").scale = Vector3(1.05, 0.55, 1.05)
		"egg_tray":
			PB.box(n, Vector3(0.2, 0.03, 0.12), Vector3(0, 0.015, 0), "#cdb89a")
			for ex: int in range(3):
				for ez: int in range(2):
					PB.ball(n, 0.022, Vector3(-0.06 + ex * 0.06, 0.04, -0.03 + ez * 0.06), "#f6efe2").scale = Vector3(1, 1.25, 1)
		"meat_tray", "fish_tray":
			PB.box(n, Vector3(0.22, 0.02, 0.15), Vector3(0, 0.01, 0), "#ffffff")
			if model == "meat_tray":
				PB.box(n, Vector3(0.16, 0.035, 0.1), Vector3(0, 0.035, 0), c if c != "" else "#c0392b")
				PB.box(n, Vector3(0.16, 0.008, 0.02), Vector3(0, 0.055, 0.02), "#f4dcd0")
			else:
				var fish: MeshInstance3D = PB.ball(n, 0.05, Vector3(0, 0.035, 0), c if c != "" else "#9aa4ad")
				fish.scale = Vector3(1.8, 0.5, 0.8)
				PB.box(n, Vector3(0.04, 0.03, 0.05), Vector3(0.1, 0.035, 0), "#9aa4ad").rotation.y = PI / 4.0
			PB.box(n, Vector3(0.22, 0.003, 0.15), Vector3(0, 0.056, 0), "#ffffff").material_override = _glass("#ffffff", 0.25)
		"cooking_oil":
			PB.cyl(n, 0.045, 0.045, 0.24, Vector3(0, 0.12, 0), "#f4d03f").material_override = _glass("#f4c430", 0.8)
			PB.cyl(n, 0.046, 0.046, 0.08, Vector3(0, 0.12, 0), c if c != "" else "#27ae60")
			PB.cyl(n, 0.02, 0.02, 0.03, Vector3(0, 0.255, 0), "#d0322b")
		"detergent":
			PB.box(n, Vector3(0.14, 0.22, 0.08), Vector3(0, 0.11, 0), c if c != "" else "#2e86c1")
			PB.box(n, Vector3(0.05, 0.05, 0.05), Vector3(0.03, 0.245, 0), "#f2b51c")
			PB.box(n, Vector3(0.03, 0.08, 0.06), Vector3(-0.06, 0.18, 0), "#2e86c1")
		"shampoo":
			var sb: MeshInstance3D = PB.cyl(n, 0.035, 0.035, 0.18, Vector3(0, 0.09, 0), c if c != "" else "#8e44ad")
			sb.scale = Vector3(1.2, 1, 0.7)
			PB.cyl(n, 0.018, 0.018, 0.04, Vector3(0, 0.2, 0), "#ffffff")
		"shopping_cart":
			var basket: Node3D = Node3D.new()
			basket.name = "Basket"
			n.add_child(basket)
			var steel: String = "#b8c2cc"
			PB.box(basket, Vector3(0.5, 0.03, 0.72), Vector3(0, 0.55, -0.05), steel)
			for sxc: float in [-0.25, 0.25]:
				PB.box(basket, Vector3(0.02, 0.4, 0.72), Vector3(sxc, 0.75, -0.05), steel).material_override = _glass(steel, 0.55)
			for szc: float in [-0.41, 0.31]:
				PB.box(basket, Vector3(0.5, 0.4, 0.02), Vector3(0, 0.75, szc), steel).material_override = _glass(steel, 0.55)
			for sxr: float in [-0.25, 0.25]:
				for szr: float in [-0.41, 0.31]:
					PB.box(basket, Vector3(0.025, 0.42, 0.025), Vector3(sxr, 0.75, szr), steel)
			PB.box(n, Vector3(0.025, 0.5, 0.025), Vector3(-0.22, 0.75, 0.42), steel).rotation.x = -0.25
			PB.box(n, Vector3(0.025, 0.5, 0.025), Vector3(0.22, 0.75, 0.42), steel).rotation.x = -0.25
			PB.box(n, Vector3(0.5, 0.04, 0.04), Vector3(0, 1.0, 0.5), c if c != "" else "#d0322b")
			PB.box(n, Vector3(0.44, 0.025, 0.6), Vector3(0, 0.15, -0.05), steel)
			for k2: int in range(4):
				var wx: float = -0.2 if k2 % 2 == 0 else 0.2
				var wz: float = -0.32 if k2 < 2 else 0.3
				PB.box(n, Vector3(0.025, 0.12, 0.025), Vector3(wx, 0.1, wz), steel)
				var wh: Node3D = Node3D.new()
				wh.name = "Wheel%d" % k2
				wh.position = Vector3(wx, 0.05, wz)
				n.add_child(wh)
				PB.cyl(wh, 0.05, 0.05, 0.03, Vector3.ZERO, "#22262b", Vector3(0, 0, PI / 2.0))
			var ld: Node3D = Node3D.new()
			ld.name = "Load"
			ld.position = ANCHORS["shopping_cart"]["load"]
			n.add_child(ld)
		"shopping_basket":
			var col: String = c if c != "" else "#d0322b"
			PB.box(n, Vector3(0.36, 0.02, 0.24), Vector3(0, 0.01, 0), col)
			for sxb: float in [-0.18, 0.18]:
				PB.box(n, Vector3(0.015, 0.18, 0.24), Vector3(sxb, 0.1, 0), col).material_override = _glass(col, 0.75)
			for szb: float in [-0.12, 0.12]:
				PB.box(n, Vector3(0.36, 0.18, 0.015), Vector3(0, 0.1, szb), col).material_override = _glass(col, 0.75)
			var hdl: MeshInstance3D = PB.box(n, Vector3(0.02, 0.02, 0.24), Vector3(0, 0.32, 0), "#22262b")
			hdl.rotation = Vector3.ZERO
			for szh: float in [-0.11, 0.11]:
				PB.box(n, Vector3(0.02, 0.15, 0.02), Vector3(0, 0.25, szh), "#22262b")
			var ld2: Node3D = Node3D.new()
			ld2.name = "Load"
			ld2.position = ANCHORS["shopping_basket"]["load"]
			n.add_child(ld2)
		"grocery_bag":
			var gb: MeshInstance3D = PB.box(n, Vector3(0.26, 0.3, 0.14), Vector3(0, 0.15, 0), c if c != "" else "#f4f1e8")
			gb.material_override = _glass(c if c != "" else "#f4f1e8", 0.9)
			for sxg: float in [-0.08, 0.08]:
				PB.box(n, Vector3(0.015, 0.14, 0.015), Vector3(sxg, 0.36, 0), "#f4f1e8")
			PB.box(n, Vector3(0.18, 0.015, 0.015), Vector3(0, 0.42, 0), "#f4f1e8")
			var ld3: Node3D = Node3D.new()
			ld3.name = "Load"
			ld3.position = ANCHORS["grocery_bag"]["load"]
			n.add_child(ld3)
		"banh_chung":
			# V0.12: banh chung goi la dong, buoc lat tre (vi du trong bong bong suy nghi)
			PB.box(n, Vector3(0.24, 0.1, 0.24), Vector3(0, 0.05, 0), c if c != "" else "#3f8f3a")
			PB.box(n, Vector3(0.2, 0.102, 0.2), Vector3(0, 0.05, 0), "#4ea548")
			for k: int in range(4):
				var a: float = float(k) * PI / 2.0
				PB.box(n, Vector3(0.05, 0.103, 0.02), Vector3(sin(a), 0, cos(a)) * 0.1 + Vector3(0, 0.05, 0), "#2f6e2b", Vector3(0, a, 0))
			for sx: float in [-0.06, 0.06]:
				PB.box(n, Vector3(0.012, 0.106, 0.245), Vector3(sx, 0.05, 0), "#e3cf9a")
				PB.box(n, Vector3(0.245, 0.106, 0.012), Vector3(0, 0.05, sx), "#e3cf9a")
		"cash":
			PB.box(n, Vector3(0.14, 0.006, 0.07), Vector3(0, 0.003, 0), c if c != "" else "#3fa66b")
			PB.box(n, Vector3(0.14, 0.006, 0.07), Vector3(0.006, 0.009, 0.004), "#2f8f58")
		_:
			n.free()
			return load("res://scripts/set/prop_builder4.gd").build(model, color)
	return n
