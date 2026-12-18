extends RefCounted
## RC19 ClipRetarget: humanoid animation (glTF/GLB: Quaternius UAL, Mixamo-style, UE-style or Godot humanoid
## bone names) -> blocky_v1 pose keys. Direction matching per segment (no bone-roll assumptions), so any
## humanoid proportions work. Root motion is dropped (BlockStory routes move the actor).
## Output clip: blockstory.retarget_clip/1 {id, source, fps, duration, loop, keys{name: [values per frame]}}.
const KEYS: Array[String] = ["hips_x", "hips_z", "hips_y", "hips_pitch", "hips_roll", "body_yaw", "spine_pitch", "neck_pitch", "neck_yaw", "neck_roll",
	"arm_l_swing", "arm_l_out", "elbow_l", "arm_r_swing", "arm_r_out", "elbow_r",
	"leg_l_swing", "knee_l", "leg_r_swing", "knee_r", "foot_l_pitch", "foot_r_pitch", "leg_l_roll", "leg_r_roll"]
const HIPS_Y: float = 0.70

## joint -> accepted bone names (lower-case, without "mixamorig:" style prefixes)
const ALIASES: Dictionary = {
	"hips": ["hips", "pelvis", "root_hips", "hip"],
	"spine": ["spine", "spine_01", "spine1", "spine.001", "spine_02", "chest"],
	"neck": ["neck", "neck_01", "neck1"],
	"head": ["head"],
	"upperarm_l": ["leftupperarm", "upperarm_l", "leftarm", "upper_arm.l", "arm_l", "l_upperarm"],
	"forearm_l": ["leftlowerarm", "lowerarm_l", "leftforearm", "forearm.l", "forearm_l", "l_forearm"],
	"hand_l": ["lefthand", "hand_l", "hand.l", "l_hand"],
	"upperarm_r": ["rightupperarm", "upperarm_r", "rightarm", "upper_arm.r", "arm_r", "r_upperarm"],
	"forearm_r": ["rightlowerarm", "lowerarm_r", "rightforearm", "forearm.r", "forearm_r", "r_forearm"],
	"hand_r": ["righthand", "hand_r", "hand.r", "r_hand"],
	"thigh_l": ["leftupperleg", "thigh_l", "leftupleg", "thigh.l", "upperleg_l", "l_thigh"],
	"shin_l": ["leftlowerleg", "calf_l", "leftleg", "shin.l", "lowerleg_l", "l_calf"],
	"foot_l": ["leftfoot", "foot_l", "foot.l", "l_foot"],
	"toe_l": ["lefttoes", "ball_l", "lefttoebase", "toe.l", "toes_l", "l_toe"],
	"thigh_r": ["rightupperleg", "thigh_r", "rightupleg", "thigh.r", "upperleg_r", "r_thigh"],
	"shin_r": ["rightlowerleg", "calf_r", "rightleg", "shin.r", "lowerleg_r", "r_calf"],
	"foot_r": ["rightfoot", "foot_r", "foot.r", "r_foot"],
	"toe_r": ["righttoes", "ball_r", "righttoebase", "toe.r", "toes_r", "r_toe"],
}
const REQUIRED: Array[String] = ["hips", "spine", "neck", "head", "upperarm_l", "forearm_l", "hand_l", "upperarm_r", "forearm_r", "hand_r",
	"thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r"]


static func _norm_name(n: String) -> String:
	var s: String = n.to_lower()
	if s.contains(":"):
		s = s.get_slice(":", s.get_slice_count(":") - 1)
	return s.replace(" ", "").replace("-", "_")


## Map skeleton bone indices to joints. Returns {} if a required joint is missing.
static func map_bones(skel: Skeleton3D) -> Dictionary:
	var by_name: Dictionary = {}
	for i: int in range(skel.get_bone_count()):
		by_name[_norm_name(skel.get_bone_name(i))] = i
	var out: Dictionary = {}
	for j: String in ALIASES.keys():
		for cand: String in ALIASES[j]:
			if by_name.has(cand):
				out[j] = by_name[cand]
				break
	for r: String in REQUIRED:
		if not out.has(r):
			return {"missing": r}
	return out


## Frame with columns (right, up, back) — the blocky rig convention (+X right, +Y up, -Z forward).
static func frame(right: Vector3, up_hint: Vector3) -> Basis:
	var r: Vector3 = right.normalized()
	var u: Vector3 = (up_hint - r * up_hint.dot(r)).normalized()
	var b: Vector3 = r.cross(u).normalized()
	return Basis(r, u, b)


