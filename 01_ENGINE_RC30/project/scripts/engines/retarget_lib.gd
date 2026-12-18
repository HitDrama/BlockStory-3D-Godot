extends RefCounted
## RC19: runtime store of retargeted clips (imported humanoid animation -> blocky_v1 pose keys)
## and the importer that turns a GLB/glTF file (or a folder of them) into a user action pack.
## Actions from imported clips are ordinary registry assets "act_<prefix>_<name>" with
## "retarget_clip": "clips/<file>.json", so Scene JSON, validator, layers and MotionBake use them unchanged.
const RT: GDScript = preload("res://scripts/engines/clip_retarget.gd")
static var _clips: Dictionary = {}


static func register(id: String, path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not raw is Dictionary or str(raw.get("format", "")) != "blockstory.retarget_clip/1" or not raw.get("keys") is Dictionary:
		return false
	var keys: Dictionary = raw["keys"]
	if not keys.has("hips_y") or (keys["hips_y"] as Array).size() < 2:
		return false
	_clips[id] = raw
	return true


static func has(id: String) -> bool:
	return _clips.has(id)


static func sample(id: String, t: float) -> Dictionary:
	return RT.sample(_clips[id], t)


static func clear() -> void:
	_clips.clear()


static func slug(s: String) -> String:
	var out: String = ""
	var prev_us: bool = true
	for ch: String in s.to_lower():
		var ok: bool = (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9")
		if ok:
			out += ch
			prev_us = false
		elif not prev_us:
			out += "_"
			prev_us = true
	return out.trim_suffix("_").left(40)


## Import every animation of one or more glTF/GLB files into <packs_root>/clips_<prefix>/.
## Never overwrites an existing pack folder. Returns {ok, pack_dir, actions[], skipped[], error}.
static func import_clips(sources: Array, packs_root: String, prefix: String, host: Node, fps: int = 30) -> Dictionary:
	var pfx: String = slug(prefix)
	if pfx == "":
		pfx = "clip"
	var pack_dir: String = packs_root.path_join("clips_" + pfx)
	if DirAccess.dir_exists_absolute(pack_dir):
		return {"ok": false, "error": "pack folder already exists: " + pack_dir}
	var assets: Array = []
	var files_out: Dictionary = {}
	var actions: Array = []
	var skipped: Array = []
	var used: Dictionary = {}
	for src: String in sources:
		var res: Dictionary = RT.convert_file(src, fps, host)
		if not bool(res.get("ok", false)):
			skipped.append({"file": src.get_file(), "reason": str(res.get("error", ""))})
			continue
		for clip: Dictionary in res["clips"]:
			var name: String = slug(str(clip["name"]))
			if name == "":
				name = "anim"
			var id: String = "act_%s_%s" % [pfx, name]
			var n: int = 2
			while used.has(id):
				id = "act_%s_%s_%d" % [pfx, name, n]
				n += 1
			used[id] = true
			var rel: String = "clips/%s.json" % id.substr(4)
			clip["id"] = id
			files_out[rel] = JSON.stringify(clip)
			assets.append({"id": id, "type": "action", "name": {"vi": str(clip["name"]), "en": str(clip["name"])}, "version": "1.0.0",
				"status": "experimental", "license": {"spdx": "LicenseRef-UserProvided", "redistributable": false, "notes": "Imported by the user from " + str(clip["source"]) + "; check the source licence (Quaternius UAL is CC0)."},
				"ai_hint": "Imported animation clip '%s' (%.1f s%s). Use as a full-body action or with layer upper/arm_l/arm_r/head." % [clip["name"], float(clip["duration"]), ", loop" if bool(clip["loop"]) else ""],
				"rig": "blocky_v1", "category": "imported", "source": "retarget", "loop": bool(clip["loop"]), "natural_duration": snappedf(maxf(0.1, float(clip["duration"])), 0.001),
				"layer": "full", "blend_in": 0.25, "blend_out": 0.25, "retarget_clip": rel})
			actions.append(id)
	if assets.is_empty():
		return {"ok": false, "error": "no humanoid animation imported", "skipped": skipped}
	DirAccess.make_dir_recursive_absolute(pack_dir.path_join("clips"))
	for rel2: String in files_out.keys():
		var f: FileAccess = FileAccess.open(pack_dir.path_join(rel2), FileAccess.WRITE)
		f.store_string(files_out[rel2])
		f.close()
	var pack: Dictionary = {"schema": "blockstory.pack/1", "pack": {"pack_id": "clips_" + pfx, "name": "Imported clips: " + pfx, "version": "1.0.0", "author": "user",
		"description": "Humanoid animations retargeted to blocky_v1 by BlockStory RC19.", "license": {"spdx": "LicenseRef-UserProvided", "redistributable": false, "notes": "user import"},
		"compat": {"engine": "godot-4.6", "blockstory_min": "1.0.0", "rigs": ["blocky_v1"], "face_systems": ["texture_face_v1"]}}, "assets": assets}
	var pf: FileAccess = FileAccess.open(pack_dir.path_join("pack.json"), FileAccess.WRITE)
	pf.store_string(JSON.stringify(pack, "  "))
	pf.close()
	return {"ok": true, "pack_dir": pack_dir, "actions": actions, "skipped": skipped}
