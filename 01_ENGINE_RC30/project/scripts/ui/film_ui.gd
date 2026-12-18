extends Node
const Edition: GDScript = preload("res://scripts/core/edition.gd")
const SessionClean: GDScript = preload("res://scripts/core/session_clean.gd")   # RC26.2
const TextStyles: GDScript = preload("res://scripts/core/text_styles.gd")
const ProPanels: GDScript = preload("res://scripts/ui/pro_panels.gd")
## Che do "PHIM": mo Scene JSON -> kiem tra (tieng Viet) -> xem truoc theo thoi gian UOC LUONG.

const ScenePlayer: GDScript = preload("res://scripts/scene/scene_player.gd")
const SceneValidator: GDScript = preload("res://scripts/scene/scene_validator.gd")
const Converter: GDScript = preload("res://scripts/scene/converter_v03.gd")
const SAMPLE: String = "res://samples/scenes.example.json"
const SAMPLE2: String = "res://samples/scenes.town_tour.json"
const SAMPLE3: String = "res://samples/scenes.on_the_move.json"
const SAMPLE4: String = "res://samples/scenes.shopping_day.json"
const SAMPLE5: String = "res://samples/scenes.rainy_day.json"
const SAMPLE6: String = "res://samples/scenes.big_match.json"
const HudDraw: GDScript = preload("res://scripts/ui/hud_draw.gd")
const StudioTimeline: GDScript = preload("res://scripts/ui/studio_timeline.gd")
const AudioDirector: GDScript = preload("res://scripts/audio/audio_director.gd")
const SAMPLE7: String = "res://samples/scenes.busy_morning.json"
const SAMPLE8: String = "res://samples/scenes.weekend_trip.json"
const SAMPLE9: String = "res://samples/scenes.city_day.json"
const SAMPLE10: String = "res://samples/scenes.big_day_out.json"
const SAMPLE11: String = "res://samples/scenes.robot_beep.json"
## V0.12 loc man hinh: nhoe (deu / theo huong), gon song, nau cu, mat mau, phu mau, vien toi, loe sang, khep tron, hat, vien may.
const FX_SHADER: String = """shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float blur = 0.0;
uniform vec2 blur_dir = vec2(0.0);
uniform float wave = 0.0;
uniform float sepia = 0.0;
uniform float desat = 0.0;
uniform vec4 tint = vec4(1.0, 1.0, 1.0, 0.0);
uniform float vignette = 0.0;
uniform float flash = 0.0;
uniform float iris = -1.0;
uniform vec2 iris_c = vec2(0.5);
uniform float aspect = 1.7778;
uniform float grain = 0.0;
uniform float cloud = 0.0;
uniform float time = 0.0;
float rnd(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = SCREEN_UV;
	if (wave > 0.0) { uv.x += sin(uv.y * 38.0 + time * 7.0) * 0.012 * wave; uv.y += cos(uv.x * 22.0 + time * 5.0) * 0.006 * wave; }
	vec3 col;
	if (blur > 0.001 && length(blur_dir) > 0.1) {
		col = vec3(0.0);
		for (int i = -8; i <= 8; i++) { col += texture(screen_tex, uv + blur_dir * float(i) * 0.007 * blur).rgb; }
		col /= 17.0;
	} else if (blur > 0.001) {
		col = textureLod(screen_tex, uv, blur * 4.5).rgb;
	} else {
		col = texture(screen_tex, uv).rgb;
	}
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(lum), desat);
	vec3 sep = vec3(dot(col, vec3(0.393, 0.769, 0.189)), dot(col, vec3(0.349, 0.686, 0.168)), dot(col, vec3(0.272, 0.534, 0.131)));
	col = mix(col, sep, sepia);
	col = mix(col, 1.0 - (1.0 - col) * (1.0 - tint.rgb), tint.a);
	vec2 dv = (SCREEN_UV - 0.5) * vec2(aspect, 1.0);
	float dd = length(dv) / length(vec2(aspect, 1.0) * 0.5);
	col *= 1.0 - vignette * smoothstep(0.45, 1.05, dd);
	if (cloud > 0.0) {
		float an = atan(dv.y, dv.x);
		float e = smoothstep(0.62, 0.98, dd + 0.05 * sin(an * 11.0 + time) + 0.03 * sin(an * 23.0));
		col = mix(col, vec3(1.0), e * cloud);
	}
	col += (rnd(SCREEN_UV * 731.0 + time) - 0.5) * 0.09 * grain;
	col = mix(col, vec3(1.0), clamp(flash, 0.0, 1.0));
	if (iris >= 0.0) {
		float r = length((SCREEN_UV - iris_c) * vec2(aspect, 1.0)) / aspect;
		col *= 1.0 - smoothstep(iris * 0.9, iris * 0.9 + 0.012, r);
	}
	COLOR = vec4(col, 1.0);
}"""
## V0.12 khung hinh cua shot truoc (hoa tan / truot / gat / chuyen theo chuyen dong)
const PREV_SHADER: String = """shader_type canvas_item;
uniform int mode = 0;
uniform float k = 0.0;
uniform float dir = 1.0;
void fragment() {
	vec2 uv = UV;
	vec4 c = texture(TEXTURE, uv);
	if (mode == 0) { c.a = 1.0 - k; }
	else if (mode == 1) {
		vec2 u2 = uv - vec2(dir * k, 0.0);
		c = (u2.x < 0.0 || u2.x > 1.0) ? vec4(0.0) : texture(TEXTURE, u2);
		float edge = (dir > 0.0) ? 1.0 - u2.x : u2.x;
		if (u2.x >= 0.0 && u2.x <= 1.0) { c.rgb *= 1.0 - 0.35 * smoothstep(0.03, 0.0, edge); }
	} else {
		float x = (dir > 0.0) ? uv.x : 1.0 - uv.x;
		float e = k * 1.15 - 0.075;
		c.a = smoothstep(e - 0.06, e + 0.06, x);
	}
	COLOR = c;
}"""
const VoiceAdapter: GDScript = preload("res://scripts/audio/voice_adapter.gd")
const VoiceImport: GDScript = preload("res://scripts/audio/voice_import.gd")
const CapCut: GDScript = preload("res://scripts/render/capcut_export.gd")
const KitExport: GDScript = preload("res://scripts/core/kit_export.gd")
const WavIO: GDScript = preload("res://scripts/audio/wav_io.gd")
const VoiceTempo: GDScript = preload("res://scripts/audio/voice_tempo.gd")
const Timeline: GDScript = preload("res://scripts/scene/timeline.gd")

var registry: RefCounted
var baker: Node
var exprs: Dictionary
var camera: Camera3D
var hooks: Dictionary
var player: Node3D
var t: float = 0.0
var playing: bool = false
var free_cam: bool = false
# RC01C: interactive preview is separate from offline render.
var studio_preview: bool = false
var studio_active: bool = false
var studio_controls: CanvasLayer
var preview_clean: bool = true
var preview_subtitles: bool = false
var preview_overlays: bool = false   # RC24: off by default, tick to see name tags / panels
var preview_view: SubViewport
var camera_home: Node
var dock_left: PanelContainer
var dock_right: PanelContainer
var dock_bottom: PanelContainer
var studio_toolbar: HBoxContainer
var studio_timeline: Control
var studio_inspector: RichTextLabel
var inspector_key: String = ""
var project_label: Label
var script_dialog: FileDialog
const IMPORT_PREFS: String = "user://studio_import_paths.cfg"
var last_import_dir: String = ""
var script_text: TextEdit
var bottom_tabs: TabContainer
var studio_zoom: float = 1.0
var scenes: Dictionary = {}
var issues: Array = []
var loaded_name: String = ""

var panel: PanelContainer
var overlay_root: Control
var ui_time: Label
var ui_slider: HSlider
var ui_shots: ItemList
var ui_report: TextEdit
var ui_play: Button
var ui_file: FileDialog
var ui_conv: FileDialog
var ov_location: PanelContainer
var ov_location_t: Label
var ov_name: PanelContainer
var ov_name_t: Label
var ov_mission: PanelContainer
var ov_mission_t: Label
var ov_sub: Label
var ov_fade: ColorRect
var ov_badge: Label
var ov_fx: ColorRect
var ov_prev: TextureRect
var ov_hud: Control
var _prev_cache: Dictionary = {}      # shot_id -> ImageTexture (khung cuoi shot truoc)
var _capturing: bool = false
var _slider_lock: bool = false
# V0.9 giong noi
var adapter: Node
var voice: Dictionary = {}            # {"durations": {}, "audio": {}, "source": ""}
var voice_map: Dictionary = {}        # voc_* -> id giong TTS Studio (ghi de mac dinh trong registry)
var audio_out: AudioStreamPlayer
var director: Node                      # V0.13 Audio Director
var playing_line: String = ""
var ui_voice: Label
var ui_vdir: FileDialog
var ui_adir: FileDialog
var ui_vsrt: FileDialog
var ui_ctpl: FileDialog
var ui_vmap: AcceptDialog
var render_mode: bool = false            # V0.14: dang xuat video (an nhan XEM TRUOC, phu de can giua)
var show_subs: bool = true               # V0.14: in phu de vao hinh
var show_overlays: bool = true            # RC24: render option "In thẻ tên / bảng chữ"
var watermark: bool = false               # RC24: Free renders carry the logo
var vertical: bool = false                # RC24: 9:16 Short
var edition: Dictionary = {"edition": "free"}
var ui_aspect: OptionButton
var ui_clip_on: CheckBox            # RC26: export only scenes a..b (cut a Short out of a long episode)
var ui_clip_from: SpinBox
var ui_clip_to: SpinBox
var ui_clip_lbl: Label
var ui_overlay_render: CheckBox
var ui_edition_lbl: Label
var ui_api_source: CheckBox
var ui_import_source: CheckBox
var ov_wm: Label
var vert_masks: Array = []
var render_counted: bool = false
var ui_text_style: OptionButton
var pro_panels: Node
var render_pid: int = -1                 # V0.14: tien trinh render dang chay
var render_out: String = ""
var _render_poll: float = 0.0
var ui_render: Label
var ui_quality: OptionButton
var ui_subs: CheckBox
var ui_speed: HSlider
var ui_speed_lbl: Label
var ui_acting: CheckBox
var _speed_sync: bool = false
# RC28: toc do giong (co gian giu cao do) + toc do muc tieu tu/phut + nhip canh theo giong
signal tempo_done
var voice_base: Dictionary = {}     # {files, source, speed}: file giong goc truoc khi doi toc do
var ui_wpm: SpinBox
var ui_wpm_lbl: Label
var ui_scene_follow: CheckBox
var _wpm_timer: Timer
var _tempo_thread: Thread
var _tempo_job: int = 0
var _tempo_busy: bool = false
var _tempo_pending: float = -1.0
var _tempo_ok: bool = true
var _speed_timer: Timer            # RC26.1: slider re-times the film once, after the drag settles (was: rebuild per step -> freeze)
var ui_render_btn: Button
var workflow_voice_mode: int = 0
var external_audio: String = ""
var external_srt: String = ""
var external_folder: String = ""
var external_audio_label: Label
var external_srt_label: Label
var external_folder_label: Label
var external_audio_picker: FileDialog
var external_srt_picker: FileDialog
var asset_zip_picker: FileDialog
var clip_picker: FileDialog       # RC19: humanoid animation clips -> retargeted actions
var asset_status: Label
var asset_refresh: Callable
var asset_busy: bool = false
const AddonZip: GDScript = preload("res://scripts/assets/addon_zip.gd")
var workflow_script_label: Label
var workflow_json_label: Label
var workflow_api_box: VBoxContainer
var workflow_import_box: VBoxContainer
var workflow_progress: ProgressBar
var workflow_busy: bool = false
var workflow_cancelled: bool = false
var workflow_json_ok: bool = false
var empty_session: bool = true     # RC26.2: studio opens with no draft; the preview stays empty until a Scene JSON is added
var empty_cover: PanelContainer
# RC30: dung canh 3D khi can (Phat / Dung xem truoc / render) – nap JSON va chinh thong so khong dung lai canh
var preview_built: bool = false
var build_cover: PanelContainer
var build_cover_lbl: Label
var _building_preview: bool = false
var ui_ready_lbl: Label            # RC26.2: checklist "what is still missing before Chạy"
var ui_autoclean: CheckBox
var ui_ffmpeg_btn: Button          # RC27: customer build installs FFmpeg on request
var ffmpeg_setup: Node
var _ready_poll: float = 0.0
var workflow_locked_buttons: Array[BaseButton] = []
var workflow_page: VBoxContainer


func setup(reg: RefCounted, face_baker: Node, expressions: Dictionary, cam: Camera3D, stage_hooks: Dictionary, layer: CanvasLayer) -> void:
	registry = reg
	baker = face_baker
	exprs = expressions
	camera = cam
	hooks = stage_hooks
	player = ScenePlayer.new()
	player.name = "ScenePlayer"
	add_child(player)
	adapter = VoiceAdapter.new()
	adapter.name = "VoiceAdapter"
	add_child(adapter)
	adapter.configure(root_dir())
	adapter.progress.connect(func(done: int, total: int, msg: String) -> void:
		if ui_voice != null:
			ui_voice.text = "Giọng: %d/%d · %s" % [done, total, msg]
		if is_instance_valid(workflow_progress) and workflow_busy:
			workflow_progress.max_value = maxf(1.0, float(total))
			workflow_progress.value = float(done))
	audio_out = AudioStreamPlayer.new()
	add_child(audio_out)
	AudioDirector.ensure_buses()
	audio_out.bus = "BS_Voice"
	director = AudioDirector.new()
	director.name = "AudioDirector"
	add_child(director)
	voice_map = _load_voice_map()
	studio_preview = hooks.has("orbit")
	if studio_preview:
		studio_controls = layer
		layer.layer = 3
		# The preview camera uses the same World3D; no duplicate scene or assets.
		camera_home = camera.get_parent()
		preview_view = SubViewport.new()
		preview_view.name = "StudioPreview"
		preview_view.size = Vector2i(1280, 720)
		preview_view.world_3d = get_viewport().find_world_3d()
		preview_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(preview_view)
		var film_layer: CanvasLayer = CanvasLayer.new()
		film_layer.layer = 1
		preview_view.add_child(film_layer)
		_build_overlay(film_layer)
		player.clean_preview = true
	else:
		_build_overlay(layer)
	_build_panel(layer)
	_apply_edition()


static func read_json(path: String) -> Variant:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var j: JSON = JSON.new()
	if j.parse(f.get_as_text()) != OK:
		return {"__parse_error": "Dòng %d: %s" % [j.get_error_line(), j.get_error_message()]}
	return j.data


func set_active(on: bool) -> void:
	studio_active = on
	if studio_preview and is_instance_valid(preview_view):
		var destination: Node = preview_view if on else camera_home
		if camera.get_parent() != destination:
			# Same World3D, preserve camera transform across viewport changes.
			var old_transform: Transform3D = camera.global_transform
			camera.reparent(destination, true)
			camera.global_transform = old_transform
			camera.make_current()
		preview_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	panel.visible = on
	overlay_root.visible = on
	player.visible = on
	playing = false
	if on and scenes.is_empty():
		load_file(SAMPLE)
	if not on and director != null:
		director.stop_all()
	if not on and player.life != null:
		player.life.restore()
	if not on and hooks.has("ground"):
		(hooks["ground"] as Node3D).visible = true


## Tra ve so loi (E). Neu 0 loi thi nap vao trinh xem.
func load_scenes(data: Variant, name_for_ui: String) -> int:
	loaded_name = name_for_ui
	if data is Dictionary and (data as Dictionary).has("__parse_error"):
		issues = [{"sev": "E", "code": "S000", "where": name_for_ui, "msg": "JSON sai cú pháp. " + str(data["__parse_error"])}]
	else:
		issues = SceneValidator.new().validate(registry, data)
	var ne: int = 0
	for i: Dictionary in issues:
		if str(i["sev"]) == "E":
			ne += 1
	if ui_report != null:
		var head: String = "FILE: %s\n" % name_for_ui
		if ne == 0:
			head += "KẾT QUẢ: HỢP LỆ (0 lỗi). Cảnh báo W012 = tài nguyên chưa có file thật (giọng: dùng nút Tạo giọng hoặc Giọng từ thư mục).\n\n"
		else:
			head += "KẾT QUẢ: %d LỖI — chưa xem trước được. Dán phần dưới cho chatbot để sửa:\n\n" % ne
		ui_report.text = head + SceneValidator.report_text(issues)
	if ne > 0:
		if is_instance_valid(bottom_tabs):
			dock_bottom.show()
			bottom_tabs.current_tab = 1
		return ne
	scenes = data
	vertical = str(scenes.get("project", {}).get("aspect", "16:9")) == "9:16"
	if ui_aspect != null:
		ui_aspect.select(1 if vertical else 0)
	if ui_clip_from != null:
		var nsc: int = maxi(1, (scenes.get("scenes", []) as Array).size())
		ui_clip_from.max_value = nsc
		ui_clip_to.max_value = nsc
		ui_clip_from.value = 1
		ui_clip_to.value = nsc
		ui_clip_on.button_pressed = false
	var tsid: String = str(scenes.get("project", {}).get("text_style", "mac_dinh"))
	if not TextStyles.PRESETS.has(tsid):
		tsid = "mac_dinh"
	TextStyles.apply(self, tsid)
	if ui_text_style != null:
		ui_text_style.select(maxi(0, TextStyles.ids().find(tsid)))
	if ui_speed != null and scenes is Dictionary:
		_speed_sync = true
		ui_speed.value = float(scenes.get("project", {}).get("voice_speed", 1.0))
		ui_speed_lbl.text = "Tốc độ giọng đọc: %.2f×" % ui_speed.value
		if ui_wpm != null:
			ui_wpm.value = int(scenes.get("project", {}).get("target_wpm", 0))
			ui_scene_follow.set_pressed_no_signal(true)
		_speed_sync = false
	voice_base = {}
	_tempo_job += 1
	_tempo_pending = -1.0
	if ui_acting != null and scenes is Dictionary:
		ui_acting.set_pressed_no_signal(bool(scenes.get("director", {}).get("auto_acting", true)))
	if render_pid <= 0:
		render_out = ""
	voice = {}
	if ov_badge != null:
		ov_badge.text = "XEM TRƯỚC · THỜI LƯỢNG ƯỚC LƯỢNG · CHƯA CÓ TIẾNG"
	_prev_cache.clear()
	_stop_audio()
	if ui_voice != null:
		ui_voice.text = "Giọng: chưa có (đang dùng thời lượng ước lượng)"
	player.setup(registry, baker, exprs, scenes, camera, hooks)
	_clip_refresh()
	if _lazy():
		preview_built = false
		playing = false
		player.drop_world()
		t = 0.0
		_fill_shots()
		_show_unbuilt()
		return 0
	_scene_reports()
	_build_audio()
	t = 0.0
	_fill_shots()
	_refresh(true)
	return 0


## RC30: xem truoc lazy chi trong giao dien studio (render dung canh rieng)
func _lazy() -> bool:
	return studio_preview and not render_mode


