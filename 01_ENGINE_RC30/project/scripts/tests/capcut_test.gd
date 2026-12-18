extends SceneTree
## RC26.1: CapCut export - drag-and-drop package, native draft from a learned template, project list registration,
## integer JSON numbers, encrypted CapCut detection. Self-contained (fake render folder, fake CapCut projects folder).
const CC: GDScript = preload("res://scripts/render/capcut_export.gd")
const SC: GDScript = preload("res://scripts/core/session_clean.gd")
var fails: int = 0
var checks: int = 0

func check(name: String, ok: bool, info: String = "") -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL " + name + ("  " + info if info != "" else ""))

func _w(p: String, txt: String) -> void:
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
	f.store_string(txt)
	f.close()

func _initialize() -> void:
	var base: String = OS.get_user_data_dir().path_join("capcut_test_%d" % Time.get_ticks_usec())
	var rd: String = base.path_join("render")
	var scenes: Array = []
	for i: int in range(3):
		var fn: String = "scene_%02d_sc%03d_k.mp4" % [i + 1, i + 1]
		_w(rd.path_join("render_cache").path_join(fn), "fake video %d" % i)
		scenes.append({"index": i + 1, "scene_id": "sc%03d" % (i + 1), "start": float(i) * 4.0, "end": float(i + 1) * 4.0, "video": fn, "clip": "scenes/%02d.mp4" % (i + 1)})
	for st: String in ["voice", "music", "ambient", "sfx", "foley", "mix_stereo"]:
		_w(rd.path_join("stems").path_join(st + ".wav"), "RIFF")
	_w(rd.path_join("subtitles.srt"), "1\n00:00:00,000 --> 00:00:01,000\nHi\n")
	_w(rd.path_join("timeline.json"), JSON.stringify({"title": "Thử: Phim, số 1!", "video": {"width": 1080, "height": 1920, "fps": 30, "duration": 12.0, "subtitles_burned_in": false},
		"audio": {"stems": ["voice", "music", "ambient", "sfx", "foley"]}, "scenes": scenes, "lines": [{"start": 0.5, "end": 2.0, "text": "Hello there"}]}))
	var pk: Dictionary = CC.export_package(rd, base.path_join("exports"))
	check("goi keo-tha tao duoc", bool(pk["ok"]) and int(pk["video"]) == 3 and int(pk["audio"]) == 5 and bool(pk["srt"]), JSON.stringify(pk))
	var pdir: String = str(pk.get("dir", ""))
	check("goi co canh danh so, am thanh, SRT, huong dan", FileAccess.file_exists(pdir.path_join("1_VIDEO_KEO_THEO_THU_TU/01_sc001.mp4")) and FileAccess.file_exists(pdir.path_join("1_VIDEO_KEO_THEO_THU_TU/03_sc003.mp4"))
		and FileAccess.file_exists(pdir.path_join("2_AM_THANH/1_giong_doc.wav")) and FileAccess.file_exists(pdir.path_join("2_AM_THANH/0_DA_TRON_SAN.wav"))
		and FileAccess.file_exists(pdir.path_join("3_phu_de.srt")) and FileAccess.file_exists(pdir.path_join("HUONG_DAN_CAPCUT.txt")))
	check("ten thu muc an toan (khong dau phay / dau cham than)", not pdir.get_file().contains(",") and not pdir.get_file().contains("!"), pdir.get_file())
	# fake CapCut projects folder with a template project
	var pd: String = base.path_join("com.lveditor.draft")
	var c: Dictionary = {"id": "x", "canvas_config": {"width": 1920, "height": 1080}, "platform": {"app_version": "9.9"}, "duration": 1000000,
		"materials": {"videos": [{"id": "v1", "path": "a.mp4", "duration": 1000000, "material_name": "a.mp4"}], "audios": [{"id": "a1", "path": "b.wav", "duration": 1000000, "name": "b"}],
			"texts": [{"id": "t1", "content": "{\"text\":\"hi\",\"styles\":[{\"range\":[0,2]}]}"}], "speeds": [{"id": "s1", "speed": 1}]},
		"tracks": [{"type": "video", "segments": [{"id": "g1", "material_id": "v1", "extra_material_refs": ["s1"], "target_timerange": {"start": 0, "duration": 1000000}, "source_timerange": {"start": 0, "duration": 1000000}}]},
			{"type": "audio", "segments": [{"id": "g2", "material_id": "a1", "extra_material_refs": [], "target_timerange": {"start": 0, "duration": 1000000}}]},
			{"type": "text", "segments": [{"id": "g3", "material_id": "t1", "extra_material_refs": [], "target_timerange": {"start": 0, "duration": 1000000}}]}]}
	_w(pd.path_join("KHUON/draft_content.json"), JSON.stringify(c))
	_w(pd.path_join("KHUON/draft_meta_info.json"), JSON.stringify({"draft_materials": [{"type": 0, "value": [{"file_Path": "a.mp4"}]}], "draft_name": "KHUON"}))
	_w(pd.path_join("root_meta_info.json"), JSON.stringify({"all_draft_store": [{"draft_name": "1212", "draft_fold_path": "x", "tm_duration": 5}], "draft_ids": 3, "root_path": pd}))
	var L: Dictionary = CC.learn(pd.path_join("KHUON"))
	check("hoc khuon tu du an khong ma hoa", bool(L["ok"]))
	var e: Dictionary = CC.export(rd, L["template"], pd)
	check("tao draft: 3 canh, 5 am thanh, 1 chu", bool(e["ok"]) and int(e["counts"]["video"]) == 3 and int(e["counts"]["audio"]) == 5 and int(e["counts"]["text"]) == 1, JSON.stringify(e).left(300))
	var root: Variant = JSON.parse_string(FileAccess.get_file_as_string(pd.path_join("root_meta_info.json")))
	check("draft duoc them dau danh sach du an CapCut", root is Dictionary and (root["all_draft_store"] as Array).size() == 2 and str(root["all_draft_store"][0]["draft_fold_path"]) == str(e["dir"]))
	var bk: bool = false
	for f: String in DirAccess.get_files_at(pd):
		bk = bk or f.begins_with("root_meta_info.json.bs_backup_")
	check("sao luu root_meta_info.json truoc khi sua", bk)
	var raw: String = FileAccess.get_file_as_string(str(e["dir"]).path_join("draft_content.json"))
	var rx: RegEx = RegEx.new()
	rx.compile("[:,\\[]-?\\d+\\.0[,\\]}]")
	check("so nguyen ghi khong co .0 (CapCut doc kieu int)", rx.search(raw) == null and raw.contains("\"duration\":12000000"), raw.left(160))
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(str(e["dir"]).path_join("draft_meta_info.json")))
	check("khong mang danh sach media cua du an khuon", meta is Dictionary and (meta["draft_materials"][0]["value"] as Array).is_empty())
	_w(pd.path_join("ENC/draft_content.json"), "x9f3kQ==")
	var L2: Dictionary = CC.learn(pd.path_join("ENC"))
	check("nhan ra CapCut ma hoa du an", not bool(L2["ok"]) and bool(L2.get("encrypted", false)))
	check("draft giu media trong chinh thu muc draft (xoa phien cu khong hong draft)", str(e["media"]).begins_with(str(e["dir"])))
	# RC26.2 session cleanup
	var sroot: String = base.path_join("sroot")
	var sess: String = sroot.path_join("output/phim_a_video")
	_w(sess.path_join("final.mp4"), "FINAL")
	_w(sess.path_join("subtitles.srt"), "1")
	_w(sess.path_join("BAO_CAO_SAN_XUAT_RC26.zip"), "Z")
	_w(sess.path_join("render_cache/scene_01.mp4"), "x".repeat(5000))
	_w(sess.path_join("stems/voice.wav"), "x".repeat(5000))
	_w(sess.path_join("scenes/01.mp4"), "x".repeat(5000))
	_w(sess.path_join("collision_proxy_trace.jsonl"), "x".repeat(5000))
	var busy_s: String = sroot.path_join("output/dang_render_video")
	_w(busy_s.path_join("render_cache/a.mp4"), "x".repeat(100))
	var r: Dictionary = SC.clean(sroot, [busy_s])
	check("don phien: xoa cache/stems/canh, giai phong >= 20 KB", int(r["freed_bytes"]) >= 20000 and not DirAccess.dir_exists_absolute(sess.path_join("render_cache")) and not DirAccess.dir_exists_absolute(sess.path_join("stems")), JSON.stringify(r))
	check("don phien: giu final.mp4, phu de, bao cao", FileAccess.file_exists(sess.path_join("final.mp4")) and FileAccess.file_exists(sess.path_join("subtitles.srt")) and FileAccess.file_exists(sess.path_join("BAO_CAO_SAN_XUAT_RC26.zip")))
	check("don phien: khong dung phien dang render", FileAccess.file_exists(busy_s.path_join("render_cache/a.mp4")))
	check("cai dat tu don: mac dinh bat, luu duoc", SC.auto_clean_enabled(sroot) and (func() -> bool: SC.set_auto_clean(sroot, false); return not SC.auto_clean_enabled(sroot)).call())
	# RC27 FFmpeg installer: extracts only bin/ffmpeg + bin/ffprobe from a release zip
	var zp: String = base.path_join("ff.zip")
	var zk: ZIPPacker = ZIPPacker.new()
	zk.open(zp)
	for nm: String in ["ffmpeg-x/bin/ffmpeg.exe", "ffmpeg-x/bin/ffprobe.exe", "ffmpeg-x/doc/readme.txt"]:
		zk.start_file(nm)
		zk.write_file(nm.to_utf8_buffer())
		zk.close_file()
	zk.close()
	var fbin: String = base.path_join("ffbin")
	DirAccess.make_dir_recursive_absolute(fbin)
	var xr: String = (load("res://scripts/core/ffmpeg_setup.gd") as GDScript).call("extract", zp, fbin)
	check("cai FFmpeg: giai nen dung ffmpeg.exe + ffprobe.exe", xr == "" and FileAccess.file_exists(fbin.path_join("ffmpeg.exe")) and FileAccess.file_exists(fbin.path_join("ffprobe.exe")) and not FileAccess.file_exists(fbin.path_join("readme.txt")), xr)
	print("CAPCUT_RESULT %s checks=%d failures=%d" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(0 if fails == 0 else 1)
