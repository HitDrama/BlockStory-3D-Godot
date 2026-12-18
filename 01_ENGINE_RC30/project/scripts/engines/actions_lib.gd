extends RefCounted
const MotionQuality: GDScript = preload("res://scripts/engines/motion_quality.gd")
## Thu vien hanh dong V0.8 dang keyframe (tai su dung cho moi nhan vat rig blocky_v1).
## Moi hanh dong: dur (giay), loop, layer ("full" | "upper"), base ("idle" | "sit" | "walk"), keys [[u, {khoa: gia tri}], ...] (u = 0..1),
## osc {khoa: [bien do, tan so Hz]} cong them dao dong. Gia tri giua cac keyframe noi suy smoothstep.
## Khoa tu the xem poses.gd; them body_yaw (xoay than), neck_roll (nghieng dau).

const UPPER_KEYS: Array[String] = ["spine_pitch", "neck_pitch", "neck_yaw", "neck_roll", "arm_l_swing", "arm_l_out", "elbow_l",
	"arm_r_swing", "arm_r_out", "elbow_r", "mouth"]

const A: Dictionary = {
	# ---------------------------------------------------------------- hoi thoai / giao tiep (than tren)
	"act_nod": {"dur": 1.0, "loop": false, "layer": "upper", "keys": [[0.0, {"neck_pitch": 0.0}], [0.25, {"neck_pitch": 0.28}], [0.5, {"neck_pitch": -0.05}], [0.75, {"neck_pitch": 0.25}], [1.0, {"neck_pitch": 0.0}]]},
	"act_shake_head": {"dur": 1.1, "loop": false, "layer": "upper", "keys": [[0.0, {"neck_yaw": 0.0}], [0.2, {"neck_yaw": 0.45}], [0.45, {"neck_yaw": -0.45}], [0.7, {"neck_yaw": 0.4}], [1.0, {"neck_yaw": 0.0}]]},
	"act_cross_arms": {"dur": 2.0, "loop": true, "layer": "upper", "keys": [[0.0, {"arm_l_swing": 0.75, "arm_l_out": -0.25, "elbow_l": 1.9, "arm_r_swing": 0.85, "arm_r_out": -0.3, "elbow_r": 1.9, "neck_pitch": -0.05}]]},
	"act_hands_on_hips": {"dur": 2.0, "loop": true, "layer": "upper", "keys": [[0.0, {"arm_l_swing": -0.2, "arm_l_out": 0.75, "elbow_l": 1.7, "arm_r_swing": -0.2, "arm_r_out": 0.75, "elbow_r": 1.7, "spine_pitch": -0.05}]]},
	"act_raise_hand": {"dur": 1.6, "loop": false, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 0.0, "elbow_r": 0.0}], [0.25, {"arm_r_swing": 2.9, "arm_r_out": 0.2, "elbow_r": 0.15}], [0.8, {"arm_r_swing": 2.9, "arm_r_out": 0.2, "elbow_r": 0.15}], [1.0, {"arm_r_swing": 0.0, "arm_r_out": 0.06, "elbow_r": 0.0}]]},
	"act_clap": {"dur": 1.6, "loop": false, "layer": "upper", "keys": [[0.0, {"arm_l_swing": 1.1, "arm_r_swing": 1.1, "elbow_l": 1.2, "elbow_r": 1.2, "arm_l_out": -0.35, "arm_r_out": -0.35}]], "osc": {"arm_l_out": [0.22, 4.0], "arm_r_out": [0.22, 4.0]}},
	"act_facepalm": {"dur": 1.8, "loop": false, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 0.0, "elbow_r": 0.0, "neck_pitch": 0.0}], [0.3, {"arm_r_swing": 1.25, "arm_r_out": -0.25, "elbow_r": 2.35, "neck_pitch": 0.3}], [0.8, {"arm_r_swing": 1.25, "arm_r_out": -0.25, "elbow_r": 2.35, "neck_pitch": 0.3}], [1.0, {"arm_r_swing": 0.0, "arm_r_out": 0.06, "elbow_r": 0.0, "neck_pitch": 0.0}]]},
	"act_scratch_head": {"dur": 1.8, "loop": false, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 0.0, "elbow_r": 0.0}], [0.3, {"arm_r_swing": 2.2, "arm_r_out": 0.55, "elbow_r": 2.2, "neck_roll": 0.12}], [0.8, {"arm_r_swing": 2.2, "arm_r_out": 0.55, "elbow_r": 2.2, "neck_roll": 0.12}], [1.0, {"arm_r_swing": 0.0, "arm_r_out": 0.06, "elbow_r": 0.0, "neck_roll": 0.0}]], "osc": {"elbow_r": [0.12, 6.0]}},
	"act_think_chin": {"dur": 2.4, "loop": true, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 1.0, "arm_r_out": -0.2, "elbow_r": 2.3, "arm_l_swing": 0.6, "arm_l_out": -0.3, "elbow_l": 1.6, "neck_pitch": -0.12, "neck_roll": 0.1}]], "osc": {"neck_yaw": [0.08, 0.3]}},
	"act_hand_forehead": {"dur": 1.6, "loop": false, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 0.0, "elbow_r": 0.0}], [0.3, {"arm_r_swing": 1.5, "arm_r_out": -0.1, "elbow_r": 2.4, "neck_pitch": -0.15}], [0.8, {"arm_r_swing": 1.5, "arm_r_out": -0.1, "elbow_r": 2.4, "neck_pitch": -0.15}], [1.0, {"arm_r_swing": 0.0, "arm_r_out": 0.06, "elbow_r": 0.0, "neck_pitch": 0.0}]]},
	"act_cover_mouth": {"dur": 1.4, "loop": false, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 0.0, "elbow_r": 0.0}], [0.3, {"arm_r_swing": 1.0, "arm_r_out": -0.25, "elbow_r": 2.2}], [0.8, {"arm_r_swing": 1.0, "arm_r_out": -0.25, "elbow_r": 2.2}], [1.0, {"arm_r_swing": 0.0, "arm_r_out": 0.06, "elbow_r": 0.0}]]},
	"act_cover_face": {"dur": 2.0, "loop": false, "layer": "upper", "keys": [[0.0, {"arm_l_swing": 0.0, "arm_r_swing": 0.0, "elbow_l": 0.0, "elbow_r": 0.0}], [0.25, {"arm_l_swing": 1.15, "arm_r_swing": 1.15, "arm_l_out": -0.3, "arm_r_out": -0.3, "elbow_l": 2.3, "elbow_r": 2.3, "neck_pitch": 0.25}], [0.85, {"arm_l_swing": 1.15, "arm_r_swing": 1.15, "arm_l_out": -0.3, "arm_r_out": -0.3, "elbow_l": 2.3, "elbow_r": 2.3, "neck_pitch": 0.25}], [1.0, {"arm_l_swing": 0.0, "arm_r_swing": 0.0, "arm_l_out": 0.06, "arm_r_out": 0.06, "elbow_l": 0.0, "elbow_r": 0.0, "neck_pitch": 0.0}]]},
	"act_whisper": {"dur": 2.0, "loop": true, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 1.1, "arm_r_out": 0.25, "elbow_r": 2.0, "neck_roll": -0.15, "spine_pitch": 0.12}]]},
	"act_shout": {"dur": 1.6, "loop": false, "layer": "upper", "keys": [[0.0, {"spine_pitch": 0.0, "neck_pitch": 0.0}], [0.2, {"spine_pitch": 0.15, "neck_pitch": -0.2, "arm_l_swing": -0.4, "arm_r_swing": -0.4, "arm_l_out": 0.4, "arm_r_out": 0.4, "mouth": 1.0}], [0.8, {"spine_pitch": 0.15, "neck_pitch": -0.2, "arm_l_swing": -0.4, "arm_r_swing": -0.4, "arm_l_out": 0.4, "arm_r_out": 0.4, "mouth": 1.0}], [1.0, {"spine_pitch": 0.0, "neck_pitch": 0.0, "mouth": 0.0}]]},
	"act_explain": {"dur": 2.6, "loop": true, "layer": "upper", "keys": [[0.0, {"arm_l_swing": 0.6, "elbow_l": 1.3, "arm_r_swing": 0.9, "elbow_r": 1.0, "arm_r_out": 0.25}], [0.5, {"arm_l_swing": 0.9, "elbow_l": 1.0, "arm_l_out": 0.3, "arm_r_swing": 0.6, "elbow_r": 1.3}], [1.0, {"arm_l_swing": 0.6, "elbow_l": 1.3, "arm_r_swing": 0.9, "elbow_r": 1.0, "arm_r_out": 0.25}]], "osc": {"neck_pitch": [0.05, 1.7]}},
	"act_present": {"dur": 3.0, "loop": true, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 1.3, "arm_r_out": 0.7, "elbow_r": 0.3, "arm_l_swing": 0.5, "elbow_l": 1.4, "neck_yaw": 0.3}], [0.5, {"arm_r_swing": 1.0, "arm_r_out": 0.9, "elbow_r": 0.2, "arm_l_swing": 0.6, "elbow_l": 1.3, "neck_yaw": -0.1}], [1.0, {"arm_r_swing": 1.3, "arm_r_out": 0.7, "elbow_r": 0.3, "arm_l_swing": 0.5, "elbow_l": 1.4, "neck_yaw": 0.3}]]},
	"act_argue": {"dur": 1.4, "loop": true, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 1.4, "arm_r_out": -0.1, "elbow_r": 0.4, "spine_pitch": 0.1, "arm_l_swing": 0.3, "arm_l_out": 0.5, "elbow_l": 1.2}], [0.5, {"arm_r_swing": 1.0, "arm_r_out": 0.2, "elbow_r": 1.1, "spine_pitch": 0.14, "arm_l_swing": 0.6, "arm_l_out": 0.3, "elbow_l": 1.4}], [1.0, {"arm_r_swing": 1.4, "arm_r_out": -0.1, "elbow_r": 0.4, "spine_pitch": 0.1, "arm_l_swing": 0.3, "arm_l_out": 0.5, "elbow_l": 1.2}]], "osc": {"neck_pitch": [0.07, 3.0]}},
	"act_handshake": {"dur": 1.8, "loop": false, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 0.0, "elbow_r": 0.0}], [0.3, {"arm_r_swing": 0.9, "arm_r_out": -0.1, "elbow_r": 0.6}], [0.8, {"arm_r_swing": 0.9, "arm_r_out": -0.1, "elbow_r": 0.6}], [1.0, {"arm_r_swing": 0.0, "arm_r_out": 0.06, "elbow_r": 0.0}]], "osc": {"arm_r_swing": [0.08, 3.0]}},
	"act_high_five": {"dur": 1.2, "loop": false, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 0.0, "elbow_r": 0.0}], [0.35, {"arm_r_swing": 2.5, "arm_r_out": 0.15, "elbow_r": 0.3}], [0.55, {"arm_r_swing": 2.2, "arm_r_out": 0.1, "elbow_r": 0.2}], [1.0, {"arm_r_swing": 0.0, "arm_r_out": 0.06, "elbow_r": 0.0}]]},
	"act_hug": {"dur": 2.2, "loop": false, "layer": "upper", "keys": [[0.0, {"arm_l_swing": 0.0, "arm_r_swing": 0.0}], [0.3, {"arm_l_swing": 1.35, "arm_r_swing": 1.35, "arm_l_out": 0.35, "arm_r_out": 0.35, "elbow_l": 1.2, "elbow_r": 1.2, "spine_pitch": 0.1}], [0.8, {"arm_l_swing": 1.35, "arm_r_swing": 1.35, "arm_l_out": 0.0, "arm_r_out": 0.0, "elbow_l": 1.6, "elbow_r": 1.6, "spine_pitch": 0.1}], [1.0, {"arm_l_swing": 0.0, "arm_r_swing": 0.0, "arm_l_out": 0.06, "arm_r_out": 0.06, "elbow_l": 0.0, "elbow_r": 0.0, "spine_pitch": 0.0}]]},
	"act_pat_shoulder": {"dur": 1.4, "loop": false, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 0.0, "elbow_r": 0.0}], [0.3, {"arm_r_swing": 1.6, "arm_r_out": 0.1, "elbow_r": 0.6}], [0.8, {"arm_r_swing": 1.6, "arm_r_out": 0.1, "elbow_r": 0.6}], [1.0, {"arm_r_swing": 0.0, "arm_r_out": 0.06, "elbow_r": 0.0}]], "osc": {"elbow_r": [0.15, 4.0]}},
	"act_give": {"dur": 1.4, "loop": false, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 0.3, "elbow_r": 1.4}], [0.5, {"arm_r_swing": 1.2, "arm_r_out": -0.05, "elbow_r": 0.3, "spine_pitch": 0.08}], [1.0, {"arm_r_swing": 0.0, "arm_r_out": 0.06, "elbow_r": 0.0, "spine_pitch": 0.0}]]},
	"act_receive": {"dur": 1.4, "loop": false, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 0.0, "elbow_r": 0.0, "arm_l_swing": 0.0}], [0.4, {"arm_r_swing": 1.1, "elbow_r": 0.5, "arm_l_swing": 1.0, "elbow_l": 0.6, "spine_pitch": 0.08}], [1.0, {"arm_r_swing": 0.4, "elbow_r": 1.5, "arm_l_swing": 0.3, "elbow_l": 1.4, "spine_pitch": 0.0}]]},
	"act_bow": {"dur": 1.6, "loop": false, "layer": "full", "keys": [[0.0, {"hips_pitch": 0.0, "spine_pitch": 0.0}], [0.4, {"hips_pitch": 0.35, "spine_pitch": 0.25, "neck_pitch": 0.15}], [0.7, {"hips_pitch": 0.35, "spine_pitch": 0.25, "neck_pitch": 0.15}], [1.0, {"hips_pitch": 0.0, "spine_pitch": 0.0, "neck_pitch": 0.0}]]},
	"act_look_around": {"dur": 3.0, "loop": true, "layer": "upper", "keys": [[0.0, {"neck_yaw": 0.0}], [0.25, {"neck_yaw": 0.7, "neck_pitch": -0.05}], [0.5, {"neck_yaw": 0.0}], [0.75, {"neck_yaw": -0.7, "neck_pitch": -0.05}], [1.0, {"neck_yaw": 0.0}]]},
	# ---------------------------------------------------------------- cam xuc
	"act_cry": {"dur": 2.0, "loop": true, "layer": "upper", "keys": [[0.0, {"arm_l_swing": 1.05, "arm_r_swing": 1.05, "arm_l_out": -0.3, "arm_r_out": -0.3, "elbow_l": 2.3, "elbow_r": 2.3, "neck_pitch": 0.3, "spine_pitch": 0.2}]], "osc": {"spine_pitch": [0.05, 2.2], "neck_pitch": [0.05, 2.2]}},
	"act_laugh": {"dur": 1.6, "loop": true, "layer": "upper", "keys": [[0.0, {"spine_pitch": -0.12, "neck_pitch": -0.25, "arm_l_swing": 0.5, "arm_r_swing": 0.5, "elbow_l": 1.6, "elbow_r": 1.6, "mouth": 0.9}]], "osc": {"spine_pitch": [0.08, 4.0], "neck_pitch": [0.06, 4.0]}},
	"act_giggle": {"dur": 1.4, "loop": false, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 0.0, "elbow_r": 0.0}], [0.3, {"arm_r_swing": 1.0, "arm_r_out": -0.25, "elbow_r": 2.2, "neck_roll": 0.15}], [0.8, {"arm_r_swing": 1.0, "arm_r_out": -0.25, "elbow_r": 2.2, "neck_roll": 0.15}], [1.0, {"arm_r_swing": 0.0, "arm_r_out": 0.06, "elbow_r": 0.0, "neck_roll": 0.0}]], "osc": {"spine_pitch": [0.04, 6.0]}},
	"act_startled": {"dur": 1.2, "loop": false, "layer": "full", "keys": [[0.0, {"hips_y": 0.0}], [0.15, {"hips_y": 0.06, "spine_pitch": -0.2, "arm_l_out": 1.0, "arm_r_out": 1.0, "elbow_l": 1.2, "elbow_r": 1.2, "neck_pitch": -0.2}], [0.7, {"hips_y": 0.0, "spine_pitch": -0.1, "arm_l_out": 0.6, "arm_r_out": 0.6, "elbow_l": 1.0, "elbow_r": 1.0}], [1.0, {"spine_pitch": 0.0, "arm_l_out": 0.06, "arm_r_out": 0.06, "elbow_l": 0.0, "elbow_r": 0.0, "neck_pitch": 0.0}]]},
	"act_shiver": {"dur": 2.0, "loop": true, "layer": "upper", "keys": [[0.0, {"arm_l_swing": 0.9, "arm_r_swing": 0.9, "arm_l_out": -0.35, "arm_r_out": -0.35, "elbow_l": 2.0, "elbow_r": 2.0, "neck_pitch": 0.15, "spine_pitch": 0.15}]], "osc": {"arm_l_out": [0.04, 11.0], "arm_r_out": [0.04, 12.0], "neck_yaw": [0.03, 10.0]}},
	"act_angry_stomp": {"dur": 1.4, "loop": false, "layer": "full", "keys": [[0.0, {"leg_r_swing": 0.0, "knee_r": 0.0}], [0.3, {"leg_r_swing": 0.7, "knee_r": 1.0, "arm_l_out": 0.5, "arm_r_out": 0.5, "elbow_l": 1.0, "elbow_r": 1.0, "spine_pitch": 0.1}], [0.45, {"leg_r_swing": 0.0, "knee_r": 0.0, "hips_y": -0.04}], [1.0, {"arm_l_out": 0.06, "arm_r_out": 0.06, "elbow_l": 0.0, "elbow_r": 0.0, "spine_pitch": 0.0, "hips_y": 0.0}]]},
	"act_disappointed": {"dur": 2.0, "loop": true, "layer": "upper", "keys": [[0.0, {"spine_pitch": 0.22, "neck_pitch": 0.35, "arm_l_out": 0.0, "arm_r_out": 0.0}]]},
	"act_celebrate": {"dur": 1.4, "loop": true, "layer": "full", "keys": [[0.0, {"arm_l_out": 2.7, "arm_r_out": 2.7, "elbow_l": 0.2, "elbow_r": 0.2, "hips_y": 0.0}], [0.5, {"arm_l_out": 2.4, "arm_r_out": 2.4, "elbow_l": 0.5, "elbow_r": 0.5, "hips_y": 0.08}], [1.0, {"arm_l_out": 2.7, "arm_r_out": 2.7, "elbow_l": 0.2, "elbow_r": 0.2, "hips_y": 0.0}]]},
	"act_cheer": {"dur": 1.0, "loop": true, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 2.9, "arm_r_out": 0.3, "elbow_r": 0.3, "arm_l_swing": 0.6, "elbow_l": 1.2, "mouth": 0.8}], [0.5, {"arm_r_swing": 2.6, "arm_r_out": 0.5, "elbow_r": 0.7, "arm_l_swing": 0.6, "elbow_l": 1.2, "mouth": 0.5}], [1.0, {"arm_r_swing": 2.9, "arm_r_out": 0.3, "elbow_r": 0.3, "arm_l_swing": 0.6, "elbow_l": 1.2, "mouth": 0.8}]]},
	"act_dance": {"dur": 1.2, "loop": true, "layer": "full", "keys": [[0.0, {"hips_roll": 0.12, "arm_l_out": 1.2, "arm_r_out": 0.3, "elbow_l": 1.4, "elbow_r": 1.2, "knee_l": 0.3, "leg_l_swing": 0.15, "neck_roll": 0.1}], [0.5, {"hips_roll": -0.12, "arm_l_out": 0.3, "arm_r_out": 1.2, "elbow_l": 1.2, "elbow_r": 1.4, "knee_r": 0.3, "leg_r_swing": 0.15, "neck_roll": -0.1}], [1.0, {"hips_roll": 0.12, "arm_l_out": 1.2, "arm_r_out": 0.3, "elbow_l": 1.4, "elbow_r": 1.2, "knee_l": 0.3, "leg_l_swing": 0.15, "neck_roll": 0.1}]], "osc": {"hips_y": [0.03, 1.66]}},
	"act_bored": {"dur": 3.0, "loop": true, "layer": "upper", "keys": [[0.0, {"spine_pitch": 0.1, "neck_pitch": 0.15, "neck_roll": 0.18, "arm_l_out": 0.02, "arm_r_out": 0.02}]], "osc": {"neck_yaw": [0.1, 0.25]}},
	"act_tired": {"dur": 2.6, "loop": true, "layer": "full", "keys": [[0.0, {"spine_pitch": 0.25, "hips_pitch": 0.08, "neck_pitch": 0.3, "knee_l": 0.12, "knee_r": 0.12, "hips_y": -0.02}]], "osc": {"spine_pitch": [0.04, 0.4]}},
	"act_yawn": {"dur": 2.2, "loop": false, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 0.0, "elbow_r": 0.0, "neck_pitch": 0.0}], [0.3, {"arm_r_swing": 1.0, "arm_r_out": -0.2, "elbow_r": 2.2, "neck_pitch": -0.25, "mouth": 1.0}], [0.75, {"arm_r_swing": 1.0, "arm_r_out": -0.2, "elbow_r": 2.2, "neck_pitch": -0.25, "mouth": 1.0}], [1.0, {"arm_r_swing": 0.0, "arm_r_out": 0.06, "elbow_r": 0.0, "neck_pitch": 0.0, "mouth": 0.0}]]},
	"act_back_away": {"dur": 1.6, "loop": false, "layer": "full", "keys": [[0.0, {"spine_pitch": 0.0}], [0.4, {"spine_pitch": -0.25, "arm_l_swing": 1.0, "arm_r_swing": 1.0, "elbow_l": 0.6, "elbow_r": 0.6, "leg_r_swing": -0.4, "knee_r": 0.3}], [0.8, {"spine_pitch": -0.2, "arm_l_swing": 0.9, "arm_r_swing": 0.9, "elbow_l": 0.8, "elbow_r": 0.8, "leg_r_swing": -0.3, "knee_r": 0.2}], [1.0, {"spine_pitch": 0.0, "arm_l_swing": 0.0, "arm_r_swing": 0.0, "elbow_l": 0.0, "elbow_r": 0.0, "leg_r_swing": 0.0, "knee_r": 0.0}]]},
	"act_shield": {"dur": 1.6, "loop": false, "layer": "full", "keys": [[0.0, {"arm_l_swing": 0.0}], [0.2, {"arm_l_swing": 1.6, "arm_r_swing": 1.5, "elbow_l": 1.9, "elbow_r": 1.9, "arm_l_out": -0.2, "arm_r_out": -0.2, "spine_pitch": 0.2, "knee_l": 0.3, "knee_r": 0.3, "hips_y": -0.06, "neck_pitch": 0.3}], [0.8, {"arm_l_swing": 1.6, "arm_r_swing": 1.5, "elbow_l": 1.9, "elbow_r": 1.9, "arm_l_out": -0.2, "arm_r_out": -0.2, "spine_pitch": 0.2, "knee_l": 0.3, "knee_r": 0.3, "hips_y": -0.06, "neck_pitch": 0.3}], [1.0, {"arm_l_swing": 0.0, "arm_r_swing": 0.0, "elbow_l": 0.0, "elbow_r": 0.0, "arm_l_out": 0.06, "arm_r_out": 0.06, "spine_pitch": 0.0, "knee_l": 0.0, "knee_r": 0.0, "hips_y": 0.0, "neck_pitch": 0.0}]]},
	"act_dodge": {"dur": 1.0, "loop": false, "layer": "full", "keys": [[0.0, {"hips_roll": 0.0}], [0.3, {"hips_roll": 0.35, "spine_pitch": 0.1, "knee_l": 0.5, "hips_y": -0.08, "arm_r_out": 0.8}], [1.0, {"hips_roll": 0.0, "spine_pitch": 0.0, "knee_l": 0.0, "hips_y": 0.0, "arm_r_out": 0.06}]]},
	"act_lose_balance": {"dur": 1.6, "loop": false, "layer": "full", "keys": [[0.0, {"hips_pitch": 0.0}], [0.25, {"hips_pitch": -0.25, "arm_l_out": 2.0, "arm_r_out": 1.6, "leg_l_swing": 0.5}], [0.5, {"hips_pitch": 0.15, "arm_l_out": 1.2, "arm_r_out": 2.0, "leg_l_swing": -0.2}], [1.0, {"hips_pitch": 0.0, "arm_l_out": 0.06, "arm_r_out": 0.06, "leg_l_swing": 0.0}]]},
	"act_fall_get_up": {"dur": 3.0, "loop": false, "layer": "full", "keys": [[0.0, {"hips_y": 0.0, "hips_pitch": 0.0}], [0.18, {"hips_y": -0.45, "hips_pitch": -0.6, "leg_l_swing": 1.3, "leg_r_swing": 1.1, "knee_l": 0.4, "knee_r": 0.6, "arm_l_out": 1.4, "arm_r_out": 1.4}], [0.55, {"hips_y": -0.5, "hips_pitch": -0.3, "leg_l_swing": 1.4, "leg_r_swing": 1.4, "knee_l": 1.2, "knee_r": 1.2, "arm_l_swing": -0.4, "arm_r_swing": -0.4}], [0.8, {"hips_y": -0.25, "hips_pitch": 0.5, "leg_l_swing": 1.0, "leg_r_swing": 0.6, "knee_l": 1.6, "knee_r": 1.0}], [1.0, {"hips_y": 0.0, "hips_pitch": 0.0, "leg_l_swing": 0.0, "leg_r_swing": 0.0, "knee_l": 0.0, "knee_r": 0.0, "arm_l_swing": 0.0, "arm_r_swing": 0.0, "arm_l_out": 0.06, "arm_r_out": 0.06}]]},
	"act_turn_around": {"dur": 0.9, "loop": false, "layer": "full", "keys": [[0.0, {"body_yaw": 0.0}], [0.5, {"body_yaw": 1.6, "leg_l_swing": 0.3, "knee_l": 0.4}], [1.0, {"body_yaw": 3.1416, "leg_l_swing": 0.0, "knee_l": 0.0}]]},
	"act_stretch": {"dur": 2.4, "loop": false, "layer": "full", "keys": [[0.0, {"arm_l_out": 0.06, "arm_r_out": 0.06}], [0.35, {"arm_l_out": 2.9, "arm_r_out": 2.9, "elbow_l": 0.1, "elbow_r": 0.1, "spine_pitch": -0.15, "neck_pitch": -0.2, "hips_y": 0.02}], [0.75, {"arm_l_out": 2.9, "arm_r_out": 2.9, "elbow_l": 0.1, "elbow_r": 0.1, "spine_pitch": -0.15, "neck_pitch": -0.2, "hips_y": 0.02}], [1.0, {"arm_l_out": 0.06, "arm_r_out": 0.06, "elbow_l": 0.0, "elbow_r": 0.0, "spine_pitch": 0.0, "neck_pitch": 0.0, "hips_y": 0.0}]]},
	"act_crouch_pickup": {"dur": 1.8, "loop": false, "layer": "full", "keys": [[0.0, {"hips_y": 0.0}], [0.4, {"hips_y": -0.3, "hips_pitch": 0.35, "spine_pitch": 0.4, "leg_l_swing": 1.0, "leg_r_swing": 0.6, "knee_l": 1.8, "knee_r": 1.3, "arm_r_swing": 1.0, "elbow_r": 0.2, "neck_pitch": 0.3}], [0.6, {"hips_y": -0.3, "hips_pitch": 0.35, "spine_pitch": 0.4, "leg_l_swing": 1.0, "leg_r_swing": 0.6, "knee_l": 1.8, "knee_r": 1.3, "arm_r_swing": 1.0, "elbow_r": 0.6, "neck_pitch": 0.3}], [1.0, {"hips_y": 0.0, "hips_pitch": 0.0, "spine_pitch": 0.0, "leg_l_swing": 0.0, "leg_r_swing": 0.0, "knee_l": 0.0, "knee_r": 0.0, "arm_r_swing": 0.4, "elbow_r": 1.4, "neck_pitch": 0.0}]]},
	"act_kick": {"dur": 1.0, "loop": false, "layer": "full", "keys": [[0.0, {"leg_r_swing": 0.0}], [0.3, {"leg_r_swing": -0.7, "knee_r": 1.2, "arm_l_swing": 0.6, "arm_r_swing": -0.4}], [0.5, {"leg_r_swing": 1.3, "knee_r": 0.1, "arm_l_swing": -0.5, "arm_r_swing": 0.6, "spine_pitch": -0.15}], [1.0, {"leg_r_swing": 0.0, "knee_r": 0.0, "arm_l_swing": 0.0, "arm_r_swing": 0.0, "spine_pitch": 0.0}]]},
	"act_throw": {"dur": 1.0, "loop": false, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 0.0}], [0.35, {"arm_r_swing": 2.6, "arm_r_out": 0.4, "elbow_r": 1.6, "spine_pitch": -0.15}], [0.55, {"arm_r_swing": 1.2, "arm_r_out": 0.1, "elbow_r": 0.1, "spine_pitch": 0.15}], [1.0, {"arm_r_swing": 0.0, "arm_r_out": 0.06, "elbow_r": 0.0, "spine_pitch": 0.0}]]},
	"act_push": {"dur": 2.0, "loop": true, "layer": "full", "keys": [[0.0, {"arm_l_swing": 1.4, "arm_r_swing": 1.4, "elbow_l": 0.5, "elbow_r": 0.5, "hips_pitch": 0.25, "leg_r_swing": -0.45, "knee_r": 0.2, "leg_l_swing": 0.25, "knee_l": 0.3}]]},
	"act_pull": {"dur": 2.0, "loop": true, "layer": "full", "keys": [[0.0, {"arm_l_swing": 1.2, "arm_r_swing": 1.2, "elbow_l": 0.9, "elbow_r": 0.9, "hips_pitch": -0.2, "leg_l_swing": 0.45, "knee_l": 0.2, "leg_r_swing": -0.2, "knee_r": 0.4}]], "osc": {"hips_pitch": [0.04, 1.2]}},
	# ---------------------------------------------------------------- sinh hoat (than tren, dung duoc khi ngoi)
	"act_drink": {"dur": 2.0, "loop": false, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 0.3, "elbow_r": 1.4}], [0.35, {"arm_r_swing": 1.0, "arm_r_out": -0.2, "elbow_r": 2.3, "neck_pitch": -0.25}], [0.7, {"arm_r_swing": 1.0, "arm_r_out": -0.2, "elbow_r": 2.3, "neck_pitch": -0.25}], [1.0, {"arm_r_swing": 0.3, "elbow_r": 1.4, "neck_pitch": 0.0}]]},
	"act_eat": {"dur": 1.6, "loop": true, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 0.7, "arm_r_out": 0.06, "elbow_r": 1.2, "neck_pitch": 0.15, "arm_l_swing": 0.5, "elbow_l": 1.3, "mouth": 0.0}], [0.4, {"arm_r_swing": 1.0, "arm_r_out": -0.2, "elbow_r": 2.2, "neck_pitch": 0.05}], [0.6, {"arm_r_swing": 1.0, "arm_r_out": -0.2, "elbow_r": 2.2, "neck_pitch": 0.05, "mouth": 0.6}], [1.0, {"arm_r_swing": 0.7, "arm_r_out": 0.06, "elbow_r": 1.2, "neck_pitch": 0.15, "mouth": 0.0}]]},
	"act_eat_chopsticks": {"dur": 1.4, "loop": true, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 0.8, "elbow_r": 1.3, "arm_l_swing": 0.7, "elbow_l": 1.5, "neck_pitch": 0.25, "spine_pitch": 0.1}], [0.45, {"arm_r_swing": 1.0, "arm_r_out": -0.2, "elbow_r": 2.1, "arm_l_swing": 0.8, "elbow_l": 1.8, "neck_pitch": 0.15, "spine_pitch": 0.12}], [1.0, {"arm_r_swing": 0.8, "elbow_r": 1.3, "arm_l_swing": 0.7, "elbow_l": 1.5, "neck_pitch": 0.25, "spine_pitch": 0.1}]], "osc": {"mouth": [0.3, 3.0]}},
	"act_phone_use": {"dur": 3.0, "loop": true, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 0.9, "arm_r_out": -0.15, "elbow_r": 1.5, "arm_l_swing": 0.8, "arm_l_out": -0.15, "elbow_l": 1.5, "neck_pitch": 0.35}]], "osc": {"elbow_l": [0.05, 2.0]}},
	"act_phone_call": {"dur": 3.0, "loop": true, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 0.7, "arm_r_out": 0.5, "elbow_r": 2.4, "neck_roll": -0.12, "arm_l_swing": 0.3, "elbow_l": 1.2}]]},
	"act_read_book": {"dur": 3.0, "loop": true, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 0.85, "arm_r_out": -0.1, "elbow_r": 1.6, "arm_l_swing": 0.85, "arm_l_out": -0.1, "elbow_l": 1.6, "neck_pitch": 0.35}]], "osc": {"neck_yaw": [0.06, 0.5]}},
	"act_type_keyboard": {"dur": 1.0, "loop": true, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 0.8, "elbow_r": 1.1, "arm_l_swing": 0.8, "elbow_l": 1.1, "arm_l_out": -0.1, "arm_r_out": -0.1, "neck_pitch": 0.15}]], "osc": {"elbow_l": [0.05, 7.0], "elbow_r": [0.05, 8.0]}},
	"act_write": {"dur": 1.4, "loop": true, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 0.7, "elbow_r": 1.2, "arm_l_swing": 0.5, "elbow_l": 1.3, "neck_pitch": 0.4, "spine_pitch": 0.15}]], "osc": {"arm_r_out": [0.06, 2.5]}},
	"act_cook_stir": {"dur": 1.2, "loop": true, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 0.9, "elbow_r": 0.9, "arm_l_swing": 0.6, "elbow_l": 1.0, "neck_pitch": 0.3, "spine_pitch": 0.1}]], "osc": {"arm_r_out": [0.18, 1.6], "arm_r_swing": [0.1, 1.6]}},
	"act_chop": {"dur": 0.8, "loop": true, "layer": "upper", "keys": [[0.0, {"arm_r_swing": 0.9, "elbow_r": 0.8, "arm_l_swing": 0.7, "elbow_l": 1.1, "neck_pitch": 0.35, "spine_pitch": 0.12}], [0.5, {"arm_r_swing": 0.6, "elbow_r": 1.1, "arm_l_swing": 0.7, "elbow_l": 1.1}], [1.0, {"arm_r_swing": 0.9, "elbow_r": 0.8, "arm_l_swing": 0.7, "elbow_l": 1.1}]]},
	"act_wipe_table": {"dur": 1.4, "loop": true, "layer": "full", "keys": [[0.0, {"arm_r_swing": 1.1, "elbow_r": 0.3, "spine_pitch": 0.35, "hips_pitch": 0.15, "neck_pitch": 0.2}]], "osc": {"arm_r_out": [0.3, 1.4]}},
	"act_sweep": {"dur": 1.4, "loop": true, "layer": "full", "keys": [[0.0, {"arm_r_swing": 0.6, "elbow_r": 0.6, "arm_l_swing": 0.9, "elbow_l": 0.9, "spine_pitch": 0.2, "neck_pitch": 0.2}]], "osc": {"arm_r_out": [0.25, 1.4], "arm_l_out": [0.2, 1.4], "neck_yaw": [0.1, 1.4]}},
	"act_take_photo": {"dur": 2.0, "loop": false, "layer": "upper", "keys": [[0.0, {"arm_l_swing": 0.0, "arm_r_swing": 0.0}], [0.3, {"arm_l_swing": 1.4, "arm_r_swing": 1.4, "elbow_l": 1.6, "elbow_r": 1.6, "arm_l_out": -0.3, "arm_r_out": -0.3}], [0.8, {"arm_l_swing": 1.4, "arm_r_swing": 1.4, "elbow_l": 1.6, "elbow_r": 1.6, "arm_l_out": -0.3, "arm_r_out": -0.3}], [1.0, {"arm_l_swing": 0.0, "arm_r_swing": 0.0, "elbow_l": 0.0, "elbow_r": 0.0, "arm_l_out": 0.06, "arm_r_out": 0.06}]]},
	"act_drive": {"dur": 1.0, "loop": true, "layer": "full", "keys": [[0.0, {"hips_y": -0.22, "leg_l_swing": 1.35, "leg_r_swing": 1.35, "knee_l": 1.25, "knee_r": 1.25, "arm_l_swing": 1.0, "arm_r_swing": 1.0, "elbow_l": 0.6, "elbow_r": 0.6}]], "osc": {"neck_yaw": [0.05, 0.15]}},
	"act_ride": {"dur": 1.0, "loop": true, "layer": "full", "keys": [[0.0, {"hips_y": -0.2, "leg_l_swing": 0.9, "leg_r_swing": 0.9, "knee_l": 1.3, "knee_r": 1.3, "arm_l_swing": 1.1, "arm_r_swing": 1.1, "elbow_l": 0.4, "elbow_r": 0.4, "spine_pitch": 0.2, "arm_l_out": 0.1, "arm_r_out": 0.1}]]},
	"act_carry_box": {"dur": 2.0, "loop": true, "layer": "upper", "keys": [[0.0, {"arm_l_swing": 1.1, "arm_r_swing": 1.1, "elbow_l": 1.0, "elbow_r": 1.0, "arm_l_out": 0.15, "arm_r_out": 0.15, "spine_pitch": -0.06}]]},
	# ---------------------------------------------------------------- nam / ngu
	"act_lie_sleep": {"dur": 3.0, "loop": true, "layer": "full", "base": "lie", "keys": [[0.0, {"arm_l_swing": 0.1, "arm_r_swing": 0.1, "neck_pitch": -0.1}]], "osc": {"spine_pitch": [0.03, 0.25]}},
	"act_wake_up": {"dur": 2.4, "loop": false, "layer": "full", "base": "lie", "keys": [[0.0, {"arm_l_out": 0.06, "arm_r_out": 0.06}], [0.5, {"arm_l_out": 2.6, "arm_r_out": 2.6, "neck_pitch": -0.2}], [1.0, {"arm_l_out": 0.3, "arm_r_out": 0.3, "neck_pitch": 0.0}]]},
}

