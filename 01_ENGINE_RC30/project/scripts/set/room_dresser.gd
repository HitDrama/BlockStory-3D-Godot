extends RefCounted
## RC23 Room Dresser: automatic, deterministic set dressing for every interior (own procedural work).
## Adds what a lived-in room has: wainscot + chair rail, crown trim, posters/frames/clock/shelves with books,
## curtains on windows, a rug, and corner props (plant, floor lamp, bin, boxes).
## Rules that keep characters safe:
##  - wall decor is flat (<= 0.24 m deep) and starts at 1.25 m or higher (shelves 1.55 m) -> never an obstacle;
##  - nothing is placed over doors, windows, boards or in front of tall furniture;
##  - corner props only where no spot is within 1.3 m and no obstacle within 0.8 m; each becomes an obstacle;
##  - layout.dressing = false switches the pass off for one environment.

const THEMES: Dictionary = {
	"school": ["school", "classroom", "hallway", "library", "lab", "lecture", "teachers", "principal", "dorm", "computer"],
	"home": ["bedroom", "living", "kitchen", "dining", "apartment", "bathroom", "bungalow", "villa", "house"],
	"shop": ["store", "shop", "mall", "market", "bakery", "supermarket", "toy", "clothing", "phone", "electronics", "pet", "barber"],
	"food": ["cafe", "restaurant", "noodle", "fast_food", "cafeteria", "street_food"],
	"medical": ["hospital", "clinic", "operating", "ward"],
	"office": ["office", "meeting", "bank", "police", "post_office", "court", "fire_station", "studio"],
	"sport": ["gym", "sports", "basketball", "pool", "stadium", "hall"],
	"party": ["birthday", "party", "clubhouse", "cinema", "concert", "auditorium"],
}
const WORDS: Dictionary = {
	"school": ["READ!", "MATH", "SCIENCE", "BE KIND", "A B C", "WORLD MAP", "TEAMWORK", "DREAM BIG"],
	"home": ["HOME", "FAMILY", "SMILE", "LOVE", "SWEET HOME", "GOOD VIBES"],
	"shop": ["SALE", "NEW!", "50% OFF", "OPEN", "BEST PRICE", "HOT DEAL"],
	"food": ["MENU", "FRESH", "TODAY'S SPECIAL", "YUM!", "COFFEE", "TASTY"],
	"medical": ["STAY HEALTHY", "WASH HANDS", "QUIET", "CARE", "+"],
	"office": ["GOALS", "TEAM", "Q4 PLAN", "SUCCESS", "FOCUS"],
	"sport": ["GO TEAM!", "WIN", "CHAMPIONS", "NO PAIN NO GAIN", "SPORT"],
	"party": ["PARTY!", "FUN", "WOW", "STAR", "SHOW TIME"],
	"generic": ["HELLO", "WELCOME", "SMILE", "NICE DAY"],
}
const ART_COLORS: Array[String] = ["#ff6b6b", "#ffd166", "#06d6a0", "#118ab2", "#9b5de5", "#f15bb5", "#00bbf9", "#fee440", "#ef476f", "#8ac926"]


static func theme_of(env_id: String, kit: String) -> String:
	# the environment id decides first; the builder kit is only a fallback
	if env_id.to_lower().contains("old_house"):
		return "old"      # RC29: nha co kinh di: tranh khung, rem nhung do, khong poster chu
	for key: String in [env_id.to_lower(), kit.to_lower()]:
		for th: String in ["medical", "food", "office", "sport", "party", "home", "shop", "school"]:
			for w: String in THEMES[th]:
				if key.contains(w):
					return th
	return "generic"