static func _limb(d: Vector3, side_sign: float) -> Vector2:
	# d: unit segment direction in the parent frame. Inverse of Rx(swing)*Rz(+-out) applied to (0,-1,0).
	var lateral: float = clampf(d.x * side_sign, -1.0, 1.0)
	var out_a: float = asin(lateral)
	var swing: float = atan2(-d.z, -d.y)
	return Vector2(swing, out_a)


## Joint world positions (+ head forward vector, rest pelvis height) -> blocky_v1 pose keys.
## p keys: hips, spine (first spine joint), neck, head, upperarm_l/r, forearm_l/r, hand_l/r, thigh_l/r, shin_l/r, foot_l/r, toe_l/r (optional),
## head_fwd (unit forward of the head), root_fwd (unit forward of the character), rest_hips_y.
static func decompose(p: Dictionary) -> Dictionary:
	var k: Dictionary = {}
	var up: Vector3 = Vector3.UP
	var root_fwd: Vector3 = p["root_fwd"]
	var root: Basis = frame(up.cross(-root_fwd), up)          # right = up x back
	# Torso frames: rest-relative bone rotation applied to the upright root frame when the source gives it
	# (real rigs have tilted pelvis/spine bones at rest); otherwise built from joint positions.
	var hips_f: Basis = (p["hips_delta"] as Basis) * root if p.has("hips_delta") else frame((p["thigh_r"] as Vector3) - (p["thigh_l"] as Vector3), (p["spine"] as Vector3) - (p["hips"] as Vector3))
	var chest_f: Basis = (p["chest_delta"] as Basis) * root if p.has("chest_delta") else frame((p["upperarm_r"] as Vector3) - (p["upperarm_l"] as Vector3), (p["neck"] as Vector3) - (p["spine"] as Vector3))
	# pelvis orientation relative to the root
	var hl: Basis = root.inverse() * hips_f
	var hip_up: Vector3 = hl.y
	k["hips_pitch"] = atan2(-hip_up.z, hip_up.y)
	k["hips_roll"] = atan2(-hip_up.x, hip_up.y)
	k["body_yaw"] = atan2(-hl.x.z, hl.x.x)
	k["hips_y"] = (float((p["hips"] as Vector3).y) / maxf(0.01, float(p["rest_hips_y"])) - 1.0) * HIPS_Y
	# pelvis sway in the root frame (source units scaled to the rig: rest pelvis height -> HIPS_Y)
	k["hips_x"] = 0.0
	k["hips_z"] = 0.0
	if p.has("rest_hips"):
		var dh: Vector3 = root.inverse() * ((p["hips"] as Vector3) - (p["rest_hips"] as Vector3))
		var sc: float = HIPS_Y / maxf(0.01, float(p["rest_hips_y"]))
		k["hips_x"] = dh.x * sc
		k["hips_z"] = dh.z * sc
	# The blocky rig has ONE rigid pelvis and ONE rigid torso: rebuild exactly the frames the rig will show,
	# so limbs keep their world direction even though a multi-bone spine is collapsed into one joint.
	var hips_b: Basis = root * Basis.from_euler(Vector3(-float(k["hips_pitch"]), float(k["body_yaw"]), float(k["hips_roll"])))
	if p.has("torso_vec"):
		var tv: Vector3 = (hips_b.inverse() * (p["torso_vec"] as Vector3)).normalized()
		k["spine_pitch"] = atan2(-tv.z, tv.y) - float(p.get("torso_rest_pitch", 0.0))
	else:
		var cl: Basis = hips_f.inverse() * chest_f
		k["spine_pitch"] = atan2(-cl.y.z, cl.y.y)
	var chest_b: Basis = hips_b * Basis.from_euler(Vector3(-float(k["spine_pitch"]), 0.0, 0.0))
	if p.has("hips_delta"):
		hips_f = hips_b
		chest_f = chest_b
	# head relative to the chest
	var hf: Vector3 = (chest_f.inverse() * (p["head_fwd"] as Vector3)).normalized()
	k["neck_yaw"] = atan2(-hf.x, -hf.z)
	k["neck_pitch"] = asin(clampf(-hf.y, -1.0, 1.0))
	k["neck_roll"] = 0.0
	# arms in the chest frame, legs in the pelvis frame
	for s: String in ["l", "r"]:
		var sg: float = -1.0 if s == "l" else 1.0
		var ua: Vector3 = (chest_f.inverse() * ((p["forearm_" + s] as Vector3) - (p["upperarm_" + s] as Vector3))).normalized()
		var fa: Vector3 = (chest_f.inverse() * ((p["hand_" + s] as Vector3) - (p["forearm_" + s] as Vector3))).normalized()
		var a: Vector2 = _limb(ua, sg)
		k["arm_" + s + "_swing"] = a.x
		k["arm_" + s + "_out"] = a.y
		k["elbow_" + s] = ua.angle_to(fa)
		var th: Vector3 = (hips_f.inverse() * ((p["shin_" + s] as Vector3) - (p["thigh_" + s] as Vector3))).normalized()
		var sh: Vector3 = (hips_f.inverse() * ((p["foot_" + s] as Vector3) - (p["shin_" + s] as Vector3))).normalized()
		var lg: Vector2 = _limb(th, 1.0)
		k["leg_" + s + "_swing"] = lg.x
		k["leg_" + s + "_roll"] = asin(clampf(th.x, -1.0, 1.0))
		k["knee_" + s] = th.angle_to(sh)
		k["foot_" + s + "_pitch"] = 0.0
		if p.has("toe_" + s):
			# toe direction in the shin frame: 0 when the foot points straight forward from a vertical shin
			var tf: Vector3 = (hips_f.inverse() * ((p["toe_" + s] as Vector3) - (p["foot_" + s] as Vector3))).normalized()
			var shin_pitch: float = atan2(sh.z, -sh.y)
			k["foot_" + s + "_pitch"] = clampf(atan2(tf.y, -tf.z) + shin_pitch, -1.2, 1.2)
	return k


