extends RefCounted
## RC25: a series ("bộ phim theo tập") = folder <root>/projects/series/<slug>/ with series.json + episodes/*.json.
## Free: open and render one episode at a time. Pro: batch-render every pending episode in order.

const CastSets: GDScript = preload("res://scripts/core/cast_sets.gd")


static func base_dir(root: String) -> String:
	return (root.path_join("projects") if root != "" else OS.get_user_data_dir().path_join("projects")).path_join("series")


static func list_series(root: String) -> Array:
	var out: Array = []
	var d: DirAccess = DirAccess.open(base_dir(root))
	if d == null:
		return out
	for sub: String in d.get_directories():
		var s: Dictionary = load_series(base_dir(root).path_join(sub))
		if not s.is_empty():
			out.append(s)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["name"]) < str(b["name"]))
	return out


static func load_series(dir: String) -> Dictionary:
	var p: String = dir.path_join("series.json")
	if not FileAccess.file_exists(p):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	if not v is Dictionary:
		return {}
	var s: Dictionary = v
	s["dir"] = dir
	if not s.has("episodes"):
		s["episodes"] = []
	return s


static func save_series(s: Dictionary) -> bool:
	var dir: String = str(s["dir"])
	DirAccess.make_dir_recursive_absolute(dir.path_join("episodes"))
	var copy: Dictionary = s.duplicate(true)
	copy.erase("dir")
	var f: FileAccess = FileAccess.open(dir.path_join("series.json"), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(copy, " "))
	f.close()
	return true


static func create(root: String, name: String) -> Dictionary:
	var dir: String = base_dir(root).path_join(CastSets.slug(name))
	if FileAccess.file_exists(dir.path_join("series.json")):
		return load_series(dir)
	var s: Dictionary = {"format": "blockstory.series/1", "name": name, "created": Time.get_datetime_string_from_system(), "episodes": [], "dir": dir}
	save_series(s)
	return s


## Copy an episode Scene JSON into the series (keeps the series self-contained). -> error text or ""
static func add_episode(s: Dictionary, src: String) -> String:
	var js: JSON = JSON.new()
	var v: Variant = js.data if js.parse(FileAccess.get_file_as_string(src)) == OK else null
	if not v is Dictionary or not (v as Dictionary).has("scenes"):
		return "Không phải Scene JSON: " + src.get_file()
	var n: int = (s["episodes"] as Array).size() + 1
	var title: String = str((v as Dictionary).get("project", {}).get("title", src.get_file().get_basename()))
	var fname: String = "tap_%03d_%s.json" % [n, CastSets.slug(title)]
	DirAccess.make_dir_recursive_absolute(str(s["dir"]).path_join("episodes"))
	var f: FileAccess = FileAccess.open(str(s["dir"]).path_join("episodes").path_join(fname), FileAccess.WRITE)
	if f == null:
		return "Không ghi được tập " + fname
	f.store_string(FileAccess.get_file_as_string(src))
	f.close()
	(s["episodes"] as Array).append({"n": n, "title": title, "file": "episodes/" + fname, "status": "chua_xuat", "output": "", "rendered_at": ""})
	save_series(s)
	return ""


static func episode_path(s: Dictionary, ep: Dictionary) -> String:
	return str(s["dir"]).path_join(str(ep["file"]))


static func status_vi(st: String) -> String:
	match st:
		"da_xuat": return "✔ đã xuất"
		"dang_xuat": return "… đang xuất"
		"loi": return "✖ lỗi"
	return "○ chưa xuất"
