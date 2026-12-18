extends RefCounted
## V0.15: dong vat bo sung (muc 8 dac ta) + do dung sinh hoat / hoc tap / cong viec (muc 2).
## Quy uoc: dau con vat huong -Z, mat dat y = 0. Pivot dong: "Head", "Tail", "Leg*", "WingL"/"WingR" (quay quanh Z), "Neck".
## Meta tren node goc: "leg_h" (chieu cao chan, de ngoi/nam), "animal_class" (quadruped | bird | fish | insect).

const PB: GDScript = preload("res://scripts/set/prop_builder.gd")
const PB2: GDScript = preload("res://scripts/set/prop_builder2.gd")

const ANIMALS4: Array[String] = ["sparrow", "pigeon", "seagull", "crow", "eagle", "goose", "mouse", "squirrel", "deer", "fish",
	"butterfly", "bee", "dragonfly", "ladybug"]
const PROPS4: Array[String] = ["pot", "frying_pan", "plate", "chopsticks", "spoon", "tv_remote", "pillow", "teddy_bear", "toy_car",
	"notebook", "pen", "ruler", "laptop", "test_tube", "toothbrush", "towel", "dumbbell", "scissors"]
## Lop dong vat (ca cac loai cu V0.7) -> cach hanh dong.
const CLASS_OF: Dictionary = {
	"dog": "quadruped", "cat": "quadruped", "pig": "quadruped", "cow": "quadruped", "horse": "quadruped", "sheep": "quadruped",
	"rabbit": "quadruped", "buffalo": "quadruped", "goat": "quadruped", "mouse": "quadruped", "squirrel": "quadruped", "deer": "quadruped",
	"chicken": "bird", "duck": "bird", "bird": "bird", "sparrow": "bird", "pigeon": "bird", "seagull": "bird", "crow": "bird",
	"eagle": "bird", "goose": "bird", "fish": "fish", "butterfly": "insect", "bee": "insect", "dragonfly": "insect", "ladybug": "insect",
}


static func _pivot(n: Node3D, name: String, pos: Vector3) -> Node3D:
	var p: Node3D = Node3D.new()
	p.name = name
	p.position = pos
	n.add_child(p)
	return p


## Chim: than tron, dau, mo, 2 canh (pivot quanh truc Z o vai), duoi, 2 chan.
static func _bird(n: Node3D, r: float, body: String, wing: String, beak: String, head_col: String = "", neck: float = 0.0, leg: String = "#f0a030") -> void:
	var leg_h: float = r * 0.9
	var b: MeshInstance3D = PB.ball(n, r, Vector3(0, leg_h + r * 0.8, 0), body)
	b.scale = Vector3(0.9, 0.85, 1.35)
	var hy: float = leg_h + r * 1.5 + neck
	if neck > 0.0:
		var nk: Node3D = _pivot(n, "Neck", Vector3(0, leg_h + r * 1.2, -r * 0.9))
		PB.cyl(nk, r * 0.28, r * 0.32, neck + r * 0.4, Vector3(0, (neck + r * 0.4) * 0.5, 0), body)
	var h: Node3D = _pivot(n, "Head", Vector3(0, hy, -r * (1.05 if neck <= 0.0 else 0.9)))
	PB.ball(h, r * 0.55, Vector3.ZERO, head_col if head_col != "" else body)
	var bk: MeshInstance3D = PB.cyl(h, 0.0, r * 0.18, r * 0.55, Vector3(0, -r * 0.05, -r * 0.7), beak, Vector3(-PI / 2.0, 0, 0))
	bk.scale = Vector3(1.0, 1.0, 0.8)
	for sx: float in [-1.0, 1.0]:
		PB.ball(h, r * 0.12, Vector3(sx * r * 0.32, r * 0.15, -r * 0.38), "#141414")
		var wp: Node3D = _pivot(n, "Wing%s" % ("L" if sx < 0 else "R"), Vector3(sx * r * 0.75, leg_h + r * 1.1, 0))
		var wm: MeshInstance3D = PB.box(wp, Vector3(r * 1.3, r * 0.12, r * 1.4), Vector3(sx * r * 0.6, 0, r * 0.15), wing)
		wm.rotation.z = sx * 0.15
		var lp: Node3D = _pivot(n, "Leg%s" % ("L" if sx < 0 else "R"), Vector3(sx * r * 0.3, leg_h, 0))
		PB.box(lp, Vector3(r * 0.12, leg_h, r * 0.12), Vector3(0, -leg_h * 0.5, 0), leg)
		PB.box(lp, Vector3(r * 0.3, r * 0.06, r * 0.4), Vector3(0, -leg_h + r * 0.03, -r * 0.1), leg)
	var tp: Node3D = _pivot(n, "Tail", Vector3(0, leg_h + r * 0.9, r * 1.1))
	PB.box(tp, Vector3(r * 0.9, r * 0.1, r * 1.0), Vector3(0, 0.0, r * 0.45), wing).rotation.x = -0.25
	n.set_meta("leg_h", leg_h)


