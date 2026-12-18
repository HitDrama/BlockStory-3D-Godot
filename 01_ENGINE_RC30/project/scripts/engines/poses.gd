extends RefCounted
## Tu the thu tuc cho rig blocky_v1 (ban xem truoc V0.4; Animation Engine day du o V0.5).
## Quy uoc khoa (radian / met):
##   swing duong = vung chi ra TRUOC; out duong = dang ra XA than; elbow/knee duong = gap
##   hips_pitch duong = cui ve truoc; neck_pitch duong = cui dau; neck_yaw duong = quay sang trai nhan vat

const MotionClips: GDScript = preload("res://scripts/engines/motion_clips.gd")
const ActionsLib: GDScript = preload("res://scripts/engines/actions_lib.gd")
const RetargetLib: GDScript = preload("res://scripts/engines/retarget_lib.gd")
const KEYS: Array[String] = ["hips_y", "hips_pitch", "hips_roll", "body_yaw", "spine_pitch", "neck_pitch", "neck_yaw", "neck_roll",
	"arm_l_swing", "arm_l_out", "elbow_l", "arm_r_swing", "arm_r_out", "elbow_r",
	"leg_l_swing", "knee_l", "leg_r_swing", "knee_r", "foot_l_pitch", "foot_r_pitch", "mouth", "leg_l_roll", "leg_r_roll", "leg_l_twist", "leg_r_twist", "hips_x", "hips_z"]

const ACTIONS: Array[String] = ["act_idle", "act_walk", "act_run", "act_talk_gesture", "act_wave", "act_point",
	"act_sit", "act_stand_up", "act_jump", "act_shrug"]


static func zero() -> Dictionary:
	var p: Dictionary = {}
	for k: String in KEYS:
		p[k] = 0.0
	p["arm_l_out"] = 0.05
	p["arm_r_out"] = 0.05
	return p


static func evaluate(action: String, t: float) -> Dictionary:
	if RetargetLib.has(action):
		var rp: Dictionary = idle(t)
		var rk: Dictionary = RetargetLib.sample(action, t)
		for key0: String in rk.keys():
			rp[key0] = rk[key0]
		return rp
	if MotionClips.has(action):
		var clip_pose: Dictionary = idle(t)
		var clip_channels: Dictionary = MotionClips.sample(action,t)
		for key: String in clip_channels.keys():
			clip_pose[key] = clip_channels[key]
		return clip_pose
	match action:
		"act_idle": return idle(t)
		"act_walk": return gait(t, 1.0, 0.55, 0.025, 0.04)
		"act_run": return run(t)
		"act_talk_gesture": return talk(t)
		"act_wave": return wave(t)
		"act_point": return point(t)
		"act_sit": return sit(t)
		"act_stand_up": return stand_up(t)
		"act_jump": return jump(t)
		"act_shrug": return shrug(t)
	if ActionsLib.has(action):
		return lib(action, t)
	return idle(t)


## V0.8: hanh dong tu thu vien keyframe (actions_lib.gd) chong len tu the nen.
static func lib(action: String, t: float) -> Dictionary:
	if ActionsLib.GAITS.has(action):
		return ActionsLib.gait(action, t, zero())
	var base_kind: String = str(ActionsLib.A[action].get("base", "idle"))
	var p: Dictionary = lie(t) if base_kind == "lie" else idle(t)
	var ch: Dictionary = ActionsLib.channels(action, t)
	for k: String in ch.keys():
		p[k] = ch[k]
	# hong nghieng thi chan cung nghieng theo (chan la con cua hong): bu lai de ban chan van o duoi nguoi
	if base_kind != "lie":
		var hp: float = float(p.get("hips_pitch", 0.0))
		p["leg_l_swing"] = float(p.get("leg_l_swing", 0.0)) + hp
		p["leg_r_swing"] = float(p.get("leg_r_swing", 0.0)) + hp
	return p


static func lie(t: float) -> Dictionary:
	var p: Dictionary = zero()
	p["hips_pitch"] = -1.5708
	p["hips_y"] = -0.08
	p["spine_pitch"] = sin(t * 1.6) * 0.012
	return p


