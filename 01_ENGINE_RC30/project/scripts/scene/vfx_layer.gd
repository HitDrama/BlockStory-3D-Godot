extends Node3D
## V0.12 VFX ke chuyen trong khong gian 3D (lop "world"): bong bong suy nghi/thoai, dau ?/!, bong den y tuong, tim,
## mo hoi, nuoc mat, bat ngo, vet toc do, duong chi huong, mui ten, lam noi bat, lap lanh, Zzz, gan tuc gian, chu noi 3D.
## Moi thu la HAM THUAN cua t: update(t, camera) dat vi tri / ti le / do trong suot -> tua, xem lai, render lai giong het.
## Gan voi target (cast / prop / spot) qua ScenePlayer._target_info nen di theo nhan vat dang di chuyen.

const PB: GDScript = preload("res://scripts/set/prop_builder.gd")
const SetBuilder: GDScript = preload("res://scripts/set/set_builder.gd")

var player: Node3D
var registry: RefCounted
var items: Array = []      # [{ev, kind, t0, d, root, parts..., mats: [], labels: []}]


func setup(p: Node3D, reg: RefCounted, events: Array) -> void:
	player = p
	registry = reg
	for ev: Dictionary in events:
		if str(ev["type"]) != "vfx":
			continue
		var a: Dictionary = registry.get_asset(str(ev["vfx"]))
		if str(a.get("layer", "")) != "world":
			continue
		var it: Dictionary = {"ev": ev, "kind": str(a.get("kind", "")), "t0": float(ev["time"]),
			"d": float(ev.get("duration", a.get("default_duration", 2.0))), "mats": [], "labels": [], "parts": []}
		var root: Node3D = Node3D.new()
		root.name = "Vfx_%s_%d" % [it["kind"], items.size()]
		add_child(root)
		it["root"] = root
		_build(it)
		root.visible = false
		for pn: Node3D in it["parts"]:
			pn.visible = false
		items.append(it)


# ---------------------------------------------------------------- dung hinh
func _mat(it: Dictionary, c: Color, emit: float = 0.0, unshaded: bool = false) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = Color(c.r, c.g, c.b)
		m.emission_energy_multiplier = emit
	m.set_meta("a", c.a)
	(it["mats"] as Array).append(m)
	return m


