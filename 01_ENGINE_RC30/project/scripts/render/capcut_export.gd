extends RefCounted
## V1.0: xuat draft CapCut 9.x theo "che do khuon" (docs/spec/CAPCUT_EXPORT_SPEC.md, tang 2).
## 1) learn(project_dir): doc du an khuon nguoi dung tao trong CapCut (1 video + 1 audio + 1 chu) -> khuon segment/material tung loai.
## 2) export(render_dir, tpl, projects_dir): tao thu muc draft MOI (khong sua du an co san): track video = canh, audio = stem, chu = phu de.
## Khong dong goi du lieu CapCut; khuon chi nam tren may nguoi dung (config/capcut_template/<app_version>/template.json).

const US: float = 1000000.0


## RC26.1: Godot writes every JSON number as a float ("4.0", "1797044153814000.0"); CapCut reads ids, times and
## sizes as integers, so whole numbers are written back without ".0" (keeps a draft openable).
static func _json(v: Variant) -> String:
	var t: String = JSON.stringify(v, "", false, true)
	var re: RegEx = RegEx.new()
	re.compile("([:\\[,])(-?\\d+)\\.0(?=[,\\]}])")
	return re.sub(t, "$1$2", true)


static func _safe(n: String) -> String:
	var o: String = ""
	for ch: String in n:
		o += ch if (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9") or ch == "_" or ch == "-" else "_"
	while o.contains("__"):
		o = o.replace("__", "_")
	return o


static func projects_dir() -> String:
	var la: String = OS.get_environment("LOCALAPPDATA")
	if la == "":
		return ""
	return la.replace("\\", "/").path_join("CapCut/User Data/Projects/com.lveditor.draft")


static func capcut_running() -> bool:
	if OS.get_name() != "Windows":
		return false
	var out: Array = []
	OS.execute("tasklist", ["/FI", "IMAGENAME eq CapCut.exe", "/NH"], out, true)
	return str(out[0] if not out.is_empty() else "").to_lower().contains("capcut.exe")


static func guid() -> String:
	var h: String = ""
	for i: int in range(16):
		h += "%02X" % (randi() % 256)
	return "%s-%s-%s-%s-%s" % [h.substr(0, 8), h.substr(8, 4), "4" + h.substr(13, 3), h.substr(16, 4), h.substr(20, 12)]


## tim material theo id trong moi nhom materials.* -> [ten_nhom, obj]
static func _find_mat(content: Dictionary, id: String) -> Array:
	var mats: Dictionary = content.get("materials", {})
	for cat: String in mats.keys():
		if mats[cat] is Array:
			for m: Variant in mats[cat]:
				if m is Dictionary and str((m as Dictionary).get("id", "")) == id:
					return [cat, m]
	return []


## Hoc khuon tu du an CapCut (thu muc co draft_content.json). -> {ok, template, error}
static func learn(project_dir: String) -> Dictionary:
	var p: String = project_dir.path_join("draft_content.json")
	if not FileAccess.file_exists(p):
		return {"ok": false, "error": "Không thấy draft_content.json trong " + project_dir}
	var c: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	if not (c is Dictionary):
		return {"ok": false, "encrypted": true, "error": "CapCut bản này MÃ HÓA dự án (draft_content.json không đọc được), nên không học khuôn được. Dùng \"Gói CapCut kéo-thả\" (tool vẫn tạo mỗi lần xuất)."}
	var content: Dictionary = c
	var kinds: Dictionary = {}
	for tr: Variant in content.get("tracks", []):
		var td: Dictionary = tr
		var typ: String = str(td.get("type", ""))
		if kinds.has(typ) or (td.get("segments", []) as Array).is_empty():
			continue
		var seg: Dictionary = (td["segments"] as Array)[0]
		var main: Array = _find_mat(content, str(seg.get("material_id", "")))
		if main.is_empty():
			continue
		var extras: Array = []
		for rid: Variant in seg.get("extra_material_refs", []):
			var em: Array = _find_mat(content, str(rid))
			if not em.is_empty():
				extras.append({"cat": em[0], "mat": em[1]})
		var tr_tpl: Dictionary = td.duplicate(true)
		tr_tpl["segments"] = []
		kinds[typ] = {"track": tr_tpl, "segment": seg, "mat_cat": main[0], "mat": main[1], "extras": extras}
	if not kinds.has("video") or not kinds.has("audio"):
		return {"ok": false, "error": "Dự án khuôn cần ít nhất 1 đoạn video và 1 đoạn audio (đã có: %s)" % ", ".join(kinds.keys())}
	var skel: Dictionary = content.duplicate(true)
	skel["tracks"] = []
	for cat2: String in (skel.get("materials", {}) as Dictionary).keys():
		if skel["materials"][cat2] is Array:
			skel["materials"][cat2] = []
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(project_dir.path_join("draft_meta_info.json"))) if FileAccess.file_exists(project_dir.path_join("draft_meta_info.json")) else {}
	var ver: String = str(content.get("platform", {}).get("app_version", content.get("last_modified_platform", {}).get("app_version", "unknown")))
	return {"ok": true, "template": {"format": "blockstory.capcut_template/1", "app_version": ver, "kinds": kinds, "skeleton": skel,
		"meta": meta if meta is Dictionary else {}, "learned_from": project_dir.get_file()}}


