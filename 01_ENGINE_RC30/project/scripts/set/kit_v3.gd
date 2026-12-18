extends RefCounted
## Thu vien chi tiet V0.7: benh vien, trung tam thuong mai, sieu thi, nha hang, quan pho, bep, nong trai, cong truong, san bay, pho cua hang.

const K2: GDScript = preload("res://scripts/set/kit_v2.gd")
const PB3: GDScript = preload("res://scripts/set/prop_builder3.gd")
## V0.10: hang tren ke theo nhom (khong con toan khoi hop giong nhau)
const AISLES: Array = [["water_bottle", "juice_bottle", "milk_carton"], ["chips_bag", "cereal_box", "cookie_box", "chocolate_bar"],
	["canned_food", "instant_noodles", "cooking_oil"], ["detergent", "shampoo"], ["juice_bottle", "water_bottle", "cooking_oil"],
	["cereal_box", "chips_bag", "instant_noodles"]]
const PROD_W: Dictionary = {"water_bottle": 0.08, "juice_bottle": 0.09, "milk_carton": 0.09, "chips_bag": 0.19, "cereal_box": 0.2,
	"cookie_box": 0.19, "chocolate_bar": 0.17, "canned_food": 0.09, "instant_noodles": 0.12, "cooking_oil": 0.1, "detergent": 0.15,
	"shampoo": 0.09, "banana": 0.16, "orange": 0.09, "tomato": 0.08, "carrot": 0.19, "cabbage": 0.18, "egg_tray": 0.21, "meat_tray": 0.23, "fish_tray": 0.23}
const PROD_COL: Array[String] = ["", "#d0322b", "#2e86c1", "#27ae60", "#f2b51c", "#8e44ad"]
const METAL: String = "#5d6670"
const WOOD: String = "#a8774b"
const DARK: String = "#6e4a2f"
const PRODUCTS: Array[String] = ["#d0322b", "#f2b51c", "#2e86c1", "#27ae60", "#f07a2a", "#8e44ad", "#ffffff", "#e8909c"]


