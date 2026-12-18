extends Node3D
## Nhan vat khoi theo rig blocky_v1 (docs/spec/ASSET_REGISTRY_V1.md muc 5.1).
## Nhin -Z; ben trai nhan vat = -X; 1 don vi = 1 m; cao chuan 1.90 m.
## Dung: var c = Character.new(); add_child(c); c.setup(chr_asset, appearance, expressions, baker)

const RIG_NAMES: Array[String] = ["Hips", "Spine", "Chest", "Neck", "Head", "HeadTop", "Face", "Back",
	"ShoulderL", "UpperArmL", "ForearmL", "HandL", "GripL", "ShoulderR", "UpperArmR", "ForearmR", "HandR", "GripR",
	"ThighL", "ShinL", "FootL", "ThighR", "ShinR", "FootR"]
const Wardrobe: GDScript = preload("res://scripts/engines/wardrobe.gd")
const RoundedBox: GDScript = preload("res://scripts/engines/rounded_box.gd")
const HIPS_Y: float = 0.70
const LANKY_ARM: float = 1.42
const CLASSIC_R: float = 0.262
const BASE_HEIGHT: float = 1.90

var chr_id: String = ""
var appearance: Dictionary = {}
var height_m: float = BASE_HEIGHT
var rig: Dictionary = {}
var expressions: Dictionary = {}        # exp_id -> params (tu registry)
var expression_id: String = "exp_neutral"
var expression_k: float = 1.0
var eye_look: float = 0.0
var blink: bool = false
var mouth_open: int = 0
var baker: Node = null
var _face_mat: StandardMaterial3D
var _face_key: String = ""
var _mats: Dictionary = {}


func setup(chr: Dictionary, app: Dictionary, exprs: Dictionary, face_baker: Node) -> void:
	chr_id = str(chr.get("id", ""))
	name = chr_id
	appearance = app
	expressions = exprs
	baker = face_baker
	height_m = float(chr.get("height_m", BASE_HEIGHT)) * float(app.get("height_scale", 1.0))
	_build()
	if str(chr.get("builder", {}).get("kind", "")) != "glb":
		_articulate_feet()
	apply_pose({})
	if str(chr.get("builder", {}).get("kind", "")) == "glb":
		load("res://scripts/assets/glb_runtime.gd").apply_skin(self, chr)    # V0.18: than GLB tach phan
	refresh_face()


# ------------------------------------------------------------------ dung hinh
func _mat(c: String) -> StandardMaterial3D:
	if _mats.has(c):
		return _mats[c]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color(c)
	m.roughness = 0.62
	m.metallic_specular = 0.25
	_mats[c] = m
	return m


func _pivot(parent: Node3D, n: String, pos: Vector3) -> Node3D:
	var p: Node3D = Node3D.new()
	p.name = n
	p.position = pos
	parent.add_child(p)
	rig[n] = p
	return p


func _box(parent: Node3D, n: String, size: Vector3, pos: Vector3, color: String, radius: float = -1.0) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = n
	if minf(size.x, minf(size.y, size.z)) >= 0.03:
		mi.mesh = RoundedBox.mesh(size, radius)
	else:
		var bm: BoxMesh = BoxMesh.new()
		bm.size = size
		mi.mesh = bm
	mi.position = pos
	mi.material_override = _mat(color)
	parent.add_child(mi)
	return mi


func _build() -> void:
	var s: float = height_m / BASE_HEIGHT
	var skin: String = str(appearance.get("skin", "#f6c39b"))
	var shirt: String = str(appearance.get("shirt", "#3d75c5"))
	var pants: String = str(appearance.get("pants", "#263a62"))
	var shoes: String = str(appearance.get("shoes", "#182233"))
	var sleeve: String = skin if str(appearance.get("sleeves", "long")) == "short" else shirt

	var hips: Node3D = _pivot(self, "Hips", Vector3(0, HIPS_Y * s, 0))
	hips.scale = Vector3(s, s, s)
	var spine: Node3D = _pivot(hips, "Spine", Vector3(0, 0.08, 0))
	_box(spine, "TorsoMesh", Vector3(0.62, 0.72, 0.32), Vector3(0, 0.27, 0), shirt, 0.085)
	var chest: Node3D = _pivot(spine, "Chest", Vector3(0, 0.27, 0))
	var neck: Node3D = _pivot(chest, "Neck", Vector3(0, 0.35, 0))
	_box(neck, "NeckSkin", Vector3(0.19, 0.075, 0.19), Vector3(0, -0.025, 0), skin, 0.03)
	var head: Node3D = _pivot(neck, "Head", Vector3(0, 0.0, 0))
	_box(head, "HeadMesh", Vector3(0.50, 0.50, 0.50), Vector3(0, 0.25, 0), skin, 0.07)
	# V0.8: tai, mui
	for sxe: float in [-1.0, 1.0]:
		_box(head, "Ear", Vector3(0.05, 0.13, 0.10), Vector3(sxe * 0.262, 0.22, 0.02), skin, 0.022)
		_box(head, "EarIn", Vector3(0.012, 0.07, 0.05), Vector3(sxe * 0.288, 0.22, 0.02), "#" + Color(skin).darkened(0.18).to_html(false))
	_box(head, "Nose", Vector3(0.07, 0.06, 0.045), Vector3(0, 0.205, -0.262), "#" + Color(skin).darkened(0.06).to_html(false), 0.02)
	_pivot(head, "HeadTop", Vector3(0, 0.50, 0))
	var face: Node3D = _pivot(head, "Face", Vector3(0, 0.25, -0.251))
	var fq: MeshInstance3D = MeshInstance3D.new()
	fq.name = "FaceQuad"
	var qm: QuadMesh = QuadMesh.new()
	qm.size = Vector2(0.47, 0.47)
	fq.mesh = qm
	fq.rotation = Vector3(0, PI, 0)
	_face_mat = StandardMaterial3D.new()
	_face_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_face_mat.alpha_scissor_threshold = 0.4
	_face_mat.roughness = 0.7
	fq.material_override = _face_mat
	face.add_child(fq)
	_pivot(chest, "Back", Vector3(0, 0.0, 0.17))

	for side: String in ["L", "R"]:
		var sx: float = -1.0 if side == "L" else 1.0
		var sh: Node3D = _pivot(chest, "Shoulder" + side, Vector3(sx * 0.45, 0.31, 0))
		var ua: Node3D = _pivot(sh, "UpperArm" + side, Vector3.ZERO)
		_box(ua, "UpperArmMesh", Vector3(0.26, 0.34, 0.28), Vector3(0, -0.15, 0), shirt)
		var fa: Node3D = _pivot(ua, "Forearm" + side, Vector3(0, -0.32, 0))
		_box(fa, "ForearmMesh", Vector3(0.25, 0.24, 0.27), Vector3(0, -0.11, 0), sleeve)
		var hd: Node3D = _pivot(fa, "Hand" + side, Vector3(0, -0.30, 0))
		# V0.8: ban tay co ngon (lon bang ban tay cu de cam do van dung)
		# RC07: palm and shaped fingers follow Hand, not Forearm. Grip stays unchanged.
		_box(hd, "HandMesh", Vector3(0.16, 0.15, 0.20), Vector3(0, 0.035, 0), skin, 0.035)
		var finger_lengths: Array[float] = [0.092, 0.115, 0.108, 0.080]
		for fi: int in range(4):
			var fl: float = finger_lengths[fi]
			var finger: MeshInstance3D = _box(hd, "Finger%d" % fi, Vector3(0.12, fl, 0.042), Vector3(-sx * 0.008, -0.035 - fl * 0.5, -0.071 + fi * 0.047), skin, 0.019)
			finger.rotation.z = -sx * 0.13
		var thumb: MeshInstance3D = _box(hd, "Thumb", Vector3(0.065, 0.10, 0.055), Vector3(-sx * 0.065, 0.006, -0.114), skin, 0.023)
		thumb.rotation.z = sx * 0.32
		_box(fa, "Cuff", Vector3(0.265, 0.04, 0.285), Vector3(0, -0.205, 0), "#" + Color(sleeve).darkened(0.12).to_html(false))
		_pivot(hd, "Grip" + side, Vector3(0, 0.02, -0.05))
		var th: Node3D = _pivot(hips, "Thigh" + side, Vector3(sx * 0.155, 0, 0))
		_box(th, "ThighMesh", Vector3(0.30, 0.38, 0.31), Vector3(0, -0.17, 0), pants)
		var shn: Node3D = _pivot(th, "Shin" + side, Vector3(0, -0.36, 0))
		_box(shn, "ShinMesh", Vector3(0.29, 0.28, 0.30), Vector3(0, -0.13, 0), pants)
		_box(shn, "ShoeMesh", Vector3(0.31, 0.10, 0.38), Vector3(0, -0.295, -0.035), shoes, 0.035)
		_box(shn, "Sole", Vector3(0.32, 0.035, 0.39), Vector3(0, -0.335, -0.035), "#eeeeee", 0.012)
		_box(shn, "ShoeToe", Vector3(0.265, 0.034, 0.10), Vector3(0, -0.259, -0.172), "#" + Color(shoes).lightened(0.20).to_html(false), 0.014)
		for lace_i: int in range(3):
			_box(shn, "Lace%d" % lace_i, Vector3(0.12, 0.009, 0.014), Vector3(0, -0.241, -0.085 - lace_i * 0.029), "#e8e4db")
		_box(shn, "HeelTab", Vector3(0.075, 0.045, 0.018), Vector3(0, -0.267, 0.156), "#" + Color(shoes).lightened(0.28).to_html(false))
		var seam: String = "#" + Color(pants).lightened(0.10).to_html(false)
		_box(th, "OuterSeam", Vector3(0.008, 0.28, 0.016), Vector3(sx * 0.151, -0.17, 0), seam)
		_box(shn, "OuterSeam", Vector3(0.008, 0.20, 0.016), Vector3(sx * 0.146, -0.13, 0), seam)
		_pivot(shn, "Foot" + side, Vector3(0, -0.34, 0))

	_build_clothes(spine, str(appearance.get("shirt_style", "tshirt")), shirt, pants)
	_build_outfit_rc23(spine, str(appearance.get("shirt_style", "tshirt")), shirt, pants)
	var skirt_kind: String = str(appearance.get("skirt", "none"))
	var gown: bool = str(appearance.get("shirt_style", "")) in ["dress", "nightgown"]
	if gown and skirt_kind == "none":
		skirt_kind = "long"
	_build_skirt(skirt_kind, shirt if gown else pants)
	_build_outfit_rc29(spine, str(appearance.get("shirt_style", "tshirt")), shirt, pants)
	_build_facial_hair(head, str(appearance.get("facial_hair", "none")), str(appearance.get("hair_color", "#201b2c")))
	_build_hair(head, str(appearance.get("hair_style", "short")), str(appearance.get("hair_color", "#201b2c")))
	for acc: Variant in appearance.get("accessories", []):
		_build_accessory(str(acc), shirt)
	_apply_body_profile()
	if str(appearance.get("figure", "standard")) == "classic":
		_apply_classic()
	# RC29: mat khong co mui (faceless / mat na tron)
	if str(appearance.get("face_style", "normal")) in ["blank", "mask"]:
		for n: Node in (rig["Head"] as Node3D).get_children():
			if n is MeshInstance3D and str(n.name).begins_with("Nose"):
				(n as MeshInstance3D).visible = false


