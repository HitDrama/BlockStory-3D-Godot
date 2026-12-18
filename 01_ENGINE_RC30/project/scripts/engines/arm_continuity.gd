extends RefCounted
## RC18C: temporal safety for sequential animation evaluation. Raw seek stays stateless.
## Limit discontinuous shoulder/elbow solutions, then re-check collisions and contact.
## A velocity clamp alone is not an IK solver or a visual acceptance test.
const Core: GDScript = preload("res://scripts/engines/collision_core.gd")
const MAX_DEG_S: float = 600.0
const MAX_DT: float = 0.12
const JOINTS: Array[String] = ["UpperArmL", "ForearmL", "UpperArmR", "ForearmR"]
var history: Dictionary = {}

static func limited_rotation(previous: Quaternion, target: Quaternion, dt: float) -> Quaternion:
	var a: Quaternion = previous.normalized()
	var b: Quaternion = target.normalized()
	if a.dot(b) < 0.0:
		b = Quaternion(-b.x,-b.y,-b.z,-b.w)
	var angle: float = a.angle_to(b)
	var max_step: float = deg_to_rad(MAX_DEG_S) * maxf(dt, 0.0)
	return a.slerp(b, clampf(max_step/maxf(angle,0.000001),0.0,1.0)).normalized()

func reset() -> void:
	history.clear()

func apply(actor: Node3D, cid: String, shot_id: String, t: float, goals: Dictionary, guard: Dictionary, world: Array) -> Dictionary:
	var rig: Dictionary = actor.rig
	var old: Dictionary = history.get(cid,{})
	var dt: float = t-float(old.get("t",-1e9))
	var same: bool = int(old.get("instance",-1)) == actor.get_instance_id() and str(old.get("shot","")) == shot_id
	var follow: bool = same and dt > 0.000001 and dt <= MAX_DT
	var repeat: bool = same and absf(dt) <= 0.000001
	var poses: Dictionary = {}
	var limited: int = 0
	var max_raw: float = 0.0
	for j: String in JOINTS:
		var n: Node3D = rig[j]
		var desired: Quaternion = n.basis.orthonormalized().get_rotation_quaternion()
		var q: Quaternion = desired
		if follow and old["poses"].has(j):
			var prev: Quaternion = old["poses"][j]
			max_raw = maxf(max_raw,rad_to_deg(prev.angle_to(desired))/dt)
			q = limited_rotation(prev, desired, dt)
			if q.angle_to(desired) > 0.0001:
				limited += 1
		elif repeat and old["poses"].has(j):
			q = old["poses"][j]
			if q.angle_to(desired) > 0.0001:
				limited += 1
		n.quaternion = q
		poses[j] = q
	history[cid] = {"t":t,"instance":actor.get_instance_id(),"shot":shot_id,"poses":poses}
	# Recompute metrics from the actual final pose, not the pre-clamp pose.
	var body: Array = Core.body_boxes(rig)
	var unresolved: int = 0
	var world_unresolved: int = 0
	var shift: float = 0.0
	for side: String in ["L","R"]:
		if body.size() == 2 and Core.arm_score(rig,side,body) > 0.000001:
			unresolved += 1
		if Core.arm_score(rig,side,world) > 0.000001:
			world_unresolved += 1
		if goals.has(side):
			var grip: Node3D = rig["Grip"+side]
			shift = maxf(shift,grip.global_position.distance_to(goals[side]))
	guard["unresolved"] = unresolved
	guard["world_unresolved"] = world_unresolved
	guard["max_grip_shift_m"] = shift
	guard["limited_joints"] = limited
	guard["raw_joint_deg_s"] = max_raw
	return guard
