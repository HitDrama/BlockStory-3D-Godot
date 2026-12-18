extends Control
## RC02 read-only timeline; segments from actual timeline/audio director.
signal seek_requested(at: float)
const LABEL_W: float = 104.0
const HEADER_H: float = 24.0
const ROW_H: float = 19.0
const ROWS: Array[String] = ["VIDEO", "NARRATOR", "DIALOGUE", "MUSIC", "AMBIENT", "SFX", "FOLEY", "SUBTITLE"]
const COLORS: Array[Color] = [Color("#477ba6"), Color("#3f9877"), Color("#36958e"), Color("#a38b49"), Color("#8173a0"), Color("#b87951"), Color("#648da1"), Color("#8494a9")]
var segments: Array = []
var duration: float = 0.0
var at_time: float = 0.0
var zoom: float = 1.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(300, HEADER_H + ROW_H * ROWS.size() + 4)
	resized.connect(queue_redraw)

func set_data(tl: Dictionary, audio_clips: Array, durations: Dictionary) -> void:
	segments.clear()
	duration = float(tl.get("total_duration", 0.0))
	for sh: Dictionary in tl.get("shots", []):
		_add(0, float(sh["start"]), float(sh["end"]), str(sh["shot_id"]), false)
	for ln: Dictionary in tl.get("lines", []):
		var lid: String = str(ln["line_id"])
		var real: bool = durations.has(lid)
		var a: float = float(ln["start"])
		var b: float = float(ln["end"])
		var speaker: String = str(ln["speaker"])
		_add(1 if speaker == "narrator" else 2, a, b, speaker + " · " + lid, not real)
		_add(7, a, b, str(ln.get("text", "")), not real)
	for c: Dictionary in audio_clips:
		var track: String = str(c.get("track", ""))
		var r: int = int({"music": 3, "ambient": 4, "sfx": 5, "foley": 6}.get(track, -1))
		if r >= 0:
			var a: float = float(c.get("start", 0.0))
			_add(r, a, a + float(c.get("dur", 0.0)), str(c.get("id", "")), false)
	queue_redraw()

func _add(row_id: int, start: float, end: float, label: String, estimated: bool) -> void:
	if end <= start: return
	segments.append({"row": row_id, "start": start, "end": end, "label": label, "estimated": estimated})

func set_time(value: float) -> void:
	if absf(value - at_time) < 0.005: return
	at_time = value
	queue_redraw()

func set_zoom(value: float) -> void:
	zoom = value
	var base: float = 300.0
	var sc: ScrollContainer = get_parent() as ScrollContainer
	if sc != null: base = maxf(base, sc.size.x - 20.0)
	custom_minimum_size.x = LABEL_W + (base - LABEL_W) * zoom
	queue_redraw()

func _px(t: float) -> float:
	return LABEL_W + clampf(t / maxf(0.001, duration), 0.0, 1.0) * maxf(1.0, size.x - LABEL_W - 6.0)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.position.x >= LABEL_W and duration > 0:
		seek_requested.emit(clampf((event.position.x - LABEL_W) / maxf(1.0, size.x - LABEL_W - 6.0), 0.0, 1.0) * duration)
		accept_event()

func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color("#101720"))
	for i: int in range(ROWS.size()):
		var y: float = HEADER_H + ROW_H * i
		draw_rect(Rect2(0, y, size.x, ROW_H - 1), Color("#202a37") if i % 2 == 0 else Color("#18222e"))
		draw_rect(Rect2(0, y, LABEL_W - 2, ROW_H - 1), Color("#303c4b"))
		draw_string(font, Vector2(6, y + 14), ROWS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#d8e1ed"))
	if duration <= 0.0: return
	var tick: float = 1.0
	var seconds_per_tick: float = duration * 85.0 / maxf(1.0, size.x - LABEL_W)
	for step: float in [0.5, 1.0, 2.0, 5.0, 10.0, 15.0, 30.0, 60.0, 120.0, 300.0, 600.0, 1800.0]:
		tick = step
		if tick >= seconds_per_tick: break
	var n: int = mini(1500, floori(duration / tick))
	for i: int in range(n + 1):
		var tt: float = float(i) * tick
		var x: float = _px(tt)
		draw_line(Vector2(x, HEADER_H - 4), Vector2(x, HEADER_H + ROW_H * ROWS.size()), Color("#344354"))
		draw_string(font, Vector2(x + 2, 16), "%02d:%04.1f" % [floori(tt / 60.0), fmod(tt, 60.0)], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#aebdd0"))
	for seg: Dictionary in segments:
		var r: int = int(seg["row"])
		var x: float = _px(float(seg["start"]))
		var w: float = maxf(1.0, _px(float(seg["end"])) - x - 1.0)
		var y: float = HEADER_H + ROW_H * r + 1
		var col: Color = COLORS[r]
		if bool(seg["estimated"]): col = col.darkened(0.48)
		draw_rect(Rect2(x, y, w, ROW_H - 3), col)
		if w > 40:
			draw_string(font, Vector2(x + 3, y + 12), str(seg["label"]), HORIZONTAL_ALIGNMENT_LEFT, w - 5, 11, Color.WHITE)
	var head: float = _px(at_time)
	draw_line(Vector2(head, 1), Vector2(head, HEADER_H + ROW_H * ROWS.size()), Color("#ff786c"), 2.0)