## V0.8: chi tiet trang phuc theo shirt_style (co ao, tui, khoa keo, mu ao, nut ao) + that lung.
func _build_clothes(spine: Node3D, style: String, shirt: String, pants: String) -> void:
	var dark: String = "#" + Color(shirt).darkened(0.18).to_html(false)
	var light: String = "#" + Color(shirt).lightened(0.2).to_html(false)
	var hips: Node3D = rig["Hips"]
	# Keep the belt visible only on a tucked shirt, not on a hoodie/jacket.
	if style == "shirt_tie":
		_box(hips, "Belt", Vector3(0.635, 0.06, 0.335), Vector3(0, 0.0, 0), "#2b2320", 0.015)
		_box(hips, "Buckle", Vector3(0.07, 0.05, 0.02), Vector3(0, 0.0, -0.17), "#d9b44a")
	match style:
		"tshirt":
			_box(spine, "Collar", Vector3(0.30, 0.05, 0.36), Vector3(0, 0.62, 0), dark, 0.02)
			_box(spine, "Hem", Vector3(0.63, 0.04, 0.33), Vector3(0, -0.07, 0), dark, 0.015)
		"hoodie":
			_box(spine, "Hood", Vector3(0.50, 0.24, 0.16), Vector3(0, 0.58, 0.15), dark, 0.06)
			_box(spine, "Pocket", Vector3(0.40, 0.16, 0.03), Vector3(0, 0.08, -0.165), "#" + Color(shirt).darkened(0.07).to_html(false), 0.012)
			for pocket_side: float in [-1.0, 1.0]:
				var edge: MeshInstance3D = _box(spine, "PocketEdge", Vector3(0.013, 0.12, 0.008), Vector3(pocket_side * 0.155, 0.09, -0.186), dark)
				edge.rotation.z = pocket_side * 0.42
			_box(spine, "HoodLining", Vector3(0.39, 0.065, 0.13), Vector3(0, 0.687, 0.17), light, 0.025)
			for sxd: float in [-0.06, 0.06]:
				_box(spine, "String", Vector3(0.018, 0.16, 0.018), Vector3(sxd, 0.50, -0.168), "#f4f1e8")
			_box(spine, "Hem", Vector3(0.64, 0.06, 0.34), Vector3(0, -0.07, 0), dark, 0.02)
		"jacket":
			_box(spine, "Inner", Vector3(0.14, 0.66, 0.02), Vector3(0, 0.28, -0.162), "#f4f1e8")
			_box(spine, "Zip", Vector3(0.015, 0.66, 0.012), Vector3(0.08, 0.28, -0.17), "#9aa4ad")
			_box(spine, "ZipPull", Vector3(0.028, 0.062, 0.018), Vector3(0.08, 0.40, -0.184), "#c3cad0", 0.006)
			_box(spine, "JacketHem", Vector3(0.63, 0.045, 0.33), Vector3(0, -0.07, 0), dark, 0.014)
			for sxc: float in [-1.0, 1.0]:
				var lap: MeshInstance3D = _box(spine, "Lapel", Vector3(0.12, 0.22, 0.03), Vector3(sxc * 0.1, 0.52, -0.168), dark, 0.012)
				lap.rotation.z = sxc * 0.35
				_box(spine, "JPocket", Vector3(0.13, 0.03, 0.02), Vector3(sxc * 0.19, 0.12, -0.168), dark)
			_box(spine, "Collar", Vector3(0.40, 0.08, 0.36), Vector3(0, 0.63, 0.01), dark, 0.025)
		"shirt_tie":
			for sxw: float in [-1.0, 1.0]:
				var wing: MeshInstance3D = _box(spine, "CollarWing", Vector3(0.11, 0.07, 0.025), Vector3(sxw * 0.07, 0.6, -0.17), "#ffffff")
				wing.rotation.z = -sxw * 0.5
			for bi: int in range(4):
				_box(spine, "Button", Vector3(0.022, 0.022, 0.01), Vector3(0, 0.45 - bi * 0.13, -0.166), dark)
			_box(spine, "ShirtPocket", Vector3(0.12, 0.12, 0.012), Vector3(-0.17, 0.42, -0.166), dark)

		"polo", "school_uniform", "athletic", "hero", "robe", "apron":
			var accent: String = "#f4e4ac" if style in ["hero", "robe"] else light
			if style == "polo" or style == "school_uniform":
				_box(spine, "PoloCollar", Vector3(0.32, 0.065, 0.34), Vector3(0, 0.61, 0), "#f1eee4", 0.015)
				_box(spine, "Placket", Vector3(0.09, 0.23, 0.025), Vector3(0, 0.48, -0.17), dark)
				for i: int in range(3):
					_box(spine, "PoloButton%d" % i, Vector3(0.025, 0.025, 0.014), Vector3(0, 0.55-i*0.07, -0.188), "#f1eee4")
				if style == "school_uniform":
					_box(spine, "SchoolBadge", Vector3(0.105, 0.11, 0.022), Vector3(-0.19, 0.41, -0.18), "#b88a35", 0.008)
					_box(spine, "SchoolTie", Vector3(0.075, 0.30, 0.026), Vector3(0, 0.37, -0.191), "#9e3043", 0.008)
			elif style == "apron":
				_box(spine, "ApronBib", Vector3(0.40, 0.44, 0.03), Vector3(0, 0.34, -0.18), "#e7dfc6", 0.018)
				_box(spine, "ApronPocket", Vector3(0.30, 0.14, 0.025), Vector3(0, 0.14, -0.208), "#a56542", 0.015)
				_box(spine, "ApronBelt", Vector3(0.64, 0.065, 0.35), Vector3(0, 0.07, 0), "#a56542", 0.015)
			elif style == "athletic":
				for sx: float in [-1.0, 1.0]:
					_box(spine, "SportStripe", Vector3(0.07, 0.62, 0.024), Vector3(sx*0.23, 0.28, -0.17), "#f2f0e8", 0.008)
				_box(spine, "SportBand", Vector3(0.30, 0.06, 0.35), Vector3(0, 0.62, 0), dark)
			elif style == "hero":
				_box(spine, "HeroChestPlate", Vector3(0.46, 0.40, 0.065), Vector3(0, 0.37, -0.18), dark, 0.055)
				var crest: MeshInstance3D = _box(spine, "HeroCrest", Vector3(0.16, 0.16, 0.03), Vector3(0, 0.38, -0.235), accent, 0.012)
				crest.rotation.z = PI/4.0
				_box(spine, "HeroBelt", Vector3(0.65, 0.085, 0.35), Vector3(0, -0.025, 0), accent, 0.02)
			elif style == "robe":
				for sx: float in [-1.0, 1.0]:
					var trim: MeshInstance3D = _box(spine, "RobeTrim", Vector3(0.055, 0.62, 0.03), Vector3(sx*0.14, 0.28, -0.175), accent, 0.008)
					trim.rotation.z = sx*0.16
				_box(spine, "RobeSash", Vector3(0.65, 0.10, 0.35), Vector3(0, 0.03, 0), dark, 0.02)


func _resize_meshes(parent: Node3D, factor: Vector3) -> void:
	for child: Node in parent.get_children():
		if child is MeshInstance3D:
			var mesh: MeshInstance3D = child as MeshInstance3D
			mesh.position *= factor
			mesh.scale *= factor


func _apply_body_profile() -> void:
	var kind: String = str(appearance.get("body_type", "standard"))
	if kind == "standard":
		return
	var profile: Dictionary = Wardrobe.profile(kind)
	var torso: Vector3 = profile["torso"]
	_resize_meshes(rig["Spine"], torso)
	_resize_meshes(rig["Chest"], torso)
	_resize_meshes(rig["Hips"], torso)
	var arm: float = float(profile["arm"])
	var leg: float = float(profile["leg"])
	var head_width: float = float(profile["head"])
	(rig["Head"] as Node3D).scale = Vector3(head_width, 1.0, head_width)
	for side: String in ["L", "R"]:
		var sx: float = -1.0 if side == "L" else 1.0
		(rig["Shoulder"+side] as Node3D).position.x = sx*float(profile["shoulder"])
		(rig["Thigh"+side] as Node3D).position.x = sx*float(profile["hip"])
		_resize_meshes(rig["UpperArm"+side], Vector3(arm, 1, arm))
		_resize_meshes(rig["Forearm"+side], Vector3(arm, 1, arm))
		_resize_meshes(rig["Thigh"+side], Vector3(leg, 1, leg))
		_resize_meshes(rig["Shin"+side], Vector3(leg, 1, leg))
	if kind == "lanky":
		# RC29: tay dai bat thuong (quai vat cao gay): keo dai canh tay + cang tay
		for side2: String in ["L", "R"]:
			_resize_meshes(rig["UpperArm" + side2], Vector3(1, LANKY_ARM, 1))
			_resize_meshes(rig["Forearm" + side2], Vector3(1, LANKY_ARM, 1))
			(rig["Forearm" + side2] as Node3D).position.y *= LANKY_ARM
			(rig["Hand" + side2] as Node3D).position.y *= LANKY_ARM
	if kind == "muscular" and str(appearance.get("shirt_style", "tshirt")) == "tshirt":
		var spine: Node3D = rig["Spine"]
		var shirt: String = str(appearance.get("shirt", "#3d75c5"))
		for sx: float in [-1.0, 1.0]:
			_box(spine, "Pectoral", Vector3(0.37, 0.22, 0.115), Vector3(sx*0.20, 0.45, -0.23), shirt, 0.055)
			for i: int in range(2):
				_box(spine, "Abdominal", Vector3(0.18, 0.115, 0.06), Vector3(sx*0.105, 0.25-i*0.12, -0.215), shirt, 0.025)


