extends Node
## V0.13 Audio Director: dung "ke hoach am thanh" (danh sach clip) tu timeline + su kien THUC cua phim:
## nhac nen (bgm / bgm_change, tu ha khi co thoai), am nen theo boi canh + thoi tiet + gio (ambient / ambient_change),
## sam theo tia chop, su kien sfx (co the dat trai/phai theo vi tri tren khung hinh), tieng buoc chan theo mat nen va toc do,
## ngoi xuong, hanh dong (an, go phim, nem/da bong...), dong co xe dang chay, con vat, chuyen canh, hieu ung VFX.
## Phat lai: moi clip mot AudioStreamPlayer tren bus rieng (Voice / Music / Ambient / SFX + 5 bus dat trai-phai), Master co bo chan dinh.
## Xuat: render_stems() tron OFFLINE (khong phu thuoc thoi gian thuc) ra WAV tung track + ban tron chong meo tieng.
## Ke hoach la ham thuan cua (scenes JSON, registry, timeline) -> tua, xem lai, xuat lai cho ket qua giong het.

const WavIO: GDScript = preload("res://scripts/audio/wav_io.gd")
const SoundDesign: GDScript = preload("res://scripts/audio/sound_design.gd")
const TRACKS: Array[String] = ["voice", "music", "ambient", "sfx", "foley"]
const BUS_OF: Dictionary = {"voice": "BS_Voice", "music": "BS_Music", "ambient": "BS_Ambient", "sfx": "BS_SFX", "foley": "BS_SFX"}
const PAN_BUSES: Array[String] = ["BS_Pan_L2", "BS_Pan_L1", "BS_SFX", "BS_Pan_R1", "BS_Pan_R2"]
const STEP_WALK: float = 0.75
const STEP_RUN: float = 1.25
const CEILING_DB: float = -1.0
const VEHICLE_SOUND: Dictionary = {"car_sedan": ["amb_engine_idle_01", 1.0], "taxi": ["amb_engine_idle_01", 1.05], "police_car": ["amb_engine_idle_01", 1.0],
	"ambulance": ["amb_engine_idle_01", 0.95], "fire_truck": ["amb_engine_idle_01", 0.8], "city_bus": ["amb_engine_idle_01", 0.75],
	"school_bus": ["amb_engine_idle_01", 0.75], "truck": ["amb_engine_idle_01", 0.7], "pickup": ["amb_engine_idle_01", 0.9],
	"motorbike": ["amb_engine_idle_01", 1.7], "scooter": ["amb_engine_idle_01", 1.9], "bicycle": ["sfx_bicycle_01", 1.0],
	"excavator": ["amb_engine_idle_01", 0.65], "bulldozer": ["amb_engine_idle_01", 0.6], "dump_truck": ["amb_engine_idle_01", 0.7],
	"cement_mixer": ["amb_engine_idle_01", 0.7], "tractor": ["amb_engine_idle_01", 0.85], "boat": ["amb_engine_idle_01", 0.9]}
const ACTION_SOUND: Dictionary = {"act_eat": ["sfx_eating_01", 0.3, -4.0], "act_eat_chopsticks": ["sfx_eating_01", 0.4, -4.0],
	"act_type_keyboard": ["sfx_keyboard_01", 0.1, -2.0], "act_read_book": ["sfx_paper_01", 0.2, -6.0], "act_write": ["sfx_paper_01", 0.2, -8.0],
	"act_throw": ["sfx_ball_kick_01", 0.55, -4.0], "act_kick": ["sfx_ball_kick_01", 0.35, -2.0], "act_fall_get_up": ["sfx_book_drop_01", 0.45, -2.0],
	"act_crouch_pickup": ["sfx_bag_open_01", 0.5, -8.0], "act_phone_use": ["sfx_notification_01", 0.2, -8.0], "act_drink": ["sfx_pour_water_01", 0.0, -10.0],
	"act_cook_stir": ["amb_cooking_01", 0.0, -8.0], "act_chop": ["sfx_object_drop_01", 0.3, -10.0], "act_angry_stomp": ["sfx_step_wood_01", 0.25, 0.0],
	"act_jump": ["sfx_step_tile_01", 0.62, 0.0]}
const TRN_SOUND: Dictionary = {"whip": ["sfx_whoosh_01", -0.3, -4.0], "zoom": ["sfx_whoosh_01", -0.3, -6.0], "slide": ["sfx_whoosh_01", -0.1, -8.0],
	"wipe": ["sfx_whoosh_01", -0.1, -8.0], "motion": ["sfx_whoosh_01", -0.15, -6.0], "flashback": ["sfx_reveal_01", -0.9, -6.0],
	"dream": ["sfx_reveal_01", -0.9, -6.0], "iris": ["sfx_pop_01", 0.0, -8.0], "day_night": ["sfx_transition_01", 0.0, -8.0],
	"timelapse": ["sfx_transition_01", 0.0, -6.0], "fade_white": ["sfx_transition_01", -0.4, -10.0]}
const VFX_SOUND: Dictionary = {"question": ["sfx_pop_01", 0.8, -8.0], "exclaim": ["sfx_pop_01", 1.15, -4.0], "idea": ["sfx_notification_01", 1.0, -6.0],
	"heart": ["sfx_pop_01", 1.4, -10.0], "surprise": ["sfx_comedy_hit_01", 1.0, -6.0], "anger": ["sfx_impact_01", 1.3, -16.0],
	"thought_bubble": ["sfx_pop_01", 0.9, -10.0], "speech_bubble": ["sfx_pop_01", 1.0, -10.0], "text_overlay": ["sfx_whoosh_01", 1.0, -10.0],
	"text_3d": ["sfx_impact_01", 1.0, -10.0], "money": ["sfx_cash_register_01", 1.0, -4.0], "phone_screen": ["sfx_notification_01", 1.0, -4.0],
	"computer_screen": ["sfx_keyboard_01", 1.0, -6.0], "chart": ["sfx_whoosh_01", 1.2, -12.0], "highlight": ["sfx_reveal_01", 1.2, -12.0],
	"sparkle": ["sfx_reveal_01", 1.3, -14.0], "arrow": ["sfx_pop_01", 0.7, -12.0], "direction_line": ["sfx_pop_01", 0.7, -12.0]}