## Load a glTF/GLB file and convert every animation it contains. Returns {ok, clips[], error}.
static func convert_file(path: String, fps: int, host: Node) -> Dictionary:
	var doc: GLTFDocument = GLTFDocument.new()
	var st: GLTFState = GLTFState.new()
	if doc.append_from_file(path, st) != OK:
		return {"ok": false, "error": "cannot read glTF: " + path}
	var scene: Node = doc.generate_scene(st)
	if scene == null:
		return {"ok": false, "error": "empty glTF scene"}
	host.add_child(scene)
	var skels: Array[Node] = scene.find_children("*", "Skeleton3D", true, false)
	var players: Array[Node] = scene.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		scene.queue_free()
		return {"ok": false, "error": "no AnimationPlayer (file has no animation)"}
	var ap: AnimationPlayer = players[0]
	# Joint source: a skinned Skeleton3D, or (glTF without skin) plain Node3D joints with humanoid names.
	var skel: Skeleton3D = null
	var bones: Dictionary = {}
	var nodes: Dictionary = {}
	for sk_node: Node in skels:
		var m: Dictionary = map_bones(sk_node as Skeleton3D)
		if not m.has("missing"):
			skel = sk_node as Skeleton3D
			bones = m
			break
	if skel == null:
		nodes = map_nodes(scene)
		if nodes.has("missing"):
			scene.queue_free()
			return {"ok": false, "error": "humanoid joint not found: " + str(nodes["missing"])}
	var src: Dictionary = {"skel": skel, "bones": bones, "nodes": nodes}
	if skel != null:
		skel.reset_bone_poses()
	var rest: Dictionary = _points_of(src)
	var lr: Vector3 = (rest["thigh_r"] as Vector3) - (rest["thigh_l"] as Vector3)
	# forward = up x right (right-handed: right=+X gives forward=-Z)
	var rest_fwd: Vector3 = Vector3.UP.cross(Vector3(lr.x, 0.0, lr.z).normalized())
	var head_rest: Basis = _head_basis(src)
	var chest_bone: int = -1
	if skel != null:
		chest_bone = skel.get_bone_parent(int(bones["upperarm_l"]))
		if chest_bone >= 0 and not _norm_name(skel.get_bone_name(chest_bone)).begins_with("spine") and not _norm_name(skel.get_bone_name(chest_bone)).contains("chest"):
			chest_bone = skel.get_bone_parent(chest_bone)      # clavicle -> spine_03 / chest
	var hips_rest: Basis = _bone_basis(skel, int(bones["hips"])) if skel != null else Basis.IDENTITY
	var tv_rest: Vector3 = (rest["neck"] as Vector3) - (rest["spine"] as Vector3)
	var rf_basis: Basis = frame(Vector3.UP.cross(-rest_fwd), Vector3.UP)
	var tvr: Vector3 = (rf_basis.inverse() * tv_rest).normalized()
	var torso_rest_pitch: float = atan2(-tvr.z, tvr.y)
	var chest_rest: Basis = _bone_basis(skel, chest_bone) if chest_bone >= 0 else Basis.IDENTITY
	var rest_hips_y: float = float((rest["hips"] as Vector3).y)
	var clips: Array = []
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for an: StringName in ap.get_animation_list():
		var anim: Animation = ap.get_animation(an)
		if anim == null or anim.length <= 0.05 or str(an) == "RESET":
			continue
		ap.play(an)
		var n: int = maxi(2, int(round(anim.length * fps)) + 1)
		var keys: Dictionary = {}
		for kk: String in KEYS:
			keys[kk] = []
		for fi: int in range(n):
			var t: float = minf(anim.length, float(fi) / float(fps))
			ap.seek(t, true)
			var pts: Dictionary = _points_of(src)
			pts["head_fwd"] = (_head_basis(src) * head_rest.inverse()) * rest_fwd
			if skel != null:
				pts["hips_delta"] = _bone_basis(skel, int(bones["hips"])) * hips_rest.inverse()
				pts["torso_vec"] = (pts["neck"] as Vector3) - (pts["spine"] as Vector3)
				pts["torso_rest_pitch"] = torso_rest_pitch
				if chest_bone >= 0:
					pts["chest_delta"] = _bone_basis(skel, chest_bone) * chest_rest.inverse()
			pts["root_fwd"] = rest_fwd
			pts["rest_hips_y"] = rest_hips_y
			pts["rest_hips"] = rest["hips"]
			var k: Dictionary = decompose(pts)
			for kk2: String in KEYS:
				(keys[kk2] as Array).append(snappedf(float(k.get(kk2, 0.0)), 0.0001))
		_stabilize(keys)
		var loop: bool = anim.loop_mode != Animation.LOOP_NONE
		clips.append({"format": "blockstory.retarget_clip/1", "name": str(an), "source": path.get_file(), "fps": fps,
			"duration": anim.length, "loop": loop, "keys": keys, "joint_source": "skin" if skel != null else "nodes"})
	scene.queue_free()
	return {"ok": true, "clips": clips}