static func dress(sb: RefCounted, L: Dictionary, env_id: String, kit: String, wall_open: Dictionary) -> int:
	if not bool(L.get("dressing", true)):
		return 0
	var size: Vector3 = sb._v3(L.get("size", [10, 3, 8]))
	var W: float = size.x
	var H: float = size.y
	var D: float = size.z
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(env_id + "|dress")
	var theme: String = theme_of(env_id, kit)
	var root: Node3D = Node3D.new()
	root.name = "RoomDressing"
	sb._root.add_child(root)
	var walls: Dictionary = L.get("walls", {})
	var count: int = 0
	for side: String in ["north", "east", "south", "west"]:
		var wd: Dictionary = walls.get(side, {})
		if str(wd.get("material", "paint")) == "none":
			continue
		count += _dress_wall(sb, root, side, wd, W, H, D, theme, rng, wall_open.get(side, []))
	count += _rug(sb, root, W, D, theme, rng)
	count += _corners(sb, root, W, D, H, theme, rng, wall_open)
	return count


static func _frame(side: String, a: float, W: float, D: float) -> Transform3D:
	# local +Z points into the room, local +X runs along the wall
	match side:
		"north": return Transform3D(Basis(Vector3.UP, 0.0), Vector3(a, 0, -D / 2.0 + 0.012))
		"south": return Transform3D(Basis(Vector3.UP, PI), Vector3(a, 0, D / 2.0 - 0.012))
		"east": return Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(W / 2.0 - 0.012, 0, a))
		"west": return Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-W / 2.0 + 0.012, 0, a))
	return Transform3D()


static func _blocked_by_holes(holes: Array, a0: float, a1: float, y0: float, y1: float, margin: float) -> bool:
	for h: Array in holes:
		if a1 > float(h[0]) - margin and a0 < float(h[1]) + margin and y1 > float(h[2]) - 0.05 and y0 < float(h[3]) + 0.05:
			return true
	return false


## Tall furniture standing against the wall at this point (bookshelf, fridge, lockers...)
static func _tall_in_front(sb: RefCounted, side: String, a: float, half: float, W: float, D: float) -> bool:
	for o: Dictionary in sb.obstacles:
		if bool(o.get("wall", false)) or str(o["id"]).begins_with("wall_"):
			continue
		var c: Vector3 = sb._v3(o["center"])
		var s: Vector3 = sb._v3(o["size"])
		if c.y + s.y * 0.5 < 1.2:
			continue
		var along: float = c.x if side in ["north", "south"] else c.z
		var ext: float = (s.x if side in ["north", "south"] else s.z) * 0.5
		var dist_wall: float = 0.0
		match side:
			"north": dist_wall = (c.z - s.z * 0.5) - (-D / 2.0)
			"south": dist_wall = (D / 2.0) - (c.z + s.z * 0.5)
			"east": dist_wall = (W / 2.0) - (c.x + s.x * 0.5)
			"west": dist_wall = (c.x - s.x * 0.5) - (-W / 2.0)
		if dist_wall < 0.6 and absf(along - a) < ext + half + 0.1:
			return true
	return false