const ANIMAL_SOUND: Dictionary = {"dog": "sfx_dog_bark_01", "cat": "sfx_cat_meow_01", "chicken": "sfx_rooster_01", "rooster": "sfx_rooster_01"}

var player: Node3D
var registry: RefCounted
var clips: Array = []          # {track, id, start, dur, offset, loop, gain_db, fade_in, fade_out, pan, pitch, src}
var voice_pcm: Dictionary = {} # line_id -> {samples, rate, stream}
var settings: Dictionary = {}
var duck_spans: Array = []     # [start, end] cac doan co thoai (nhac nen ha xuong)
var _pcm_cache: Dictionary = {}
var _stream_cache: Dictionary = {}
var _players: Array = []       # [{p: AudioStreamPlayer, clip: int}]
var report: Array[String] = []
var voice_gains: Dictionary = {}


# ================================================================ ke hoach
func build(p: Node3D, reg: RefCounted, voice: Dictionary = {}) -> void:
	stop_all()
	_pcm_cache.clear()
	_stream_cache.clear()
	voice_gains.clear()
	player = p
	registry = reg
	voice_pcm = voice
	settings = {"auto_ambient": true, "auto_foley": true, "auto_sfx": true, "music_duck_db": -10.0, "sfx_duck_db": -12.0, "master_volume": 1.0}
	settings.merge(player.scenes.get("audio", {}), true)
	clips.clear()
	report.clear()
	duck_spans.clear()
	var shots: Array = player.tl.get("shots", [])
	if shots.is_empty():
		return
	for l: Dictionary in player.tl.get("lines", []):
		duck_spans.append([float(l["start"]) - 0.15, float(l["end"]) + 0.25])
		if voice_pcm.has(str(l["line_id"])):
			var lid: String = str(l["line_id"])
			var samples: PackedFloat32Array = voice_pcm[lid].get("samples", PackedFloat32Array())
			var gain_db: float = SoundDesign.voice_trim(samples) if bool(settings.get("normalize_voice", true)) else 0.0
			voice_gains[lid] = gain_db
			clips.append(_clip("voice", "voice:" + lid, float(l["start"]), float(l["end"]) - float(l["start"]), gain_db, 0.0, 0.0, false))
	duck_spans = SoundDesign.merge_spans(duck_spans)
	var keep_scene: int = player.cur_scene
	var bgm_prev: Dictionary = {}
	var scl: Array = player.scenes.get("scenes", [])
	for si: int in range(scl.size()):
		var sc: Dictionary = scl[si]
		var span: Array = _scene_span(str(sc["scene_id"]))
		if span.is_empty():
			continue
		var s0: float = span[0]
		var s1: float = span[1]
		player.evaluate(s0 + 0.01)
		bgm_prev = _plan_music(sc, s0, s1, bgm_prev)
		_plan_ambient(sc, s0, s1)
		_plan_events(sc, s0, s1)
		if bool(settings.get("auto_foley", true)):
			_plan_footsteps(s0, s1)
			_plan_vehicles(s0, s1)
			if bool(settings.get("auto_contacts", true)):
				_plan_contacts(s0, s1)
			if bool(settings.get("auto_traffic", true)):
				_plan_background_traffic(s0, s1)
	if bool(settings.get("auto_sfx", true)):
		_plan_transitions()
	clips.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["start"]) < float(b["start"]))
	if keep_scene >= 0:
		player.ensure_scene(keep_scene)


func _clip(track: String, id: String, start: float, dur: float, gain_db: float, fade_in: float, fade_out: float, loop: bool,
		pan: float = 0.0, pitch: float = 1.0, offset: float = 0.0, src: String = "auto") -> Dictionary:
	return {"track": track, "id": id, "start": start, "dur": maxf(0.01, dur), "offset": offset, "loop": loop, "gain_db": gain_db,
		"fade_in": fade_in, "fade_out": fade_out, "pan": clampf(pan, -1.0, 1.0), "pitch": pitch, "src": src}


func _scene_span(sid: String) -> Array:
	var s0: float = INF
	var s1: float = -INF
	for so: Dictionary in player.tl["shots"]:
		if str(so["scene_id"]) == sid:
			s0 = minf(s0, float(so["start"]))
			s1 = maxf(s1, float(so["end"]))
	return [] if s0 == INF else [s0, s1]


func _asset_len(id: String) -> float:
	return float(registry.get_asset(id).get("duration", 1.0))


func _vol_db(v: Variant) -> float:
	return linear_to_db(clampf(float(v), 0.001, 1.5)) if v != null else 0.0