## Temporal clean-up of a decomposed clip:
## 1) angles are unwrapped (no 2*pi jumps when a body flips, e.g. roll, death, knockback);
## 2) arm/leg swing is undefined when the limb points straight sideways (cos(out) ~ 0): there the swing
##    follows the neighbouring well-defined frames instead of jumping (gimbal singularity of swing/out).
static func _stabilize(keys: Dictionary) -> void:
	# (swing, out) and (swing + pi, pi - out) give the same limb direction; keep the branch closest to the
	# previous frame so a limb passing overhead or behind does not flip by ~pi in one frame.
	for pair0: Array in [["arm_l_swing", "arm_l_out"], ["arm_r_swing", "arm_r_out"]]:
		var sw0: Array = keys[pair0[0]]
		var ou0: Array = keys[pair0[1]]
		for i0: int in range(1, sw0.size()):
			var ps: float = float(sw0[i0 - 1])
			var po: float = float(ou0[i0 - 1])
			var a_s: float = float(sw0[i0])
			var a_o: float = float(ou0[i0])
			var b_s: float = a_s + PI
			var b_o: float = PI - a_o
			var da: float = absf(wrapf(a_s - ps, -PI, PI)) + absf(wrapf(a_o - po, -PI, PI))
			var db: float = absf(wrapf(b_s - ps, -PI, PI)) + absf(wrapf(b_o - po, -PI, PI))
			if db + 0.05 < da:
				sw0[i0] = b_s
				ou0[i0] = b_o
	for k: String in keys.keys():
		if k in ["hips_x", "hips_z", "hips_y"]:
			continue
		var a: Array = keys[k]
		for i: int in range(1, a.size()):
			var d: float = float(a[i]) - float(a[i - 1])
			a[i] = float(a[i]) - TAU * roundf(d / TAU)
	for pair: Array in [["arm_l_swing", "arm_l_out"], ["arm_r_swing", "arm_r_out"], ["leg_l_swing", "leg_l_roll"], ["leg_r_swing", "leg_r_roll"]]:
		var sw: Array = keys[pair[0]]
		var ou: Array = keys[pair[1]]
		var n: int = sw.size()
		var w: PackedFloat32Array = PackedFloat32Array()
		w.resize(n)
		for i2: int in range(n):
			# confidence of the swing angle: 0 when the limb is horizontal-sideways, 1 when |cos(out)| >= 0.35
			w[i2] = clampf(absf(cos(float(ou[i2]))) / 0.35, 0.0, 1.0)
		var out_sw: Array = sw.duplicate()
		for i3: int in range(n):
			if w[i3] >= 1.0:
				continue
			# confidence-weighted average over a +-4 frame window, unwrapped around the centre value
			var acc: float = 0.0
			var wsum: float = 0.0
			for j: int in range(maxi(0, i3 - 4), mini(n, i3 + 5)):
				var wj: float = w[j] * w[j] + 0.0001
				acc += (float(sw[i3]) + wrapf(float(sw[j]) - float(sw[i3]), -PI, PI)) * wj
				wsum += wj
			out_sw[i3] = lerpf(acc / wsum, float(sw[i3]), w[i3])
		keys[pair[0]] = out_sw
	# Remaining one-frame jumps of orientation-type angles (never bend angles) are representation flips:
	# bridge them with a min-jerk window of +-3 frames so the blocky limb box does not spin.
	for k3: String in ["arm_l_swing", "arm_l_out", "arm_r_swing", "arm_r_out", "leg_l_swing", "leg_r_swing", "leg_l_roll", "leg_r_roll", "neck_yaw", "body_yaw", "neck_pitch", "hips_roll", "hips_pitch", "foot_l_pitch", "foot_r_pitch"]:
		var arr3: Array = keys[k3]
		var n3: int = arr3.size()
		for i5: int in range(1, n3):
			if absf(float(arr3[i5]) - float(arr3[i5 - 1])) <= 0.6:
				continue
			var a0: int = maxi(0, i5 - 4)
			var b0: int = mini(n3 - 1, i5 + 3)
			var va: float = float(arr3[a0])
			var vb: float = float(arr3[b0])
			for m: int in range(a0 + 1, b0):
				var u: float = float(m - a0) / float(b0 - a0)
				arr3[m] = va + (vb - va) * u * u * u * (10.0 + u * (-15.0 + 6.0 * u))
	for k2: String in keys.keys():
		var arr: Array = keys[k2]
		for i4: int in range(arr.size()):
			arr[i4] = snappedf(float(arr[i4]), 0.0001)