func _scene_reports() -> void:
	# V0.9: quet ca phim tim cho xuyen vat the (nguoi chong nguoi, dung trong ban ghe, xe dam xe)
	var coll: Array[String] = player.collision_report(0.2)
	if ui_report != null:
		if coll.is_empty():
			ui_report.text += "\nKIỂM TRA VA CHẠM: không có nhân vật/xe nào xuyên nhau hay xuyên đồ vật.\n"
		else:
			ui_report.text += "\nKIỂM TRA VA CHẠM: %d chỗ xuyên vật thể (vẫn xem được, nên sửa spot/đường đi):\n" % coll.size()
			for c: String in coll:
				ui_report.text += "[V] " + c + "\n"
		# V0.12: khung hinh (dau bi cat, camera trong vat, nguoi noi ngoai khung)
		var cr: Array[String] = player.camera_report(0.3)
		if cr.is_empty():
			ui_report.text += "KIỂM TRA KHUNG HÌNH: không cắt đầu, camera không xuyên vật, người nói luôn trong khung.\n"
		else:
			ui_report.text += "KIỂM TRA KHUNG HÌNH: %d điểm cần xem lại:\n" % cr.size()
			for c2: String in cr:
				ui_report.text += "[K] " + c2 + "\n"


## RC30: sau khi doi thoi luong/thong so: chi tinh lai timeline + danh sach shot; canh 3D dung lai khi can
func _after_change() -> void:
	_clip_refresh()
	if _lazy():
		if preview_built:
			preview_built = false
			playing = false
			if ui_play != null:
				ui_play.text = "▶ Phát"
			_stop_audio()
			player.drop_world()
		t = clampf(t, 0.0, player.total())
		_fill_shots()
		_show_unbuilt()
		return
	_build_audio()
	t = clampf(t, 0.0, player.total())
	_fill_shots()
	_refresh(true)


func _show_unbuilt() -> void:
	if not is_instance_valid(build_cover):
		return
	var show: bool = _lazy() and not preview_built and not scenes.is_empty() and not empty_session
	build_cover.visible = show
	if show and build_cover_lbl != null:
		var nsh: int = (player.tl.get("shots", []) as Array).size()
		build_cover_lbl.text = "Cảnh 3D chưa dựng – để chỉnh thông số không bị lag.\n\nPhim dài %s · %d cảnh · %d shot (%s)\n\nCảnh sẽ tự dựng khi bấm CHẠY SẢN XUẤT.\nMuốn xem trước: bấm nút dưới hoặc ▶ Phát." % [
			_fmt(player.total()), (scenes.get("scenes", []) as Array).size(), nsh, "theo giọng thật" if not voice.is_empty() else "thời lượng ước lượng"]
	if show and ui_time != null:
		ui_time.text = "%s · chưa dựng xem trước" % _fmt(player.total())


## RC30: dung canh xem truoc theo yeu cau
func _build_preview() -> void:
	if scenes.is_empty() or preview_built or _building_preview:
		return
	_building_preview = true
	if build_cover_lbl != null:
		build_cover_lbl.text = "Đang dựng cảnh xem trước…"
	await get_tree().process_frame
	await get_tree().process_frame
	preview_built = true
	_scene_reports()
	_build_audio()
	if is_instance_valid(build_cover):
		build_cover.visible = false
	_building_preview = false
	_refresh(true)


func load_file(path: String) -> int:
	if workflow_busy or asset_busy or render_pid > 0 or (adapter != null and adapter.busy):
		ui_report.text = "Hãy đợi Voice/render kết thúc trước khi đổi phim."
		return 1
	return load_scenes(read_json(path), path.get_file())


func _fill_shots() -> void:
	if ui_shots == null:
		return
	ui_shots.clear()
	if studio_preview and empty_session:
		ui_shots.add_item("— chưa có dự án —")
		ui_slider.max_value = 0.1
		if is_instance_valid(studio_timeline):
			studio_timeline.visible = false
		if is_instance_valid(project_label):
			project_label.text = "Chưa có dự án"
		if is_instance_valid(empty_cover):
			empty_cover.visible = true
		return
	if is_instance_valid(studio_timeline):
		studio_timeline.visible = true
	if is_instance_valid(empty_cover):
		empty_cover.visible = false
	for s: Dictionary in player.tl.get("shots", []):
		var sh: Dictionary = player.shot_index.get(s["shot_id"], {})
		var cam: Dictionary = sh.get("camera", {})
		var what: String = str(cam.get("camera_point", cam.get("target", "")))
		ui_shots.add_item("%s  %5.1fs  %s · %s" % [s["shot_id"], float(s["end"]) - float(s["start"]), str(cam.get("preset", "")).trim_prefix("cam_"), what])
	ui_slider.max_value = maxf(0.1, player.total())
	if is_instance_valid(studio_timeline):
		studio_timeline.set_data(player.tl, director.clips, voice.get("durations", {}))
		inspector_key = ""
		project_label.text = str(scenes.get("project", {}).get("title", loaded_name))


## RC27: FFmpeg is needed to write MP4. If it is missing (customer build), offer the one-click download.
func _check_ffmpeg() -> void:
	var ff: String = str((load("res://scripts/render/render_job.gd") as GDScript).call("find_ffmpeg", ""))
	if ff != "" or not is_instance_valid(ui_ffmpeg_btn):
		return
	ui_ffmpeg_btn.visible = true
	ui_edition_lbl.text = _edition_text() + "\n⚠ Chưa có FFmpeg (cần để xuất MP4). Bấm \"Cài FFmpeg tự động\" (tải khoảng 200 MB, một lần)."
	if OS.has_feature("template"):
		var dlg: ConfirmationDialog = ConfirmationDialog.new()
		dlg.title = "Cần FFmpeg để xuất video"
		dlg.dialog_text = "Máy chưa có FFmpeg (bộ mã hóa video miễn phí).\nTải và cài tự động từ GitHub (khoảng 200 MB, chỉ một lần)?"
		dlg.ok_button_text = "Tải và cài"
		dlg.cancel_button_text = "Để sau"
		add_child(dlg)
		dlg.confirmed.connect(func() -> void: _install_ffmpeg())
		dlg.popup_centered()


func _install_ffmpeg() -> void:
	if is_instance_valid(ffmpeg_setup) and bool(ffmpeg_setup.get("busy")):
		return
	ffmpeg_setup = (load("res://scripts/core/ffmpeg_setup.gd") as GDScript).new()
	add_child(ffmpeg_setup)
	ui_ffmpeg_btn.disabled = true
	ffmpeg_setup.connect("progress", func(done: int, total: int, msg: String) -> void:
		ui_edition_lbl.text = _edition_text() + "\n%s: %.0f / %s MB" % [msg, float(done) / 1048576.0, ("%.0f" % (float(total) / 1048576.0)) if total > 0 else "?"])
	ffmpeg_setup.connect("finished", func(ok: bool, msg: String) -> void:
		ui_edition_lbl.text = _edition_text() + "\n" + msg
		ui_ffmpeg_btn.disabled = false
		ui_ffmpeg_btn.visible = not ok)
	ffmpeg_setup.call("start", root_dir())


## RC27: Desktop shortcut to the customer .exe with the BlockStory icon (no console window anywhere).
func _make_desktop_shortcut() -> String:
	var exe: String = OS.get_executable_path().replace("/", "\\")
	var ico: String = OS.get_executable_path().get_base_dir().path_join("blockstory.ico").replace("/", "\\")
	var ps: String = "$s=(New-Object -ComObject WScript.Shell).CreateShortcut([Environment]::GetFolderPath('Desktop')+'\\BlockStory 3D Studio.lnk');" + \
		"$s.TargetPath='%s';$s.WorkingDirectory='%s';" % [exe, OS.get_executable_path().get_base_dir().replace("/", "\\")] + ("$s.IconLocation='%s';" % ico if FileAccess.file_exists(ico.replace("\\", "/")) else "") + "$s.Save()"
	var code: int = OS.execute("powershell.exe", ["-NoProfile", "-ExecutionPolicy", "Bypass", "-WindowStyle", "Hidden", "-Command", ps], [], false, false)
	return "✔ Đã tạo biểu tượng BlockStory 3D Studio ngoài Desktop." if code == 0 else "✖ Không tạo được biểu tượng (mã %d)." % code


## RC26.2: closing the studio frees the heavy data of finished render sessions (setting, on by default).
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and studio_preview and SessionClean.auto_clean_enabled(root_dir()):
		var busy: Array = []
		if render_pid > 0 and OS.is_process_running(render_pid) and render_out != "":
			busy.append(render_out)
		var r: Dictionary = SessionClean.clean(root_dir(), busy)
		print("SESSION_CLEAN freed_mb=%.1f sessions=%d" % [float(r["freed_bytes"]) / 1048576.0, int(r["sessions"])])


func _process(delta: float) -> void:
	if render_pid > 0:
		_render_poll += delta
		if _render_poll > 0.5:
			_render_poll = 0.0
			_poll_render()
	_ready_poll += delta
	if _ready_poll > 0.5:
		_ready_poll = 0.0
		_ready_check()
	if (not studio_active if studio_preview else not panel.visible) or scenes.is_empty():
		return
	if studio_preview and empty_session:
		return
	if playing:
		t += delta
		if t >= player.total():
			t = player.total()
			playing = false
			ui_play.text = "▶ Phát"
		# sap toi vet cat co hoa tan/truot/gat: chup khung hinh dang hien (cuoi shot truoc) lam lop chuyen canh
		var nx: Dictionary = player.trn_info(player.shot_at(t) + 1)
		if not studio_preview and not nx.is_empty() and str(nx["kind"]) in player.TRN_PREV_FRAME and float(nx["start"]) - t < delta * 1.6 and float(nx["start"]) - t > 0.0:
			var key: String = str(player.tl["shots"][int(nx["i"])]["shot_id"])
			if not _prev_cache.has(key):
				_prev_cache[key] = ImageTexture.create_from_image(get_viewport().get_texture().get_image())
	_sync_audio()
	if director != null:
		director.sync(t, playing)
	_refresh(false)


func _refresh(force: bool) -> void:
	if _lazy() and not preview_built:
		_show_unbuilt()
		return
	_present_state(player.evaluate(t, playing and not force), force)


func _present_state(st: Dictionary, force: bool) -> void:
	if studio_preview and empty_session:
		ui_time.text = "Chưa có dự án · thêm Scene JSON để xem trước"
		return
	if free_cam and hooks.has("orbit"):
		(hooks["orbit"] as Callable).call()
	if st.is_empty():
		return
	_slider_lock = true
	ui_slider.value = t
	_slider_lock = false
	ui_time.text = "%s / %s   ·   %s   ·   %s" % [_fmt(t), _fmt(player.total()), st["shot_id"], "THỜI LƯỢNG ƯỚC LƯỢNG" if bool(player.tl.get("estimated", true)) else "THEO GIỌNG THẬT"]
	if force or ui_shots.get_selected_items().is_empty() or ui_shots.get_selected_items()[0] != int(st["shot_index"]):
		ui_shots.select(int(st["shot_index"]))
	_draw_overlays(st)
	_draw_fx(st)
	if studio_preview and is_instance_valid(studio_timeline):
		studio_timeline.set_time(t)
		_update_inspector(st, force)
	var pv: Dictionary = st.get("prev", {})
	if not studio_preview and not render_mode and not pv.is_empty() and not _prev_cache.has(str(pv["key"])) and not _capturing:
		_capture_prev.call_deferred(pv)


## Chup khung hinh cuoi cua shot truoc (khi tua/xem tung khung) roi ve lai khung hien tai.
func _capture_prev(pv: Dictionary) -> void:
	if _capturing or _prev_cache.has(str(pv["key"])):
		return
	_capturing = true
	var vis: bool = overlay_root.visible
	overlay_root.visible = false
	player.evaluate(float(pv["t"]))
	if render_mode:
		await player.sync_render_faces()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	_prev_cache[str(pv["key"])] = ImageTexture.create_from_image(get_viewport().get_texture().get_image())
	overlay_root.visible = vis
	_capturing = false
	if not render_mode:
		_refresh(true)


## Cho trinh tao anh/xuat phim: dam bao khung truoc da co roi moi ve (await).
func prepare_frame(at: float) -> void:
	var st: Dictionary = player.evaluate(at, true)
	var pv: Dictionary = st.get("prev", {})
	if not pv.is_empty() and not _prev_cache.has(str(pv["key"])):
		await _capture_prev(pv)
		# Transition capture changed the world to the previous shot. Restore current frame.
		st = player.evaluate(at, true)
	t = at
	_present_state(st, true)
	if render_mode:
		await player.sync_render_faces()


func _draw_fx(st: Dictionary) -> void:
	var sc: Dictionary = st.get("screen", {})
	if studio_preview and preview_clean:
		ov_fx.visible = false
		ov_prev.visible = false
		ov_fade.color = Color(0, 0, 0, 0)
		ov_hud.call("set_items", st.get("hud", []) if preview_overlays else [])
		return
	var mat: ShaderMaterial = ov_fx.material
	var active: bool = false
	for k: String in ["blur", "wave", "sepia", "desat", "vignette", "flash", "grain", "cloud"]:
		var v: float = float(sc.get(k, 0.0))
		mat.set_shader_parameter(k, v)
		active = active or v > 0.001
	var tint: Color = sc.get("tint", Color(1, 1, 1, 0))
	mat.set_shader_parameter("tint", tint)
	active = active or tint.a > 0.001
	mat.set_shader_parameter("blur_dir", sc.get("blur_dir", Vector2.ZERO))
	var vs: Vector2 = overlay_root.get_viewport_rect().size
	mat.set_shader_parameter("aspect", vs.x / maxf(1.0, vs.y))
	mat.set_shader_parameter("time", float(st.get("t", t)))
	var iris: float = float(sc.get("iris", -1.0))
	mat.set_shader_parameter("iris", iris)
	if iris >= 0.0:
		active = true
		var ip: Vector3 = sc.get("iris_pt", Vector3.INF)
		var c: Vector2 = Vector2(0.5, 0.5)
		if ip != Vector3.INF and camera != null and not camera.is_position_behind(ip):
			c = camera.unproject_position(ip) / vs
		mat.set_shader_parameter("iris_c", Vector2(clampf(c.x, 0.15, 0.85), clampf(c.y, 0.15, 0.85)))
	ov_fx.visible = active
	var fw: float = float(sc.get("fade_white", 0.0))
	ov_fade.color = Color(fw, fw, fw, float(st.get("fade", 0.0)))
	var pv: Dictionary = st.get("prev", {})
	ov_prev.visible = false
	if not studio_preview and not pv.is_empty() and _prev_cache.has(str(pv["key"])):
		ov_prev.texture = _prev_cache[str(pv["key"])]
		ov_prev.visible = true
		var pm: ShaderMaterial = ov_prev.material
		pm.set_shader_parameter("mode", {"dissolve": 0, "slide": 1}.get(str(pv["mode"]), 2))
		pm.set_shader_parameter("k", float(pv["k"]))
		pm.set_shader_parameter("dir", float(pv["dir"]))
	ov_hud.call("set_items", st.get("hud", []) if not studio_preview or preview_overlays else [])


static func _fmt(x: float) -> String:
	return "%d:%04.1f" % [int(x) / 60, fmod(x, 60.0)]


# ================================================================ chu do hoa
func _box_style(bg: String, border: String = "") -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = Color(bg)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	s.corner_radius_top_left = 6
	s.corner_radius_top_right = 6
	s.corner_radius_bottom_left = 6
	s.corner_radius_bottom_right = 6
	if border != "":
		s.border_color = Color(border)
		s.set_border_width_all(3)
	return s


func _ov_label(size: int, color: String) -> Label:
	var l: Label = Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(color))
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	return l


func _build_overlay(layer: CanvasLayer) -> void:
	overlay_root = Control.new()
	overlay_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(overlay_root)
	ov_fx = ColorRect.new()
	ov_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh: Shader = Shader.new()
	sh.code = FX_SHADER
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = sh
	ov_fx.material = sm
	ov_fx.visible = false
	overlay_root.add_child(ov_fx)
	ov_prev = TextureRect.new()
	ov_prev.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov_prev.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov_prev.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ov_prev.stretch_mode = TextureRect.STRETCH_SCALE
	var sh2: Shader = Shader.new()
	sh2.code = PREV_SHADER
	var sm2: ShaderMaterial = ShaderMaterial.new()
	sm2.shader = sh2
	ov_prev.material = sm2
	ov_prev.visible = false
	overlay_root.add_child(ov_prev)
	ov_hud = HudDraw.new()
	ov_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_root.add_child(ov_hud)
	ov_fade = ColorRect.new()
	ov_fade.color = Color(0, 0, 0, 0)
	ov_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_root.add_child(ov_fade)
	ov_location = PanelContainer.new()
	ov_location.add_theme_stylebox_override("panel", _box_style("#101820dd", "#ffcc33"))
	ov_location_t = _ov_label(30, "#ffffff")
	ov_location.add_child(ov_location_t)
	overlay_root.add_child(ov_location)
	ov_name = PanelContainer.new()
	ov_name.add_theme_stylebox_override("panel", _box_style("#121a26ee", "#ff8a3d"))
	ov_name_t = _ov_label(30, "#ffffff")
	ov_name.add_child(ov_name_t)
	overlay_root.add_child(ov_name)
	ov_mission = PanelContainer.new()
	ov_mission.add_theme_stylebox_override("panel", _box_style("#0b1a3add", "#4fc3ff"))
	ov_mission_t = _ov_label(30, "#bfe9ff")
	ov_mission_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov_mission.add_child(ov_mission_t)
	overlay_root.add_child(ov_mission)
	ov_sub = _ov_label(34, "#ffffff")
	ov_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov_sub.add_theme_constant_override("outline_size", 10)
	overlay_root.add_child(ov_sub)
	ov_badge = _ov_label(14, "#ffe08a")
	ov_wm = _ov_label(30, "#ffffff")
	ov_wm.modulate.a = 0.8
	ov_wm.visible = false
	overlay_root.add_child(ov_wm)
	ov_badge.text = "XEM TRƯỚC · THỜI LƯỢNG ƯỚC LƯỢNG · CHƯA CÓ TIẾNG"
	overlay_root.add_child(ov_badge)
	overlay_root.visible = false


## RC24: the 2D film area. Render: the whole (already 9:16) viewport. Preview of a 9:16 film: the centred
## crop the vertical camera sees (same vertical field of view), with the sides dimmed.
func _film_frame() -> Vector2:
	var full: Vector2 = overlay_root.get_parent_area_size() if overlay_root.get_parent() is Control else overlay_root.get_viewport_rect().size
	if full.x <= 1.0:
		full = overlay_root.get_viewport_rect().size
	var want_crop: bool = vertical and not render_mode and full.x > full.y
	if want_crop:
		var fw: float = full.y * 9.0 / 16.0
		overlay_root.set_anchors_preset(Control.PRESET_TOP_LEFT)
		overlay_root.position = Vector2((full.x - fw) * 0.5, 0)
		overlay_root.size = Vector2(fw, full.y)
	else:
		overlay_root.set_anchors_preset(Control.PRESET_FULL_RECT)
		overlay_root.position = Vector2.ZERO
		overlay_root.size = full
	if vert_masks.is_empty() and overlay_root.get_parent() != null:
		for i: int in range(2):
			var m: ColorRect = ColorRect.new()
			m.color = Color(0, 0, 0, 0.62)
			m.mouse_filter = Control.MOUSE_FILTER_IGNORE
			overlay_root.get_parent().add_child(m)
			overlay_root.get_parent().move_child(m, overlay_root.get_index())
			vert_masks.append(m)
	for j: int in range(vert_masks.size()):
		var mk: ColorRect = vert_masks[j]
		mk.visible = want_crop
		if want_crop:
			mk.position = Vector2(0 if j == 0 else overlay_root.position.x + overlay_root.size.x, 0)
			mk.size = Vector2(overlay_root.position.x, full.y)
	return overlay_root.size


