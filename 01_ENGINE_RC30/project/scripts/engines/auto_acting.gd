extends RefCounted
class_name AutoActing
## RC22.1: characters act while the narrator talks (voice-over is never "a still picture with a voice").
## Pure function of the timeline -> the same synthetic layered action events in preview and render.
## Rules:
##  - narrator line: the shot's camera target (or director.hero) performs a gesture picked from the words
##    (question -> shrug, sad words -> disappointed / head shake, surprise -> hand on forehead,
##     thinking -> chin / scratch head, introductions -> present, otherwise a calm acting pool);
##    lines longer than 2.6 s get a second gesture.
##  - dialogue line: one listener nods or shakes the head near the end (speakers already gesture).
##  - authored action/move events of that actor that overlap the window always win (nothing is added).
## Disable with director.auto_acting = false.
## RC26: keyword pools understand Vietnamese narration too (lower-cased Unicode match).

const SAD := ["một mình", "cô đơn", "không ai", "buồn", "khóc", "tệ nhất", "ghét", "bị cười", "bỏ rơi", "chẳng còn", "thất bại", "mất hết", "lần cuối", "alone", "last", "never", "nobody", "no one", "sad", "cry", "cried", "again", "lost", "worst", "hate", "used to", "laughed at", "ignored", "nothing"]
const SURPRISE := ["bỗng", "đột nhiên", "bất ngờ", "trời ơi", "cái gì", "không thể tin", "giật mình", "sốc", "hóa ra", "suddenly", "then", "slammed", "what", "wow", "shock", "couldn't believe", "can't believe", "unbelievable", "out of nowhere"]
const THINK := ["bí mật", "biết", "nghĩ", "tại sao", "vì sao", "làm sao", "có lẽ", "nhớ", "kế hoạch", "ý tưởng", "thắc mắc", "secret", "knew", "know", "think", "thought", "guess", "why", "how", "wonder", "maybe", "remember", "thing", "idea", "plan"]
const INTRO := ["đây là", "tên là", "tôi là", "mình là", "giới thiệu", "this is", "meet ", "he's", "she's", "they're", "that's", "my name", "i'm "]
const HAPPY := ["thắng", "tuyệt", "cuối cùng", "yêu", "vui", "hạnh phúc", "được rồi", "đầu tiên", "cười", "won", "win", "best", "amazing", "finally", "love", "happy", "laugh", "yes", "caught", "first"]
const ANGRY := ["tức giận", "giận", "bực", "điên", "ném", "bất công", " ngu ", "angry", "mad", "furious", "hard", "threw", "unfair", "stupid"]

const POOL_CALM := ["act_hands_on_hips", "act_cross_arms", "act_look_around", "act_nod", "act_scratch_head", "act_explain"]
const POOL_SAD := ["act_disappointed", "act_shake_head", "act_bored"]
const POOL_SURPRISE := ["act_hand_forehead", "act_startled", "act_cover_mouth"]
const POOL_THINK := ["act_think_chin", "act_scratch_head", "act_look_around"]
const POOL_INTRO := ["act_present", "act_point", "act_explain"]
const POOL_HAPPY := ["act_clap", "act_celebrate", "act_giggle"]
const POOL_ANGRY := ["act_angry_stomp", "act_cross_arms", "act_shake_head"]
const HEAD_ONLY := ["act_nod", "act_shake_head", "act_look_around"]
const ADDITIVE := ["act_giggle", "act_laugh"]


static func mood_of(text: String) -> String:
	var s: String = " " + text.to_lower() + " "
	if text.strip_edges().ends_with("?"):
		return "question"
	for w: String in SURPRISE:
		if s.contains(w):
			return "surprise"
	for w2: String in SAD:
		if s.contains(w2):
			return "sad"
	for w3: String in ANGRY:
		if s.contains(w3):
			return "angry"
	for w4: String in HAPPY:
		if s.contains(w4):
			return "happy"
	for w5: String in INTRO:
		if s.contains(w5):
			return "intro"
	for w6: String in THINK:
		if s.contains(w6):
			return "think"
	return "calm"


static func pick(mood: String, seed: int, prev: String) -> String:
	var pool: Array = POOL_CALM
	match mood:
		"question": pool = ["act_shrug", "act_scratch_head", "act_think_chin"]
		"surprise": pool = POOL_SURPRISE
		"sad": pool = POOL_SAD
		"angry": pool = POOL_ANGRY
		"happy": pool = POOL_HAPPY
		"intro": pool = POOL_INTRO
		"think": pool = POOL_THINK
	var a: String = str(pool[absi(seed) % pool.size()])
	if a == prev:
		a = str(pool[(absi(seed) + 1) % pool.size()])
	return a


static func layer_of(aid: String) -> String:
	if aid in HEAD_ONLY:
		return "head"
	if aid in ADDITIVE:
		return "additive"
	return "upper"


static func expression_for(mood: String) -> String:
	match mood:
		"sad": return "exp_sad"
		"surprise": return "exp_surprised"
		"happy": return "exp_happy"
		"angry": return "exp_angry"
		"think", "question": return "exp_curious"
	return ""