static func _set_range(seg: Dictionary, start: float, dur: float) -> void:
	seg["target_timerange"] = {"start": int(round(start * US)), "duration": int(round(dur * US))}
	if seg.has("source_timerange"):
		seg["source_timerange"] = {"start": 0, "duration": int(round(dur * US))}


## Nhan ban segment + material + material phu (id moi). -> segment
static func _add(content: Dictionary, k: Dictionary, path: String, start: float, dur: float, text: String = "") -> Dictionary:
	var mat: Dictionary = (k["mat"] as Dictionary).duplicate(true)
	var mid: String = guid()
	mat["id"] = mid
	if path != "":
		for key: String in ["path", "media_path"]:
			if mat.has(key):
				mat[key] = path
		if not mat.has("path"):
			mat["path"] = path
		for key2: String in ["material_name", "name"]:
			if mat.has(key2):
				mat[key2] = path.get_file()
		if mat.has("duration"):
			mat["duration"] = int(round(dur * US))
	if text != "":
		if mat.has("content") and str(mat["content"]).begins_with("{"):
			var cj: Variant = JSON.parse_string(str(mat["content"]))
			if cj is Dictionary:
				var old: String = str((cj as Dictionary).get("text", ""))
				cj["text"] = text
				for st: Variant in (cj as Dictionary).get("styles", []):
					if st is Dictionary and (st as Dictionary).has("range"):
						st["range"] = [0, text.length()]
				mat["content"] = JSON.stringify(cj)
				if old != "" and mat.has("base_content"):
					mat["base_content"] = ""
		elif mat.has("content"):
			mat["content"] = text
		if mat.has("text"):
			mat["text"] = text
	var mats: Dictionary = content["materials"]
	if not mats.has(k["mat_cat"]):
		mats[k["mat_cat"]] = []
	(mats[k["mat_cat"]] as Array).append(mat)
	var refs: Array = []
	for ex: Dictionary in k["extras"]:
		var em: Dictionary = (ex["mat"] as Dictionary).duplicate(true)
		em["id"] = guid()
		if not mats.has(ex["cat"]):
			mats[ex["cat"]] = []
		(mats[ex["cat"]] as Array).append(em)
		refs.append(em["id"])
	var seg: Dictionary = (k["segment"] as Dictionary).duplicate(true)
	seg["id"] = guid()
	seg["material_id"] = mid
	seg["extra_material_refs"] = refs
	_set_range(seg, start, dur)
	return seg


static func _track(k: Dictionary, segs: Array) -> Dictionary:
	var tr: Dictionary = (k["track"] as Dictionary).duplicate(true)
	tr["id"] = guid()
	tr["segments"] = segs
	return tr