## RC22: first candidate position whose rectangle covers no on-screen face (faces in NDC from the player).
func _free_spot(st: Dictionary, vs: Vector2, sz: Vector2, cands: Array) -> Vector2:
	var faces: Array = st.get("faces", [])
	for cnd: Variant in cands:
		var r: Rect2 = Rect2(cnd as Vector2, sz).grow(12.0)
		var hit: bool = false
		for f: Array in faces:
			var fx: float = (float(f[0]) * 0.5 + 0.5) * vs.x
			var fy: float = (0.5 - float(f[1]) * 0.5) * vs.y
			var fr: float = float(f[2]) * 0.5 * vs.y
			var fr2: Rect2 = Rect2(fx - fr, fy - fr * 1.2, fr * 2.0, fr * 2.4)
			if r.intersects(fr2):
				hit = true
				break
		if not hit:
			return cnd
	return cands[0]


func _draw_overlays(st: Dictionary) -> void:
	var vs: Vector2 = _film_frame()
	ov_location.visible = false
	ov_name.visible = false
	ov_mission.visible = false
	for o: Dictionary in st.get("overlays", []):
		var age: float = float(o["age"])
		var a: float = clampf(minf(age / 0.25, (float(o["duration"]) - age) / 0.25), 0.0, 1.0)
		match str(o["kind"]):
			"location_tag":
				ov_location.visible = true
				ov_location_t.text = "%s\n%s" % [o["text"], o["subtext"]]
				ov_location.modulate.a = a
				ov_location.position = Vector2(vs.x - ov_location.size.x - 40 + (1.0 - a) * 60.0, 40)
			"name_tag":
				ov_name.visible = true
				ov_name_t.text = "%s\n%s" % [o["text"], o["subtext"]]
				ov_name.modulate.a = a
				var np: Vector2 = _free_spot(st, vs, ov_name.size, [Vector2(vs.x * 0.5 + 60, vs.y * 0.58), Vector2(vs.x * 0.06, vs.y * 0.58), Vector2(vs.x * 0.94 - ov_name.size.x, vs.y * 0.58), Vector2(vs.x * 0.06, vs.y * 0.40)])
				ov_name.position = np - Vector2((1.0 - a) * 60.0, 0)
			"mission_panel":
				ov_mission.visible = true
				var mh: String = TextStyles.mission_head(str(scenes.get("project", {}).get("text_style", "mac_dinh")), str(scenes.get("project", {}).get("language", "vi")))
				ov_mission_t.text = "%s\n%s\n%s" % [mh, o["text"], o["subtext"]]
				ov_mission.modulate.a = a
				ov_mission.scale = Vector2.ONE * lerpf(0.85, 1.0, a)
				ov_mission.position = _free_spot(st, vs, ov_mission.size, [Vector2((vs.x - ov_mission.size.x) * 0.5 + 120, vs.y * 0.18), Vector2(vs.x * 0.04, vs.y * 0.06), Vector2(vs.x * 0.96 - ov_mission.size.x, vs.y * 0.06), Vector2(vs.x * 0.04, vs.y * 0.62), Vector2(vs.x * 0.96 - ov_mission.size.x, vs.y * 0.62)])
	var sub: Dictionary = st.get("subtitle", {})
	var punch: bool = str(scenes.get("project", {}).get("caption_style", "")) == "punch"
	var pop_age: float = 10.0
	if sub.is_empty():
		ov_sub.text = ""
	else:
		# phu de theo nhom tu (subtitles = word): hien toi da 6 tu quanh tu dang doc
		var words: Array = sub["words"]
		var wi: int = int(sub["word_index"])
		var gn: int = 6
		if punch:
			gn = clampi(int(scenes.get("project", {}).get("caption_words", 2)), 1, 4)
		var g0: int = (wi / gn) * gn
		var parts: Array[String] = []
		for i: int in range(g0, mini(g0 + gn, words.size())):
			parts.append(str(words[i]["w"]).to_upper())
		ov_sub.text = " ".join(parts)
		if punch and g0 < words.size():
			pop_age = float(st.get("t", 0.0)) - float(words[g0]["start"])
	if not show_subs or (studio_preview and not preview_subtitles):
		ov_sub.text = ""
	if (studio_preview and not preview_overlays) or (render_mode and not show_overlays):
		ov_location.visible = false
		ov_name.visible = false
		ov_mission.visible = false
	if ov_wm != null:
		ov_wm.visible = watermark
		if watermark:
			var wfs: int = int(minf(vs.y * 0.036, vs.x * 0.05))
			ov_wm.add_theme_font_size_override("font_size", wfs)
			ov_wm.add_theme_constant_override("outline_size", maxi(4, int(wfs * 0.18)))
			ov_wm.text = Edition.WATERMARK
			# top-left: the location tag lives top-right, captions bottom-centre
			ov_wm.position = Vector2(wfs * 0.7, wfs * 0.6)
	if punch or vertical:
		# RC22 punch captions: 1-3 big words, white with heavy black outline, pop on every new group
		var fs: int = int(minf(vs.y * 0.074, vs.x * 0.085))
		ov_sub.add_theme_font_size_override("font_size", fs)
		ov_sub.add_theme_constant_override("outline_size", maxi(8, int(fs * 0.22)))
		ov_sub.size = Vector2(vs.x * 0.9, fs * 1.4)
		ov_sub.position = Vector2(vs.x * 0.05, vs.y * (0.68 if vertical else 0.80) - fs * 0.7)
		ov_sub.pivot_offset = ov_sub.size * 0.5
		var k: float = clampf(pop_age / 0.12, 0.0, 1.0)
		ov_sub.scale = Vector2.ONE * lerpf(1.22, 1.0, 1.0 - pow(1.0 - k, 3.0))
	else:
		ov_sub.add_theme_font_size_override("font_size", 44 if render_mode else 34)
		ov_sub.add_theme_constant_override("outline_size", 10)
		ov_sub.scale = Vector2.ONE
		ov_sub.size = Vector2(vs.x * 0.8, 60)
		ov_sub.position = Vector2(vs.x * 0.1 + (0.0 if render_mode or studio_preview else 120.0), vs.y - (100.0 if render_mode or studio_preview else 120.0))
	ov_badge.position = Vector2(vs.x - 430, vs.y - 28)
	ov_badge.visible = not render_mode and (not studio_preview or preview_overlays)


# ================================================================ bang dieu khien
# RC02C: native Windows picker and shared last-used import directory.
func _import_start_dir() -> String:
	if last_import_dir.is_empty():
		var cfg: ConfigFile = ConfigFile.new()
		if cfg.load(IMPORT_PREFS) == OK:
			last_import_dir = str(cfg.get_value("import", "last_directory", ""))
	if not last_import_dir.is_empty() and DirAccess.dir_exists_absolute(last_import_dir):
		return last_import_dir
	for kind: int in [OS.SYSTEM_DIR_DOCUMENTS, OS.SYSTEM_DIR_DOWNLOADS, OS.SYSTEM_DIR_DESKTOP]:
		var folder: String = OS.get_system_dir(kind)
		if not folder.is_empty() and DirAccess.dir_exists_absolute(folder):
			return folder
	var home: String = OS.get_environment("USERPROFILE") if OS.has_feature("windows") else OS.get_environment("HOME")
	if not home.is_empty() and DirAccess.dir_exists_absolute(home):
		return home
	return OS.get_user_data_dir()


func _open_import_picker(dialog: FileDialog) -> void:
	if workflow_busy or asset_busy or render_pid > 0: return
	dialog.current_dir = _import_start_dir()
	dialog.current_file = ""
	dialog.popup_centered_ratio(0.7)


func _remember_import_path(path: String) -> void:
	var folder: String = path.get_base_dir()
	if folder.is_empty() or not DirAccess.dir_exists_absolute(folder):
		return
	last_import_dir = folder
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("import", "last_directory", folder)
	if cfg.save(IMPORT_PREFS) != OK:
		push_warning("Could not save last import directory.")


func _configure_import_picker(dialog: FileDialog) -> void:
	# Native file dialog supports normal Windows drive/folder navigation.
	# Godot falls back to its own picker when the OS does not support it.
	dialog.use_native_dialog = OS.has_feature("windows")
	dialog.mode_overrides_title = false


# RC02C: theme navigation independently from action buttons. Godot 4.3 TabContainer.
func _nav_style(bg: String, edge: String, selected: bool) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(bg)
	style.border_color = Color(edge)
	style.set_border_width_all(1)
	style.border_width_bottom = 3 if selected else 1
	style.corner_radius_top_left = 5
	style.corner_radius_top_right = 5
	style.content_margin_left = 5
	style.content_margin_right = 5
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	return style


func _style_navigation_tabs(tabs: TabContainer, compact: bool) -> void:
	# Keep all four labels visible: let the dock grow to the actual tab minimum.
	# Both right-side tabs and bottom tabs keep their original native selection logic.
	tabs.clip_tabs = false
	tabs.all_tabs_in_front = true
	tabs.add_theme_constant_override("side_margin", 0)
	tabs.add_theme_font_size_override("font_size", 18 if compact else 19)
	var bold: FontVariation = FontVariation.new()
	bold.base_font = tabs.get_theme_font("font")
	bold.variation_embolden = 0.8
	tabs.add_theme_font_override("font", bold)
	tabs.add_theme_stylebox_override("tab_selected", _nav_style("#e7a33d", "#ffdc95", true))
	tabs.add_theme_stylebox_override("tab_unselected", _nav_style("#263241", "#364458", false))
	tabs.add_theme_stylebox_override("tab_hovered", _nav_style("#3c4b5e", "#728398", false))
	tabs.add_theme_stylebox_override("tab_disabled", _nav_style("#202731", "#303944", false))
	tabs.add_theme_color_override("font_selected_color", Color("#171b22"))
	tabs.add_theme_color_override("font_unselected_color", Color("#d3dce8"))
	tabs.add_theme_color_override("font_hovered_color", Color("#ffffff"))
	tabs.add_theme_color_override("font_disabled_color", Color("#83909e"))
	var strip: StyleBoxFlat = StyleBoxFlat.new()
	strip.bg_color = Color("#141c26")
	tabs.add_theme_stylebox_override("tabbar_background", strip)
	var body: StyleBoxFlat = StyleBoxFlat.new()
	body.bg_color = Color("#19222e")
	body.border_color = Color("#364458")
	body.set_border_width_all(1)
	body.set_corner_radius_all(4)
	body.content_margin_left = 8
	body.content_margin_right = 8
	body.content_margin_top = 10
	body.content_margin_bottom = 8
	tabs.add_theme_stylebox_override("panel", body)


# Two rows keep navigation visible even in a narrow inspector.
func _build_large_navigation(parent: Control, tabs: TabContainer) -> void:
	var nav: HBoxContainer = HBoxContainer.new()
	nav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav.add_theme_constant_override("separation", 8)
	parent.add_child(nav)
	var group: ButtonGroup = ButtonGroup.new()
	var buttons: Array[Button] = []
	for i: int in range(tabs.get_tab_count()):
		var b: Button = Button.new()
		b.text = tabs.get_tab_title(i).to_upper()
		b.tooltip_text = tabs.get_tab_title(i)
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(0, 46)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 20)
		var bold: FontVariation = FontVariation.new()
		bold.base_font = b.get_theme_font("font")
		bold.variation_embolden = 0.9
		b.add_theme_font_override("font", bold)
		b.add_theme_stylebox_override("normal", _nav_style("#263241", "#4c6075", false))
		b.add_theme_stylebox_override("hover", _nav_style("#3c4b5e", "#91a7bd", false))
		b.add_theme_stylebox_override("pressed", _nav_style("#e7a33d", "#ffdc95", true))
		b.add_theme_stylebox_override("hover_pressed", _nav_style("#f2b34d", "#ffdc95", true))
		b.add_theme_color_override("font_color", Color("#edf3fa"))
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		b.add_theme_color_override("font_pressed_color", Color("#171b22"))
		b.add_theme_color_override("font_hover_pressed_color", Color("#171b22"))
		nav.add_child(b)
		buttons.append(b)
		b.pressed.connect(_select_navigation_tab.bind(tabs, i))
	tabs.tabs_visible = false
	tabs.tab_changed.connect(_sync_navigation_tabs.bind(buttons))
	_sync_navigation_tabs(tabs.current_tab, buttons)


func _select_navigation_tab(tabs: TabContainer, index: int) -> void:
	tabs.current_tab = index


func _sync_navigation_tabs(index: int, buttons: Array[Button]) -> void:
	for i: int in range(buttons.size()):
		if is_instance_valid(buttons[i]):
			buttons[i].set_pressed_no_signal(i == index)


func _action_style(bg: String, edge: String) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(bg)
	style.border_color = Color(edge)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style


func _style_action_button(button: Button) -> void:
	button.custom_minimum_size.y = 32.0
	button.add_theme_stylebox_override("normal", _action_style("#252e3a", "#3a4656"))
	button.add_theme_stylebox_override("hover", _action_style("#344152", "#586a80"))
	button.add_theme_stylebox_override("pressed", _action_style("#1b2531", "#728398"))
	button.add_theme_stylebox_override("disabled", _action_style("#202731", "#303944"))
	button.add_theme_color_override("font_color", Color("#e2e8f0"))
	button.add_theme_color_override("font_hover_color", Color("#ffffff"))


