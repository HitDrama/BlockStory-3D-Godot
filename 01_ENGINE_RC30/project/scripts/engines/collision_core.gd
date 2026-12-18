extends RefCounted
## RC17C: deterministic geometry guard. Independent implementation; no external runtime.
## Static route swept square vs AABB; procedural arm vs torso/head OBB approximations.
const Wardrobe: GDScript = preload("res://scripts/engines/wardrobe.gd")
const SKIN: float = 0.012

static func body_radius(height_m: float, kind: String) -> float:
	var p: Dictionary = Wardrobe.profile(kind)
	var torso: Vector3 = p["torso"]
	var arm: float = float(p["arm"])
	var half_width: float = maxf(0.31 * torso.x, float(p["shoulder"]) + 0.14 * arm)
	return maxf(half_width, 0.17 * torso.z) * height_m / 1.9 + 0.025

## Exact 2D segment / expanded rectangle intersection including endpoints.
static func segment_hits_rect(a: Vector2, b: Vector2, lo: Vector2, hi: Vector2) -> bool:
	var d: Vector2 = b - a
	var enter: float = 0.0
	var leave: float = 1.0
	for axis: int in range(2):
		if absf(d[axis]) < 0.0000001:
			if a[axis] < lo[axis] or a[axis] > hi[axis]:
				return false
			continue
		var u: float = (lo[axis] - a[axis]) / d[axis]
		var v: float = (hi[axis] - a[axis]) / d[axis]
		enter = maxf(enter, minf(u, v))
		leave = minf(leave, maxf(u, v))
		if enter > leave:
			return false
	return true

static func route_clear(points: Array, set_b: RefCounted, radius: float) -> bool:
	if points.size() < 2:
		return false
	if set_b == null:
		return true
	for i: int in range(points.size() - 1):
		if not set_b._clear_line(points[i], points[i+1], radius):
			return false
	return true

## OBB based on the real mesh local bounds and current node transform.
## Trim the proximal upper arm to allow its intentional shoulder joint overlap.
static func box_for(mesh: MeshInstance3D, trim_shoulder: bool = false) -> Dictionary:
	var bb: AABB = mesh.get_aabb()
	if trim_shoulder:
		bb.size.y *= 0.48
	var xf: Transform3D = mesh.global_transform
	var size: Vector3 = bb.size * 0.5
	var axes: Array[Vector3] = [xf.basis.x.normalized(), xf.basis.y.normalized(), xf.basis.z.normalized()]
	var half: Vector3 = Vector3(size.x * xf.basis.x.length(), size.y * xf.basis.y.length(), size.z * xf.basis.z.length())
	return {"center": xf * bb.get_center(), "axes": axes, "half": half}

static func projection_radius(box: Dictionary, axis: Vector3) -> float:
	var h: Vector3 = box["half"]
	var axes: Array = box["axes"]
	return absf(axis.dot(axes[0])) * h.x + absf(axis.dot(axes[1])) * h.y + absf(axis.dot(axes[2])) * h.z

## Separating axis theorem for two oriented boxes; return approximate penetration depth.
static func overlap(a: Dictionary, b: Dictionary) -> float:
	var aa: Array = a["axes"]
	var ba: Array = b["axes"]
	var axes: Array = []
	axes.append_array(aa)
	axes.append_array(ba)
	for x: Vector3 in aa:
		for y: Vector3 in ba:
			var n: Vector3 = x.cross(y)
			if n.length_squared() > 0.000001:
				axes.append(n.normalized())
	var d: Vector3 = (b["center"] as Vector3) - (a["center"] as Vector3)
	var depth: float = INF
	for axis: Vector3 in axes:
		var sep: float = projection_radius(a, axis) + projection_radius(b, axis) - absf(d.dot(axis))
		if sep <= SKIN:
			return 0.0
		depth = minf(depth, sep - SKIN)
	return depth

static func mesh_named(parent: Node3D, node_name: String) -> MeshInstance3D:
	var n: MeshInstance3D = parent.get_node_or_null(NodePath(node_name)) as MeshInstance3D
	return n if n != null and n.mesh != null and n.visible else null

static func body_boxes(rig: Dictionary) -> Array:
	var out: Array = []
	for pair: Array in [["Spine", "TorsoMesh"], ["Head", "HeadMesh"]]:
		var m: MeshInstance3D = mesh_named(rig[pair[0]], pair[1])
		if m != null:
			out.append(box_for(m))
	return out