## Nhac nen: bgm cua scene (null = tat), bgm_change trong scene; "continue" + cung id -> noi tiep khong ngat.
func _plan_music(sc: Dictionary, s0: float, s1: float, prev: Dictionary) -> Dictionary:
	var segs: Array = []      # [t, setting|null]
	if sc.has("bgm"):
		segs.append([s0, sc["bgm"]])
	elif not prev.is_empty():
		segs.append([s0, prev.get("setting", null)])
	elif bool(settings.get("auto_music", false)):
		var cue: String = _auto_music_id(s0, s1)
		if not registry.get_asset(cue).is_empty():
			segs.append([s0, {"id": cue, "volume": 0.35, "continue": true}])
	for ev: Dictionary in player.scene_events:
		if str(ev["type"]) == "bgm_change":
			segs.append([float(ev["time"]), ev["bgm"], float(ev.get("fade", 1.5))])
	var out_prev: Dictionary = {}
	for i: int in range(segs.size()):
		var st: Variant = segs[i][1]
		var t0: float = float(segs[i][0])
		var t1: float = float(segs[i + 1][0]) if i + 1 < segs.size() else s1
		if st == null or not (st is Dictionary) or t1 - t0 < 0.05:
			out_prev = {"setting": null} if bool(settings.get("auto_music", false)) else {}
			continue
		var id: String = str(st["id"])
		var fin: float = float(st.get("fade_in", segs[i][2] if segs[i].size() > 2 else 1.5))
		var fout: float = float(st.get("fade_out", 1.5))
		var off: float = 0.0
		# noi tiep bai dang phat tu scene truoc (khong lam lai tu dau)
		if i == 0 and not prev.is_empty() and str(prev.get("id", "")) == id and (bool(st.get("continue", false)) or not sc.has("bgm")):
			var last: Dictionary = clips[int(prev["clip"])]
			off = float(last["offset"]) + float(last["dur"])
			last["fade_out"] = 0.0
			fin = 0.0
		var is_last: bool = i + 1 >= segs.size()
		clips.append(_clip("music", id, t0, t1 - t0, _vol_db(st.get("volume", 0.8)), fin, fout if not is_last else minf(fout, 1.0), true, 0.0, 1.0, off, "json"))
		out_prev = {"id": id, "clip": clips.size() - 1, "setting": st}
	return out_prev


## Am nen: ambient cua scene / ambient_change, neu khong co -> tu chon theo boi canh + thoi tiet + gio.
func _plan_ambient(sc: Dictionary, s0: float, s1: float) -> void:
	var layers: Array = []     # [id, gain_db]
	var explicit: bool = sc.has("ambient")
	if explicit:
		if sc["ambient"] is Dictionary:
			layers.append([str(sc["ambient"]["id"]), _vol_db(sc["ambient"].get("volume", 1.0))])
	elif bool(settings.get("auto_ambient", true)):
		layers = auto_ambience(sc)
	var changes: Array = []
	for ev: Dictionary in player.scene_events:
		if str(ev["type"]) == "ambient_change":
			changes.append(ev)
	var t_end: float = s1
	if not changes.is_empty():
		t_end = float(changes[0]["time"])
	for ly: Array in layers:
		clips.append(_clip("ambient", str(ly[0]), s0, t_end - s0, float(ly[1]), 0.4, 0.4 if changes.is_empty() else float(changes[0].get("fade", 1.5)), true, 0.0, 1.0,
			fmod(s0 * 0.37, _asset_len(str(ly[0]))), "json" if explicit else "auto"))
	for ci: int in range(changes.size()):
		var ev2: Dictionary = changes[ci]
		var a0: float = float(ev2["time"])
		var a1: float = float(changes[ci + 1]["time"]) if ci + 1 < changes.size() else s1
		if ev2["ambient"] is Dictionary:
			clips.append(_clip("ambient", str(ev2["ambient"]["id"]), a0, a1 - a0, _vol_db(ev2["ambient"].get("volume", 1.0)), float(ev2.get("fade", 1.5)), 0.4, true, 0.0, 1.0, 0.0, "json"))
	# sam theo tia chop cua thoi tiet giong (cung lich voi anh sang)
	if player.life != null and bool(player.life.weather.get("lightning", false)):
		for lt: float in player.life.lightning_times(s0, s1):
			var dl: float = 0.5 + fmod(lt * 7.31, 1.2)
			if lt + dl < s1:
				clips.append(_clip("ambient", "sfx_thunder_01", lt + dl, minf(_asset_len("sfx_thunder_01"), s1 - lt - dl), -2.0 - fmod(lt * 3.7, 5.0), 0.0, 0.3, false))


## Lop am nen tu dong cho mot scene: [[id, gain_db], ...]
func auto_ambience(sc: Dictionary) -> Array:
	var env: Dictionary = registry.get_asset(str(sc.get("environment", "")))
	var base: Array = env.get("ambience", [])
	if base.is_empty() and env.get("defaults", {}).has("ambient"):
		base = [env["defaults"]["ambient"]]
	var tod: String = str(sc.get("time_of_day", ""))
	var night: bool = tod in ["evening", "night"]
	var exterior: bool = not bool(env.get("interior", false))
	var w: Dictionary = registry.get_asset(str(sc.get("weather", "wth_clear")))
	var wid: String = str(sc.get("weather", "wth_clear"))
	var out: Array = []
	for i: int in range(base.size()):
		var id: String = str(base[i])
		if exterior and (night or wid in ["wth_rain_light", "wth_rain_heavy", "wth_storm", "wth_snow"]) and id in ["amb_birds_01", "amb_school_01"]:
			continue
		out.append([id, -3.0 if i == 0 else -9.0])
	if exterior and night and wid in ["wth_clear", "wth_cloudy", "wth_windy", "wth_fog"]:
		out.append(["amb_insects_01", -6.0])
	if exterior:
		if wid == "wth_rain_light":
			out.append(["amb_rain_light_01", -2.0])
		elif wid in ["wth_rain_heavy", "wth_storm"]:
			out.append(["amb_rain_heavy_01", -1.0])
		if wid in ["wth_storm", "wth_windy"]:
			out.append(["amb_wind_strong_01", -6.0 if wid == "wth_storm" else -3.0])
		elif wid in ["wth_snow", "wth_fog", "wth_cloudy"] or float(w.get("wind", 0.0)) > 0.5:
			out.append(["amb_wind_light_01", -6.0])
	elif wid in ["wth_rain_heavy", "wth_storm"]:
		out.append(["amb_rain_light_01", -14.0])     # mua ngoai cua so, nghe nho
	var seen: Dictionary = {}
	var res: Array = []
	for ly: Array in out:
		if not seen.has(ly[0]) and not registry.get_asset(str(ly[0])).is_empty():
			seen[ly[0]] = true
			res.append(ly)
	return res


