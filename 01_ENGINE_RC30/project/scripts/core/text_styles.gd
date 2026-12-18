extends RefCounted
## RC25: text style presets for name tags, mission panels, location tags and captions.
## Free uses "mac_dinh"; Pro chooses any preset (stored in project.text_style so preview and render agree).

const PRESETS: Dictionary = {
	"mac_dinh": {"label": "Mặc định (tối, viền cam)",
		"name": ["#121a26ee", "#ff8a3d", "#ffffff"], "mission": ["#0b1a3add", "#4fc3ff", "#bfe9ff"], "location": ["#101820dd", "#ffcc33", "#ffffff"],
		"caption": ["#ffffff", "#000000"], "mission_head": ["◆ NHIỆM VỤ ◆", "◆ MISSION ◆"], "radius": 6},
	"roblox_vang": {"label": "Roblox vàng",
		"name": ["#ffcc00f2", "#1a1a1a", "#1a1a1a"], "mission": ["#ffffffee", "#ffcc00", "#1a1a1a"], "location": ["#1a1a1aee", "#ffcc00", "#ffcc00"],
		"caption": ["#ffe14d", "#000000"], "mission_head": ["★ NHIỆM VỤ ★", "★ MISSION ★"], "radius": 14},
	"neon_hong": {"label": "Neon hồng",
		"name": ["#1b0b2aee", "#ff3fa4", "#ff9ad5"], "mission": ["#1b0b2aee", "#3ff0ff", "#9ff8ff"], "location": ["#1b0b2aee", "#ff3fa4", "#ffffff"],
		"caption": ["#ffffff", "#ff2d95"], "mission_head": ["✦ NHIỆM VỤ ✦", "✦ MISSION ✦"], "radius": 10},
	"toi_gian": {"label": "Tối giản trắng",
		"name": ["#ffffffee", "", "#111111"], "mission": ["#ffffffee", "", "#111111"], "location": ["#ffffffee", "", "#111111"],
		"caption": ["#ffffff", "#111111"], "mission_head": ["NHIỆM VỤ", "MISSION"], "radius": 4},
	"truyen_tranh": {"label": "Truyện tranh",
		"name": ["#fff4c2f5", "#000000", "#000000"], "mission": ["#ffffffff", "#000000", "#d7261e"], "location": ["#d7261ef2", "#000000", "#ffffff"],
		"caption": ["#ffffff", "#000000"], "mission_head": ["!! NHIỆM VỤ !!", "!! MISSION !!"], "radius": 2},
	"kinh_di": {"label": "Kinh dị đỏ",
		"name": ["#0a0000ee", "#b30000", "#ff4d4d"], "mission": ["#0a0000ee", "#b30000", "#ff4d4d"], "location": ["#0a0000ee", "#b30000", "#e6e6e6"],
		"caption": ["#f2f2f2", "#5a0000"], "mission_head": ["☠ NHIỆM VỤ ☠", "☠ MISSION ☠"], "radius": 0},
	"the_thao": {"label": "Thể thao xanh",
		"name": ["#0d47a1ee", "#00e676", "#ffffff"], "mission": ["#00c853ee", "#ffffff", "#ffffff"], "location": ["#0d47a1ee", "#00e676", "#ffffff"],
		"caption": ["#ffffff", "#0d47a1"], "mission_head": ["▶ NHIỆM VỤ ◀", "▶ MISSION ◀"], "radius": 8},
	"pastel": {"label": "Pastel dễ thương",
		"name": ["#ffd6e8f2", "#ff8fc7", "#7a2e57"], "mission": ["#d9f2ffee", "#8fd3ff", "#1f4e6b"], "location": ["#fff1c9f2", "#ffc35a", "#6b4a00"],
		"caption": ["#ffffff", "#ff6fae"], "mission_head": ["♡ NHIỆM VỤ ♡", "♡ MISSION ♡"], "radius": 18},
}


static func ids() -> Array:
	return PRESETS.keys()


static func get_style(id: String) -> Dictionary:
	return PRESETS.get(id, PRESETS["mac_dinh"])


static func box(bg: String, border: String, radius: int) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = Color(bg)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	s.set_corner_radius_all(radius)
	if border != "":
		s.border_color = Color(border)
		s.set_border_width_all(3)
	return s


## Apply to the film UI overlay widgets (PanelContainer + Label pairs, caption label).
static func apply(fu: Object, id: String) -> void:
	var st: Dictionary = get_style(id)
	var r: int = int(st["radius"])
	for pair: Array in [["ov_name", "ov_name_t", "name"], ["ov_mission", "ov_mission_t", "mission"], ["ov_location", "ov_location_t", "location"]]:
		var pc: Variant = fu.get(pair[0])
		var lb: Variant = fu.get(pair[1])
		if pc is PanelContainer:
			var c: Array = st[pair[2]]
			(pc as PanelContainer).add_theme_stylebox_override("panel", box(str(c[0]), str(c[1]), r))
			if lb is Label:
				(lb as Label).add_theme_color_override("font_color", Color(str(c[2])))
				(lb as Label).add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.0) if Color(str(c[0])).get_luminance() > 0.6 else Color.BLACK)
	var sub: Variant = fu.get("ov_sub")
	if sub is Label:
		(sub as Label).add_theme_color_override("font_color", Color(str(st["caption"][0])))
		(sub as Label).add_theme_color_override("font_outline_color", Color(str(st["caption"][1])))


static func mission_head(id: String, lang: String) -> String:
	var h: Array = get_style(id)["mission_head"]
	return str(h[1]) if lang == "en" else str(h[0])