func _build_hair(head: Node3D, style: String, color: String) -> void:
	if style == "bald":
		return
	var h: Node3D = Node3D.new()
	h.name = "Hair"
	head.add_child(h)
	var shade: String = "#" + Color(color).darkened(0.12).to_html(false)
	var highlight: String = "#" + Color(color).lightened(0.09).to_html(false)
	var c2: String = str(appearance.get("hair_color2", ""))
	if c2.is_valid_html_color() and c2 != "":
		highlight = c2
	if style == "buzz":
		_box(h, "BuzzTop", Vector3(0.52, 0.05, 0.52), Vector3(0, 0.515, 0), color, 0.02)
		_box(h, "BuzzBack", Vector3(0.515, 0.22, 0.035), Vector3(0, 0.39, 0.252), shade, 0.012)
		for sxb: float in [-1.0, 1.0]:
			_box(h, "BuzzSide", Vector3(0.03, 0.12, 0.36), Vector3(sxb * 0.255, 0.44, 0.06), shade, 0.01)
		return
	_box(h, "HairTop", Vector3(0.55, 0.14, 0.55), Vector3(0, 0.52, 0), color, 0.065)
	_box(h, "HairBack", Vector3(0.52, 0.30, 0.09), Vector3(0, 0.38, 0.25), shade, 0.035)
	for sx: float in [-1.0, 1.0]:
		_box(h, "HairSide", Vector3(0.068, 0.16, 0.40), Vector3(sx * 0.261, 0.42, 0.04), color, 0.027)
	# Sculpted locks with asymmetry; no flat fringe across the eyes.
	for i: int in range(4):
		var lock: MeshInstance3D = _box(h, "FringeLock%d" % i, Vector3(0.145, 0.105, 0.15), Vector3(-0.19 + i * 0.12, 0.468 + i * 0.009, -0.235), highlight if i == 1 else color, 0.042)
		lock.rotation.z = -0.17 if style == "short" else 0.06 * (i - 1)
	match style:
		"short":
			var sweep: MeshInstance3D = _box(h, "SweptTop", Vector3(0.37, 0.095, 0.34), Vector3(-0.075, 0.60, -0.035), color, 0.043)
			sweep.rotation.z = -0.10
		"long":
			_box(h, "HairLongBack", Vector3(0.55, 0.54, 0.13), Vector3(0, 0.23, 0.27), shade, 0.055)
			for sx: float in [-1.0, 1.0]:
				var side_lock: MeshInstance3D = _box(h, "HairLongSide", Vector3(0.095, 0.48, 0.25), Vector3(sx * 0.275, 0.225, 0.055), color, 0.04)
				side_lock.rotation.z = sx * 0.06
				_box(h, "HairStrand", Vector3(0.035, 0.34, 0.075), Vector3(sx * 0.31, 0.25, 0.09), highlight, 0.015)
		"ponytail":
			_box(h, "HairTie", Vector3(0.15, 0.12, 0.08), Vector3(0, 0.40, 0.32), "#d6a152", 0.025)
			var pt: MeshInstance3D = _box(h, "Ponytail", Vector3(0.18, 0.37, 0.17), Vector3(0, 0.26, 0.39), color, 0.065)
			pt.rotation.x = -0.35
			_box(h, "PonytailTip", Vector3(0.13, 0.15, 0.14), Vector3(0, 0.04, 0.46), shade, 0.055)
		"bun":
			_box(h, "Bun", Vector3(0.24, 0.20, 0.25), Vector3(0, 0.62, 0.13), color, 0.09)
			_box(h, "BunBand", Vector3(0.19, 0.032, 0.20), Vector3(0, 0.565, 0.13), shade, 0.013)
		"spiky":
			for i: int in range(5):
				var sp: MeshInstance3D = _box(h, "Spike%d" % i, Vector3(0.13, 0.15 + 0.025 * (2 - absi(i - 2)), 0.18), Vector3(-0.20 + i * 0.10, 0.62, 0.035 if i % 2 == 1 else -0.055), highlight if i == 2 else color, 0.048)
				sp.rotation.z = (i - 2) * -0.22
		# ---------------- RC23 hair catalogue (blocky, procedural)
		"side_part":
			var sw: MeshInstance3D = _box(h, "SideSweep", Vector3(0.44, 0.11, 0.40), Vector3(0.05, 0.60, -0.03), color, 0.05)
			sw.rotation.z = 0.16
			var fr: MeshInstance3D = _box(h, "SideFringe", Vector3(0.30, 0.13, 0.10), Vector3(0.10, 0.50, -0.25), highlight, 0.04)
			fr.rotation.z = 0.32
		"curly":
			for i: int in range(12):
				var a: float = float(i) / 12.0 * TAU
				_box(h, "Curl%d" % i, Vector3(0.15, 0.15, 0.15), Vector3(cos(a) * 0.22, 0.56 + 0.03 * sin(a * 3.0), sin(a) * 0.22), highlight if i % 3 == 0 else color, 0.07)
			_box(h, "CurlCrown", Vector3(0.30, 0.14, 0.30), Vector3(0, 0.64, 0.0), color, 0.07)
		"afro":
			_box(h, "AfroBall", Vector3(0.78, 0.50, 0.74), Vector3(0, 0.64, 0.06), color, 0.18)
			_box(h, "AfroSides", Vector3(0.72, 0.28, 0.60), Vector3(0, 0.40, 0.10), shade, 0.12)
		"mohawk":
			for i: int in range(5):
				var mh: MeshInstance3D = _box(h, "Mohawk%d" % i, Vector3(0.09, 0.22 - absi(i - 2) * 0.03, 0.12), Vector3(0, 0.66, -0.20 + i * 0.10), highlight if i == 2 else color, 0.03)
				mh.rotation.x = (i - 2) * 0.18
		"bob":
			_box(h, "BobBack", Vector3(0.58, 0.40, 0.14), Vector3(0, 0.30, 0.25), shade, 0.06)
			for sxo: float in [-1.0, 1.0]:
				_box(h, "BobSide", Vector3(0.10, 0.40, 0.44), Vector3(sxo * 0.29, 0.30, 0.0), color, 0.05)
			_box(h, "BobBangs", Vector3(0.52, 0.10, 0.08), Vector3(0, 0.475, -0.25), color, 0.03)
		"twin_tails", "pigtails", "space_buns":
			for sxt: float in [-1.0, 1.0]:
				if style == "space_buns":
					_box(h, "SpaceBun", Vector3(0.20, 0.20, 0.20), Vector3(sxt * 0.20, 0.64, 0.05), color, 0.09)
					continue
				_box(h, "TailTie", Vector3(0.08, 0.08, 0.08), Vector3(sxt * 0.30, 0.46, 0.10), str(appearance.get("accent", "#e0457b")), 0.02)
				var tl: float = 0.55 if style == "twin_tails" else 0.22
				var tail: MeshInstance3D = _box(h, "Tail", Vector3(0.15, tl, 0.15), Vector3(sxt * 0.36, 0.46 - tl * 0.5, 0.12), color, 0.06)
				tail.rotation.z = sxt * 0.12
				_box(h, "TailTip", Vector3(0.11, 0.10, 0.11), Vector3(sxt * (0.36 + tl * 0.06), 0.42 - tl, 0.12), highlight, 0.04)
		"braids":
			_box(h, "BraidBack", Vector3(0.52, 0.30, 0.10), Vector3(0, 0.30, 0.26), shade, 0.04)
			for sxr: float in [-1.0, 1.0]:
				for k: int in range(5):
					_box(h, "Braid", Vector3(0.10, 0.10, 0.10), Vector3(sxr * 0.24, 0.20 - k * 0.09, -0.10 - k * 0.012), highlight if k % 2 == 0 else color, 0.04)
		"anime_long", "hime", "wavy":
			var depth: float = 0.70 if style != "hime" else 0.62
			_box(h, "LongBack", Vector3(0.58, depth, 0.14), Vector3(0, 0.50 - depth * 0.5, 0.27), shade, 0.06)
			for sxl: float in [-1.0, 1.0]:
				var segs: int = 4
				for k2: int in range(segs):
					var off: float = 0.025 * sin(float(k2) * 1.7) if style == "wavy" else 0.0
					_box(h, "LongSide", Vector3(0.10, 0.17, 0.22), Vector3(sxl * (0.285 + off), 0.40 - k2 * 0.15, -0.02 + k2 * 0.02), color if k2 % 2 == 0 else highlight, 0.04)
			if style == "hime":
				_box(h, "HimeBangs", Vector3(0.54, 0.11, 0.08), Vector3(0, 0.47, -0.25), color, 0.02)
				for sxh: float in [-1.0, 1.0]:
					_box(h, "HimeLock", Vector3(0.09, 0.42, 0.08), Vector3(sxh * 0.215, 0.27, -0.25), color, 0.02)
			else:
				for i3: int in range(3):
					var bl: MeshInstance3D = _box(h, "AnimeBang%d" % i3, Vector3(0.12, 0.18, 0.08), Vector3(-0.14 + i3 * 0.14, 0.45, -0.255), highlight if i3 == 1 else color, 0.03)
					bl.rotation.z = (i3 - 1) * 0.25
		"messy":
			for i4: int in range(7):
				var mt: MeshInstance3D = _box(h, "Tuft%d" % i4, Vector3(0.14, 0.12, 0.14), Vector3(-0.22 + i4 * 0.075, 0.60 + 0.03 * ((i4 * 7) % 3), -0.10 + 0.05 * ((i4 * 5) % 4)), highlight if i4 % 3 == 0 else color, 0.05)
				mt.rotation = Vector3(0.2 * ((i4 % 3) - 1), 0.3 * i4, 0.25 * ((i4 % 2) * 2 - 1))
		"slick_back":
			_box(h, "SlickTop", Vector3(0.53, 0.09, 0.56), Vector3(0, 0.575, 0.02), highlight, 0.04)
			_box(h, "SlickBack", Vector3(0.53, 0.16, 0.12), Vector3(0, 0.50, 0.28), color, 0.04)
		"anime_spiky":
			for i5: int in range(7):
				var as_: MeshInstance3D = _box(h, "BigSpike%d" % i5, Vector3(0.12, 0.30, 0.14), Vector3(-0.27 + i5 * 0.09, 0.66, 0.06 + 0.06 * (i5 % 2)), highlight if i5 == 3 else color, 0.04)
				as_.rotation = Vector3(-0.35, 0, (i5 - 3) * -0.32)
			for i6: int in range(3):
				var fb: MeshInstance3D = _box(h, "SpikeBang%d" % i6, Vector3(0.10, 0.20, 0.07), Vector3(-0.12 + i6 * 0.12, 0.46, -0.26), color, 0.03)
				fb.rotation.z = (i6 - 1) * 0.4
		"emo":
			var em: MeshInstance3D = _box(h, "EmoFringe", Vector3(0.36, 0.26, 0.08), Vector3(-0.08, 0.43, -0.26), color, 0.03)
			em.rotation.z = -0.28
			_box(h, "EmoBack", Vector3(0.55, 0.36, 0.12), Vector3(0, 0.32, 0.26), shade, 0.05)
		"long_ponytail":
			_box(h, "LPTie", Vector3(0.14, 0.11, 0.08), Vector3(0, 0.50, 0.31), str(appearance.get("accent", "#e0457b")), 0.02)
			for k3: int in range(4):
				_box(h, "LPTail", Vector3(0.16 - k3 * 0.015, 0.20, 0.15), Vector3(0, 0.40 - k3 * 0.17, 0.36 + k3 * 0.02), color if k3 % 2 == 0 else highlight, 0.06)