func _btn(parent: Control, text: String, cb: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.pressed.connect(cb)
	if studio_preview and (parent.get_parent() is ScrollContainer or parent == workflow_api_box or parent == workflow_import_box):
		_style_action_button(b)
	parent.add_child(b)
	return b


func _build_panel(layer: CanvasLayer) -> void:
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box_style("#101a28f5", "#33475e"))
	panel.position = Vector2(12, 64)
	panel.size = Vector2(470, 820)
	panel.custom_minimum_size = Vector2(470, 0)
	layer.add_child(panel)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	var title: Label = Label.new()
	title.text = "PRODUCTION STUDIO  /  RC 02"
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Color("#f6bd68"))
	v.add_child(title)
	var sub: Label = Label.new()
	sub.text = "01 Nhập cảnh  ·  02 Voice  ·  03 Preview  ·  04 Xuất phim"
	sub.add_theme_font_size_override("font_size", 13)
	v.add_child(sub)
	var row2: HBoxContainer = HBoxContainer.new()
	v.add_child(row2)
	ui_play = _btn(row2, "▶ Phát", func() -> void:
		if scenes.is_empty() or (studio_preview and empty_session): return
		if _lazy() and not preview_built:
			await _build_preview()
		if t >= player.total() - 0.01: t = 0.0
		playing = not playing
		ui_play.text = "❚❚ Dừng" if playing else "▶ Phát")
	_btn(row2, "⏮ Đầu", func() -> void:
		if scenes.is_empty(): return
		t = 0.0
		_refresh(true))
	var fc: CheckBox = CheckBox.new()
	fc.text = "Camera tự do"
	fc.toggled.connect(func(on: bool) -> void: free_cam = on)
	row2.add_child(fc)
	if studio_preview:
		var clean: CheckBox = CheckBox.new()
		clean.text = "Preview rõ nét (tắt FX màn hình / DOF)"
		clean.button_pressed = true
		clean.toggled.connect(func(on: bool) -> void:
			preview_clean = on
			player.clean_preview = on
			_prev_cache.clear()
			if not scenes.is_empty(): _refresh(true))
		v.add_child(clean)
		var clean_hint: Label = Label.new()
		clean_hint.text = "F9: ẩn/hiện điều khiển · chuyển cảnh ghép khung chỉ có đầy đủ khi render"
		clean_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		clean_hint.add_theme_font_size_override("font_size", 12)
		v.add_child(clean_hint)
	ui_slider = HSlider.new()
	ui_slider.step = 0.01
	ui_slider.custom_minimum_size = Vector2(0, 22)
	ui_slider.value_changed.connect(func(x: float) -> void:
		if not _slider_lock and not scenes.is_empty():
			t = x
			_refresh(false))
	v.add_child(ui_slider)
	ui_time = Label.new()
	ui_time.text = "Chưa có cảnh"
	ui_time.add_theme_font_size_override("font_size", 13)
	ui_time.add_theme_color_override("font_color", Color("#f6bd68"))
	ui_time.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(ui_time)
	var tabs: TabContainer = TabContainer.new()
	if studio_preview:
		_style_navigation_tabs(tabs, true)
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.custom_minimum_size = Vector2(0, 350)
	v.add_child(tabs)
	var pr: VBoxContainer = _studio_tab(tabs, "Cảnh")
	if studio_preview:
		workflow_page = pr
		# RC24: edition / licence
		_workflow_heading(pr, "", "BẢN QUYỀN")
		ui_edition_lbl = _workflow_note(pr, "BẢN FREE")
		var lic_row: HBoxContainer = HBoxContainer.new()
		pr.add_child(lic_row)
		_btn(lic_row, "Kích hoạt Pro…", func() -> void: _open_license_dialog())
		_btn(lic_row, "Copy mã máy", func() -> void:
			DisplayServer.clipboard_set(Edition.machine_code())
			ui_edition_lbl.text = _edition_text() + "\n✔ Đã copy mã máy, gửi cho người bán để nhận key.")
		var tool_row: HBoxContainer = HBoxContainer.new()
		pr.add_child(tool_row)
		ui_ffmpeg_btn = _btn(tool_row, "Cài FFmpeg tự động", func() -> void: _install_ffmpeg())
		ui_ffmpeg_btn.visible = false
		if OS.get_name() == "Windows" and OS.has_feature("template"):
			_btn(tool_row, "Tạo biểu tượng Desktop", func() -> void: ui_edition_lbl.text = _edition_text() + "\n" + _make_desktop_shortcut())
		_check_ffmpeg.call_deferred()
		_workflow_heading(pr, "1", "KỊCH BẢN TXT")
		workflow_script_label = _workflow_note(pr, "Chưa chọn TXT (đối chiếu kịch bản)")
		_btn(pr, "Chọn file TXT…", func() -> void: _open_import_picker(script_dialog))
		_workflow_heading(pr, "2", "FILE CẢNH JSON")
		workflow_json_label = _workflow_note(pr, "Chưa chọn JSON sản xuất")
	_btn(pr, "Chọn file JSON…" if studio_preview else "Mở Scene JSON…", func() -> void: _open_import_picker(ui_file))
	var sample: OptionButton = OptionButton.new()
	var sample_paths: Array[String] = [SAMPLE, SAMPLE2, SAMPLE3, SAMPLE4, SAMPLE5, SAMPLE6, SAMPLE7, SAMPLE8, SAMPLE9, SAMPLE10, SAMPLE11, "res://samples/cinema_rc05.scenes.json", "res://samples/scenes.rc06_world_review.json", "res://samples/scenes.rc07_character_review.json", "res://samples/scenes.rc08_animation_review.json", "res://samples/scenes.rc09_acting_review.json", "res://samples/scenes.rc10_interaction_review.json", "res://samples/scenes.rc11_living_world_review.json", "res://samples/scenes.rc12_lighting_review.json", "res://samples/scenes.rc13_sound_review.json", "res://samples/scenes.rc14_director_review.json", "res://samples/scenes.rc15_wardrobe_review.json", "res://samples/scenes.rc16_world_factory_review.json", "res://samples/scenes.rc17_contact_review.json", "res://samples/scenes.rc17c_collision_review.json", "res://samples/scenes.rc19_layers.json", "res://samples/scenes.rc20_ual_showcase.json", "res://samples/scenes.vu_an_chu_vet.json", "res://samples/scenes.picked_last.json", "res://samples/scenes.scary_grandpa.json", "res://samples/scenes.short_city.json", "res://samples/in_this_town_shadow_walks_home.scenes.json", "res://samples/in_this_town_dead_come_home_for_supper.scenes.json"]
	if studio_preview:
		sample.add_item("Phim mẫu (chỉ để kiểm thử)")
	for path: String in sample_paths: sample.add_item(path.get_file())
	sample.fit_to_longest_item = false
	pr.add_child(sample)
	if studio_preview:
		sample.visible = false   # RC24: production works from the user's own Scene JSON, not demo films
	if studio_preview:
		sample.item_selected.connect(func(i: int) -> void:
			if i <= 0 or workflow_busy or render_pid > 0: return
			var path: String = sample_paths[i - 1]
			_set_workflow_json(path, load_file(path))
			sample.select(0))
	else:
		_btn(pr, "Mở phim mẫu đã chọn", func() -> void: load_file(sample_paths[sample.selected]))
		_btn(pr, "Chuyển JSON V0.3…", func() -> void: _open_import_picker(ui_conv))
	var l1: Label = Label.new()
	l1.text = "STORYBOARD / SHOT — chọn để tua"
	pr.add_child(l1)
	ui_shots = ItemList.new()
	ui_shots.custom_minimum_size = Vector2(0, 220)
	ui_shots.item_selected.connect(func(i: int) -> void:
		var shots: Array = player.tl.get("shots", [])
		if i < shots.size():
			t = float(shots[i]["start"]) + 0.01
			_refresh(false))
	pr.add_child(ui_shots)
	var vo: VBoxContainer = pr if studio_preview else _studio_tab(tabs, "Voice")
	var voice_import_controls: VBoxContainer = vo
	var speed_box: VBoxContainer = vo     # RC28: toc do giong + nhip canh hien cho CA HAI cach lay giong
	if studio_preview:
		_workflow_heading(pr, "3", "GIỌNG ĐỌC + SRT")
		var sources: ButtonGroup = ButtonGroup.new()
		for i: int in range(2):
			var source: CheckBox = CheckBox.new()
			source.text = ["Kết nối tool giọng (TTS Studio VIP) · PRO", "Tải giọng có sẵn · MP3/WAV + SRT"][i]
			source.button_group = sources
			source.button_pressed = i == 0
			if i == 0:
				ui_api_source = source
			else:
				ui_import_source = source
			source.add_theme_font_size_override("font_size", 16)
			pr.add_child(source)
			source.pressed.connect(func() -> void:
				workflow_voice_mode = i
				workflow_api_box.visible = i == 0
				workflow_import_box.visible = i == 1)
		workflow_api_box = VBoxContainer.new()
		pr.add_child(workflow_api_box)
		workflow_import_box = VBoxContainer.new()
		pr.add_child(workflow_import_box)
		workflow_import_box.hide()
		speed_box = VBoxContainer.new()
		pr.add_child(speed_box)
		var sh: Label = Label.new()
		sh.text = "TỐC ĐỘ ĐỌC & NHỊP PHIM"
		sh.add_theme_font_size_override("font_size", 14)
		sh.add_theme_color_override("font_color", Color("#ffb066"))
		speed_box.add_child(sh)
		vo = workflow_api_box
		voice_import_controls = workflow_import_box
		_workflow_note(vo, "API: http://127.0.0.1:7880 · tự tạo voice khi bấm Chạy")
	_btn(vo, "Kiểm tra API TTS", func() -> void:
		if adapter.busy: return
		var h: Dictionary = await adapter.health_check()
		ui_voice.text = str(h.get("message", ""))
		if bool(h.get("ok", false)):
			var voices: Array = await adapter.list_voices()
			ui_voice.text += " · %d giọng" % voices.size())
	_btn(vo, "Gán giọng từng vai…", func() -> void: _open_voice_map())
	# RC22.1: voice speed and auto acting live on the main screen (they rewrite the loaded Scene JSON in memory)
	ui_speed_lbl = Label.new()
	ui_speed_lbl.text = "Tốc độ giọng đọc: 1.00×"
	speed_box.add_child(ui_speed_lbl)
	ui_speed = HSlider.new()
	ui_speed.min_value = VoiceTempo.MIN_SPEED
	ui_speed.max_value = VoiceTempo.MAX_SPEED
	ui_speed.step = 0.01
	ui_speed.value = 1.0
	ui_speed.custom_minimum_size = Vector2(220, 24)
	ui_speed.tooltip_text = "1.0 = đúng tốc độ giọng gốc · 1.2 = kể nhanh kiểu kênh nước ngoài · 1.3–1.4 = rất nhanh. Giọng đã có (MP3/WAV tải lên hoặc tool giọng) được co giãn ngay, giữ nguyên cao độ — không cần tạo lại."
	_speed_timer = Timer.new()
	_speed_timer.one_shot = true
	_speed_timer.wait_time = 0.6
	_speed_timer.timeout.connect(func() -> void: _set_voice_speed(ui_speed.value))
	add_child(_speed_timer)
	ui_speed.value_changed.connect(func(v: float) -> void:
		ui_speed_lbl.text = "Tốc độ giọng đọc: %.2f×" % v
		if not _speed_sync:
			_speed_timer.start())
	ui_speed.drag_ended.connect(func(_changed: bool) -> void:
		_speed_timer.stop()
		_set_voice_speed(ui_speed.value))
	speed_box.add_child(ui_speed)
	_build_tempo_controls(speed_box)
	ui_acting = CheckBox.new()
	ui_acting.text = "Nhân vật tự diễn khi có lời kể / lời thoại"
	ui_acting.button_pressed = true
	ui_acting.toggled.connect(func(on: bool) -> void: _set_auto_acting(on))
	speed_box.add_child(ui_acting)
	if not studio_preview:
		_btn(vo, "Tạo giọng qua API / Hủy", func() -> void: _tts_generate())
	if studio_preview:
		external_audio_label = _workflow_note(voice_import_controls, "Audio: chưa chọn")
		_btn(voice_import_controls, "Chọn file MP3 / WAV…", func() -> void: _open_import_picker(external_audio_picker))
		external_srt_label = _workflow_note(voice_import_controls, "SRT: chưa chọn")
		_btn(voice_import_controls, "Chọn file SRT…", func() -> void: _open_import_picker(external_srt_picker))
		_workflow_note(voice_import_controls, "Audio và SRT phải cùng nội dung, đúng thứ tự câu thoại JSON. Tool tự cắt và đồng bộ khi bấm Chạy; không gọi API.")
		external_folder_label = _workflow_note(voice_import_controls, "Hoặc dùng thư mục audio theo mã câu.")
		_btn(voice_import_controls, "Nhập thư mục WAV/MP3 từng câu…", func() -> void: _open_import_picker(ui_vdir))
	else:
		_btn(voice_import_controls, "Chọn MP3/WAV + SRT…", func() -> void: _open_import_picker(ui_vsrt))
		_btn(voice_import_controls, "Nhập WAV theo từng câu…", func() -> void: _open_import_picker(ui_vdir))
	if not studio_preview:
		_btn(vo, "Bỏ giọng khỏi preview", func() -> void:
			if not scenes.is_empty(): _apply_voice({}, "", []))
		_btn(vo, "Xuất WAV từng track", func() -> void:
			ui_voice.text = "Đang trộn âm thanh…"
			await get_tree().process_frame
			ui_voice.text = export_audio())
	var ex: VBoxContainer = pr if studio_preview else _studio_tab(tabs, "Xuất phim")
	if studio_preview:
		_workflow_heading(ex, "4", "THIẾT LẬP XUẤT PHIM")
		_workflow_note(ex, "Nhạc, SFX, chuyển cảnh lấy theo Scene JSON. MP4: FAST 30 FPS · CINEMATIC / ULTRA 60 FPS.")
	ui_aspect = OptionButton.new()
	ui_aspect.add_item("Khung ngang 16:9 (YouTube)", 0)
	ui_aspect.add_item("Khung dọc 9:16 (Shorts / TikTok / Reels)", 1)
	ui_aspect.item_selected.connect(func(i: int) -> void: _set_aspect(i == 1))
	ex.add_child(ui_aspect)
	# RC26: cut a Short out of a long film (only scenes a..b are rendered; the 9:16 director reframes them)
	ui_clip_on = CheckBox.new()
	ui_clip_on.text = "Chỉ xuất một đoạn (cắt Short từ phim dài)"
	ui_clip_on.toggled.connect(func(_on: bool) -> void: _clip_refresh())
	ex.add_child(ui_clip_on)
	var clip_row: HBoxContainer = HBoxContainer.new()
	ex.add_child(clip_row)
	for k: int in range(2):
		var lb0: Label = Label.new()
		lb0.text = "Từ cảnh" if k == 0 else "đến cảnh"
		clip_row.add_child(lb0)
		var sp: SpinBox = SpinBox.new()
		sp.min_value = 1
		sp.max_value = 1
		sp.value = 1
		sp.value_changed.connect(func(_v: float) -> void: _clip_refresh())
		clip_row.add_child(sp)
		if k == 0:
			ui_clip_from = sp
		else:
			ui_clip_to = sp
	ui_clip_lbl = Label.new()
	ui_clip_lbl.add_theme_font_size_override("font_size", 12)
	ui_clip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ex.add_child(ui_clip_lbl)
	_clip_refresh()
	ui_quality = OptionButton.new()
	ex.add_child(ui_quality)
	ui_subs = CheckBox.new()
	ui_subs.text = "In phụ đề vào video (không chỉnh sửa được)"
	ui_subs.button_pressed = false
	ex.add_child(ui_subs)
	ui_overlay_render = CheckBox.new()
	ui_overlay_render.text = "In thẻ tên, bảng chữ vào video"
	ui_overlay_render.button_pressed = false
	ex.add_child(ui_overlay_render)
	ui_text_style = OptionButton.new()
	for sid: String in TextStyles.ids():
		ui_text_style.add_item("Mẫu chữ: " + str(TextStyles.get_style(sid)["label"]))
	ui_text_style.item_selected.connect(func(i: int) -> void: _set_text_style(str(TextStyles.ids()[i])))
	ex.add_child(ui_text_style)
	if not studio_preview:
		ui_render_btn = _btn(ex, "🎬 Xuất video MP4", func() -> void: start_render())
	_btn(ex, "Mở thư mục video", func() -> void:
		if render_out != "": OS.shell_open(render_out))
	var cap: VBoxContainer = _studio_tab(tabs, "CapCut") if studio_preview else ex
	if studio_preview:
		_workflow_heading(cap, "", "XUẤT CAPCUT")
		_btn(cap, "Xuất WAV từng track", func() -> void:
			if scenes.is_empty() or workflow_busy or render_pid > 0: return
			ui_voice.text = export_audio())
	_btn(cap, "CapCut: chọn dự án mẫu…", func() -> void:
		ui_ctpl.current_dir = CapCut.projects_dir()
		ui_ctpl.popup_centered_ratio(0.7))
	_btn(cap, "Xuất draft CapCut", func() -> void:
		export_capcut()
		_show_studio_log())
	var cap_hint: Label = Label.new()
	cap_hint.text = "Đóng CapCut trước khi xuất. Mặc định giữ phụ đề SRT riêng."
	cap_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cap.add_child(cap_hint)
	var ar: VBoxContainer = _studio_tab(tabs, "Tài nguyên")
	if studio_preview:
		tabs.move_child(ar.get_parent(), 1)
		_workflow_heading(ar, "", "THƯ VIỆN TÀI NGUYÊN")
		_btn(ar, "Xem thử nhân vật / hành động", func() -> void:
			if not workflow_busy and render_pid <= 0 and hooks.has("character_view"):
				(hooks["character_view"] as Callable).call())
		_btn(ar, "Chuyển JSON V0.3… (nâng cao)", func() -> void: _open_import_picker(ui_conv))
	_workflow_heading(ar, "", "THÊM TÀI NGUYÊN")
	asset_status = _workflow_note(ar, "Nhập gói ZIP có asset_pack.json. Không chạy BAT hay mã trong gói.")
	_btn(ar, "＋ THÊM GÓI TÀI NGUYÊN ZIP…", func() -> void:
		if not workflow_busy and not asset_busy and render_pid <= 0:
			var downloads: String = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
			asset_zip_picker.current_dir = downloads if DirAccess.dir_exists_absolute(downloads) else _import_start_dir()
			asset_zip_picker.current_file = ""
			asset_zip_picker.popup_centered_ratio(0.7))
	_btn(ar, "Nhập thư mục gói đã giải nén…", func() -> void: _open_import_picker(ui_adir))
	_btn(ar, "Nhập clip hoạt hình GLB (Quaternius, Mixamo…)…", func() -> void: _open_import_picker(clip_picker))
	_btn(ar, "TẢI GÓI MẪU SẢN XUẤT", _download_asset_template)
	_workflow_heading(ar, "", "DANH MỤC CHO CHATBOT")
	_btn(ar, "XUẤT DANH MỤC TÀI NGUYÊN CHO CHATBOT", func() -> void:
		if not asset_busy and not workflow_busy and render_pid <= 0: export_chatbot_kit())
	_btn(ar, "Mở thư mục tài nguyên", func() -> void:
		DirAccess.make_dir_recursive_absolute(_user_packs())
		OS.shell_open(_user_packs()))
	var kinds: OptionButton = OptionButton.new()
	var types: Array[String] = ["character", "environment", "prop", "action", "expression", "camera", "transition", "sfx", "ambient", "bgm", "lighting", "weather", "vfx", "overlay", "voice"]
	var type_vi: Dictionary = {"character": "Nhân vật", "environment": "Bối cảnh", "prop": "Đạo cụ", "action": "Hành động", "expression": "Biểu cảm",
		"camera": "Góc máy", "transition": "Chuyển cảnh", "sfx": "Hiệu ứng âm thanh", "ambient": "Âm thanh nền", "bgm": "Nhạc nền", "lighting": "Ánh sáng",
		"weather": "Thời tiết", "vfx": "Hiệu ứng hình", "overlay": "Bảng chữ / thẻ", "voice": "Giọng đọc"}
	for kind: String in types: kinds.add_item(str(type_vi.get(kind, kind)))
	ar.add_child(kinds)
	var listing: ItemList = ItemList.new()
	listing.custom_minimum_size = Vector2(0, 240)
	ar.add_child(listing)
	var refresh_catalog: Callable = func() -> void:
		listing.clear()
		for aid: String in registry.list_ids(types[kinds.selected]):
			var asset: Dictionary = registry.get_asset(aid)
			listing.add_item(aid + " · " + str(asset.get("name", {}).get("vi", "")))
		if is_instance_valid(asset_status):
			asset_status.tooltip_text = "%d ID đang đăng ký · %d gói" % [registry.assets.size(), registry.packs.size()]
	asset_refresh = refresh_catalog
	kinds.item_selected.connect(func(_i: int) -> void: refresh_catalog.call())
	_btn(ar, "Làm mới danh sách", refresh_catalog)
	refresh_catalog.call()
	if studio_preview:
		# RC25: series / batch and character sets
		pro_panels = ProPanels.new()
		pro_panels.name = "ProPanels"
		add_child(pro_panels)
		pro_panels.call("build", self, tabs)
	ui_voice = Label.new()
	ui_voice.text = "Voice: chưa có"
	ui_voice.add_theme_font_size_override("font_size", 13)
	ui_voice.add_theme_color_override("font_color", Color("#86dfbc"))
	ui_voice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(ui_voice)
	ui_render = Label.new()
	ui_render.text = "Render: sẵn sàng"
	ui_render.add_theme_font_size_override("font_size", 13)
	ui_render.add_theme_color_override("font_color", Color("#f6bd68"))
	ui_render.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(ui_render)
	var l2: Label = Label.new()
	l2.text = "KIỂM TRA / NHẬT KÝ"
	v.add_child(l2)
	ui_report = TextEdit.new()
	ui_report.editable = false
	ui_report.custom_minimum_size = Vector2(0, 120)
	ui_report.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	ui_report.add_theme_font_size_override("font_size", 12)
	v.add_child(ui_report)
	ui_file = FileDialog.new()
	ui_file.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	ui_file.access = FileDialog.ACCESS_FILESYSTEM
	ui_file.filters = PackedStringArray(["*.json ; Scene JSON"])
	ui_file.title = "Mở Scene JSON (blockstory.scenes/1)"
	_configure_import_picker(ui_file)
	ui_file.file_selected.connect(func(p: String) -> void:
		_remember_import_path(p)
		var result: int = load_file(p)
		if studio_preview:
			_set_workflow_json(p, result))
	layer.add_child(ui_file)
	ui_conv = FileDialog.new()
	ui_conv.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	ui_conv.access = FileDialog.ACCESS_FILESYSTEM
	ui_conv.filters = PackedStringArray(["*.json ; sample_scene.json (V0.3)"])
	ui_conv.title = "Chuyển file Scene V0.3 sang blockstory.scenes/1"
	_configure_import_picker(ui_conv)
	ui_conv.file_selected.connect(func(p: String) -> void:
		_remember_import_path(p)
		var converted: String = convert_file(p)
		if studio_preview:
			_set_workflow_json(converted if converted != "" else p, 0 if converted != "" else 1))
	layer.add_child(ui_conv)
	ui_vdir = FileDialog.new()
	ui_vdir.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	ui_vdir.access = FileDialog.ACCESS_FILESYSTEM
	ui_vdir.title = "Thư mục chứa <line_id>.wav (hoặc thư mục trống để nhận lines.csv)"
	_configure_import_picker(ui_vdir)
	ui_vdir.dir_selected.connect(func(d: String) -> void:
		if studio_preview:
			external_folder = d
			external_audio = ""
			external_srt = ""
			_update_external_labels()
		else:
			_folder_voice(d))
	layer.add_child(ui_vdir)
	ui_vsrt = FileDialog.new()
	ui_vsrt.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	ui_vsrt.access = FileDialog.ACCESS_FILESYSTEM
	ui_vsrt.filters = PackedStringArray(["*.wav, *.mp3, *.srt ; Giọng + phụ đề"])
	ui_vsrt.title = "Chọn 1 file giọng (WAV/MP3) VÀ 1 file SRT (giữ Ctrl để chọn 2 file)"
	_configure_import_picker(ui_vsrt)
	ui_vsrt.files_selected.connect(func(fs: PackedStringArray) -> void:
		if not fs.is_empty(): _remember_import_path(fs[0])
		import_voice_srt(fs))
	layer.add_child(ui_vsrt)
	external_audio_picker = FileDialog.new()
	external_audio_picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	external_audio_picker.access = FileDialog.ACCESS_FILESYSTEM
	external_audio_picker.filters = PackedStringArray(["*.mp3, *.wav ; Audio MP3 / WAV"])
	external_audio_picker.title = "Chọn giọng MP3 hoặc WAV"
	_configure_import_picker(external_audio_picker)
	external_audio_picker.file_selected.connect(func(path: String) -> void:
		_remember_import_path(path)
		external_audio = path
		external_folder = ""
		if external_srt == "" and FileAccess.file_exists(path.get_basename() + ".srt"):
			external_srt = path.get_basename() + ".srt"
		_update_external_labels())
	layer.add_child(external_audio_picker)
	external_srt_picker = FileDialog.new()
	external_srt_picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	external_srt_picker.access = FileDialog.ACCESS_FILESYSTEM
	external_srt_picker.filters = PackedStringArray(["*.srt ; Phụ đề SRT"])
	external_srt_picker.title = "Chọn phụ đề SRT"
	_configure_import_picker(external_srt_picker)
	external_srt_picker.file_selected.connect(func(path: String) -> void:
		_remember_import_path(path)
		external_srt = path
		external_folder = ""
		_update_external_labels())
	layer.add_child(external_srt_picker)
	ui_ctpl = FileDialog.new()
	ui_ctpl.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	ui_ctpl.access = FileDialog.ACCESS_FILESYSTEM
	ui_ctpl.title = "Chọn thư mục dự án khuôn CapCut (BLOCKSTORY_KHUON: 1 video + 1 audio + 1 chữ)"
	ui_ctpl.dir_selected.connect(func(d: String) -> void: learn_capcut(d))
	layer.add_child(ui_ctpl)
	ui_adir = FileDialog.new()
	ui_adir.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	ui_adir.access = FileDialog.ACCESS_FILESYSTEM
	ui_adir.title = "Chọn thư mục gói tài nguyên (có asset_pack.json)"
	_configure_import_picker(ui_adir)
	ui_adir.dir_selected.connect(func(d: String) -> void: install_asset_pack(d))
	layer.add_child(ui_adir)
	asset_zip_picker = FileDialog.new()
	asset_zip_picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	asset_zip_picker.access = FileDialog.ACCESS_FILESYSTEM
	asset_zip_picker.filters = PackedStringArray(["*.zip ; Gói tài nguyên BlockStory"])
	asset_zip_picker.title = "Thêm gói tài nguyên từ Downloads"
	_configure_import_picker(asset_zip_picker)
	asset_zip_picker.file_selected.connect(func(path: String) -> void: _install_asset_zip(path))
	layer.add_child(asset_zip_picker)
	clip_picker = FileDialog.new()
	clip_picker.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	clip_picker.access = FileDialog.ACCESS_FILESYSTEM
	clip_picker.filters = PackedStringArray(["*.glb, *.gltf ; Clip hoạt hình người (GLB/glTF)"])
	clip_picker.title = "Chọn file GLB có hoạt ảnh người (ví dụ Quaternius Universal Animation Library)"
	_configure_import_picker(clip_picker)
	clip_picker.files_selected.connect(func(fs: PackedStringArray) -> void:
		if not fs.is_empty(): _remember_import_path(fs[0])
		import_clips(fs))
	layer.add_child(clip_picker)
	ui_vmap = AcceptDialog.new()
	ui_vmap.title = "Gán giọng TTS Studio cho từng nhân vật"
	ui_vmap.ok_button_text = "Lưu"
	layer.add_child(ui_vmap)
	if studio_preview:
		_build_workspace(v, row2, tabs, l1)
	panel.visible = false


