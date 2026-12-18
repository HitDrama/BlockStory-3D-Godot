extends RefCounted
## RC16: immutable scene-local dressing. The same resolver is used by timeline, validator and player.
static func resolve(base: Dictionary, sc: Dictionary) -> Dictionary:
	if not sc.has("world") or base.is_empty():
		return base
	var env: Dictionary = base.duplicate(true)
	var w: Dictionary = sc["world"]
	var layout: Dictionary = env.get("builder", {}).get("layout", {})
	if layout.is_empty():
		return env
	if w.has("floor_color"):
		if not layout.has("floor"):
			layout["floor"] = {}
		layout["floor"]["color"] = w["floor_color"]
	if w.has("wall_color") and str(layout.get("type", "")) == "interior":
		for side: String in layout.get("walls", {}).keys():
			layout["walls"][side]["color"] = w["wall_color"]
	var items: Array = layout.get("items", [])
	var slots: Array = env.get("prop_slots", [])
	for item: Dictionary in w.get("items", []):
		var it: Dictionary = item.duplicate(true)
		it.erase("id")
		it.erase("surfaces")
		items.append(it)
		if str(item["piece"]) == "world_table":
			var at: Array = item["position"]
			var yaw: float = -deg_to_rad(float(item.get("rotation_deg", 0.0)))
			for surface: Dictionary in item.get("surfaces", []):
				var offset: Array = surface["offset"]
				var pos: Vector3 = Vector3(float(offset[0]), 0.8, float(offset[1])).rotated(Vector3.UP, yaw) + Vector3(float(at[0]), float(at[1]), float(at[2]))
				slots.append({"id": surface["id"], "position": [pos.x, pos.y, pos.z], "accepts": ["small", "food", "book", "drink"]})
	layout["items"] = items
	env["prop_slots"] = slots
	var spots: Array = env.get("spots", [])
	var extra: Array = layout.get("extra_spots", [])
	for custom: Dictionary in w.get("stand_spots", []):
		var spot: Dictionary = custom.duplicate(true)
		spot["kind"] = "stand"
		spot["capacity"] = 1
		spot["facing_deg"] = float(spot.get("facing_deg", 0.0))
		spots.append(spot)
		extra.append(spot.duplicate(true))
	layout["extra_spots"] = extra
	env["spots"] = spots
	return env

static func errors(base: Dictionary, sc: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if not sc.has("world"):
		return out
	var layout: Dictionary = base.get("builder", {}).get("layout", {})
	if layout.is_empty():
		out.append("world requires a procedural layout")
		return out
	var w: Dictionary = sc["world"]
	if w.has("wall_color") and str(layout.get("type", "")) != "interior":
		out.append("wall_color requires an interior")
	var size: Array = layout.get("size", [0, 0, 0])
	var ids: Dictionary = {}
	for key: String in ["spots", "prop_slots"]:
		for anchor: Dictionary in base.get(key, []):
			ids[str(anchor["id"])] = true
	for key: String in ["items", "stand_spots"]:
		for item: Dictionary in w.get(key, []):
			var id: String = str(item["id"])
			if ids.has(id):
				out.append("duplicate world id: " + id)
			ids[id] = true
			var at: Array = item["position"]
			if absf(float(at[0])) > float(size[0]) * 0.5 or absf(float(at[2])) > float(size[2]) * 0.5 or absf(float(at[1])) > 0.001:
				out.append("world origin out of bounds or not on ground: " + id)
			for surface: Dictionary in item.get("surfaces", []):
				var sid: String = str(surface["id"])
				if ids.has(sid):
					out.append("duplicate world surface: " + sid)
				ids[sid] = true
	return out
