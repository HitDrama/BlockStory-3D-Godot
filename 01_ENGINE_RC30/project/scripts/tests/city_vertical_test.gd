extends SceneTree
## RC26: prebuilt city Blockville (build, spots, doors, fast path finding, night windows) + 9:16 director remaps.
const Registry: GDScript = preload("res://scripts/core/registry.gd")
const SetBuilder: GDScript = preload("res://scripts/set/set_builder.gd")
const SP: GDScript = preload("res://scripts/scene/scene_player.gd")
const AA: GDScript = preload("res://scripts/engines/auto_acting.gd")

var fails: int = 0
var checks: int = 0

func check(name: String, ok: bool, info: String = "") -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL " + name + ("  " + info if info != "" else ""))


func _initialize() -> void:
	var reg: RefCounted = Registry.new()
	reg.load_dir("res://packs")
	var env: Dictionary = reg.get_asset("env_city_01")
	check("co boi canh env_city_01", not env.is_empty())
	var holder: Node3D = Node3D.new()
	root.add_child(holder)
	var t0: int = Time.get_ticks_msec()
	var sb: RefCounted = SetBuilder.new()
	var d: Dictionary = sb.build(env, holder)
	var build_ms: int = Time.get_ticks_msec() - t0
	check("dung khong loi", (d["errors"] as Array).is_empty(), ", ".join(d["errors"]))
	var ids: Array = []
	for s: Dictionary in d["spots"]:
		ids.append(str(s["id"]))
	var need: Array = ["police_door", "bank_door", "burger_door", "pizza_door", "toy_door", "news_door", "cinema_door", "hospital_door",
		"fire_station_door", "mart_door", "bus_stop", "hotdog_stand", "park_fountain", "playground", "crosswalk_north", "intersection"]
	var miss: Array = need.filter(func(x: String) -> bool: return not ids.has(x))
	check(">= 30 cho dung va du 16 dia diem chinh", ids.size() >= 30 and miss.is_empty(), str(miss))
	check("spot trong pack khop ban dung", (env.get("spots", []) as Array).size() == ids.size())
	# cua hang: cho dung o via he, khong nam trong vat can
	var blocked: Array = []
	for s2: Dictionary in d["spots"]:
		if str(s2["kind"]) in ["door", "stand"]:
			var p: Vector3 = Vector3(float(s2["position"][0]), 0, float(s2["position"][2]))
			if sb._blocked(p.x, p.z, 0.2):
				blocked.append(s2["id"])
	check("moi cua / cho dung deu trong (khong bi cay, cot den che)", blocked.is_empty(), str(blocked))
	var t1: int = Time.get_ticks_msec()
	var pa: Array = sb.find_path(Vector3(-49, 0, -8.4), Vector3(-32, 0, 26.0))
	var pb: Array = sb.find_path(Vector3(52, 0, -8.4), Vector3(51, 0, 12.5))
	var path_ms: int = Time.get_ticks_msec() - t1
	check("tim duong qua thanh pho (cong an -> dai phun nuoc, rap -> cay xang)", pa.size() >= 2 and pb.size() >= 2)
	check("tim duong nhanh (luoi vat can tinh san) %d ms, dung set %d ms" % [path_ms, build_ms], path_ms < 4000)
	var ok_line: bool = true
	for i: int in range(pa.size() - 1):
		ok_line = ok_line and sb._clear_line(pa[i], pa[i + 1], 0.25)
	check("duong di khong xuyen nha", ok_line)
	var win: int = 0
	var stack: Array = [holder]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.has_meta("city_windows"):
			win += 1
		stack.append_array(n.get_children())
	check("mat kinh cua so (%d khoi, ban dem tu sang)" % win, win >= 40)
	var tall: int = 0
	for o: Dictionary in d["obstacles"]:
		if float(o["size"][1]) > 30.0:
			tall += 1
	check("co nha cao tang that (> 30 m) la vat can", tall >= 3)
	# 9:16 director
	var p: Node3D = SP.new()
	p.set("aspect", 9.0 / 16.0)
	var c2: Dictionary = p.call("_vert_cam", {"preset": "cam_two_shot", "target": "a", "with": "b"})
	check("doc: two-shot -> medium cua nguoi noi, giu with", str(c2["preset"]) == "cam_medium" and str(c2["with"]) == "b")
	var c3: Dictionary = p.call("_vert_cam", {"preset": "cam_over_shoulder", "target": "a", "with": "b"})
	check("doc: over-shoulder -> medium close", str(c3["preset"]) == "cam_medium_close")
	var c4: Dictionary = p.call("_vert_cam", {"preset": "cam_two_shot", "keyframes": [{"t": 0}]})
	check("doc: camera keyframe giu nguyen", str(c4["preset"]) == "cam_two_shot")
	var wide: Dictionary = p.call("_vert_preset", reg.get_asset("cam_wide"))
	check("doc: ong kinh rong hon cho canh rong", float(wide["fov"]) > float(reg.get_asset("cam_wide")["fov"]) * 1.2)
	p.set("scenes", {"director": {}})
	check("doc: mac dinh cat nhanh", str(p.call("_pace_mode", {})) == "fast")
	p.set("scenes", {"director": {"pace": "normal"}})
	check("doc: ton trong pace da chon", str(p.call("_pace_mode", {})) == "normal")
	p.set("aspect", 16.0 / 9.0)
	p.set("scenes", {"director": {}})
	check("ngang: giu mac dinh normal", str(p.call("_pace_mode", {})) == "normal")
	var c5: Dictionary = p.call("_cam_seg", 0.0, {"camera": {"preset": "cam_two_shot", "target": "a", "with": "b"}, "shot_id": "x"}, 0.0)[0]
	check("ngang: two-shot giu nguyen", str(c5["preset"]) == "cam_two_shot")
	p.free()
	check("tu dien theo loi ke tieng Viet (bat ngo / buon / gioi thieu / vui / tuc gian)", AA.mood_of("Bỗng nhiên cửa mở toang.") == "surprise" and AA.mood_of("Tôi chỉ có một mình.") == "sad"
		and AA.mood_of("Đây là ông nội tôi.") == "intro" and AA.mood_of("Cuối cùng tôi đã thắng!") == "happy" and AA.mood_of("Ông ấy rất TỨC GIẬN.") == "angry")
	check("loi ke tieng Viet binh thuong -> dien nhe", AA.mood_of("Tôi đi học.") == "calm")
	print("CITY_VERTICAL_RESULT %s checks=%d failures=%d spots=%d build_ms=%d path_ms=%d" % ["PASS" if fails == 0 else "FAIL", checks, fails, ids.size(), build_ms, path_ms])
	holder.queue_free()
	quit(0 if fails == 0 else 1)
