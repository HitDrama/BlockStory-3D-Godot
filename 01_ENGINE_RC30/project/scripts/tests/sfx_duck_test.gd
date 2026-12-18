extends SceneTree
## RC22.2: sustained SFX duck under dialogue, short hits do not, every non-voice clip starts without a click.
const AD: GDScript = preload("res://scripts/audio/audio_director.gd")

func _initialize() -> void:
	var ad: Variant = AD.new()
	ad.settings = {"music_duck_db": -10.0, "sfx_duck_db": -12.0, "master_volume": 1.0}
	ad.duck_spans = [[-0.15, 2.9]]
	var bell: Dictionary = ad._clip("sfx", "sfx_school_bell_01", 0.0, 5.0, -4.4, 0.0, 0.05, false)
	var hit: Dictionary = ad._clip("sfx", "sfx_impact_01", 1.0, 0.4, -4.0, 0.0, 0.0, false)
	var fails: int = 0
	var checks: int = 0
	var g_talk: float = linear_to_db(ad.clip_gain(bell, 1.5))
	var g_free: float = linear_to_db(ad.clip_gain(bell, 4.0))
	checks += 1
	if not (g_talk < -4.4 - 11.0):
		fails += 1
		print("FAIL bell under voice %.1f dB" % g_talk)
	checks += 1
	if not (g_free > g_talk + 6.0):
		fails += 1
		print("FAIL bell after voice not restored %.1f vs %.1f" % [g_free, g_talk])
	checks += 1
	if absf(linear_to_db(ad.clip_gain(hit, 1.2)) - (-4.0)) > 0.1:
		fails += 1
		print("FAIL short hit was ducked")
	checks += 1
	if ad.clip_gain(bell, 0.0) > 0.001 or ad.clip_gain(bell, 0.006) > db_to_linear(-4.4) * 0.6:
		fails += 1
		print("FAIL no anti-click fade at clip start")
	print("SFX_DUCK_RESULT %s checks=%d failures=%d talk=%.1fdB free=%.1fdB" % ["PASS" if fails == 0 else "FAIL", checks, fails, g_talk, g_free])
	if ad is Node:
		(ad as Node).free()
	quit(0 if fails == 0 else 1)