func _unhandled_key_input(event: InputEvent) -> void:
	if not studio_preview or not studio_active or not is_instance_valid(studio_controls):
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F9:
		_toggle_focus()
		get_viewport().set_input_as_handled()


func _studio_tab(tabs: TabContainer, tab_name: String) -> VBoxContainer:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = tab_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	scroll.add_child(box)
	return box


# ================================================================ V0.9 giong noi
## Thu muc goc C:\BlockStory3D_Dev (project nam o <goc>/engine-v0.x/project). Khong xac dinh duoc -> "".
static var _root_cache: String = "?"

static func root_dir() -> String:
	# RC27 customer build (exported .exe): data lives next to BlockStory3D.exe (portable folder); if that folder is
	# read-only (e.g. Program Files) it falls back to %APPDATA%/BlockStory3D. Same folder layout as the dev install.
	if OS.has_feature("template"):
		if _root_cache != "?":
			return _root_cache
		var d: String = OS.get_executable_path().get_base_dir()
		var probe: FileAccess = FileAccess.open(d.path_join(".bs_write_test"), FileAccess.WRITE)
		if probe == null:
			d = OS.get_data_dir().path_join("BlockStory3D")
		else:
			probe.close()
			DirAccess.remove_absolute(d.path_join(".bs_write_test"))
		for sub: String in ["projects", "config", "voices", "output", "user_assets", "runtime"]:
			DirAccess.make_dir_recursive_absolute(d.path_join(sub))
		_root_cache = d
		return d
	var p: String = ProjectSettings.globalize_path("res://").trim_suffix("/")
	var r: String = p.get_base_dir().get_base_dir()
	if p.get_base_dir().get_file().begins_with("engine-v") and DirAccess.dir_exists_absolute(r):
		return r
	return ""


func _voice_map_path() -> String:
	var r: String = root_dir()
	return (r.path_join("config") if r != "" else OS.get_user_data_dir()).path_join("voice_map.json")


func _load_voice_map() -> Dictionary:
	var d: Variant = read_json(_voice_map_path())
	return d if d is Dictionary and not (d as Dictionary).has("__parse_error") else {}


func _edition_text() -> String:
	var r: Dictionary = Edition.rules(str(edition["edition"]))
	var who: String = str(edition.get("name", ""))
	var t: String = "%s · Mã máy: %s" % [r["label"], Edition.machine_code()]
	if str(edition["edition"]) == "pro":
		t += "\nĐã kích hoạt" + (" cho " + who if who != "" else "") + (" · hết hạn " + str(edition.get("exp", "")) if str(edition.get("exp", "")) != "" else " · vĩnh viễn")
	else:
		var u: Dictionary = Edition.usage_today(root_dir())
		t += "\nFree: 720p, có logo · hôm nay %d/%d video ngang, %d/%d video dọc · ngang < 5 phút, dọc ≤ 30 giây" % [int(u["landscape"]), int(r["landscape_per_day"]), int(u["short"]), int(r["short_per_day"])]
	return t


## RC24: rebuild every edition-dependent control from the current licence.
func _apply_edition() -> void:
	edition = Edition.current(root_dir())
	var r: Dictionary = Edition.rules(str(edition["edition"]))
	if is_instance_valid(ui_edition_lbl):
		ui_edition_lbl.text = _edition_text()
	if ui_quality != null:
		ui_quality.clear()
		ui_quality.add_item("720p · 30 FPS", 0)
		if (r["qualities"] as Array).has("cinematic"):
			ui_quality.add_item("CINEMATIC 1080p · 60 FPS", 1)
			ui_quality.add_item("ULTRA 1080p · 60 FPS (chậm hơn)", 2)
			ui_quality.select(1)
		else:
			ui_quality.add_item("1080p · 60 FPS (Pro)", 1)
			ui_quality.set_item_disabled(1, true)
			ui_quality.select(0)
	if ui_api_source != null:
		var api_ok: bool = bool(r["voice_api"])
		ui_api_source.disabled = not api_ok
		if not api_ok:
			ui_import_source.button_pressed = true
			workflow_voice_mode = 1
			if workflow_api_box != null:
				workflow_api_box.visible = false
			if workflow_import_box != null:
				workflow_import_box.visible = true
	watermark = bool(r["watermark"])
	if ui_text_style != null:
		var pro_styles: bool = bool(r["text_templates"])
		for ti: int in range(1, ui_text_style.item_count):
			ui_text_style.set_item_disabled(ti, not pro_styles)
		ui_text_style.tooltip_text = "" if pro_styles else "Bản Free dùng mẫu chữ mặc định. Chọn mẫu khác là tính năng BẢN PRO."
		if not pro_styles:
			ui_text_style.select(0)
	if pro_panels != null:
		pro_panels.call("_fill_eps")


func _open_license_dialog() -> void:
	var dlg: AcceptDialog = AcceptDialog.new()
	dlg.title = "Kích hoạt BlockStory Pro"
	dlg.ok_button_text = "Kích hoạt"
	var box: VBoxContainer = VBoxContainer.new()
	dlg.add_child(box)
	var info: Label = Label.new()
	info.text = "Mã máy của bạn: %s\nGửi mã máy này cho người bán để nhận key Pro (bắt đầu bằng BS3D-).\nDán key vào ô dưới rồi bấm Kích hoạt." % Edition.machine_code()
	box.add_child(info)
	var le: TextEdit = TextEdit.new()
	le.custom_minimum_size = Vector2(560, 110)
	le.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	le.placeholder_text = "BS3D-..."
	box.add_child(le)
	var res: Label = Label.new()
	box.add_child(res)
	add_child(dlg)
	dlg.get_ok_button().pressed.connect(func() -> void:
		var v: Dictionary = Edition.save_key(root_dir(), le.text)
		_apply_edition()
		if bool(v["ok"]):
			ui_report.text = "✔ Đã kích hoạt BẢN PRO" + (" cho " + str(v.get("name", "")) if str(v.get("name", "")) != "" else "") + "."
		else:
			ui_report.text = "✖ " + str(v["error"]))
	dlg.close_requested.connect(func() -> void: dlg.queue_free())
	dlg.popup_centered()


func _set_text_style(sid: String) -> void:
	if not bool(Edition.rules(str(edition["edition"]))["text_templates"]) and sid != "mac_dinh":
		ui_text_style.select(0)
		ui_report.text = "✖ Chọn bộ mẫu chữ là tính năng BẢN PRO."
		return
	if not scenes.is_empty():
		if not scenes.has("project"):
			scenes["project"] = {}
		scenes["project"]["text_style"] = sid
	TextStyles.apply(self, sid)
	_refresh(true)


func _set_aspect(vert: bool) -> void:
	vertical = vert
	if scenes.is_empty():
		return
	if not scenes.has("project"):
		scenes["project"] = {}
	scenes["project"]["aspect"] = "9:16" if vert else "16:9"
	# framing, lens checks and automatic cuts depend on the frame shape: rebuild the film
	player.setup(registry, baker, exprs, scenes, camera, hooks, voice)
	_after_change()


## RC26: [from, to] scene indexes (0-based) of the exported part, or [] for the whole film.
func clip_range() -> Array:
	if ui_clip_on == null or not ui_clip_on.button_pressed or scenes.is_empty():
		return []
	var n: int = (scenes.get("scenes", []) as Array).size()
	var a: int = clampi(int(ui_clip_from.value) - 1, 0, maxi(0, n - 1))
	var b: int = clampi(int(ui_clip_to.value) - 1, a, maxi(0, n - 1))
	return [a, b]


## Length (s) of the exported part from the current timeline.
func clip_duration() -> float:
	var r: Array = clip_range()
	if r.is_empty():
		return player.total()
	var ids: Dictionary = {}
	var scs: Array = scenes.get("scenes", [])
	for i: int in range(int(r[0]), int(r[1]) + 1):
		ids[str(scs[i]["scene_id"])] = true
	var d: float = 0.0
	for sh: Dictionary in player.tl.get("shots", []):
		if ids.has(str(sh.get("scene_id", ""))):
			d += float(sh["end"]) - float(sh["start"])
	return d


func _clip_refresh() -> void:
	if ui_clip_lbl == null:
		return
	var on: bool = ui_clip_on.button_pressed
	ui_clip_from.editable = on
	ui_clip_to.editable = on
	if scenes.is_empty():
		ui_clip_lbl.text = ""
		return
	var lim: float = float(Edition.rules(str(edition.get("edition", "free"))).get("max_short_s", 30.0))
	var d: float = clip_duration()
	ui_clip_lbl.text = ("Đoạn xuất: %s (%d cảnh)" % [_mmss(d), int(clip_range()[1]) - int(clip_range()[0]) + 1] if on else "Xuất toàn bộ phim: %s" % _mmss(d)) + \
		("  ·  Short dọc tối đa %s ở bản này" % _mmss(lim) if vertical else "")


static func _mmss(s: float) -> String:
	return "%d:%02d" % [int(s) / 60, int(s) % 60]


func _set_voice_speed(v: float) -> void:
	ui_speed_lbl.text = "Tốc độ giọng đọc: %.2f×" % v
	if _speed_sync or scenes.is_empty():
		return
	if not scenes.has("project"):
		scenes["project"] = {}
	v = snappedf(clampf(v, VoiceTempo.MIN_SPEED, VoiceTempo.MAX_SPEED), 0.01)
	var same_voice: bool = absf(float(scenes["project"].get("voice_speed", 1.0)) - v) < 0.001
	var same_scene: bool = absf(Timeline.scene_speed(scenes) - _scene_target(v)) < 0.001
	if same_voice and same_scene:
		return
	scenes["project"]["voice_speed"] = v
	_sync_scene_speed()
	if workflow_busy or render_pid > 0:
		return
	if not voice_base.is_empty():
		# RC28: giong da co (tai len hoac TTS) -> co gian ngay, giu cao do; khong bo giong, khong goi lai API
		_tempo_start(v / maxf(0.1, float(voice_base.get("speed", 1.0))))
	else:
		_retime()
		_tempo_label()


## RC28: nhip canh di theo toc do giong khi bat "Tang toc ca nhip canh"
func _scene_target(v: float) -> float:
	if ui_scene_follow != null and not ui_scene_follow.button_pressed:
		return 1.0
	return clampf(v, VoiceTempo.MIN_SPEED, VoiceTempo.MAX_SPEED)


func _sync_scene_speed() -> void:
	if scenes.is_empty() or not scenes.has("project"):
		return
	var ss: float = snappedf(_scene_target(float(scenes["project"].get("voice_speed", 1.0))), 0.01)
	if absf(ss - 1.0) < 0.001:
		scenes["project"].erase("scene_speed")
	else:
		scenes["project"]["scene_speed"] = ss


func _build_tempo_controls(vo: Control) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	var lb: Label = Label.new()
	lb.text = "Tốc độ mục tiêu"
	row.add_child(lb)
	ui_wpm = SpinBox.new()
	ui_wpm.min_value = 0
	ui_wpm.max_value = 400
	ui_wpm.step = 5
	ui_wpm.value = 0
	ui_wpm.suffix = "từ/phút"
	ui_wpm.custom_minimum_size = Vector2(150, 0)
	ui_wpm.tooltip_text = "Nhập số từ mỗi phút muốn đạt (vd 180 = kể nhanh, 220–250 = rất nhanh). 0 = tắt, dùng thanh Tốc độ.\nTool đo tốc độ giọng thật rồi tự chỉnh thanh Tốc độ (0.70×–1.60×)."
	row.add_child(ui_wpm)
	vo.add_child(row)
	_wpm_timer = Timer.new()
	_wpm_timer.one_shot = true
	_wpm_timer.wait_time = 0.6
	_wpm_timer.timeout.connect(func() -> void: _apply_target_wpm(int(ui_wpm.value)))
	add_child(_wpm_timer)
	ui_wpm.value_changed.connect(func(_v: float) -> void:
		if not _speed_sync:
			_wpm_timer.start())
	ui_wpm_lbl = Label.new()
	ui_wpm_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui_wpm_lbl.add_theme_font_size_override("font_size", 12)
	ui_wpm_lbl.text = "Tốc độ hiện tại: — từ/phút"
	vo.add_child(ui_wpm_lbl)
	ui_scene_follow = CheckBox.new()
	ui_scene_follow.text = "Tăng tốc cả nhịp cảnh theo giọng"
	ui_scene_follow.tooltip_text = "Bật: khoảng nghỉ giữa câu, giữ hình cuối shot, shot không lời và nhịp cắt máy cũng nhanh/chậm theo tốc độ giọng."
	ui_scene_follow.button_pressed = true
	ui_scene_follow.toggled.connect(func(_on: bool) -> void:
		if _speed_sync or scenes.is_empty():
			return
		_sync_scene_speed()
		if not workflow_busy and render_pid <= 0:
			_retime()
			_tempo_label())
	vo.add_child(ui_scene_follow)


## Tu/phut cua giong goc o toc do goc (do that neu co giong, uoc luong neu chua)
func _base_wpm() -> Dictionary:
	var words: Dictionary = VoiceTempo.word_counts(scenes)
	if not voice.is_empty():
		var cur_f: float = float(voice.get("tempo", 1.0))
		return {"wpm": VoiceTempo.wpm(words, voice.get("durations", {})) / maxf(0.1, cur_f), "speed": float(voice_base.get("speed", 1.0)), "real": true}
	var est: Dictionary = {}
	for sc: Dictionary in scenes.get("scenes", []):
		for sh: Dictionary in sc.get("shots", []):
			for ln: Dictionary in sh.get("lines", []):
				est[str(ln["line_id"])] = Timeline.estimate_duration(str(ln["text"]), 1.0)
	return {"wpm": VoiceTempo.wpm(words, est), "speed": 1.0, "real": false}


func _apply_target_wpm(target: int) -> void:
	if scenes.is_empty():
		return
	if not scenes.has("project"):
		scenes["project"] = {}
	if target <= 0:
		scenes["project"].erase("target_wpm")
		_tempo_label()
		return
	scenes["project"]["target_wpm"] = target
	var b: Dictionary = _base_wpm()
	var r: Dictionary = VoiceTempo.speed_for_target(float(target), float(b["wpm"]), float(b["speed"]))
	_speed_sync = true
	ui_speed.value = float(r["speed"])
	_speed_sync = false
	_set_voice_speed(float(r["speed"]))
	_tempo_label("⚠ Đã chạm giới hạn %.2f×–%.2f×, chưa đạt đúng %d từ/phút." % [VoiceTempo.MIN_SPEED, VoiceTempo.MAX_SPEED, target] if bool(r["clamped"]) else "")


func _tempo_label(extra: String = "") -> void:
	if ui_wpm_lbl == null or scenes.is_empty():
		return
	var words: Dictionary = VoiceTempo.word_counts(scenes)
	var now: float = 0.0
	var how: String = "ước lượng, chưa có giọng"
	if not voice.is_empty():
		now = VoiceTempo.wpm(words, voice.get("durations", {}))
		how = "đo từ giọng thật"
	else:
		var b: Dictionary = _base_wpm()
		now = float(b["wpm"]) * float(scenes.get("project", {}).get("voice_speed", 1.0))
	var t0: String = "Tốc độ hiện tại: %d từ/phút (%s) · nhịp cảnh %.2f× · phim dài %s" % [roundi(now), how, Timeline.scene_speed(scenes), _fmt(player.total()) if player != null else "—"]
	if _tempo_busy:
		t0 = "Đang chỉnh tốc độ giọng…"
	ui_wpm_lbl.text = t0 + ("\n" + extra if extra != "" else "")


func _retime() -> void:
	player.setup(registry, baker, exprs, scenes, camera, hooks, voice)
	_after_change()


## Co gian giong goc theo he so f (chay nen, khong do giao dien). Goi lien tuc thi chi lam lan cuoi.
func _tempo_start(f: float) -> void:
	if voice_base.is_empty():
		return
	f = snappedf(f, 0.001)
	if _tempo_busy:
		_tempo_pending = f
		return
	var files: Dictionary = voice_base["files"]
	if absf(f - 1.0) < 0.005:
		_apply_voice(files, str(voice_base["source"]), [], true, 1.0, voice_base.get("decoded", {}))
		_tempo_ok = true
		tempo_done.emit()
		return
	var ff: String = load("res://scripts/render/render_job.gd").find_ffmpeg()
	if ff == "":
		_tempo_ok = false
		ui_voice.text = "✖ Cần FFmpeg để đổi tốc độ giọng. Bấm nút \"Cài FFmpeg\" rồi chỉnh lại."
		tempo_done.emit()
		return
	_tempo_busy = true
	_tempo_job += 1
	var job: int = _tempo_job
	var out: String = _data_dir("cache").path_join("voice_tempo").path_join(VoiceTempo.cache_key(files, f))
	ui_voice.text = "Đang chỉnh tốc độ giọng %.2f× (%d câu, giữ nguyên cao độ)…" % [f, files.size()]
	_tempo_label()
	_tempo_thread = Thread.new()
	_tempo_thread.start(func() -> void:
		var r: Dictionary = VoiceTempo.stretch(ff, files, f, out)
		# RC30: giai ma WAV ngay o luong nen (truoc day lam tren luong giao dien -> giat)
		var dec: Dictionary = {}
		if bool(r["ok"]):
			for lid2: Variant in (r["files"] as Dictionary).keys():
				dec[lid2] = WavIO.load_audio(str(r["files"][lid2]))
		r["decoded"] = dec
		call_deferred("_tempo_finish", job, f, r))


