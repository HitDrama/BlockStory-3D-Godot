extends SceneTree
## RC19: ClipRetarget round trip on the real blocky rig + layered mixer checks.
const RT: GDScript = preload("res://scripts/engines/clip_retarget.gd")
const LM: GDScript = preload("res://scripts/engines/layer_mixer.gd")
const Character: GDScript = preload("res://scripts/engines/character.gd")
var checks: int = 0
var failures: int = 0


func _check(name: String, ok: bool, info: String = "") -> void:
	checks += 1
	if not ok:
		failures += 1
	print("RETARGET_TEST %s %s %s" % ["PASS" if ok else "FAIL", name, info])


func _initialize() -> void:
	_run.call_deferred()


func _points(c: Node3D, rest_y: float) -> Dictionary:
	var r: Dictionary = c.rig
	var g: Callable = func(n: String) -> Vector3: return (r[n] as Node3D).global_position
	return {"hips": g.call("Hips"), "spine": g.call("Spine"), "neck": g.call("Neck"), "head": g.call("Head"),
		"upperarm_l": g.call("UpperArmL"), "forearm_l": g.call("ForearmL"), "hand_l": g.call("HandL"),
		"upperarm_r": g.call("UpperArmR"), "forearm_r": g.call("ForearmR"), "hand_r": g.call("HandR"),
		"thigh_l": g.call("ThighL"), "shin_l": g.call("ShinL"), "foot_l": g.call("FootL"),
		"thigh_r": g.call("ThighR"), "shin_r": g.call("ShinR"), "foot_r": g.call("FootR"),
		"head_fwd": -(r["Head"] as Node3D).global_transform.basis.z.normalized(), "root_fwd": -c.global_transform.basis.z.normalized(), "rest_hips_y": rest_y}


func _run() -> void:
	await process_frame
	var c: Node3D = Character.new()
	root.add_child(c)
	c.setup({"id": "chr_test", "height_m": 1.9}, {}, {}, null)
	c.rotation.y = 0.7
	c.apply_pose({})
	var rest_y: float = (c.rig["Hips"] as Node3D).global_position.y
	var poses: Array = [
		{"arm_l_swing": 1.2, "arm_l_out": 0.3, "elbow_l": 1.1, "arm_r_swing": -0.4, "arm_r_out": 0.6, "elbow_r": 0.3},
		{"arm_r_swing": 2.6, "arm_r_out": 0.2, "elbow_r": 0.4, "neck_yaw": 0.5, "neck_pitch": 0.25, "spine_pitch": 0.2},
		{"leg_l_swing": 0.7, "knee_l": 1.2, "leg_r_swing": -0.3, "knee_r": 0.2, "hips_pitch": 0.1, "hips_y": -0.08},
		{"body_yaw": 0.3, "hips_roll": 0.08, "arm_l_swing": 0.5, "arm_l_out": 1.1, "elbow_l": 1.9, "leg_l_roll": 0.15}]
	var worst: float = 0.0
	var worst_k: String = ""
	for p: Dictionary in poses:
		c.apply_pose(p)
		var k: Dictionary = RT.decompose(_points(c, rest_y))
		for key: String in p.keys():
			var e: float = absf(float(k.get(key, 0.0)) - float(p[key]))
			if e > worst:
				worst = e
				worst_k = key
		# keys not set must stay near rest
		for key2: String in ["elbow_l", "elbow_r", "knee_l", "knee_r"]:
			if not p.has(key2):
				var e2: float = absf(float(k.get(key2, 0.0)))
				if e2 > worst:
					worst = e2
					worst_k = key2
	_check("decompose round trip on blocky rig (4 poses, all channels)", worst < 0.03, "max err %.4f rad on %s" % [worst, worst_k])
	# retarget clip sampling loops and interpolates
	var clip: Dictionary = {"fps": 10, "loop": true, "keys": {"hips_y": [0.0, 1.0, 0.0], "elbow_l": [0.0, 1.0, 0.0]}}
	_check("clip sample interpolates", absf(float(RT.sample(clip, 0.05)["elbow_l"]) - 0.5) < 1e-4)
	_check("clip sample loops", absf(float(RT.sample(clip, 0.25)["elbow_l"]) - 0.5) < 1e-4)
	# layer mixer: weights and masks
	var tr: Dictionary = {"id": "act_wave", "layer": "arm_r", "start": 1.0, "dur": 1.6, "rate": 1.0, "natural": 1.6, "loop": false, "blend_in": 0.25, "blend_out": 0.3, "weight": 1.0}
	_check("layer weight 0 before start", LM.weight_at(tr, 0.99) == 0.0)
	_check("layer weight 1 mid clip", absf(LM.weight_at(tr, 1.8) - 1.0) < 1e-6)
	_check("layer fades out to 0 at clip end", LM.weight_at(tr, 2.6) < 1e-6)
	var base: Dictionary = {"leg_l_swing": 0.5, "arm_l_swing": 0.3, "arm_r_swing": 0.0}
	var mixed: Dictionary = LM.apply(base, [tr], 1.8)
	_check("arm_r layer leaves legs and left arm untouched", float(mixed["leg_l_swing"]) == 0.5 and float(mixed["arm_l_swing"]) == 0.3)
	_check("arm_r layer moves right arm", absf(float(mixed["arm_r_swing"])) + absf(float(mixed.get("arm_r_out", 0.06)) - 0.06) + absf(float(mixed.get("elbow_r", 0.0))) > 0.8, "%s %s %s" % [mixed["arm_r_swing"], mixed.get("arm_r_out"), mixed.get("elbow_r")])
	var trl: Dictionary = tr.duplicate()
	trl["layer"] = "arm_l"
	var mixed_l: Dictionary = LM.apply(base, [trl], 1.8)
	_check("arm_l layer mirrors a right-hand clip", absf(float(mixed_l["arm_l_swing"]) - float(mixed["arm_r_swing"])) < 0.25 and float(mixed_l["arm_r_swing"]) == 0.0, "%s vs %s" % [mixed_l["arm_l_swing"], mixed["arm_r_swing"]])
	var s1: Dictionary = LM.apply(base, [tr], 1.8)
	_check("layer mixer deterministic", s1.hash() == mixed.hash())
	c.queue_free()
	print("RETARGET_RESULT %s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
