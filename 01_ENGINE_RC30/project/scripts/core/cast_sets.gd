extends RefCounted
## RC25: user character sets ("bộ nhân vật"). Each set is an ordinary user pack
## <root>/user_assets/packs/cast_<slug>/pack.json whose characters are copies of a base character with the
## user's look (hair, outfit, colours, accessories...). Being a pack, the set is loaded by the registry,
## listed in the chatbot catalogue and usable in Scene JSON like any built-in character.

const VI_MAP: Dictionary = {"à": "a", "á": "a", "ạ": "a", "ả": "a", "ã": "a", "â": "a", "ầ": "a", "ấ": "a", "ậ": "a", "ẩ": "a", "ẫ": "a", "ă": "a", "ằ": "a", "ắ": "a", "ặ": "a", "ẳ": "a", "ẵ": "a",
	"è": "e", "é": "e", "ẹ": "e", "ẻ": "e", "ẽ": "e", "ê": "e", "ề": "e", "ế": "e", "ệ": "e", "ể": "e", "ễ": "e", "ì": "i", "í": "i", "ị": "i", "ỉ": "i", "ĩ": "i",
	"ò": "o", "ó": "o", "ọ": "o", "ỏ": "o", "õ": "o", "ô": "o", "ồ": "o", "ố": "o", "ộ": "o", "ổ": "o", "ỗ": "o", "ơ": "o", "ờ": "o", "ớ": "o", "ợ": "o", "ở": "o", "ỡ": "o",
	"ù": "u", "ú": "u", "ụ": "u", "ủ": "u", "ũ": "u", "ư": "u", "ừ": "u", "ứ": "u", "ự": "u", "ử": "u", "ữ": "u", "ỳ": "y", "ý": "y", "ỵ": "y", "ỷ": "y", "ỹ": "y", "đ": "d"}

const LOOK_KEYS: Array[String] = ["hair_style", "hair_color", "hair_color2", "shirt_style", "shirt", "pants", "shoes", "skin", "skirt", "accessories", "accent",
	"body_type", "eyes", "eye_color", "facial_hair", "face_style", "height_scale", "figure"]


static func slug(s: String) -> String:
	var r: String = ""
	for ch: String in s.to_lower().strip_edges():
		var c: String = str(VI_MAP.get(ch, ch))
		if (c >= "a" and c <= "z") or (c >= "0" and c <= "9"):
			r += c
		elif r != "" and not r.ends_with("_"):
			r += "_"
	r = r.trim_suffix("_")
	return r.substr(0, 24) if r != "" else "bo"


static func set_dir(packs_dir: String, set_name: String) -> String:
	return packs_dir.path_join("cast_" + slug(set_name))


## All user sets: [{"name", "pack_id", "dir", "characters": [{"id","name","base","look","note"}]}]
static func list_sets(packs_dir: String) -> Array:
	var out: Array = []
	var d: DirAccess = DirAccess.open(packs_dir)
	if d == null:
		return out
	for sub: String in d.get_directories():
		if not sub.begins_with("cast_"):
			continue
		var p: String = packs_dir.path_join(sub).path_join("pack.json")
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null
		if not v is Dictionary or not (v as Dictionary).get("pack", {}).get("user_cast_set", false):
			continue
		out.append(from_pack(v, packs_dir.path_join(sub)))
	return out


static func from_pack(v: Dictionary, dir: String) -> Dictionary:
	var info: Dictionary = v.get("pack", {})
	var chars: Array = []
	for a: Dictionary in v.get("assets", []):
		var look: Dictionary = {}
		for k: String in LOOK_KEYS:
			if (a.get("appearance_slots", {}) as Dictionary).has(k):
				look[k] = a["appearance_slots"][k].get("default")
		chars.append({"id": str(a["id"]), "name": str(a.get("name", {}).get("vi", "")), "base": str(a.get("based_on", "")), "look": look,
			"note": str(a.get("ai_hint", "")), "gender": str((a.get("tags", ["", ""]) as Array)[0]) if not (a.get("tags", []) as Array).is_empty() else ""})
	return {"name": str(info.get("name", "")), "pack_id": str(info.get("pack_id", "")), "dir": dir, "characters": chars}