## Hanh dong di chuyen (gait): ten -> [tan so buoc Hz, bien do, nhun, nghieng, toc do m/s, kieu]
const GAITS: Dictionary = {
	"act_walk_slow": [0.65, 0.4, 0.015, 0.02, 0.8, "walk"], "act_walk_fast": [1.15, 0.7, 0.035, 0.08, 1.8, "walk"],
	"act_tiptoe": [0.7, 0.3, 0.05, 0.12, 0.6, "tiptoe"], "act_limp": [0.6, 0.45, 0.06, 0.05, 0.7, "limp"],
	"act_sprint": [1.6, 0.95, 0.08, 0.28, 6.0, "run"], "act_flee": [1.7, 0.95, 0.07, 0.2, 5.0, "flee"],
	"act_walk_back": [0.7, 0.4, 0.02, -0.06, 0.8, "back"], "act_sidestep": [0.9, 0.0, 0.02, 0.0, 0.8, "side"],
	"act_crawl": [0.8, 0.5, 0.0, 1.35, 0.5, "crawl"],
}


static func has(action: String) -> bool:
	return A.has(action) or GAITS.has(action)


static func all_ids() -> Array[String]:
	var out: Array[String] = []
	for k: String in A.keys():
		out.append(k)
	for k2: String in GAITS.keys():
		out.append(k2)
	return out


