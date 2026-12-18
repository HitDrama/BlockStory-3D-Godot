extends Node
## RC18X: exhaustive headless motion/contact benchmark (no GPU frames needed).
## Evaluates every frame at fps exactly like the render path (sequential=true) and, separately,
## raw seek (sequential=false) to measure preview/render divergence. Observational, never hides warnings.
const Core: GDScript = preload("res://scripts/engines/collision_core.gd")
const FilmUI: GDScript = preload("res://scripts/ui/film_ui.gd")
const ARM_J: Array[String] = ["UpperArmL", "ForearmL", "UpperArmR", "ForearmR"]
const ALL_J: Array[String] = ["Hips", "Spine", "Neck", "UpperArmL", "UpperArmR", "ForearmL", "ForearmR", "ThighL", "ThighR", "ShinL", "ShinR", "FootL", "FootR"]
const PEN_TOL: float = 0.005      # 5 mm OBB tolerance (box proxies of rounded meshes)
const HOLD_TOL: float = 0.015     # prop may press 1.5 cm into the hand surface (grip contact)
const SLIP_TOL: float = 0.25      # m/s planted-foot horizontal speed threshold


static func _flag(a: Dictionary, key: String, t: float) -> void:
	a[key + "_frames"] = int(a.get(key + "_frames", 0)) + 1
	var sp: Array = a.get(key + "_spans", [])
	if sp.is_empty() or t - float(sp[-1][1]) > 0.05:
		sp.append([snappedf(t, 0.001), snappedf(t, 0.001)])
	else:
		sp[-1][1] = snappedf(t, 0.001)
	a[key + "_spans"] = sp


static func _meshes(n: Node) -> Array:
	var out: Array = []
	for m: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m as MeshInstance3D
		if mi != null and mi.mesh != null and mi.is_visible_in_tree():
			out.append(mi)
	return out


static func _box(m: MeshInstance3D) -> Dictionary:
	return Core.box_for(m)


static func _pen(a: Array, b: Array) -> float:
	var worst: float = 0.0
	for x: Dictionary in a:
		for y: Dictionary in b:
			if (x["center"] as Vector3).distance_to(y["center"]) > (x["half"] as Vector3).length() + (y["half"] as Vector3).length():
				continue
			worst = maxf(worst, Core.overlap(x, y))
	return worst


static func _rig_box(rig: Dictionary, bone: String, mesh: String, trim: bool = false) -> Array:
	if not rig.has(bone):
		return []
	var m: MeshInstance3D = Core.mesh_named(rig[bone], mesh)
	return [Core.box_for(m, trim)] if m != null else []