## Write (create or update) a set. chars: [{"name", "base", "look": {...}, "note"}]. -> {"ok", "error", "dir", "ids"}
static func save_set(reg: RefCounted, packs_dir: String, set_name: String, chars: Array) -> Dictionary:
	if set_name.strip_edges().is_empty():
		return {"ok": false, "error": "Hãy đặt tên bộ nhân vật."}
	var sslug: String = slug(set_name)
	var assets: Array = []
	var ids: Array = []
	for c: Dictionary in chars:
		var base_id: String = str(c.get("base", "chr_ari"))
		var base: Dictionary = reg.get_asset(base_id)
		if base.is_empty() or str(base.get("type", "")) != "character":
			return {"ok": false, "error": "Nhân vật gốc không tồn tại: " + base_id}
		var cname: String = str(c.get("name", "")).strip_edges()
		if cname.is_empty():
			return {"ok": false, "error": "Có nhân vật chưa đặt tên."}
		var cid: String = "chr_u_%s_%s" % [sslug, slug(cname)]
		if ids.has(cid):
			return {"ok": false, "error": "Trùng tên nhân vật trong bộ: " + cname}
		ids.append(cid)
		var slots: Dictionary = (base.get("appearance_slots", {}) as Dictionary).duplicate(true)
		var look: Dictionary = c.get("look", {})
		for k: String in look.keys():
			if slots.has(k):
				var sd: Dictionary = slots[k]
				var val: Variant = look[k]
				if sd.has("options"):
					var vals: Array = val if val is Array else [val]
					for vv: Variant in vals:
						if not (sd["options"] as Array).has(str(vv)):
							return {"ok": false, "error": "%s: giá trị %s=%s không hợp lệ" % [cname, k, str(vv)]}
				sd["default"] = val
				slots[k] = sd
		var a: Dictionary = {"id": cid, "type": "character", "name": {"vi": cname, "en": cname}, "version": "1.0.0", "status": "experimental",
			"license": {"spdx": "LicenseRef-Own", "redistributable": true, "notes": "Nhân vật người dùng tạo trong BlockStory"},
			"ai_hint": str(c.get("note", "")) if str(c.get("note", "")) != "" else "Nhân vật trong bộ " + set_name,
			"tags": [str(c.get("gender", base.get("tags", ["", ""])[0] if not (base.get("tags", []) as Array).is_empty() else "")), "user_set", sslug],
			"based_on": base_id}
		for k2: String in ["rig", "height_m", "face_system", "expressions", "actions", "default_voice", "age_group"]:
			if base.has(k2):
				a[k2] = base[k2]
		a["appearance_slots"] = slots
		assets.append(a)
	var dir: String = set_dir(packs_dir, set_name)
	DirAccess.make_dir_recursive_absolute(dir)
	var pack: Dictionary = {"schema": "blockstory.pack/1", "pack": {"pack_id": "cast_" + sslug, "name": set_name, "version": "1.0.0", "author": "Người dùng",
		"description": "Bộ nhân vật tự tạo: " + set_name, "user_cast_set": true, "updated": Time.get_datetime_string_from_system(),
		"license": {"spdx": "LicenseRef-Own", "redistributable": true, "notes": "Tự tạo"},
		"compat": {"engine": "godot-4.6", "blockstory_min": "1.0.0", "rigs": ["blocky_v1"], "face_systems": ["texture_face_v1"]}}, "assets": assets}
	var f: FileAccess = FileAccess.open(dir.path_join("pack.json"), FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "Không ghi được " + dir}
	f.store_string(JSON.stringify(pack, " "))
	f.close()
	# hot reload into the running registry
	reg.unload_pack("cast_" + sslug)
	reg.load_pack(dir.path_join("pack.json"))
	return {"ok": true, "error": "", "dir": dir, "ids": ids}


static func delete_set(reg: RefCounted, packs_dir: String, set_name: String) -> bool:
	var dir: String = set_dir(packs_dir, set_name)
	reg.unload_pack("cast_" + slug(set_name))
	if FileAccess.file_exists(dir.path_join("pack.json")):
		DirAccess.remove_absolute(dir.path_join("pack.json"))
	return DirAccess.remove_absolute(dir) == OK
