extends RefCounted
## RC10: deterministic hand anchors and scripted ball trajectory.

static func grip_local(asset: Dictionary, hand: String) -> Vector3:
	for g: Dictionary in asset.get("grip_points", []):
		if str(g.get("hand", "any")) in [hand, "any"]:
			var a: Array = g.get("position", [0, 0, 0])
			if a.size() >= 3:
				return Vector3(float(a[0]), float(a[1]), float(a[2]))
	var sz: Array = asset.get("size_m", [0.1, 0.1, 0.1])
	var tags: Array = asset.get("tags", [])
	return Vector3(0, float(sz[1]) * (0.95 if tags.has("bag") or tags.has("container") else 0.35), 0)

static func reach_weight(t: float, start: float, contact: float, finish: float) -> float:
	var w: float = clampf((t - start) / maxf(0.001, contact - start), 0.0, 1.0) if t < contact else 1.0 - clampf((t - contact) / maxf(0.001, finish - contact), 0.0, 1.0)
	return w * w * (3.0 - 2.0 * w)

static func ball_arc(start: Vector3, finish: Vector3, elapsed: float, duration: float) -> Vector3:
	var u: float = clampf(elapsed / maxf(0.001, duration), 0.0, 1.0)
	# Deterministic stylized projectile, not a rigid-body simulation.
	return start.lerp(finish, u) + Vector3.UP * (0.5 * 9.81 * duration * duration * u * (1.0 - u))


## RC17B: reviewed procedural meshes only. Vehicles, containers, balls, and addon props retain legacy placement.
const SURFACE_IDS: Array[String] = ["prp_cup_01", "prp_banana_01", "prp_water_bottle_01", "prp_cinema_tickets_01", "prp_phone_01", "prp_apple_01", "prp_letter_01", "prp_book_01"]
const SURFACE_GAP_M: float = 0.001

static func surface_supported(asset: Dictionary, grip: Node3D, hand: String) -> bool:
	if hand not in ["left", "right"] or str(asset.get("id", "")) not in SURFACE_IDS or str(asset.get("builder", {}).get("kind", "")) == "glb":
		return false
	var palm: MeshInstance3D = grip.get_parent().get_node_or_null("HandMesh") as MeshInstance3D
	return palm != null and palm.visible and palm.mesh != null

## Continuous support-plane contact. Project the nominal grip to the outer
## supporting plane of the palm/finger bounds; no corner/sign branch jumps.
## This is a conservative support plane, not a finger grasp simulation.
static func surface_contact(grip: Node3D, b: Basis, hand: String) -> Vector3:
	var direction: Vector3 = b.x.normalized() * (1.0 if hand == "left" else -1.0)
	var nominal: Vector3 = grip.global_position
	var best_proj: float = -INF
	for node: Node in grip.get_parent().get_children():
		if not node is MeshInstance3D:
			continue
		var m: MeshInstance3D = node as MeshInstance3D
		if not (str(m.name) == "HandMesh" or str(m.name) == "Thumb" or str(m.name).begins_with("Finger")) or not m.visible or m.mesh == null:
			continue
		var box: AABB = m.mesh.get_aabb()
		var tr: Transform3D = m.global_transform
		var local_dir: Vector3 = tr.basis.transposed() * direction
		var half: Vector3 = box.size * 0.5
		var support: float = direction.dot(tr * box.get_center()) + absf(local_dir.x)*half.x + absf(local_dir.y)*half.y + absf(local_dir.z)*half.z
		best_proj = maxf(best_proj, support)
	return nominal + direction * (best_proj - direction.dot(nominal) + SURFACE_GAP_M) if best_proj > -INF else nominal


## Place cup/banana forward of the palm during carry, not toward the torso.
## Fixed-slot transitions interpolate to/from the authored slot yaw.
static func carry_yaw(asset: Dictionary, actor_yaw: float, hand: String) -> float:
	if str(asset.get("id", "")) in ["prp_cup_01", "prp_banana_01"]:
		return actor_yaw + (PI*0.5 if hand == "left" else -PI*0.5)
	return actor_yaw

static func surface_mount(grip: Node3D, b: Basis, asset: Dictionary, hand: String) -> Transform3D:
	var contact: Vector3 = surface_contact(grip, b, hand)
	return Transform3D(b, contact - b * grip_local(asset, hand))
