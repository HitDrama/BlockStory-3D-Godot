extends RefCounted
## RC23: wardrobe catalogue shared by every blocky character (built procedurally, own work, no external assets).
## The registry appends these options to each character's appearance_slots, so old characters get them too.

const HAIR: Array[String] = ["side_part", "curly", "afro", "mohawk", "bob", "twin_tails", "pigtails", "braids",
	"anime_long", "messy", "slick_back", "buzz", "hime", "wavy", "anime_spiky", "emo", "long_ponytail", "space_buns"]
const SHIRT: Array[String] = ["suit", "dress", "overalls", "vest", "tank_top", "lab_coat", "jersey", "puffer",
	"sailor", "leather_jacket", "sweater", "cardigan", "kimono", "police", "doctor", "chef",
	"long_coat", "cloak", "tunic", "nightgown"]
const ACC: Array[String] = ["headphones", "crown", "hair_bow", "cat_ears", "bunny_ears", "goggles", "beret", "cowboy_hat",
	"chef_hat", "police_cap", "sunglasses", "earrings", "necklace", "watch", "flower_clip", "halo", "horns", "headband",
	"bandana", "face_mask", "wings", "star_clip", "gold_chain", "headset_mic",
	"hood", "blindfold", "red_string", "shawl", "lantern_belt", "tophat_black"]
const BODY: Array[String] = ["tall", "chubby", "lanky"]
## RC29: kieu mat kinh di (ve tren texture mat)
const FACE_STYLES: Array[String] = ["normal", "blank", "mask", "hollow", "grin", "glow", "stone"]
const FACIAL: Array[String] = ["beard", "goatee", "stubble"]
const EYES: Array[String] = ["sleepy", "sharp", "sparkle"]


static func extend_slots(slots: Dictionary) -> Dictionary:
	var out: Dictionary = slots.duplicate(true)
	_add(out, "hair_style", HAIR)
	_add(out, "shirt_style", SHIRT)
	_add(out, "accessories", ACC)
	_add(out, "body_type", BODY)
	_add(out, "facial_hair", FACIAL)
	if not out.has("accent"):
		out["accent"] = {"kind": "color", "default": "#e0457b"}
	if not out.has("hair_color2"):
		out["hair_color2"] = {"kind": "color", "default": ""}
	_add(out, "eyes", ["classic"])
	if not out.has("figure"):
		out["figure"] = {"kind": "option", "default": "standard", "options": ["standard", "classic"]}
	if not out.has("face_style"):
		out["face_style"] = {"kind": "option", "default": "normal", "options": FACE_STYLES.duplicate()}
	if out.has("height_scale") and str((out["height_scale"] as Dictionary).get("kind", "")) == "number":
		var hs: Dictionary = out["height_scale"]
		hs["max"] = maxf(float(hs.get("max", 1.2)), 1.6)
		out["height_scale"] = hs
	if not out.has("skirt"):
		out["skirt"] = {"kind": "option", "default": "none", "options": ["none", "short", "long", "pleated"]}
	return out


static func _add(slots: Dictionary, key: String, extra: Array) -> void:
	if not slots.has(key):
		return
	var sd: Dictionary = slots[key]
	var opts: Array = (sd.get("options", []) as Array).duplicate()
	for o: String in extra:
		if not opts.has(o):
			opts.append(o)
	sd["options"] = opts
	slots[key] = sd
