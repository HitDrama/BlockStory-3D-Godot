extends RefCounted
## RC06: Original stylized set dressing, local coordinates, bounded to existing fixtures.
## Decorations are not independent interactive assets. Existing anchors and paths stay intact.

static func dress(sb: RefCounted, r: Node3D, piece: String, index: int) -> void:
	match piece:
		"desk_student":
			# Back corner: leave the central desk prop slot open.
			sb._box(r, Vector3(0.18, 0.018, 0.20), Vector3(-0.29, 0.774, -0.09), "#397c89")
			sb._box(r, Vector3(0.16, 0.012, 0.18), Vector3(-0.29, 0.789, -0.09), "#f6eddb")
			sb._box(r, Vector3(0.012, 0.012, 0.15), Vector3(-0.15, 0.772, -0.10), "#d4a64e").rotation.y = 0.27
		"teacher_desk":
			for x: float in [0.52, -0.52]:
				for y: float in [0.22, 0.46, 0.65]:
					sb._box(r, Vector3(0.42, 0.012, 0.018), Vector3(x, y, -0.356), "#684832", false)
					sb._box(r, Vector3(0.13, 0.025, 0.025), Vector3(x, y - 0.055, -0.37), "#b8a58b", false)
		"locker_row":
			for i: int in range(4):
				sb._box(r, Vector3(0.15, 0.08, 0.012), Vector3(-0.75 + i * 0.5, 1.28, -0.232), "#dfded2", false)
				var number: Label3D = sb._label(r, str(i + 1).pad_zeros(2), Vector3(-0.75 + i * 0.5, 1.28, -0.242), 28, "#324552")
				number.rotation.y = PI
				number.pixel_size = 0.0016
		"bed":
			# Quilt piping outside the sleeping centre, no change to mattress height.
			for x: float in [-0.49, 0.49]:
				sb._box(r, Vector3(0.018, 0.008, 1.25), Vector3(x, 0.664, -0.32), "#f1d9ba", false)
			for z: float in [-0.86, -0.59, -0.32, -0.05, 0.22]:
				sb._box(r, Vector3(0.94, 0.008, 0.012), Vector3(0, 0.664, z), "#b9a2a0", false)
		"wardrobe":
			for x: float in [-0.32, 0.32]:
				for y: float in [0.16, 1.84]:
					sb._box(r, Vector3(0.48, 0.035, 0.018), Vector3(x, y, -0.31), "#9d7955", false)
				for dx: float in [-0.24, 0.24]:
					sb._box(r, Vector3(0.025, 1.68, 0.018), Vector3(x + dx, 1.0, -0.31), "#9d7955", false)
		"desk_home":
			for y: float in [0.24, 0.48]:
				sb._box(r, Vector3(0.36, 0.014, 0.016), Vector3(0.38, y, 0.298), "#725239", false)
				sb._box(r, Vector3(0.12, 0.026, 0.024), Vector3(0.38, y + 0.09, 0.312), "#c5ae83", false)
		"sofa":
			# Front seams and upholstery piping: keep seating surfaces unoccupied.
			for x: float in [-0.93, -0.31, 0.31, 0.93]:
				sb._box(r, Vector3(0.018, 0.31, 0.014), Vector3(x, 0.24, -0.455), "#c0b3a1", false)
			sb._box(r, Vector3(1.84, 0.017, 0.014), Vector3(0, 0.39, -0.456), "#c0b3a1", false)
		"coffee_table":
			# Lower magazine shelf does not occupy the existing tabletop slot.
			sb._box(r, Vector3(1.04, 0.025, 0.49), Vector3(0, 0.14, 0), "#986d4a")
			sb._box(r, Vector3(0.29, 0.024, 0.20), Vector3(-0.20, 0.165, 0), "#d4b451")
			sb._box(r, Vector3(0.24, 0.02, 0.17), Vector3(0.18, 0.163, 0.04), "#457d91")
		"tv_stand":
			for x: float in [-0.52, 0.0, 0.52]:
				sb._box(r, Vector3(0.48, 0.34, 0.025), Vector3(x, 0.25, -0.23), "#59636b", false)
				sb._box(r, Vector3(0.12, 0.022, 0.025), Vector3(x, 0.31, -0.25), "#c2c7c8", false)
		"kitchen_counter":
			for i: int in range(4):
				var x: float = -0.9 + i * 0.6
				sb._box(r, Vector3(0.45, 0.03, 0.035), Vector3(x, 0.73, -0.332), "#a4aaa9")
				sb._box(r, Vector3(0.03, 0.13, 0.025), Vector3(x + 0.19, 1.81, -0.071), "#b6b9b5")
			# Two burner rings and a small cutting board, avoiding the sink and slot.
			for x: float in [0.45, 0.85]:
				for z: float in [-0.12, 0.12]:
					sb._cyl(r, 0.078, 0.078, 0.007, Vector3(x, 0.959, z), "#68717b", 14)
			sb._box(r, Vector3(0.24, 0.023, 0.22), Vector3(-0.08, 0.958, 0.03), "#b98c5b")
		"fridge":
			for i: int in range(3):
				sb._box(r, Vector3(0.10, 0.12, 0.006), Vector3(-0.22 + i * 0.15, 1.58 - i * 0.05, -0.355), ["#f4d170", "#d8e2c3", "#e4b7a5"][i], false)
		"hospital_bed":
			for x: float in [-0.42, 0.42]:
				for z: float in [-0.88, 0.88]:
					sb._cyl(r, 0.06, 0.06, 0.045, Vector3(x, 0.06, z), "#3e4950", 12).rotation.z = PI / 2.0
		"medical_monitor":
			# Stylized waveform on the actual screen face (not a real medical display).
			var pts: Array[Vector2] = [Vector2(-0.16, -0.02), Vector2(-0.10, -0.02), Vector2(-0.07, 0.06), Vector2(-0.035, -0.08), Vector2(0.01, 0.03), Vector2(0.05, -0.02), Vector2(0.16, -0.02)]
			for i: int in range(pts.size() - 1):
				var d: Vector2 = pts[i + 1] - pts[i]
				var mid: Vector2 = (pts[i] + pts[i + 1]) * 0.5
				sb._box(r, Vector3(d.length(), 0.009, 0.004), Vector3(mid.x, 1.4 + mid.y, -0.064), "#e6f9be", false).rotation.z = d.angle()
		"grocery_shelf":
			# Colour-coded shelf end panels and price rails, within the original fixture.
			var colors: Array[String] = ["#527e83", "#b77940", "#7a8a57"]
			for x: float in [-1.527, 1.527]:
				sb._box(r, Vector3(0.018, 0.26, 0.64), Vector3(x, 1.62, 0), colors[(index - 1) % colors.size()], false)
			for y: float in [0.14, 0.59, 1.04, 1.49]:
				sb._box(r, Vector3(2.96, 0.045, 0.02), Vector3(0, y, -0.335), "#b9c5c9", false)
		"fridge_case":
			for x: float in [-1.15, -0.39, 0.39, 1.15]:
				sb._box(r, Vector3(0.035, 1.78, 0.035), Vector3(x, 1.1, -0.386), "#aab9c2", false)
			for x: float in [-0.35, 0.43, 1.07]:
				sb._box(r, Vector3(0.035, 0.28, 0.045), Vector3(x, 1.12, -0.42), "#657985", false)
		"checkout_counter":
			# Barcode scanner recessed beside the belt; leave checkout slot free.
			sb._box(r, Vector3(0.25, 0.018, 0.22), Vector3(-0.28, 0.953, -0.35), "#384a52")
			sb._box(r, Vector3(0.17, 0.005, 0.12), Vector3(-0.28, 0.965, -0.35), "#b3c9ca", false)
			for x: float in [-0.34, -0.31, -0.28, -0.25, -0.22]:
				sb._box(r, Vector3(0.009, 0.004, 0.10), Vector3(x, 0.969, -0.35), "#6d9293", false)
		"bench":
			for x: float in [-0.77, 0.77]:
				for z: float in [-0.12, 0.01, 0.14]:
					sb._cyl(r, 0.015, 0.015, 0.006, Vector3(x, 0.424, z), "#515759", 8).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"house_a", "house_b", "house_c":
			for x: float in [-2.0, 2.0]:
				for dx: float in [-0.6, 0.6]:
					sb._box(r, Vector3(0.08, 1.1, 0.08), Vector3(x + dx, 1.6, -0.06), "#f6ebd7", false)
				sb._box(r, Vector3(1.25, 0.065, 0.08), Vector3(x, 2.12, -0.06), "#f6ebd7", false)
				sb._box(r, Vector3(1.2, 0.055, 0.08), Vector3(x, 1.6, -0.06), "#f6ebd7", false)
			for x: float in [-0.55, 0.55]:
				sb._box(r, Vector3(0.08, 2.16, 0.10), Vector3(x, 1.08, -0.06), "#e9d6bd", false)
			sb._box(r, Vector3(1.18, 0.10, 0.10), Vector3(0, 2.15, -0.06), "#e9d6bd", false)
		"shop_bakery", "shop_post_office", "shop_cafe":
			for x: float in [-2.6, 2.6]:
				for dx: float in [-1.0, 0.0, 1.0]:
					sb._box(r, Vector3(0.075, 1.65, 0.065), Vector3(x + dx, 1.4, -0.065), "#3c4a50", false)
				sb._box(r, Vector3(2.08, 0.07, 0.08), Vector3(x, 2.22, -0.065), "#3c4a50", false)
				sb._box(r, Vector3(2.0, 0.055, 0.065), Vector3(x, 1.38, -0.065), "#3c4a50", false)
			for x: float in [-0.72, 0.72]:
				sb._box(r, Vector3(0.08, 2.2, 0.08), Vector3(x, 1.1, -0.065), "#3c4a50", false)
		_:
			pass