func run(main: Node, scenes_file: String, out_dir: String, fps: int, modes: Array, snaps: Array = []) -> int:
	DirAccess.make_dir_recursive_absolute(out_dir)
	var data: Variant = FilmUI.read_json(scenes_file)
	if not data is Dictionary:
		print("MOTION_BENCH ERROR cannot read ", scenes_file)
		return 4
	var sv: SubViewport = SubViewport.new()
	sv.size = Vector2i(64, 36)
	sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	main.add_child(sv)
	var cam: Camera3D = Camera3D.new()
	sv.add_child(cam)
	var layer: CanvasLayer = CanvasLayer.new()
	sv.add_child(layer)
	var fu: Node = FilmUI.new()
	sv.add_child(fu)
	fu.setup(main.get("registry"), main.get("baker"), main.get("exprs"), cam, {"sun": main.get("sun"), "fill": main.get("fill_light"), "rim": main.get("rim_light"), "env": main.get("world_env"), "ground": main.get("ground")}, layer)
	fu.set("render_mode", true)
	var ne: int = fu.call("load_scenes", data, scenes_file.get_file())
	if ne > 0:
		print("MOTION_BENCH ERROR scene has errors: ", ne)
		for iss: Dictionary in fu.get("issues"):
			print("ISSUE %s %s %s %s" % [iss.get("sev", ""), iss.get("code", ""), iss.get("where", ""), iss.get("msg", "")])
		return 4
	var pl: Node3D = fu.get("player")
	var total: float = pl.total()
	var n: int = int(floor(total * fps))
	var result: Dictionary = {"format": "blockstory.motion_bench/1", "scenes_file": scenes_file.get_file(), "fps": fps, "frames": n, "duration": total, "modes": {}}
	var seq_poses: Dictionary = {}
	for mode: String in modes:
		var t_start: int = Time.get_ticks_msec()
		var seq: bool = mode == "sequential"
		if pl.has_method("reset_motion_history"):
			pl.reset_motion_history()
		var actors: Dictionary = {}
		var prev: Dictionary = {}
		var prev_shot: int = -1
		var diverge_max: float = 0.0
		for fi: int in range(n):
			var t: float = float(fi) / float(fps)
			var shot: int = pl.shot_at(t)
			if shot != prev_shot:
				prev.clear()
				prev_shot = shot
			pl.evaluate(t, seq)
			var others: Dictionary = {}
			for cid: String in pl.chars.keys():
				var c0: Node3D = pl.chars[cid]
				if c0.visible:
					others[cid] = _rig_box(c0.rig, "Spine", "TorsoMesh")
			var held_by: Dictionary = {}
			var props_boxes: Dictionary = {}
			for pid: String in pl.prop_nodes.keys():
				var pn: Node3D = pl.prop_nodes[pid]
				if not is_instance_valid(pn) or not pn.is_visible_in_tree():
					continue
				var par: Node = pn.get_parent()
				if par != null and str(par.name).begins_with("Grip"):
					held_by[pid] = par
				var bx: Array = []
				for m: MeshInstance3D in _meshes(pn):
					bx.append(_box(m))
				props_boxes[pid] = bx
			var world: Array = []
			if pl.set_b != null:
				for nodes: Array in pl.set_b.contact_meshes.values():
					for m2: MeshInstance3D in nodes:
						if is_instance_valid(m2) and m2.is_inside_tree():
							world.append(_box(m2))
			for cid: String in pl.chars.keys():
				var c: Node3D = pl.chars[cid]
				if not c.visible or not c.get("rig") is Dictionary:
					continue
				var rig: Dictionary = c.rig
				if not rig.has("UpperArmL"):
					continue
				var a: Dictionary = actors.get(cid, {"frames": 0, "arm_body_frames": 0, "arm_body_max_m": 0.0, "arm_body_first_s": -1.0,
					"arm_arm_frames": 0, "arm_leg_frames": 0, "held_sink_frames": 0, "held_sink_max_m": 0.0, "held_float_frames": 0, "held_float_max_m": 0.0,
					"body_world_frames": 0, "body_world_max_m": 0.0, "hand_world_frames": 0, "hand_world_max_m": 0.0, "body_body_frames": 0,
					"max_joint_deg_s": 0.0, "max_joint": "", "max_joint_t": 0.0, "joint_fast_frames": 0, "max_joint_acc": 0.0, "acc_spike_frames": 0,
					"foot_slip_frames": 0, "foot_slip_max_m_s": 0.0, "pose_hash": []})
				a["frames"] = int(a["frames"]) + 1
				var torso: Array = _rig_box(rig, "Spine", "TorsoMesh") + _rig_box(rig, "Head", "HeadMesh")
				var arms: Dictionary = {}
				for s: String in ["L", "R"]:
					arms[s] = _rig_box(rig, "UpperArm" + s, "UpperArmMesh", true) + _rig_box(rig, "Forearm" + s, "ForearmMesh") + _rig_box(rig, "Hand" + s, "HandMesh")
				var pb: float = maxf(_pen(arms["L"], torso), _pen(arms["R"], torso))
				if pb > PEN_TOL:
					_flag(a, "arm_body", t)
				a["arm_body_max_m"] = maxf(float(a["arm_body_max_m"]), pb)
				var fl: Array = _rig_box(rig, "Forearm" + "L", "ForearmMesh") + _rig_box(rig, "HandL", "HandMesh")
				var fr: Array = _rig_box(rig, "ForearmR", "ForearmMesh") + _rig_box(rig, "HandR", "HandMesh")
				if _pen(fl, fr) > PEN_TOL:
					_flag(a, "arm_arm", t)
				var legs: Array = _rig_box(rig, "ThighL", "ThighMesh") + _rig_box(rig, "ThighR", "ThighMesh")
				if _pen(arms["L"].slice(1) + arms["R"].slice(1), legs) > PEN_TOL:
					_flag(a, "arm_leg", t)
				# held props: sink into hand/fingers (palm OBB) or float away from grip
				for pid: String in held_by.keys():
					var g: Node3D = held_by[pid]
					if not rig.values().has(g):
						continue
					var side: String = "L" if str(g.name).ends_with("L") else "R"
					var hand_b: Array = _rig_box(rig, "Hand" + side, "HandMesh")
					var sink: float = _pen(props_boxes[pid], hand_b)
					if sink > HOLD_TOL:
						_flag(a, "held_sink", t)
					a["held_sink_max_m"] = maxf(float(a["held_sink_max_m"]), sink)
					# float: gap between hand box and nearest prop box (approx by centers minus extents)
					var gap: float = INF
					for pbx: Dictionary in props_boxes[pid]:
						for hb: Dictionary in hand_b:
							var d: Vector3 = (pbx["center"] as Vector3) - (hb["center"] as Vector3)
							var ax: Vector3 = d.normalized() if d.length() > 0.0001 else Vector3.UP
							gap = minf(gap, d.length() - Core.projection_radius(pbx, ax) - Core.projection_radius(hb, ax))
					if gap < INF and gap > 0.03:
						_flag(a, "held_float", t)
						a["held_float_max_m"] = maxf(float(a["held_float_max_m"]), gap)
				# body vs furniture narrow phase (tables) and vs unheld props
				var body: Array = torso + _rig_box(rig, "ThighL", "ThighMesh") + _rig_box(rig, "ThighR", "ThighMesh") + _rig_box(rig, "ShinL", "ShinMesh") + _rig_box(rig, "ShinR", "ShinMesh")
				var hands: Array = arms["L"].slice(1) + arms["R"].slice(1)
				var obst: Array = world.duplicate()
				for pid2: String in props_boxes.keys():
					if not held_by.has(pid2):
						obst.append_array(props_boxes[pid2])
				var bw: float = _pen(body, obst)
				if bw > 0.02:
					_flag(a, "body_world", t)
				a["body_world_max_m"] = maxf(float(a["body_world_max_m"]), bw)
				var hw: float = _pen(hands, world)
				if hw > 0.01:
					_flag(a, "hand_world", t)
				a["hand_world_max_m"] = maxf(float(a["hand_world_max_m"]), hw)
				for oc: String in others.keys():
					if oc != cid and _pen(torso.slice(0, 1), others[oc]) > 0.02:
						_flag(a, "body_body", t)
						break
				# joint velocity / acceleration
				var q: Dictionary = {}
				for j: String in ALL_J:
					if rig.has(j):
						q[j] = (rig[j] as Node3D).basis.orthonormalized().get_rotation_quaternion()
				var feet: Dictionary = {}
				for s2: String in ["L", "R"]:
					if rig.has("Foot" + s2):
						feet[s2] = (rig["Foot" + s2] as Node3D).global_position
				var pr: Dictionary = prev.get(cid, {})
				var vel: Dictionary = {}
				if not pr.is_empty() and int(pr["inst"]) == c.get_instance_id():
					var fast: bool = false
					var spike: bool = false
					for j2: String in q.keys():
						if not pr["q"].has(j2):
							continue
						var v: float = rad_to_deg((q[j2] as Quaternion).angle_to(pr["q"][j2])) * fps
						vel[j2] = v
						if v > float(a["max_joint_deg_s"]):
							a["max_joint_deg_s"] = v
							a["max_joint"] = j2
							a["max_joint_t"] = t
						if v > 720.0:
							fast = true
						if pr.has("v") and pr["v"].has(j2):
							var acc: float = absf(v - float(pr["v"][j2])) * fps
							a["max_joint_acc"] = maxf(float(a["max_joint_acc"]), acc)
							if acc > 30000.0:
								spike = true
					if fast:
						_flag(a, "joint_fast", t)
					if spike:
						_flag(a, "acc_spike", t)
					# planted foot slip: foot near its local minimum height, moving horizontally
					# support foot = the lower foot; slip only if it is within 3 cm of the ground and moves horizontally
					var low: String = ""
					for s3: String in feet.keys():
						if low == "" or (feet[s3] as Vector3).y < (feet[low] as Vector3).y:
							low = s3
					if low != "" and pr["feet"].has(low):
						var p0: Vector3 = pr["feet"][low]
						var p1: Vector3 = feet[low]
						var ground: float = c.global_position.y
						if p1.y - ground < 0.03 and p0.y - ground < 0.03:
							var sp: float = Vector2(p1.x - p0.x, p1.z - p0.z).length() * fps
							if sp > 3.0 and OS.has_environment("BENCH_DEBUG"):
								print("SLIPDBG %s t=%.3f %s %s->%s" % [cid, t, low, p0, p1])
							if sp > SLIP_TOL:
								_flag(a, "foot_slip", t)
								a["foot_slip_max_m_s"] = maxf(float(a["foot_slip_max_m_s"]), sp)
				if OS.has_environment("BENCH_TRACE") and absf(t - float(OS.get_environment("BENCH_TRACE"))) < 0.07 and cid == OS.get_environment("BENCH_CID"):
					print("TRACE t=%.3f thR=%s shR=%s fR=%s footR=%s root=%s st=%s" % [t, rig["ThighR"].rotation, rig["ShinR"].rotation, rig["FootR"].rotation, feet.get("R"), c.global_position, pl.char_state(cid, t).get("moving")])
				prev[cid] = {"inst": c.get_instance_id(), "q": q, "v": vel, "feet": feet, "root": c.global_position}
				if seq:
					var key: String = "%s@%d" % [cid, fi]
					var arr: Array = []
					for j3: String in ARM_J:
						arr.append((rig[j3] as Node3D).quaternion)
					seq_poses[key] = arr
				elif seq_poses.has("%s@%d" % [cid, fi]):
					var ref: Array = seq_poses["%s@%d" % [cid, fi]]
					for ji: int in range(ARM_J.size()):
						diverge_max = maxf(diverge_max, rad_to_deg((rig[ARM_J[ji]] as Node3D).quaternion.angle_to(ref[ji])))
				actors[cid] = a
			if fi % 600 == 0:
				print("MOTION_BENCH %s %d/%d" % [mode, fi, n])
			if fi % 60 == 0:
				# progress file: Windows buffers redirected stdout, so the launcher reads this instead
				var pf: FileAccess = FileAccess.open(out_dir.path_join("motion_bench_progress.txt"), FileAccess.WRITE)
				if pf != null:
					pf.store_string("%s %d %d" % [mode, fi, n])
					pf.close()
		for cid2: String in actors.keys():
			(actors[cid2] as Dictionary).erase("pose_hash")
		result["modes"][mode] = {"actors": actors, "seconds": float(Time.get_ticks_msec() - t_start) / 1000.0}
		if not seq:
			result["modes"][mode]["seek_vs_sequential_max_arm_deg"] = diverge_max
	# totals for quick comparison
	var tot: Dictionary = {}
	for mode2: String in result["modes"].keys():
		var s: Dictionary = {}
		for cid3: String in result["modes"][mode2]["actors"].keys():
			var a2: Dictionary = result["modes"][mode2]["actors"][cid3]
			for k: String in a2.keys():
				if k.ends_with("_frames") and k != "frames":
					s[k] = int(s.get(k, 0)) + int(a2[k])
				elif k.begins_with("max_") or k.ends_with("_max_m") or k.ends_with("_max_m_s"):
					if typeof(a2[k]) == TYPE_FLOAT:
						s[k] = maxf(float(s.get(k, 0.0)), float(a2[k]))
		tot[mode2] = s
	result["totals"] = tot
	if pl.has_method("lens_report"):
		result["lens"] = pl.lens_report()
	if pl.has_method("bake_report"):
		result["bake"] = pl.bake_report()
	var f: FileAccess = FileAccess.open(out_dir.path_join("motion_bench.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(result, "  "))
	f.close()
	print("MOTION_BENCH_TOTALS ", JSON.stringify(tot))
	if not snaps.is_empty():
		sv.size = Vector2i(960, 540)
		sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		cam.current = true
		for ts: String in snaps:
			var tt: float = float(ts)
			await fu.call("prepare_frame", tt)
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img: Image = sv.get_texture().get_image()
			img.save_jpg(out_dir.path_join("snap_%06.2f.jpg" % tt), 0.85)
		print("MOTION_BENCH_SNAPS ", snaps.size())
	sv.queue_free()
	return 0
