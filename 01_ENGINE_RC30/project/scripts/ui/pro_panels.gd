extends Node
## RC25: Studio tabs "Tập phim" (series, episode-by-episode and batch production) and "Bộ nhân vật"
## (user character sets). Batch and custom sets are Pro features; Free can open/render one episode at a time
## and use the default characters. Uses the film UI's own production path, so every episode goes through the
## same checks (edition limits, voices, render) as a single film.

const Series: GDScript = preload("res://scripts/core/series.gd")
const CastSets: GDScript = preload("res://scripts/core/cast_sets.gd")
const Edition: GDScript = preload("res://scripts/core/edition.gd")

var fu: Node
var series_list: Array = []
var cur_series: Dictionary = {}
var ui_series: OptionButton
var ui_eps: ItemList
var ui_series_note: Label
var ep_picker: FileDialog
var batch_running: bool = false
var batch_cancel: bool = false
var ui_batch_btn: Button

var sets: Array = []
var cur_set: Dictionary = {}
var ui_sets: OptionButton
var ui_chars: ItemList
var ui_set_note: Label


func pro() -> bool:
	return str(fu.get("edition").get("edition", "free")) == "pro"


func build(film_ui: Node, tabs: TabContainer) -> void:
	fu = film_ui
	_build_series(fu.call("_studio_tab", tabs, "Tập phim"))
	_build_sets(fu.call("_studio_tab", tabs, "Bộ nhân vật"))


# ================================================================ series
func _build_series(p: VBoxContainer) -> void:
	fu.call("_workflow_heading", p, "", "PHIM THEO TẬP")
	ui_series_note = fu.call("_workflow_note", p, "Tạo bộ phim, thêm các tập (file Scene JSON), rồi xuất từng tập. BẢN PRO: xuất hàng loạt tất cả các tập.")
	ui_series = OptionButton.new()
	p.add_child(ui_series)
	ui_series.item_selected.connect(func(i: int) -> void: _select_series(i))
	var row: HBoxContainer = HBoxContainer.new()
	p.add_child(row)
	fu.call("_btn", row, "＋ Bộ phim mới…", func() -> void: _ask_text("Tên bộ phim", "VD: Ông nội bí ẩn", func(t: String) -> void:
		cur_series = Series.create(fu.call("root_dir"), t)
		_reload_series(str(cur_series.get("name", "")))))
	fu.call("_btn", row, "＋ Thêm tập (JSON)…", func() -> void:
		if cur_series.is_empty():
			_note("Tạo hoặc chọn bộ phim trước.")
			return
		ep_picker.popup_centered_ratio(0.7))
	ui_eps = ItemList.new()
	ui_eps.custom_minimum_size = Vector2(0, 220)
	p.add_child(ui_eps)
	var row2: HBoxContainer = HBoxContainer.new()
	p.add_child(row2)
	fu.call("_btn", row2, "Mở tập đã chọn", func() -> void: _open_selected())
	fu.call("_btn", row2, "Đánh dấu chưa xuất", func() -> void:
		var sel: PackedInt32Array = ui_eps.get_selected_items()
		if cur_series.is_empty() or sel.is_empty(): return
		cur_series["episodes"][sel[0]]["status"] = "chua_xuat"
		Series.save_series(cur_series)
		_fill_eps())
	ui_batch_btn = fu.call("_btn", p, "▶▶ XUẤT HÀNG LOẠT CÁC TẬP CHƯA XUẤT (PRO)", func() -> void: _batch())
	fu.call("_btn", p, "Mở thư mục bộ phim", func() -> void:
		if not cur_series.is_empty(): OS.shell_open(str(cur_series["dir"])))
	ep_picker = FileDialog.new()
	ep_picker.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	ep_picker.access = FileDialog.ACCESS_FILESYSTEM
	ep_picker.filters = PackedStringArray(["*.json ; Scene JSON"])
	ep_picker.title = "Chọn các tập (có thể chọn nhiều file)"
	ep_picker.files_selected.connect(func(paths: PackedStringArray) -> void:
		var errs: Array[String] = []
		var sorted: Array = Array(paths)
		sorted.sort()
		for pth: String in sorted:
			var e: String = Series.add_episode(cur_series, pth)
			if e != "": errs.append(e)
		_fill_eps()
		_note("Đã thêm %d tập." % (sorted.size() - errs.size()) + ("\n✖ " + "\n✖ ".join(errs) if not errs.is_empty() else "")))
	add_child(ep_picker)
	_reload_series("")