## events: the scene's resolved events; lines: scene_lines; shots: tl shots of this scene;
## shot_defs: shot_id -> authored shot dict; cast: Array of cast ids present; registry for natural durations.
static func build(scenes: Dictionary, sc: Dictionary, lines: Array, events: Array, shot_defs: Dictionary, cast: Array, registry: RefCounted) -> Array:
	var out: Array = []
	var dir: Dictionary = scenes.get("director", {})
	if not bool(dir.get("auto_acting", true)):
		return out
	var hero: String = str(dir.get("hero", ""))
	var busy: Dictionary = {}   # cid -> [[s, e], ...] authored windows
	for ev: Dictionary in events:
		var ty: String = str(ev.get("type", ""))
		if ty in ["action", "move", "sit", "lie", "prop_use", "prop_throw", "prop_attach"]:
			var cid: String = str(ev.get("target", ev.get("actor", "")))
			var s0: float = float(ev.get("time", 0.0))
			var e0: float = float(ev.get("until_time", ev.get("end_time", s0 + 1.6)))
			if ty == "action" and not ev.has("until_time"):
				e0 = s0 + float(registry.get_asset(str(ev.get("action", ""))).get("natural_duration", 1.6)) if registry != null else s0 + 1.6
			if not busy.has(cid):
				busy[cid] = []
			(busy[cid] as Array).append([s0 - 0.2, e0 + 0.2])
	var last_pick: Dictionary = {}
	var nod_flip: bool = false
	for l: Dictionary in lines:
		var ls: float = float(l["start"])
		var le: float = float(l["end"])
		var sp: String = str(l["speaker"])
		var sd: Dictionary = shot_defs.get(str(l["shot_id"]), {})
		var cam_t: String = str(sd.get("camera", {}).get("target", ""))
		var mood: String = mood_of(str(l.get("text", "")))
		if not cast.has(sp):
			# narration: the framed character acts (and the hero, if different and present)
			var actors: Array = []
			if cast.has(cam_t):
				actors.append(cam_t)
			if cast.has(hero) and not actors.has(hero):
				actors.append(hero)
			var segs: Array = [[ls, le]]
			if le - ls > 2.6:
				var mid: float = (ls + le) * 0.5
				segs = [[ls, mid], [mid, le]]
			for ai: int in range(actors.size()):
				var cid2: String = str(actors[ai])
				for si: int in range(segs.size()):
					var a0: float = float(segs[si][0])
					var a1: float = float(segs[si][1])
					if _overlaps(busy.get(cid2, []), a0, a1):
						continue
					var seed: int = (str(l["line_id"]) + cid2 + str(si)).hash()
					var aid: String = pick(mood if si == 0 else ("calm" if mood in ["intro", "question"] else mood), seed, str(last_pick.get(cid2, "")))
					if registry != null and registry.get_asset(aid).is_empty():
						continue
					last_pick[cid2] = aid
					out.append(_ev(sc, l, cid2, aid, a0 + 0.05, a1 - 0.05))
				if ai == 0 and si_has_expr(events, cid2, ls, le) == false:
					var ex: String = expression_for(mood)
					if ex != "":
						out.append({"type": "expression", "target": cid2, "expression": ex, "time": snappedf(ls, 0.001), "shot_id": l["shot_id"], "scene_id": sc["scene_id"], "index": 9000, "auto": "rc22_acting"})
		else:
			# dialogue: one listener reacts near the end of lines longer than 1.2 s
			if le - ls < 1.2:
				continue
			var listener: String = ""
			if cast.has(cam_t) and cam_t != sp:
				listener = cam_t
			elif cast.has(hero) and hero != sp:
				listener = hero
			if listener.is_empty():
				continue
			var r0: float = maxf(ls + 0.3, le - 1.1)
			if _overlaps(busy.get(listener, []), r0, le + 0.3):
				continue
			nod_flip = not nod_flip
			var react: String = "act_shake_head" if mood in ["sad", "angry"] else ("act_nod" if nod_flip else "act_look_around" if mood == "surprise" else "act_nod")
			out.append(_ev(sc, l, listener, react, r0, minf(le + 0.25, r0 + 1.3)))
	return out


static func si_has_expr(events: Array, cid: String, s: float, e: float) -> bool:
	for ev: Dictionary in events:
		if str(ev.get("type", "")) == "expression" and str(ev.get("target", "")) == cid and float(ev["time"]) >= s - 0.3 and float(ev["time"]) <= e:
			return true
	return false


static func _overlaps(wins: Array, a: float, b: float) -> bool:
	for w: Array in wins:
		if a < float(w[1]) and b > float(w[0]):
			return true
	return false


static func _ev(sc: Dictionary, l: Dictionary, cid: String, aid: String, a: float, b: float) -> Dictionary:
	var ly: String = layer_of(aid)
	return {"type": "action", "target": cid, "action": aid, "layer": ly, "time": snappedf(a, 0.001), "until_time": snappedf(maxf(a + 0.6, b), 0.001),
		"blend_in": 0.3, "blend_out": 0.35, "weight": 0.9 if ly == "upper" else 1.0,
		"shot_id": l["shot_id"], "scene_id": sc["scene_id"], "index": 9000, "auto": "rc22_acting"}