## Xuat draft tu thu muc render (timeline.json, scenes/, stems/, subtitles). -> {ok, dir, counts, error}
static func export(render_dir: String, tpl: Dictionary, out_projects: String, name: String = "") -> Dictionary:
	var tlp: String = render_dir.path_join("timeline.json")
	var tl: Variant = JSON.parse_string(FileAccess.get_file_as_string(tlp)) if FileAccess.file_exists(tlp) else null
	if not (tl is Dictionary):
		return {"ok": false, "error": "Thiếu timeline.json trong " + render_dir}
	var kinds: Dictionary = tpl.get("kinds", {})
	if not kinds.has("video") or not kinds.has("audio"):
		return {"ok": false, "error": "Template requires video and audio"}
	var content: Dictionary = (tpl["skeleton"] as Dictionary).duplicate(true)
	content["id"] = guid()
	var total: float = float(tl["video"]["duration"])
	content["duration"] = int(round(total * US))
	content["fps"] = float(tl["video"]["fps"])
	if content.has("canvas_config"):
		content["canvas_config"]["width"] = int(tl["video"]["width"])
		content["canvas_config"]["height"] = int(tl["video"]["height"])
	var tracks: Array = []
	var counts: Dictionary = {"video": 0, "audio": 0, "text": 0}
	var absdir: String = ProjectSettings.globalize_path(render_dir)
	# RC26.2: media live INSIDE the draft folder, so cleaning old render sessions never breaks a CapCut draft
	var nm: String = name if name != "" else "BS_%s_%s" % [_safe(str(tl.get("title", "phim"))).left(30), Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "_")]
	var dest: String = out_projects.path_join(nm)
	if DirAccess.dir_exists_absolute(dest):
		return {"ok": false, "error": "Thư mục đã có: " + dest}
	var media: String = ProjectSettings.globalize_path(dest).path_join("materials")
	if DirAccess.make_dir_recursive_absolute(media) != OK:
		return {"ok": false, "error": "Cannot create CapCut media snapshot"}
	if kinds.has("video"):
		var vs: Array = []
		for sc: Dictionary in tl.get("scenes", []):
			# Use the silent render cache, not the mixed-audio scene clip.
			var fname: String = str(sc.get("video", ""))
			if fname == "" or fname.get_file() != fname or not fname.ends_with(".mp4"):
				return {"ok": false, "error": "Invalid scene filename"}
			var vf: String = absdir.path_join("render_cache").path_join(fname)
			if not FileAccess.file_exists(vf):
				vf = absdir.path_join(fname)
			if not FileAccess.file_exists(vf):
				return {"ok": false, "error": "Missing silent scene: " + vf}
			var copy_v: String = media.path_join(fname)
			if DirAccess.copy_absolute(vf, copy_v) != OK:
				return {"ok": false, "error": "Cannot copy video " + fname}
			vs.append(_add(content, kinds["video"], copy_v, float(sc["start"]), float(sc["end"]) - float(sc["start"])))
		if vs.is_empty():
			return {"ok": false, "error": "No silent scene clips"}
		tracks.append(_track(kinds["video"], vs))
		counts["video"] = vs.size()
	if kinds.has("audio"):
		for stem: String in tl["audio"].get("stems", []):
			var af: String = absdir.path_join("stems").path_join(stem + ".wav")
			if not FileAccess.file_exists(af):
				return {"ok": false, "error": "Missing stem: " + af}
			var copy_a: String = media.path_join(stem + ".wav")
			if DirAccess.copy_absolute(af, copy_a) != OK:
				return {"ok": false, "error": "Cannot copy stem " + stem}
			tracks.append(_track(kinds["audio"], [_add(content, kinds["audio"], copy_a, 0.0, total)]))
			counts["audio"] += 1
	if kinds.has("text") and not bool(tl["video"].get("subtitles_burned_in", false)):
		var ts: Array = []
		for ln: Dictionary in tl.get("lines", []):
			if str(ln.get("text", "")) != "":
				ts.append(_add(content, kinds["text"], "", float(ln["start"]), float(ln["end"]) - float(ln["start"]), str(ln["text"])))
		if not ts.is_empty():
			tracks.append(_track(kinds["text"], ts))
			counts["text"] = ts.size()
	content["tracks"] = tracks
	var mkdir_err: Error = DirAccess.make_dir_recursive_absolute(dest)
	if mkdir_err != OK:
		return {"ok": false, "error": "Cannot create draft folder: " + dest}
	var js: String = _json(content)
	for fn: String in ["draft_content.json", "template-2.tmp"]:
		var f: FileAccess = FileAccess.open(dest.path_join(fn), FileAccess.WRITE)
		if f == null:
			return {"ok": false, "error": "Cannot write " + fn}
		f.store_string(js)
		f.close()
	var meta: Dictionary = (tpl.get("meta", {}) as Dictionary).duplicate(true)
	# RC26.1: the template's own media list must not leak into the new draft (CapCut showed a black/empty project)
	if meta.get("draft_materials", null) is Array:
		for g: Variant in meta["draft_materials"]:
			if g is Dictionary and (g as Dictionary).get("value", null) is Array:
				g["value"] = []
	var now_us: int = int(Time.get_unix_time_from_system() * 1000000.0)
	meta["tm_draft_create"] = now_us
	meta["tm_draft_modified"] = now_us
	meta["draft_cover"] = "draft_cover.jpg"
	meta["draft_fold_path"] = ProjectSettings.globalize_path(dest)
	meta["draft_name"] = nm
	meta["draft_id"] = guid()
	meta["draft_root_path"] = ProjectSettings.globalize_path(out_projects)
	meta["tm_duration"] = int(round(total * US))
	var fm: FileAccess = FileAccess.open(dest.path_join("draft_meta_info.json"), FileAccess.WRITE)
	if fm == null:
		return {"ok": false, "error": "Cannot write draft metadata"}
	fm.store_string(_json(meta))
	fm.close()
	var reg: String = register_draft(out_projects, dest, nm, str(meta["draft_id"]), total)
	return {"ok": true, "dir": dest, "counts": counts, "app_version": str(tpl.get("app_version", "")), "registered": reg, "media": media}