func _reload_series(select_name: String) -> void:
	series_list = Series.list_series(fu.call("root_dir"))
	ui_series.clear()
	ui_series.add_item("(chọn bộ phim)")
	var sel: int = 0
	for i: int in range(series_list.size()):
		ui_series.add_item("%s · %d tập" % [series_list[i]["name"], (series_list[i]["episodes"] as Array).size()])
		if str(series_list[i]["name"]) == select_name:
			sel = i + 1
	ui_series.select(sel)
	_select_series(sel)


func _select_series(i: int) -> void:
	cur_series = series_list[i - 1] if i > 0 and i - 1 < series_list.size() else {}
	_fill_eps()


func _fill_eps() -> void:
	ui_eps.clear()
	ui_batch_btn.disabled = not pro()
	ui_batch_btn.tooltip_text = "" if pro() else "Xuất hàng loạt là tính năng BẢN PRO. Bản Free: mở và xuất từng tập."
	if cur_series.is_empty():
		return
	for ep: Dictionary in cur_series["episodes"]:
		ui_eps.add_item("Tập %d · %s · %s" % [int(ep["n"]), str(ep["title"]), Series.status_vi(str(ep["status"]))])
	ui_batch_btn.disabled = not pro()
	ui_batch_btn.tooltip_text = "" if pro() else "Xuất hàng loạt là tính năng BẢN PRO. Bản Free: mở và xuất từng tập."


func _open_selected() -> void:
	var sel: PackedInt32Array = ui_eps.get_selected_items()
	if cur_series.is_empty() or sel.is_empty():
		_note("Chọn một tập trong danh sách.")
		return
	_load_episode(cur_series["episodes"][sel[0]])


func _load_episode(ep: Dictionary) -> bool:
	var path: String = Series.episode_path(cur_series, ep)
	var r: int = fu.call("load_file", path)
	if fu.has_method("_set_workflow_json"):
		fu.call("_set_workflow_json", path, r)
	# voices that sit next to the episode (tap_001_x.mp3/.wav + .srt) are used automatically
	var stem: String = path.get_basename()
	for ext: String in ["mp3", "wav"]:
		if FileAccess.file_exists(stem + "." + ext) and FileAccess.file_exists(stem + ".srt"):
			fu.set("external_audio", stem + "." + ext)
			fu.set("external_srt", stem + ".srt")
	_note("Đã mở tập %d: %s" % [int(ep["n"]), str(ep["title"])] + ("" if r == 0 else " (có lỗi, xem nhật ký)"))
	return r == 0


func _batch() -> void:
	if batch_running:
		batch_cancel = true
		_note("Sẽ dừng sau tập đang xuất…")
		return
	if not pro():
		_note("✖ Xuất hàng loạt là tính năng BẢN PRO.")
		return
	if cur_series.is_empty():
		return
	batch_running = true
	batch_cancel = false
	ui_batch_btn.text = "■ DỪNG XUẤT HÀNG LOẠT"
	var done: int = 0
	var failed: int = 0
	for ep: Dictionary in cur_series["episodes"]:
		if batch_cancel:
			break
		if str(ep["status"]) == "da_xuat":
			continue
		if not _load_episode(ep):
			ep["status"] = "loi"
			failed += 1
			Series.save_series(cur_series)
			_fill_eps()
			continue
		ep["status"] = "dang_xuat"
		_fill_eps()
		await fu.call("_run_production")
		# wait for the render process the production step started
		while int(fu.get("render_pid")) > 0:
			await get_tree().create_timer(1.0).timeout
		var out_dir: String = str(fu.get("render_out"))
		var ok: bool = out_dir != "" and FileAccess.file_exists(out_dir.path_join("final.mp4"))
		ep["status"] = "da_xuat" if ok else "loi"
		ep["output"] = out_dir.path_join("final.mp4") if ok else ""
		ep["rendered_at"] = Time.get_datetime_string_from_system()
		if ok: done += 1
		else: failed += 1
		Series.save_series(cur_series)
		_fill_eps()
	batch_running = false
	ui_batch_btn.text = "▶▶ XUẤT HÀNG LOẠT CÁC TẬP CHƯA XUẤT (PRO)"
	_note("Xuất hàng loạt xong: %d tập thành công, %d tập lỗi%s." % [done, failed, " (đã dừng theo yêu cầu)" if batch_cancel else ""])