## Tron hai tu the (crossfade). w = 0 -> a, w = 1 -> b.
static func blend(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	var out: Dictionary = {}
	for k: String in KEYS:
		var dv: float = 0.05 if k.ends_with("_out") else 0.0
		out[k] = lerpf(float(a.get(k, dv)), float(b.get(k, dv)), w)
	return out


## Chong lop than tren (upper) cua hanh dong len tu the nen (vd vua di vua noi, vua ngoi vua an).
static func layer_upper(base: Dictionary, action: String, t: float, weight: float = 1.0) -> Dictionary:
	var out: Dictionary = base.duplicate()
	var ch: Dictionary = MotionClips.sample(action,t)
	if not ch.is_empty():
		for k: String in ActionsLib.UPPER_KEYS:
			if ch.has(k):
				out[k] = lerpf(float(base.get(k,0.0)),float(ch[k]),weight)
		return out
	ch = ActionsLib.channels(action, t) if ActionsLib.A.has(action) else {}
	# RC08: built-in gestures also need upper-body channels; previously wave/point/shrug were no-ops here.
	match action:
		"act_talk_gesture": ch = talk(t)
		"act_wave": ch = wave(t)
		"act_point": ch = point(t)
		"act_shrug": ch = shrug(t)
	for k: String in ActionsLib.UPPER_KEYS:
		if ch.has(k):
			out[k] = lerpf(float(base.get(k, 0.0)), float(ch[k]), weight)
	return out


static func idle(t: float) -> Dictionary:
	var p: Dictionary = zero()
	var b: float = sin(t * 2.0) * 0.006
	p["hips_y"] = b
	p["arm_l_out"] = 0.06 + b
	p["arm_r_out"] = 0.06 + b
	p["neck_pitch"] = sin(t * 0.7) * 0.03
	p["spine_pitch"] = sin(t * 1.25) * 0.012
	p["neck_roll"] = sin(t * 0.43 + 0.4) * 0.018
	return p


static func gait(t: float, freq: float, amp: float, bob: float, lean: float) -> Dictionary:
	var p: Dictionary = zero()
	var ph: float = t * TAU * freq
	var s: float = sin(ph)
	p["hips_y"] = absf(cos(ph)) * bob
	p["hips_pitch"] = lean
	p["leg_l_swing"] = s * amp
	p["leg_r_swing"] = -s * amp
	# Smooth swing-phase knee flexion and slightly delayed arm swing.
	p["knee_l"] = pow(maxf(0.0, -sin(ph - 0.45)), 2.0) * amp * 1.5
	p["knee_r"] = pow(maxf(0.0, sin(ph - 0.45)), 2.0) * amp * 1.5
	var arm: float = sin(ph - 0.18) * amp * 0.76
	p["arm_l_swing"] = -arm
	p["arm_r_swing"] = arm
	p["elbow_l"] = 0.27 + 0.14 * maxf(0.0, -s)
	p["elbow_r"] = 0.27 + 0.14 * maxf(0.0, s)
	p["hips_roll"] = sin(ph) * amp * 0.055
	p["body_yaw"] = sin(ph - 0.12) * amp * 0.10
	p["spine_pitch"] = sin(ph * 2.0) * amp * 0.025
	p["neck_yaw"] = -float(p["body_yaw"]) * 0.70
	p["neck_roll"] = -float(p["hips_roll"]) * 0.70
	p["neck_pitch"] = -lean * 0.45 + sin(ph * 2.0 - 0.2) * amp * 0.018
	return p


static func run(t: float) -> Dictionary:
	var p: Dictionary = gait(t, 1.6666667, 0.9, 0.06, 0.18)
	p["elbow_l"] = 1.30 + 0.12 * sin(t * TAU / 0.6)
	p["elbow_r"] = 1.30 - 0.12 * sin(t * TAU / 0.6)
	return p


static func talk(t: float) -> Dictionary:
	var p: Dictionary = idle(t)
	p["neck_pitch"] = sin(t * 5.0) * 0.06
	p["arm_l_swing"] = 0.5 + sin(t * 2.3) * 0.25
	p["elbow_l"] = 1.0 + sin(t * 3.1) * 0.3
	p["arm_r_swing"] = 0.4 + sin(t * 2.9 + 1.0) * 0.25
	p["elbow_r"] = 0.9
	p["mouth"] = absf(sin(t * 11.0))
	return p


static func wave(t: float) -> Dictionary:
	var p: Dictionary = idle(t)
	p["arm_r_out"] = 2.6 + sin(t * 9.0) * 0.35
	p["arm_r_swing"] = 0.0
	p["elbow_r"] = 0.0
	p["neck_yaw"] = -0.1
	return p


static func point(t: float) -> Dictionary:
	var p: Dictionary = idle(t)
	p["arm_r_swing"] = 1.5
	p["arm_r_out"] = 0.0
	p["elbow_r"] = 0.0
	p["hips_pitch"] = 0.04
	return p


static func sit(t: float) -> Dictionary:
	var k: float = clampf(t / 0.8, 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var p: Dictionary = idle(t)
	p["hips_y"] = -0.22 * k
	p["leg_l_swing"] = 1.5 * k
	p["leg_r_swing"] = 1.5 * k
	p["knee_l"] = 1.5 * k
	p["knee_r"] = 1.5 * k
	p["arm_l_swing"] = 0.4 * k
	p["arm_r_swing"] = 0.4 * k
	p["elbow_l"] = 0.8 * k
	p["elbow_r"] = 0.8 * k
	return p


static func stand_up(t: float) -> Dictionary:
	return sit(maxf(0.0, 0.8 - t))


## V0.8: nhay theo keyframe noi muot (ban cu doi tu the dot ngot giua cac pha).
const JUMP_KEYS: Array = [
	[0.0, {}],
	[0.22, {"hips_y": -0.15, "leg_l_swing": 0.5, "leg_r_swing": 0.5, "knee_l": 1.0, "knee_r": 1.0, "hips_pitch": 0.25, "arm_l_swing": -0.5, "arm_r_swing": -0.5}],
	[0.36, {"hips_y": 0.3, "arm_l_out": 1.4, "arm_r_out": 1.4, "leg_l_swing": 0.1, "knee_l": 0.2, "knee_r": 0.15, "mouth": 0.5}],
	[0.55, {"hips_y": 0.6, "arm_l_out": 2.6, "arm_r_out": 2.6, "leg_l_swing": 0.3, "knee_l": 0.5, "knee_r": 0.3, "mouth": 0.6}],
	[0.78, {"hips_y": 0.18, "arm_l_out": 1.5, "arm_r_out": 1.5, "leg_l_swing": 0.2, "leg_r_swing": 0.1, "knee_l": 0.4, "knee_r": 0.3, "mouth": 0.3}],
	[0.88, {"hips_y": -0.12, "arm_l_out": 0.4, "arm_r_out": 0.4, "leg_l_swing": 0.35, "leg_r_swing": 0.35, "knee_l": 0.7, "knee_r": 0.7}],
	[1.0, {}],
]


static func jump(t: float) -> Dictionary:
	var u: float = clampf(t, 0.0, 1.0)
	var p: Dictionary = zero()
	for i: int in range(JUMP_KEYS.size() - 1):
		var u0: float = JUMP_KEYS[i][0]
		var u1: float = JUMP_KEYS[i + 1][0]
		if u >= u0 and u <= u1:
			var x: float = (u - u0) / (u1 - u0)
			var w: float = x * x * (3.0 - 2.0 * x)
			var a: Dictionary = JUMP_KEYS[i][1]
			var b: Dictionary = JUMP_KEYS[i + 1][1]
			for k: String in KEYS:
				if a.has(k) or b.has(k):
					p[k] = lerpf(float(a.get(k, 0.0)), float(b.get(k, 0.0)), w)
			break
	return p


static func shrug(t: float) -> Dictionary:
	var k: float = sin(clampf(t / 1.1, 0.0, 1.0) * PI)
	var p: Dictionary = idle(t)
	p["arm_l_out"] = 0.5 * k + 0.06
	p["arm_r_out"] = 0.5 * k + 0.06
	p["elbow_l"] = 1.2 * k
	p["elbow_r"] = 1.2 * k
	p["arm_l_swing"] = 0.3 * k
	p["arm_r_swing"] = 0.3 * k
	p["neck_pitch"] = -0.1 * k
	return p
