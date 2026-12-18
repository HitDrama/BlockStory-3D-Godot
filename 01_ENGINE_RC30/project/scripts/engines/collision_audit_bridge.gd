extends RefCounted
## RC17X: serialize actual evaluated proxy geometry for an independent FCL audit.
## Reports candidates, not exact mesh intersection or validated contact. No pose changes.
const Core: GDScript = preload("res://scripts/engines/collision_core.gd")
const GlbRuntime: GDScript = preload("res://scripts/assets/glb_runtime.gd")

static func v3(v: Vector3) -> Array:
	return [v.x, v.y, v.z]

static func record(b: Dictionary, id: String, category: String, owner: String, part: String, holder: String = "") -> Dictionary:
	var ax: Array = b["axes"]
	return {"id":id, "category":category, "owner":owner, "part":part, "holder":holder, "center":v3(b["center"]), "half":v3(b["half"]), "axes":[v3(ax[0]),v3(ax[1]),v3(ax[2])]}

static func snapshot(pl: Node3D, t: float) -> Dictionary:
	var boxes: Array = []
	var unsupported: Array = []
	for cid: String in pl.chars.keys():
		var ch: Node3D = pl.chars[cid]
		var asset: Dictionary = pl.registry.get_asset(str(pl.cast_map[cid]["character"]))
		if GlbRuntime.is_glb(asset):
			unsupported.append(cid)
			continue
		var rig: Dictionary = ch.rig
		var parts: Array = [["Spine", "TorsoMesh", "torso"], ["Head", "HeadMesh", "head"]]
		for side: String in ["L", "R"]:
			parts.append_array([["UpperArm"+side,"UpperArmMesh","arm"],["Forearm"+side,"ForearmMesh","arm"],["Hand"+side,"HandMesh","hand"],["Thigh"+side,"ThighMesh","leg"],["Shin"+side,"ShinMesh","leg"],["Foot"+side,"ShoeMesh","leg"]])
		for p: Array in parts:
			if not rig.has(p[0]):
				continue
			var m: MeshInstance3D = Core.mesh_named(rig[p[0]], p[1])
			if m != null:
				boxes.append(record(Core.box_for(m, str(p[0]).begins_with("UpperArm")), cid+":"+str(p[0])+":"+str(p[1]), "actor", cid, p[2]))
	# Only props currently held; approximate by registered dimensions and actual transform.
	for pid: String in pl.prop_nodes.keys():
		var pn: Node3D = pl.prop_nodes[pid]
		if not is_instance_valid(pn) or not pn.is_visible_in_tree():
			continue
		var state: Dictionary = pl._state_at(pid,t)
		if str(state.get("mode", "")) != "hand":
			continue
		var asset: Dictionary = pn.get_meta("asset", {})
		var sz: Array = asset.get("size_m", [0.5,0.5,0.5])
		var basis: Basis = pn.global_transform.basis
		var half: Vector3 = Vector3(float(sz[0])*basis.x.length(),float(sz[1])*basis.y.length(),float(sz[2])*basis.z.length())*0.5
		var ob: Dictionary = {"center":pn.global_transform * Vector3(0,float(sz[1])*0.5,0), "half":half, "axes":[basis.x.normalized(),basis.y.normalized(),basis.z.normalized()]}
		boxes.append(record(ob, "held:"+pid, "prop", pid, "held", str(state.get("who",""))))
	# Static authored obstacle proxies; exclude stale home obstacle of held props.
	if pl.set_b != null:
		for o: Dictionary in pl.set_b.obstacles:
			var oid: String = str(o.get("id", ""))
			if oid.begins_with("prop:") and pl.prop_nodes.has(oid.substr(5)):
				var state: Dictionary = pl._state_at(oid.substr(5),t)
				if str(state.get("mode", "")) != "fixed":
					continue
			if pl.set_b.contact_meshes.has(oid):
				var part_i: int = 0
				for mesh: MeshInstance3D in pl.set_b.contact_meshes[oid]:
					if not is_instance_valid(mesh) or not mesh.is_inside_tree():
						continue
					boxes.append(record(Core.box_for(mesh),oid+":part"+str(part_i),"world",oid,"table_component"))
					part_i += 1
				continue
			var c: Array = o.get("center", [0,0,0])
			var s: Array = o.get("size", [0,0,0])
			var half: Vector3 = Vector3(float(s[0]),float(s[1]),float(s[2]))*0.5
			if minf(half.x,minf(half.y,half.z)) <= 0.0:
				continue
			var ob: Dictionary = {"center":Vector3(float(c[0]),float(c[1]),float(c[2])), "half":half, "axes":[Vector3.RIGHT,Vector3.UP,Vector3.BACK]}
			boxes.append(record(ob, oid, "world", oid, "obstacle"))
	var sid: String = str(pl.scenes["scenes"][pl.cur_scene]["scene_id"]) if pl.cur_scene >= 0 else ""
	return {"t":t,"scene":sid,"boxes":boxes,"unsupported_glb_actors":unsupported}