# ================================================================ character sets
func _build_sets(p: VBoxContainer) -> void:
	fu.call("_workflow_heading", p, "", "BỘ NHÂN VẬT")
	ui_set_note = fu.call("_workflow_note", p, "Bộ mặc định dùng cho mọi bản. BẢN PRO: tự tạo bộ nhân vật, đặt tên, đổi tóc, trang phục, phụ kiện, màu sắc.")
	ui_sets = OptionButton.new()
	p.add_child(ui_sets)
	ui_sets.item_selected.connect(func(i: int) -> void: _select_set(i))
	var row: HBoxContainer = HBoxContainer.new()
	p.add_child(row)
	fu.call("_btn", row, "＋ Bộ mới…", func() -> void:
		if not _need_pro(): return
		_ask_text("Tên bộ nhân vật", "VD: Gia đình ông Joe", func(t: String) -> void:
			var r: Dictionary = CastSets.save_set(fu.get("registry"), fu.call("_user_packs"), t, [])
			_after_save(r, t)))
	fu.call("_btn", row, "Xóa bộ", func() -> void:
		if cur_set.is_empty() or not _need_pro(): return
		CastSets.delete_set(fu.get("registry"), fu.call("_user_packs"), str(cur_set["name"]))
		_reload_sets("")
		_set_note("Đã xóa bộ."))
	ui_chars = ItemList.new()
	ui_chars.custom_minimum_size = Vector2(0, 240)
	p.add_child(ui_chars)
	var row2: HBoxContainer = HBoxContainer.new()
	p.add_child(row2)
	fu.call("_btn", row2, "＋ Thêm nhân vật", func() -> void:
		if cur_set.is_empty(): _set_note("Tạo hoặc chọn một bộ của bạn trước (bộ mặc định không sửa được)."); return
		if not _need_pro(): return
		_edit_char(-1))
	fu.call("_btn", row2, "Sửa", func() -> void:
		var sel: PackedInt32Array = ui_chars.get_selected_items()
		if cur_set.is_empty() or sel.is_empty() or not _need_pro(): return
		_edit_char(sel[0]))
	fu.call("_btn", row2, "Xóa", func() -> void:
		var sel2: PackedInt32Array = ui_chars.get_selected_items()
		if cur_set.is_empty() or sel2.is_empty() or not _need_pro(): return
		var chars: Array = (cur_set["characters"] as Array).duplicate(true)
		chars.remove_at(sel2[0])
		_after_save(CastSets.save_set(fu.get("registry"), fu.call("_user_packs"), str(cur_set["name"]), chars), str(cur_set["name"])))
	fu.call("_btn", p, "Xem thử nhân vật 3D", func() -> void:
		var hooks: Dictionary = fu.get("hooks")
		if hooks.has("refresh_characters"): (hooks["refresh_characters"] as Callable).call()
		if hooks.has("character_view"): (hooks["character_view"] as Callable).call())
	_reload_sets("")


func _need_pro() -> bool:
	if pro():
		return true
	_set_note("✖ Tự tạo và sửa bộ nhân vật là tính năng BẢN PRO. Kích hoạt Pro trong mục Bản quyền.")
	return false