static func arm_score(rig: Dictionary, side: String, body: Array) -> float:
	var sum: float = 0.0
	for pair: Array in [["UpperArm", "UpperArmMesh"], ["Forearm", "ForearmMesh"], ["Hand", "HandMesh"], ["Hand", "Finger0"], ["Hand", "Finger3"]]:
		var m: MeshInstance3D = mesh_named(rig[pair[0]+side], pair[1])
		if m == null:
			continue
		var arm: Dictionary = box_for(m, pair[0] == "UpperArm")
		for obstacle: Dictionary in body:
			sum += overlap(arm, obstacle)
	return sum

## Runs after authored animation AND all IK, independently of previous evaluated time.
## Search nearby outward elbow poses. Preserve original when no overlap; prefer contact
## accuracy among collision-free candidates. If no candidate clears, keep least overlap
## and report. This is not a full articulated collision solver.
static func guard_arms(rig: Dictionary, world: Array = []) -> Dictionary:
	var body: Array = body_boxes(rig)
	var result: Dictionary = {"corrected": 0, "unresolved": 0, "world_unresolved": 0, "max_grip_shift_m": 0.0}
	if body.size() != 2:
		return result
	var obstacles: Array = body.duplicate()
	obstacles.append_array(world)
	for side: String in ["L", "R"]:
		var original: float = arm_score(rig, side, obstacles)
		if original <= 0.000001:
			continue
		var u: Node3D = rig["UpperArm"+side]
		var f: Node3D = rig["Forearm"+side]
		var grip: Node3D = rig["Grip"+side]
		var u0: Vector3 = u.rotation
		var f0: Vector3 = f.rotation
		var goal: Vector3 = grip.global_position
		var sign_out: float = -1.0 if side == "L" else 1.0
		var best_u: Vector3 = u0
		var best_f: Vector3 = f0
		var best_pen: float = original
		var best_cost: float = 0.0
		# Rotate the whole two-link chain around the shoulder->grip axis first.
		# This preserves the current grip position exactly (within float precision).
		var parent: Node3D = u.get_parent() as Node3D
		var axis: Vector3 = parent.to_local(goal) - u.position
		var base_basis: Basis = u.basis
		if axis.length_squared() > 0.000001:
			axis = axis.normalized()
			for twist: float in [0.20, -0.20, 0.40, -0.40, 0.65, -0.65, 0.90, -0.90, 1.20, -1.20, 1.55, -1.55]:
				u.basis = Basis(axis, twist) * base_basis
				var test_rotation: Vector3 = u.rotation
				# Bound non-authored twist and avoid inward extreme shoulder orientation.
				if absf(wrapf(test_rotation.y - u0.y, -PI, PI)) > 1.8:
					continue
				var pen_twist: float = arm_score(rig, side, obstacles)
				var twist_cost: float = absf(twist) * 0.04 + grip.global_position.distance_to(goal)
				if pen_twist < best_pen - 0.000001 or (absf(pen_twist - best_pen) <= 0.000001 and twist_cost < best_cost):
					best_pen = pen_twist
					best_cost = twist_cost
					best_u = u.rotation
					best_f = f.rotation
				if best_pen <= 0.000001:
					break
		u.rotation = u0
		f.rotation = f0
		# Fallback bounded local pose search if exact endpoint twist could not clear.
		if best_pen > 0.000001:
			for delta: float in [0.16, 0.32, 0.50, 0.75, 1.0]:
				for swing: float in [0.0, -0.20, 0.20]:
					for elbow: float in [0.0, -0.30, 0.30]:
						u.rotation = Vector3(u0.x + swing, u0.y, clampf(u0.z + sign_out * delta, -2.4, 2.4))
						f.rotation = Vector3(clampf(f0.x + elbow, 0.0, 2.6), f0.y, f0.z)
						var pen: float = arm_score(rig, side, obstacles)
						var cost: float = grip.global_position.distance_to(goal) + 0.04 * (delta + absf(swing) + absf(elbow))
						if pen < best_pen - 0.000001 or (absf(pen - best_pen) <= 0.000001 and cost < best_cost):
							best_pen = pen
							best_cost = cost
							best_u = u.rotation
							best_f = f.rotation
				if best_pen <= 0.000001:
					break
		u.rotation = best_u
		f.rotation = best_f
		if best_pen < original - 0.000001:
			result["corrected"] = int(result["corrected"]) + 1
		if arm_score(rig, side, body) > 0.000001:
			result["unresolved"] = int(result["unresolved"]) + 1
		if arm_score(rig, side, world) > 0.000001:
			result["world_unresolved"] = int(result["world_unresolved"]) + 1
		result["max_grip_shift_m"] = maxf(float(result["max_grip_shift_m"]), grip.global_position.distance_to(goal))
	return result
