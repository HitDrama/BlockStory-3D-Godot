extends RefCounted
## RC12: deterministic light / grade profile. Only one shadow-casting directional light.
const NUMERIC: Dictionary = {"fill_energy": 0.18, "fill_pitch_deg": -20.0, "fill_yaw_deg": -30.0,
	"rim_energy": 0.0, "rim_pitch_deg": -30.0, "rim_yaw_deg": -130.0,
	"contrast": 1.0, "saturation": 1.0, "brightness": 1.0, "white_point": 1.0,
	"ao_radius": 1.0, "ao_intensity": 2.0, "ao_direct": 0.0,
	"shadow_angle": 0.0, "fog_scale": 1.0, "fog_energy": 1.0,
	"rain_exposure": 0.0, "rain_ambient": 0.25}
const COLORS: Dictionary = {"fill_color": "#bcd4ff", "rim_color": "#ffe1b0"}

static func mix_into(result: Dictionary, a: Dictionary, b: Dictionary, w: float) -> void:
	for key: String in NUMERIC:
		result[key] = lerpf(float(a.get(key, NUMERIC[key])), float(b.get(key, NUMERIC[key])), w)
	for key: String in COLORS:
		var c: Color = Color(str(a.get(key, COLORS[key]))).lerp(Color(str(b.get(key, COLORS[key]))), w)
		result[key] = "#" + c.to_html(false)

static func value(p: Dictionary, key: String) -> float:
	return float(p.get(key, NUMERIC[key]))

static func exposure_at(p: Dictionary, dark: float) -> float:
	return clampf(float(p.get("exposure", 1.0)) * (1.0 - clampf(dark, 0.0, 1.0) * clampf(value(p, "rain_exposure"), 0.0, 0.65)), 0.2, 2.0)

static func apply(p: Dictionary, hooks: Dictionary, dark: float, flash: float) -> void:
	var env: Environment = hooks.get("env", null)
	var sun: DirectionalLight3D = hooks.get("sun", null)
	var fill: DirectionalLight3D = hooks.get("fill", null)
	var rim: DirectionalLight3D = hooks.get("rim", null)
	var weather_dim: float = 1.0 - clampf(dark, 0.0, 1.0) * 0.4
	if sun != null:
		sun.light_angular_distance = clampf(value(p, "shadow_angle"), 0.0, 3.0)
	if fill != null:
		fill.light_energy = clampf(value(p, "fill_energy"), 0.0, 0.6) * weather_dim
		fill.light_color = Color(str(p.get("fill_color", COLORS["fill_color"])))
		fill.rotation_degrees = Vector3(value(p, "fill_pitch_deg"), value(p, "fill_yaw_deg"), 0.0)
	if rim != null:
		rim.light_energy = clampf(value(p, "rim_energy"), 0.0, 0.4) * weather_dim
		rim.visible = rim.light_energy > 0.001
		rim.light_color = Color(str(p.get("rim_color", COLORS["rim_color"])))
		rim.rotation_degrees = Vector3(value(p, "rim_pitch_deg"), value(p, "rim_yaw_deg"), 0.0)
	if env != null:
		env.tonemap_exposure = exposure_at(p, dark)
		env.tonemap_white = clampf(value(p, "white_point"), 0.5, 4.0)
		env.adjustment_contrast = clampf(value(p, "contrast"), 0.8, 1.3)
		env.adjustment_saturation = clampf(value(p, "saturation"), 0.65, 1.3)
		env.adjustment_brightness = clampf(value(p, "brightness"), 0.8, 1.2)
		env.adjustment_enabled = not (is_equal_approx(env.adjustment_contrast, 1.0) and is_equal_approx(env.adjustment_saturation, 1.0) and is_equal_approx(env.adjustment_brightness, 1.0))
		env.ssao_radius = clampf(value(p, "ao_radius"), 0.15, 2.0)
		env.ssao_intensity = clampf(value(p, "ao_intensity"), 0.0, 3.0)
		env.ssao_light_affect = clampf(value(p, "ao_direct"), 0.0, 0.5)
		env.fog_light_energy = clampf(value(p, "fog_energy") + flash * 0.4, 0.1, 2.0)
