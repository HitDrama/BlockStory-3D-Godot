extends Node2D
## Ve mat 2D (texture_face_v1) tren canvas 256x256 trong suot. Thiet ke chuyen tu prototype Toon3D.
## params: eyes (round|anime|dot), eye_color, skin, mustache(bool), expr(Dictionary tu registry), blink(bool), mouth_open(0..2)

const INK: Color = Color("#1a1a1a")
const EX: Array[float] = [84.0, 172.0]
const EY: float = 112.0

var params: Dictionary = {}


func _ell(cx: float, cy: float, rx: float, ry: float, a0: float = 0.0, a1: float = TAU, n: int = 36) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(n + 1):
		var a: float = lerpf(a0, a1, float(i) / float(n))
		pts.append(Vector2(cx + cos(a) * rx, cy + sin(a) * ry))
	return pts


func _quad(p0: Vector2, p1: Vector2, p2: Vector2, n: int = 14) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(n + 1):
		var t: float = float(i) / float(n)
		pts.append(p0.lerp(p1, t).lerp(p1.lerp(p2, t), t))
	return pts


func _fill_ell(cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	draw_colored_polygon(_ell(cx, cy, rx, ry), c)


func _line(pts: PackedVector2Array, w: float, c: Color = INK) -> void:
	draw_polyline(pts, c, w, true)


const FEATURE_SCALE: float = 1.15


func _draw() -> void:
	# phong to nhe cac net mat quanh tam canvas 256 de doc ro o canh rong
	draw_set_transform(Vector2(128, 128) * (1.0 - FEATURE_SCALE), 0.0, Vector2(FEATURE_SCALE, FEATURE_SCALE))
	if str(params.get("eyes", "")) == "classic":
		# RC29b: mat kieu Roblox: nét gon, gan nhau hon
		var sx: float = FEATURE_SCALE * 0.74
		draw_set_transform(Vector2(128.0 * (1.0 - sx), 128.0 * (1.0 - FEATURE_SCALE)), 0.0, Vector2(sx, FEATURE_SCALE))
	var e: Dictionary = params.get("expr", {})
	var eyes: String = str(params.get("eyes", "round"))
	var skin: Color = Color(str(params.get("skin", "#f6c39b")))
	var eye_color: Color = Color(str(params.get("eye_color", "#3b2a1a")))
	var es: float = float(e.get("eye_scale", 1.0))
	var ps: float = float(e.get("pupil_scale", 1.0))
	var lid: float = float(e.get("lid", 0.0))
	var look: float = float(e.get("look", 0.0)) * 6.0
	var look_y: float = float(e.get("look_y", 0.0)) * 7.0
	var sleep_eyes: bool = str(e.get("eyes", "")) == "closed"
	var wink: bool = bool(e.get("wink", false))
	var brow: String = str(e.get("brow", "none"))
	var closed_happy: bool = str(e.get("eyes", "")) == "closed_happy"
	var blink: bool = bool(params.get("blink", false))
	# RC29: kieu mat kinh di
	var fs: String = str(params.get("face_style", "normal"))
	if fs != "normal" and _draw_horror(fs, e, eye_color, skin):
		return

	# ---- mat
	for i: int in range(2):
		var x: float = EX[i]
		if blink or closed_happy or sleep_eyes or (wink and i == 0):
			if sleep_eyes:
				_line(_quad(Vector2(x - 20, EY + 6), Vector2(x, EY + 12), Vector2(x + 20, EY + 6)), 6.0)
			elif closed_happy or (wink and i == 0):
				_line(_quad(Vector2(x - 18, EY + 8), Vector2(x, EY - 14), Vector2(x + 18, EY + 8)), 7.0)
			else:
				_line(_quad(Vector2(x - 20, EY + 4), Vector2(x, EY + 12), Vector2(x + 20, EY + 4)), 7.0)
			continue
		var rx: float
		var ry: float
		if eyes == "classic":
			# RC29b: mat Roblox co dien: bau duc den, khong long trang
			rx = 14.0 * es
			ry = 23.0 * es
			_fill_ell(x + look * 0.6, EY + look_y * 0.6, rx, ry, INK)
		elif eyes == "dot":
			rx = 12.0 * es
			ry = 17.0 * es
			_fill_ell(x + look, EY + look_y, rx, ry, INK)
			draw_circle(Vector2(x + look - 4, EY - 6), 3.5, Color.WHITE)
		elif eyes == "anime":
			rx = 24.0 * es
			ry = 31.0 * es
			_fill_ell(x, EY, rx, ry, Color.WHITE)
			var ir: float = 17.0 * minf(1.1, ps + 0.2)
			_fill_ell(x + look, EY + 5 + look_y, ir * 0.85, minf(ir * 1.15, ry - 4), eye_color)
			_fill_ell(x + look, EY - 2 + look_y, ir * 0.85, minf(ir * 0.6, ry - 8), eye_color.darkened(0.35))
			_fill_ell(x + look, EY + 7 + look_y, ir * 0.36 * ps, ir * 0.55 * ps, eye_color.darkened(0.7))
			draw_circle(Vector2(x + look - 7, EY - 8 + look_y), 6.0, Color.WHITE)
			draw_circle(Vector2(x + look + 6, EY + 12), 3.0, Color.WHITE)
			_line(_ell(x, EY + 2, rx + 2, ry, PI * 1.08, PI * 1.92, 20), 9.0)
			var dir: float = 1.0 if i == 1 else -1.0
			_line(PackedVector2Array([Vector2(x + dir * (rx - 2), EY - ry * 0.55), Vector2(x + dir * (rx + 9), EY - ry * 0.8)]), 6.0)
		else:
			rx = 21.0 * es
			ry = 24.0 * es
			_fill_ell(x, EY, rx, ry, Color("#fffaf5"))
			_line(_ell(x, EY, rx, ry), 3.6)
			var iris_r: float = minf(12.0 * ps, minf(rx - 3.0, ry - 3.0))
			iris_r = maxf(3.0, iris_r)
			var iris_x: float = x + clampf(look, -maxf(0.0, rx - iris_r - 2.0), maxf(0.0, rx - iris_r - 2.0))
			var iris_y: float = EY + clampf(3.0 + look_y, -maxf(0.0, ry - iris_r - 2.0), maxf(0.0, ry - iris_r - 2.0))
			draw_circle(Vector2(iris_x, iris_y), iris_r, eye_color.darkened(0.18))
			draw_circle(Vector2(iris_x, iris_y + 0.8), iris_r * 0.77, eye_color.lightened(0.10))
			draw_circle(Vector2(iris_x, iris_y), iris_r * 0.49, INK)
			draw_circle(Vector2(iris_x - iris_r * 0.30, iris_y - iris_r * 0.32), iris_r * 0.23, Color.WHITE)
		if lid > 0.0:
			var top: float = EY - ry - 4.0
			var cut: float = top + (ry * 2.0 + 4.0) * lid
			var poly: PackedVector2Array = PackedVector2Array()
			for p: Vector2 in _ell(x, EY, rx + 6.0, ry + 6.0, PI, TAU, 24):
				poly.append(Vector2(p.x, minf(p.y, cut)))
			draw_colored_polygon(poly, skin)
			_line(PackedVector2Array([Vector2(x - rx - 3, cut), Vector2(x + rx + 3, cut)]), 7.0)

	# ---- long may
	var by: float = EY - 46.0
	for i: int in range(2):
		var x: float = EX[i]
		var o: float = 1.0 if i == 1 else -1.0   # phia ngoai
		var b: PackedVector2Array = PackedVector2Array()
		match brow:
			"angry": b = PackedVector2Array([Vector2(x - o * 18, by + 14), Vector2(x + o * 20, by - 2)])
			"sad": b = PackedVector2Array([Vector2(x - o * 18, by - 4), Vector2(x + o * 20, by + 10)])
			"up": b = _quad(Vector2(x - 20, by - 6), Vector2(x, by - 18), Vector2(x + 20, by - 6))
			"flat": b = PackedVector2Array([Vector2(x - 20, by + 8), Vector2(x + 20, by + 8)])
			"asym":
				if i == 1:
					b = _quad(Vector2(x - 20, by - 8), Vector2(x, by - 22), Vector2(x + 20, by - 4))
				else:
					b = PackedVector2Array([Vector2(x - 20, by + 8), Vector2(x + 20, by + 8)])
		if b.size() > 1:
			_line(b, 8.0)

	# ---- ma hong, mo hoi
	if bool(e.get("blush", false)):
		for x: float in EX:
			_fill_ell(x + (-6.0 if x < 128 else 6.0), EY + 40, 20, 9, Color(1, 0.43, 0.51, 0.45))
	if bool(e.get("sweat", false)):
		var drop: PackedVector2Array = _quad(Vector2(222, 40), Vector2(240, 70), Vector2(222, 76))
		drop.append_array(_quad(Vector2(222, 76), Vector2(204, 70), Vector2(222, 40)))
		draw_colored_polygon(drop, Color("#7cc8ff"))
		_line(drop, 3.0, Color("#2b7bbd"))

	if bool(e.get("tears", false)):
		for x2: float in EX:
			var tx: float = x2 + (10.0 if x2 > 128 else -10.0)
			var tear: PackedVector2Array = PackedVector2Array([Vector2(tx - 6, EY + 22), Vector2(tx + 6, EY + 22), Vector2(tx + 8, EY + 70), Vector2(tx - 8, EY + 70)])
			draw_colored_polygon(tear, Color(0.45, 0.75, 1.0, 0.85))

	# ---- ria mep
	var my: float = 182.0
	if bool(params.get("mustache", false)):
		my = 192.0
		for d: float in [-1.0, 1.0]:
			var m: PackedVector2Array = _quad(Vector2(128, 160), Vector2(128 + d * 28, 146), Vector2(128 + d * 46, 166))
			m.append_array(_quad(Vector2(128 + d * 46, 166), Vector2(128 + d * 24, 172), Vector2(128, 168)))
			draw_colored_polygon(m, Color("#4a2e17"))

	# ---- mieng
	var mouth: String = str(e.get("mouth", "line"))
	var mo: int = int(params.get("mouth_open", 0))
	var mx: float = 128.0
	if mo > 0 and mouth in ["line", "smile", "frown", "smirk", "flat", "wavy"]:
		mouth = "talk"
	match mouth:
		"smile": _line(_quad(Vector2(mx - 24, my - 6), Vector2(mx, my + 14), Vector2(mx + 24, my - 6)), 7.0)
		"frown": _line(_quad(Vector2(mx - 20, my + 8), Vector2(mx, my - 10), Vector2(mx + 20, my + 8)), 7.0)
		"flat": _line(PackedVector2Array([Vector2(mx - 12, my + 2), Vector2(mx + 16, my - 2)]), 7.0)
		"smirk": _line(_quad(Vector2(mx - 22, my + 2), Vector2(mx + 6, my + 6), Vector2(mx + 24, my - 10)), 7.0)
		"wavy":
			var w: PackedVector2Array = PackedVector2Array()
			for k: int in range(5):
				w.append(Vector2(mx - 26 + k * 13, my + (0.0 if k == 0 else (-6.0 if k % 2 == 1 else 6.0))))
			_line(w, 6.0)
		"o": _open_mouth(mx, my, 12, 15)
		"small_smile": _line(_quad(Vector2(mx - 15, my - 2), Vector2(mx, my + 8), Vector2(mx + 15, my - 2)), 6.0)
		"teeth":
			draw_colored_polygon(PackedVector2Array([Vector2(mx - 28, my - 8), Vector2(mx + 28, my - 8), Vector2(mx + 28, my + 10), Vector2(mx - 28, my + 10)]), Color.WHITE)
			_line(PackedVector2Array([Vector2(mx - 28, my + 1), Vector2(mx + 28, my + 1)]), 3.0)
			for tk: int in range(5):
				_line(PackedVector2Array([Vector2(mx - 18 + tk * 9, my - 8), Vector2(mx - 18 + tk * 9, my + 10)]), 2.5)
			_line(PackedVector2Array([Vector2(mx - 28, my - 8), Vector2(mx + 28, my - 8), Vector2(mx + 28, my + 10), Vector2(mx - 28, my + 10), Vector2(mx - 28, my - 8)]), 5.0)
		"tongue":
			_line(_quad(Vector2(mx - 22, my + 4), Vector2(mx, my - 6), Vector2(mx + 22, my + 4)), 6.0)
			_fill_ell(mx + 6, my + 10, 9, 9, Color("#e0605a"))
		"frown_open":
			_open_mouth(mx, my + 4, 22, 14)
			_line(_quad(Vector2(mx - 24, my + 12), Vector2(mx, my - 12), Vector2(mx + 24, my + 12)), 5.0)
		"open": _open_mouth(mx, my, 26, 22 + mo * 2)
		"talk": _open_mouth(mx, my, 14 + mo * 3, 8 + mo * 5)
		"grin", "grin_open":
			var h: float = 30.0 if (mouth == "grin_open" or mo > 0) else 22.0
			var g: PackedVector2Array = PackedVector2Array([Vector2(mx - 34, my - 8), Vector2(mx + 34, my - 8)])
			g.append_array(_quad(Vector2(mx + 34, my - 8), Vector2(mx + 30, my + h), Vector2(mx, my + h)))
			g.append_array(_quad(Vector2(mx, my + h), Vector2(mx - 30, my + h), Vector2(mx - 34, my - 8)))
			draw_colored_polygon(g, Color("#5a1f1f"))
			draw_colored_polygon(PackedVector2Array([Vector2(mx - 33, my - 8), Vector2(mx + 33, my - 8), Vector2(mx + 31, my), Vector2(mx - 31, my)]), Color.WHITE)
			_fill_ell(mx, my + h - 6, 16, 7, Color("#e0605a"))
			_line(g, 5.0)
		_:
			_line(PackedVector2Array([Vector2(mx - 20, my), Vector2(mx + 20, my)]), 7.0)


func _open_mouth(cx: float, cy: float, w: float, h: float) -> void:
	_fill_ell(cx, cy, w, h, Color("#5a1f1f"))
	_fill_ell(cx, cy + h * 0.45, w * 0.65, h * 0.45, Color("#e0605a"))
	_line(_ell(cx, cy, w, h), 5.0)


## RC29 horror faces. Return true when the whole face is drawn (skip normal eyes/mouth).
func _draw_horror(fs: String, e: Dictionary, eye_color: Color, skin: Color) -> bool:
	var mo: int = int(params.get("mouth_open", 0))
	var blink: bool = bool(params.get("blink", false))
	match fs:
		"blank":
			return true
		"mask":
			# mat na trang tron, hai hoc mat den xech, khong mieng
			_fill_ell(128, 132, 92, 112, Color("#efeadf"))
			_line(_ell(128, 132, 92, 112), 3.0, Color("#b9b1a0"))
			for i: int in range(2):
				var x: float = EX[i]
				var d: float = -1.0 if i == 0 else 1.0
				var hole: PackedVector2Array = PackedVector2Array([Vector2(x - 30, EY + 4 - d * 8), Vector2(x - 4, EY - 14), Vector2(x + 30, EY + 4 + d * 8), Vector2(x + 6, EY + 20)])
				draw_colored_polygon(hole, Color("#0b0b0e"))
			_line(PackedVector2Array([Vector2(112, 190), Vector2(144, 190)]), 3.0, Color("#b9b1a0"))
			return true
		"hollow":
			# hoc mat den sau, chan mat nhat, mieng theo bieu cam
			for i2: int in range(2):
				var x2: float = EX[i2]
				_fill_ell(x2, EY + 4, 25, 30, Color("#5c5a66").lerp(skin, 0.45))
				_fill_ell(x2, EY + 2, 20, 26 if not blink else 6, Color("#050507"))
				if not blink:
					draw_circle(Vector2(x2 + 2, EY + 4), 2.6, Color("#d8d8e0"))
			_mouth_only(e, mo)
			return true
		"grin":
			# mat tron mo to, con nguoi nho xiu, mieng cuoi rong het mat
			for i3: int in range(2):
				var x3: float = EX[i3]
				if blink:
					_line(_quad(Vector2(x3 - 22, EY + 4), Vector2(x3, EY + 12), Vector2(x3 + 22, EY + 4)), 6.0)
					continue
				_fill_ell(x3, EY - 2, 26, 28, Color("#fffdf6"))
				_line(_ell(x3, EY - 2, 26, 28), 4.0)
				draw_circle(Vector2(x3, EY - 2), 5.0, INK)
			var my: float = 176.0
			var h: float = 26.0 + float(mo) * 8.0
			var g: PackedVector2Array = _quad(Vector2(18, my - 34), Vector2(128, my + h + 26), Vector2(238, my - 34), 24)
			var top: PackedVector2Array = _quad(Vector2(238, my - 34), Vector2(128, my + 6), Vector2(18, my - 34), 24)
			g.append_array(top)
			draw_colored_polygon(g, Color("#2a0d10"))
			for t: int in range(13):
				var tx: float = 30.0 + float(t) * 16.5
				var ty: float = _quad_y(tx, my - 34, my + 6)
				draw_colored_polygon(PackedVector2Array([Vector2(tx - 7, ty), Vector2(tx + 7, ty), Vector2(tx, ty + 15)]), Color("#f4f0e2"))
			_line(g, 5.0)
			return true
		"glow":
			# mat phat sang khong con nguoi (ve mau sang, vat lieu tu phat sang)
			var gc: Color = eye_color
			for i4: int in range(2):
				var x4: float = EX[i4]
				if blink:
					_line(_quad(Vector2(x4 - 20, EY + 4), Vector2(x4, EY + 10), Vector2(x4 + 20, EY + 4)), 6.0, gc)
					continue
				_fill_ell(x4, EY, 24, 17, gc.darkened(0.35))
				_fill_ell(x4, EY, 18, 12, gc)
				_fill_ell(x4, EY, 7, 5, gc.lightened(0.6))
			if mo > 0:
				_open_mouth(128, 182, 12 + mo * 3, 6 + mo * 4)
			return true
		"stone":
			# tuong da: mat nham, vet nut
			var crack: Color = Color("#3a3a40")
			for i5: int in range(2):
				var x5: float = EX[i5]
				_line(_quad(Vector2(x5 - 20, EY + 2), Vector2(x5, EY + 10), Vector2(x5 + 20, EY + 2)), 5.0, crack)
			_line(PackedVector2Array([Vector2(150, 20), Vector2(140, 60), Vector2(156, 92), Vector2(146, 140), Vector2(160, 176)]), 3.5, crack)
			_line(PackedVector2Array([Vector2(146, 140), Vector2(176, 160)]), 3.0, crack)
			_line(PackedVector2Array([Vector2(60, 170), Vector2(84, 196), Vector2(78, 230)]), 3.0, crack)
			_line(PackedVector2Array([Vector2(110, 186), Vector2(146, 186)]), 5.0, crack)
			return true
	return false


func _quad_y(x: float, y_edge: float, y_ctrl: float) -> float:
	# y of the quadratic bezier (18,y_edge)-(128,y_ctrl)-(238,y_edge) at this x (x is linear in t)
	var t: float = clampf((x - 18.0) / 220.0, 0.0, 1.0)
	return y_edge + 2.0 * t * (1.0 - t) * (y_ctrl - y_edge) + 1.0


## Draw only mouth (+brows) from the expression for hollow/glow faces. Returns true (drawn).
func _mouth_only(e: Dictionary, mo: int) -> bool:
	var mouth: String = str(e.get("mouth", "line"))
	var mx: float = 128.0
	var my: float = 182.0
	if mo > 0:
		_open_mouth(mx, my, 14 + mo * 3, 8 + mo * 5)
		return false
	match mouth:
		"smile", "small_smile", "grin", "grin_open", "teeth":
			_line(_quad(Vector2(mx - 24, my - 6), Vector2(mx, my + 12), Vector2(mx + 24, my - 6)), 6.0)
		"frown", "frown_open":
			_line(_quad(Vector2(mx - 20, my + 8), Vector2(mx, my - 10), Vector2(mx + 20, my + 8)), 6.0)
		"o", "open":
			_open_mouth(mx, my, 14, 18)
		_:
			_line(PackedVector2Array([Vector2(mx - 18, my), Vector2(mx + 18, my)]), 6.0)
	return false