## Su kien sfx trong JSON + am thanh tu dong theo hanh dong, ngoi, VFX, con vat.
func _plan_events(sc: Dictionary, s0: float, s1: float) -> void:
	var auto_sfx: bool = bool(settings.get("auto_sfx", true))
	var auto_foley: bool = bool(settings.get("auto_foley", true))
	for ev: Dictionary in player.scene_events:
		var t: float = float(ev["time"])
		match str(ev["type"]):
			"sfx":
				var id: String = str(ev["sound"])
				var pan: float = _pan_of(str(ev.get("target", "")), t) if bool(ev.get("spatial", false)) else 0.0
				var tr: String = "ambient" if str(registry.get_asset(id).get("type", "")) == "ambient" else "sfx"
				var d: float = float(ev.get("duration", _asset_len(id)))
				clips.append(_clip(tr, id, t, minf(d, s1 - t), _vol_db(ev.get("volume", 1.0)), 0.0, 0.05 if not ev.has("duration") else 0.3,
					ev.has("duration") and d > _asset_len(id), pan, float(ev.get("pitch", 1.0)), 0.0, "json"))
			"sit":
				if auto_foley:
					clips.append(_clip("foley", "sfx_sit_down_01", t + 0.45, _asset_len("sfx_sit_down_01"), -6.0 + _dist_db(str(ev.get("target", "")), t), 0.0, 0.05, false, _pan_of(str(ev.get("target", "")), t)))
			"action":
				var aid: String = str(ev.get("action", ""))
				if auto_foley and ACTION_SOUND.has(aid) and not (aid == "act_throw" and bool(settings.get("auto_contacts", true)) and _has_throw_event(str(ev.get("target", "")), t)):
					var spec: Array = ACTION_SOUND[aid]
					var sid2: String = str(spec[0])
					var ln: float = _asset_len(sid2)
					var loop: bool = bool(ev.get("loop", false)) and str(registry.get_asset(sid2).get("type", "")) == "ambient"
					var dd: float = ln
					if loop:
						dd = maxf(1.0, float(ev.get("end_time", t + 3.0)) - t)
					clips.append(_clip("foley", sid2, t + float(spec[1]), minf(dd, s1 - t - float(spec[1])), float(spec[2]) + _dist_db(str(ev.get("target", "")), t), 0.0, 0.1, loop,
						_pan_of(str(ev.get("target", "")), t)))
			"vfx":
				if auto_sfx:
					var kind: String = str(registry.get_asset(str(ev["vfx"])).get("kind", ""))
					if VFX_SOUND.has(kind):
						var vs: Array = VFX_SOUND[kind]
						clips.append(_clip("sfx", str(vs[0]), t + 0.02, _asset_len(str(vs[0])), float(vs[2]), 0.0, 0.05, false,
							_pan_of(str(ev.get("target", "")), t) * 0.6, float(vs[1])))
			"prop_move":
				if auto_foley:
					var pa: Dictionary = (player.prop_nodes[ev["prop_id"]] as Node3D).get_meta("asset", {}) if player.prop_nodes.has(ev["prop_id"]) else {}
					var model: String = str(pa.get("builder", {}).get("model", ""))
					for an: String in ANIMAL_SOUND.keys():
						if model.contains(an):
							clips.append(_clip("sfx", str(ANIMAL_SOUND[an]), t + 0.1, _asset_len(str(ANIMAL_SOUND[an])), -6.0 + _dist_db(str(ev["prop_id"]), t), 0.0, 0.05, false, _pan_of(str(ev["prop_id"]), t)))


## Buoc chan: lay mau vi tri moi 0.05 s, cong quang duong khi dang di/chay -> moi sai buoc mot tieng, mat nen theo boi canh.
func _plan_footsteps(s0: float, s1: float) -> void:
	var surf: String = str(player.env_asset.get("surface", "tile" if bool(player.env_asset.get("interior", false)) else "grass"))
	var wid: String = ""
	var sc_i: int = player.cur_scene
	if sc_i >= 0:
		wid = str(player.scenes["scenes"][sc_i].get("weather", ""))
	if wid == "wth_snow" and not bool(player.env_asset.get("interior", false)):
		surf = "snow"
	var step_id: String = "sfx_step_%s_01" % surf
	if registry.get_asset(step_id).is_empty():
		step_id = "sfx_footstep_shoe_01"
	var dt: float = 0.05
	for cid: String in player.chars.keys():
		var acc: float = 0.0
		var prev: Vector3 = player.char_state(cid, s0)["pos"]
		var n: int = 0
		var t: float = s0 + dt
		while t < s1:
			var st: Dictionary = player.char_state(cid, t)
			var p: Vector3 = st["pos"]
			var dv: float = Vector2(p.x - prev.x, p.z - prev.z).length()
			prev = p
			var sp: float = dv / dt
			if bool(st.get("riding", false)) or float(st["pose"].get("hips_y", 0.0)) < -0.25 or sp < 0.25 or sp > 9.0:
				acc = STEP_WALK * 0.6
				t += dt
				continue
			acc += dv
			var run: bool = sp > 2.6
			var stride: float = STEP_RUN if run else STEP_WALK
			if acc >= stride:
				acc -= stride
				n += 1
				var var_k: float = fmod(float(n) * 0.618 + float(cid.length()) * 0.13, 1.0)
				var step_sound: String = "sfx_run_step_01" if run and surf == "tile" else step_id
				clips.append(_clip("foley", step_sound, t, minf(_asset_len(step_sound), s1 - t),
					(-6.0 if run else -10.0) + _dist_db(cid, t) - 2.0 * var_k, 0.0, 0.02, false, _pan_of(cid, t) * 0.7, 0.94 + 0.12 * var_k))
			t += dt


