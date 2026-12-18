extends Control
## V0.12 hieu ung HUD 2D: chu tren man hinh, dong ho dem nguoc, thanh tien trinh, bieu do cot, so tien,
## man hinh dien thoai, man hinh may tinh. Ve bang _draw tu danh sach `items` (ScenePlayer.hud_at(t)) -> ham thuan cua t.

var items: Array = []


func set_items(arr: Array) -> void:
	items = arr
	queue_redraw()


func _font() -> Font:
	return ThemeDB.fallback_font


func _box(r: Rect2, bg: Color, border: Color = Color(0, 0, 0, 0), radius: int = 14, bw: int = 0) -> void:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	sb.anti_aliasing = true
	draw_style_box(sb, r)


func _text(p: Vector2, s: String, size: int, col: Color, w: float = -1.0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, outline: int = 0) -> void:
	if outline > 0:
		draw_string_outline(_font(), p, s, align, w, size, outline, Color(0, 0, 0, col.a * 0.9))
	draw_string(_font(), p, s, align, w, size, col)


static func _ease(x: float) -> float:
	var k: float = clampf(x, 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


static func fmt_money(v: float) -> String:
	var n: int = int(round(absf(v)))
	var s: String = str(n)
	var out: String = ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out


func _anchor(pos: String, size: Vector2, dflt: String) -> Vector2:
	var vs: Vector2 = get_viewport_rect().size
	var m: float = vs.y * 0.05
	match pos if pos != "" else dflt:
		"top_left":
			return Vector2(m, m)
		"top_center":
			return Vector2((vs.x - size.x) * 0.5, m)
		"top_right":
			return Vector2(vs.x - size.x - m, m)
		"left":
			return Vector2(m, (vs.y - size.y) * 0.5)
		"right":
			return Vector2(vs.x - size.x - m, (vs.y - size.y) * 0.5)
		"bottom_left":
			return Vector2(m, vs.y - size.y - m * 2.4)
		"bottom_center":
			return Vector2((vs.x - size.x) * 0.5, vs.y - size.y - m * 2.4)
		"bottom_right":
			return Vector2(vs.x - size.x - m, vs.y - size.y - m * 2.4)
	return (vs - size) * 0.5


func _draw() -> void:
	var vs: Vector2 = get_viewport_rect().size
	var u: float = vs.y / 720.0
	for it: Dictionary in items:
		var age: float = float(it["age"])
		var d: float = float(it["duration"])
		var a: float = clampf(minf(age / 0.25, (d - age) / 0.25), 0.0, 1.0)
		var sc: float = float(it.get("scale", 1.0)) * u * (lerpf(0.85, 1.0, _ease(age / 0.25)) if str(it.get("anim", "pop")) != "none" else 1.0)
		var vf: Variant = it.get("value_from", null)
		var vt: Variant = it.get("value_to", null)
		match str(it["kind"]):
			"text_overlay":
				var fs: int = int(58 * sc)
				var sz: Vector2 = Vector2(vs.x * 0.8, fs * 1.6)
				var p: Vector2 = _anchor(str(it["position"]), sz, "center")
				_text(p + Vector2(0, fs), str(it["text"]).to_upper(), fs, Color(1, 0.93, 0.5, a), sz.x, HORIZONTAL_ALIGNMENT_CENTER, int(12 * sc))
			"countdown":
				var from_v: float = float(vf) if vf != null else d
				var to_v: float = float(vt) if vt != null else 0.0
				var left: float = maxf(to_v, from_v - age)
				var secs: int = int(ceil(left))
				var sz2: Vector2 = Vector2(250, 110) * sc
				var p2: Vector2 = _anchor(str(it["position"]), sz2, "top_right")
				var urgent: bool = left <= 5.0
				_box(Rect2(p2, sz2), Color(0.06, 0.08, 0.12, 0.85 * a), Color(1, 0.3, 0.25, a) if urgent else Color(0.4, 0.8, 1, a), int(18 * sc), int(4 * sc))
				var pulse: float = 1.0 + (0.08 * maxf(0.0, sin(age * TAU)) if urgent else 0.0)
				_text(p2 + Vector2(0, sz2.y * 0.72), "%02d:%02d" % [secs / 60, secs % 60], int(64 * sc * pulse), Color(1, 0.35, 0.3, a) if urgent else Color(1, 1, 1, a), sz2.x, HORIZONTAL_ALIGNMENT_CENTER)
			"progress_bar":
				var from_p: float = float(vf) if vf != null else 0.0
				var to_p: float = float(vt) if vt != null else 100.0
				var val: float = lerpf(from_p, to_p, _ease(age / maxf(0.3, d * 0.7)))
				var sz3: Vector2 = Vector2(560, 104) * sc
				var p3: Vector2 = _anchor(str(it["position"]), sz3, "bottom_center")
				_box(Rect2(p3, sz3), Color(0.06, 0.08, 0.12, 0.82 * a), Color(0, 0, 0, 0), int(16 * sc))
				_text(p3 + Vector2(22 * sc, 36 * sc), str(it["text"]), int(26 * sc), Color(1, 1, 1, a), sz3.x - 140 * sc)
				_text(p3 + Vector2(0, 36 * sc), "%d%%" % int(round(val)), int(28 * sc), Color(1, 0.86, 0.35, a), sz3.x - 22 * sc, HORIZONTAL_ALIGNMENT_RIGHT)
				var bar: Rect2 = Rect2(p3 + Vector2(22, 56) * sc, Vector2(sz3.x - 44 * sc, 30 * sc))
				_box(bar, Color(1, 1, 1, 0.15 * a), Color(0, 0, 0, 0), int(15 * sc))
				if val > 0.5:
					_box(Rect2(bar.position, Vector2(bar.size.x * clampf(val / 100.0, 0.0, 1.0), bar.size.y)), Color(0.3, 0.85, 0.45, a), Color(0, 0, 0, 0), int(15 * sc))
			"chart":
				var vals: Array = it.get("values", [])
				var labs: Array = it.get("labels", [])
				var sz4: Vector2 = Vector2(600, 380) * sc
				var p4: Vector2 = _anchor(str(it["position"]), sz4, "right")
				_box(Rect2(p4, sz4), Color(0.98, 0.98, 1, 0.93 * a), Color(0.2, 0.25, 0.35, a), int(16 * sc), int(3 * sc))
				_text(p4 + Vector2(0, 44 * sc), str(it["text"]), int(28 * sc), Color(0.1, 0.12, 0.2, a), sz4.x, HORIZONTAL_ALIGNMENT_CENTER)
				var mx: float = 0.001
				for v: Variant in vals:
					mx = maxf(mx, float(v))
				var n: int = maxi(1, vals.size())
				var area: Rect2 = Rect2(p4 + Vector2(40, 70) * sc, Vector2(sz4.x - 80 * sc, sz4.y - 130 * sc))
				draw_line(area.position + Vector2(0, area.size.y), area.end, Color(0.2, 0.25, 0.35, a), 3.0 * sc)
				var colors: Array[Color] = [Color("#3e8ed0"), Color("#f5a623"), Color("#4caf50"), Color("#e94e77"), Color("#8e6bd8"), Color("#26a69a"), Color("#ff7043"), Color("#7e8a97")]
				var bw: float = area.size.x / float(n)
				for i: int in range(vals.size()):
					var g: float = _ease((age - 0.2 - 0.12 * float(i)) / 0.9)
					var bh: float = area.size.y * (float(vals[i]) / mx) * g
					var x0: float = area.position.x + bw * float(i) + bw * 0.18
					var r: Rect2 = Rect2(Vector2(x0, area.end.y - bh), Vector2(bw * 0.64, bh))
					var cc: Color = colors[i % colors.size()]
					cc.a = a
					_box(r, cc, Color(0, 0, 0, 0), int(6 * sc))
					var vtxt: String = str(int(float(vals[i]))) if float(vals[i]) == floorf(float(vals[i])) else "%.1f" % float(vals[i])
					_text(Vector2(x0 - bw * 0.1, area.end.y - bh - 8 * sc), vtxt, int(22 * sc), Color(0.1, 0.12, 0.2, a * g), bw * 0.84, HORIZONTAL_ALIGNMENT_CENTER)
					if i < labs.size():
						_text(Vector2(area.position.x + bw * float(i), area.end.y + 30 * sc), str(labs[i]), int(20 * sc), Color(0.2, 0.25, 0.35, a), bw, HORIZONTAL_ALIGNMENT_CENTER)
			"money":
				var from_m: float = float(vf) if vf != null else 0.0
				var to_m: float = float(vt) if vt != null else 1000000.0
				var mv: float = lerpf(from_m, to_m, _ease(age / maxf(0.3, d * 0.6)))
				var unit: String = str(it["text"]) if str(it["text"]) != "" else "đ"
				var suffix: bool = unit in ["đ", "VND", "VNĐ", "vnđ", "k", "triệu"]
				var s: String = (fmt_money(mv) + " " + unit) if suffix else (unit + fmt_money(mv))
				var sz5: Vector2 = Vector2(maxf(320.0, 34.0 * float(s.length()) + 120.0), 112) * sc
				var p5: Vector2 = _anchor(str(it["position"]), sz5, "top_center")
				_box(Rect2(p5, sz5), Color(0.05, 0.12, 0.07, 0.85 * a), Color(1, 0.84, 0.3, a), int(22 * sc), int(4 * sc))
				draw_circle(p5 + Vector2(58, 56) * sc, 34 * sc, Color(1, 0.8, 0.2, a))
				draw_circle(p5 + Vector2(58, 56) * sc, 25 * sc, Color(1, 0.9, 0.45, a))
				_text(p5 + Vector2(40, 72) * sc, "$" if not suffix else "đ", int(40 * sc), Color(0.75, 0.55, 0.05, a))
				_text(p5 + Vector2(104 * sc, 78 * sc), s, int(58 * sc), Color(0.6, 1, 0.55, a), -1, HORIZONTAL_ALIGNMENT_LEFT, int(6 * sc))
			"phone_screen":
				var sz6: Vector2 = Vector2(320, 600) * sc
				var p6: Vector2 = _anchor(str(it["position"]), sz6, "right")
				_box(Rect2(p6, sz6), Color(0.08, 0.08, 0.1, a), Color(0.35, 0.35, 0.4, a), int(42 * sc), int(4 * sc))
				var scr: Rect2 = Rect2(p6 + Vector2(16, 50) * sc, sz6 - Vector2(32, 100) * sc)
				_box(scr, Color(0.93, 0.95, 0.98, a), Color(0, 0, 0, 0), int(14 * sc))
				_box(Rect2(p6 + Vector2(sz6.x * 0.5 - 40 * sc, 20 * sc), Vector2(80, 14) * sc), Color(0.2, 0.2, 0.24, a), Color(0, 0, 0, 0), int(7 * sc))
				_box(Rect2(scr.position, Vector2(scr.size.x, 56 * sc)), Color(0.24, 0.52, 0.94, a), Color(0, 0, 0, 0), int(14 * sc))
				_text(scr.position + Vector2(0, 38 * sc), str(it["text"]) if str(it["text"]) != "" else "Tin nhắn", int(24 * sc), Color(1, 1, 1, a), scr.size.x, HORIZONTAL_ALIGNMENT_CENTER)
				var y: float = scr.position.y + 76 * sc
				var lines: Array = it.get("lines", [])
				for i2: int in range(lines.size()):
					var la: float = clampf((age - 0.35 - 0.8 * float(i2)) / 0.25, 0.0, 1.0) * a
					if la <= 0.0:
						break
					var txt: String = str(lines[i2])
					var mine: bool = txt.begins_with(">")
					if mine:
						txt = txt.substr(1).strip_edges()
					var fs6: int = int(20 * sc)
					var wrap: float = scr.size.x * 0.7
					var tw: float = minf(wrap, _font().get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs6).x)
					var nl: int = int(ceil(_font().get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs6).x / wrap))
					var bh2: float = float(maxi(1, nl)) * fs6 * 1.25 + 16 * sc
					var bx: float = scr.end.x - tw - 34 * sc if mine else scr.position.x + 12 * sc
					_box(Rect2(Vector2(bx, y), Vector2(tw + 22 * sc, bh2)), Color(0.24, 0.52, 0.94, la) if mine else Color(1, 1, 1, la), Color(0.8, 0.82, 0.86, la), int(14 * sc), 0 if mine else int(2 * sc))
					draw_multiline_string(_font(), Vector2(bx + 11 * sc, y + fs6 + 4 * sc), txt, HORIZONTAL_ALIGNMENT_LEFT, wrap, fs6, -1, Color(1, 1, 1, la) if mine else Color(0.1, 0.12, 0.16, la))
					y += bh2 + 10 * sc
					if y > scr.end.y - 30 * sc:
						break
			"computer_screen":
				var sz7: Vector2 = Vector2(660, 430) * sc
				var p7: Vector2 = _anchor(str(it["position"]), sz7, "center")
				_box(Rect2(p7, sz7), Color(0.16, 0.17, 0.2, a), Color(0.05, 0.05, 0.06, a), int(14 * sc), int(6 * sc))
				_box(Rect2(p7 + Vector2(sz7.x * 0.42, sz7.y), Vector2(sz7.x * 0.16, 40 * sc)), Color(0.3, 0.31, 0.35, a), Color(0, 0, 0, 0), 2)
				var scr2: Rect2 = Rect2(p7 + Vector2(14, 14) * sc, sz7 - Vector2(28, 28) * sc)
				_box(scr2, Color(0.97, 0.97, 0.99, a), Color(0, 0, 0, 0), int(6 * sc))
				_box(Rect2(scr2.position, Vector2(scr2.size.x, 40 * sc)), Color(0.86, 0.88, 0.92, a), Color(0, 0, 0, 0), int(6 * sc))
				for k: int in range(3):
					draw_circle(scr2.position + Vector2(22 + 22 * k, 20) * sc, 7 * sc, [Color("#ff5f57"), Color("#febc2e"), Color("#28c840")][k] * Color(1, 1, 1, a))
				_text(scr2.position + Vector2(0, 28 * sc), str(it["text"]), int(20 * sc), Color(0.2, 0.22, 0.28, a), scr2.size.x, HORIZONTAL_ALIGNMENT_CENTER)
				var chars_shown: int = int(maxf(0.0, age - 0.3) * 28.0)
				var y7: float = scr2.position.y + 80 * sc
				var lines7: Array = it.get("lines", [])
				for l7: Variant in lines7:
					var s7: String = str(l7)
					if chars_shown <= 0:
						break
					var part: String = s7.substr(0, chars_shown)
					chars_shown -= s7.length()
					var cursor: String = "▌" if chars_shown < 0 and fmod(age, 0.8) < 0.4 else ""
					_text(Vector2(scr2.position.x + 24 * sc, y7), part + cursor, int(24 * sc), Color(0.12, 0.14, 0.2, a), scr2.size.x - 48 * sc)
					y7 += 36 * sc
