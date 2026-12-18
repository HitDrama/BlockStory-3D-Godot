extends RefCounted
## RC15: persistent look per authored shot, independent of playback/seek order.
const KEYS: Array[String] = ["shirt", "shirt_style", "pants", "shoes", "accessories", "sleeves"]

static func plan(data: Dictionary) -> Dictionary:
	var state: Dictionary = {}
	var result: Dictionary = {}
	for actor: Dictionary in data.get("cast", []):
		state[str(actor["cast_id"])] = actor.get("appearance", {}).duplicate(true)
	for scene: Dictionary in data.get("scenes", []):
		for shot: Dictionary in scene.get("shots", []):
			for change: Dictionary in shot.get("wardrobe", []):
				var cid: String = str(change.get("cast_id", ""))
				if not state.has(cid):
					continue
				var next: Dictionary = state[cid].duplicate(true)
				var patch: Dictionary = change.get("appearance", {})
				for k: String in KEYS:
					if patch.has(k):
						next[k] = patch[k].duplicate(true) if patch[k] is Array else patch[k]
				state[cid] = next
			result[str(shot["shot_id"])] = state.duplicate()
	return result

## Width/depth geometry only; no scale on arm/leg bones. IK lengths stay unchanged.
static func profile(kind: String) -> Dictionary:
	match kind:
		"slim": return {"torso": Vector3(0.82, 1.0, 0.88), "arm": 0.86, "leg": 0.87, "shoulder": 0.40, "hip": 0.14, "head": 0.95}
		"stocky": return {"torso": Vector3(1.27, 1.0, 1.38), "arm": 1.18, "leg": 1.13, "shoulder": 0.53, "hip": 0.18, "head": 1.0}
		"muscular": return {"torso": Vector3(1.40, 1.0, 1.25), "arm": 1.45, "leg": 1.13, "shoulder": 0.57, "hip": 0.18, "head": 1.0}
		"child": return {"torso": Vector3(0.88, 1.0, 0.90), "arm": 0.90, "leg": 0.90, "shoulder": 0.41, "hip": 0.15, "head": 1.16}
		"tall": return {"torso": Vector3(0.92, 1.0, 0.92), "arm": 0.92, "leg": 0.92, "shoulder": 0.43, "hip": 0.15, "head": 0.96}
		"chubby": return {"torso": Vector3(1.38, 1.0, 1.50), "arm": 1.22, "leg": 1.16, "shoulder": 0.54, "hip": 0.18, "head": 1.06}
		"lanky": return {"torso": Vector3(0.76, 1.0, 0.80), "arm": 0.74, "leg": 0.78, "shoulder": 0.39, "hip": 0.13, "head": 0.92}
		"elder": return {"torso": Vector3(0.94, 1.0, 1.04), "arm": 0.91, "leg": 0.92, "shoulder": 0.43, "hip": 0.15, "head": 1.03}
	return {"torso": Vector3.ONE, "arm": 1.0, "leg": 1.0, "shoulder": 0.45, "hip": 0.155, "head": 1.0}