func _build_accessory(kind: String, shirt: String) -> void:
	var head: Node3D = rig["Head"]
	var chest: Node3D = rig["Chest"]
	match kind:
		"glasses":
			var g: Node3D = Node3D.new()
			g.name = "Glasses"
			rig["Face"].add_child(g)
			for sx: float in [-1.0, 1.0]:
				var r: MeshInstance3D = MeshInstance3D.new()
				r.name = "Lens"
				var tm: TorusMesh = TorusMesh.new()
				# V0.5: trong kinh lon hon mat to nhat (ngac nhien x1.2 = ban kinh ~0.072 m) de mat khong tran ra ngoai gong
				tm.inner_radius = 0.084
				tm.outer_radius = 0.099
				r.mesh = tm
				r.rotation = Vector3(PI / 2.0, 0, 0)
				r.scale = Vector3(0.93, 1.0, 1.0)
				r.position = Vector3(sx * 0.0985, 0.033, -0.014)
				r.material_override = _mat("#20232b")
				g.add_child(r)
			_box(g, "Bridge", Vector3(0.03, 0.014, 0.014), Vector3(0, 0.05, -0.014), "#20232b")
		"cap":
			_box(head, "CapTop", Vector3(0.56, 0.12, 0.56), Vector3(0, 0.55, 0), "#d33a3a")
			_box(head, "CapVisor", Vector3(0.46, 0.03, 0.22), Vector3(0, 0.50, -0.34), "#d33a3a")
		"beanie":
			_box(head, "Beanie", Vector3(0.58, 0.20, 0.58), Vector3(0, 0.56, 0), "#22252e")
		"tophat":
			var cyl: MeshInstance3D = MeshInstance3D.new()
			cyl.name = "TopHat"
			var cm: CylinderMesh = CylinderMesh.new()
			cm.top_radius = 0.20
			cm.bottom_radius = 0.19
			cm.height = 0.34
			cyl.mesh = cm
			cyl.position = Vector3(0, 0.70, 0)
			cyl.material_override = _mat("#7b2fd6")
			head.add_child(cyl)
			var brim: MeshInstance3D = MeshInstance3D.new()
			brim.name = "Brim"
			var bm: CylinderMesh = CylinderMesh.new()
			bm.top_radius = 0.32
			bm.bottom_radius = 0.32
			bm.height = 0.03
			brim.mesh = bm
			brim.position = Vector3(0, 0.53, 0)
			brim.material_override = _mat("#7b2fd6")
			head.add_child(brim)
		"bowtie":
			for sx: float in [-1.0, 1.0]:
				var w: MeshInstance3D = MeshInstance3D.new()
				w.name = "BowWing"
				var pm: PrismMesh = PrismMesh.new()
				pm.size = Vector3(0.12, 0.10, 0.04)
				w.mesh = pm
				w.rotation.z = sx * PI / 2.0
				w.position = Vector3(sx * 0.06, 0.28, -0.18)
				w.material_override = _mat("#e01b24")
				chest.add_child(w)
		"tie":
			_box(chest, "Tie", Vector3(0.08, 0.40, 0.02), Vector3(0, 0.08, -0.17), "#151515")
		"backpack":
			_box(chest, "Backpack", Vector3(0.48, 0.50, 0.18), Vector3(0, 0.04, 0.26), "#2c6bd6", 0.065)
			_box(chest, "BackpackPocket", Vector3(0.34, 0.21, 0.055), Vector3(0, -0.065, 0.36), "#2352a0", 0.024)
			for strap_side: float in [-1.0, 1.0]:
				_box(chest, "PackStrap", Vector3(0.055, 0.44, 0.025), Vector3(strap_side * 0.19, 0.065, -0.17), "#2352a0", 0.012)
		"badge":
			_box(chest, "Badge", Vector3(0.10, 0.12, 0.02), Vector3(-0.17, 0.18, -0.17), "#f7c873")
		"cape":
			# Short rigid segmented cape; attached to torso, no cloth simulation.
			var cape: MeshInstance3D = _box(chest, "Cape", Vector3(0.57, 0.67, 0.045), Vector3(0, -0.08, 0.235), "#9d304b", 0.025)
			cape.rotation.x = -0.13
			_box(chest, "CapeClasp", Vector3(0.47, 0.055, 0.09), Vector3(0, 0.26, 0.19), "#d6ad5b", 0.012)
		"scarf":
			_box(rig["Neck"], "ScarfLoop", Vector3(0.29, 0.095, 0.27), Vector3(0, -0.025, 0), "#a84939", 0.028)
			_box(chest, "ScarfEnd", Vector3(0.12, 0.29, 0.04), Vector3(0.12, 0.14, -0.19), "#a84939", 0.012)
		"helmet":
			_box(head, "HelmetCrown", Vector3(0.58, 0.22, 0.58), Vector3(0, 0.53, 0), "#565e70", 0.065)
			for sx: float in [-1.0, 1.0]:
				_box(head, "HelmetSide", Vector3(0.07, 0.24, 0.31), Vector3(sx*0.28, 0.34, 0.08), "#565e70", 0.02)
		_:
			if not _build_accessory_rc29(kind, shirt):
				_build_accessory_rc23(kind, shirt)