## Xe dang chay (prop co tag vehicle): tieng dong co / xe dap trong luc di chuyen.
func _plan_vehicles(s0: float, s1: float) -> void:
	for pid: String in player.prop_nodes.keys():
		var asset: Dictionary = (player.prop_nodes[pid] as Node3D).get_meta("asset", {})
		var model: String = str(asset.get("builder", {}).get("model", ""))
		if not VEHICLE_SOUND.has(model):
			continue
		var moving_from: float = -1.0
		var prev: Vector3 = player.prop_world(pid, s0).get("pos", Vector3.ZERO)
		var t: float = s0 + 0.1
		while t <= s1 + 0.05:
			var p: Vector3 = player.prop_world(pid, minf(t, s1)).get("pos", prev)
			var mv: bool = p.distance_to(prev) / 0.1 > 0.3
			prev = p
			if mv and moving_from < 0.0:
				moving_from = t - 0.1
			elif (not mv or t > s1) and moving_from >= 0.0:
				var spec: Array = VEHICLE_SOUND[model]
				var a0: float = maxf(s0, moving_from - 0.4)
				var a1: float = minf(s1, t + 0.4)
				clips.append(_clip("foley", str(spec[0]), a0, a1 - a0, -6.0 + _dist_db(pid, (a0 + a1) * 0.5), 0.3, 0.5, true, _pan_of(pid, a0), float(spec[1])))
				moving_from = -1.0
			t += 0.1


## RC13: choose quiet background music only if opt-in and no explicit music.
func _auto_music_id(s0: float, s1: float) -> String:
	for line: Dictionary in player.tl.get("lines", []):
		if float(line["start"]) < s0 or float(line["start"]) >= s1:
			continue
		var emotion: String = str(line.get("emotion", ""))
		if emotion in ["exp_sad", "exp_crying", "exp_disappointed"]:
			return "bgm_sad_01"
		if emotion in ["exp_scared", "exp_nervous", "exp_worried"]:
			return "bgm_suspense_01"
		if emotion in ["exp_happy", "exp_excited", "exp_laugh"]:
			return "bgm_happy_01"
	return "bgm_daily_life_01"


func _has_throw_event(actor: String, t: float) -> bool:
	for ev: Dictionary in player.scene_events:
		if str(ev.get("type", "")) == "prop_throw" and str(ev.get("target", "")) == actor and absf(float(ev["time"]) - t) < 0.15:
			return true
	return false


func _plan_contacts(s0: float, s1: float) -> void:
	for pid: String in player._tracks.keys():
		if not player.prop_nodes.has(pid):
			continue
		var asset: Dictionary = (player.prop_nodes[pid] as Node3D).get_meta("asset", {})
		var model: String = str(asset.get("builder", {}).get("model", ""))
		var track: Array = player._tracks[pid]
		var seen_times: Dictionary = {}
		for i: int in range(1, track.size()):
			var at: float = float(track[i][0])
			if at < s0 or at >= s1 or seen_times.has(at):
				continue
			seen_times[at] = true
			var before: Dictionary = player._state_at(pid, at - 0.0001)
			var after: Dictionary = player._state_at(pid, at)
			var cue: String = SoundDesign.contact_cue(model, asset.get("tags", []), str(before.get("mode", "")), str(after.get("mode", "")))
			var actor: String = str(after.get("who", before.get("who", "")))
			if cue == "" or registry.get_asset(cue).is_empty() or SoundDesign.has_explicit_near(player.scene_events, at, pid, actor, cue):
				continue
			# Explicit SFX on the receiving container also replaces auto placement Foley.
			var container: String = str(after.get("in", ""))
			if container != "" and SoundDesign.has_explicit_near(player.scene_events, at, container, actor, cue):
				continue
			var g: float = -7.0 if cue == "sfx_rc13_ball_land_01" else -12.0
			clips.append(_clip("foley", cue, at, minf(_asset_len(cue), s1 - at), g + _dist_db(pid, at), 0.0, 0.02, false, _pan_of(pid, at), 1.0, 0.0, "rc13_contact:" + pid))


## A distant, bounded pass-by cue using actual background vehicles, not random traffic sounds.
func _plan_background_traffic(s0: float, s1: float) -> void:
	if player.life == null or player.life.cars.is_empty():
		return
	var cue: String = "sfx_car_pass_01"
	if registry.get_asset(cue).is_empty():
		return
	var last: float = s0 - 4.0
	for shot: Dictionary in player.tl["shots"]:
		var a: float = maxf(s0, float(shot["start"]))
		var b: float = minf(s1, float(shot["end"]))
		if b - a < 0.8:
			continue
		var best_d: float = 14.0
		var best_t: float = -1.0
		var best_pan: float = 0.0
		var t: float = a + 0.25
		while t < b - 0.2:
			var cam: Dictionary = _cam(t)
			if not cam.is_empty():
				for extra: Dictionary in player.life.extras_at(t):
					if str(extra["kind"]) != "car":
						continue
					var pos: Vector3 = extra["pos"] + Vector3.UP * 0.7
					var d: float = (cam["pos"] as Vector3).distance_to(pos)
					if d < best_d:
						best_d = d
						best_t = t
						var proj: Vector3 = player.project(cam["pos"], cam["look"], float(cam["fov"]), 0.0, pos)
						best_pan = clampf(proj.x * 0.65, -0.8, 0.8) if proj.z > 0.1 else 0.0
			t += 0.4
		if best_t < 0.0 or best_t - last < 2.5 or SoundDesign.has_explicit_near(player.scene_events, best_t, "", "", cue):
			continue
		var start: float = maxf(a, best_t - 0.6)
		var dur: float = minf(_asset_len(cue), b - start)
		if dur < 0.35:
			continue
		clips.append(_clip("foley", cue, start, dur, -11.0 - clampf((best_d - 3.0) * 0.7, 0.0, 10.0), 0.2, minf(0.5, dur * 0.4), false, best_pan, 1.0, 0.0, "rc13_traffic"))
		last = best_t