func _reload_sets(select_name: String) -> void:
	sets = CastSets.list_sets(fu.call("_user_packs"))
	ui_sets.clear()
	ui_sets.add_item("Bộ mặc định (%d nhân vật có sẵn)" % (fu.get("registry").list_ids("character") as Array).filter(func(x: String) -> bool: return not x.begins_with("chr_u_")).size())
	var sel: int = 0
	for i: int in range(sets.size()):
		ui_sets.add_item("%s · %d nhân vật" % [sets[i]["name"], (sets[i]["characters"] as Array).size()])
		if str(sets[i]["name"]) == select_name:
			sel = i + 1
	ui_sets.select(sel)
	_select_set(sel)


func _select_set(i: int) -> void:
	cur_set = sets[i - 1] if i > 0 and i - 1 < sets.size() else {}
	ui_chars.clear()
	if cur_set.is_empty():
		for cid: String in fu.get("registry").list_ids("character"):
			if not cid.begins_with("chr_u_"):
				ui_chars.add_item("%s · %s" % [cid, str(fu.get("registry").get_asset(cid).get("name", {}).get("vi", ""))])
		return
	for c: Dictionary in cur_set["characters"]:
		var lk: Dictionary = c["look"]
		ui_chars.add_item("%s · %s · tóc %s, %s%s" % [c["name"], c["id"], str(lk.get("hair_style", "")), str(lk.get("shirt_style", "")),
			(", " + ", ".join(lk.get("accessories", []))) if not (lk.get("accessories", []) as Array).is_empty() else ""])


func _after_save(r: Dictionary, set_name: String) -> void:
	if not bool(r["ok"]):
		_set_note("✖ " + str(r["error"]))
		return
	_reload_sets(set_name)
	var hooks: Dictionary = fu.get("hooks")
	if hooks.has("refresh_characters"): (hooks["refresh_characters"] as Callable).call()
	if fu.get("asset_refresh") is Callable: (fu.get("asset_refresh") as Callable).call()
	_set_note("✔ Đã lưu bộ \"%s\" (%d nhân vật). Dùng ID chr_u_… trong kịch bản; danh mục cho chatbot đã có các nhân vật này." % [set_name, (r.get("ids", []) as Array).size()])


