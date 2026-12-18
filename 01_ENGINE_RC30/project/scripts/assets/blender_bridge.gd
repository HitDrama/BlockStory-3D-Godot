extends RefCounted
## V0.18: Blender che do nen (khong mo giao dien). Chi chay script TIN CAY cua tool: res://blender/bs_convert.py.
## - Khong bao gio chay script/macro trong file nguoi dung: --factory-startup + -Y (tat auto-run Python trong .blend).
## - Tim Blender: <root>/config/blender_path.txt -> bien moi truong BLENDER_PATH -> PATH -> C:/Program Files/Blender Foundation/*.
## - Khong chay luc dang render (goi tu man hinh nhap goi / dong lenh --asset-install).

const SCRIPT: String = "res://blender/bs_convert.py"

var exe: String = ""
var version: String = ""
var root: String = ""


func _init(root_dir: String = "") -> void:
	root = root_dir
	exe = find_blender(root)
	if exe != "":
		version = probe_version(exe)
		if version == "":
			exe = ""


func available() -> bool:
	return exe != ""


static func find_blender(root_dir: String) -> String:
	var cands: Array[String] = []
	if root_dir != "":
		var cfg: String = root_dir.path_join("config").path_join("blender_path.txt")
		if FileAccess.file_exists(cfg):
			cands.append(FileAccess.get_file_as_string(cfg).strip_edges())
	var env: String = OS.get_environment("BLENDER_PATH")
	if env != "":
		cands.append(env)
	var out: Array = []
	if OS.get_name() == "Windows":
		OS.execute("where", ["blender"], out, true)
	else:
		OS.execute("which", ["blender"], out, true)
	for line: String in str(out[0] if not out.is_empty() else "").split("\n"):
		if line.strip_edges() != "":
			cands.append(line.strip_edges())
	if OS.get_name() == "Windows":
		for base: String in ["C:/Program Files/Blender Foundation", "C:/Program Files (x86)/Blender Foundation"]:
			var d: DirAccess = DirAccess.open(base)
			if d == null:
				continue
			var subs: Array = Array(d.get_directories())
			subs.sort()
			subs.reverse()       # ban moi truoc (Blender 4.2 > 3.6)
			for s: String in subs:
				cands.append(base.path_join(s).path_join("blender.exe"))
	for c: String in cands:
		if c != "" and FileAccess.file_exists(c):
			return c
	return ""


static func probe_version(path: String) -> String:
	var out: Array = []
	var code: int = OS.execute(path, ["-b", "--factory-startup", "--version"], out, true)
	if code != 0 or out.is_empty():
		return ""
	var m: RegExMatch = RegEx.create_from_string("Blender (\\d+\\.\\d+(\\.\\d+)?)").search(str(out[0]))
	return m.get_string(1) if m != null else ""


## Doi so dong lenh (tach rieng de kiem thu): .blend duoc mo bang tham so file (khong auto-run), con lai nhap trong script.
static func build_args(src: String, dst: String, script_abs: String, opts: Dictionary) -> PackedStringArray:
	var a: PackedStringArray = ["-b", "--factory-startup", "-Y"]
	if src.get_extension().to_lower() == "blend":
		a.append(src)
	a.append_array(["--python-exit-code", "1", "-P", script_abs, "--", src, dst, JSON.stringify(opts)])
	return a


func convert(src: String, dst: String, opts: Dictionary = {}) -> Dictionary:
	if exe == "":
		return {"ok": false, "log": "Chua tim thay Blender (dat duong dan vao config/blender_path.txt)"}
	var script_abs: String = ProjectSettings.globalize_path(SCRIPT)
	var out: Array = []
	var args: PackedStringArray = build_args(ProjectSettings.globalize_path(src), ProjectSettings.globalize_path(dst), script_abs, opts)
	var code: int = OS.execute(exe, args, out, true)
	var log: String = str(out[0]) if not out.is_empty() else ""
	var ok: bool = code == 0 and FileAccess.file_exists(dst) and log.contains("BS_CONVERT=OK")
	return {"ok": ok, "code": code, "log": log}
