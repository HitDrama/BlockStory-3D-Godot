extends RefCounted
## V0.18: nap GLB/glTF luc chay (GLTFDocument) - chi doc hinh/vat lieu/hoat anh, khong chay ma.
## - make_prop(asset): dong goi GLB thanh 1 Node3D chuan (nhin -Z, day o y=0, cao = height_m)
## - apply_skin(character, asset): gan cac phan GLB (ten node theo rig blocky_v1) vao rig nhan vat
## - seek_anim(node, t): hoat anh GLB lap lai, xac dinh theo thoi gian t (preview = render)

const NodeLifecycle: GDScript = preload("res://scripts/core/node_lifecycle.gd")
const RIG: Array[String] = ["Hips", "Spine", "Chest", "Neck", "Head", "HeadTop", "Face", "Back",
	"ShoulderL", "UpperArmL", "ForearmL", "HandL", "GripL", "ShoulderR", "UpperArmR", "ForearmR", "HandR", "GripR",
	"ThighL", "ShinL", "FootL", "ThighR", "ShinR", "FootR"]

static var _states: Dictionary = {}       # duong dan -> GLTFState (dung lai khi sinh nhieu ban sao)


static func asset_path(asset: Dictionary) -> String:
	return str(asset.get("_dir", "")).path_join(str(asset.get("builder", {}).get("file", "")))


static func is_glb(asset: Dictionary) -> bool:
	return str(asset.get("builder", {}).get("kind", "")) == "glb"


## GLB -> cay node moi (hoac null). Chi doc file trong goi da kiem tra luc cai.
static func load_scene(path: String) -> Node3D:
	var st: GLTFState = _states.get(path, null)
	if st == null:
		var doc: GLTFDocument = GLTFDocument.new()
		st = GLTFState.new()
		if doc.append_from_file(path, st) != OK:
			return null
		_states[path] = st
	var doc2: GLTFDocument = GLTFDocument.new()
	var n: Node = doc2.generate_scene(st)
	if n == null:
		return null
	_realize(n)
	return n as Node3D


## Khi chay khong man hinh (headless) GLTFDocument tra ImporterMeshInstance3D -> doi sang MeshInstance3D (giong luc co GPU)
static func _realize(n: Node) -> void:
	for ch: Node in n.get_children():
		_realize(ch)
	if n is ImporterMeshInstance3D:
		var im: ImporterMeshInstance3D = n
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.transform = im.transform
		if im.mesh != null:
			mi.mesh = im.mesh.get_mesh()
		var par: Node = im.get_parent()
		if par != null:
			var idx: int = im.get_index()
			var nm: StringName = im.name
			par.remove_child(im)
			for ch2: Node in im.get_children():
				im.remove_child(ch2)
				_clear_owner(ch2)
				mi.add_child(ch2)
			im.free()
			par.add_child(mi)
			mi.name = nm
			par.move_child(mi, idx)


static func _clear_owner(n: Node) -> void:
	n.owner = null
	for ch: Node in n.get_children():
		_clear_owner(ch)


static func clear_cache() -> void:
	_states.clear()


## bien doi cua node so voi to tien `anc` (khong can nam trong cay canh)
static func rel_xform(n: Node, anc: Node) -> Transform3D:
	var x: Transform3D = Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != anc:
		if cur is Node3D:
			x = (cur as Node3D).transform * x
		cur = cur.get_parent()
	return x


static func aabb_of(root: Node3D) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	var st: Array = [root]
	while not st.is_empty():
		var x: Node = st.pop_back()
		st.append_array(x.get_children())
		if x is MeshInstance3D and (x as MeshInstance3D).mesh != null and (x as MeshInstance3D).visible:
			var b: AABB = rel_xform(x, root) * (x as MeshInstance3D).mesh.get_aabb()
			box = b if first else box.merge(b)
			first = false
	return box


## Dong goi: Glb(root) -> Fit(xoay/scale/day) -> scene GLB
static func make_prop(asset: Dictionary) -> Node3D:
	var b: Dictionary = asset.get("builder", {})
	var outer: Node3D = Node3D.new()
	outer.name = "GlbProp"
	var sc: Node3D = load_scene(asset_path(asset))
	if sc == null:
		# file hong / mat: hop hong bao loi thay vi sap
		var mi: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(0.3, 0.3, 0.3)
		mi.mesh = bm
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_color = Color("#ff00ff")
		mi.material_override = m
		mi.position.y = 0.15
		outer.add_child(mi)
		outer.set_meta("glb_error", asset_path(asset))
		return outer
	var fit: Node3D = Node3D.new()
	fit.name = "Fit"
	outer.add_child(fit)
	fit.add_child(sc)
	if str(b.get("forward", "+Z")) == "+Z":
		fit.rotation.y = PI
	var box: AABB = aabb_of(outer)
	var h: float = float(b.get("height_m", 1.0))
	var s: float = h / maxf(box.size.y, 0.001)
	fit.scale = Vector3(s, s, s)
	box = aabb_of(outer)
	var c: Vector3 = box.get_center()
	fit.position = Vector3(-c.x, -box.position.y, -c.z)
	var anim: String = str(b.get("anim", ""))
	if anim != "":
		var ap: AnimationPlayer = _find_player(sc)
		if ap != null and ap.has_animation(anim):
			outer.set_meta("glb_anim", anim)
			outer.set_meta("glb_player", ap)
	return outer