static func build(sb: RefCounted, r: Node3D, piece: String, col: String, text: String, spot_id: String, slot_id: String) -> bool:
	var rng: RandomNumberGenerator = sb._rng
	var c: String = col
	match piece:
		# ============================================================ benh vien
		"hospital_bed":
			PB_bed(sb, r, c)
			sb._add_spot(spot_id, "bed", sb._local_to_world(r, Vector3(0, 0, -0.1)), K2._rot(r) + 90.0, 1, 0.75)
		"curtain_screen":
			sb._box(r, Vector3(0.04, 0.04, 2.2), Vector3(0, 2.3, 0), METAL)
			for i: int in range(7):
				sb._box(r, Vector3(0.05, 1.9, 0.3), Vector3(sin(float(i) * 1.3) * 0.04, 1.3, -0.95 + i * 0.31), c if c != "" else "#9fd8d0")
		"iv_stand":
			sb._cyl(r, 0.2, 0.22, 0.04, Vector3(0, 0.02, 0), METAL, 10)
			sb._cyl(r, 0.015, 0.015, 1.9, Vector3(0, 0.95, 0), "#c9d3dc", 6)
			sb._box(r, Vector3(0.14, 0.2, 0.05), Vector3(0.08, 1.75, 0), "#dff1fa").material_override = sb._mat("#dff1fa", 0.1, 0.6)
		"medical_monitor":
			sb._cyl(r, 0.2, 0.22, 0.04, Vector3(0, 0.02, 0), METAL, 10)
			sb._cyl(r, 0.02, 0.02, 1.3, Vector3(0, 0.65, 0), METAL, 6)
			sb._box(r, Vector3(0.45, 0.35, 0.1), Vector3(0, 1.4, 0), "#22262b")
			var scr: MeshInstance3D = sb._box(r, Vector3(0.4, 0.3, 0.01), Vector3(0, 1.4, -0.055), "#1f8f5f", false)
			scr.material_override = sb._mat("#3fdf8f", 0.4, 1.0, 1.2)
		"reception_desk":
			sb._box(r, Vector3(3.0, 1.1, 0.8), Vector3(0, 0.55, 0), c if c != "" else "#e9eef2")
			sb._box(r, Vector3(3.1, 0.06, 0.9), Vector3(0, 1.12, 0), "#7fb7e6")
			sb._box(r, Vector3(0.45, 0.32, 0.05), Vector3(0.6, 1.35, 0.15), "#2b2f36")
			if text != "":
				K2._sign(sb, r, text, Vector3(0, 0.6, -0.42), 2.4, 0.4, "#2e86c1", "#ffffff", 48)
			sb._add_spot(spot_id, "counter", sb._local_to_world(r, Vector3(0, 0, -0.8)), K2._rot(r) + 180.0, 2)
		"waiting_chairs":
			sb._box(r, Vector3(2.4, 0.06, 0.5), Vector3(0, 0.44, 0), METAL)
			for i2: int in range(4):
				sb._box(r, Vector3(0.52, 0.08, 0.46), Vector3(-0.9 + i2 * 0.6, 0.5, 0), c if c != "" else "#2e86c1")
				sb._box(r, Vector3(0.52, 0.45, 0.06), Vector3(-0.9 + i2 * 0.6, 0.78, 0.22), c if c != "" else "#2e86c1")
			for lx: float in [-1.0, 1.0]:
				sb._box(r, Vector3(0.06, 0.44, 0.4), Vector3(lx, 0.22, 0), METAL)
			sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3.ZERO), K2._rot(r), 4, 0.5)
		"wheelchair":
			for sx: float in [-0.3, 0.3]:
				var w: MeshInstance3D = sb._cyl(r, 0.3, 0.3, 0.04, Vector3(sx, 0.3, 0.05), "#22262b", 16)
				w.rotation.z = PI / 2.0
			sb._box(r, Vector3(0.5, 0.06, 0.45), Vector3(0, 0.5, 0), c if c != "" else "#2e86c1")
			sb._box(r, Vector3(0.5, 0.5, 0.06), Vector3(0, 0.78, 0.22), c if c != "" else "#2e86c1")
		"hospital_building":
			K2._building(sb, r, 16.0, 9.0, 10.0, c if c != "" else "#f4f6f8", "#7fb7e6", "#8d969e", 3, text, "#d0322b", "#7fb7e6", 6)
			for d: Vector3 in [Vector3(1.6, 0.5, 0.1), Vector3(0.5, 1.6, 0.1)]:
				sb._box(r, d, Vector3(0, 7.9, -0.12), "#d0322b")
			sb._box(r, Vector3(5.0, 0.3, 3.0), Vector3(0, 3.1, -1.4), "#e9eef2")
			for sx2: float in [-2.3, 2.3]:
				sb._box(r, Vector3(0.25, 3.0, 0.25), Vector3(sx2, 1.5, -2.7), "#e9eef2")
		# ============================================================ trung tam thuong mai / sieu thi
		"shopfront_in", "shopfront":
			var outdoor: bool = piece == "shopfront"
			var wc: String = c if c != "" else ["#e2733a", "#2e86c1", "#27ae60", "#8e44ad", "#d0322b", "#f2b51c"][rng.randi() % 6]
			var w2: float = 6.0 if outdoor else 5.0
			var h2: float = 4.2 if outdoor else 3.2
			if outdoor:
				sb._box(r, Vector3(w2, h2, 6.0), Vector3(0, h2 / 2.0, 3.0), "#f2ece0")
				sb._box(r, Vector3(w2 + 0.2, 0.3, 6.2), Vector3(0, h2 + 0.15, 3.0), "#6e6a64")
			else:
				sb._box(r, Vector3(w2, h2, 0.2), Vector3(0, h2 / 2.0, 0.1), "#f2ece0")
			sb._box(r, Vector3(w2, 0.7, 0.2), Vector3(0, h2 - 0.6, -0.05), wc)
			K2._sign(sb, r, text, Vector3(0, h2 - 0.6, -0.16), w2 * 0.85, 0.55, wc, "#ffffff", 64)
			sb._box(r, Vector3(w2 - 0.6, 2.2, 0.05), Vector3(0, 1.2, -0.02), "#cfe8f5").material_override = sb._mat("#cfe8f5", 0.08, 0.45)
			for sx3: float in [-w2 / 2.0 + 0.15, w2 / 2.0 - 0.15]:
				sb._box(r, Vector3(0.3, h2 - 1.0, 0.25), Vector3(sx3, (h2 - 1.0) / 2.0, -0.05), wc)
			sb._box(r, Vector3(1.2, 2.2, 0.06), Vector3(0, 1.1, -0.06), "#a8d4e8").material_override = sb._mat("#a8d4e8", 0.1, 0.7)
			for i3: int in range(5):
				sb._box(r, Vector3(0.35, 0.45, 0.25), Vector3(-w2 * 0.33 + (i3 % 2) * 0.5, 0.25 + (i3 / 2) * 0.5, 0.3), PRODUCTS[rng.randi() % PRODUCTS.size()])
			if outdoor:
				for i4: int in range(int(w2)):
					var aw: MeshInstance3D = sb._box(r, Vector3(1.0, 0.05, 1.1), Vector3(-w2 / 2.0 + 0.5 + i4, 2.75, -0.5), wc if i4 % 2 == 0 else "#ffffff")
					aw.rotation.x = -0.35
			var ds: String = spot_id
			if ds != "":
				sb._add_spot(ds, "door", sb._local_to_world(r, Vector3(0, 0, -1.5 if outdoor else -0.9)), K2._rot(r) + 180.0)
		"escalator":
			var st: MeshInstance3D = sb._box(r, Vector3(1.2, 0.3, 7.0), Vector3(0, 2.0, 0), "#9aa4ad")
			st.rotation.x = 0.5
			for sx4: float in [-0.65, 0.65]:
				var rail: MeshInstance3D = sb._box(r, Vector3(0.1, 1.0, 7.2), Vector3(sx4, 2.5, 0), "#22262b")
				rail.rotation.x = 0.5
			sb._box(r, Vector3(1.6, 4.0, 2.0), Vector3(0, 2.0, -4.0), "#c9d3dc")
		"kiosk":
			sb._cyl(r, 1.0, 1.0, 1.0, Vector3(0, 0.5, 0), c if c != "" else "#f07a2a", 16)
			sb._cyl(r, 1.05, 1.05, 0.06, Vector3(0, 1.03, 0), "#ffffff", 16)
			sb._cyl(r, 0.06, 0.06, 1.5, Vector3(0, 1.8, 0), METAL, 6)
			sb._cyl(r, 1.2, 1.2, 0.15, Vector3(0, 2.6, 0), c if c != "" else "#f07a2a", 16)
			if text != "":
				K2._sign(sb, r, text, Vector3(0, 2.95, 0), 1.8, 0.4, "#ffffff", "#22262b", 40)
			sb._add_spot(spot_id, "counter", sb._local_to_world(r, Vector3(0, 0, -1.6)), K2._rot(r) + 180.0, 2)
		"grocery_shelf":
			sb._box(r, Vector3(3.0, 1.8, 0.05), Vector3(0, 0.9, 0), "#dfe6ee")
			for sxe: float in [-1.5, 1.5]:
				sb._box(r, Vector3(0.05, 1.85, 0.7), Vector3(sxe, 0.92, 0), "#c9d3dc")
			sb._box(r, Vector3(3.0, 0.12, 0.7), Vector3(0, 0.06, 0), "#c9d3dc")
			var aisle: Array = AISLES[rng.randi() % AISLES.size()]
			var lvl: int = 0
			for sy: float in [0.3, 0.75, 1.2, 1.65]:
				sb._box(r, Vector3(2.96, 0.03, 0.66), Vector3(0, sy - 0.15, 0), "#c9d3dc")
				sb._box(r, Vector3(2.96, 0.05, 0.02), Vector3(0, sy - 0.16, 0.335), "#f2b51c")
				for side: float in [1.0, -1.0]:
					for section: int in range(2):
						var model: String = str(aisle[(lvl + section + (0 if side > 0 else 1)) % aisle.size()])
						var colr: String = PROD_COL[(lvl + section * 2 + int(absf(r.position.x))) % PROD_COL.size()]
						var w: float = float(PROD_W.get(model, 0.12)) + 0.025
						var lo: float = -1.4 if section == 0 else 0.04
						var hi: float = -0.04 if section == 0 else 1.4
						# Preserve a clear reach slot at the centre of the second front shelf.
						if side > 0 and lvl == 1:
							lo = maxf(lo, 0.20) if section == 1 else lo
							hi = minf(hi, -0.20) if section == 0 else hi
						var x: float = lo + w * 0.5
						var template: Node3D = null
						while x <= hi - w * 0.5:
							var pn: Node3D
							if template == null:
								pn = PB3.build(model, colr)
								template = pn
							else:
								pn = template.duplicate(0) as Node3D
							pn.position = Vector3(x, sy - 0.135, 0.18 * side)
							pn.rotation.y = PI if side > 0 else 0.0
							r.add_child(pn)
							x += w
						# Shelf-edge price cards; no floating UI or real brand marks.
						var tag_x: float = -0.72 if section == 0 else 0.72
						sb._box(r, Vector3(0.16, 0.035, 0.004), Vector3(tag_x, sy - 0.16, side * 0.35), "#f8f4df", false)
				lvl += 1
			if spot_id != "":
				sb._add_spot(spot_id, "stand", sb._local_to_world(r, Vector3(0, 0, 0.85)), K2._rot(r), 2)
			if slot_id != "":
				sb._add_slot(slot_id, sb._local_to_world(r, Vector3(0, 0.615, 0.3)), ["grocery", "small"])
		"produce_stand":
			sb._box(r, Vector3(2.4, 0.7, 1.0), Vector3(0, 0.35, 0), WOOD)
			var fruits: Array = ["banana", "orange", "tomato", "carrot", "cabbage", "orange"]
			for i: int in range(6):
				var cx: float = -0.8 + float(i % 3) * 0.8
				var cz: float = -0.22 if i < 3 else 0.25
				# Open produce crates with a solid base and four separate rims.
				var base_y: float = 0.70 + (0.12 if i < 3 else 0.0)
				if i < 3:
					sb._box(r, Vector3(0.74, 0.12, 0.44), Vector3(cx, 0.76, cz), "#a97f51")
				sb._box(r, Vector3(0.74, 0.03, 0.44), Vector3(cx, base_y + 0.015, cz), "#c99a5b")
				for dx: float in [-0.35, 0.35]:
					sb._box(r, Vector3(0.035, 0.12, 0.44), Vector3(cx + dx, base_y + 0.08, cz), "#a67b46")
				for dz: float in [-0.20, 0.20]:
					sb._box(r, Vector3(0.70, 0.10, 0.035), Vector3(cx, base_y + 0.07, cz + dz), "#b58a52")
				var fm: String = fruits[i]
				var fw: float = float(PROD_W.get(fm, 0.1)) * 0.85
				var fx: float = -0.24
				var fruit_template: Node3D = null
				while fx <= 0.24:
					var fz: float = -0.12
					while fz <= 0.12:
						var fp: Node3D
						if fruit_template == null:
							fp = PB3.build(fm, "")
							fruit_template = fp
						else:
							fp = fruit_template.duplicate(0) as Node3D
						fp.position = Vector3(cx + fx, base_y + 0.03, cz + fz)
						fp.rotation.y = float((i * 7 + int(fx * 10)) % 5) * 0.6
						r.add_child(fp)
						fz += maxf(0.11, fw)
					fx += maxf(0.11, fw)
			if spot_id != "":
				sb._add_spot(spot_id, "stand", sb._local_to_world(r, Vector3(0, 0, 0.85)), K2._rot(r), 2)
			if slot_id != "":
				sb._add_slot(slot_id, sb._local_to_world(r, Vector3(0.3, 0.92, 0.42)), ["grocery", "small"])
		"fridge_case":
			sb._box(r, Vector3(2.4, 2.1, 0.06), Vector3(0, 1.05, 0.42), "#e9eef2")
			for sxf: float in [-1.2, 1.2]:
				sb._box(r, Vector3(0.06, 2.1, 0.8), Vector3(sxf, 1.05, 0.05), "#e9eef2")
			sb._box(r, Vector3(2.4, 0.3, 0.8), Vector3(0, 0.15, 0.05), "#e9eef2")
			sb._box(r, Vector3(2.4, 0.12, 0.8), Vector3(0, 2.04, 0.05), "#e9eef2")
			for sy4: float in [0.38, 0.88, 1.38]:
				sb._box(r, Vector3(2.3, 0.03, 0.7), Vector3(0, sy4, 0.05), "#c9d3dc")
			var fridge_rows: Array = ["milk_carton", "egg_tray", "meat_tray"] if rng.randf() < 0.5 else ["juice_bottle", "fish_tray", "meat_tray"]
			for ri: int in range(3):
				var fmod: String = fridge_rows[ri]
				var fw2: float = float(PROD_W.get(fmod, 0.12)) + 0.03
				var fx2: float = -1.08 + fw2 * 0.5
				var fridge_template: Node3D = null
				while fx2 < 1.08 - fw2 * 0.5:
					var fp2: Node3D
					if fridge_template == null:
						fp2 = PB3.build(fmod, "")
						fridge_template = fp2
					else:
						fp2 = fridge_template.duplicate(0) as Node3D
					fp2.position = Vector3(fx2, [0.395, 0.895, 1.395][ri], 0.05)
					fp2.rotation.y = PI
					r.add_child(fp2)
					fx2 += fw2
			sb._box(r, Vector3(2.3, 1.8, 0.04), Vector3(0, 1.05, -0.36), "#dff1fa").material_override = sb._mat("#dff1fa", 0.08, 0.3)
			sb._box(r, Vector3(2.3, 0.2, 0.05), Vector3(0, 2.0, -0.37), "#2e86c1")
		"checkout_counter":
			sb._box(r, Vector3(0.9, 0.9, 2.4), Vector3(0, 0.45, 0), c if c != "" else "#2e86c1")
			sb._box(r, Vector3(0.6, 0.04, 1.6), Vector3(0, 0.92, 0.3), "#22262b")
			sb._box(r, Vector3(0.4, 0.3, 0.35), Vector3(0, 1.08, -0.8), "#2b2f36")
			sb._box(r, Vector3(0.3, 0.2, 0.02), Vector3(0, 1.3, -0.9), "#7fe0c0", false)
			sb._cyl(r, 0.03, 0.03, 1.2, Vector3(0.35, 1.5, -1.1), METAL, 6)
			K2._sign(sb, r, text if text != "" else "1", Vector3(0.35, 2.15, -1.1), 0.3, 0.3, "#f2b51c", "#22262b", 40)
			sb._add_spot(spot_id, "counter", sb._local_to_world(r, Vector3(0.75, 0, 0)), K2._rot(r) - 90.0)
			if slot_id != "":
				sb._add_slot(slot_id, sb._local_to_world(r, Vector3(0.25, 0.945, 0.3)), ["grocery", "small", "container", "paper"])
		"shopping_cart":
			var cart: Node3D = PB3.build("shopping_cart", "")
			r.add_child(cart)
		# ============================================================ nha hang / quan an
		"dining_table":
			sb._box(r, Vector3(1.4, 0.06, 0.9), Vector3(0, 0.75, 0), "#ffffff")
			sb._box(r, Vector3(1.44, 0.25, 0.94), Vector3(0, 0.66, 0), c if c != "" else "#d0322b")
			sb._cyl(r, 0.06, 0.06, 0.72, Vector3(0, 0.36, 0), DARK, 8)
			for sz2: float in [-1.0, 1.0]:
				for sx5: float in [-0.35, 0.35]:
					K2._chair(sb, r, Vector3(sx5, 0, sz2 * 0.7), "#6e4a2f", 0.0 if sz2 > 0 else 180.0)
			for sx6: float in [-0.35, 0.35]:
				sb._cyl(r, 0.11, 0.11, 0.015, Vector3(sx6, 0.79, 0.2), "#f4f1e8", 14)
			sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3(0, 0, 0.7)), K2._rot(r), 2, 0.42)
			sb._add_slot(slot_id, sb._local_to_world(r, Vector3(0, 0.79, 0)), ["small", "food"])
		"open_kitchen":
			sb._box(r, Vector3(4.0, 0.95, 0.8), Vector3(0, 0.475, 0), "#c9d3dc")
			sb._box(r, Vector3(4.1, 0.06, 0.9), Vector3(0, 0.97, 0), "#9aa4ad")
			for i7: int in range(3):
				sb._cyl(r, 0.2, 0.18, 0.18, Vector3(-1.2 + i7 * 0.9, 1.1, 0.1), "#5d6670", 12)
			sb._box(r, Vector3(4.0, 0.5, 0.9), Vector3(0, 2.6, 0.1), "#9aa4ad")
			sb._box(r, Vector3(4.0, 0.06, 0.5), Vector3(0, 1.55, -0.25), "#e9eef2")
			sb._add_spot(spot_id, "counter", sb._local_to_world(r, Vector3(0, 0, -0.8)), K2._rot(r) + 180.0, 2)
		"steel_table_low":
			sb._box(r, Vector3(0.9, 0.04, 0.6), Vector3(0, 0.6, 0), "#c9d3dc")
			for lx2: float in [-0.4, 0.4]:
				for lz2: float in [-0.25, 0.25]:
					sb._box(r, Vector3(0.03, 0.6, 0.03), Vector3(lx2, 0.3, lz2), METAL)
			var sc: Array[String] = ["#d0322b", "#2e86c1", "#d0322b", "#2e86c1"]
			var i8: int = 0
			for p: Vector3 in [Vector3(-0.25, 0, 0.55), Vector3(0.25, 0, 0.55), Vector3(-0.25, 0, -0.55), Vector3(0.25, 0, -0.55)]:
				sb._cyl(r, 0.15, 0.17, 0.35, p + Vector3(0, 0.175, 0), c if c != "" else sc[i8], 10)
				i8 += 1
			sb._box(r, Vector3(0.15, 0.12, 0.08), Vector3(0.3, 0.68, 0), "#2f7d4a")
			# V0.9: 2 nguoi ngoi doi dien nhau (khong chung mot ghe dau)
			var fr: float = K2._rot(r)
			sb._add_spot(spot_id, "sit", sb._local_to_world(r, Vector3(0, 0, 0.55)), fr, 2, 0.35,
				[[sb._local_to_world(r, Vector3(-0.25, 0, 0.55)), fr], [sb._local_to_world(r, Vector3(0.25, 0, -0.55)), fr + 180.0],
				[sb._local_to_world(r, Vector3(0.25, 0, 0.55)), fr], [sb._local_to_world(r, Vector3(-0.25, 0, -0.55)), fr + 180.0]])
			sb._add_slot(slot_id, sb._local_to_world(r, Vector3(-0.1, 0.62, 0)), ["small", "food"])
		"noodle_stall":
			sb._box(r, Vector3(2.0, 0.9, 0.9), Vector3(0, 0.45, 0), c if c != "" else "#2e86c1")
			sb._box(r, Vector3(1.2, 0.6, 0.7), Vector3(-0.35, 1.2, 0), "#dff1fa").material_override = sb._mat("#dff1fa", 0.08, 0.35)
			sb._cyl(r, 0.32, 0.32, 0.55, Vector3(0.6, 1.17, 0), "#9aa4ad", 16)
			sb._cyl(r, 0.3, 0.3, 0.02, Vector3(0.6, 1.45, 0), "#e8c48a", 16)
			for wx2: float in [-0.8, 0.8]:
				sb._cyl(r, 0.2, 0.2, 0.06, Vector3(wx2, 0.12, -0.5), "#22262b", 10).rotation.z = PI / 2.0
			for sx7: float in [-0.95, 0.95]:
				sb._box(r, Vector3(0.05, 1.6, 0.05), Vector3(sx7, 1.7, 0.4), METAL)
			K2._sign(sb, r, text if text != "" else "PHỞ", Vector3(0, 2.4, 0.4), 2.0, 0.5, "#d0322b", "#ffe27a", 64)
			sb._add_spot(spot_id, "counter", sb._local_to_world(r, Vector3(0, 0, -0.9)), K2._rot(r) + 180.0, 2)
		"red_lanterns":
			for i9: int in range(5):
				var x2: float = -2.0 + i9 * 1.0
				sb._cyl(r, 0.005, 0.005, 0.4, Vector3(x2, 2.6, 0), "#22262b", 4)
				var lan: MeshInstance3D = sb._sphere(r, 0.2, Vector3(x2, 2.3, 0), "#d0322b")
				lan.scale = Vector3(1.0, 1.2, 1.0)
				lan.material_override = sb._mat("#e04030", 0.5, 1.0, 0.8)
				lan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sb._box(r, Vector3(4.2, 0.03, 0.03), Vector3(0, 2.8, 0), "#22262b", false)
		"kitchen_counter":
			sb._box(r, Vector3(2.4, 0.9, 0.6), Vector3(0, 0.45, 0), c if c != "" else "#f4f1e8")
			sb._box(r, Vector3(2.45, 0.05, 0.65), Vector3(0, 0.92, 0), "#6b6f75")
			for i10: int in range(4):
				sb._box(r, Vector3(0.02, 0.8, 0.02), Vector3(-0.9 + i10 * 0.6, 0.45, -0.31), "#c9c2b0", false)
			sb._box(r, Vector3(0.6, 0.03, 0.4), Vector3(-0.6, 0.95, 0), "#9aa4ad")
			sb._cyl(r, 0.02, 0.02, 0.3, Vector3(-0.6, 1.1, 0.2), "#c9d3dc", 6)
			for bx: float in [0.45, 0.85]:
				for bz: float in [-0.12, 0.12]:
					sb._cyl(r, 0.1, 0.1, 0.01, Vector3(bx, 0.95, bz), "#22262b", 12)
			sb._box(r, Vector3(2.4, 0.7, 0.35), Vector3(0, 2.0, 0.12), c if c != "" else "#f4f1e8")
			sb._add_spot(spot_id, "counter", sb._local_to_world(r, Vector3(0, 0, -0.7)), K2._rot(r) + 180.0)
		"fridge":
			sb._box(r, Vector3(0.8, 1.9, 0.7), Vector3(0, 0.95, 0), c if c != "" else "#dfe6ee")
			sb._box(r, Vector3(0.8, 0.02, 0.02), Vector3(0, 1.3, -0.36), "#9aa4ad", false)
			sb._box(r, Vector3(0.04, 0.4, 0.05), Vector3(0.3, 1.55, -0.37), "#9aa4ad")
			sb._box(r, Vector3(0.04, 0.3, 0.05), Vector3(0.3, 1.0, -0.37), "#9aa4ad")
			sb._box(r, Vector3(0.15, 0.15, 0.01), Vector3(-0.15, 1.6, -0.36), "#f2b51c", false)
		# ============================================================ nha / nong trai
		"dog_house":
			sb._box(r, Vector3(1.0, 0.8, 1.2), Vector3(0, 0.4, 0), c if c != "" else "#c0392b")
			var roof: MeshInstance3D = MeshInstance3D.new()
			var pm: PrismMesh = PrismMesh.new()
			pm.size = Vector3(1.2, 0.5, 1.3)
			roof.mesh = pm
			roof.position = Vector3(0, 1.05, 0)
			roof.material_override = sb._mat("#5a3d2e")
			r.add_child(roof)
			sb._box(r, Vector3(0.5, 0.55, 0.02), Vector3(0, 0.3, -0.61), "#2b1a10")
		"garden_rows", "crop_rows":
			var big: bool = piece == "crop_rows"
			var rows: int = 6 if big else 3
			for i11: int in range(rows):
				sb._box(r, Vector3(4.0 if big else 2.4, 0.2, 0.5), Vector3(0, 0.1, -float(rows - 1) * 0.45 + i11 * 0.9), "#7a5a3a")
				var x3: float = -1.8 if big else -1.0
				while x3 < (1.9 if big else 1.1):
					sb._sphere(r, 0.16, Vector3(x3, 0.32, -float(rows - 1) * 0.45 + i11 * 0.9), c if c != "" else (["#4f9a45", "#86b24f", "#e2733a"][i11 % 3]))
					x3 += 0.4
		"clothesline":
			for sx8: float in [-1.6, 1.6]:
				sb._box(r, Vector3(0.08, 1.8, 0.08), Vector3(sx8, 0.9, 0), DARK)
			sb._box(r, Vector3(3.2, 0.015, 0.015), Vector3(0, 1.75, 0), "#ffffff", false)
			for i12: int in range(4):
				sb._box(r, Vector3(0.45, 0.55, 0.02), Vector3(-1.1 + i12 * 0.7, 1.45, 0), PRODUCTS[(i12 * 3) % PRODUCTS.size()])
		"barn":
			var bc: String = c if c != "" else "#b83a32"
			sb._box(r, Vector3(8.0, 4.0, 10.0), Vector3(0, 2.0, 5.0), bc)
			var br: MeshInstance3D = MeshInstance3D.new()
			var pm2: PrismMesh = PrismMesh.new()
			pm2.size = Vector3(8.6, 2.8, 10.4)
			br.mesh = pm2
			br.position = Vector3(0, 5.4, 5.0)
			br.material_override = sb._mat("#5a5a5a")
			r.add_child(br)
			sb._box(r, Vector3(3.2, 3.2, 0.1), Vector3(0, 1.6, -0.05), "#7a2a22")
			for d2: float in [-1.0, 1.0]:
				var xb: MeshInstance3D = sb._box(r, Vector3(0.15, 4.4, 0.05), Vector3(0, 1.6, -0.12), "#ffffff")
				xb.rotation.z = d2 * 0.78
			sb._box(r, Vector3(3.4, 0.15, 0.06), Vector3(0, 3.25, -0.1), "#ffffff")
			sb._box(r, Vector3(1.4, 1.0, 0.1), Vector3(0, 5.0, -0.06), "#7a2a22")
			if text != "":
				K2._sign(sb, r, text, Vector3(0, 3.7, -0.1), 3.0, 0.5, "#ffffff", "#b83a32", 48)
		"wood_fence":
			for i13: int in range(5):
				sb._box(r, Vector3(0.12, 1.1, 0.12), Vector3(-2.0 + i13, 0.55, 0), c if c != "" else "#8a5a34")
			for fy: float in [0.4, 0.85]:
				sb._box(r, Vector3(4.1, 0.1, 0.06), Vector3(0, fy, 0.05), c if c != "" else "#8a5a34")
		"haystack":
			sb._box(r, Vector3(1.2, 0.6, 0.8), Vector3(0, 0.3, 0), "#e8c45a")
			sb._box(r, Vector3(1.0, 0.55, 0.7), Vector3(0.1, 0.87, 0), "#dcb44a")
			sb._box(r, Vector3(1.22, 0.04, 0.82), Vector3(0, 0.35, 0), "#c9a03a", false)
		"chicken_coop":
			sb._box(r, Vector3(1.8, 1.2, 1.4), Vector3(0, 0.9, 0), c if c != "" else "#f2d0a4")
			for lx3: float in [-0.8, 0.8]:
				for lz3: float in [-0.6, 0.6]:
					sb._box(r, Vector3(0.08, 0.3, 0.08), Vector3(lx3, 0.15, lz3), DARK)
			var cr: MeshInstance3D = MeshInstance3D.new()
			var pm3: PrismMesh = PrismMesh.new()
			pm3.size = Vector3(2.0, 0.7, 1.6)
			cr.mesh = pm3
			cr.position = Vector3(0, 1.85, 0)
			cr.material_override = sb._mat("#b83a32")
			r.add_child(cr)
			sb._box(r, Vector3(0.4, 0.4, 0.02), Vector3(0, 0.7, -0.71), "#2b1a10")
			var ramp: MeshInstance3D = sb._box(r, Vector3(0.35, 0.03, 0.7), Vector3(0, 0.3, -0.95), WOOD)
			ramp.rotation.x = -0.6
		"water_trough":
			sb._box(r, Vector3(1.8, 0.5, 0.6), Vector3(0, 0.25, 0), "#8d969e")
			sb._box(r, Vector3(1.7, 0.02, 0.5), Vector3(0, 0.45, 0), "#4fa3d9").material_override = sb._mat("#4fa3d9", 0.05, 0.85)
		"mud_pen":
			sb._box(r, Vector3(5.0, 0.02, 4.0), Vector3(0, 0.012, 0), "#7a5a3a", false)
			for sx9: float in [-2.5, 2.5]:
				for i14: int in range(5):
					sb._box(r, Vector3(0.1, 0.9, 0.1), Vector3(sx9, 0.45, -2.0 + i14), "#8a5a34")
				sb._box(r, Vector3(0.06, 0.08, 4.0), Vector3(sx9, 0.7, 0), "#8a5a34")
			for i15: int in range(6):
				sb._box(r, Vector3(0.1, 0.9, 0.1), Vector3(-2.5 + i15, 0.45, 2.0), "#8a5a34")
			sb._box(r, Vector3(5.0, 0.08, 0.06), Vector3(0, 0.7, 2.0), "#8a5a34")
		"windmill":
			sb._cyl(r, 0.6, 1.4, 7.0, Vector3(0, 3.5, 0), "#e9e2d0", 8)
			var hub: Node3D = Node3D.new()
			hub.name = "Rotor"
			hub.position = Vector3(0, 6.5, -1.4)
			r.add_child(hub)
			for k: int in range(4):
				var blade: MeshInstance3D = sb._box(hub, Vector3(0.5, 3.2, 0.06), Vector3(0, 1.6, 0), "#ffffff")
				blade.position = Vector3(sin(k * PI / 2.0) * 1.6, cos(k * PI / 2.0) * 1.6, 0)
				blade.rotation.z = -k * PI / 2.0
		# ============================================================ cong truong
		"tower_crane":
			for i16: int in range(12):
				var y: float = 0.5 + i16 * 1.0
				for sx10: float in [-0.5, 0.5]:
					for sz3: float in [-0.5, 0.5]:
						sb._box(r, Vector3(0.12, 1.0, 0.12), Vector3(sx10, y, sz3), "#f2b51c")
				sb._box(r, Vector3(1.1, 0.08, 0.08), Vector3(0, y + 0.5, -0.5), "#f2b51c").rotation.z = 0.7
			sb._box(r, Vector3(1.4, 1.0, 1.4), Vector3(0, 12.5, 0), "#f2b51c")
			sb._box(r, Vector3(0.6, 0.6, 16.0), Vector3(0, 13.3, -4.0), "#f2b51c")
			sb._box(r, Vector3(1.6, 1.2, 1.6), Vector3(0, 13.1, 3.5), "#5d6670")
			sb._box(r, Vector3(0.03, 7.0, 0.03), Vector3(0, 9.6, -9.0), "#22262b", false)
			sb._box(r, Vector3(1.4, 0.6, 1.0), Vector3(0, 5.8, -9.0), "#8d969e")
		"scaffold_frame":
			for fl: int in range(3):
				var y2: float = fl * 3.0
				sb._box(r, Vector3(10.0, 0.25, 7.0), Vector3(0, y2 + 0.12, 3.5), "#b8b2a6")
				for px: float in [-4.8, -1.6, 1.6, 4.8]:
					for pz: float in [0.2, 6.8]:
						sb._box(r, Vector3(0.35, 3.0, 0.35), Vector3(px, y2 + 1.5, pz), "#9b9a96")
			for i17: int in range(8):
				sb._box(r, Vector3(0.06, 9.5, 0.06), Vector3(-5.0 + i17 * 1.4, 4.75, -0.5), "#5d6670")
			for sy3: float in [1.5, 3.0, 4.5, 6.0, 7.5]:
				sb._box(r, Vector3(10.0, 0.06, 0.06), Vector3(0, sy3, -0.5), "#5d6670")
				sb._box(r, Vector3(10.0, 0.05, 0.6), Vector3(0, sy3 - 0.03, -0.75), WOOD)
		"traffic_cone":
			sb._cyl(r, 0.03, 0.2, 0.7, Vector3(0, 0.35, 0), "#f07a2a", 10)
			sb._cyl(r, 0.1, 0.13, 0.12, Vector3(0, 0.38, 0), "#ffffff", 10)
			sb._box(r, Vector3(0.45, 0.04, 0.45), Vector3(0, 0.02, 0), "#f07a2a")
		"road_barrier":
			for sx11: float in [-0.9, 0.9]:
				sb._box(r, Vector3(0.08, 1.0, 0.4), Vector3(sx11, 0.5, 0), "#8d969e")
			for i18: int in range(6):
				sb._box(r, Vector3(0.33, 0.3, 0.06), Vector3(-0.83 + i18 * 0.33, 0.85, 0), "#d0322b" if i18 % 2 == 0 else "#ffffff")
		"pipe_stack":
			for i19: int in range(6):
				var row: int = 0 if i19 < 3 else 1
				var pp: MeshInstance3D = sb._cyl(r, 0.25, 0.25, 4.0, Vector3(-0.5 + (i19 % 3) * 0.5 + row * 0.25, 0.25 + row * 0.43, 0), "#8d969e", 12)
				pp.rotation.x = PI / 2.0
		"sand_pile":
			sb._sphere(r, 1.6, Vector3(0, 0.0, 0), c if c != "" else "#d9b46a").scale = Vector3(1.0, 0.7, 1.2)
		# ============================================================ san bay
		"terminal_building":
			K2._building(sb, r, 24.0, 7.0, 12.0, c if c != "" else "#dfe6ee", "#7fb7e6", "#8d969e", 2, text, "#2e6db4", "#7fb7e6", 8)
			sb._box(r, Vector3(22.0, 4.0, 0.1), Vector3(0, 3.5, -0.08), "#bfe3f5").material_override = sb._mat("#9fcbe6", 0.1, 0.7)
		"control_tower":
			sb._cyl(r, 1.2, 1.6, 16.0, Vector3(0, 8.0, 0), "#e9eef2", 12)
			sb._cyl(r, 3.0, 2.2, 2.4, Vector3(0, 17.2, 0), "#9fcbe6", 12).material_override = sb._mat("#7fb7e6", 0.1, 0.9)
			sb._cyl(r, 3.2, 3.2, 0.4, Vector3(0, 18.6, 0), "#5d6670", 12)
			sb._cyl(r, 0.05, 0.05, 2.0, Vector3(0, 19.8, 0), "#22262b", 6)
		"luggage_cart":
			sb._box(r, Vector3(1.6, 0.15, 2.6), Vector3(0, 0.45, 0), "#5d6670")
			for i20: int in range(5):
				sb._box(r, Vector3(0.6, 0.4, 0.8), Vector3(-0.35 + (i20 % 2) * 0.7, 0.75, -0.8 + (i20 / 2) * 0.85), PRODUCTS[i20 % PRODUCTS.size()])
			for wx3: float in [-0.7, 0.7]:
				for wz3: float in [-1.0, 1.0]:
					sb._cyl(r, 0.18, 0.18, 0.12, Vector3(wx3, 0.18, wz3), "#22262b", 10).rotation.z = PI / 2.0
		"runway_marks":
			for i21: int in range(10):
				sb._box(r, Vector3(0.5, 0.01, 4.0), Vector3(0, 0.02, -24.0 + i21 * 5.5), "#ffffff", false)
			for sx12: float in [-9.0, 9.0]:
				sb._box(r, Vector3(0.3, 0.01, 54.0), Vector3(sx12, 0.02, 0), "#f2b51c", false)
		_:
			return false
	return true


static func PB_bed(sb: RefCounted, r: Node3D, c: String) -> void:
	sb._box(r, Vector3(1.0, 0.12, 2.1), Vector3(0, 0.6, 0), "#c9d3dc")
	sb._box(r, Vector3(0.96, 0.15, 2.0), Vector3(0, 0.73, 0), "#ffffff")
	sb._box(r, Vector3(0.98, 0.08, 1.3), Vector3(0, 0.82, -0.3), c if c != "" else "#7fb7e6")
	sb._box(r, Vector3(0.6, 0.12, 0.35), Vector3(0, 0.86, 0.75), "#ffffff")
	sb._box(r, Vector3(1.0, 0.9, 0.06), Vector3(0, 0.9, 1.05), "#9aa4ad")
	for sx: float in [-0.52, 0.52]:
		sb._box(r, Vector3(0.04, 0.25, 1.0), Vector3(sx, 0.9, 0.1), "#9aa4ad")
	for lx: float in [-0.45, 0.45]:
		for lz: float in [-0.95, 0.95]:
			sb._box(r, Vector3(0.05, 0.55, 0.05), Vector3(lx, 0.28, lz), "#9aa4ad")