static func _dress_wall(sb: RefCounted, root: Node3D, side: String, wd: Dictionary, W: float, H: float, D: float, theme: String, rng: RandomNumberGenerator, holes: Array) -> int:
	var along_x: bool = side in ["north", "south"]
	var length: float = W if along_x else D
	var wall_col: Color = Color(str(wd.get("color", "#e9dcc7")))
	var n: int = 0
	# wainscot band + chair rail + crown trim, split around openings that reach the floor / ceiling
	var lower: String = "#" + wall_col.darkened(0.16).to_html(false)
	var rail: String = "#" + wall_col.darkened(0.32).to_html(false)
	var segs: Array = [[-length / 2.0, length / 2.0]]
	for h: Array in holes:
		if float(h[2]) < 0.95:
			var nxt: Array = []
			for sg: Array in segs:
				var s0: float = float(sg[0])
				var s1: float = float(sg[1])
				if float(h[1]) <= s0 or float(h[0]) >= s1:
					nxt.append(sg)
				else:
					if float(h[0]) - s0 > 0.05:
						nxt.append([s0, float(h[0])])
					if s1 - float(h[1]) > 0.05:
						nxt.append([float(h[1]), s1])
			segs = nxt
	for sg2: Array in segs:
		var la: float = float(sg2[1]) - float(sg2[0])
		var mid: float = (float(sg2[0]) + float(sg2[1])) * 0.5
		var anchor: Node3D = Node3D.new()
		anchor.transform = _frame(side, mid, W, D)
		root.add_child(anchor)
		sb._box(anchor, Vector3(la, 0.92, 0.012), Vector3(0, 0.46 + 0.1, 0.0), lower, false)
		sb._box(anchor, Vector3(la, 0.045, 0.03), Vector3(0, 1.03, 0.01), rail, false)
	var top: Node3D = Node3D.new()
	top.transform = _frame(side, 0.0, W, D)
	root.add_child(top)
	sb._box(top, Vector3(length, 0.08, 0.04), Vector3(0, H - 0.04, 0.012), "#" + wall_col.lightened(0.25).to_html(false), false)
	# curtains on windows
	for h2: Array in holes:
		if str(h2[4]) != "window":
			continue
		var wa: float = (float(h2[0]) + float(h2[1])) * 0.5
		var ww: float = float(h2[1]) - float(h2[0])
		var cn: Node3D = Node3D.new()
		cn.transform = _frame(side, wa, W, D)
		root.add_child(cn)
		var ccol: String = ART_COLORS[rng.randi_range(0, ART_COLORS.size() - 1)] if theme != "old" else "#5a1820"
		var ctop: float = minf(H - 0.1, float(h2[3]) + 0.18)
		var cbot: float = maxf(0.35, float(h2[2]) - 0.25)
		sb._box(cn, Vector3(ww + 0.6, 0.035, 0.035), Vector3(0, ctop, 0.10), "#5b4a3a", false)
		for sx: float in [-1.0, 1.0]:
			var panel: MeshInstance3D = sb._box(cn, Vector3(0.30, ctop - cbot, 0.05), Vector3(sx * (ww * 0.5 + 0.12), (ctop + cbot) * 0.5, 0.08), "#" + Color(ccol).lightened(0.35).to_html(false), false)
			panel.name = "Curtain"
			for f: int in range(3):
				sb._box(cn, Vector3(0.012, ctop - cbot - 0.04, 0.012), Vector3(sx * (ww * 0.5 + 0.12) - 0.10 + f * 0.10, (ctop + cbot) * 0.5, 0.108), "#" + Color(ccol).to_html(false), false)
		n += 1
	# decor slots along the wall
	var a: float = -length / 2.0 + 0.9
	var words: Array = WORDS.get(theme, WORDS["generic"])
	while a < length / 2.0 - 0.9:
		var kind_roll: float = rng.randf()
		var w: float = rng.randf_range(0.55, 0.95)
		var y0: float = 1.30
		var y1: float = 2.05
		var shelf: bool = kind_roll < 0.18
		if shelf:
			w = 0.9
			y0 = 1.55
			y1 = 1.95
		if y1 > H - 0.25:
			y1 = H - 0.25
		if y1 - y0 < 0.3 or _blocked_by_holes(holes, a - w * 0.5, a + w * 0.5, y0, y1, 0.25) or _tall_in_front(sb, side, a, w * 0.5, W, D):
			a += 0.7
			continue
		if rng.randf() < 0.22:
			a += 1.1
			continue
		var an: Node3D = Node3D.new()
		an.transform = _frame(side, a, W, D)
		root.add_child(an)
		if shelf:
			_shelf(sb, an, w, y0, rng)
		elif kind_roll < 0.30:
			_clock(sb, an, y1 - 0.2)
		elif kind_roll < 0.62 and theme != "old":
			_poster(sb, an, w, y0, y1, str(words[rng.randi_range(0, words.size() - 1)]), rng)
		else:
			_picture(sb, an, w, y0, y1, rng)
		n += 1
		a += w + rng.randf_range(0.5, 1.2)
	return n