func _tempo_finish(job: int, f: float, r: Dictionary) -> void:
	if _tempo_thread != null:
		_tempo_thread.wait_to_finish()
		_tempo_thread = null
	_tempo_busy = false
	if _tempo_pending > 0.0:
		var nf: float = _tempo_pending
		_tempo_pending = -1.0
		_tempo_start(nf)
		return
	if job != _tempo_job or voice_base.is_empty():
		tempo_done.emit()
		return
	_tempo_ok = bool(r["ok"])
	if _tempo_ok:
		_apply_voice(r["files"], str(voice_base["source"]), [], true, f, r.get("decoded", {}))
	else:
		ui_voice.text = "✖ Không đổi được tốc độ giọng: " + "; ".join((r["errors"] as Array).slice(0, 3))
	tempo_done.emit()


## Cho xong viec doi toc do (dung truoc khi render)
func _tempo_wait() -> bool:
	while _tempo_busy:
		await tempo_done
	return _tempo_ok


func _set_auto_acting(on: bool) -> void:
	if scenes.is_empty():
		return
	if not scenes.has("director"):
		scenes["director"] = {}
	scenes["director"]["auto_acting"] = on
	player.setup(registry, baker, exprs, scenes, camera, hooks, voice)
	_after_change()


func _tts_generate() -> bool:
	if not bool(Edition.rules(str(edition["edition"]))["voice_api"]):
		ui_voice.text = "✖ Kết nối tool giọng là tính năng BẢN PRO. Bản Free: tải file MP3/WAV + SRT có sẵn."
		return false
	if scenes.is_empty():
		return false
	if adapter.busy:
		adapter.cancel()
		ui_voice.text = "Giọng: đang hủy…"
		return false
	ui_voice.text = "Giọng: kiểm tra TTS Studio VIP (%s)…" % adapter.base_url
	var h: Dictionary = await adapter.health_check()
	if workflow_cancelled and workflow_busy:
		ui_voice.text = "Đã hủy tạo giọng."
		return false
	if not bool(h["ok"]):
		ui_voice.text = "✖ " + str(h["message"]) + "\n(Có thể dùng nút \"Giọng từ thư mục…\" với file WAV tự làm.)"
		return false
	var jobs: Array = VoiceAdapter.build_jobs(registry, scenes, voice_map)
	var nokey: Array[String] = []
	for jb: Dictionary in jobs:
		if str(jb["voice"]) == "":
			nokey.append("%s (%s)" % [jb["line_id"], jb["speaker"]])
	if not nokey.is_empty():
		ui_voice.text = "✖ Chưa gán giọng cho: " + ", ".join(nokey.slice(0, 6)) + " — bấm \"Gán giọng…\""
		return false
	ui_voice.text = "Giọng: %s%s · bắt đầu %d câu (bấm lại để hủy)" % [h["message"], "" if bool(h["licensed"]) else " · CHƯA KÍCH HOẠT KEY", jobs.size()]
	var res: Array = await adapter.synthesize(jobs)
	var files: Dictionary = {}
	var errs: Array[String] = []
	for r: Dictionary in res:
		if str(r.get("error", "")) == "":
			files[r["line_id"]] = r["file"]
		else:
			errs.append("%s: %s" % [r["line_id"], r["error"]])
	_apply_voice(files, "TTS Studio VIP", errs)
	return errs.is_empty() and _voice_complete()


func _folder_voice(dir: String) -> void:
	if scenes.is_empty():
		return
	var jobs: Array = VoiceAdapter.build_jobs(registry, scenes, voice_map)
	var found: Dictionary = VoiceAdapter.find_drop_files(dir, jobs)
	if found.is_empty():
		var csv: String = VoiceAdapter.write_lines_csv(dir, jobs)
		ui_voice.text = "Thư mục chưa có file giọng. Đã ghi danh sách %d câu: %s\nĐặt <line_id>.wav (vd L0001.wav) vào thư mục rồi bấm lại." % [jobs.size(), csv]
		return
	var missing: Array[String] = []
	for jb: Dictionary in jobs:
		if not found.has(jb["line_id"]):
			missing.append(str(jb["line_id"]))
	_apply_voice(found, "thư mục " + dir.get_file(), ["thiếu file: " + ", ".join(missing.slice(0, 10))] if not missing.is_empty() else [])


## files: line_id -> duong dan WAV/MP3. Do dai that -> dong bo lai timeline, khau hinh theo do lon audio.
func _apply_voice(files: Dictionary, source: String, errs: Array, tempo_copy: bool = false, tempo: float = 1.0, decoded: Dictionary = {}) -> void:
	_stop_audio()
	if not tempo_copy:
		# RC28: bo giong moi = goc de doi toc do. Giong tai len: 1.00x = dung toc do file. TTS: da doc o voice_speed hien tai.
		_tempo_job += 1
		_tempo_pending = -1.0
		voice_base = {}
		if not files.is_empty():
			var bsp: float = float(scenes.get("project", {}).get("voice_speed", 1.0)) if source == "TTS Studio VIP" else 1.0
			voice_base = {"files": files.duplicate(), "source": source, "speed": bsp}
			if source != "TTS Studio VIP" and scenes.has("project"):
				# giong tai len: thanh toc do ve 1.00x = dung toc do file goc
				scenes["project"]["voice_speed"] = 1.0
				if ui_speed != null:
					_speed_sync = true
					ui_speed.value = 1.0
					ui_speed_lbl.text = "Tốc độ giọng đọc: 1.00×"
					_speed_sync = false
				_sync_scene_speed()
	var durs: Dictionary = {}
	var aud: Dictionary = {}
	var bad: Array[String] = []
	var dec_all: Dictionary = {}
	for lid: String in files.keys():
		var a: Dictionary = decoded[lid] if decoded.has(lid) else WavIO.load_audio(str(files[lid]))   # RC30: da giai ma san o luong nen
		dec_all[lid] = a
		if bool(a.get("ok", false)):
			durs[lid] = snappedf(float(a["duration"]), 0.001)
			aud[lid] = {"stream": a["stream"], "env": a["env"], "env_fps": a["env_fps"], "samples": a.get("samples", PackedFloat32Array()), "rate": int(a.get("rate", 22050))}
		else:
			bad.append("%s: %s" % [lid, a.get("error", "?")])
	voice = {"durations": durs, "audio": aud, "source": source, "files": files.duplicate(), "tempo": tempo} if not durs.is_empty() else {}
	if not tempo_copy and not voice_base.is_empty():
		voice_base["decoded"] = dec_all     # RC30: quay ve 1.00x khong phai giai ma lai
	player.setup(registry, baker, exprs, scenes, camera, hooks, voice)
	if not tempo_copy:
		t = 0.0
	_after_change()
	var n_all: int = player.tl.get("lines", []).size()
	if voice.is_empty():
		ui_voice.text = "Giọng: chưa có (đang dùng thời lượng ước lượng)" + ("\n✖ " + "\n✖ ".join(errs + bad) if not (errs + bad).is_empty() else "")
	else:
		ui_voice.text = "Giọng: %d/%d câu từ %s · phim dài %s theo giọng thật%s" % [durs.size(), n_all, source, _fmt(player.total()),
			("\n✖ " + "\n✖ ".join((errs + bad).slice(0, 8))) if not (errs + bad).is_empty() else ""]
	if ov_badge != null:
		ov_badge.text = "XEM TRƯỚC · CÓ TIẾNG (%d/%d CÂU)" % [durs.size(), n_all] if not voice.is_empty() else "XEM TRƯỚC · THỜI LƯỢNG ƯỚC LƯỢNG · CHƯA CÓ TIẾNG"
	if tempo_copy and not voice.is_empty() and absf(tempo - 1.0) > 0.005:
		ui_voice.text += "\n✔ Đã đổi tốc độ giọng %.2f× (giữ nguyên cao độ)" % tempo
	_tempo_label()
	# RC28: co toc do muc tieu -> tu chinh theo giong vua nap
	if not tempo_copy and not voice_base.is_empty() and int(scenes.get("project", {}).get("target_wpm", 0)) > 0:
		_apply_target_wpm(int(scenes["project"]["target_wpm"]))


## V0.13: lap ke hoach am thanh (nhac, am nen, tieng dong, hieu ung) theo timeline hien tai
func _build_audio() -> void:
	if director == null or scenes.is_empty():
		return
	var vp: Dictionary = {}
	for lid: String in voice.get("audio", {}).keys():
		var a: Dictionary = voice["audio"][lid]
		if (a.get("samples", PackedFloat32Array()) as PackedFloat32Array).size() > 0:
			vp[lid] = {"samples": a["samples"], "rate": a["rate"], "stream": a["stream"]}
	director.build(player, registry, vp)
	if ui_report != null:
		var miss: Array[String] = director.missing_files()
		ui_report.text += director.summary() + "\n"
		if not miss.is_empty():
			ui_report.text += "[A] Thiếu file âm thanh: " + ", ".join(miss.slice(0, 8)) + "\n"


## V0.14: xuat video o tien trinh Godot rieng (cua so nho hien tien do). Bam lan nua = dung.
func render_job_dict(quality: String, subs: bool) -> Dictionary:
	var RJ: GDScript = load("res://scripts/render/render_job.gd")
	var title: String = str(scenes.get("project", {}).get("title", loaded_name.get_basename()))
	var out: String = RJ.default_out_dir(title)
	var j: Dictionary = {"scenes_file": out.path_join("scenes_render.json"), "out_dir": out, "quality": quality, "fps": 30 if quality == "fast" else 60, "subtitles": subs,
		"voice_files": voice.get("files", {}), "scene_clips": true, "stems": true,
		"overlays": ui_overlay_render.button_pressed if ui_overlay_render != null else true,
		"watermark": bool(Edition.rules(str(edition["edition"]))["watermark"]), "vertical": vertical, "edition": str(edition["edition"])}
	if vertical:
		j["width"] = 720 if quality == "fast" else 1080
		j["height"] = 1280 if quality == "fast" else 1920
	return j


func start_render() -> void:
	if render_pid > 0 and OS.is_process_running(render_pid):
		OS.kill(render_pid)
		render_pid = -1
		ui_render.text = "Đã dừng render. Bấm Chạy lại để tiếp tục (cảnh đã xong có thể dùng cache)."
		ui_render_btn.text = "▶ CHẠY SẢN XUẤT" if studio_preview else "🎬 Xuất video MP4"
		_unlock_workflow()
		return
	if scenes.is_empty():
		return
	if adapter.busy:
		ui_render.text = "Hãy đợi tạo voice hoàn tất."
		return
	# RC24: edition rules (quality, length, daily quota) are checked before anything is written
	var qname: String = ["fast", "cinematic", "ultra"][ui_quality.get_item_id(ui_quality.selected)]
	var chk: Dictionary = Edition.can_render(root_dir(), str(edition["edition"]), vertical, clip_duration(), qname)
	if not bool(chk["ok"]):
		ui_render.text = "✖ " + str(chk["reason"])
		return
	render_counted = false
	if not bool(Edition.rules(str(edition["edition"]))["text_templates"]) and scenes.has("project"):
		scenes["project"]["text_style"] = "mac_dinh"
	var job: Dictionary = render_job_dict(qname, ui_subs.button_pressed)
	render_out = str(job["out_dir"])
	DirAccess.make_dir_recursive_absolute(render_out)
	var f: FileAccess = FileAccess.open(str(job["scenes_file"]), FileAccess.WRITE)
	if f == null:
		ui_render.text = "✖ Không ghi được file cảnh. Kiểm tra quyền ghi ổ đĩa."
		return
	var out_scenes: Dictionary = scenes
	var cr: Array = clip_range()
	if not cr.is_empty():
		out_scenes = scenes.duplicate(true)
		out_scenes["scenes"] = (scenes["scenes"] as Array).slice(int(cr[0]), int(cr[1]) + 1).duplicate(true)
		out_scenes["project"]["title"] = "%s (Short %d-%d)" % [str(scenes.get("project", {}).get("title", "")), int(cr[0]) + 1, int(cr[1]) + 1]
	f.store_string(JSON.stringify(out_scenes, " "))
	f.close()
	var jp: String = render_out.path_join("render_job.json")
	var f2: FileAccess = FileAccess.open(jp, FileAccess.WRITE)
	if f2 == null:
		ui_render.text = "✖ Không ghi được render job."
		return
	f2.store_string(JSON.stringify(job, " "))
	f2.close()
	DirAccess.remove_absolute(render_out.path_join("render_progress.json"))
	playing = false
	# RC27: the customer .exe carries the project inside itself (no --path)
	var rargs: PackedStringArray = PackedStringArray(["--", "--render=" + jp]) if OS.has_feature("template") else PackedStringArray(["--path", ProjectSettings.globalize_path("res://"), "--", "--render=" + jp])
	render_pid = OS.create_process(OS.get_executable_path(), rargs)
	if render_pid <= 0:
		ui_render.text = "✖ Không mở được tiến trình render."
		return
	ui_render_btn.text = "■ Dừng render"
	ui_render.text = "Đang khởi động render (%s)…" % str(job["quality"]).to_upper()


func _poll_render() -> void:
	var pr: Variant = read_json(render_out.path_join("render_progress.json"))
	var running: bool = OS.is_process_running(render_pid)
	if pr is Dictionary and (pr as Dictionary).has("state"):
		var d: Dictionary = pr
		if is_instance_valid(workflow_progress):
			workflow_progress.max_value = maxf(1.0, float(d.get("frames", 0)))
			workflow_progress.value = float(d.get("frame", 0))
		match str(d["state"]):
			"video":
				ui_render.text = "Render: %s · %.1f khung/giây · còn ~%s" % [d.get("message", ""), float(d.get("fps_render", 0)), _fmt(float(d.get("eta_s", 0)))]
			"done":
				if is_instance_valid(workflow_progress): workflow_progress.value = workflow_progress.max_value
				if not render_counted:
					render_counted = true
					Edition.count_render(root_dir(), vertical)
				var u: Dictionary = Edition.usage_today(root_dir())
				var rr: Dictionary = Edition.rules(str(edition["edition"]))
				var quota: String = "" if int(rr["landscape_per_day"]) < 0 else "\nHôm nay: %d/%d video ngang · %d/%d video dọc" % [int(u["landscape"]), int(rr["landscape_per_day"]), int(u["short"]), int(rr["short_per_day"])]
				ui_render.text = "✔ Xong: %s\n(bộ mã hóa %s · bấm 📂 để mở thư mục)%s" % [str(d.get("final", "")), str(d.get("encoder", "")), quota]
			"error":
				ui_render.text = "✖ " + str(d.get("message", "lỗi"))
			_:
				ui_render.text = "Render: " + str(d.get("message", ""))
	if not running:
		render_pid = -1
		ui_render_btn.text = "▶ CHẠY SẢN XUẤT" if studio_preview else "🎬 Xuất video MP4"
		_unlock_workflow()


## V0.13: xuat tung track am thanh (WAV) + ban tron stereo vao output/<ten phim>_audio/
func export_audio() -> String:
	if scenes.is_empty() or director == null:
		return ""
	var title: String = str(scenes.get("project", {}).get("title", "phim")).to_lower().replace(" ", "_")
	var dir: String = root_dir().path_join("output").path_join(title + "_audio")
	var res: Dictionary = director.render_stems(dir)
	return "Đã xuất %d file vào %s (đỉnh %.1f dBFS, không méo)" % [(res["files"] as Array).size(), dir, float(res["peak_db"])]


func _stop_audio() -> void:
	if audio_out != null and audio_out.playing:
		audio_out.stop()
	playing_line = ""


## Phat dung cau dang noi tai thoi diem t (tua / dung thi tat).
func _sync_audio() -> void:
	var aud: Dictionary = voice.get("audio", {})
	if not playing or aud.is_empty():
		_stop_audio()
		return
	var lid: String = ""
	var off: float = 0.0
	for l: Dictionary in player.tl.get("lines", []):
		if t >= float(l["start"]) and t < float(l["end"]) and aud.has(str(l["line_id"])):
			lid = str(l["line_id"])
			off = t - float(l["start"])
			break
	if lid == "":
		_stop_audio()
		return
	if lid != playing_line or not audio_out.playing:
		audio_out.stream = aud[lid]["stream"]
		var voice_db: float = float(director.voice_gains.get(lid, 0.0)) if director != null else 0.0
		audio_out.volume_db = voice_db
		audio_out.play(off)
		playing_line = lid


func _open_voice_map() -> void:
	if workflow_busy or render_pid > 0 or scenes.is_empty():
		return
	if studio_preview and not workflow_json_ok:
		ui_voice.text = "Chọn JSON trước khi gán giọng từng vai."
		return
	for ch: Node in ui_vmap.get_children():
		if ch is VBoxContainer:
			ch.queue_free()
	var box: VBoxContainer = VBoxContainer.new()
	ui_vmap.add_child(box)
	var info: Label = Label.new()
	info.text = "Đang lấy danh sách giọng từ TTS Studio VIP…"
	box.add_child(info)
	ui_vmap.popup_centered(Vector2i(640, 420))
	var voices: Array = []
	var h: Dictionary = await adapter.health_check()
	if bool(h["ok"]):
		voices = await adapter.list_voices()
	info.text = ("%d giọng từ %s. Chọn giọng cho từng vai rồi bấm Lưu." % [voices.size(), h["message"]]) if not voices.is_empty() else ("Không lấy được danh sách giọng (%s). Mở TTS Studio VIP rồi bấm lại." % h["message"])
	var used: Array[String] = []
	var vn: String = str(scenes.get("narrator", {}).get("voice", ""))
	if vn != "":
		used.append(vn)
	for c: Dictionary in scenes.get("cast", []):
		if str(c.get("voice", "")) != "" and not used.has(str(c["voice"])):
			used.append(str(c["voice"]))
	var pickers: Dictionary = {}
	for vid: String in used:
		var row: HBoxContainer = HBoxContainer.new()
		box.add_child(row)
		var lb: Label = Label.new()
		lb.text = "%s (%s)" % [vid, str(registry.get_asset(vid).get("name", {}).get("vi", ""))]
		lb.custom_minimum_size = Vector2(240, 0)
		row.add_child(lb)
		var ob: OptionButton = OptionButton.new()
		ob.custom_minimum_size = Vector2(340, 0)
		var dflt: String = str(registry.get_asset(vid).get("adapter_voice_key", ""))
		ob.add_item("(mặc định) " + dflt)
		ob.set_item_metadata(0, "")
		var cur: String = str(voice_map.get(vid, ""))
		for i: int in range(voices.size()):
			ob.add_item(str(voices[i]["id"]))
			ob.set_item_metadata(i + 1, str(voices[i]["id"]))
			if str(voices[i]["id"]) == cur:
				ob.select(i + 1)
		row.add_child(ob)
		pickers[vid] = ob
	for cn: Dictionary in ui_vmap.confirmed.get_connections():
		ui_vmap.confirmed.disconnect(cn["callable"])
	ui_vmap.confirmed.connect(func() -> void:
		for vid2: String in pickers.keys():
			var sel: String = str((pickers[vid2] as OptionButton).get_selected_metadata())
			if sel == "":
				voice_map.erase(vid2)
			else:
				voice_map[vid2] = sel
		var pth: String = _voice_map_path()
		DirAccess.make_dir_recursive_absolute(pth.get_base_dir())
		var f: FileAccess = FileAccess.open(pth, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(voice_map, "  "))
			f.close()
		ui_voice.text = "Đã lưu gán giọng: " + pth)