## RC26.1: CapCut lists projects from root_meta_info.json; a draft folder that is not listed there does not show up.
## Adds the draft at the top of the list (a backup of the original file is kept next to it). -> "" or error text
static func register_draft(out_projects: String, dest: String, nm: String, draft_id: String, total: float) -> String:
	var rp: String = out_projects.path_join("root_meta_info.json")
	if not FileAccess.file_exists(rp):
		return "chưa có root_meta_info.json (CapCut sẽ tự quét khi mở)"
	var raw: String = FileAccess.get_file_as_string(rp)
	var root: Variant = JSON.parse_string(raw)
	if not (root is Dictionary):
		return "root_meta_info.json bị mã hóa, không ghi được danh sách"
	var bk: String = rp + ".bs_backup_" + Time.get_datetime_string_from_system().replace(":", "").replace("-", "")
	var fb: FileAccess = FileAccess.open(bk, FileAccess.WRITE)
	if fb == null:
		return "không sao lưu được root_meta_info.json"
	fb.store_string(raw)
	fb.close()
	var store: Array = (root as Dictionary).get("all_draft_store", [])
	var e: Dictionary = (store[0] as Dictionary).duplicate(true) if not store.is_empty() and store[0] is Dictionary else {}
	var dg: String = ProjectSettings.globalize_path(dest)
	var now_us: int = int(Time.get_unix_time_from_system() * 1000000.0)
	e["draft_cover"] = dg.path_join("draft_cover.jpg")
	e["draft_fold_path"] = dg
	e["draft_id"] = draft_id
	e["draft_json_file"] = dg.path_join("draft_content.json")
	e["draft_name"] = nm
	e["draft_root_path"] = ProjectSettings.globalize_path(out_projects)
	e["tm_draft_create"] = now_us
	e["tm_draft_modified"] = now_us
	e["tm_duration"] = int(round(total * US))
	for k: String in ["draft_is_cloud_temp_draft", "draft_is_invisible", "draft_is_ai_shorts", "draft_cloud_last_action_download"]:
		if e.has(k):
			e[k] = false
	if e.has("cloud_draft_sync"):
		e.erase("cloud_draft_sync")
	store.insert(0, e)
	root["all_draft_store"] = store
	if (root as Dictionary).has("draft_ids"):
		root["draft_ids"] = int(root["draft_ids"]) + 1
	var fw: FileAccess = FileAccess.open(rp, FileAccess.WRITE)
	if fw == null:
		return "không ghi được root_meta_info.json"
	fw.store_string(_json(root))
	fw.close()
	return ""