static func _poster(sb: RefCounted, an: Node3D, w: float, y0: float, y1: float, word: String, rng: RandomNumberGenerator) -> void:
	var h: float = minf(y1 - y0, w * 1.3)
	var cy: float = y0 + h * 0.5
	var bg: String = ART_COLORS[rng.randi_range(0, ART_COLORS.size() - 1)]
	sb._box(an, Vector3(w, h, 0.012), Vector3(0, cy, 0.006), bg, false)
	# simple graphic: a disc and a band
	var c2: String = ART_COLORS[rng.randi_range(0, ART_COLORS.size() - 1)]
	sb._box(an, Vector3(w * 0.8, h * 0.18, 0.006), Vector3(0, cy - h * 0.25, 0.015), "#ffffff", false)
	var disc: MeshInstance3D = sb._cyl(an, w * 0.22, w * 0.22, 0.006, Vector3(0, cy + h * 0.12, 0.015), c2, 18)
	disc.rotation.x = PI / 2.0
	var lab: Label3D = sb._label(an, word, Vector3(0, cy - h * 0.25, 0.022), 48, "#20232b")
	lab.pixel_size = clampf(w / maxf(4.0, float(word.length())) / 40.0, 0.0012, 0.004)
	lab.rotation.y = 0.0


static func _picture(sb: RefCounted, an: Node3D, w: float, y0: float, y1: float, rng: RandomNumberGenerator) -> void:
	var h: float = minf(y1 - y0, w * 0.75)
	var cy: float = y0 + 0.1 + h * 0.5
	var frame_col: String = ["#3b2b20", "#d6b25e", "#f4f1ec", "#20232b"][rng.randi_range(0, 3)]
	sb._box(an, Vector3(w + 0.08, h + 0.08, 0.03), Vector3(0, cy, 0.015), frame_col, false)
	# landscape: sky, hill, sun
	sb._box(an, Vector3(w, h * 0.6, 0.01), Vector3(0, cy + h * 0.2, 0.032), ["#9ed8ff", "#ffc9a8", "#c9b6ff"][rng.randi_range(0, 2)], false)
	sb._box(an, Vector3(w, h * 0.4, 0.01), Vector3(0, cy - h * 0.3, 0.032), ["#6cc070", "#3d9a6a", "#e2b563"][rng.randi_range(0, 2)], false)
	var sun: MeshInstance3D = sb._cyl(an, h * 0.12, h * 0.12, 0.006, Vector3(w * 0.25, cy + h * 0.28, 0.04), "#ffe066", 16)
	sun.rotation.x = PI / 2.0


static func _clock(sb: RefCounted, an: Node3D, y: float) -> void:
	var face: MeshInstance3D = sb._cyl(an, 0.17, 0.17, 0.04, Vector3(0, y, 0.02), "#f8f6f0", 24)
	face.rotation.x = PI / 2.0
	var rim: MeshInstance3D = sb._cyl(an, 0.19, 0.19, 0.03, Vector3(0, y, 0.012), "#2b2f36", 24)
	rim.rotation.x = PI / 2.0
	var hh: MeshInstance3D = sb._box(an, Vector3(0.018, 0.09, 0.008), Vector3(0.02, y + 0.03, 0.045), "#20232b", false)
	hh.rotation.z = -0.6
	sb._box(an, Vector3(0.012, 0.13, 0.008), Vector3(0, y + 0.06, 0.047), "#c33", false)