## Am thanh chuyen canh: lay "sfx" cua asset chuyen canh, neu khong co thi theo kieu.
func _plan_transitions() -> void:
	var shots: Array = player.tl["shots"]
	for i: int in range(1, shots.size()):
		var info: Dictionary = player.trn_info(i)
		if info.is_empty():
			continue
		var kind: String = str(info["kind"])
		var a: Dictionary = registry.get_asset(str(info["tr"].get("id", "")))
		var spec: Array = TRN_SOUND.get(kind, [])
		var sid: String = str(a.get("sfx", spec[0] if not spec.is_empty() else ""))
		if sid == "" or registry.get_asset(sid).is_empty():
			continue
		var off: float = float(spec[1]) if not spec.is_empty() else -0.3
		var g: float = float(spec[2]) if not spec.is_empty() else -6.0
		var at: float = maxf(0.0, float(info["start"]) + off)
		clips.append(_clip("sfx", sid, at, _asset_len(sid), g, 0.0, 0.05, false))


## Vi tri tren khung hinh -> -1 (trai) .. 1 (phai)
func _pan_of(id: String, t: float) -> float:
	if id == "" or (not player.chars.has(id) and not player.prop_nodes.has(id)):
		return 0.0
	var cs: Dictionary = _cam(t)
	if cs.is_empty():
		return 0.0
	var pr: Vector3 = player.project(cs["pos"], cs["look"], float(cs["fov"]), 0.0, player._target_info(id, t)["center"])
	if pr.z < 0.1:
		return 0.0
	return clampf(pr.x * 0.8, -1.0, 1.0)


## Xa camera thi nho hon (-6 dB moi lan gap doi khoang cach tu 3 m, toi da -18 dB)
func _dist_db(id: String, t: float) -> float:
	if id == "" or (not player.chars.has(id) and not player.prop_nodes.has(id)):
		return 0.0
	var cs: Dictionary = _cam(t)
	if cs.is_empty():
		return 0.0
	var d: float = (cs["pos"] as Vector3).distance_to(player._target_info(id, t)["center"])
	return clampf(-6.0 * log(maxf(d, 3.0) / 3.0) / log(2.0), -18.0, 0.0)


func _cam(t: float) -> Dictionary:
	var shots: Array = player.tl["shots"]
	var si: int = player.shot_at(t)
	if si < 0 or si >= shots.size():
		return {}
	var so: Dictionary = shots[si]
	if str(so["scene_id"]) != str(player.scenes["scenes"][player.cur_scene]["scene_id"]):
		return {}
	return player.camera_at(t, player.shot_index[so["shot_id"]], float(so["start"]), float(so["end"]))


# ================================================================ muc to theo thoi gian
## Ha nhac nen khi co thoai: -duck dB, len xuong mem (0.25 s xuong, 0.5 s len)
func duck_db(t: float) -> float:
	return float(settings.get("music_duck_db", -10.0)) * SoundDesign.duck_weight(duck_spans, t)


## He so to (tuyen tinh) cua clip tai t: gain + fade vao/ra + ha nhac khi co thoai.
func clip_gain(c: Dictionary, t: float) -> float:
	var age: float = t - float(c["start"])
	var left: float = float(c["start"]) + float(c["dur"]) - t
	if age < 0.0 or left < 0.0:
		return 0.0
	var g: float = db_to_linear(float(c["gain_db"]))
	var tr: String = str(c["track"])
	# RC22.2: every non-voice clip gets at least a 12 ms fade so nothing starts or stops with a click
	var fi: float = float(c["fade_in"])
	var fo: float = float(c["fade_out"])
	if tr != "voice":
		fi = maxf(fi, 0.012)
		fo = maxf(fo, 0.012)
	if fi > 0.0:
		g *= clampf(age / fi, 0.0, 1.0)
	if fo > 0.0:
		g *= clampf(left / fo, 0.0, 1.0)
	# RC22.2: sustained sound effects (bells, alarms, crowds, rings > 0.8 s) duck under dialogue so they never mask a line;
	# short hits stay at full level because they punctuate the words
	if tr == "sfx" and float(c["dur"]) > 0.8:
		g *= db_to_linear(float(settings.get("sfx_duck_db", -12.0)) * SoundDesign.duck_weight(duck_spans, t))
	if str(c["track"]) == "music":
		g *= db_to_linear(duck_db(t))
	elif str(c["track"]) == "ambient":
		g *= db_to_linear(duck_db(t) * 0.35)
	return g * float(settings.get("master_volume", 1.0))


func active_at(t: float) -> Array:
	var out: Array = []
	for i: int in range(clips.size()):
		var c: Dictionary = clips[i]
		if t >= float(c["start"]) and t < float(c["start"]) + float(c["dur"]):
			out.append(i)
	return out


# ================================================================ tai am thanh
func _path_of(id: String) -> String:
	return str(registry.get_asset(id).get("path", ""))


## PCM goc (mono float) cua mot asset hoac cau thoai
func pcm(id: String) -> Dictionary:
	if _pcm_cache.has(id):
		return _pcm_cache[id]
	var out: Dictionary = {}
	if id.begins_with("voice:"):
		var v: Dictionary = voice_pcm.get(id.substr(6), {})
		if v.has("samples"):
			out = {"samples": v["samples"], "rate": int(v["rate"])}
	else:
		var path: String = _path_of(id)
		if path != "" and FileAccess.file_exists(path):
			var d: Dictionary = WavIO.decode_wav(FileAccess.get_file_as_bytes(path))
			if bool(d.get("ok", false)):
				out = {"samples": d["samples"], "rate": int(d["rate"])}
	_pcm_cache[id] = out
	return out


func stream(id: String, loop: bool) -> AudioStream:
	var key: String = id + ("|loop" if loop else "")
	if _stream_cache.has(key):
		return _stream_cache[key]
	var st: AudioStream = null
	if id.begins_with("voice:"):
		st = voice_pcm.get(id.substr(6), {}).get("stream", null)
	else:
		var d: Dictionary = pcm(id)
		if d.has("samples"):
			var w: AudioStreamWAV = WavIO.to_stream(d["samples"], int(d["rate"]))
			if loop:
				w.loop_mode = AudioStreamWAV.LOOP_FORWARD
				w.loop_begin = 0
				w.loop_end = (d["samples"] as PackedFloat32Array).size()
			st = w
	_stream_cache[key] = st
	return st


