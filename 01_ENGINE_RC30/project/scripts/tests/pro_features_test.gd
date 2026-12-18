extends SceneTree
## RC25: character sets (create, hot reload, valid in Scene JSON, update, delete) + series (create, add, list) + text styles.
const Registry: GDScript = preload("res://scripts/core/registry.gd")
const CastSets: GDScript = preload("res://scripts/core/cast_sets.gd")
const Series: GDScript = preload("res://scripts/core/series.gd")
const TextStyles: GDScript = preload("res://scripts/core/text_styles.gd")
const SceneValidator: GDScript = preload("res://scripts/scene/scene_validator.gd")

var fails: int = 0
var checks: int = 0

func check(name: String, ok: bool) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL " + name)

func _initialize() -> void:
	var reg: RefCounted = Registry.new()
	reg.load_dir("res://packs")
	var tmp: String = OS.get_user_data_dir().path_join("rc25test_%d" % Time.get_ticks_usec())
	var packs: String = tmp.path_join("packs")
	DirAccess.make_dir_recursive_absolute(packs)
	check("slug tieng Viet", CastSets.slug("Gia đình Ông Nội") == "gia_dinh_ong_noi")
	var chars: Array = [
		{"name": "Ông Nội", "base": "chr_grandpa_joe", "look": {"hair_style": "bald", "shirt_style": "kimono", "shirt": "#224488", "accessories": ["glasses", "crown"], "facial_hair": "beard"}, "note": "Ông nội nghiêm"},
		{"name": "Bé Na", "base": "chr_mia", "look": {"hair_style": "twin_tails", "hair_color": "#ff66aa", "accessories": ["cat_ears"], "skirt": "pleated"}}]
	var r: Dictionary = CastSets.save_set(reg, packs, "Gia đình Ông Nội", chars)
	check("luu bo nhan vat", bool(r["ok"]))
	check("2 ID dung mau", (r.get("ids", []) as Array) == ["chr_u_gia_dinh_ong_noi_ong_noi", "chr_u_gia_dinh_ong_noi_be_na"])
	var a: Dictionary = reg.get_asset("chr_u_gia_dinh_ong_noi_ong_noi")
	check("registry nap ngay", not a.is_empty() and str(a["appearance_slots"]["shirt_style"]["default"]) == "kimono")
	var app: Dictionary = reg.resolve_appearance("chr_u_gia_dinh_ong_noi_be_na", {})
	check("ngoai hinh hop le", (app["errors"] as Array).is_empty() and str(app["appearance"]["hair_style"]) == "twin_tails")
	var bad: Dictionary = CastSets.save_set(reg, packs, "Bo Loi", [{"name": "X", "base": "chr_ari", "look": {"hair_style": "khong_co"}}])
	check("tu choi gia tri sai", not bool(bad["ok"]))
	var sets: Array = CastSets.list_sets(packs)
	check("liet ke 1 bo", sets.size() == 1 and (sets[0]["characters"] as Array).size() == 2)
	# use the new character in a scene
	var sc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://samples/scenes.picked_last.json"))
	sc["cast"][0]["character"] = "chr_u_gia_dinh_ong_noi_be_na"
	var iss: Array = SceneValidator.new().validate(reg, sc)
	var errs: Array = iss.filter(func(i: Dictionary) -> bool: return str(i["sev"]) == "E")
	check("kich ban dung nhan vat tu tao: 0 loi", errs.is_empty())
	# update: rename one, still 2 assets, old id gone
	chars[1]["name"] = "Bé Mèo"
	var r2: Dictionary = CastSets.save_set(reg, packs, "Gia đình Ông Nội", chars)
	check("cap nhat bo", bool(r2["ok"]) and reg.get_asset("chr_u_gia_dinh_ong_noi_be_na").is_empty() and not reg.get_asset("chr_u_gia_dinh_ong_noi_be_meo").is_empty())
	CastSets.delete_set(reg, packs, "Gia đình Ông Nội")
	check("xoa bo", CastSets.list_sets(packs).is_empty() and reg.get_asset("chr_u_gia_dinh_ong_noi_ong_noi").is_empty())
	# series
	var root: String = tmp.path_join("root")
	var s: Dictionary = Series.create(root, "Ông nội bí ẩn")
	check("tao bo phim", FileAccess.file_exists(str(s["dir"]).path_join("series.json")))
	check("them tap 1", Series.add_episode(s, ProjectSettings.globalize_path("res://samples/scenes.scary_grandpa.json")) == "")
	check("them tap 2", Series.add_episode(s, ProjectSettings.globalize_path("res://samples/scenes.picked_last.json")) == "")
	check("tu choi file khong phai kich ban", Series.add_episode(s, ProjectSettings.globalize_path("res://project.godot")) != "")
	var ls: Array = Series.list_series(root)
	check("liet ke bo phim, 2 tap, file ton tai", ls.size() == 1 and (ls[0]["episodes"] as Array).size() == 2 and FileAccess.file_exists(Series.episode_path(ls[0], ls[0]["episodes"][1])))
	# text styles
	check("8 bo mau chu", TextStyles.ids().size() == 8)
	check("tieu de nhiem vu theo ngon ngu", TextStyles.mission_head("roblox_vang", "vi") == "★ NHIỆM VỤ ★" and TextStyles.mission_head("roblox_vang", "en") == "★ MISSION ★")
	print("PRO_FEATURES_RESULT %s checks=%d failures=%d" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(0 if fails == 0 else 1)