## Chuyen file V0.3; ghi <ten>.scenes.json canh file goc (khong ghi de file goc) roi mo len.
func convert_file(path: String) -> String:
	var d: Variant = read_json(path)
	if not (d is Dictionary) or (d as Dictionary).has("__parse_error") or not (d as Dictionary).has("schema_version"):
		ui_report.text = "Không phải file Scene V0.3 hợp lệ (cần trường schema_version): " + path
		return ""
	var res: Dictionary = Converter.convert(d, registry)
	var outp: String = path.get_basename() + ".scenes.json"
	var f: FileAccess = FileAccess.open(outp, FileAccess.WRITE)
	if f == null:
		outp = OS.get_user_data_dir().path_join(path.get_file().get_basename() + ".scenes.json")
		f = FileAccess.open(outp, FileAccess.WRITE)
	f.store_string(JSON.stringify(res["scenes"], "  ", false))
	f.close()
	var n: int = load_scenes(res["scenes"], outp.get_file())
	ui_report.text = "ĐÃ CHUYỂN: %s\n→ %s\nGHI CHÚ CHUYỂN ĐỔI:\n- %s\n\n%s" % [path.get_file(), outp, "\n- ".join(res["notes"]), ui_report.text]
	return outp if n == 0 else ""


# ================================================================ V0.18 nhap goi tai nguyen
func _user_packs() -> String:
	var r: String = root_dir()
	return (r.path_join("user_assets") if r != "" else OS.get_user_data_dir().path_join("user_assets")).path_join("packs")


## RC04: staged install, append only; live registry reload. No executable payload.
func _asset_message(msg: String) -> void:
	ui_report.text = msg
	if is_instance_valid(asset_status): asset_status.text = msg.left(500)


func _copy_sample(path: String) -> int:
	var data: PackedByteArray = FileAccess.get_file_as_bytes("res://samples/asset_templates/BLOCKSTORY_ASSET_SAMPLE.zip")
	if data.is_empty(): return ERR_FILE_NOT_FOUND
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null: return FileAccess.get_open_error()
	f.store_buffer(data)
	f.close()
	return OK


func _download_asset_template() -> void:
	if asset_busy or workflow_busy or render_pid > 0: return
	var folder: String = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if not DirAccess.dir_exists_absolute(folder): folder = _data_dir("exports")
	var path: String = folder.path_join("BLOCKSTORY_ASSET_SAMPLE.zip")
	if FileAccess.file_exists(path):
		path = folder.path_join("BLOCKSTORY_ASSET_SAMPLE_%s.zip" % str(Time.get_ticks_usec()))
	if _copy_sample(path) == OK:
		_asset_message("Đã lưu gói mẫu: " + path)
		OS.shell_open(folder)
	else:
		_asset_message("Không lưu được gói mẫu. Kiểm tra quyền ghi.")


func _install_asset_zip(path: String) -> void:
	if asset_busy or workflow_busy or render_pid > 0 or adapter.busy: return
	asset_busy = true
	_asset_message("Đang đọc và kiểm tra ZIP…")
	await get_tree().process_frame
	var staging: String = _data_dir("cache").path_join("addon_in_" + str(Time.get_ticks_usec()))
	var unpack: Dictionary = AddonZip.extract(path, staging)
	if bool(unpack.get("ok", false)):
		_install_asset_checked(str(unpack["dir"]))
	else:
		_asset_message("✖ ZIP: " + str(unpack.get("error", "Không hợp lệ")))
	load("res://scripts/assets/asset_pack.gd")._rm_tree(staging)
	asset_busy = false


## RC19: retarget humanoid clips into a new user pack (never overwrites), then reload the registry.
func import_clips(files: PackedStringArray) -> String:
	var RL: GDScript = load("res://scripts/engines/retarget_lib.gd")
	var arr: Array = []
	for f: String in files:
		arr.append(f)
	var prefix: String = files[0].get_file().get_basename() if not files.is_empty() else "clip"
	var root_packs: String = _user_packs()
	var try_prefix: String = prefix
	var n: int = 2
	while DirAccess.dir_exists_absolute(root_packs.path_join("clips_" + RL.slug(try_prefix))):
		try_prefix = "%s_%d" % [prefix, n]
		n += 1
	var host_n: Node3D = Node3D.new()
	add_child(host_n)
	var res: Dictionary = RL.import_clips(arr, root_packs, try_prefix, host_n)
	host_n.queue_free()
	var msg: String
	if bool(res.get("ok", false)):
		registry.load_pack(str(res["pack_dir"]).path_join("pack.json"))
		msg = "Đã nhập %d clip hoạt hình: %s" % [(res["actions"] as Array).size(), ", ".join((res["actions"] as Array).slice(0, 6))]
	else:
		msg = "Không nhập được clip: " + str(res.get("error", ""))
	for sk: Dictionary in res.get("skipped", []):
		msg += "\nBỏ qua %s: %s" % [sk["file"], sk["reason"]]
	if ui_report != null:
		ui_report.text += msg + "\n"
	return msg


func install_asset_pack(dir_path: String) -> String:
	if asset_busy or workflow_busy or render_pid > 0 or adapter.busy: return "Đang xử lý công việc khác."
	asset_busy = true
	_asset_message("Đang kiểm tra gói…")
	await get_tree().process_frame
	_install_asset_checked(dir_path)
	asset_busy = false
	return ui_report.text


func _install_asset_checked(dir_path: String) -> void:
	var AP: GDScript = load("res://scripts/assets/asset_pack.gd")
	var BB: GDScript = load("res://scripts/assets/blender_bridge.gd")
	var safe: Dictionary = AddonZip.check_folder(dir_path)
	if not bool(safe.get("ok", false)):
		_asset_message("✖ " + str(safe.get("error", "Gói không hợp lệ")))
		return
	var manifest: Variant = read_json(dir_path.path_join("asset_pack.json"))
	var schema: Variant = read_json("res://schemas/asset_pack.schema.json")
	if not (manifest is Dictionary) or not (schema is Dictionary):
		_asset_message("✖ Không đọc được manifest/schema.")
		return
	var schema_errors: Array = load("res://scripts/scene/schema_check.gd").new(schema).validate(manifest)
	if not schema_errors.is_empty():
		_asset_message("✖ Manifest sai schema: " + JSON.stringify(schema_errors))
		return
	var ap: RefCounted = AP.new()
	var bb: RefCounted = BB.new(root_dir())
	var ck: Dictionary = ap.call("check", dir_path, registry.assets.keys(), bb.call("available"))
	if not ap.call("errors").is_empty() or not ck.has("manifest"):
		_asset_message("✖ Gói không hợp lệ; chưa cài.\n" + str(ap.call("report_text")))
		return
	var pid: String = str(ck["manifest"]["pack"]["pack_id"])
	var destination: String = _user_packs().path_join(pid)
	if DirAccess.dir_exists_absolute(destination) or registry.packs.has("usr_" + pid):
		_asset_message("✖ Pack ID đã có. Đổi pack_id và ID tài nguyên mới; không ghi đè gói cũ.")
		return
	var temp_root: String = _data_dir("cache").path_join("addon_stage_" + str(Time.get_ticks_usec()))
	var res: Dictionary = ap.call("install", dir_path, temp_root, registry, bb)
	if not bool(res.get("ok", false)):
		AP._rm_tree(temp_root)
		_asset_message("✖ Cài thử thất bại; thư viện cũ không đổi.\n" + str(res.get("report", "")))
		return
	var staged: String = str(res["dest"])
	var probe: RefCounted = load("res://scripts/core/registry.gd").new()
	probe.load_pack(staged.path_join("pack.json"))
	if not probe.issues.is_empty() or probe.assets.size() != int(res["count"]):
		AP._rm_tree(temp_root)
		_asset_message("✖ Registry của gói chưa đạt: " + str(probe.issues))
		return
	# Verify that the importer can actually instantiate each staged GLB, not just parse JSON.
	var glb: GDScript = load("res://scripts/assets/glb_runtime.gd")
	var lifecycle: GDScript = load("res://scripts/core/node_lifecycle.gd")
	for aid: String in res["ids"]:
		var asset: Dictionary = probe.get_asset(aid)
		var node: Node3D = glb.load_scene(glb.asset_path(asset))
		if node == null:
			glb.clear_cache()
			AP._rm_tree(temp_root)
			_asset_message("✖ Không dựng được GLB " + aid + "; chưa cài gói.")
			return
		lifecycle.free_tree(node)
	glb.clear_cache()
	if DirAccess.make_dir_recursive_absolute(_user_packs()) != OK or DirAccess.rename_absolute(staged, destination) != OK:
		AP._rm_tree(temp_root)
		_asset_message("✖ Không chuyển được gói vào thư viện. Kiểm tra quyền ghi.")
		return
	AP._rm_tree(temp_root)
	registry.load_pack(destination.path_join("pack.json"))
	if asset_refresh.is_valid(): asset_refresh.call()
	if hooks.has("refresh_characters"): (hooks["refresh_characters"] as Callable).call()
	_asset_message("✔ Đã thêm %d tài nguyên · Tổng %d ID. Dùng ngay trong JSON.\n%s" % [int(res["count"]), registry.assets.size(), ", ".join(res["ids"])])


# ================================================================ V1.0 giong 1 file + SRT, Chatbot Kit, CapCut
func _data_dir(sub: String) -> String:
	var r: String = root_dir()
	var d: String = (r if r != "" else OS.get_user_data_dir()).path_join(sub)
	DirAccess.make_dir_recursive_absolute(d)
	return d


func import_voice_srt(fs: PackedStringArray, production: bool = false) -> String:
	var audio: String = ""
	var srt: String = ""
	for f: String in fs:
		if f.to_lower().ends_with(".srt"):
			srt = f
		elif f.to_lower().ends_with(".wav") or f.to_lower().ends_with(".mp3"):
			audio = f
	if audio != "" and srt == "" and FileAccess.file_exists(audio.get_basename() + ".srt"):
		srt = audio.get_basename() + ".srt"
	if (workflow_busy and not production) or render_pid > 0:
		return "Đang sản xuất; chưa thể đổi giọng."
	if scenes.is_empty() or audio == "" or srt == "":
		ui_voice.text = "✖ Cần mở phim và chọn 1 file WAV/MP3 + 1 file SRT (hoặc SRT cùng tên với file giọng)."
		return ui_voice.text
	var jobs: Array = VoiceAdapter.build_jobs(registry, scenes, voice_map)
	var cues: Array = VoiceImport.parse_srt(FileAccess.get_file_as_string(srt))
	var al: Dictionary = VoiceImport.align_exact(cues, jobs) if production else VoiceImport.align(cues, jobs)
	if not bool(al["ok"]):
		ui_voice.text = "✖ SRT không khớp câu thoại: " + str(al["error"])
		return ui_voice.text
	var out: String = _data_dir("cache").path_join("voice_import").path_join(Time.get_datetime_string_from_system().replace(":", "").replace("-", ""))
	out += "_" + str(Time.get_ticks_usec())
	var sp: Dictionary = VoiceImport.split(audio, al["segs"], out, production)
	if not bool(sp["ok"]):
		ui_voice.text = "✖ " + str(sp["error"])
		return ui_voice.text
	_folder_voice(out)
	ui_voice.text += "\n(Đã cắt %d câu từ %s theo %s, kiểu ghép %s)" % [(sp["files"] as Dictionary).size(), audio.get_file(), srt.get_file(), al.get("mode", "")]
	return ui_voice.text


func export_chatbot_kit() -> String:
	var out: String = _data_dir("exports").path_join("chatbot_kit_" + Time.get_datetime_string_from_system().replace(":", "").replace("-", "") + "_" + str(Time.get_ticks_usec()))
	var r: Dictionary = KitExport.export_kit(registry, out, "1.0.0-rc18c-motion-contact")
	if not bool(r.get("ok", false)):
		ui_report.text = "Không xuất được inventory: " + str(r.get("error", "kiểm tra quyền ghi"))
		return ""
	var missing: Array = []
	var re: RegEx = RegEx.create_from_string("'([^']+)'")
	for issue: Dictionary in issues:
		if str(issue.get("code", "")) == "E010":
			var m: RegExMatch = re.search(str(issue.get("msg", "")))
			if m != null and not registry.assets.has(m.get_string(1)):
				missing.append({"id": m.get_string(1), "where": issue.get("where", ""), "message": issue.get("msg", "")})
	var missing_file: FileAccess = FileAccess.open(out.path_join("missing_assets.json"), FileAccess.WRITE)
	if missing_file != null:
		missing_file.store_string(JSON.stringify({"scope": "last Scene JSON validation", "scene_file": loaded_name, "missing": missing}, "  "))
		missing_file.close()
	else:
		_asset_message("✖ Không ghi được missing_assets.json. Inventory gốc đã xuất tại " + out)
		return out
	var sample_result: int = _copy_sample(out.path_join("BLOCKSTORY_ASSET_SAMPLE.zip"))
	if is_instance_valid(asset_status):
		asset_status.text = "Đã xuất %d ID · %d tham chiếu thiếu trong JSON gần nhất. %s" % [int(r["count"]), missing.size(), "Có ZIP mẫu." if sample_result == OK else "Không sao chép được ZIP mẫu."]
	ui_report.text = "✔ Chatbot Kit: %d tài nguyên · %s\n%s" % [int(r["count"]), out, ", ".join(r["files"])]
	OS.shell_open(out)
	return out


func _capcut_tpl_path() -> String:
	return _data_dir("config").path_join("capcut_template").path_join("template.json")


func learn_capcut(d: String) -> void:
	var r: Dictionary = CapCut.learn(d)
	if not bool(r["ok"]):
		ui_report.text = "✖ CapCut khuôn: " + str(r["error"])
		return
	var p: String = _capcut_tpl_path()
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
	f.store_string(JSON.stringify(r["template"]))
	f.close()
	ui_report.text = "✔ Đã học khuôn CapCut %s (%s) từ %s" % [r["template"]["app_version"], ", ".join((r["template"]["kinds"] as Dictionary).keys()), d.get_file()]


func export_capcut() -> String:
	if not bool(Edition.rules(str(edition["edition"]))["capcut"]):
		ui_report.text = "✖ Xuất dự án CapCut là tính năng BẢN PRO. Kích hoạt Pro trong mục Bản quyền."
		return ui_report.text
	if workflow_busy or (studio_preview and not workflow_json_ok):
		ui_report.text = "Chưa có dự án sản xuất hợp lệ hoặc đang tạo giọng."
		return ui_report.text
	if render_pid > 0:
		ui_report.text = "Hãy đợi render hoàn tất."
		return ui_report.text
	if render_out == "" or not FileAccess.file_exists(render_out.path_join("timeline.json")):
		ui_report.text = "✖ Hãy xuất video MP4 trước (CapCut dùng các cảnh + stem của lần xuất gần nhất)."
		return ui_report.text
	var progress: Variant = read_json(render_out.path_join("render_progress.json"))
	if not (progress is Dictionary) or str(progress.get("state", "")) != "done":
		ui_report.text = "✖ Chưa xác nhận render thành công; không xuất dữ liệu cũ."
		return ui_report.text
	# RC26.1: 1) drag-and-drop package (every CapCut version, also encrypted ones), 2) native draft when a template was learned
	var ff: String = str((load("res://scripts/render/render_job.gd") as GDScript).call("find_ffmpeg", ""))
	var log: PackedStringArray = PackedStringArray(["CAPCUT EXPORT RC26.1 " + Time.get_datetime_string_from_system(), "render: " + render_out])
	var pk: Dictionary = CapCut.export_package(render_out, _data_dir("exports").path_join("capcut"), ff)
	var msg: String = ""
	if bool(pk["ok"]):
		msg = "✔ Gói CapCut kéo-thả: %s\n   %d cảnh · %d file âm thanh · %s. Mở HUONG_DAN_CAPCUT.txt trong thư mục đó." % [pk["dir"], pk["video"], pk["audio"], "có phụ đề SRT" if pk["srt"] else "không có SRT"]
		OS.shell_open(str(pk["dir"]))
	else:
		msg = "✖ Gói CapCut: " + str(pk["error"])
	log.append("package: " + JSON.stringify(pk))
	var tpl: Variant = read_json(_capcut_tpl_path())
	if not (tpl is Dictionary) or not (tpl as Dictionary).has("kinds"):
		msg += "\n• Dự án CapCut tự mở (draft): chưa có khuôn. Muốn dùng: trong CapCut tạo dự án BLOCKSTORY_KHUON (1 video + 1 audio + 1 chữ), đóng CapCut, bấm \"CapCut: học khuôn…\". CapCut bản mới mã hóa dự án thì chỉ dùng được gói kéo-thả."
		log.append("draft: no template")
	elif CapCut.capcut_running():
		msg += "\n• Draft: chưa tạo vì CapCut đang mở. Đóng hẳn CapCut (cả biểu tượng ở khay hệ thống) rồi bấm lại."
		log.append("draft: capcut running")
	else:
		var pd: String = CapCut.projects_dir()
		var r: Dictionary = CapCut.export(render_out, tpl, pd if pd != "" else _data_dir("exports").path_join("capcut"))
		log.append("draft: " + JSON.stringify(r))
		if bool(r["ok"]):
			if ff != "" and DirAccess.dir_exists_absolute(str(r["dir"])):
				for f: String in DirAccess.get_files_at(str(r["media"])):
					if f.ends_with(".mp4"):
						OS.execute(ff, ["-v", "error", "-y", "-ss", "0.5", "-i", str(r["media"]).path_join(f), "-frames:v", "1", "-vf", "scale=480:-2", str(r["dir"]).path_join("draft_cover.jpg")], [], true)
						break
			msg += "\n• Draft CapCut (thử nghiệm): %s · video %d, audio %d, chữ %d%s." % [str(r["dir"]).get_file(), r["counts"]["video"], r["counts"]["audio"], r["counts"]["text"],
				" · đã thêm vào danh sách dự án CapCut" if str(r.get("registered", "")) == "" else " · " + str(r["registered"])]
			msg += " Nếu CapCut không mở được draft, dùng gói kéo-thả ở trên."
		else:
			msg += "\n• Draft: ✖ " + str(r["error"])
	var lf: FileAccess = FileAccess.open(render_out.path_join("capcut_export_log.txt"), FileAccess.WRITE)
	if lf != null:
		lf.store_string("\n".join(log))
		lf.close()
	ui_report.text = msg
	return ui_report.text



# RC02 - responsive studio. Render/CLI keep the original panel and root viewport.
func _dock_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = _box_style("#202936", "#344154")
	style.set_border_width_all(1)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


func _dock(parent: Control, minimum: Vector2) -> PanelContainer:
	var d: PanelContainer = PanelContainer.new()
	d.custom_minimum_size = minimum
	d.add_theme_stylebox_override("panel", _dock_style())
	parent.add_child(d)
	return d


func _heading(parent: Control, text: String) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", Color("#f6bd68"))
	parent.add_child(l)
	return l