static func _insect_wings(n: Node3D, y: float, span: float, depth: float, col: String, alpha_col: bool, off_z: float = 0.0) -> void:
	for sx: float in [-1.0, 1.0]:
		var wp: Node3D = _pivot(n, "Wing%s" % ("L" if sx < 0 else "R"), Vector3(sx * 0.005, y, off_z))
		var w: MeshInstance3D = PB.box(wp, Vector3(span, 0.004, depth), Vector3(sx * span * 0.5, 0, 0), col)
		if alpha_col:
			var m: StandardMaterial3D = PB._m(col)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(col, 0.45)
			w.material_override = m


static func build(model: String, color: String = "") -> Node3D:
	var n: Node3D = Node3D.new()
	n.name = "Prop_" + model
	var c: String = color
	match model:
		# ============================================================ chim
		"sparrow":
			_bird(n, 0.055, c if c != "" else "#8a6a48", "#6b4f33", "#3a3a3a", "#9a7a58")
		"pigeon":
			_bird(n, 0.085, c if c != "" else "#8d96a4", "#6f7886", "#d9c8b0", "#5f6f86", 0.0, "#d05a5a")
		"seagull":
			_bird(n, 0.1, c if c != "" else "#f4f6f8", "#9aa4ad", "#f2c21c", "#ffffff", 0.0, "#f2c21c")
		"crow":
			_bird(n, 0.1, c if c != "" else "#23262c", "#16181c", "#1a1a1a", "", 0.0, "#2b2f36")
		"eagle":
			_bird(n, 0.17, c if c != "" else "#6b4a2a", "#4e351d", "#f2c21c", "#f4f1e8", 0.0, "#f2c21c")
		"goose":
			_bird(n, 0.17, c if c != "" else "#f4f1e8", "#d9dde2", "#f07a2a", "#f4f1e8", 0.2, "#f07a2a")
		# ============================================================ thu nho / thu lon
		"mouse":
			var mc: String = c if c != "" else "#9aa0a8"
			var d1: Dictionary = PB2._quad(n, Vector3(0.07, 0.06, 0.12), 0.025, Vector3(0.06, 0.05, 0.07), mc, "#e8a0a8")
			for sx: float in [-1.0, 1.0]:
				PB.cyl(d1["head"], 0.025, 0.025, 0.006, Vector3(sx * 0.03, 0.05, 0.0), "#e8a0a8", Vector3(PI / 2.0, 0, 0))
			PB.box(d1["tail"], Vector3(0.008, 0.008, 0.14), Vector3(0, -0.01, 0.07), "#e8a0a8").rotation.x = 0.2
			n.set_meta("leg_h", 0.025)
		"squirrel":
			var sc: String = c if c != "" else "#b5653c"
			var d2: Dictionary = PB2._quad(n, Vector3(0.09, 0.09, 0.17), 0.05, Vector3(0.08, 0.08, 0.08), sc, sc)
			for sx2: float in [-1.0, 1.0]:
				PB.box(d2["head"], Vector3(0.02, 0.035, 0.012), Vector3(sx2 * 0.025, 0.07, 0.0), sc)
			PB.box(d2["head"], Vector3(0.05, 0.03, 0.02), Vector3(0, 0.005, -0.075), "#f4e0c0")
			var tl: MeshInstance3D = PB.ball(d2["tail"], 0.055, Vector3(0, 0.06, 0.07), sc)
			tl.scale = Vector3(0.8, 1.5, 1.0)
			tl.rotation.x = 0.5
			PB.ball(d2["tail"], 0.045, Vector3(0, 0.15, 0.1), "#c97a4c").scale = Vector3(0.8, 1.0, 1.1)
			n.set_meta("leg_h", 0.05)
		"deer":
			var dc: String = c if c != "" else "#a8703c"
			var d3: Dictionary = PB2._quad(n, Vector3(0.36, 0.38, 0.95), 0.7, Vector3(0.22, 0.24, 0.32), dc, dc)
			(d3["head"] as Node3D).position.y += 0.18
			PB.box(d3["head"], Vector3(0.12, 0.3, 0.12), Vector3(0, -0.12, 0.05), dc)
			for sx3: float in [-1.0, 1.0]:
				var ant: Node3D = _pivot(d3["head"], "Antler", Vector3(sx3 * 0.06, 0.18, -0.05))
				PB.box(ant, Vector3(0.025, 0.22, 0.025), Vector3(sx3 * 0.03, 0.1, 0), "#d9c8a0").rotation.z = -sx3 * 0.35
				PB.box(ant, Vector3(0.02, 0.12, 0.02), Vector3(sx3 * 0.08, 0.15, -0.04), "#d9c8a0").rotation.z = -sx3 * 0.9
				PB.box(d3["head"], Vector3(0.05, 0.1, 0.02), Vector3(sx3 * 0.13, 0.12, 0.02), dc).rotation.z = sx3 * 0.6
			for i: int in range(5):
				PB.ball(n, 0.025, Vector3(-0.1 + float(i % 3) * 0.1, 1.08, -0.2 + float(i) * 0.1), "#f4e8d0")
			PB.box(d3["tail"], Vector3(0.06, 0.1, 0.04), Vector3(0, -0.02, 0.02), "#f4f1e8")
			n.set_meta("leg_h", 0.7)
		# ============================================================ ca
		"fish":
			var fc: String = c if c != "" else "#f07a2a"
			var fb: MeshInstance3D = PB.ball(n, 0.07, Vector3(0, 0.0, 0), fc)
			fb.scale = Vector3(0.55, 0.85, 1.6)
			for sx4: float in [-1.0, 1.0]:
				PB.ball(n, 0.012, Vector3(sx4 * 0.03, 0.018, -0.075), "#141414")
				PB.box(n, Vector3(0.04, 0.005, 0.03), Vector3(sx4 * 0.04, -0.015, -0.02), fc).rotation.z = sx4 * 0.5
			PB.box(n, Vector3(0.006, 0.05, 0.06), Vector3(0, 0.06, 0.0), fc)
			var ft: Node3D = _pivot(n, "Tail", Vector3(0, 0, 0.1))
			PB.box(ft, Vector3(0.008, 0.09, 0.07), Vector3(0, 0, 0.035), "#ffffff" if c == "" else c)
			n.set_meta("leg_h", 0.0)
		# ============================================================ con trung
		"butterfly":
			var bc: String = c if c != "" else "#f2b51c"
			PB.cyl(n, 0.006, 0.006, 0.05, Vector3(0, 0.02, 0), "#2b2f36", Vector3(PI / 2.0, 0, 0))
			for sx5: float in [-1.0, 1.0]:
				var wp: Node3D = _pivot(n, "Wing%s" % ("L" if sx5 < 0 else "R"), Vector3(sx5 * 0.004, 0.02, 0))
				PB.box(wp, Vector3(0.05, 0.003, 0.045), Vector3(sx5 * 0.028, 0, -0.012), bc)
				PB.box(wp, Vector3(0.035, 0.003, 0.03), Vector3(sx5 * 0.022, 0, 0.022), "#e2733a")
				PB.ball(wp, 0.007, Vector3(sx5 * 0.03, 0.002, -0.012), "#2b2f36")
				PB.box(n, Vector3(0.002, 0.002, 0.03), Vector3(sx5 * 0.006, 0.03, -0.035), "#2b2f36").rotation.y = sx5 * 0.3
		"bee":
			for i2: int in range(3):
				PB.ball(n, 0.016, Vector3(0, 0.02, -0.012 + float(i2) * 0.012), "#f2b51c" if i2 % 2 == 0 else "#22262b").scale = Vector3(1.0, 1.0, 0.8)
			PB.ball(n, 0.011, Vector3(0, 0.022, -0.03), "#22262b")
			_insect_wings(n, 0.035, 0.022, 0.014, "#dff1fa", true)
		"dragonfly":
			PB.cyl(n, 0.005, 0.004, 0.09, Vector3(0, 0.02, 0.02), "#2e86c1", Vector3(PI / 2.0, 0, 0))
			PB.ball(n, 0.01, Vector3(0, 0.02, -0.03), "#1f5f8f")
			_insect_wings(n, 0.024, 0.06, 0.012, "#dff1fa", true, -0.01)
		"ladybug":
			var sh: MeshInstance3D = PB.ball(n, 0.018, Vector3(0, 0.012, 0), c if c != "" else "#d0322b")
			sh.scale = Vector3(1.0, 0.65, 1.15)
			PB.ball(n, 0.009, Vector3(0, 0.01, -0.02), "#141414")
			for i3: int in range(4):
				PB.ball(n, 0.004, Vector3((-1.0 if i3 % 2 == 0 else 1.0) * 0.008, 0.022, -0.006 + float(i3 / 2) * 0.012), "#141414")
			_insect_wings(n, 0.016, 0.02, 0.012, "#dff1fa", true)
			for w: Node in n.get_children():
				if str(w.name).begins_with("Wing"):
					(w as Node3D).visible = false
		# ============================================================ do dung (muc 2)
		"pot":
			PB.cyl(n, 0.12, 0.11, 0.14, Vector3(0, 0.07, 0), c if c != "" else "#9aa4ad")
			PB.cyl(n, 0.125, 0.125, 0.012, Vector3(0, 0.145, 0), "#7d8790")
			PB.ball(n, 0.015, Vector3(0, 0.16, 0), "#22262b")
			for sx6: float in [-1.0, 1.0]:
				PB.box(n, Vector3(0.05, 0.015, 0.03), Vector3(sx6 * 0.14, 0.12, 0), "#22262b")
		"frying_pan":
			PB.cyl(n, 0.12, 0.1, 0.035, Vector3(0, 0.018, 0), c if c != "" else "#2b2f36")
			PB.cyl(n, 0.105, 0.105, 0.003, Vector3(0, 0.035, 0), "#3a3f46")
			PB.box(n, Vector3(0.03, 0.02, 0.2), Vector3(0, 0.03, 0.2), "#6e4a2f")
		"plate":
			PB.cyl(n, 0.11, 0.08, 0.015, Vector3(0, 0.008, 0), c if c != "" else "#ffffff")
			PB.cyl(n, 0.075, 0.075, 0.002, Vector3(0, 0.016, 0), "#eef0f2")
		"chopsticks":
			for sx7: float in [-1.0, 1.0]:
				PB.box(n, Vector3(0.007, 0.007, 0.23), Vector3(sx7 * 0.008, 0.004, 0), c if c != "" else "#c99a64").rotation.y = sx7 * 0.03
		"spoon":
			PB.box(n, Vector3(0.012, 0.006, 0.13), Vector3(0, 0.004, 0.04), c if c != "" else "#c9d3dc")
			PB.ball(n, 0.022, Vector3(0, 0.006, -0.05), c if c != "" else "#c9d3dc").scale = Vector3(1.0, 0.35, 1.3)
		"tv_remote":
			PB.box(n, Vector3(0.045, 0.018, 0.16), Vector3(0, 0.009, 0), c if c != "" else "#22262b")
			PB.ball(n, 0.007, Vector3(0, 0.019, -0.06), "#d0322b")
			for i4: int in range(6):
				PB.box(n, Vector3(0.008, 0.004, 0.008), Vector3(-0.01 + float(i4 % 3) * 0.01, 0.019, -0.02 + float(i4 / 3) * 0.02), "#9aa4ad")
		"pillow":
			var pl: MeshInstance3D = PB.box(n, Vector3(0.5, 0.12, 0.32), Vector3(0, 0.06, 0), c if c != "" else "#f4f1e8")
			pl.scale = Vector3(1.0, 1.0, 1.0)
			PB.ball(n, 0.13, Vector3(0, 0.07, 0), c if c != "" else "#f4f1e8").scale = Vector3(1.8, 0.45, 1.15)
		"teddy_bear":
			var tc: String = c if c != "" else "#b5814a"
			PB.ball(n, 0.09, Vector3(0, 0.1, 0), tc).scale = Vector3(1.0, 1.1, 0.85)
			PB.ball(n, 0.07, Vector3(0, 0.25, 0), tc)
			PB.ball(n, 0.03, Vector3(0, 0.235, -0.06), "#e9c9a0")
			for sx8: float in [-1.0, 1.0]:
				PB.ball(n, 0.028, Vector3(sx8 * 0.055, 0.31, 0), tc)
				PB.ball(n, 0.01, Vector3(sx8 * 0.025, 0.27, -0.06), "#141414")
				PB.ball(n, 0.035, Vector3(sx8 * 0.09, 0.13, -0.02), tc)
				PB.ball(n, 0.04, Vector3(sx8 * 0.05, 0.035, -0.04), tc)
		"toy_car":
			PB.box(n, Vector3(0.09, 0.04, 0.16), Vector3(0, 0.035, 0), c if c != "" else "#d0322b")
			PB.box(n, Vector3(0.08, 0.035, 0.08), Vector3(0, 0.07, 0.01), "#9fcbe6")
			for sx9: float in [-1.0, 1.0]:
				for sz9: float in [-1.0, 1.0]:
					PB.cyl(n, 0.018, 0.018, 0.015, Vector3(sx9 * 0.047, 0.018, sz9 * 0.05), "#22262b", Vector3(0, 0, PI / 2.0))
		"notebook":
			PB.box(n, Vector3(0.17, 0.012, 0.24), Vector3(0, 0.006, 0), c if c != "" else "#2e86c1")
			PB.box(n, Vector3(0.16, 0.01, 0.23), Vector3(0.004, 0.007, 0), "#ffffff")
			PB.box(n, Vector3(0.012, 0.014, 0.24), Vector3(-0.08, 0.007, 0), "#22262b")
		"pen":
			PB.cyl(n, 0.005, 0.005, 0.14, Vector3(0, 0.005, 0), c if c != "" else "#2e86c1", Vector3(PI / 2.0, 0, 0))
			PB.cyl(n, 0.0, 0.005, 0.015, Vector3(0, 0.005, -0.077), "#22262b", Vector3(-PI / 2.0, 0, 0))
		"ruler":
			PB.box(n, Vector3(0.035, 0.003, 0.3), Vector3(0, 0.002, 0), c if c != "" else "#f2d27a")
			for i5: int in range(10):
				PB.box(n, Vector3(0.012, 0.0035, 0.002), Vector3(-0.01, 0.003, -0.135 + float(i5) * 0.03), "#22262b")
		"laptop":
			PB.box(n, Vector3(0.34, 0.02, 0.24), Vector3(0, 0.01, 0), c if c != "" else "#9aa4ad")
			PB.box(n, Vector3(0.3, 0.004, 0.12), Vector3(0, 0.021, -0.03), "#2b2f36")
			var lid: MeshInstance3D = PB.box(n, Vector3(0.34, 0.22, 0.012), Vector3(0, 0.12, 0.115), c if c != "" else "#9aa4ad")
			lid.rotation.x = -0.25
			var scr: MeshInstance3D = PB.box(n, Vector3(0.31, 0.19, 0.003), Vector3(0, 0.12, 0.107), "#3f8fd0")
			scr.rotation.x = -0.25
			scr.material_override = PB._m("#3f8fd0", 0.6)
		"test_tube":
			var tb: MeshInstance3D = PB.cyl(n, 0.012, 0.012, 0.13, Vector3(0, 0.065, 0), "#dff1fa")
			var gm: StandardMaterial3D = PB._m("#dff1fa")
			gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gm.albedo_color = Color("#dff1fa", 0.4)
			tb.material_override = gm
			PB.cyl(n, 0.011, 0.011, 0.06, Vector3(0, 0.032, 0), c if c != "" else "#27ae60")
			PB.ball(n, 0.011, Vector3(0, 0.004, 0), c if c != "" else "#27ae60")
		"toothbrush":
			PB.box(n, Vector3(0.012, 0.012, 0.17), Vector3(0, 0.006, 0), c if c != "" else "#2e86c1")
			PB.box(n, Vector3(0.012, 0.014, 0.03), Vector3(0, 0.018, -0.07), "#ffffff")
		"towel":
			PB.box(n, Vector3(0.3, 0.06, 0.2), Vector3(0, 0.03, 0), c if c != "" else "#9fd8d0")
			PB.box(n, Vector3(0.3, 0.02, 0.02), Vector3(0, 0.05, -0.08), "#ffffff")
		"dumbbell":
			PB.cyl(n, 0.015, 0.015, 0.22, Vector3(0, 0.05, 0), "#9aa4ad", Vector3(0, 0, PI / 2.0))
			for sx10: float in [-1.0, 1.0]:
				PB.cyl(n, 0.05, 0.05, 0.05, Vector3(sx10 * 0.09, 0.05, 0), c if c != "" else "#22262b", Vector3(0, 0, PI / 2.0))
		"scissors":
			for sx11: float in [-1.0, 1.0]:
				PB.box(n, Vector3(0.01, 0.004, 0.1), Vector3(sx11 * 0.008, 0.004, -0.04), "#c9d3dc").rotation.y = sx11 * 0.12
				var ring: TorusMesh = TorusMesh.new()
				ring.inner_radius = 0.012
				ring.outer_radius = 0.02
				PB._add(n, ring, Vector3(sx11 * 0.02, 0.004, 0.03), c if c != "" else "#d0322b")
		_:
			n.free()
			return null
	if CLASS_OF.has(model):
		n.set_meta("animal_class", CLASS_OF[model])
	return n