## Kiem tra moi id trong ke hoach co file that, doc duoc
func missing_files() -> Array[String]:
	var out: Array[String] = []
	var seen: Dictionary = {}
	for c: Dictionary in clips:
		var id: String = str(c["id"])
		if seen.has(id):
			continue
		seen[id] = true
		if pcm(id).is_empty():
			out.append(id)
	return out


# ================================================================ phat lai
static func ensure_buses() -> void:
	var names: Array[String] = ["BS_Voice", "BS_Music", "BS_Ambient", "BS_SFX", "BS_Pan_L2", "BS_Pan_L1", "BS_Pan_R1", "BS_Pan_R2"]
	for nm: String in names:
		if AudioServer.get_bus_index(nm) >= 0:
			continue
		AudioServer.add_bus()
		var bi: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bi, nm)
		AudioServer.set_bus_send(bi, "Master")
		if nm.begins_with("BS_Pan"):
			var pn: AudioEffectPanner = AudioEffectPanner.new()
			pn.pan = {"BS_Pan_L2": -0.8, "BS_Pan_L1": -0.4, "BS_Pan_R1": 0.4, "BS_Pan_R2": 0.8}[nm]
			AudioServer.add_bus_effect(bi, pn)
	var m: int = AudioServer.get_bus_index("Master")
	var has_lim: bool = false
	for e: int in range(AudioServer.get_bus_effect_count(m)):
		if AudioServer.get_bus_effect(m, e) is AudioEffectHardLimiter:
			has_lim = true
	if not has_lim:
		var lim: AudioEffectHardLimiter = AudioEffectHardLimiter.new()
		lim.ceiling_db = CEILING_DB
		AudioServer.add_bus_effect(m, lim)


static func _bus_for(c: Dictionary) -> String:
	if str(c["track"]) in ["sfx", "foley"] and absf(float(c["pan"])) > 0.15:
		return PAN_BUSES[clampi(int(round(float(c["pan"]) * 2.0)) + 2, 0, 4)]
	return str(BUS_OF[c["track"]])


## Goi moi khung: playing = dang phat. Dong bo cac AudioStreamPlayer voi ke hoach tai thoi diem t.
func sync(t: float, playing: bool) -> void:
	if not playing:
		stop_all()
		return
	ensure_buses()
	var act: Array = active_at(t)
	var want: Dictionary = {}
	for ci: int in act:
		if str(clips[ci]["track"]) != "voice":   # thoai do film_ui phat (khau hinh)
			want[ci] = true
	for slot: Dictionary in _players:
		var ci2: int = int(slot["clip"])
		if ci2 >= 0 and not want.has(ci2):
			(slot["p"] as AudioStreamPlayer).stop()
			slot["clip"] = -1
	var have: Dictionary = {}
	for slot2: Dictionary in _players:
		if int(slot2["clip"]) >= 0:
			have[int(slot2["clip"])] = slot2
	for ci3: int in want.keys():
		var c: Dictionary = clips[ci3]
		var slot3: Dictionary = have.get(ci3, {})
		if slot3.is_empty():
			var st: AudioStream = stream(str(c["id"]), bool(c["loop"]))
			if st == null:
				continue
			slot3 = _free_slot()
			var pl: AudioStreamPlayer = slot3["p"]
			pl.stream = st
			pl.bus = _bus_for(c)
			pl.pitch_scale = float(c["pitch"])
			var off: float = float(c["offset"]) + (t - float(c["start"])) * float(c["pitch"])
			var ln: float = st.get_length()
			if bool(c["loop"]) and ln > 0.0:
				off = fmod(off, ln)
			elif off >= ln - 0.01:
				continue
			pl.volume_db = linear_to_db(maxf(clip_gain(c, t), 0.00001))
			pl.play(off)
			slot3["clip"] = ci3
		else:
			(slot3["p"] as AudioStreamPlayer).volume_db = linear_to_db(maxf(clip_gain(c, t), 0.00001))


func _free_slot() -> Dictionary:
	for s: Dictionary in _players:
		if int(s["clip"]) < 0:
			return s
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	add_child(p)
	var s2: Dictionary = {"p": p, "clip": -1}
	_players.append(s2)
	return s2


func stop_all() -> void:
	for s: Dictionary in _players:
		if int(s["clip"]) >= 0:
			(s["p"] as AudioStreamPlayer).stop()
			s["clip"] = -1


