extends SceneTree
## RC28: toc do giong (co gian giu cao do) + toc do muc tieu tu/phut + nhip canh theo giong.
const VT: GDScript = preload("res://scripts/audio/voice_tempo.gd")
const Timeline: GDScript = preload("res://scripts/scene/timeline.gd")
const Registry: GDScript = preload("res://scripts/core/registry.gd")
const WavIO: GDScript = preload("res://scripts/audio/wav_io.gd")

var fails: int = 0
var checks: int = 0

func check(name: String, ok: bool, info: String = "") -> void:
	checks += 1
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + name + ("  " + info if info != "" else ""))


func _tone(path: String, secs: float, hz: float = 220.0) -> void:
	var rate: int = 22050
	var s: PackedFloat32Array = PackedFloat32Array()
	s.resize(int(secs * rate))
	for i: int in range(s.size()):
		s[i] = 0.5 * sin(TAU * hz * float(i) / float(rate))
	WavIO.write_wav16(path, s, rate)


func _zc_hz(path: String) -> float:
	var d: Dictionary = WavIO.decode_wav(FileAccess.get_file_as_bytes(path))
	var x: PackedFloat32Array = d["samples"]
	var n: int = 0
	for i: int in range(1, x.size()):
		if (x[i - 1] < 0.0) != (x[i] < 0.0):
			n += 1
	return float(n) * 0.5 / (float(x.size()) / float(d["rate"]))


func _initialize() -> void:
	# 1. dem tu, tu/phut, toc do can dat
	check("dem tu bo dau cau", VT.count_words("Wait — what? It's forty one.") == 5, str(VT.count_words("Wait — what? It's forty one.")))
	var words: Dictionary = {"L1": 30, "L2": 30}
	check("tu/phut = 60 tu / 20 s = 180", absf(VT.wpm(words, {"L1": 10.0, "L2": 10.0}) - 180.0) < 0.01)
	var r1: Dictionary = VT.speed_for_target(250.0, 180.0, 1.0)
	check("muc tieu 250 tu tu giong 180 -> 1.39x", absf(float(r1["speed"]) - 1.39) < 0.006 and not bool(r1["clamped"]), str(r1))
	var r2: Dictionary = VT.speed_for_target(400.0, 180.0, 1.0)
	check("muc tieu qua cao -> chan 1.60x, bao gioi han", absf(float(r2["speed"]) - 1.6) < 0.001 and bool(r2["clamped"]))
	var r3: Dictionary = VT.speed_for_target(200.0, 230.0, 1.15)
	check("giong TTS doc o 1.15x, 230 tu -> 200 tu = 1.00x", absf(float(r3["speed"]) - 1.0) < 0.006, str(r3))
	# 2. co gian that bang FFmpeg, giu cao do
	var ff: String = load("res://scripts/render/render_job.gd").find_ffmpeg()
	check("co FFmpeg", ff != "")
	var d0: String = OS.get_user_data_dir().path_join("vt_test")
	DirAccess.make_dir_recursive_absolute(d0)
	_tone(d0.path_join("A.wav"), 3.0)
	_tone(d0.path_join("B.wav"), 2.0)
	var files: Dictionary = {"A": d0.path_join("A.wav"), "B": d0.path_join("B.wav")}
	var res: Dictionary = VT.stretch(ff, files, 1.25, d0.path_join("out"))
	check("co gian 2 file khong loi", bool(res["ok"]) and (res["files"] as Dictionary).size() == 2, str(res["errors"]))
	if bool(res["ok"]):
		var da: float = float(WavIO.load_audio(res["files"]["A"])["duration"])
		check("3.0 s x1.25 -> 2.4 s", absf(da - 2.4) < 0.06, "%.3f" % da)
		var hz: float = _zc_hz(res["files"]["A"])
		check("giu cao do 220 Hz", absf(hz - 220.0) < 6.0, "%.1f Hz" % hz)
		var res2: Dictionary = VT.stretch(ff, files, 1.25, d0.path_join("out"))
		check("lan 2 dung lai cache", bool(res2["ok"]))
	check("khoa cache doi theo he so", VT.cache_key(files, 1.2) != VT.cache_key(files, 1.3))
	# 3. nhip canh: khoang nghi, giu hinh, shot khong loi ngan lai; thoi luong cau giu nguyen
	var reg: RefCounted = Registry.new()
	reg.load_dir("res://packs")
	var sc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://samples/scenes.short_city.json"))
	var durs: Dictionary = {}
	for s0: Dictionary in sc["scenes"]:
		for sh: Dictionary in s0["shots"]:
			for ln: Dictionary in sh.get("lines", []):
				durs[str(ln["line_id"])] = 2.0
	var t1: Dictionary = Timeline.sync(reg, sc, durs)
	var sc2: Dictionary = sc.duplicate(true)
	sc2["project"]["scene_speed"] = 1.4
	var t2: Dictionary = Timeline.sync(reg, sc2, durs)
	var a1: float = float(t1["total_duration"])
	var a2: float = float(t2["total_duration"])
	check("nhip canh 1.4x -> phim ngan hon", a2 < a1 - 0.3, "%.2f -> %.2f" % [a1, a2])
	var l2: Dictionary = (t2["lines"] as Array)[0]
	check("thoi luong cau giu nguyen (2.0 s)", absf(float(l2["end"]) - float(l2["start"]) - 2.0) < 0.002)
	var speech: float = 2.0 * durs.size()
	check("phan khong loi ngan lai ~1/1.4", absf((a2 - speech) - (a1 - speech) / 1.4) < 0.35, "%.2f vs %.2f" % [a2 - speech, (a1 - speech) / 1.4])
	var t3: Dictionary = Timeline.sync(reg, sc, durs)
	check("khong co scene_speed -> nhu cu", absf(float(t3["total_duration"]) - a1) < 0.001)
	# 4. schema nhan 2 truong moi
	var schema: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://schemas/scenes.schema.json"))
	sc2["project"]["target_wpm"] = 220
	var se: Array = load("res://scripts/scene/schema_check.gd").new(schema).validate(sc2)
	check("schema chap nhan scene_speed + target_wpm", se.is_empty(), str(se.slice(0, 2)))
	sc2["project"]["scene_speed"] = 3.0
	check("schema chan scene_speed 3.0", not load("res://scripts/scene/schema_check.gd").new(schema).validate(sc2).is_empty())
	print("VOICE_TEMPO_RESULT %s checks=%d failures=%d" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(0 if fails == 0 else 1)