## RC23 accessories. Colours: appearance.accent where it makes sense, else a fixed palette.
func _build_accessory_rc23(kind: String, shirt: String) -> void:
	var head: Node3D = rig["Head"]
	var chest: Node3D = rig["Chest"]
	var face: Node3D = rig["Face"]
	var accent: String = str(appearance.get("accent", "#e0457b"))
	if not accent.is_valid_html_color():
		accent = "#e0457b"
	var gold: String = "#e8b93c"
	match kind:
		"headphones":
			_box(head, "PhonesBand", Vector3(0.60, 0.05, 0.08), Vector3(0, 0.60, 0.0), "#1d1f26", 0.02)
			for sx: float in [-1.0, 1.0]:
				_box(head, "PhonesStem", Vector3(0.04, 0.22, 0.06), Vector3(sx * 0.30, 0.47, 0.0), "#1d1f26", 0.01)
				_box(head, "PhonesCup", Vector3(0.09, 0.17, 0.17), Vector3(sx * 0.305, 0.27, 0.02), accent, 0.04)
		"headset_mic":
			_box(head, "MicBand", Vector3(0.60, 0.04, 0.06), Vector3(0, 0.60, 0.0), "#2a2d35", 0.015)
			_box(head, "MicCup", Vector3(0.08, 0.14, 0.14), Vector3(0.30, 0.27, 0.02), "#2a2d35", 0.03)
			var boom: MeshInstance3D = _box(head, "MicBoom", Vector3(0.02, 0.02, 0.22), Vector3(0.24, 0.17, -0.12), "#2a2d35")
			boom.rotation.y = 0.5
			_box(head, "MicTip", Vector3(0.045, 0.045, 0.045), Vector3(0.17, 0.16, -0.25), "#c33", 0.015)
		"crown":
			_box(head, "CrownBand", Vector3(0.46, 0.09, 0.46), Vector3(0, 0.62, 0), gold, 0.02)
			for i: int in range(8):
				var a: float = float(i) / 8.0 * TAU
				var pt: MeshInstance3D = _box(head, "CrownPoint", Vector3(0.07, 0.10, 0.07), Vector3(cos(a) * 0.21, 0.71, sin(a) * 0.21), gold, 0.01)
				pt.rotation.y = a
			_box(head, "CrownGem", Vector3(0.06, 0.06, 0.02), Vector3(0, 0.62, -0.235), "#d62a5f", 0.01)
		"hair_bow":
			for sx: float in [-1.0, 1.0]:
				var w: MeshInstance3D = _box(head, "BowLoop", Vector3(0.16, 0.13, 0.06), Vector3(0.14 + sx * 0.09, 0.62, 0.08), accent, 0.04)
				w.rotation.z = sx * 0.35
			_box(head, "BowKnot", Vector3(0.06, 0.07, 0.07), Vector3(0.14, 0.62, 0.08), "#" + Color(accent).darkened(0.25).to_html(false), 0.02)
		"cat_ears", "bunny_ears":
			for sx: float in [-1.0, 1.0]:
				if kind == "cat_ears":
					var ear: MeshInstance3D = _box(head, "CatEar", Vector3(0.14, 0.16, 0.06), Vector3(sx * 0.17, 0.62, 0.02), accent, 0.02)
					ear.rotation.z = sx * -0.3
					_box(head, "CatEarIn", Vector3(0.07, 0.09, 0.01), Vector3(sx * 0.17, 0.61, -0.015), "#f7b6c8")
				else:
					var be: MeshInstance3D = _box(head, "BunnyEar", Vector3(0.09, 0.34, 0.06), Vector3(sx * 0.12, 0.74, 0.03), "#f4f1ec", 0.03)
					be.rotation.z = sx * -0.12
					_box(head, "BunnyEarIn", Vector3(0.045, 0.25, 0.01), Vector3(sx * 0.12, 0.74, -0.005), "#f7b6c8")
		"goggles":
			_box(head, "GoggleStrap", Vector3(0.54, 0.06, 0.54), Vector3(0, 0.50, 0), "#2b2b2b", 0.02)
			for sx: float in [-1.0, 1.0]:
				_box(head, "GoggleLens", Vector3(0.15, 0.11, 0.06), Vector3(sx * 0.10, 0.52, -0.27), "#9fd3e6", 0.03)
		"beret":
			var br: MeshInstance3D = _box(head, "Beret", Vector3(0.58, 0.09, 0.56), Vector3(0.04, 0.60, 0.0), accent, 0.04)
			br.rotation.z = -0.14
			_box(head, "BeretTip", Vector3(0.04, 0.05, 0.04), Vector3(0.04, 0.66, 0), accent)
		"cowboy_hat":
			_box(head, "CowboyBrim", Vector3(0.86, 0.035, 0.74), Vector3(0, 0.56, 0), "#8a5a2b", 0.015)
			_box(head, "CowboyCrown", Vector3(0.42, 0.20, 0.40), Vector3(0, 0.67, 0), "#8a5a2b", 0.05)
			_box(head, "CowboyBand", Vector3(0.43, 0.04, 0.41), Vector3(0, 0.60, 0), "#3b2512")
		"chef_hat":
			_box(head, "ChefBand", Vector3(0.54, 0.10, 0.54), Vector3(0, 0.56, 0), "#ffffff", 0.02)
			_box(head, "ChefPuff", Vector3(0.62, 0.26, 0.60), Vector3(0, 0.74, 0), "#f7f7f7", 0.12)
		"police_cap":
			_box(head, "PoliceTop", Vector3(0.60, 0.10, 0.60), Vector3(0, 0.60, 0), "#1f2a44", 0.03)
			_box(head, "PoliceBand", Vector3(0.54, 0.07, 0.54), Vector3(0, 0.54, 0), "#111522", 0.02)
			_box(head, "PoliceVisor", Vector3(0.44, 0.025, 0.18), Vector3(0, 0.51, -0.32), "#0c0f18", 0.01)
			_box(head, "PoliceBadge", Vector3(0.07, 0.07, 0.02), Vector3(0, 0.58, -0.30), gold, 0.01)
		"sunglasses":
			for sx: float in [-1.0, 1.0]:
				_box(face, "Shade", Vector3(0.17, 0.09, 0.02), Vector3(sx * 0.10, 0.04, -0.018), "#0e1014", 0.02)
			_box(face, "ShadeBridge", Vector3(0.05, 0.02, 0.015), Vector3(0, 0.06, -0.018), "#0e1014")
		"earrings":
			for sx: float in [-1.0, 1.0]:
				_box(head, "Earring", Vector3(0.03, 0.05, 0.03), Vector3(sx * 0.28, 0.13, 0.02), gold, 0.01)
		"necklace", "gold_chain":
			var col: String = gold if kind == "gold_chain" else "#f0e6da"
			for i2: int in range(7):
				var a2: float = lerpf(-1.1, 1.1, float(i2) / 6.0)
				_box(chest, "Bead", Vector3(0.035, 0.035, 0.03), Vector3(sin(a2) * 0.14, 0.30 - cos(a2) * 0.10, -0.168), col, 0.01)
			if kind == "gold_chain":
				_box(chest, "Pendant", Vector3(0.07, 0.08, 0.02), Vector3(0, 0.18, -0.175), gold, 0.01)
		"watch":
			_box(rig["ForearmL"], "WatchBand", Vector3(0.27, 0.05, 0.29), Vector3(0, -0.17, 0), "#2a2a2a", 0.01)
			_box(rig["ForearmL"], "WatchFace", Vector3(0.10, 0.06, 0.03), Vector3(0, -0.17, -0.15), "#d8e4ea", 0.01)
		"flower_clip", "star_clip":
			var fc: String = "#ffd23f" if kind == "star_clip" else accent
			for i3: int in range(5):
				var a3: float = float(i3) / 5.0 * TAU
				_box(head, "Petal", Vector3(0.05, 0.05, 0.03), Vector3(-0.20 + cos(a3) * 0.04, 0.55 + sin(a3) * 0.04, -0.20), fc, 0.015)
			_box(head, "PetalCore", Vector3(0.04, 0.04, 0.035), Vector3(-0.20, 0.55, -0.205), "#fff6c9" if kind == "flower_clip" else "#ffb000", 0.01)
		"halo":
			var ring: MeshInstance3D = MeshInstance3D.new()
			ring.name = "Halo"
			var tm: TorusMesh = TorusMesh.new()
			tm.inner_radius = 0.16
			tm.outer_radius = 0.20
			ring.mesh = tm
			ring.position = Vector3(0, 0.72, 0)
			ring.material_override = _mat("#ffe680")
			head.add_child(ring)
		"horns":
			for sx: float in [-1.0, 1.0]:
				var hn: MeshInstance3D = _box(head, "Horn", Vector3(0.07, 0.18, 0.07), Vector3(sx * 0.16, 0.66, -0.02), "#5a1b1b", 0.02)
				hn.rotation.z = sx * -0.35
		"headband":
			_box(head, "Headband", Vector3(0.54, 0.05, 0.54), Vector3(0, 0.50, 0), accent, 0.02)
		"bandana":
			_box(head, "Bandana", Vector3(0.55, 0.12, 0.55), Vector3(0, 0.53, 0), accent, 0.03)
			_box(head, "BandanaKnot", Vector3(0.10, 0.12, 0.06), Vector3(0.08, 0.47, 0.29), accent, 0.02)
		"face_mask":
			_box(face, "Mask", Vector3(0.30, 0.15, 0.02), Vector3(0, -0.11, -0.018), "#e9eef2", 0.03)
		"wings":
			for sx: float in [-1.0, 1.0]:
				var wg: MeshInstance3D = _box(chest, "Wing", Vector3(0.42, 0.36, 0.03), Vector3(sx * 0.26, 0.10, 0.24), "#f5f7ff", 0.08)
				wg.rotation = Vector3(0.0, sx * 0.4, sx * -0.3)


