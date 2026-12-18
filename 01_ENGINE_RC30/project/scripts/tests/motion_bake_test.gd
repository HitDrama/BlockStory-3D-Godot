extends SceneTree
## RC18X runtime checks: MotionBake (optimiser, re-timing), foot-lock geometry, deterministic seek.
## Run: godot --headless --path . --script res://scripts/tests/motion_bake_test.gd
const MB: GDScript = preload("res://scripts/engines/motion_bake.gd")
const Core: GDScript = preload("res://scripts/engines/collision_core.gd")
const Character: GDScript = preload("res://scripts/engines/character.gd")
const MQ: GDScript = preload("res://scripts/engines/motion_quality.gd")
var checks: int = 0
var failures: int = 0


func _check(name: String, ok: bool, info: String = "") -> void:
	checks += 1
	if not ok:
		failures += 1
	print("MOTION_BAKE_TEST %s %s %s" % ["PASS" if ok else "FAIL", name, info])


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	# 1-2 min-jerk easing
	_check("min_jerk endpoints", absf(MB.min_jerk(0.0)) < 1e-6 and absf(MB.min_jerk(1.0) - 1.0) < 1e-6)
	var peak: float = 0.0
	for i: int in range(1, 1001):
		peak = maxf(peak, (MB.min_jerk(i / 1000.0) - MB.min_jerk((i - 1) / 1000.0)) * 1000.0)
	_check("min_jerk peak 1.875", absf(peak - 1.875) < 0.01, str(peak))
	# 3-4 re-timing removes a 90 degree single-frame jump, keeps pinned frames
	var track: Array = []
	var pins: PackedFloat32Array = PackedFloat32Array()
	var fixed: PackedByteArray = PackedByteArray()
	for k: int in range(120):
		var a: float = 0.0 if k < 60 else PI * 0.5
		track.append([Quaternion(Vector3.RIGHT, a), Quaternion.IDENTITY, Quaternion.IDENTITY, Quaternion.IDENTITY])
		pins.append(1.0 if k >= 100 else 0.0)
		fixed.append(0)
	var pinned_before: Quaternion = track[110][0]
	MB.retime(track, pins, fixed)
	var vmax: float = 0.0
	for k2: int in range(1, track.size()):
		vmax = maxf(vmax, rad_to_deg((track[k2 - 1][0] as Quaternion).angle_to(track[k2][0])) * MB.FPS)
	_check("retime speed bound", vmax <= MB.VMAX_DEG * 1.01, "%.1f deg/s" % vmax)
	var pin_err: float = 0.0
	for kp: int in range(100, 120):
		pin_err = maxf(pin_err, (track[kp][0] as Quaternion).angle_to(Quaternion(Vector3.RIGHT, PI * 0.5)))
	_check("retime keeps pinned contact frames", pin_err < 0.001, "%.5f rad" % pin_err)
	# 5-6 optimiser clears a real arm-torso penetration on the actual blocky rig
	var c: Node3D = Character.new()
	root.add_child(c)
	c.setup({"id": "chr_test", "height_m": 1.9}, {"body_type": "muscular"}, {}, null)
	c.apply_pose({"arm_r_out": -0.9, "arm_r_swing": -0.4, "elbow_r": 1.6})
	var body: Array = Core.body_boxes(c.rig)
	var pen0: float = MB.arm_pen(c.rig, "R", body)
	var goal: Vector3 = (c.rig["GripR"] as Node3D).global_position
	var res: Dictionary = MB.solve_arm(c.rig, "R", body, goal, 0.0)
	var pen1: float = MB.arm_pen(c.rig, "R", body)
	_check("solver input really penetrates", pen0 > 0.01, "%.3f m" % pen0)
	_check("solver clears torso penetration", pen1 <= 0.000001, "%.4f m" % pen1)
	# 7 contact-weighted solve keeps the hand near the contact goal when a free pose exists
	c.apply_pose({"arm_r_swing": -0.3, "elbow_r": 0.4, "arm_r_out": 0.45})
	var g2: Vector3 = (c.rig["GripR"] as Node3D).global_position
	MB.solve_arm(c.rig, "R", Core.body_boxes(c.rig), g2, 1.0)
	_check("free pose unchanged under contact", MB.arm_pen(c.rig, "R", Core.body_boxes(c.rig)) <= 0.000001 and (c.rig["GripR"] as Node3D).global_position.distance_to(g2) < 0.002)
	# 8 determinism: identical input -> identical output
	c.apply_pose({"arm_r_out": -0.9, "arm_r_swing": -0.4, "elbow_r": 1.6})
	MB.solve_arm(c.rig, "R", Core.body_boxes(c.rig), goal, 0.0)
	var q1: Quaternion = (c.rig["UpperArmR"] as Node3D).quaternion
	c.apply_pose({"arm_r_out": -0.9, "arm_r_swing": -0.4, "elbow_r": 1.6})
	MB.solve_arm(c.rig, "R", Core.body_boxes(c.rig), goal, 0.0)
	_check("solver deterministic", q1.angle_to((c.rig["UpperArmR"] as Node3D).quaternion) < 1e-6, str(res.get("pen", -1)))
	# 9 3-DOF hip: roll moves the foot laterally (foot-lock depends on it)
	c.apply_pose({})
	var f0: Vector3 = (c.rig["FootR"] as Node3D).global_position
	c.apply_pose({"leg_r_roll": 0.2})
	var f1: Vector3 = (c.rig["FootR"] as Node3D).global_position
	_check("hip roll moves foot +X", f1.x - f0.x > 0.08, "%.3f" % (f1.x - f0.x))
	# 10 leg IK reaches the requested sagittal target (used by foot lock)
	var ang: Vector2 = MQ.leg_angles(0.2, 0.55)
	var l1: float = 0.36
	var l2: float = 0.34
	var knee: Vector2 = Vector2(sin(ang.x), cos(ang.x)) * l1
	var foot: Vector2 = knee + Vector2(sin(ang.x - ang.y), cos(ang.x - ang.y)) * l2
	_check("leg IK reaches target", foot.distance_to(Vector2(0.2, 0.55)) < 0.002, str(foot))
	c.queue_free()
	print("MOTION_BAKE_RESULT %s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
