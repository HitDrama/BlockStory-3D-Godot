extends SceneTree
const AC: GDScript = preload("res://scripts/engines/arm_continuity.gd")
const PIx: GDScript = preload("res://scripts/engines/prop_interaction.gd")
const Clips: GDScript = preload("res://scripts/engines/motion_clips.gd")
const Poses: GDScript = preload("res://scripts/engines/poses.gd")
const NodeLifecycle: GDScript = preload("res://scripts/core/node_lifecycle.gd")
const Character: GDScript = preload("res://scripts/engines/character.gd")
const M: GDScript = preload("res://scripts/engines/motion_quality.gd")
var failures: int = 0
var checks: int = 0
func _initialize() -> void:
	call_deferred("_run")
func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("MOTION_TEST ","PASS " if ok else "FAIL ",label)
func _run() -> void:
	_check("exact start",is_zero_approx(M.progress(0.0,0.20)))
	_check("exact end",is_equal_approx(M.progress(1.0,0.20),1.0))
	_check("zero endpoint speed",M.progress(0.001,0.20) < 0.00001 and 1.0-M.progress(0.999,0.20) < 0.00001)
	var monotonic: bool = true
	for i: int in range(1,1001):
		if M.progress(float(i)/1000.0,0.2) < M.progress(float(i-1)/1000.0,0.2):
			monotonic = false
	_check("monotonic travel",monotonic)
	_check("stance travel cancellation",absf(M.foot_track(0.10,0.88,0.0).x+0.10-M.foot_track(0.20,0.88,0.0).x-0.20)<0.0001)
	_check("stance height",is_zero_approx(M.foot_track(0.20,0.88,0.0).y))
	_check("swing lift",M.foot_track(0.75,0.88,0.0).y>0.03)
	_check("cycle seam",M.foot_track(0.88-0.00001,0.88,0.0).distance_to(M.foot_track(0.88,0.88,0.0))<0.0001)
	var a: Vector2 = M.leg_angles(0.20,0.60)
	var forward: float = 0.36*sin(a.x)+0.34*sin(a.x-a.y)
	var down: float = 0.36*cos(a.x)+0.34*cos(a.x-a.y)
	_check("two-link inverse kinematics",Vector2(forward,down).distance_to(Vector2(0.20,0.60))<0.0001)
	_check("gait deterministic seek",M.walk_pose(1.1,1.0,"act_walk",{})==M.walk_pose(1.1,1.0,"act_walk",{}))
	var tr: Array = [[0.0,0.0],[0.5,1.0],[1.0,2.0]]
	_check("continuous velocity through intermediate key",absf((M.channel_segment(tr,0,0.5)-M.channel_segment(tr,0,0.4999))-(M.channel_segment(tr,1,0.5001)-M.channel_segment(tr,1,0.5)))<0.00001 and M.channel_segment(tr,1,0.5001)>1.0001)
	_check("walk envelope endpoints",is_zero_approx(M.motion_weight(0.0,2.0)) and is_zero_approx(M.motion_weight(2.0,2.0)))
	var actor: Node3D = Character.new()
	root.add_child(actor)
	actor.setup({"id":"motion_test","height_m":1.9},{},{},null)
	actor.position = Vector3(0.0,0.0,-0.10)
	actor.apply_pose(M.walk_pose(0.10,1.0,"act_walk",{}))
	var foot: Node3D = actor.rig["FootL"]
	var planted: Vector3 = foot.global_position
	actor.position = Vector3(0.0,0.0,-0.20)
	actor.apply_pose(M.walk_pose(0.20,1.0,"act_walk",{}))
	_check("actual rig foot stance stable",planted.distance_to(foot.global_position)<0.002)
	_check("actual rig foot sole level",foot.global_basis.y.normalized().dot(Vector3.UP)>0.999 and foot.has_node("Sole"))
	var qa: Quaternion = Quaternion.IDENTITY
	var qb: Quaternion = Quaternion(Vector3.RIGHT,PI*0.5)
	var cap: Quaternion = AC.limited_rotation(qa,qb,1.0/60.0)
	_check("RC18C limits 90 degree jump",absf(rad_to_deg(qa.angle_to(cap))-10.0)<0.02)
	_check("RC18C zero dt",qa.angle_to(AC.limited_rotation(qa,qb,0.0))<0.001)
	_check("RC18C short arc",qa.angle_to(AC.limited_rotation(qa,Quaternion(-qb.x,-qb.y,-qb.z,-qb.w),1.0/60.0))<0.176)
	var continuity: RefCounted = AC.new()
	actor.apply_pose({})
	var ua: Node3D = actor.rig["UpperArmR"]
	var old_q: Quaternion = ua.quaternion
	continuity.apply(actor,"test","shot",0.0,{}, {}, [])
	ua.quaternion = qb
	var diag: Dictionary = continuity.apply(actor,"test","shot",1.0/60.0,{}, {}, [])
	_check("RC18C actual rig rate bound",rad_to_deg(old_q.angle_to(ua.quaternion))<=10.02 and int(diag["limited_joints"])>0)
	var saved: Quaternion = ua.quaternion
	ua.quaternion = qb
	continuity.apply(actor,"test","shot",1.0/60.0,{}, {}, [])
	_check("RC18C repeat frame stable",saved.angle_to(ua.quaternion)<0.001)
	ua.quaternion = qb
	continuity.apply(actor,"test","shot",1.0,{}, {}, [])
	_check("RC18C discontinuous seek resets",qb.angle_to(ua.quaternion)<0.001)
	var grip: Node3D = actor.rig["GripR"]
	var ca: Vector3 = PIx.surface_contact(grip,Basis(Vector3.UP,-0.0001),"right")
	var cb: Vector3 = PIx.surface_contact(grip,Basis(Vector3.UP,0.0001),"right")
	_check("RC18C continuous surface support",ca.distance_to(cb)<0.002)
	_check("RC18C cup in front of palm",(-Basis(Vector3.UP,PIx.carry_yaw({"id":"prp_cup_01"},0.0,"right")).x).dot(Vector3.FORWARD)>0.999)
	NodeLifecycle.free_tree(actor)
	_check("clip bank loaded", Clips.has("act_wave") and Clips.has("act_point") and Clips.has("act_shrug") and Clips.has("act_talk_gesture") and Clips.has("act_nod") and Clips.has("act_shake_head"))
	_check("clip rejects unknown action", not Clips.valid_clip("act_unknown",{}))
	_check("clip rejects invalid duration", not Clips.valid_clip("act_wave",{"duration":99.0,"loop":false,"tracks":{}}))
	_check("clip seek deterministic", Clips.sample("act_wave",0.73)==Clips.sample("act_wave",0.73))
	_check("clip loop seam", Clips.sample("act_talk_gesture",0.0)==Clips.sample("act_talk_gesture",2.4))
	_check("clip reaches actual pose evaluator", is_equal_approx(float(Poses.evaluate("act_wave",0.73)["elbow_r"]),float(Clips.sample("act_wave",0.73)["elbow_r"])))
	var layered: Dictionary = Poses.layer_upper({"knee_l":0.8},"act_wave",0.73)
	_check("upper layer preserves lower body", is_equal_approx(float(layered["knee_l"]),0.8) and is_equal_approx(float(layered["elbow_r"]),float(Clips.sample("act_wave",0.73)["elbow_r"])))
	print("MOTION_QUALITY_RESULT ","PASS" if failures==0 else "FAIL"," checks=",checks," failures=",failures)
	quit(0 if failures==0 else 1)