## RC23 outfits on top of the base torso (spine local; torso box 0.62 x 0.72 x 0.32 centred y 0.27).
func _build_outfit_rc23(spine: Node3D, style: String, shirt: String, pants: String) -> void:
	var dark: String = "#" + Color(shirt).darkened(0.2).to_html(false)
	var light: String = "#" + Color(shirt).lightened(0.25).to_html(false)
	var accent: String = str(appearance.get("accent", "#e0457b"))
	if not accent.is_valid_html_color():
		accent = "#e0457b"
	var hips: Node3D = rig["Hips"]
	match style:
		"suit", "police", "doctor":
			var inner: String = "#ffffff" if style != "police" else "#d8dde6"
			_box(spine, "SuitShirt", Vector3(0.20, 0.50, 0.02), Vector3(0, 0.38, -0.163), inner)
			_box(spine, "SuitTie", Vector3(0.07, 0.36, 0.02), Vector3(0, 0.36, -0.175), accent if style == "suit" else "#1b1f2e")
			for sx: float in [-1.0, 1.0]:
				var lap: MeshInstance3D = _box(spine, "SuitLapel", Vector3(0.13, 0.30, 0.03), Vector3(sx * 0.12, 0.47, -0.17), dark, 0.01)
				lap.rotation.z = sx * 0.30
			for bi: int in range(2):
				_box(spine, "SuitButton", Vector3(0.03, 0.03, 0.015), Vector3(0.0, 0.10 + bi * 0.10, -0.168), dark)
			if style == "police":
				_box(spine, "PoliceBadgeChest", Vector3(0.09, 0.10, 0.02), Vector3(-0.17, 0.44, -0.175), "#e8b93c", 0.01)
				_box(spine, "PoliceBelt", Vector3(0.65, 0.08, 0.35), Vector3(0, -0.04, 0), "#111522", 0.015)
			if style == "doctor":
				_box(spine, "CoatLong", Vector3(0.64, 0.30, 0.34), Vector3(0, -0.20, 0), "#f4f6f8", 0.02)
				_box(spine, "Stetho", Vector3(0.26, 0.03, 0.03), Vector3(0, 0.56, -0.175), "#3b4450")
				_box(spine, "StethoEnd", Vector3(0.05, 0.05, 0.03), Vector3(0.09, 0.30, -0.18), "#9aa3ad", 0.01)
		"dress":
			_box(spine, "DressWaist", Vector3(0.64, 0.06, 0.34), Vector3(0, 0.02, 0), accent, 0.015)
		"overalls":
			_box(spine, "OverallBib", Vector3(0.36, 0.34, 0.03), Vector3(0, 0.20, -0.172), pants, 0.015)
			_box(spine, "OverallPocket", Vector3(0.16, 0.10, 0.02), Vector3(0, 0.24, -0.19), "#" + Color(pants).darkened(0.15).to_html(false))
			for sx: float in [-1.0, 1.0]:
				_box(spine, "OverallStrap", Vector3(0.06, 0.34, 0.02), Vector3(sx * 0.15, 0.48, -0.172), pants)
				_box(spine, "OverallButton", Vector3(0.035, 0.035, 0.015), Vector3(sx * 0.15, 0.36, -0.186), "#e8b93c")
		"vest", "cardigan":
			for sx: float in [-1.0, 1.0]:
				_box(spine, "VestPanel", Vector3(0.22, 0.62, 0.03), Vector3(sx * 0.20, 0.28, -0.172), dark if style == "vest" else light, 0.012)
			_box(spine, "VestInner", Vector3(0.16, 0.62, 0.02), Vector3(0, 0.28, -0.164), "#f4f1e8")
			if style == "cardigan":
				for bi2: int in range(4):
					_box(spine, "CardButton", Vector3(0.025, 0.025, 0.015), Vector3(0.10, 0.50 - bi2 * 0.13, -0.19), "#d8c7a4")
		"tank_top":
			_box(spine, "TankNeck", Vector3(0.26, 0.10, 0.02), Vector3(0, 0.58, -0.163), str(appearance.get("skin", "#f6c39b")))
			for sx: float in [-1.0, 1.0]:
				_box(spine, "TankStrap", Vector3(0.08, 0.06, 0.33), Vector3(sx * 0.21, 0.63, 0), shirt)
		"lab_coat", "chef":
			var coat: String = "#f6f7f9"
			for sx: float in [-1.0, 1.0]:
				_box(spine, "CoatPanel", Vector3(0.30, 0.66, 0.03), Vector3(sx * 0.16, 0.28, -0.172), coat, 0.012)
			_box(spine, "CoatHem", Vector3(0.66, 0.34, 0.36), Vector3(0, -0.22, 0), coat, 0.02)
			if style == "chef":
				for bi3: int in range(3):
					for sx2: float in [-1.0, 1.0]:
						_box(spine, "ChefButton", Vector3(0.03, 0.03, 0.015), Vector3(sx2 * 0.08, 0.50 - bi3 * 0.14, -0.19), "#2b2b2b")
			else:
				_box(spine, "LabPocket", Vector3(0.12, 0.10, 0.02), Vector3(-0.17, 0.42, -0.19), "#e3e6ea")
				_box(spine, "LabPen", Vector3(0.02, 0.10, 0.02), Vector3(-0.15, 0.47, -0.20), "#2f62c9")
		"jersey":
			_box(spine, "JerseyCollar", Vector3(0.30, 0.06, 0.34), Vector3(0, 0.61, 0), accent, 0.015)
			for sx: float in [-1.0, 1.0]:
				_box(spine, "JerseySide", Vector3(0.05, 0.62, 0.33), Vector3(sx * 0.29, 0.28, 0), accent)
			var num: Label3D = Label3D.new()
			num.text = str(int(appearance.get("jersey_number", 7)))
			num.font_size = 96
			num.pixel_size = 0.0028
			num.outline_size = 0
			num.modulate = Color(light)
			num.position = Vector3(0, 0.32, 0.168)
			spine.add_child(num)
		"puffer":
			for i: int in range(4):
				_box(spine, "PufferBand", Vector3(0.68, 0.14, 0.38), Vector3(0, 0.02 + i * 0.17, 0), shirt if i % 2 == 0 else dark, 0.06)
			_box(spine, "PufferZip", Vector3(0.02, 0.64, 0.012), Vector3(0, 0.28, -0.195), "#c9ced3")
		"sailor":
			_box(spine, "SailorCollarBack", Vector3(0.50, 0.24, 0.03), Vector3(0, 0.52, 0.17), "#1f3f86", 0.01)
			for sx: float in [-1.0, 1.0]:
				var sc: MeshInstance3D = _box(spine, "SailorCollar", Vector3(0.14, 0.26, 0.03), Vector3(sx * 0.12, 0.50, -0.17), "#1f3f86", 0.01)
				sc.rotation.z = sx * 0.4
			_box(spine, "SailorKnot", Vector3(0.10, 0.08, 0.03), Vector3(0, 0.38, -0.185), "#c7243a", 0.015)
		"leather_jacket":
			_box(spine, "LJInner", Vector3(0.18, 0.62, 0.02), Vector3(-0.03, 0.28, -0.162), "#e9e6df")
			var z: MeshInstance3D = _box(spine, "LJZip", Vector3(0.015, 0.66, 0.012), Vector3(0.07, 0.28, -0.17), "#c9ced3")
			z.rotation.z = 0.05
			for sx: float in [-1.0, 1.0]:
				var col: MeshInstance3D = _box(spine, "LJCollar", Vector3(0.16, 0.14, 0.03), Vector3(sx * 0.15, 0.58, -0.17), dark, 0.01)
				col.rotation.z = sx * 0.6
		"sweater":
			_box(spine, "SweaterNeck", Vector3(0.30, 0.08, 0.34), Vector3(0, 0.62, 0), dark, 0.02)
			_box(spine, "SweaterHem", Vector3(0.64, 0.08, 0.34), Vector3(0, -0.06, 0), dark, 0.02)
			for i2: int in range(3):
				_box(spine, "SweaterStripe", Vector3(0.63, 0.04, 0.33), Vector3(0, 0.20 + i2 * 0.12, 0), light)
		"kimono":
			for sx: float in [-1.0, 1.0]:
				var kp: MeshInstance3D = _box(spine, "KimonoFold", Vector3(0.08, 0.62, 0.03), Vector3(sx * 0.07, 0.30, -0.172), light, 0.01)
				kp.rotation.z = sx * 0.4
			_box(spine, "Obi", Vector3(0.66, 0.16, 0.36), Vector3(0, 0.06, 0), accent, 0.02)
			_box(spine, "KimonoSkirt", Vector3(0.66, 0.30, 0.36), Vector3(0, -0.20, 0), shirt, 0.02)


func _build_facial_hair(head: Node3D, kind: String, color: String) -> void:
	match kind:
		"beard":
			_box(head, "Beard", Vector3(0.46, 0.10, 0.06), Vector3(0, 0.035, -0.25), color, 0.03)
			for sx: float in [-1.0, 1.0]:
				_box(head, "BeardSide", Vector3(0.05, 0.18, 0.20), Vector3(sx * 0.245, 0.10, -0.12), color, 0.02)
		"goatee":
			_box(head, "Goatee", Vector3(0.12, 0.07, 0.04), Vector3(0, 0.035, -0.26), color, 0.02)
		"stubble":
			var sk: Color = Color(str(appearance.get("skin", "#f6c39b")))
			var mat_s: MeshInstance3D = _box(head, "Stubble", Vector3(0.36, 0.06, 0.008), Vector3(0, 0.045, -0.2535), "#" + sk.lerp(Color(color), 0.35).to_html(false))
			mat_s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## RC23: skirts hang from the hips (legs swing inside, blocky style).
func _build_skirt(kind: String, col: String) -> void:
	if kind == "none" or kind == "":
		return
	var hips: Node3D = rig["Hips"]
	var dark: String = "#" + Color(col).darkened(0.15).to_html(false)
	match kind:
		"short":
			_box(hips, "SkirtShort", Vector3(0.68, 0.24, 0.38), Vector3(0, -0.08, 0), col, 0.03)
		"long":
			_box(hips, "SkirtTop", Vector3(0.68, 0.30, 0.38), Vector3(0, -0.10, 0), col, 0.03)
			_box(hips, "SkirtFlare", Vector3(0.76, 0.32, 0.44), Vector3(0, -0.40, 0), dark, 0.04)
		"pleated":
			_box(hips, "SkirtPleat", Vector3(0.70, 0.26, 0.40), Vector3(0, -0.09, 0), col, 0.02)
			for i: int in range(6):
				_box(hips, "Pleat", Vector3(0.012, 0.24, 0.01), Vector3(-0.28 + i * 0.112, -0.09, -0.205), dark)


## Keep legacy GLB bindings unchanged; core footwear follows its independent Foot pivot.
func _articulate_feet() -> void:
	for side: String in ["L", "R"]:
		var shin: Node3D = rig["Shin"+side]
		var foot: Node3D = rig["Foot"+side]
		for child: Node in shin.get_children():
			if child is MeshInstance3D and (str(child.name) in ["ShoeMesh", "Sole", "ShoeToe", "HeelTab"] or str(child.name).begins_with("Lace")):
				var mesh: MeshInstance3D = child
				var old_pos: Vector3 = mesh.position
				mesh.reparent(foot, false)
				mesh.position = old_pos-foot.position


# ------------------------------------------------------------------ tu the
func apply_pose(p: Dictionary) -> void:
	var s: float = height_m / BASE_HEIGHT
	var g: Callable = func(k: String) -> float: return float(p.get(k, 0.05 if k.ends_with("_out") else 0.0))
	rig["Hips"].position.y = (HIPS_Y + g.call("hips_y")) * s
	# RC20: pelvis sway from retargeted clips (0 for all built-in actions)
	rig["Hips"].position.x = g.call("hips_x") * s
	rig["Hips"].position.z = g.call("hips_z") * s
	rig["Hips"].rotation = Vector3(-g.call("hips_pitch"), g.call("body_yaw"), g.call("hips_roll"))
	rig["Spine"].rotation = Vector3(-g.call("spine_pitch"), 0, 0)
	rig["Neck"].rotation = Vector3(-g.call("neck_pitch"), g.call("neck_yaw"), g.call("neck_roll"))
	rig["UpperArmL"].rotation = Vector3(g.call("arm_l_swing"), 0, -g.call("arm_l_out"))
	rig["UpperArmR"].rotation = Vector3(g.call("arm_r_swing"), 0, g.call("arm_r_out"))
	rig["ForearmL"].rotation = Vector3(g.call("elbow_l"), 0, 0)
	rig["ForearmR"].rotation = Vector3(g.call("elbow_r"), 0, 0)
	rig["ThighL"].rotation = Vector3(g.call("leg_l_swing"), g.call("leg_l_twist"), g.call("leg_l_roll"))
	rig["ThighR"].rotation = Vector3(g.call("leg_r_swing"), g.call("leg_r_twist"), g.call("leg_r_roll"))
	rig["ShinL"].rotation = Vector3(-g.call("knee_l"), 0, 0)
	rig["ShinR"].rotation = Vector3(-g.call("knee_r"), 0, 0)
	rig["FootL"].rotation.x = g.call("foot_l_pitch")
	rig["FootR"].rotation.x = g.call("foot_r_pitch")
	var m: float = g.call("mouth")
	var mo: int = 0 if m < 0.33 else (1 if m < 0.7 else 2)
	if mo != mouth_open:
		mouth_open = mo
		refresh_face()


