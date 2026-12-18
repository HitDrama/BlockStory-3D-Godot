extends SceneTree
## RC19: end-to-end glTF path: build a UE-named humanoid facing +Z with an animation, export GLB with
## GLTFDocument, convert it with ClipRetarget, check the retargeted keys.
const RT: GDScript = preload("res://scripts/engines/clip_retarget.gd")
var checks: int = 0
var failures: int = 0


func _check(name: String, ok: bool, info: String = "") -> void:
	checks += 1
	if not ok:
		failures += 1
	print("GLB_RETARGET_TEST %s %s %s" % ["PASS" if ok else "FAIL", name, info])


func _initialize() -> void:
	_run.call_deferred()


func _bone(sk: Skeleton3D, name: String, parent: int, pos: Vector3) -> int:
	var i: int = sk.get_bone_count()
	sk.add_bone(name)
	if parent >= 0:
		sk.set_bone_parent(i, parent)
	sk.set_bone_rest(i, Transform3D(Basis.IDENTITY, pos))
	return i


## a box whose vertices are all weighted to bone 0, so the exporter writes a real skin
func _skinned_box() -> ArrayMesh:
	var arr: Array = BoxMesh.new().get_mesh_arrays()
	var nv: int = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var bones_a: PackedInt32Array = PackedInt32Array()
	var weights: PackedFloat32Array = PackedFloat32Array()
	for i: int in range(nv):
		bones_a.append_array([0, 0, 0, 0])
		weights.append_array([1.0, 0.0, 0.0, 0.0])
	arr[Mesh.ARRAY_BONES] = bones_a
	arr[Mesh.ARRAY_WEIGHTS] = weights
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _run() -> void:
	await process_frame
	var holder: Node3D = Node3D.new()
	holder.name = "Humanoid"
	root.add_child(holder)
	var sk: Skeleton3D = Skeleton3D.new()
	sk.name = "Skeleton3D"
	holder.add_child(sk)
	# facing +Z: character right = -X
	var pel: int = _bone(sk, "pelvis", -1, Vector3(0, 1.0, 0))
	var sp: int = _bone(sk, "spine_01", pel, Vector3(0, 0.1, 0))
	var nk: int = _bone(sk, "neck_01", sp, Vector3(0, 0.45, 0))
	_bone(sk, "head", nk, Vector3(0, 0.1, 0))
	for s: String in ["l", "r"]:
		var x: float = 0.2 if s == "l" else -0.2
		var ua: int = _bone(sk, "upperarm_" + s, sp, Vector3(x, 0.4, 0))
		var la: int = _bone(sk, "lowerarm_" + s, ua, Vector3(0, -0.28, 0))
		_bone(sk, "hand_" + s, la, Vector3(0, -0.25, 0))
		var th: int = _bone(sk, "thigh_" + s, pel, Vector3(x * 0.5, -0.05, 0))
		var ca: int = _bone(sk, "calf_" + s, th, Vector3(0, -0.45, 0))
		var ft: int = _bone(sk, "foot_" + s, ca, Vector3(0, -0.45, 0))
		_bone(sk, "ball_" + s, ft, Vector3(0, -0.05, 0.12))
	sk.reset_bone_poses()
	# mesh so the exporter keeps the skin (one tiny box skinned to pelvis)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _skinned_box()
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.skin = sk.create_skin_from_rest_transforms()
	var ap: AnimationPlayer = AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	holder.add_child(ap)
	var anim: Animation = Animation.new()
	anim.length = 1.0
	var tr: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(tr, NodePath("Skeleton3D:upperarm_r"))
	anim.rotation_track_insert_key(tr, 0.0, Quaternion.IDENTITY)
	anim.rotation_track_insert_key(tr, 1.0, Quaternion(Vector3.RIGHT, -PI * 0.5))   # right arm points forward (+Z)
	var tr2: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(tr2, NodePath("Skeleton3D:calf_l"))
	anim.rotation_track_insert_key(tr2, 0.0, Quaternion.IDENTITY)
	anim.rotation_track_insert_key(tr2, 1.0, Quaternion(Vector3.RIGHT, PI * 0.5))    # knee bends backward 90 deg
	var lib: AnimationLibrary = AnimationLibrary.new()
	lib.add_animation("reach", anim)
	ap.add_animation_library("", lib)
	var doc: GLTFDocument = GLTFDocument.new()
	var st: GLTFState = GLTFState.new()
	var path: String = OS.get_user_data_dir().path_join("rc19_test_humanoid.glb")
	var e1: int = doc.append_from_scene(holder, st)
	var e2: int = doc.write_to_filesystem(st, path)
	_check("synthetic humanoid GLB written", e1 == OK and e2 == OK and FileAccess.file_exists(path), "%d %d" % [e1, e2])
	holder.queue_free()
	await process_frame
	var host: Node3D = Node3D.new()
	root.add_child(host)
	var res: Dictionary = RT.convert_file(path, 30, host)
	_check("GLB converted", bool(res.get("ok", false)), str(res.get("error", "")))
	if bool(res.get("ok", false)):
		var clips: Array = res["clips"]
		_check("one animation found", clips.size() == 1, str(clips.size()))
		if clips.size() == 1:
			var c: Dictionary = clips[0]
			var k0: Dictionary = RT.sample(c, 0.0)
			var k1: Dictionary = RT.sample(c, 1.0)
			_check("rest frame: arms down, legs straight", absf(float(k0["arm_r_swing"])) < 0.05 and absf(float(k0["knee_l"])) < 0.05 and absf(float(k0["elbow_r"])) < 0.05, str([k0["arm_r_swing"], k0["knee_l"]]))
			_check("+Z facing source: right arm forward -> arm_r_swing = 90 deg", absf(float(k1["arm_r_swing"]) - PI * 0.5) < 0.05, "%.3f" % float(k1["arm_r_swing"]))
			_check("left knee 90 deg", absf(float(k1["knee_l"]) - PI * 0.5) < 0.05, "%.3f" % float(k1["knee_l"]))
			_check("joints read from a skinned Skeleton3D", str(c.get("joint_source", "")) == "skin", str(c.get("joint_source", "")))
			_check("untouched channels stay at rest", absf(float(k1["arm_l_swing"])) < 0.05 and absf(float(k1["knee_r"])) < 0.05)
	host.queue_free()
	print("GLB_RETARGET_RESULT %s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