## Character editor: name, base character, note, every wardrobe slot.
func _edit_char(index: int) -> void:
	var reg: RefCounted = fu.get("registry")
	var existing: Dictionary = (cur_set["characters"][index] as Dictionary) if index >= 0 else {}
	var base_ids: Array = (reg.list_ids("character") as Array).filter(func(x: String) -> bool: return not x.begins_with("chr_u_"))
	var dlg: ConfirmationDialog = ConfirmationDialog.new()
	dlg.title = "Nhân vật trong bộ " + str(cur_set["name"])
	dlg.ok_button_text = "Lưu nhân vật"
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(620, 560)
	dlg.add_child(scroll)
	var g: GridContainer = GridContainer.new()
	g.columns = 2
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(g)
	var add_row: Callable = func(label: String, ctl: Control) -> void:
		var l: Label = Label.new()
		l.text = label
		g.add_child(l)
		ctl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(ctl)
	var name_le: LineEdit = LineEdit.new()
	name_le.text = str(existing.get("name", ""))
	name_le.placeholder_text = "VD: Ông Joe"
	add_row.call("Tên nhân vật", name_le)
	var base_ob: OptionButton = OptionButton.new()
	for bid: String in base_ids:
		base_ob.add_item("%s · %s" % [bid, str(reg.get_asset(bid).get("name", {}).get("vi", ""))])
	base_ob.select(maxi(0, base_ids.find(str(existing.get("base", "chr_ari")))))
	add_row.call("Dáng gốc (chiều cao, tuổi)", base_ob)
	var note_le: LineEdit = LineEdit.new()
	note_le.text = str(existing.get("note", ""))
	note_le.placeholder_text = "Tính cách, vai trò (chatbot đọc mục này)"
	add_row.call("Mô tả", note_le)
	var slots: Dictionary = reg.get_asset(str(base_ids[maxi(0, base_ob.selected)])).get("appearance_slots", {})
	var look: Dictionary = existing.get("look", {})
	var ctls: Dictionary = {}
	var labels_vi: Dictionary = {"hair_style": "Kiểu tóc", "hair_color": "Màu tóc", "hair_color2": "Màu tóc phụ", "shirt_style": "Trang phục", "shirt": "Màu áo",
		"pants": "Màu quần", "shoes": "Màu giày", "skin": "Màu da", "skirt": "Váy", "accessories": "Phụ kiện (chọn nhiều)", "accent": "Màu nhấn (nơ, mũ…)",
		"body_type": "Dáng người", "eyes": "Kiểu mắt", "eye_color": "Màu mắt", "facial_hair": "Râu"}
	for k: String in CastSets.LOOK_KEYS:
		if not slots.has(k):
			continue
		var sd: Dictionary = slots[k]
		var cur: Variant = look.get(k, sd.get("default"))
		match str(sd.get("kind", "")):
			"color":
				var cp: ColorPickerButton = ColorPickerButton.new()
				var cs: String = str(cur) if str(cur).is_valid_html_color() else "#808080"
				cp.color = Color(cs)
				cp.custom_minimum_size = Vector2(120, 28)
				add_row.call(str(labels_vi.get(k, k)), cp)
				ctls[k] = cp
			"options_multi":
				var il: ItemList = ItemList.new()
				il.select_mode = ItemList.SELECT_MULTI
				il.custom_minimum_size = Vector2(0, 150)
				var opts: Array = sd.get("options", [])
				for o: String in opts:
					il.add_item(o)
				for v: Variant in (cur if cur is Array else []):
					var ix: int = opts.find(str(v))
					if ix >= 0: il.select(ix, false)
				add_row.call(str(labels_vi.get(k, k)), il)
				ctls[k] = il
			_:
				if sd.has("options"):
					var ob: OptionButton = OptionButton.new()
					var opts2: Array = sd["options"]
					for o2: String in opts2:
						ob.add_item(o2)
					ob.select(maxi(0, opts2.find(str(cur))))
					add_row.call(str(labels_vi.get(k, k)), ob)
					ctls[k] = ob
	add_child(dlg)
	dlg.confirmed.connect(func() -> void:
		var nl: Dictionary = {}
		for k2: String in ctls.keys():
			var c: Control = ctls[k2]
			if c is ColorPickerButton:
				nl[k2] = "#" + (c as ColorPickerButton).color.to_html(false)
			elif c is ItemList:
				var arr: Array = []
				for si: int in (c as ItemList).get_selected_items():
					arr.append((c as ItemList).get_item_text(si))
				nl[k2] = arr
			elif c is OptionButton:
				nl[k2] = (c as OptionButton).get_item_text((c as OptionButton).selected)
		var entry: Dictionary = {"name": name_le.text.strip_edges(), "base": str(base_ids[base_ob.selected]), "look": nl, "note": note_le.text.strip_edges()}
		var chars: Array = (cur_set["characters"] as Array).duplicate(true)
		if index >= 0: chars[index] = entry
		else: chars.append(entry)
		_after_save(CastSets.save_set(reg, fu.call("_user_packs"), str(cur_set["name"]), chars), str(cur_set["name"]))
		dlg.queue_free())
	dlg.canceled.connect(func() -> void: dlg.queue_free())
	dlg.popup_centered()


# ================================================================ helpers
func _ask_text(title: String, hint: String, cb: Callable) -> void:
	var dlg: ConfirmationDialog = ConfirmationDialog.new()
	dlg.title = title
	var le: LineEdit = LineEdit.new()
	le.placeholder_text = hint
	le.custom_minimum_size = Vector2(380, 0)
	dlg.add_child(le)
	add_child(dlg)
	dlg.confirmed.connect(func() -> void:
		if le.text.strip_edges() != "": cb.call(le.text.strip_edges())
		dlg.queue_free())
	dlg.canceled.connect(func() -> void: dlg.queue_free())
	dlg.popup_centered()
	le.grab_focus()


func _note(t: String) -> void:
	ui_series_note.text = t


func _set_note(t: String) -> void:
	ui_set_note.text = t
