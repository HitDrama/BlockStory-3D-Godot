extends RefCounted
## Observational QC, never a PASS certificate. Only consecutive newly rendered frames.
var previous: Dictionary = {}
var actors: Dictionary = {}
const JOINTS: Array[String] = ["Hips","Spine","Neck","UpperArmL","UpperArmR","ForearmL","ForearmR","ThighL","ThighR","ShinL","ShinR","FootL","FootR"]

func sample(pl: Node3D, t: float, fps: int) -> void:
	var current: Dictionary = {}
	var shot: int = pl.shot_at(t)
	for cid: String in pl.chars.keys():
		var c: Node3D = pl.chars[cid]
		var rig: Dictionary = c.get("rig")
		var angles: Dictionary = {}
		for j: String in JOINTS:
			if rig.has(j):
				var n: Node3D = rig[j]
				angles[j] = n.basis.orthonormalized().get_rotation_quaternion()
		var row: Dictionary = {"t":t,"shot":shot,"instance":c.get_instance_id(),"root":c.global_position,"angles":angles}
		current[cid] = row
		var stats: Dictionary = actors.get(cid,{"compared_frames":0,"max_joint_deg_s":0.0,"max_joint":"","max_joint_time_s":0.0,"high_joint_velocity_frames":0,"max_root_m_s":0.0,"rate_limited_frames":0,"max_raw_arm_deg_s":0.0,"max_use_contact_error_m":0.0,"use_contact_samples":0})
		var prev: Dictionary = previous.get(cid,{})
		if not prev.is_empty() and int(prev["shot"]) == shot and int(prev["instance"]) == int(row["instance"]) and absf(t-float(prev["t"])-1.0/float(fps)) < 0.0005:
			var max_rate: float = 0.0
			for j: String in angles.keys():
				if not prev["angles"].has(j):
					continue
				var q: Quaternion = angles[j]
				var pq: Quaternion = prev["angles"][j]
				var rate: float = rad_to_deg(q.angle_to(pq))*float(fps)
				max_rate = maxf(max_rate,rate)
				if rate > float(stats["max_joint_deg_s"]):
					stats["max_joint_deg_s"] = rate
					stats["max_joint"] = j
					stats["max_joint_time_s"] = t
			stats["compared_frames"] = int(stats["compared_frames"])+1
			if max_rate > 720.0:
				stats["high_joint_velocity_frames"] = int(stats["high_joint_velocity_frames"])+1
			stats["max_root_m_s"] = maxf(float(stats["max_root_m_s"]),c.global_position.distance_to(prev["root"])*float(fps))
		var guard: Dictionary = pl._arm_review.get(cid,{})
		if int(guard.get("limited_joints",0)) > 0:
			stats["rate_limited_frames"] = int(stats["rate_limited_frames"])+1
		stats["max_raw_arm_deg_s"] = maxf(float(stats["max_raw_arm_deg_s"]),float(guard.get("raw_joint_deg_s",0.0)))
		if guard.has("mouth_error_m"):
			stats["use_contact_samples"] = int(stats["use_contact_samples"])+1
			stats["max_use_contact_error_m"] = maxf(float(stats["max_use_contact_error_m"]),float(guard["mouth_error_m"]))
		actors[cid] = stats
	previous = current

func report() -> Dictionary:
	return {"scope":"consecutive new frames within same shot and actor instance; local joint angular speeds; 720 deg/s is a diagnostic threshold, not a failure criterion", "actors":actors}
