extends SceneTree
## RC24: Pro key round trip. Needs a key made by the vendor tool for THIS machine: -- --key=BS3D-...
## Without --key it checks only rejection paths and the Free rules.
const Edition: GDScript = preload("res://scripts/core/edition.gd")

func _initialize() -> void:
	var key: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--key="):
			key = a.substr(6)
	var fails: int = 0
	var checks: int = 0
	var mid: String = Edition.machine_code()
	print("MACHINE_CODE " + mid)
	var cases: Array = []
	cases.append(["rac", Edition.verify_key("hello").get("ok") == false])
	cases.append(["dinh dang thieu chu ky", Edition.verify_key("BS3D-abc").get("ok") == false])
	if key != "":
		cases.append(["key dung may nay = pro", Edition.verify_key(key).get("edition") == "pro" and bool(Edition.verify_key(key).get("ok"))])
		cases.append(["key may khac bi tu choi", not bool(Edition.verify_key(key, "0000-0000-0000-0000").get("ok"))])
		var parts: PackedStringArray = key.split(".")
		var tam: String = parts[0].substr(0, parts[0].length() - 3) + ("A" if not parts[0].ends_with("A") else "B") + parts[0].substr(parts[0].length() - 2) + "." + parts[1]
		cases.append(["key bi sua payload bi tu choi", not bool(Edition.verify_key(tam).get("ok"))])
		var sg: String = parts[1]
		var tam2: String = parts[0] + "." + sg.substr(0, 10) + ("x" if sg[10] != "x" else "y") + sg.substr(11)
		cases.append(["key bi sua chu ky bi tu choi", not bool(Edition.verify_key(tam2).get("ok"))])
	var root: String = OS.get_user_data_dir().path_join("lictest")
	DirAccess.make_dir_recursive_absolute(root.path_join("config"))
	DirAccess.remove_absolute(Edition.usage_path(root))
	cases.append(["free: 720p ok", bool(Edition.can_render(root, "free", false, 60.0, "fast")["ok"])])
	cases.append(["free: 1080p bi chan", not bool(Edition.can_render(root, "free", false, 60.0, "cinematic")["ok"])])
	cases.append(["free: ngang 5 phut bi chan", not bool(Edition.can_render(root, "free", false, 300.5, "fast")["ok"])])
	cases.append(["free: short 31s bi chan", not bool(Edition.can_render(root, "free", true, 31.0, "fast")["ok"])])
	Edition.count_render(root, false)
	Edition.count_render(root, false)
	cases.append(["free: video ngang thu 3 trong ngay bi chan", not bool(Edition.can_render(root, "free", false, 60.0, "fast")["ok"])])
	cases.append(["free: short van con luot", bool(Edition.can_render(root, "free", true, 20.0, "fast")["ok"])])
	cases.append(["pro: ngang 40 phut ok", bool(Edition.can_render(root, "pro", false, 2400.0, "ultra")["ok"])])
	cases.append(["pro: short 3 phut ok, 3:01 bi chan", bool(Edition.can_render(root, "pro", true, 180.0, "cinematic")["ok"]) and not bool(Edition.can_render(root, "pro", true, 181.0, "cinematic")["ok"])])
	for c: Array in cases:
		checks += 1
		if not bool(c[1]):
			fails += 1
			print("FAIL " + str(c[0]))
	DirAccess.remove_absolute(Edition.usage_path(root))
	print("LICENSE_RESULT %s checks=%d failures=%d" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(0 if fails == 0 else 1)
