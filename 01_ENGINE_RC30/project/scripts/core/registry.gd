extends RefCounted
const WardrobeCatalog: GDScript = preload("res://scripts/engines/wardrobe_catalog.gd")
const RetargetLib: GDScript = preload("res://scripts/engines/retarget_lib.gd")
## BlockStory Asset Registry V1 - doc packs/<pack_id>/pack.json (docs/spec/ASSET_REGISTRY_V1.md)

const PREFIX_TYPE: Dictionary = {
	"chr": "character", "env": "environment", "prp": "prop", "act": "action", "exp": "expression", "cam": "camera",
	"trn": "transition", "sfx": "sfx", "amb": "ambient", "bgm": "bgm", "voc": "voice", "lgt": "lighting", "wth": "weather", "ovl": "overlay", "vfx": "vfx"}

var assets: Dictionary = {}
var packs: Dictionary = {}
var issues: Array[String] = []
var _id_re: RegEx = RegEx.create_from_string("^(chr|env|prp|act|exp|cam|trn|sfx|amb|bgm|voc|lgt|wth|ovl|vfx)_[a-z0-9]+(_[a-z0-9]+)*$")


func load_dir(dir_path: String) -> void:
	var d: DirAccess = DirAccess.open(dir_path)
	if d == null:
		issues.append("Khong mo duoc thu muc goi: %s" % dir_path)
		return
	for sub: String in d.get_directories():
		var pj: String = dir_path.path_join(sub).path_join("pack.json")
		if FileAccess.file_exists(pj):
			load_pack(pj)


## RC25: drop every asset of a pack (used before reloading an edited user character set).
func unload_pack(pid: String) -> void:
	for id: String in assets.keys():
		if str((assets[id] as Dictionary).get("_pack", "")) == pid:
			assets.erase(id)
	packs.erase(pid)


func load_pack(path: String) -> void:
	var txt: String = FileAccess.get_file_as_string(path)
	var data: Variant = JSON.parse_string(txt)
	if typeof(data) != TYPE_DICTIONARY:
		issues.append("pack.json khong doc duoc: %s" % path)
		return
	var pack: Dictionary = data
	if str(pack.get("schema", "")) != "blockstory.pack/1":
		issues.append("pack.json sai schema: %s" % path)
		return
	var info: Dictionary = pack.get("pack", {})
	var pid: String = str(info.get("pack_id", ""))
	packs[pid] = info
	for a: Variant in pack.get("assets", []):
		if typeof(a) != TYPE_DICTIONARY:
			issues.append("%s: asset khong phai object" % pid)
			continue
		var asset: Dictionary = a
		var id: String = str(asset.get("id", ""))
		if _id_re.search(id) == null:
			issues.append("%s: ID sai mau '%s'" % [pid, id])
			continue
		var want: String = PREFIX_TYPE.get(id.get_slice("_", 0), "")
		if str(asset.get("type", "")) != want:
			issues.append("%s: '%s' co type '%s', can '%s'" % [pid, id, asset.get("type", ""), want])
			continue
		for req: String in ["name", "version", "status", "license", "ai_hint"]:
			if not asset.has(req):
				issues.append("%s: '%s' thieu truong '%s'" % [pid, id, req])
		if assets.has(id):
			issues.append("ID trung: '%s'" % id)
			continue
		asset["_pack"] = pid
		asset["_dir"] = path.get_base_dir()
		if str(asset.get("type", "")) == "character" and asset.has("appearance_slots"):
			# RC23: every character can wear the shared wardrobe catalogue (hair, outfits, accessories)
			asset["appearance_slots"] = WardrobeCatalog.extend_slots(asset["appearance_slots"])
		assets[id] = asset
		if asset.has("retarget_clip"):
			# RC19: imported humanoid clip retargeted to blocky_v1; a broken clip disables only this action
			if not RetargetLib.register(id, path.get_base_dir().path_join(str(asset["retarget_clip"]))):
				issues.append("%s: clip '%s' khong doc duoc" % [pid, asset["retarget_clip"]])
				assets.erase(id)


func get_asset(id: String, type_name: String = "") -> Dictionary:
	if not assets.has(id):
		return {}
	var a: Dictionary = assets[id]
	if type_name != "" and str(a.get("type", "")) != type_name:
		return {}
	return a


func list_ids(type_name: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in assets.keys():
		if str(assets[id].get("type", "")) == type_name:
			out.append(id)
	out.sort()
	return out


## Ngoai hinh = mac dinh cua slot + ghi de (da kiem tra). Tra ve {appearance, errors}.
func resolve_appearance(chr_id: String, overrides: Dictionary = {}) -> Dictionary:
	var chr: Dictionary = get_asset(chr_id, "character")
	var out: Dictionary = {}
	var errors: Array[String] = []
	if chr.is_empty():
		errors.append("Khong co nhan vat '%s'" % chr_id)
		return {"appearance": out, "errors": errors}
	var slots: Dictionary = chr.get("appearance_slots", {})
	for k: String in slots.keys():
		var s: Dictionary = slots[k]
		out[k] = s.get("default")
	for k: String in overrides.keys():
		if not slots.has(k):
			errors.append("Nhan vat %s khong co slot '%s'" % [chr_id, k])
			continue
		var s: Dictionary = slots[k]
		var v: Variant = overrides[k]
		var kind: String = str(s.get("kind", ""))
		if kind == "option" and not (s.get("options", []) as Array).has(v):
			errors.append("'%s' khong co trong %s" % [str(v), str(s.get("options", []))])
			continue
		if kind == "options_multi":
			var ok: bool = true
			for x: Variant in (v as Array):
				if not (s.get("options", []) as Array).has(x):
					errors.append("'%s' khong co trong %s" % [str(x), str(s.get("options", []))])
					ok = false
			if not ok:
				continue
		if kind == "number" and (float(v) < float(s.get("min", -1e9)) or float(v) > float(s.get("max", 1e9))):
			errors.append("%s=%s ngoai khoang" % [k, str(v)])
			continue
		out[k] = v
	return {"appearance": out, "errors": errors}