static func layer(action: String) -> String:
	if A.has(action):
		return str(A[action].get("layer", "full"))
	return "full"


static func duration(action: String) -> float:
	if A.has(action):
		return float(A[action]["dur"])
	if GAITS.has(action):
		return 1.0 / float(GAITS[action][0])
	return 1.0


static func is_loop(action: String) -> bool:
	return GAITS.has(action) or bool(A.get(action, {}).get("loop", false))


static func _smooth(x: float) -> float:
	var k: float = clampf(x, 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


## Tra ve cac khoa tu the cua hanh dong tai thoi diem t (chi cac khoa hanh dong dieu khien), khong gom tu the nen.
## Gia tri nghi cua moi kenh (tu the dung yen) - dung khi kenh chua duoc khai bao o dau dong tac.
const REST: Dictionary = {"arm_l_out": 0.06, "arm_r_out": 0.06}


## Moi kenh noi suy rieng giua cac keyframe CO khai bao kenh do (smoothstep):
## truoc key dau -> di tu gia tri nghi; sau key cuoi -> giu (hanh dong lap thi noi vong ve key dau).
static func channels(action: String, t: float) -> Dictionary:
	var a: Dictionary = A.get(action, {})
	if a.is_empty():
		return {}
	var dur: float = float(a["dur"])
	var looped: bool = bool(a.get("loop", false))
	var u: float = fposmod(t, dur) / dur if looped else clampf(t / dur, 0.0, 1.0)
	var keys: Array = a["keys"]
	var tracks: Dictionary = {}
	for kf: Array in keys:
		for key: String in (kf[1] as Dictionary).keys():
			if not tracks.has(key):
				tracks[key] = []
			(tracks[key] as Array).append([float(kf[0]), float(kf[1][key])])
	var out: Dictionary = {}
	for key: String in tracks.keys():
		var tr: Array = tracks[key]
		var n: int = tr.size()
		var v: float
		if n == 1:
			v = float(tr[0][1])
			if not looped and float(tr[0][0]) > 0.0 and u < float(tr[0][0]):
				v = lerpf(float(REST.get(key, 0.0)), v, _smooth(u / float(tr[0][0])))
		elif u < float(tr[0][0]):
			if looped:
				var ul: float = float(tr[n - 1][0]) - 1.0
				v = lerpf(float(tr[n - 1][1]), float(tr[0][1]), _smooth((u - ul) / maxf(0.0001, float(tr[0][0]) - ul)))
			else:
				v = lerpf(float(REST.get(key, 0.0)), float(tr[0][1]), _smooth(u / float(tr[0][0])))
		elif u >= float(tr[n - 1][0]):
			if looped and float(tr[n - 1][0]) < 1.0:
				var uf: float = float(tr[0][0]) + 1.0
				v = lerpf(float(tr[n - 1][1]), float(tr[0][1]), _smooth((u - float(tr[n - 1][0])) / maxf(0.0001, uf - float(tr[n - 1][0]))))
			elif not looped and float(tr[n - 1][0]) < 1.0:
				v = lerpf(float(tr[n - 1][1]), float(REST.get(key, 0.0)), _smooth((u - float(tr[n - 1][0])) / (1.0 - float(tr[n - 1][0]))))
			else:
				v = float(tr[n - 1][1])
		else:
			var i: int = 0
			while i < n - 2 and u > float(tr[i + 1][0]):
				i += 1
			v = MotionQuality.channel_segment(tr, i, u)
		out[key] = v
	var osc: Dictionary = a.get("osc", {})
	for key2: String in osc.keys():
		var ao: Array = osc[key2]
		out[key2] = float(out.get(key2, 0.0)) + float(ao[0]) * sin(t * TAU * float(ao[1]))
	return out


static func gait(action: String, t: float, base: Dictionary) -> Dictionary:
	var g: Array = GAITS[action]
	var freq: float = float(g[0])
	var amp: float = float(g[1])
	var p: Dictionary = base
	var ph: float = t * TAU * freq
	var s: float = sin(ph)
	p["hips_y"] = absf(cos(ph)) * float(g[2])
	p["hips_pitch"] = float(g[3])
	match str(g[5]):
		"side":
			p["leg_l_swing"] = 0.0
			p["leg_r_swing"] = 0.0
			p["hips_roll"] = s * 0.06
			p["knee_l"] = maxf(0.0, s) * 0.5
			p["knee_r"] = maxf(0.0, -s) * 0.5
		"crawl":
			p["hips_y"] = -0.38
			p["leg_l_swing"] = 1.4 + s * 0.3
			p["leg_r_swing"] = 1.4 - s * 0.3
			p["knee_l"] = 1.6
			p["knee_r"] = 1.6
			p["arm_l_swing"] = 1.4 - s * 0.35
			p["arm_r_swing"] = 1.4 + s * 0.35
			p["neck_pitch"] = -0.9
		_:
			var dir: float = -1.0 if str(g[5]) == "back" else 1.0
			p["leg_l_swing"] = s * amp * dir
			p["leg_r_swing"] = -s * amp * dir
			p["knee_l"] = maxf(0.0, -sin(ph - 0.6)) * amp * 1.5
			p["knee_r"] = maxf(0.0, sin(ph - 0.6)) * amp * 1.5
			p["arm_l_swing"] = -s * amp * 0.8
			p["arm_r_swing"] = s * amp * 0.8
			p["elbow_l"] = 0.3
			p["elbow_r"] = 0.3
			if str(g[5]) == "tiptoe":
				p["arm_l_out"] = 0.5
				p["arm_r_out"] = 0.5
				p["elbow_l"] = 1.4
				p["elbow_r"] = 1.4
				p["hips_y"] = 0.04 + absf(cos(ph)) * 0.02
			elif str(g[5]) == "limp":
				p["knee_r"] = 0.05
				p["leg_r_swing"] = -s * amp * 0.35
				p["hips_roll"] = maxf(0.0, s) * 0.12
			elif str(g[5]) == "run":
				p["elbow_l"] = 1.5
				p["elbow_r"] = 1.5
			elif str(g[5]) == "flee":
				p["arm_l_out"] = 1.8
				p["arm_r_out"] = 1.8
				p["elbow_l"] = 0.6
				p["elbow_r"] = 0.6
				p["mouth"] = 1.0
	return p