static func _shelf(sb: RefCounted, an: Node3D, w: float, y: float, rng: RandomNumberGenerator) -> void:
	sb._box(an, Vector3(w, 0.03, 0.22), Vector3(0, y, 0.11), "#8a6a4a")
	for sx: float in [-1.0, 1.0]:
		sb._box(an, Vector3(0.03, 0.12, 0.18), Vector3(sx * (w * 0.5 - 0.08), y - 0.07, 0.09), "#6d5238", false)
	var x: float = -w * 0.5 + 0.06
	while x < w * 0.5 - 0.12:
		if rng.randf() < 0.2:
			# small plant pot
			sb._box(an, Vector3(0.10, 0.09, 0.10), Vector3(x + 0.05, y + 0.06, 0.11), "#c56a45", false)
			sb._box(an, Vector3(0.12, 0.10, 0.12), Vector3(x + 0.05, y + 0.15, 0.11), "#4e9a52", false)
			x += 0.14
			continue
		var bw: float = rng.randf_range(0.035, 0.06)
		var bh: float = rng.randf_range(0.16, 0.24)
		sb._box(an, Vector3(bw, bh, 0.15), Vector3(x + bw * 0.5, y + 0.015 + bh * 0.5, 0.10), ART_COLORS[rng.randi_range(0, ART_COLORS.size() - 1)], false)
		x += bw + 0.008


static func _rug(sb: RefCounted, root: Node3D, W: float, D: float, theme: String, rng: RandomNumberGenerator) -> int:
	if theme in ["sport", "medical", "food", "shop"]:
		return 0
	var rw: float = clampf(W * 0.38, 1.6, 3.4)
	var rd: float = clampf(D * 0.32, 1.2, 2.6)
	# find a free rectangle near the centre (rugs are 1 cm thick: never an obstacle)
	for off: Vector2 in [Vector2.ZERO, Vector2(0, 0.8), Vector2(0, -0.8), Vector2(0.9, 0), Vector2(-0.9, 0)]:
		var c: Vector2 = off
		var free: bool = true
		for o: Dictionary in sb.obstacles:
			if str(o["id"]).begins_with("wall_"):
				continue
			var oc: Vector3 = sb._v3(o["center"])
			var os: Vector3 = sb._v3(o["size"])
			if absf(oc.x - c.x) < (os.x + rw) * 0.5 and absf(oc.z - c.y) < (os.z + rd) * 0.5:
				free = false
				break
		if free:
			var col: String = ART_COLORS[rng.randi_range(0, ART_COLORS.size() - 1)]
			sb._box(root, Vector3(rw, 0.008, rd), Vector3(c.x, 0.006, c.y), "#" + Color(col).lightened(0.25).to_html(false), false)
			sb._box(root, Vector3(rw - 0.25, 0.004, rd - 0.25), Vector3(c.x, 0.012, c.y), "#" + Color(col).darkened(0.05).to_html(false), false)
			sb._box(root, Vector3(rw - 0.55, 0.004, rd - 0.55), Vector3(c.x, 0.015, c.y), "#" + Color(col).lightened(0.45).to_html(false), false)
			return 1
	return 0


