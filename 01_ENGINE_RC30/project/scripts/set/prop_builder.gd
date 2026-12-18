extends RefCounted
## Do vat dung san bang code (prop.builder.model). Goc o day vat; khi cam tay, goc gan vao diem Grip.

static func _m(c: String, emit: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color(c)
	m.roughness = 0.7
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = Color(c)
		m.emission_energy_multiplier = emit
	return m


static func _add(n: Node3D, mesh: Mesh, pos: Vector3, c: String, rot: Vector3 = Vector3.ZERO, emit: float = 0.0) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.material_override = _m(c, emit)
	n.add_child(mi)
	return mi


static func box(n: Node3D, s: Vector3, pos: Vector3, c: String, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var b: BoxMesh = BoxMesh.new()
	b.size = s
	return _add(n, b, pos, c, rot)


static func cyl(n: Node3D, rt: float, rb: float, h: float, pos: Vector3, c: String, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m: CylinderMesh = CylinderMesh.new()
	m.top_radius = rt
	m.bottom_radius = rb
	m.height = h
	m.radial_segments = 14
	return _add(n, m, pos, c, rot)


static func ball(n: Node3D, r: float, pos: Vector3, c: String) -> MeshInstance3D:
	var m: SphereMesh = SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 14
	m.rings = 7
	return _add(n, m, pos, c)


const MODELS: Array[String] = ["backpack", "book", "phone", "cup", "apple", "basketball", "umbrella", "letter", "magnifier",
	"flashlight", "key", "cake", "gift", "map", "camera", "trophy", "cinema_tickets",
	"lantern", "candle", "hand_mirror", "old_doll", "white_mask", "crayon_drawing"]


static func build(model: String, color: String = "") -> Node3D:
	var n: Node3D = Node3D.new()
	n.name = "Prop_" + model
	var c: String = color
	match model:
		"backpack":
			box(n, Vector3(0.32, 0.4, 0.16), Vector3(0, 0.2, 0), c if c != "" else "#3d75c5")
			box(n, Vector3(0.26, 0.16, 0.05), Vector3(0, 0.13, -0.1), "#2b4f8f")
			box(n, Vector3(0.04, 0.3, 0.04), Vector3(-0.1, 0.25, 0.1), "#22262b")
			box(n, Vector3(0.04, 0.3, 0.04), Vector3(0.1, 0.25, 0.1), "#22262b")
		"book":
			box(n, Vector3(0.21, 0.035, 0.28), Vector3(0, 0.018, 0), c if c != "" else "#c0392b")
			box(n, Vector3(0.2, 0.03, 0.27), Vector3(0.006, 0.018, 0), "#f4f1e8")
		"phone":
			box(n, Vector3(0.08, 0.16, 0.012), Vector3(0, 0.08, 0), c if c != "" else "#22262b")
			_add(n, _quad(Vector2(0.07, 0.14)), Vector3(0, 0.08, -0.007), "#5fb0ff", Vector3(0, PI, 0), 0.8)
		"cup":
			cyl(n, 0.05, 0.04, 0.11, Vector3(0, 0.055, 0), c if c != "" else "#ffffff")
			cyl(n, 0.043, 0.043, 0.01, Vector3(0, 0.106, 0), "#6b3f22")
			box(n, Vector3(0.015, 0.06, 0.03), Vector3(0.058, 0.06, 0), c if c != "" else "#ffffff")
		"apple":
			ball(n, 0.045, Vector3(0, 0.045, 0), c if c != "" else "#d0322b")
			box(n, Vector3(0.008, 0.03, 0.008), Vector3(0, 0.1, 0), "#6b4630")
			box(n, Vector3(0.03, 0.005, 0.015), Vector3(0.015, 0.105, 0), "#4f9a45")
		"basketball":
			ball(n, 0.12, Vector3(0, 0.12, 0), c if c != "" else "#e8792e")
			cyl(n, 0.121, 0.121, 0.006, Vector3(0, 0.12, 0), "#2b1a10")
			cyl(n, 0.121, 0.121, 0.006, Vector3(0, 0.12, 0), "#2b1a10", Vector3(PI / 2.0, 0, 0))
		"umbrella":
			cyl(n, 0.01, 0.01, 0.85, Vector3(0, 0.42, 0), "#22262b")
			cyl(n, 0.02, 0.45, 0.22, Vector3(0, 0.88, 0), c if c != "" else "#d24b3e")
			box(n, Vector3(0.08, 0.015, 0.015), Vector3(0.035, 0.0, 0), "#22262b")
		"letter":
			box(n, Vector3(0.22, 0.005, 0.15), Vector3(0, 0.003, 0), c if c != "" else "#f4ecd8")
			box(n, Vector3(0.04, 0.007, 0.04), Vector3(0, 0.006, 0), "#c0392b")
		"magnifier":
			var t: TorusMesh = TorusMesh.new()
			t.inner_radius = 0.045
			t.outer_radius = 0.058
			_add(n, t, Vector3(0, 0.2, 0), c if c != "" else "#c8a03a", Vector3(PI / 2.0, 0, 0))
			cyl(n, 0.046, 0.046, 0.005, Vector3(0, 0.2, 0), "#cfeeff", Vector3(PI / 2.0, 0, 0))
			cyl(n, 0.012, 0.014, 0.13, Vector3(0, 0.08, 0), "#6b3f22")
		"cinema_tickets":
			# Two overlapping printed tickets; original procedural art.
			box(n, Vector3(0.20, 0.006, 0.095), Vector3(-0.012, 0.003, 0.015), "#edb957", Vector3(0, -0.12, 0))
			box(n, Vector3(0.20, 0.006, 0.095), Vector3(0.012, 0.009, -0.015), c if c != "" else "#ffe3a0", Vector3(0, 0.12, 0))
			box(n, Vector3(0.16, 0.002, 0.018), Vector3(0.012, 0.013, -0.045), "#a94229")
			for j: int in range(9):
				box(n, Vector3(0.002, 0.002, 0.019), Vector3(0.065 + j * 0.004, 0.013, 0.008), "#382c26")
			var title: Label3D = Label3D.new()
			title.text = "CINEMA / 2"
			title.font_size = 44
			title.pixel_size = 0.00024
			title.modulate = Color("#533421")
			title.outline_size = 0
			title.rotation.x = -PI / 2.0
			title.position = Vector3(-0.025, 0.014, -0.013)
			n.add_child(title)
		"flashlight":
			cyl(n, 0.022, 0.022, 0.18, Vector3(0, 0.0, -0.06), c if c != "" else "#2b2f36", Vector3(PI / 2.0, 0, 0))
			cyl(n, 0.032, 0.024, 0.05, Vector3(0, 0.0, -0.17), "#5d6670", Vector3(PI / 2.0, 0, 0))
			_add(n, _disc(0.026), Vector3(0, 0.0, -0.196), "#fff6c4", Vector3(-PI / 2.0, 0, 0), 2.5)
		"key":
			var tk: TorusMesh = TorusMesh.new()
			tk.inner_radius = 0.012
			tk.outer_radius = 0.02
			_add(n, tk, Vector3(0, 0.08, 0), c if c != "" else "#e8c24a", Vector3(PI / 2.0, 0, 0))
			box(n, Vector3(0.008, 0.06, 0.006), Vector3(0, 0.035, 0), c if c != "" else "#e8c24a")
			box(n, Vector3(0.016, 0.008, 0.006), Vector3(0.008, 0.012, 0), c if c != "" else "#e8c24a")
		"cake":
			cyl(n, 0.15, 0.15, 0.1, Vector3(0, 0.05, 0), c if c != "" else "#f5b8c8")
			cyl(n, 0.11, 0.11, 0.08, Vector3(0, 0.14, 0), "#ffffff")
			for i: int in range(3):
				cyl(n, 0.006, 0.006, 0.06, Vector3(-0.04 + i * 0.04, 0.21, 0), "#7fb7e6")
				ball(n, 0.008, Vector3(-0.04 + i * 0.04, 0.245, 0), "#ffcc33").material_override = _m("#ffcc33", 3.0)
		"gift":
			box(n, Vector3(0.28, 0.24, 0.28), Vector3(0, 0.12, 0), c if c != "" else "#8e44ad")
			box(n, Vector3(0.29, 0.245, 0.05), Vector3(0, 0.122, 0), "#f0b43c")
			box(n, Vector3(0.05, 0.245, 0.29), Vector3(0, 0.122, 0), "#f0b43c")
			ball(n, 0.04, Vector3(0, 0.26, 0), "#f0b43c")
		"map":
			box(n, Vector3(0.4, 0.004, 0.3), Vector3(0, 0.002, 0), c if c != "" else "#ead7a8")
			box(n, Vector3(0.12, 0.006, 0.08), Vector3(-0.08, 0.004, 0.04), "#7fb04f")
			box(n, Vector3(0.1, 0.006, 0.1), Vector3(0.1, 0.004, -0.05), "#6fa8dc")
			box(n, Vector3(0.025, 0.007, 0.025), Vector3(0.05, 0.005, 0.06), "#c0392b", Vector3(0, PI / 4.0, 0))
		"camera":
			box(n, Vector3(0.14, 0.09, 0.06), Vector3(0, 0.045, 0), c if c != "" else "#2b2f36")
			cyl(n, 0.03, 0.03, 0.05, Vector3(0, 0.045, -0.05), "#5d6670", Vector3(PI / 2.0, 0, 0))
			box(n, Vector3(0.03, 0.015, 0.02), Vector3(0.04, 0.097, 0), "#d24b3e")
		"trophy":
			cyl(n, 0.07, 0.08, 0.05, Vector3(0, 0.025, 0), "#6b3f22")
			cyl(n, 0.015, 0.02, 0.1, Vector3(0, 0.1, 0), c if c != "" else "#e8c24a")
			cyl(n, 0.07, 0.03, 0.12, Vector3(0, 0.21, 0), c if c != "" else "#e8c24a")
		# ---- RC29 horror props
		"lantern":
			var tor: TorusMesh = TorusMesh.new()
			tor.inner_radius = 0.035
			tor.outer_radius = 0.05
			_add(n, tor, Vector3(0, 0.0, 0), "#1f1d1c", Vector3(0, 0, PI / 2.0))
			cyl(n, 0.02, 0.09, 0.06, Vector3(0, -0.07, 0), "#2a2724")
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					box(n, Vector3(0.014, 0.2, 0.014), Vector3(sx * 0.07, -0.2, sz * 0.07), "#2a2724")
			_add(n, _box_mesh(Vector3(0.13, 0.17, 0.13)), Vector3(0, -0.2, 0), c if c != "" else "#ffc867", Vector3.ZERO, 3.0)
			box(n, Vector3(0.17, 0.03, 0.17), Vector3(0, -0.31, 0), "#2a2724")
			_light(n, Vector3(0, -0.2, 0), 1.6, 5.0)
		"candle":
			cyl(n, 0.06, 0.07, 0.025, Vector3(0, 0.0, 0), "#8a6a3a")
			cyl(n, 0.03, 0.03, 0.14, Vector3(0, 0.08, 0), c if c != "" else "#efe6d0")
			box(n, Vector3(0.005, 0.02, 0.005), Vector3(0, 0.16, 0), "#222222")
			_add(n, _sphere_mesh(0.018), Vector3(0, 0.185, 0), "#ffb347", Vector3.ZERO, 4.0)
			_light(n, Vector3(0, 0.2, 0), 0.9, 3.0)
		"hand_mirror":
			cyl(n, 0.016, 0.02, 0.12, Vector3(0, 0.06, 0), c if c != "" else "#b8b8c0")
			cyl(n, 0.075, 0.075, 0.016, Vector3(0, 0.2, 0), c if c != "" else "#b8b8c0", Vector3(PI / 2.0, 0, 0))
			_add(n, _disc(0.064), Vector3(0, 0.2, -0.01), "#dff3ff", Vector3(PI / 2.0, 0, 0), 0.6)
		"old_doll":
			box(n, Vector3(0.1, 0.13, 0.07), Vector3(0, 0.07, 0), c if c != "" else "#7a3b3b")
			box(n, Vector3(0.1, 0.1, 0.09), Vector3(0, 0.19, 0), "#efe2cf")
			for ex: float in [-0.022, 0.022]:
				box(n, Vector3(0.018, 0.018, 0.01), Vector3(ex, 0.2, -0.047), "#111111")
			box(n, Vector3(0.11, 0.04, 0.1), Vector3(0, 0.25, 0.005), "#3a2418")
			for ax: float in [-0.065, 0.065]:
				box(n, Vector3(0.03, 0.09, 0.03), Vector3(ax, 0.08, 0), "#efe2cf")
		"white_mask":
			var mk: SphereMesh = SphereMesh.new()
			mk.radius = 0.11
			mk.height = 0.28
			mk.radial_segments = 16
			mk.rings = 8
			var mm: MeshInstance3D = _add(n, mk, Vector3(0, 0.14, 0), c if c != "" else "#efeadf")
			mm.scale = Vector3(1, 1, 0.35)
			for ex2: float in [-0.04, 0.04]:
				box(n, Vector3(0.035, 0.016, 0.02), Vector3(ex2, 0.17, -0.036), "#0b0b0e", Vector3(0, 0, -0.35 if ex2 < 0 else 0.35))
		"crayon_drawing":
			box(n, Vector3(0.24, 0.004, 0.18), Vector3(0, 0.002, 0), c if c != "" else "#f6f1e3")
			var cols: Array[String] = ["#c0392b", "#2e5fa8", "#2a8a3a", "#111111", "#e1a21b"]
			for k: int in range(9):
				var bx: MeshInstance3D = box(n, Vector3(0.06 + float(k % 3) * 0.02, 0.003, 0.008), Vector3(-0.08 + float(k % 4) * 0.05, 0.005, -0.06 + float(k / 3) * 0.05), cols[k % cols.size()])
				bx.rotation.y = float(k) * 0.7
		_:
			var ext: Node3D = load("res://scripts/set/prop_builder2.gd").build(model, color)
			if ext != null:
				n.free()
				return ext
			box(n, Vector3(0.15, 0.15, 0.15), Vector3(0, 0.075, 0), c if c != "" else "#cccccc")
	return n


static func all_models() -> Array[String]:
	var out: Array[String] = MODELS.duplicate()
	var pb2: GDScript = load("res://scripts/set/prop_builder2.gd")
	for list: Array[String] in [pb2.VEHICLES, pb2.ANIMALS, pb2.FOODS]:
		out.append_array(list)
	var pb3: GDScript = load("res://scripts/set/prop_builder3.gd")
	out.append_array(pb3.GROCERY)
	out.append_array(pb3.CARRY)
	out.append_array(pb3.FOODS3)
	var pb4: GDScript = load("res://scripts/set/prop_builder4.gd")
	out.append_array(pb4.ANIMALS4)
	out.append_array(pb4.PROPS4)
	return out


static func _quad(s: Vector2) -> QuadMesh:
	var q: QuadMesh = QuadMesh.new()
	q.size = s
	return q


static func _disc(r: float) -> CylinderMesh:
	var m: CylinderMesh = CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = 0.004
	return m



static func _box_mesh(sz: Vector3) -> BoxMesh:
	var b: BoxMesh = BoxMesh.new()
	b.size = sz
	return b


static func _sphere_mesh(r: float) -> SphereMesh:
	var m: SphereMesh = SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	return m


## RC29: real warm light for lanterns/candles (lights the carrier's face at night)
static func _light(n: Node3D, pos: Vector3, energy: float, rng: float) -> void:
	var l: OmniLight3D = OmniLight3D.new()
	l.name = "PropLight"
	l.position = pos
	l.light_color = Color("#ffb860")
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	n.add_child(l)