# ------------------------------------------------------------------ V0.10: IK tay (2 doan, giai tich)
## targets: {"r": {"pos": Vector3 (the gioi), "w": 0..1}, "l": {...}}. Goi SAU apply_pose.
## Giai: khuyu tay theo do dai vai->diem cam (chia doi tim nghiem), roi xoay canh tay tren (Rx(swing) * Rz(out))
## de diem cam (GripL/GripR) cham dich. Khong toi duoc -> duoi thang tay ve phia dich. Tron voi tu the goc theo w.
func apply_ik(targets: Dictionary) -> void:
	for side: String in ["r", "l"]:
		var tg: Dictionary = targets.get(side, {})
		var w: float = clampf(float(tg.get("w", 0.0)), 0.0, 1.0)
		if w <= 0.001 or not tg.has("pos"):
			continue
		var S: String = "R" if side == "r" else "L"
		var ua: Node3D = rig["UpperArm" + S]
		var fa: Node3D = rig["Forearm" + S]
		var hd: Node3D = rig["Hand" + S]
		var gp: Node3D = rig["Grip" + S]
		var sol: Vector3 = ik_solve(ua, fa, hd, gp, tg["pos"])
		var sw0: float = ua.rotation.x
		var oz0: float = ua.rotation.z
		var e0: float = fa.rotation.x
		ua.rotation = Vector3(lerp_angle(sw0, sol.x, w), 0.0, lerp_angle(oz0, sol.y, w))
		fa.rotation = Vector3(lerpf(e0, sol.z, w), 0.0, 0.0)


## -> Vector3(swing, z_angle, elbow) dat diem cam gp toi target (toa do the gioi).
static func ik_solve(ua: Node3D, fa: Node3D, hd: Node3D, gp: Node3D, target: Vector3) -> Vector3:
	var pivot: Transform3D = (ua.get_parent() as Node3D).global_transform * Transform3D(Basis(), ua.position)
	var d: Vector3 = pivot.affine_inverse() * target
	var F: Vector3 = fa.position
	var g: Vector3 = (hd.transform * gp.transform).origin
	var reach: Callable = func(e: float) -> Vector3: return F + Basis(Vector3.RIGHT, e) * g
	var dl: float = d.length()
	var lo: float = 0.0
	var hi: float = 2.6
	var e: float = 0.0
	if (reach.call(0.0) as Vector3).length() <= dl:
		e = 0.0
	elif (reach.call(hi) as Vector3).length() >= dl:
		e = hi
	else:
		for _i: int in range(24):
			var mid: float = (lo + hi) * 0.5
			if (reach.call(mid) as Vector3).length() > dl:
				lo = mid
			else:
				hi = mid
		e = (lo + hi) * 0.5
	var h: Vector3 = reach.call(e)
	var dd: Vector3 = d.normalized() * h.length()
	# Rz(oz): x' = -h.y sin - ... tong quat: chon oz de thanh phan x khop
	var r_xy: float = Vector2(h.x, h.y).length()
	var oz: float = 0.0
	if r_xy > 0.0001:
		var want: float = clampf(dd.x / r_xy, -1.0, 1.0)
		var a0: float = atan2(h.y, h.x)
		# sau Rz: x = r_xy * cos(a0 + oz) -> cos(a0 + oz) = want; chon nghiem gan canh tay buong xuong
		var c1: float = acos(want) - a0
		var c2: float = -acos(want) - a0
		oz = wrapf(c1, -PI, PI) if absf(wrapf(c1, -PI, PI)) < absf(wrapf(c2, -PI, PI)) else wrapf(c2, -PI, PI)
	var v: Vector3 = Basis(Vector3.BACK, oz) * h
	var sw: float = atan2(dd.z, dd.y) - atan2(v.z, v.y)
	return Vector3(wrapf(sw, -PI, PI), oz, e)


# ------------------------------------------------------------------ mat
func face_params(exp_id: String = "", blink_on: bool = false, mouth: int = 0) -> Dictionary:
	var e: String = exp_id if exp_id != "" else expression_id
	return {
		"eyes": str(appearance.get("eyes", "round")),
		"eye_color": str(appearance.get("eye_color", "#3b2a1a")),
		"skin": str(appearance.get("skin", "#f6c39b")),
		"mustache": str(appearance.get("facial_hair", "none")) == "mustache",
		"expr": _expr_mix(expressions.get(e, {}), expression_k, eye_look),
		"blink": blink_on,
		"mouth_open": mouth,
	}.merged({"face_style": str(appearance.get("face_style", "normal"))} if str(appearance.get("face_style", "normal")) != "normal" else {})


func set_expression(exp_id: String, intensity: float = 1.0, eye: float = 0.0) -> void:
	var k: float = snappedf(clampf(intensity, 0.0, 1.0), 0.25)
	if expression_id != exp_id or expression_k != k or eye_look != eye:
		expression_id = exp_id
		expression_k = k
		eye_look = eye
		refresh_face()


## Cuong do bieu cam 0..1: so -> noi suy tu mat binh thuong; kieu mieng/may/mat -> doi khi >= 0.35; bool khi >= 0.5.
static func _expr_mix(p: Dictionary, k: float, eye: float) -> Dictionary:
	var out: Dictionary = {}
	var defaults: Dictionary = {"eye_scale": 1.0, "pupil_scale": 1.0, "lid": 0.0, "look": 0.0, "look_y": 0.0}
	for key: String in p.keys():
		if key == "body":
			continue
		var v: Variant = p[key]
		if defaults.has(key):
			out[key] = lerpf(float(defaults[key]), float(v), k)
		elif v is bool:
			if k >= 0.5:
				out[key] = v
		elif k >= 0.35:
			out[key] = v
	if not p.has("look") and eye != 0.0:
		out["look"] = eye
	return out


func set_blink(on: bool) -> void:
	if blink != on:
		blink = on
		refresh_face()


func refresh_face() -> void:
	if baker == null or _face_mat == null:
		return
	var p: Dictionary = face_params(expression_id, blink, mouth_open)
	var key: String = JSON.stringify(p, "", true)
	_face_key = key
	if baker.has_texture(p):
		_set_face_tex(baker.get_cached(p))
		return
	# Offline render evaluates multiple intermediate states before a capture.
	# Do not launch unawaited bake coroutines for those states.
	if baker.manual_render:
		return
	var tex: Texture2D = await baker.bake(p)
	if _face_key == key and is_instance_valid(self):
		_set_face_tex(tex)


func sync_render_face() -> void:
	if baker == null or _face_mat == null:
		return
	var p: Dictionary = face_params(expression_id, blink, mouth_open)
	if baker.has_texture(p):
		var cached: Texture2D = baker.get_cached(p)
		if _face_mat.albedo_texture != cached:
			_set_face_tex(cached)
		return
	var tex: Texture2D = await baker.bake(p)
	_set_face_tex(tex)


## Bake truoc moi to hop bieu cam x chop mat x mieng (dung truoc khi chup/render).
func prebake_faces(only: Array = []) -> void:
	if baker == null:
		return
	for e: String in (only if not only.is_empty() else expressions.keys()):
		if not expressions.has(e):
			continue
		for b: bool in [false, true]:
			for m: int in [0, 1, 2]:
				await baker.bake(face_params(e, b, m))
	refresh_face()



## RC29: mat phat sang (face_style glow) tu chinh texture mat
func _set_face_tex(tex: Texture2D) -> void:
	_face_mat.albedo_texture = tex
	if str(appearance.get("face_style", "normal")) == "glow":
		_face_mat.emission_enabled = true
		_face_mat.emission_texture = tex
		_face_mat.emission = Color(1, 1, 1)
		_face_mat.emission_energy_multiplier = 0.55


## RC29 horror outfits (spine local; hips for tails)
func _build_outfit_rc29(spine: Node3D, style: String, shirt: String, pants: String) -> void:
	var dark: String = "#" + Color(shirt).darkened(0.28).to_html(false)
	var light: String = "#" + Color(shirt).lightened(0.22).to_html(false)
	var hips: Node3D = rig["Hips"]
	match style:
		"long_coat":
			_box(spine, "CoatInner", Vector3(0.18, 0.62, 0.02), Vector3(0, 0.30, -0.163), "#1a1a1e")
			for sx: float in [-1.0, 1.0]:
				var lap: MeshInstance3D = _box(spine, "CoatLapel", Vector3(0.15, 0.32, 0.035), Vector3(sx * 0.13, 0.46, -0.172), dark, 0.01)
				lap.rotation.z = sx * 0.28
				for bi: int in range(3):
					_box(spine, "CoatButton", Vector3(0.035, 0.035, 0.015), Vector3(sx * 0.12, 0.26 - bi * 0.12, -0.172), "#c9b27a", 0.008)
				_box(hips, "CoatSide", Vector3(0.05, 0.56, 0.35), Vector3(sx * 0.335, -0.26, 0.0), shirt, 0.012)
				_box(hips, "CoatFront", Vector3(0.20, 0.56, 0.04), Vector3(sx * 0.24, -0.26, -0.18), shirt, 0.012)
			_box(hips, "CoatBack", Vector3(0.68, 0.58, 0.05), Vector3(0, -0.27, 0.18), shirt, 0.012)
			_box(spine, "CoatCollar", Vector3(0.46, 0.14, 0.38), Vector3(0, 0.66, 0.02), dark, 0.03)
			_box(spine, "CoatBelt", Vector3(0.65, 0.06, 0.35), Vector3(0, 0.0, 0), dark, 0.012)
		"cloak":
			_box(spine, "CloakMantle", Vector3(0.76, 0.20, 0.42), Vector3(0, 0.60, 0.0), dark, 0.05)
			_box(spine, "CloakBack", Vector3(0.74, 0.70, 0.05), Vector3(0, 0.26, 0.19), shirt, 0.02)
			_box(hips, "CloakTail", Vector3(0.76, 0.62, 0.05), Vector3(0, -0.30, 0.20), shirt, 0.02)
			for sx2: float in [-1.0, 1.0]:
				_box(spine, "CloakEdge", Vector3(0.06, 0.70, 0.035), Vector3(sx2 * 0.30, 0.26, -0.172), dark, 0.01)
				_box(hips, "CloakSide", Vector3(0.05, 0.60, 0.34), Vector3(sx2 * 0.36, -0.29, 0.02), shirt, 0.01)
			_box(spine, "CloakClasp", Vector3(0.07, 0.07, 0.02), Vector3(0, 0.58, -0.22), "#c9b27a", 0.01)
		"tunic":
			_box(spine, "TunicV", Vector3(0.14, 0.16, 0.02), Vector3(0, 0.55, -0.163), str(appearance.get("skin", "#f6c39b")))
			for li: int in range(3):
				_box(spine, "TunicLace", Vector3(0.12, 0.012, 0.01), Vector3(0, 0.60 - li * 0.05, -0.176), "#3b2a1a")
			_box(spine, "TunicBelt", Vector3(0.65, 0.07, 0.35), Vector3(0, 0.02, 0), "#4a3020", 0.015)
			_box(spine, "TunicBuckle", Vector3(0.07, 0.06, 0.02), Vector3(0, 0.02, -0.18), "#b99545")
			_box(hips, "TunicHem", Vector3(0.66, 0.16, 0.35), Vector3(0, -0.10, 0), shirt, 0.02)
		"nightgown":
			_box(spine, "GownCollar", Vector3(0.40, 0.06, 0.36), Vector3(0, 0.62, 0), light, 0.025)
			for bi2: int in range(3):
				_box(spine, "GownButton", Vector3(0.03, 0.03, 0.015), Vector3(0, 0.50 - bi2 * 0.12, -0.168), light, 0.008)