static func map_nodes(scene: Node) -> Dictionary:
	var by_name: Dictionary = {}
	for n: Node in scene.find_children("*", "Node3D", true, false):
		var key: String = _norm_name(str(n.name))
		if not by_name.has(key):
			by_name[key] = n
	var out: Dictionary = {}
	for j: String in ALIASES.keys():
		for cand: String in ALIASES[j]:
			if by_name.has(cand):
				out[j] = by_name[cand]
				break
	for r: String in REQUIRED:
		if not out.has(r):
			return {"missing": r}
	return out


static func _points_of(src: Dictionary) -> Dictionary:
	if src["skel"] != null:
		return _joint_points(src["skel"], src["bones"])
	var out: Dictionary = {}
	for j: String in (src["nodes"] as Dictionary).keys():
		out[j] = (src["nodes"][j] as Node3D).global_position
	return out


static func _head_basis(src: Dictionary) -> Basis:
	if src["skel"] != null:
		var sk: Skeleton3D = src["skel"]
		return (sk.global_transform.basis * sk.get_bone_global_pose(int(src["bones"]["head"])).basis).orthonormalized()
	return (src["nodes"]["head"] as Node3D).global_transform.basis.orthonormalized()


static func _bone_basis(skel: Skeleton3D, i: int) -> Basis:
	return (skel.global_transform.basis * skel.get_bone_global_pose(i).basis).orthonormalized()


static func _joint_points(skel: Skeleton3D, bones: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var xf: Transform3D = skel.global_transform
	for j: String in bones.keys():
		out[j] = xf * skel.get_bone_global_pose(int(bones[j])).origin
	return out


## Sample a retarget clip (linear between frames; Catmull-Rom would overshoot at contacts).
static func sample(clip: Dictionary, t: float) -> Dictionary:
	var fps: float = float(clip["fps"])
	var keys: Dictionary = clip["keys"]
	var n: int = (keys["hips_y"] as Array).size()
	var x: float = t * fps
	if bool(clip.get("loop", false)):
		x = fposmod(x, float(n - 1))
	x = clampf(x, 0.0, float(n - 1))
	var i0: int = floori(x)
	var i1: int = mini(i0 + 1, n - 1)
	var u: float = x - float(i0)
	var out: Dictionary = {}
	for k: String in keys.keys():
		var arr: Array = keys[k]
		out[k] = lerpf(float(arr[i0]), float(arr[i1]), u)
	return out