func _mesh(it: Dictionary, parent: Node3D, mesh: Mesh, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _sphere(r: float) -> SphereMesh:
	var s: SphereMesh = SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 18
	s.rings = 9
	return s


static func _box(s: Vector3) -> BoxMesh:
	var b: BoxMesh = BoxMesh.new()
	b.size = s
	return b


static func _cyl(rt: float, rb: float, h: float) -> CylinderMesh:
	var m: CylinderMesh = CylinderMesh.new()
	m.top_radius = rt
	m.bottom_radius = rb
	m.height = h
	m.radial_segments = 16
	return m


func _label(it: Dictionary, parent: Node3D, text: String, size: int, col: Color, outline: Color, pos: Vector3, px: float = 0.004, width: float = 0.0) -> Label3D:
	var l: Label3D = Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = px
	l.modulate = col
	l.outline_modulate = outline
	l.outline_size = maxi(0, size / 6) if outline.a > 0.0 else 0
	l.position = pos
	l.double_sided = true
	if width > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.width = width
	parent.add_child(l)
	(it["labels"] as Array).append(l)
	return l


func _text_mesh(it: Dictionary, parent: Node3D, text: String, size: int, depth: float, col: Color, pos: Vector3, outline: bool = true) -> void:
	var tm: TextMesh = TextMesh.new()
	tm.text = text
	tm.font_size = size
	tm.depth = depth
	tm.pixel_size = 0.01
	_mesh(it, parent, tm, pos, _mat(it, col, 0.35))
	if outline:
		var to: TextMesh = TextMesh.new()
		to.text = text
		to.font_size = size
		to.depth = depth * 0.6
		to.pixel_size = 0.01
		var mo: MeshInstance3D = _mesh(it, parent, to, pos + Vector3(0.012, -0.012, -depth * 0.7), _mat(it, Color(0.12, 0.1, 0.12), 0.0, true))
		mo.scale = Vector3(1.04, 1.04, 1.0)


func _heart(it: Dictionary, parent: Node3D, pos: Vector3, s: float, col: Color) -> Node3D:
	var h: Node3D = Node3D.new()
	h.position = pos
	h.scale = Vector3.ONE * s
	parent.add_child(h)
	var m: StandardMaterial3D = _mat(it, col, 0.4)
	_mesh(it, h, _sphere(0.07), Vector3(-0.052, 0.02, 0), m, Vector3.ZERO, Vector3(1, 1, 0.55))
	_mesh(it, h, _sphere(0.07), Vector3(0.052, 0.02, 0), m, Vector3.ZERO, Vector3(1, 1, 0.55))
	_mesh(it, h, _box(Vector3(0.12, 0.12, 0.07)), Vector3(0, -0.035, 0), m, Vector3(0, 0, PI / 4.0))
	return h


func _star(it: Dictionary, parent: Node3D, pos: Vector3, s: float, col: Color) -> Node3D:
	var st: Node3D = Node3D.new()
	st.position = pos
	st.scale = Vector3.ONE * s
	parent.add_child(st)
	var m: StandardMaterial3D = _mat(it, col, 2.0, true)
	_mesh(it, st, _box(Vector3(0.16, 0.025, 0.01)), Vector3.ZERO, m)
	_mesh(it, st, _box(Vector3(0.025, 0.16, 0.01)), Vector3.ZERO, m)
	_mesh(it, st, _box(Vector3(0.07, 0.07, 0.01)), Vector3.ZERO, m, Vector3(0, 0, PI / 4.0))
	return st


func _build(it: Dictionary) -> void:
	var ev: Dictionary = it["ev"]
	var r: Node3D = it["root"]
	var white: Color = Color(1, 1, 1)
	var ink: Color = Color(0.13, 0.12, 0.16)
	match str(it["kind"]):
		"thought_bubble":
			var cl: Array = [[0.0, 0.0, 0.27], [0.3, 0.07, 0.22], [-0.3, 0.05, 0.22], [0.16, 0.22, 0.2], [-0.15, 0.22, 0.2],
				[0.44, -0.1, 0.17], [-0.44, -0.1, 0.17], [0.0, -0.15, 0.2], [0.24, -0.16, 0.16], [-0.24, -0.16, 0.16]]
			var mw: StandardMaterial3D = _mat(it, white)
			var mo: StandardMaterial3D = _mat(it, ink, 0.0, true)
			for q: Array in cl:
				_mesh(it, r, _sphere(float(q[2]) + 0.025), Vector3(float(q[0]), float(q[1]), -0.05), mo, Vector3.ZERO, Vector3(1, 1, 0.3))
				_mesh(it, r, _sphere(float(q[2])), Vector3(float(q[0]), float(q[1]), 0.0), mw, Vector3.ZERO, Vector3(1, 1, 0.38))
			var content: Node3D = Node3D.new()
			content.name = "Content"
			content.position = Vector3(0, 0.03, 0.2)
			r.add_child(content)
			if ev.has("item"):
				var pa: Dictionary = registry.get_asset(str(ev["item"]))
				var model: String = str(pa.get("builder", {}).get("model", ""))
				if model != "":
					var pn: Node3D = PB.build(model, str(pa.get("builder", {}).get("color", "")))
					var sz: Array = pa.get("size_m", [0.3, 0.3, 0.3])
					var mx: float = maxf(float(sz[0]), maxf(float(sz[1]), float(sz[2])))
					var k: float = clampf(0.42 / maxf(0.05, mx), 0.15, 6.0)
					pn.scale = Vector3.ONE * k
					pn.position = Vector3(0, -float(sz[1]) * k * 0.5, 0)
					content.add_child(pn)
					it["content"] = content
			elif str(ev.get("text", "")) != "":
				_label(it, content, str(ev["text"]), 44, ink, Color(0, 0, 0, 0), Vector3(0, 0.0, 0.0), 0.0035, 240.0)
			for i: int in range(3):
				var tr: Node3D = Node3D.new()
				add_child(tr)
				_mesh(it, tr, _sphere(0.035 + 0.02 * float(i) + 0.02), Vector3(0, 0, -0.02), mo, Vector3.ZERO, Vector3(1, 1, 0.4))
				_mesh(it, tr, _sphere(0.035 + 0.02 * float(i)), Vector3.ZERO, mw, Vector3.ZERO, Vector3(1, 1, 0.45))
				(it["parts"] as Array).append(tr)
		"speech_bubble":
			var txt: String = str(ev.get("text", "..."))
			var cols: int = clampi(txt.length(), 4, 22)
			var rows: int = int(ceil(float(txt.length()) / 22.0))
			var w: float = float(cols) * 0.052 + 0.24
			var h: float = float(rows) * 0.12 + 0.16
			var mw2: StandardMaterial3D = _mat(it, white)
			var mo2: StandardMaterial3D = _mat(it, ink, 0.0, true)
			_mesh(it, r, _box(Vector3(w + 0.05, h + 0.05, 0.03)), Vector3(0, 0, -0.02), mo2)
			_mesh(it, r, _box(Vector3(w, h, 0.05)), Vector3.ZERO, mw2)
			for sx: float in [-1.0, 1.0]:
				for sy: float in [-1.0, 1.0]:
					_mesh(it, r, _cyl(0.06, 0.06, 0.05), Vector3(sx * w * 0.5, sy * h * 0.5, 0), mw2, Vector3(PI / 2.0, 0, 0))
			var tail: MeshInstance3D = _mesh(it, r, _cyl(0.0, 0.09, 0.26), Vector3(-w * 0.28, -h * 0.5 - 0.1, 0), mw2, Vector3(0, 0, -0.5), Vector3(1, 1, 0.3))
			tail.name = "Tail"
			_label(it, r, txt, 48, ink, Color(0, 0, 0, 0), Vector3(0, 0, 0.035), 0.0034, float(22 * 15))
		"question":
			_text_mesh(it, r, "?", 64, 0.08, Color("#ffd23f"), Vector3.ZERO)
		"exclaim":
			_text_mesh(it, r, "!", 64, 0.08, Color("#ff4d3d"), Vector3.ZERO)
		"idea":
			_mesh(it, r, _sphere(0.13), Vector3(0, 0.05, 0), _mat(it, Color("#ffe066"), 3.0))
			_mesh(it, r, _cyl(0.06, 0.06, 0.08), Vector3(0, -0.11, 0), _mat(it, Color("#9aa3ad")))
			_mesh(it, r, _cyl(0.045, 0.045, 0.03), Vector3(0, -0.165, 0), _mat(it, Color("#6b737c")))
			var rays: Node3D = Node3D.new()
			rays.name = "Rays"
			rays.position = Vector3(0, 0.05, 0)
			r.add_child(rays)
			var mr: StandardMaterial3D = _mat(it, Color("#fff3a0"), 2.5, true)
			for i2: int in range(8):
				var a: float = float(i2) * TAU / 8.0
				_mesh(it, rays, _box(Vector3(0.025, 0.1, 0.01)), Vector3(sin(a), cos(a), 0) * 0.27, mr, Vector3(0, 0, -a))
		"heart":
			for i3: int in range(3):
				var hn: Node3D = _heart(it, r, Vector3.ZERO, 1.0, Color("#ff4f7b"))
				(it["parts"] as Array).append(hn)
				r.remove_child(hn)
				add_child(hn)
		"sweat":
			for i4: int in range(2):
				var dn: Node3D = Node3D.new()
				add_child(dn)
				var mb: StandardMaterial3D = _mat(it, Color(0.55, 0.82, 1.0, 0.92), 0.3)
				_mesh(it, dn, _sphere(0.05), Vector3.ZERO, mb, Vector3.ZERO, Vector3(1, 1, 0.7))
				_mesh(it, dn, _cyl(0.0, 0.047, 0.09), Vector3(0, 0.06, 0), mb, Vector3.ZERO, Vector3(1, 1, 0.7))
				dn.scale = Vector3.ONE * (1.0 - 0.35 * float(i4))
				(it["parts"] as Array).append(dn)
		"tears":
			for i5: int in range(8):
				var tn: Node3D = Node3D.new()
				add_child(tn)
				_mesh(it, tn, _sphere(0.028), Vector3.ZERO, _mat(it, Color(0.55, 0.8, 1.0, 0.9), 0.4), Vector3.ZERO, Vector3(0.8, 1.2, 0.8))
				(it["parts"] as Array).append(tn)
		"surprise":
			var mrs: StandardMaterial3D = _mat(it, Color("#fff6c2"), 1.5, true)
			var mro: StandardMaterial3D = _mat(it, ink, 0.0, true)
			for i6: int in range(10):
				var a6: float = float(i6) * TAU / 10.0 + 0.15
				var ln: Node3D = Node3D.new()
				ln.rotation.z = -a6
				r.add_child(ln)
				_mesh(it, ln, _box(Vector3(0.045, 0.2, 0.01)), Vector3(0, 0.5, -0.01), mro)
				_mesh(it, ln, _box(Vector3(0.028, 0.18, 0.012)), Vector3(0, 0.5, 0), mrs)
		"speed_lines":
			var ms: StandardMaterial3D = _mat(it, Color(1, 1, 1, 0.75), 0.6, true)
			for i7: int in range(8):
				var sl: MeshInstance3D = _mesh(it, self, _box(Vector3(0.025, 0.025, 1.0)), Vector3.ZERO, ms)
				(it["parts"] as Array).append(sl)
		"direction_line":
			var md: StandardMaterial3D = _mat(it, Color("#ffd23f"), 1.2)
			for i8: int in range(48):
				var dsh: MeshInstance3D = _mesh(it, self, _box(Vector3(0.12, 0.02, 0.22)), Vector3.ZERO, md)
				(it["parts"] as Array).append(dsh)
			var head: Node3D = Node3D.new()
			add_child(head)
			for sx2: float in [-1.0, 1.0]:
				_mesh(it, head, _box(Vector3(0.12, 0.02, 0.5)), Vector3(sx2 * 0.15, 0, 0.18), md, Vector3(0, sx2 * 0.6, 0))
			it["arrow_head"] = head
		"arrow":
			var ma: StandardMaterial3D = _mat(it, Color("#ff5a36"), 0.6)
			_mesh(it, r, _cyl(0.07, 0.07, 0.4), Vector3(0, 0.3, 0), ma)
			_mesh(it, r, _cyl(0.0, 0.18, 0.28), Vector3(0, -0.02, 0), ma, Vector3(PI, 0, 0))
		"highlight":
			var tor: TorusMesh = TorusMesh.new()
			tor.inner_radius = 0.48
			tor.outer_radius = 0.56
			tor.rings = 32
			_mesh(it, r, tor, Vector3(0, 0.03, 0), _mat(it, Color("#ffe066"), 3.0, true)).name = "Ring"
			_mesh(it, r, _cyl(0.5, 0.5, 2.2), Vector3(0, 1.1, 0), _mat(it, Color(1.0, 0.92, 0.5, 0.16), 1.0, true)).name = "Beam"
			for i9: int in range(6):
				var sn: Node3D = _star(it, r, Vector3.ZERO, 0.7, Color("#fff6c2"))
				(it["parts"] as Array).append(sn)
				r.remove_child(sn)
				add_child(sn)
		"sparkle":
			for i10: int in range(9):
				var sn2: Node3D = _star(it, r, Vector3.ZERO, 1.0, Color("#fffbe0") if i10 % 2 == 0 else Color("#ffe27a"))
				(it["parts"] as Array).append(sn2)
				r.remove_child(sn2)
				add_child(sn2)
		"zzz":
			for i11: int in range(3):
				var zn: Node3D = Node3D.new()
				add_child(zn)
				_label(it, zn, "Z", 96, Color("#cfe3ff"), Color("#1b2550"), Vector3.ZERO, 0.004)
				(it["parts"] as Array).append(zn)
		"anger":
			var mx2: StandardMaterial3D = _mat(it, Color("#ff2d3a"), 0.8)
			for q2: int in range(4):
				var cn: Node3D = Node3D.new()
				cn.rotation.z = float(q2) * PI / 2.0
				r.add_child(cn)
				_mesh(it, cn, _box(Vector3(0.05, 0.14, 0.04)), Vector3(0.1, 0.06, 0), mx2, Vector3(0, 0, 0.35))
				_mesh(it, cn, _box(Vector3(0.14, 0.05, 0.04)), Vector3(0.06, 0.1, 0), mx2, Vector3(0, 0, -0.35))
		"text_3d":
			_text_mesh(it, r, str(ev.get("text", "")), 48, 0.12, Color("#ffcf3a"), Vector3.ZERO)


# ---------------------------------------------------------------- moi khung
static func _pop(x: float) -> float:
	if x >= 1.0:
		return 1.0
	var k: float = clampf(x, 0.0, 1.0)
	return 1.0 + 2.2 * pow(k - 1.0, 3.0) + 1.2 * pow(k - 1.0, 2.0) if k > 0.0 else 0.0


func _set_alpha(it: Dictionary, a: float) -> void:
	for m: StandardMaterial3D in it["mats"]:
		var c: Color = m.albedo_color
		c.a = float(m.get_meta("a", 1.0)) * a
		m.albedo_color = c
	for l: Label3D in it["labels"]:
		l.modulate.a = a
		l.outline_modulate.a = a


## Moc tren dau / tam / chan cua target tai t
func _anchor(id: String, t: float) -> Dictionary:
	var ti: Dictionary = player._target_info(id, t)
	var pos: Vector3 = ti["pos"]
	var top: Vector3
	match str(ti["kind"]):
		"cast":
			top = pos + Vector3(0, float(ti["h"]) + 0.08, 0)
		"prop":
			top = (ti["center"] as Vector3) + Vector3(0, float(ti["h"]) * 0.5 + 0.12, 0)
		_:
			top = pos + Vector3(0, 1.2, 0)
	return {"pos": pos, "top": top, "center": ti["center"], "h": float(ti["h"]), "facing": float(ti["facing"]), "kind": str(ti["kind"]), "size": float(ti["size"])}


func update(t: float, cam: Camera3D) -> void:
	if cam == null:
		return
	var cb: Basis = cam.global_transform.basis.orthonormalized()
	var cr: Vector3 = cb.x
	var cu: Vector3 = cb.y
	var cpos: Vector3 = cam.global_position
	for it: Dictionary in items:
		var age: float = t - float(it["t0"])
		var d: float = float(it["d"])
		var on: bool = age >= 0.0 and age < d
		var root: Node3D = it["root"]
		root.visible = on
		for pn: Node3D in it["parts"]:
			pn.visible = on
		if it.has("arrow_head"):
			(it["arrow_head"] as Node3D).visible = on
		if not on:
			continue
		var ev: Dictionary = it["ev"]
		var anim: String = str(ev.get("anim", "pop"))
		var sc: float = float(ev.get("scale", 1.0))
		var a_in: float = clampf(age / 0.3, 0.0, 1.0)
		var a_out: float = clampf((d - age) / 0.3, 0.0, 1.0)
		var grow: float = 1.0
		var alpha: float = 1.0
		match anim:
			"pop":
				grow = _pop(a_in) * (0.6 + 0.4 * a_out)
				alpha = a_out
			"fade":
				alpha = minf(a_in, a_out)
			"none":
				pass
			_:
				grow = a_in
				alpha = a_out
		_set_alpha(it, alpha)
		var off: Vector3 = SceneHelpers.v3(ev.get("offset", [0, 0, 0]))
		var an: Dictionary = _anchor(str(ev.get("target", "")), t) if ev.has("target") else {"pos": off, "top": off + Vector3(0, 1.2, 0), "center": off + Vector3(0, 0.6, 0), "h": 1.9, "facing": 0.0, "kind": "none", "size": 1.0}
		var top: Vector3 = an["top"]
		var bob: float = 0.0
		if anim == "bounce":
			bob = absf(sin(age * 7.0)) * 0.12 * exp(-age * 0.8)
		elif anim == "float":
			bob = age * 0.12
		var pulse: float = 1.0 + (0.08 * sin(age * 8.0) if anim == "pulse" else 0.0)
		root.global_basis = cb
		root.scale = Vector3.ONE * sc * grow * pulse
		match str(it["kind"]):
			"thought_bubble":
				var ctr: Vector3 = top + (cr * 0.62 + cu * 0.72) * sc + off + Vector3(0, bob, 0)
				root.global_position = ctr
				if it.has("content"):
					(it["content"] as Node3D).rotation = Vector3(0.35, age * 0.9, 0)
				var bottom: Vector3 = ctr - cu * 0.3 * sc - cr * 0.18 * sc
				var parts: Array = it["parts"]
				for i: int in range(parts.size()):
					var w: float = 0.22 + 0.25 * float(i)
					var pn: Node3D = parts[i]
					pn.global_basis = cb
					pn.global_position = top.lerp(bottom, w) + cu * 0.04
					pn.scale = Vector3.ONE * sc * clampf((age - 0.08 * float(i)) / 0.15, 0.0, 1.0)
			"speech_bubble":
				root.global_position = top + (cr * 0.55 + cu * 0.45) * sc + off + Vector3(0, bob, 0)
			"question", "exclaim":
				root.global_position = top + cu * 0.22 * sc + off + Vector3(0, bob + (absf(sin(age * 6.0)) * 0.06 if anim == "pop" else 0.0), 0)
				if str(it["kind"]) == "exclaim" and age < 0.4:
					root.rotation.z += sin(age * 40.0) * 0.12 * (1.0 - age / 0.4)
			"idea":
				root.global_position = top + cu * 0.3 * sc + off + Vector3(0, bob, 0)
				var rays: Node3D = root.get_node("Rays")
				rays.scale = Vector3.ONE * (1.0 + 0.15 * sin(age * 9.0))
			"heart":
				var hp: Array = it["parts"]
				for i2: int in range(hp.size()):
					var ph: float = fposmod(age * 0.6 + float(i2) / 3.0, 1.0)
					var hn: Node3D = hp[i2]
					hn.global_basis = cb
					hn.global_position = top + off + cr * (sin(ph * 6.0 + float(i2) * 2.0) * 0.18 + (float(i2) - 1.0) * 0.22) * sc + cu * (ph * 0.7) * sc
					hn.scale = Vector3.ONE * sc * grow * (1.2 - 0.4 * ph) * minf(1.0, (1.0 - ph) * 4.0)
			"sweat":
				var sp: Array = it["parts"]
				for i3: int in range(sp.size()):
					var s3: Node3D = sp[i3]
					s3.global_basis = cb
					var slide: float = fposmod(age * 0.25 + float(i3) * 0.4, 1.0)
					s3.global_position = (an["center"] as Vector3) + cr * (0.36 + 0.05 * float(i3)) * sc + cu * (0.18 - 0.22 * slide - 0.08 * float(i3)) * sc + off
					s3.scale = Vector3.ONE * sc * grow * (1.0 - 0.35 * float(i3))
			"tears":
				var fd: Vector3 = SetBuilder.facing_dir(float(an["facing"]))
				var rt: Vector3 = Vector3(-fd.z, 0, fd.x)
				var kk: float = float(an["h"]) / 1.9
				var tp: Array = it["parts"]
				for i4: int in range(tp.size()):
					var eye: float = -1.0 if i4 % 2 == 0 else 1.0
					var ph2: float = fposmod(age * 1.3 + float(i4 / 2) * 0.25, 1.0)
					var tn: Node3D = tp[i4]
					tn.global_position = (an["center"] as Vector3) + fd * 0.3 * kk + rt * eye * 0.12 * kk + Vector3(0, 0.02 - ph2 * 0.32, 0) * kk + fd * ph2 * 0.04
					tn.scale = Vector3.ONE * grow * (1.0 - ph2 * 0.3)
			"surprise":
				root.global_position = (an["center"] as Vector3) + off - cr * 0.0
				root.scale = Vector3.ONE * sc * (0.7 + 0.5 * clampf(age / 0.35, 0.0, 1.0)) * (1.0 + 0.05 * sin(age * 18.0))
			"speed_lines":
				var vel: Vector3 = player._velocity(str(ev.get("target", "")), t)
				var mv: Vector3 = Vector3(vel.x, 0, vel.z)
				if mv.length() < 0.3:
					mv = SetBuilder.facing_dir(float(an["facing"]))
				mv = mv.normalized()
				var side: Vector3 = Vector3(-mv.z, 0, mv.x)
				var lp: Array = it["parts"]
				for i5: int in range(lp.size()):
					var ln: MeshInstance3D = lp[i5]
					var rr: float = float((i5 * 7919) % 13) / 13.0
					var flick: float = fposmod(age * 3.0 + rr, 1.0)
					var lenv: float = (0.6 + rr * 0.8) * sc
					ln.global_position = (an["pos"] as Vector3) - mv * (0.7 + flick * 0.5 + lenv * 0.5) + side * (rr - 0.5) * 0.9 + Vector3(0, 0.25 + rr * 1.5 * float(an["h"]) / 1.9, 0)
					ln.global_basis = Basis.looking_at(mv, Vector3.UP)
					ln.scale = Vector3(1, 1, lenv * (1.0 - flick * 0.5))
			"direction_line":
				var a0: Vector3 = an["pos"]
				var tgt: String = str(ev.get("to", ""))
				var b0: Vector3 = _anchor(tgt, t)["pos"] if tgt != "" else a0 + Vector3(0, 0, -3)
				a0.y = 0.03
				b0.y = 0.03
				var dv: Vector3 = b0 - a0
				var total: float = dv.length()
				var dir: Vector3 = dv.normalized() if total > 0.01 else Vector3.FORWARD
				var shown: float = total * clampf(age / maxf(0.3, d * 0.4), 0.0, 1.0)
				var dp: Array = it["parts"]
				var scroll: float = fposmod(age * 0.8, 0.4)
				for i6: int in range(dp.size()):
					var ds: MeshInstance3D = dp[i6]
					var along: float = 0.35 + float(i6) * 0.4 + scroll
					ds.visible = along < shown - 0.3 and along < total - 0.45
					ds.global_position = a0 + dir * along
					ds.global_basis = Basis.looking_at(dir, Vector3.UP)
				var hd: Node3D = it["arrow_head"]
				hd.visible = shown > total - 0.5
				hd.global_position = b0 - dir * 0.15
				hd.global_basis = Basis.looking_at(-dir, Vector3.UP)
			"arrow":
				root.global_position = top + Vector3(0, 0.35 + absf(sin(age * 4.0)) * 0.18, 0) * sc + off
				root.global_basis = Basis(Vector3.UP, age * 1.5)
				root.scale = Vector3.ONE * sc * grow
			"highlight":
				var base: Vector3 = an["pos"]
				var rad: float = (0.55 if str(an["kind"]) == "cast" else maxf(0.25, float(an["size"]) * 0.8)) * sc
				root.global_basis = Basis.IDENTITY
				root.global_position = Vector3(base.x, base.y if str(an["kind"]) != "prop" else (an["center"] as Vector3).y - float(an["h"]) * 0.5, base.z) + off
				root.scale = Vector3.ONE * (rad / 0.52) * grow * (1.0 + 0.06 * sin(age * 6.0))
				var hpart: Array = it["parts"]
				for i7: int in range(hpart.size()):
					var a7: float = age * 1.4 + float(i7) * TAU / float(hpart.size())
					var s7: Node3D = hpart[i7]
					s7.global_basis = cb
					s7.global_position = (an["center"] as Vector3) + Vector3(cos(a7) * rad, sin(age * 2.0 + float(i7)) * 0.25 * float(an["h"]) / 1.9, sin(a7) * rad)
					s7.scale = Vector3.ONE * 0.6 * grow * (0.6 + 0.4 * absf(sin(age * 5.0 + float(i7))))
			"sparkle":
				var spp: Array = it["parts"]
				var rad2: float = (0.5 if str(an["kind"]) == "cast" else maxf(0.25, float(an["size"]) * 0.7)) * sc
				for i8: int in range(spp.size()):
					var rr2: float = float((i8 * 4513 + 17) % 97) / 97.0
					var rr3: float = float((i8 * 2711 + 5) % 89) / 89.0
					var s8: Node3D = spp[i8]
					s8.global_basis = cb
					s8.global_position = (an["center"] as Vector3) + cr * (rr2 - 0.5) * 2.0 * rad2 + cu * (rr3 - 0.5) * 2.2 * rad2 + off
					s8.scale = Vector3.ONE * grow * maxf(0.0, sin(age * 4.0 + rr2 * 9.0)) * 0.9
			"zzz":
				var zp: Array = it["parts"]
				for i9: int in range(zp.size()):
					var ph3: float = fposmod(age * 0.45 + float(i9) / 3.0, 1.0)
					var zn: Node3D = zp[i9]
					zn.global_basis = cb
					zn.global_position = top + off + (cr * (0.25 + ph3 * 0.35) + cu * (ph3 * 0.6)) * sc
					zn.scale = Vector3.ONE * sc * (0.5 + ph3 * 0.8) * minf(1.0, (1.0 - ph3) * 4.0)
			"anger":
				root.global_position = top + (cr * 0.28 - cu * 0.05) * sc + off
				root.scale = Vector3.ONE * sc * grow * (1.0 + 0.15 * absf(sin(age * 7.0)))
			"text_3d":
				var p0: Vector3 = (top + Vector3(0, 0.35, 0)) if ev.has("target") else off
				if ev.has("target"):
					p0 += off
				root.global_position = p0 + Vector3(0, bob, 0)
				var fl: Vector3 = Vector3(cpos.x - p0.x, 0, cpos.z - p0.z)
				if fl.length() > 0.01:
					root.global_basis = Basis.looking_at(-fl.normalized(), Vector3.UP)
				root.scale = Vector3.ONE * sc * grow
			_:
				root.global_position = top + off


class SceneHelpers:
	static func v3(a: Variant) -> Vector3:
		if a is Array and (a as Array).size() >= 3:
			return Vector3(float(a[0]), float(a[1]), float(a[2]))
		return Vector3.ZERO