## RC29 horror accessories. Returns false if not handled here.
func _build_accessory_rc29(kind: String, shirt: String) -> bool:
	var head: Node3D = rig["Head"]
	var chest: Node3D = rig["Chest"]
	var dark: String = "#" + Color(shirt).darkened(0.3).to_html(false)
	match kind:
		"hood":
			_box(head, "HoodTop", Vector3(0.60, 0.10, 0.60), Vector3(0, 0.55, 0.02), dark, 0.04)
			_box(head, "HoodBack", Vector3(0.60, 0.56, 0.08), Vector3(0, 0.25, 0.30), dark, 0.03)
			for sx: float in [-1.0, 1.0]:
				_box(head, "HoodSide", Vector3(0.06, 0.54, 0.58), Vector3(sx * 0.30, 0.25, 0.02), dark, 0.02)
			_box(head, "HoodRim", Vector3(0.62, 0.06, 0.06), Vector3(0, 0.53, -0.28), "#" + Color(dark).darkened(0.25).to_html(false), 0.02)
		"blindfold":
			_box(head, "Blindfold", Vector3(0.525, 0.10, 0.525), Vector3(0, 0.285, 0), "#e6dfcc", 0.02)
			_box(head, "BlindKnot", Vector3(0.10, 0.08, 0.06), Vector3(0.06, 0.28, 0.28), "#e6dfcc", 0.02)
			var tail: MeshInstance3D = _box(head, "BlindTail", Vector3(0.05, 0.18, 0.02), Vector3(0.10, 0.18, 0.30), "#d9d1bc")
			tail.rotation.z = 0.3
		"red_string":
			_box(rig["ForearmR"], "RedString", Vector3(0.275, 0.035, 0.295), Vector3(0, -0.19, 0), "#c4142a", 0.01)
		"shawl":
			_box(chest, "ShawlBack", Vector3(0.70, 0.30, 0.10), Vector3(0, 0.22, 0.15), "#8b6a8f", 0.03)
			for sx2: float in [-1.0, 1.0]:
				var fr: MeshInstance3D = _box(chest, "ShawlFront", Vector3(0.16, 0.34, 0.04), Vector3(sx2 * 0.15, 0.14, -0.18), "#8b6a8f", 0.02)
				fr.rotation.z = -sx2 * 0.35
			_box(chest, "ShawlKnot", Vector3(0.08, 0.08, 0.05), Vector3(0, 0.03, -0.20), "#6d5170", 0.02)
		"tophat_black":
			var cyl: MeshInstance3D = MeshInstance3D.new()
			cyl.name = "TopHatBlack"
			var cm: CylinderMesh = CylinderMesh.new()
			cm.top_radius = 0.21
			cm.bottom_radius = 0.20
			cm.height = 0.42
			cyl.mesh = cm
			cyl.position = Vector3(0, 0.74, 0)
			cyl.material_override = _mat("#141216")
			head.add_child(cyl)
			var band: MeshInstance3D = MeshInstance3D.new()
			var bandm: CylinderMesh = CylinderMesh.new()
			bandm.top_radius = 0.205
			bandm.bottom_radius = 0.205
			bandm.height = 0.06
			band.mesh = bandm
			band.position = Vector3(0, 0.57, 0)
			band.material_override = _mat("#5a1418")
			head.add_child(band)
			var brim: MeshInstance3D = MeshInstance3D.new()
			var bm: CylinderMesh = CylinderMesh.new()
			bm.top_radius = 0.34
			bm.bottom_radius = 0.34
			bm.height = 0.03
			brim.mesh = bm
			brim.position = Vector3(0, 0.535, 0)
			brim.material_override = _mat("#141216")
			head.add_child(brim)
		"lantern_belt":
			_box(rig["Hips"], "LanternBelt", Vector3(0.65, 0.06, 0.35), Vector3(0, 0.02, 0), "#3a2a1a", 0.012)
			_box(rig["Hips"], "LanternBox", Vector3(0.12, 0.16, 0.12), Vector3(0.30, -0.10, -0.08), "#2a2a2a", 0.015)
			var glow: MeshInstance3D = _box(rig["Hips"], "LanternGlow", Vector3(0.08, 0.10, 0.08), Vector3(0.30, -0.10, -0.08), "#ffcf6a")
			var gm: StandardMaterial3D = (glow.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
			glow.material_override = gm
			if gm != null:
				gm.emission_enabled = true
				gm.emission = Color("#ffb347")
				gm.emission_energy_multiplier = 2.5
		_:
			return false
	return true



## RC29b: dang "classic" kieu Roblox: dau hinh tru bo tron canh, khong tai/mui, mat ve tren mat cong,
## ban tay khoi tron (khong ngon), giay tron.
func _apply_classic() -> void:
	var head: Node3D = rig["Head"]
	var skin: String = str(appearance.get("skin", "#f6c39b"))
	var hm: MeshInstance3D = head.get_node_or_null("HeadMesh") as MeshInstance3D
	if hm != null:
		var cm: CylinderMesh = CylinderMesh.new()
		cm.top_radius = CLASSIC_R
		cm.bottom_radius = CLASSIC_R
		cm.height = 0.40
		cm.radial_segments = 32
		hm.mesh = cm
		hm.position = Vector3(0, 0.25, 0)
		for cap: Array in [[0.475, CLASSIC_R - 0.035, CLASSIC_R], [0.025, CLASSIC_R, CLASSIC_R - 0.035]]:
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.name = "HeadCap"
			var c2: CylinderMesh = CylinderMesh.new()
			c2.top_radius = float(cap[1])
			c2.bottom_radius = float(cap[2])
			c2.height = 0.05
			c2.radial_segments = 32
			mi.mesh = c2
			mi.position = Vector3(0, float(cap[0]), 0)
			mi.material_override = _mat(skin)
			head.add_child(mi)
	for n: Node in head.get_children():
		var nm: String = str(n.name)
		if n is MeshInstance3D and (nm.begins_with("Ear") or nm.begins_with("Nose")):
			(n as MeshInstance3D).visible = false
	# mat ve tren cung tru (khong noi lo ra khi nhin nghieng)
	var face: Node3D = rig["Face"]
	var fq: MeshInstance3D = face.get_node_or_null("FaceQuad") as MeshInstance3D
	if fq != null:
		fq.mesh = _face_arc(CLASSIC_R + 0.004, 0.47)
		fq.rotation = Vector3.ZERO
		fq.position = Vector3(0, 0, 0.251)
		_face_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for side: String in ["L", "R"]:
		for part: String in ["Hand", "Shin", "Thigh", "Forearm"]:
			var pv: Node3D = rig.get(part + side) as Node3D
			if pv == null:
				continue
			for c: Node in pv.get_children():
				var cn: String = str(c.name)
				if c is MeshInstance3D and (cn.begins_with("Finger") or cn == "Thumb" or cn.begins_with("Lace") or cn in ["Sole", "ShoeToe", "HeelTab", "OuterSeam", "Cuff"]):
					(c as MeshInstance3D).visible = false
		var hand: MeshInstance3D = (rig["Hand" + side] as Node3D).get_node_or_null("HandMesh") as MeshInstance3D
		if hand != null:
			hand.scale = Vector3(1.55, 1.25, 1.3)
			hand.position.y = -0.01


func _face_arc(r: float, size: float) -> ArrayMesh:
	var half: float = size / 2.0 / r       # goc nua cung = nua chieu rong / ban kinh (giu ti le texture)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg: int = 20
	for i: int in range(seg):
		var t0: float = lerpf(half, -half, float(i) / float(seg))
		var t1: float = lerpf(half, -half, float(i + 1) / float(seg))
		var u0: float = float(i) / float(seg)
		var u1: float = float(i + 1) / float(seg)
		var p00: Vector3 = Vector3(r * sin(t0), size / 2.0, -r * cos(t0))
		var p01: Vector3 = Vector3(r * sin(t0), -size / 2.0, -r * cos(t0))
		var p10: Vector3 = Vector3(r * sin(t1), size / 2.0, -r * cos(t1))
		var p11: Vector3 = Vector3(r * sin(t1), -size / 2.0, -r * cos(t1))
		for v: Array in [[p00, Vector2(u0, 0)], [p10, Vector2(u1, 0)], [p01, Vector2(u0, 1)], [p10, Vector2(u1, 0)], [p11, Vector2(u1, 1)], [p01, Vector2(u0, 1)]]:
			var pv: Vector3 = v[0]
			st.set_normal(Vector3(pv.x, 0, pv.z).normalized())
			st.set_uv(v[1])
			st.add_vertex(pv)
	return st.commit()