## RC26.1: drag-and-drop CapCut package - works with every CapCut version (also encrypted ones):
## numbered silent scene clips in order + audio stems + subtitles.srt + Vietnamese steps. -> {ok, dir, error}
static func export_package(render_dir: String, out_root: String, ffmpeg: String = "") -> Dictionary:
	var tlp: String = render_dir.path_join("timeline.json")
	var tl: Variant = JSON.parse_string(FileAccess.get_file_as_string(tlp)) if FileAccess.file_exists(tlp) else null
	if not (tl is Dictionary):
		return {"ok": false, "error": "Thiếu timeline.json trong " + render_dir}
	var absdir: String = ProjectSettings.globalize_path(render_dir)
	var nm: String = "CapCut_%s_%s" % [_safe(str(tl.get("title", "phim"))).left(30), Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "_")]
	var dest: String = ProjectSettings.globalize_path(out_root).path_join(nm)
	for sub: String in ["", "1_VIDEO_KEO_THEO_THU_TU", "2_AM_THANH"]:
		if DirAccess.make_dir_recursive_absolute(dest.path_join(sub)) != OK:
			return {"ok": false, "error": "Không tạo được thư mục " + dest.path_join(sub)}
	var nvid: int = 0
	var first_clip: String = ""
	for sc: Dictionary in tl.get("scenes", []):
		var fname: String = str(sc.get("video", ""))
		if fname == "" or fname.get_file() != fname:
			continue
		var vf: String = absdir.path_join("render_cache").path_join(fname)
		if not FileAccess.file_exists(vf):
			vf = absdir.path_join(str(sc.get("clip", "")))
		if not FileAccess.file_exists(vf):
			return {"ok": false, "error": "Thiếu cảnh: " + fname}
		var to: String = dest.path_join("1_VIDEO_KEO_THEO_THU_TU").path_join("%02d_%s.mp4" % [int(sc.get("index", nvid + 1)), str(sc.get("scene_id", "canh"))])
		if DirAccess.copy_absolute(vf, to) != OK:
			return {"ok": false, "error": "Không chép được " + fname}
		if first_clip == "":
			first_clip = to
		nvid += 1
	var names: Dictionary = {"voice": "1_giong_doc.wav", "music": "2_nhac_nen.wav", "ambient": "3_am_nen.wav", "sfx": "4_hieu_ung.wav", "foley": "5_tieng_dong.wav"}
	var naud: int = 0
	for stem: String in tl.get("audio", {}).get("stems", []):
		var af: String = absdir.path_join("stems").path_join(stem + ".wav")
		if FileAccess.file_exists(af) and DirAccess.copy_absolute(af, dest.path_join("2_AM_THANH").path_join(str(names.get(stem, stem + ".wav")))) == OK:
			naud += 1
	var mix: String = absdir.path_join("stems").path_join("mix_stereo.wav")
	if FileAccess.file_exists(mix):
		DirAccess.copy_absolute(mix, dest.path_join("2_AM_THANH").path_join("0_DA_TRON_SAN.wav"))
	var has_srt: bool = FileAccess.file_exists(absdir.path_join("subtitles.srt"))
	if has_srt:
		DirAccess.copy_absolute(absdir.path_join("subtitles.srt"), dest.path_join("3_phu_de.srt"))
	if ffmpeg != "" and first_clip != "":
		OS.execute(ffmpeg, ["-v", "error", "-y", "-ss", "0.5", "-i", first_clip, "-frames:v", "1", dest.path_join("anh_bia.jpg")], [], true)
	var burned: bool = bool(tl.get("video", {}).get("subtitles_burned_in", false))
	var g: String = "GÓI CAPCUT KÉO-THẢ — %s\n\n" % str(tl.get("title", ""))
	g += "Dùng được với mọi phiên bản CapCut. Mất khoảng 1 phút:\n"
	g += "1. Mở CapCut > Tạo dự án mới. Kéo cả thư mục này vào ô Phương tiện (Media).\n"
	g += "2. Chọn TẤT CẢ file trong 1_VIDEO_KEO_THEO_THU_TU (sắp xếp theo tên) rồi kéo một lần xuống dòng thời gian.\n"
	g += "   Các cảnh đã cắt đúng độ dài và nối tiếp nhau, không cần chỉnh.\n"
	g += "3. Kéo các file trong 2_AM_THANH xuống các rãnh âm thanh, đặt tất cả ở vị trí 0:00.\n"
	g += "   Muốn nhanh: chỉ kéo 0_DA_TRON_SAN.wav (đã trộn sẵn giọng + nhạc + hiệu ứng).\n"
	g += "   Muốn chỉnh riêng: kéo 1_giong_doc.wav, 2_nhac_nen.wav, 3_am_nen.wav, 4_hieu_ung.wav, 5_tieng_dong.wav (mỗi file một rãnh).\n"
	if has_srt:
		g += "4. Phụ đề: Văn bản/Chú thích (Captions) > Nhập (Import) > chọn 3_phu_de.srt. Sau đó đổi kiểu chữ tùy ý.\n"
	if burned:
		g += "\nLưu ý: lần xuất này đã IN phụ đề vào hình. Muốn sửa chữ trong CapCut, bỏ tick \"In phụ đề vào video\", xuất lại MP4, rồi xuất CapCut lại.\n"
	var fg: FileAccess = FileAccess.open(dest.path_join("HUONG_DAN_CAPCUT.txt"), FileAccess.WRITE)
	if fg != null:
		fg.store_string(g)
		fg.close()
	return {"ok": nvid > 0, "dir": dest, "video": nvid, "audio": naud, "srt": has_srt, "error": "" if nvid > 0 else "Không có cảnh nào"}