static func _corners(sb: RefCounted, root: Node3D, W: float, D: float, H: float, theme: String, rng: RandomNumberGenerator, wall_open: Dictionary) -> int:
	var n: int = 0
	var kinds: Array = ["plant", "lamp", "bin", "boxes", "plant"]
	if theme == "sport":
		kinds = ["bin", "boxes", "plant"]
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			var p: Vector3 = Vector3(cx * (W * 0.5 - 0.45), 0, cz * (D * 0.5 - 0.45))
			var ok: bool = true
			for sp: Dictionary in sb.spots:
				var spp: Vector3 = sb._v3(sp["position"])
				if Vector2(spp.x - p.x, spp.z - p.z).length() < 1.3:
					ok = false
			for o: Dictionary in sb.obstacles:
				if str(o["id"]).begins_with("wall_"):
					continue
				var oc: Vector3 = sb._v3(o["center"])
				var os: Vector3 = sb._v3(o["size"])
				if absf(oc.x - p.x) < os.x * 0.5 + 0.8 and absf(oc.z - p.z) < os.z * 0.5 + 0.8:
					ok = false
			# no corner prop next to a door
			for side: String in wall_open.keys():
				for h: Array in wall_open[side]:
					if str(h[4]) in ["door", "arch"] or bool(h[5]):
						var along_x: bool = side in ["north", "south"]
						var wall_near: bool = (side == "north" and cz < 0) or (side == "south" and cz > 0) or (side == "west" and cx < 0) or (side == "east" and cx > 0)
						var a: float = p.x if along_x else p.z
						if wall_near and a > float(h[0]) - 1.0 and a < float(h[1]) + 1.0:
							ok = false
			if not ok:
				continue
			var kind: String = str(kinds[rng.randi_range(0, kinds.size() - 1)])
			var r: Node3D = Node3D.new()
			r.position = p
			root.add_child(r)
			var sz: Vector3 = Vector3(0.5, 1.2, 0.5)
			match kind:
				"plant":
					sb._box(r, Vector3(0.38, 0.40, 0.38), Vector3(0, 0.20, 0), "#c56a45")
					sb._box(r, Vector3(0.42, 0.05, 0.42), Vector3(0, 0.41, 0), "#8a4a2f")
					for i: int in range(5):
						var lf: MeshInstance3D = sb._box(r, Vector3(0.16, 0.42, 0.06), Vector3(cos(i * 1.26) * 0.10, 0.72 + 0.05 * (i % 2), sin(i * 1.26) * 0.10), "#3f9a4e")
						lf.rotation = Vector3(sin(i * 1.26) * 0.5, i * 1.26, cos(i * 1.26) * -0.5)
					sb._box(r, Vector3(0.30, 0.30, 0.30), Vector3(0, 0.80, 0), "#4fb05e")
				"lamp":
					sb._cyl(r, 0.16, 0.18, 0.04, Vector3(0, 0.02, 0), "#2b2f36", 16)
					sb._cyl(r, 0.02, 0.02, 1.4, Vector3(0, 0.72, 0), "#2b2f36", 8)
					var shade: MeshInstance3D = sb._cyl(r, 0.15, 0.24, 0.28, Vector3(0, 1.52, 0), "#f6e7c1", 18)
					shade.material_override = sb._mat("#f6e7c1", 0.6, 1.0, 0.6)
					var lt: OmniLight3D = OmniLight3D.new()
					lt.position = Vector3(0, 1.45, 0)
					lt.omni_range = 2.6
					lt.light_energy = 0.35
					lt.light_color = Color("#ffd9a0")
					r.add_child(lt)
					sz = Vector3(0.48, 1.7, 0.48)
				"bin":
					sb._cyl(r, 0.18, 0.15, 0.48, Vector3(0, 0.24, 0), "#4f6b7a", 16)
					sb._cyl(r, 0.19, 0.19, 0.03, Vector3(0, 0.49, 0), "#3b5260", 16)
					sz = Vector3(0.4, 0.5, 0.4)
				"boxes":
					sb._box(r, Vector3(0.50, 0.40, 0.45), Vector3(0, 0.20, 0), "#c89b63")
					var b2: MeshInstance3D = sb._box(r, Vector3(0.38, 0.32, 0.36), Vector3(0.03, 0.56, -0.02), "#d6ab72")
					b2.rotation.y = 0.3
					sb._box(r, Vector3(0.51, 0.05, 0.12), Vector3(0, 0.40, 0), "#a07a48", false)
					sz = Vector3(0.55, 0.75, 0.5)
			sb.obstacles.append({"id": "decor_corner_%s_%s" % [("e" if cx > 0 else "w"), ("s" if cz > 0 else "n")], "center": sb._v3a(p + Vector3(0, sz.y * 0.5, 0)), "size": sb._v3a(sz), "decor": true})
			n += 1
	return n