# ================================================================ xuat offline
## Tron tung track ra PackedFloat32Array (mono, rate Hz). Tra ve {voice, music, ambient, sfx, mix_l, mix_r, peak_db, limited}
func render(rate: int = 22050) -> Dictionary:
	var n: int = int(ceil(player.total() * float(rate))) + 1
	var bufs: Dictionary = {}
	for tr: String in ["voice", "music", "ambient", "sfx", "foley"]:
		var b: PackedFloat32Array = PackedFloat32Array()
		b.resize(n)
		bufs[tr] = b
	var left: PackedFloat32Array = PackedFloat32Array()
	var right: PackedFloat32Array = PackedFloat32Array()
	left.resize(n)
	right.resize(n)
	var blk: int = 256
	for c: Dictionary in clips:
		var src: Dictionary = pcm(str(c["id"]))
		if src.is_empty():
			continue
		var s: PackedFloat32Array = src["samples"]
		var sn: int = s.size()
		if sn < 2:
			continue
		var step: float = float(src["rate"]) / float(rate) * float(c["pitch"])
		var i0: int = int(float(c["start"]) * float(rate))
		var i1: int = mini(n, int((float(c["start"]) + float(c["dur"])) * float(rate)))
		var pos: float = float(c["offset"]) * float(src["rate"])
		var loop: bool = bool(c["loop"])
		var tr2: String = str(c["track"]) if bufs.has(str(c["track"])) else "sfx"
		var buf: PackedFloat32Array = bufs[tr2]
		var pan: float = float(c["pan"])
		var gl: float = cos((pan + 1.0) * PI * 0.25) * sqrt(2.0)
		var gr: float = sin((pan + 1.0) * PI * 0.25) * sqrt(2.0)
		var i: int = maxi(0, i0)
		pos += float(i - i0) * step
		while i < i1:
			var g: float = clip_gain(c, float(i) / float(rate))
			var e: int = mini(i1, i + blk)
			for k: int in range(i, e):
				var ip: int = int(pos)
				if ip >= sn - 1:
					if not loop:
						break
					pos = fmod(pos, float(sn - 1))
					ip = int(pos)
				var fr: float = pos - float(ip)
				var v: float = (s[ip] * (1.0 - fr) + s[ip + 1] * fr) * g
				buf[k] += v
				left[k] += v * gl
				right[k] += v * gr
				pos += step
			if int(pos) >= sn - 1 and not loop:
				break
			i = e
		bufs[tr2] = buf
	# chong meo tieng: bo chan dinh (tan cong tuc thi, nha 150 ms) o -1 dBFS
	var ceil_lin: float = db_to_linear(CEILING_DB)
	var gain: float = 1.0
	var rel: float = exp(-1.0 / (0.15 * float(rate)))
	var limited: int = 0
	var peak_in: float = 0.0
	for k2: int in range(n):
		var a: float = maxf(absf(left[k2]), absf(right[k2]))
		peak_in = maxf(peak_in, a)
		var need: float = ceil_lin / a if a > ceil_lin else 1.0
		if need < gain:
			gain = need
			limited += 1
		else:
			gain = 1.0 - (1.0 - gain) * rel
			gain = minf(gain, 1.0)
		left[k2] *= gain
		right[k2] *= gain
	var peak_out: float = 0.0
	for k3: int in range(n):
		peak_out = maxf(peak_out, maxf(absf(left[k3]), absf(right[k3])))
	bufs["mix_l"] = left
	bufs["mix_r"] = right
	bufs["rate"] = rate
	bufs["peak_in_db"] = linear_to_db(maxf(peak_in, 1e-6))
	bufs["peak_db"] = linear_to_db(maxf(peak_out, 1e-6))
	bufs["limited"] = limited
	return bufs


## Xuat WAV tung track + ban tron stereo vao thu muc dir. Tra ve danh sach file.
func render_stems(dir: String, rate: int = 22050) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(dir)
	var r: Dictionary = render(rate)
	var files: Array[String] = []
	for tr: String in ["voice", "music", "ambient", "sfx", "foley"]:
		var path: String = dir.path_join("%s.wav" % tr)
		var st: PackedFloat32Array = r[tr]
		for k: int in range(st.size()):
			st[k] = clampf(st[k], -1.0, 1.0)
		WavIO.write_wav16(path, st, rate)
		files.append(path)
	var mp: String = dir.path_join("mix_stereo.wav")
	write_wav16_stereo(mp, r["mix_l"], r["mix_r"], rate)
	files.append(mp)
	var f: FileAccess = FileAccess.open(dir.path_join("audio_plan.json"), FileAccess.WRITE)
	if f != null:
		var counts: Dictionary = {}
		for c: Dictionary in clips:
			var key: String = str(c["track"])
			counts[key] = int(counts.get(key, 0)) + 1
		f.store_string(JSON.stringify({"rate": rate, "duration": player.total(), "peak_db": r["peak_db"], "peak_in_db": r["peak_in_db"], "limiter_samples": r["limited"], "missing_ids": missing_files(), "track_counts": counts, "voice_gain_db": voice_gains, "clips": clips}, " "))
		f.close()
	return {"files": files, "peak_db": r["peak_db"], "peak_in_db": r["peak_in_db"], "render": r}


static func write_wav16_stereo(path: String, l: PackedFloat32Array, r: PackedFloat32Array, rate: int) -> bool:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	var n: int = mini(l.size(), r.size())
	f.store_buffer("RIFF".to_ascii_buffer())
	f.store_32(36 + n * 4)
	f.store_buffer("WAVEfmt ".to_ascii_buffer())
	f.store_32(16)
	f.store_16(1)
	f.store_16(2)
	f.store_32(rate)
	f.store_32(rate * 4)
	f.store_16(4)
	f.store_16(16)
	f.store_buffer("data".to_ascii_buffer())
	f.store_32(n * 4)
	var pcm16: PackedByteArray = PackedByteArray()
	pcm16.resize(n * 4)
	for i: int in range(n):
		pcm16.encode_s16(i * 4, clampi(int(round(l[i] * 32767.0)), -32768, 32767))
		pcm16.encode_s16(i * 4 + 2, clampi(int(round(r[i] * 32767.0)), -32768, 32767))
	f.store_buffer(pcm16)
	f.close()
	return true


## Tom tat cho man KIEM TRA FILE
func summary() -> String:
	var cnt: Dictionary = {}
	for c: Dictionary in clips:
		var k: String = str(c["track"])
		cnt[k] = int(cnt.get(k, 0)) + 1
	var steps: int = 0
	for c2: Dictionary in clips:
		if str(c2["id"]).begins_with("sfx_step_") or str(c2["id"]) == "sfx_run_step_01":
			steps += 1
	return "ÂM THANH: nhạc %d đoạn · âm nền %d lớp · hiệu ứng %d · tiếng động %d (bước chân %d) · thoại %d câu có tiếng" % [
		int(cnt.get("music", 0)), int(cnt.get("ambient", 0)), int(cnt.get("sfx", 0)), int(cnt.get("foley", 0)), steps, int(cnt.get("voice", 0))]