func _build_workspace(v: VBoxContainer, row2: HBoxContainer, tabs: TabContainer, l1: Label) -> void:
	panel.custom_minimum_size = Vector2.ZERO
	panel.add_theme_stylebox_override("panel", _box_style("#111820"))
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_top = 48
	v.add_theme_constant_override("separation", 6)
	# Extract the existing controls before removing their old container layout.
	var clean: CheckBox = null
	for item: Node in v.get_children():
		if item is CheckBox:
			clean = item as CheckBox
	# Reuse the existing functional tabs and buttons, including file dialogs.
	var status: HBoxContainer = HBoxContainer.new()
	v.add_child(status)
	studio_toolbar = HBoxContainer.new()
	studio_toolbar.add_theme_constant_override("separation", 6)
	v.add_child(studio_toolbar)
	v.move_child(studio_toolbar, 0)
	_build_large_navigation(studio_toolbar, tabs)
	var split: VSplitContainer = VSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(split)
	var h: HSplitContainer = HSplitContainer.new()
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(h)
	dock_left = _dock(h, Vector2(220, 0))
	var left: VBoxContainer = VBoxContainer.new()
	dock_left.add_child(left)
	_heading(left, "DỰ ÁN / STORYBOARD")
	project_label = Label.new()
	project_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	project_label.max_lines_visible = 2
	left.add_child(project_label)

	l1.reparent(left, false)
	l1.text = "SHOT · chọn để tua"
	ui_shots.reparent(left, false)
	ui_shots.custom_minimum_size = Vector2(0, 90)
	ui_shots.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var mid_right: HSplitContainer = HSplitContainer.new()
	mid_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(mid_right)
	var center: PanelContainer = _dock(mid_right, Vector2(400, 200))
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cv: VBoxContainer = VBoxContainer.new()
	center.add_child(cv)
	_heading(cv, "PREVIEW 16:9  ·  3D")
	var aspect: AspectRatioContainer = AspectRatioContainer.new()
	aspect.ratio = 16.0 / 9.0
	aspect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	aspect.clip_contents = true
	cv.add_child(aspect)
	var image: TextureRect = TextureRect.new()
	image.texture = preview_view.get_texture()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_STOP
	aspect.add_child(image)
	empty_cover = PanelContainer.new()
	empty_cover.add_theme_stylebox_override("panel", _box_style("#11151b", "#2c3644"))
	aspect.add_child(empty_cover)
	var cover_lbl: Label = Label.new()
	cover_lbl.text = "Chưa có dự án\n\nThêm Scene JSON ở cột phải (bước 2),\nchọn giọng đọc (bước 3) rồi bấm CHẠY SẢN XUẤT."
	cover_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cover_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cover_lbl.add_theme_font_size_override("font_size", 20)
	cover_lbl.add_theme_color_override("font_color", Color("#8fa3b8"))
	empty_cover.add_child(cover_lbl)
	# RC30: man che "chua dung canh" + nut dung xem truoc
	build_cover = PanelContainer.new()
	build_cover.add_theme_stylebox_override("panel", _box_style("#11151b", "#2c3644"))
	build_cover.visible = false
	aspect.add_child(build_cover)
	var bcv: VBoxContainer = VBoxContainer.new()
	bcv.alignment = BoxContainer.ALIGNMENT_CENTER
	build_cover.add_child(bcv)
	build_cover_lbl = Label.new()
	build_cover_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	build_cover_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	build_cover_lbl.add_theme_font_size_override("font_size", 18)
	build_cover_lbl.add_theme_color_override("font_color", Color("#8fa3b8"))
	bcv.add_child(build_cover_lbl)
	var bb_row: CenterContainer = CenterContainer.new()
	bcv.add_child(bb_row)
	var bb: Button = Button.new()
	bb.text = "▶  DỰNG XEM TRƯỚC"
	bb.custom_minimum_size = Vector2(260, 44)
	bb.pressed.connect(func() -> void: _build_preview())
	bb_row.add_child(bb)
	image.gui_input.connect(func(ev: InputEvent) -> void:
		if free_cam and hooks.has("orbit_input"):
			(hooks["orbit_input"] as Callable).call(ev))
	row2.reparent(cv, false)
	_btn(row2, "◀ Shot", func() -> void: _step_shot(-1))
	_btn(row2, "Shot ▶", func() -> void: _step_shot(1))
	ui_slider.reparent(cv, false)
	ui_time.reparent(cv, false)
	var toggles: HBoxContainer = HBoxContainer.new()
	cv.add_child(toggles)
	if clean != null:
		clean.reparent(toggles, false)
		clean.text = "Rõ nét"
	var sub_toggle: CheckBox = CheckBox.new()
	sub_toggle.text = "Phụ đề"
	toggles.add_child(sub_toggle)
	sub_toggle.toggled.connect(func(on: bool) -> void:
		preview_subtitles = on
		if not scenes.is_empty(): _refresh(true))
	var over_toggle: CheckBox = CheckBox.new()
	over_toggle.text = "Thẻ tên / bảng chữ"
	over_toggle.button_pressed = false
	toggles.add_child(over_toggle)
	over_toggle.toggled.connect(func(on: bool) -> void:
		preview_overlays = on
		if not scenes.is_empty(): _refresh(true))
	dock_right = _dock(mid_right, Vector2(350, 0))
	var right: VBoxContainer = VBoxContainer.new()
	dock_right.add_child(right)
	var right_heading: Label = _heading(right, "QUY TRÌNH SẢN XUẤT")
	tabs.reparent(right, false)
	tabs.custom_minimum_size = Vector2(0, 100)
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var footer: VBoxContainer = VBoxContainer.new()
	right.add_child(footer)
	workflow_progress = ProgressBar.new()
	workflow_progress.show_percentage = false
	workflow_progress.custom_minimum_size = Vector2(0, 12)
	footer.add_child(workflow_progress)
	ui_ready_lbl = Label.new()
	ui_ready_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui_ready_lbl.add_theme_font_size_override("font_size", 13)
	footer.add_child(ui_ready_lbl)
	ui_render_btn = _btn(footer, "▶ CHẠY SẢN XUẤT", _run_production)
	ui_render_btn.custom_minimum_size = Vector2(0, 46)
	ui_render_btn.add_theme_font_size_override("font_size", 21)
	ui_render_btn.add_theme_stylebox_override("normal", _nav_style("#e7a33d", "#ffdc95", true))
	ui_render_btn.add_theme_stylebox_override("hover", _nav_style("#f2b34d", "#ffdc95", true))
	ui_render_btn.add_theme_color_override("font_color", Color("#171b22"))
	ui_render_btn.add_theme_color_override("font_hover_color", Color("#171b22"))
	ui_autoclean = CheckBox.new()
	ui_autoclean.text = "Khi tắt tool: xóa dữ liệu tạm của các phiên (giữ video final, phụ đề, báo cáo)"
	ui_autoclean.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui_autoclean.add_theme_font_size_override("font_size", 12)
	ui_autoclean.button_pressed = SessionClean.auto_clean_enabled(root_dir())
	ui_autoclean.toggled.connect(func(on: bool) -> void: SessionClean.set_auto_clean(root_dir(), on))
	footer.add_child(ui_autoclean)
	tabs.tab_changed.connect(func(i: int) -> void:
		footer.visible = i == 0
		right_heading.text = ["QUY TRÌNH SẢN XUẤT", "TÀI NGUYÊN", "CAPCUT", "TẬP PHIM", "BỘ NHÂN VẬT"][clampi(i, 0, 4)])

	dock_bottom = _dock(split, Vector2(0, 240))
	var bv: VBoxContainer = VBoxContainer.new()
	dock_bottom.add_child(bv)
	var tools: HBoxContainer = HBoxContainer.new()
	bv.add_child(tools)
	_heading(tools, "TIMELINE")
	_btn(tools, "−", func() -> void: _zoom_timeline(-1))
	_btn(tools, "+", func() -> void: _zoom_timeline(1))
	var timing: Label = Label.new()
	timing.text = "Dữ liệu timeline thật · tô mờ = voice ước lượng"
	tools.add_child(timing)
	bottom_tabs = TabContainer.new()
	_style_navigation_tabs(bottom_tabs, false)
	bottom_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bv.add_child(bottom_tabs)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "Timeline"
	bottom_tabs.add_child(scroll)
	studio_timeline = StudioTimeline.new()
	studio_timeline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	studio_timeline.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(studio_timeline)
	studio_timeline.seek_requested.connect(func(at: float) -> void:
		if not scenes.is_empty():
			t = clampf(at, 0.0, player.total())
			_refresh(true))
	var log_box: VBoxContainer = VBoxContainer.new()
	log_box.name = "Nhật ký"
	bottom_tabs.add_child(log_box)
	ui_report.reparent(log_box, false)
	ui_report.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ui_report.custom_minimum_size = Vector2(0, 80)
	script_text = TextEdit.new()
	script_text.name = "Kịch bản TXT"
	script_text.editable = false
	script_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	script_text.text = "Nhập TXT để đối chiếu kịch bản. Scene JSON vẫn là nguồn dựng phim."
	bottom_tabs.add_child(script_text)
	studio_inspector = RichTextLabel.new()
	studio_inspector.name = "Thông tin shot"
	studio_inspector.bbcode_enabled = false
	studio_inspector.scroll_active = true
	bottom_tabs.add_child(studio_inspector)
	script_dialog = FileDialog.new()
	script_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	script_dialog.access = FileDialog.ACCESS_FILESYSTEM
	script_dialog.filters = PackedStringArray(["*.txt ; Kịch bản TXT"])
	script_dialog.title = "Chọn file kịch bản TXT"
	_configure_import_picker(script_dialog)
	script_dialog.file_selected.connect(func(path: String) -> void:
		_remember_import_path(path)
		var f: FileAccess = FileAccess.open(path, FileAccess.READ)
		if f == null:
			ui_report.text = "Không đọc được TXT: " + path
			bottom_tabs.current_tab = 1
			return
		if f.get_length() > 5000000:
			ui_report.text = "TXT vượt 5 MB; chưa mở."
			bottom_tabs.current_tab = 1
			return
		script_text.text = f.get_as_text()
		workflow_script_label.text = "✓ " + path.get_file() + " (tham chiếu)"
		# Keep the production workflow visible; TXT can be viewed in the bottom tab.
		dock_bottom.show())
	studio_controls.add_child(script_dialog)
	ui_voice.reparent(status, false)
	ui_render.reparent(status, false)
	ui_voice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui_render.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui_voice.max_lines_visible = 2
	ui_render.max_lines_visible = 2
	# Remove only former presentation labels, not any functional control.
	for old: Node in v.get_children():
		if old != studio_toolbar and old != split and old != status:
			old.queue_free()
	v.move_child(status, v.get_child_count() - 1)
	# Defer sizing until Control has an actual size.
	_configure_split.call_deferred(h, mid_right, split)


func _configure_split(h: HSplitContainer, r: HSplitContainer, v: VSplitContainer) -> void:
	h.split_offset = 20
	# First child expands; negative offset leaves space for right inspector.
	r.split_offset = -20
	v.split_offset = -5


func _step_shot(direction: int) -> void:
	var shots: Array = player.tl.get("shots", [])
	if shots.is_empty(): return
	var i: int = clampi(player.shot_at(t) + direction, 0, shots.size() - 1)
	t = float(shots[i]["start"]) + 0.01
	_refresh(true)


func _toggle_focus() -> void:
	if not is_instance_valid(dock_left): return
	var focus: bool = dock_left.visible or dock_right.visible or dock_bottom.visible
	dock_left.visible = not focus
	dock_right.visible = not focus
	dock_bottom.visible = not focus


func _zoom_timeline(direction: int) -> void:
	studio_zoom = clampf(studio_zoom * (1.35 if direction > 0 else 1.0 / 1.35), 1.0, 8.0)
	studio_timeline.set_zoom(studio_zoom)


func _update_inspector(st: Dictionary, force: bool) -> void:
	var key: String = str(st.get("shot_id", ""))
	if key == inspector_key and not force: return
	inspector_key = key
	var shot: Dictionary = player.shot_index.get(key, {})
	var c: Dictionary = shot.get("camera", {})
	var scene_index: int = player.cur_scene
	var scs: Array = scenes.get("scenes", [])
	var sc: Dictionary = scs[scene_index] if scene_index >= 0 and scene_index < scs.size() else {}
	studio_inspector.text = "%s  ·  %s\nCamera: %s  |  %s\nBối cảnh: %s\nÁnh sáng: %s  |  Thời tiết: %s\n%d câu thoại · %d sự kiện" % [key, str(sc.get("scene_id", "")), str(c.get("preset", "")), str(c.get("target", c.get("camera_point", ""))), str(sc.get("environment", "")), str(sc.get("lighting", sc.get("time_of_day", ""))), str(sc.get("weather", "")), (shot.get("lines", []) as Array).size(), (shot.get("events", []) as Array).size()]
	var details: Array[String] = []
	for placement: Dictionary in sc.get("placements", []):
		details.append("%s: %s / %s" % [str(placement.get("cast_id", "")), str(placement.get("pose", "")), str(placement.get("expression", ""))])
	for ev: Dictionary in shot.get("events", []):
		if str(ev.get("type", "")) in ["action", "expression", "move", "sfx"]:
			details.append("%s: %s" % [str(ev.get("target", ev.get("type", ""))), str(ev.get("action", ev.get("expression", ev.get("gait", ev.get("sound", "")))))])
	if not details.is_empty():
		studio_inspector.text += "\n" + "\n".join(details)


func _show_studio_log() -> void:
	if is_instance_valid(bottom_tabs):
		dock_bottom.show()
		bottom_tabs.current_tab = 1


# RC03: a single production workflow; top tabs are navigation only.
func _workflow_heading(parent: Control, number: String, text: String) -> void:
	var bar: PanelContainer = PanelContainer.new()
	bar.add_theme_stylebox_override("panel", _box_style("#353039", "#b87938"))
	parent.add_child(bar)
	var label: Label = Label.new()
	label.text = (number + "  ·  " if number != "" else "") + text
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", Color("#ffc77b"))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bar.add_child(label)


func _workflow_note(parent: Control, text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", Color("#b8c6d5"))
	parent.add_child(label)
	return label


func _update_external_labels() -> void:
	if not is_instance_valid(external_audio_label): return
	external_audio_label.text = "Audio: " + (external_audio.get_file() if external_audio != "" else "chưa chọn")
	external_srt_label.text = "SRT: " + (external_srt.get_file() if external_srt != "" else "chưa chọn")
	external_folder_label.text = "Thư mục: " + external_folder if external_folder != "" else "Hoặc dùng thư mục audio theo mã câu."


func _set_workflow_json(path: String, result: int) -> void:
	if not is_instance_valid(workflow_json_label): return
	workflow_json_ok = result == 0
	external_audio = ""
	external_srt = ""
	external_folder = ""
	_update_external_labels()
	workflow_progress.value = 0.0
	workflow_json_label.text = ("✓ " if workflow_json_ok else "✖ JSON không hợp lệ: ") + path.get_file()
	if workflow_json_ok and empty_session:
		empty_session = false
		_fill_shots()
		_refresh(true)
	_ready_check()


## RC26.2: production runs only when everything it needs was added. Returns the missing items (empty = ready).
func _missing_inputs() -> PackedStringArray:
	var miss: PackedStringArray = PackedStringArray()
	if not workflow_json_ok or scenes.is_empty() or empty_session:
		miss.append("Scene JSON (bước 2)")
		return miss
	var jobs: Array = VoiceAdapter.build_jobs(registry, scenes, voice_map)
	if jobs.is_empty() or _voice_complete():
		return miss
	if workflow_voice_mode == 0:
		if not bool(Edition.rules(str(edition.get("edition", "free"))).get("voice_api", false)):
			miss.append("Giọng đọc: bản Free chọn \"Tải giọng có sẵn · MP3/WAV + SRT\"")
	elif external_folder == "" and (external_audio == "" or external_srt == ""):
		miss.append("Giọng đọc: chọn MP3/WAV + SRT (hoặc thư mục audio)")
	return miss


func _ready_check() -> void:
	if not studio_preview or not is_instance_valid(ui_render_btn) or workflow_busy or render_pid > 0:
		return
	var miss: PackedStringArray = _missing_inputs()
	ui_render_btn.disabled = not miss.is_empty()
	if is_instance_valid(ui_ready_lbl):
		ui_ready_lbl.text = "✔ Đủ tài liệu, có thể chạy." if miss.is_empty() else "Còn thiếu: " + " · ".join(miss)
		ui_ready_lbl.add_theme_color_override("font_color", Color("#8fd19e") if miss.is_empty() else Color("#f2b56b"))


func _voice_complete() -> bool:
	var jobs: Array = VoiceAdapter.build_jobs(registry, scenes, voice_map)
	var audio: Dictionary = voice.get("audio", {})
	var files: Dictionary = voice.get("files", {})
	for job: Dictionary in jobs:
		var lid: String = str(job["line_id"])
		if not audio.has(lid) or not files.has(lid): return false
		var a: Dictionary = audio[lid]
		if (a.get("samples", PackedFloat32Array()) as PackedFloat32Array).is_empty(): return false
		if not FileAccess.file_exists(str(files[lid])): return false
	return true


func _lock_workflow(node: Node) -> void:
	for child: Node in node.get_children():
		if child is BaseButton and not (child as BaseButton).disabled and child != ui_render_btn:
			(child as BaseButton).disabled = true
			workflow_locked_buttons.append(child as BaseButton)
		_lock_workflow(child)


func _unlock_workflow() -> void:
	for b: BaseButton in workflow_locked_buttons:
		if is_instance_valid(b): b.disabled = false
	workflow_locked_buttons.clear()


func _run_production() -> void:
	if asset_busy: return
	if workflow_busy:
		workflow_cancelled = true
		adapter.cancel()
		ui_voice.text = "Đang hủy tạo giọng…"
		return
	if render_pid > 0:
		if OS.is_process_running(render_pid): start_render()
		else: _poll_render()
		return
	if not workflow_json_ok or scenes.is_empty() or (studio_preview and not _missing_inputs().is_empty()):
		ui_render.text = "Chưa đủ tài liệu: " + " · ".join(_missing_inputs())
		return
	if adapter.busy: return
	workflow_busy = true
	render_out = ""
	workflow_cancelled = false
	_lock_workflow(workflow_page)
	_lock_workflow(studio_toolbar)
	workflow_progress.max_value = 1.0
	workflow_progress.value = 0.0
	playing = false
	ui_play.text = "▶ Phát"
	_stop_audio()
	ui_render_btn.text = "■ HỦY TẠO GIỌNG"
	var success: bool = true
	var jobs: Array = VoiceAdapter.build_jobs(registry, scenes, voice_map)
	if not jobs.is_empty():
		if workflow_voice_mode == 0:
			ui_render.text = "Bước 1/2 · Tạo giọng và đồng bộ thời gian"
			success = await _tts_generate()
		else:
			ui_render.text = "Bước 1/2 · Kiểm tra giọng có sẵn và SRT"
			ui_render_btn.text = "Đang nhập audio…"
			await get_tree().process_frame
			if not workflow_cancelled:
				# Never reuse audio from a previous source after a failed import.
				_apply_voice({}, "", [])
				if external_folder != "":
					_folder_voice(external_folder)
				elif external_audio != "" and external_srt != "":
					import_voice_srt(PackedStringArray([external_audio, external_srt]), true)
				else:
					ui_voice.text = "Chọn đủ MP3/WAV và SRT hoặc thư mục audio từng câu."
			success = not workflow_cancelled and _voice_complete()
			if success:
				# RC28: doi toc do giong xong roi moi render
				success = await _tempo_wait() and _voice_complete()
			if not success:
				ui_voice.text += "\nChưa đủ audio hợp lệ; không xuất phim."
	workflow_busy = false
	if workflow_cancelled or not success:
		ui_render.text = "Đã dừng." if workflow_cancelled else "Chưa render: kiểm tra giọng đọc và thông báo lỗi."
		ui_render_btn.text = "▶ CHẠY SẢN XUẤT"
		_unlock_workflow()
		return
	workflow_progress.value = 0.0
	ui_render.text = "Bước 2/2 · Render phim hoàn chỉnh"
	start_render()
	if render_pid <= 0:
		ui_render_btn.text = "▶ CHẠY SẢN XUẤT"
		_unlock_workflow()