static func _find_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for ch: Node in n.get_children():
		var r: AnimationPlayer = _find_player(ch)
		if r != null:
			return r
	return null


## Hoat anh lap: vi tri trong clip = t mod do dai (preview va render giong nhau)
static func seek_anim(n: Node3D, t: float) -> void:
	if not n.has_meta("glb_anim"):
		return
	var ap: AnimationPlayer = n.get_meta("glb_player")
	var clip: String = str(n.get_meta("glb_anim"))
	if not is_instance_valid(ap) or not ap.has_animation(clip):
		return
	var length: float = maxf(ap.get_animation(clip).length, 0.001)
	if ap.current_animation != clip:
		ap.play(clip)
		ap.pause()
	ap.seek(fposmod(t, length), true)


## Gan phan GLB vao rig nhan vat (rig_map blockstory_parts). Goi sau khi nhan vat dung xong o tu the dung.
## Moi mesh trong GLB theo node co ten rig gan nhat (chinh no hoac cha) -> chep vao rig[ten], giu nguyen vi tri luc dung.
static func apply_skin(c: Node3D, asset: Dictionary) -> Dictionary:
	var b: Dictionary = asset.get("builder", {})
	var rig: Dictionary = c.get("rig")
	var sc: Node3D = load_scene(asset_path(asset))
	if sc == null:
		return {"ok": false, "error": "khong nap duoc " + asset_path(asset)}
	var keep_face: bool = bool(b.get("keep_face", true))
	# 1. an hinh khoi cu (giu dau + mat neu keep_face)
	var head: Node3D = rig.get("Head", null)
	var hidden: int = 0
	var st: Array = [c]
	while not st.is_empty():
		var x: Node = st.pop_back()
		st.append_array(x.get_children())
		if x is MeshInstance3D:
			if keep_face and head != null and (x == head or head.is_ancestor_of(x)):
				continue
			(x as MeshInstance3D).visible = false
			hidden += 1
	# 2. dat GLB tam vao nhan vat: xoay theo huong, scale theo chieu cao, can Hips GLB vao Hips rig
	var holder: Node3D = Node3D.new()
	holder.name = "GlbFit"
	c.add_child(holder)
	holder.add_child(sc)
	if str(b.get("forward", "+Z")) == "+Z":
		holder.rotation.y = PI
	var box: AABB = aabb_of(holder)
	var want_h: float = float(c.get("height_m"))
	if keep_face and not _has_node_named(sc, "Head"):
		want_h -= 0.5 * want_h / 1.9      # dau khoi 0.5 m (theo chieu cao chuan 1.9) van cua BlockStory
	var s: float = want_h / maxf(box.size.y, 0.001)
	holder.scale = Vector3(s, s, s)
	var gh: Node = _find_named(sc, "Hips")
	if gh != null and rig.has("Hips"):
		var want: Vector3 = rel_xform(rig["Hips"], c).origin
		var have: Vector3 = rel_xform(gh, c).origin
		holder.position += want - have
	# 3. chep tung mesh vao xuong rig
	var parts: int = 0
	var st2: Array = [[sc, ""]]
	while not st2.is_empty():
		var it: Array = st2.pop_back()
		var nd: Node = it[0]
		var owner_name: String = str(it[1])
		if RIG.has(str(nd.name)) and rig.has(str(nd.name)):
			owner_name = str(nd.name)
		for ch: Node in nd.get_children():
			st2.append([ch, owner_name])
		if nd is MeshInstance3D and (nd as MeshInstance3D).mesh != null:
			var src: MeshInstance3D = nd
			var dst: Node3D = rig.get(owner_name, rig.get("Hips", c))
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.name = "GlbPart_" + str(src.name)
			mi.mesh = src.mesh
			for si: int in range(src.get_surface_override_material_count()):
				if src.get_surface_override_material(si) != null:
					mi.set_surface_override_material(si, src.get_surface_override_material(si))
			if src.material_override != null:
				mi.material_override = src.material_override
			var xf: Transform3D = rel_xform(src, c)
			dst.add_child(mi)
			mi.transform = rel_xform(dst, c).affine_inverse() * xf
			parts += 1
	c.remove_child(holder)
	NodeLifecycle.free_tree(holder)
	c.set_meta("glb_skin", {"parts": parts, "hidden": hidden})
	return {"ok": parts > 0, "parts": parts, "hidden": hidden}


static func _find_named(n: Node, nm: String) -> Node:
	if str(n.name) == nm:
		return n
	for ch: Node in n.get_children():
		var r: Node = _find_named(ch, nm)
		if r != null:
			return r
	return null


static func _has_node_named(n: Node, nm: String) -> bool:
	return _find_named(n, nm) != null
