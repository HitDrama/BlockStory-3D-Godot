extends RefCounted
## V0.18: goi tai nguyen (blockstory.asset_pack/1) - kiem tra + cai dat. Tham chieu: docs/spec/reference_validator/asset_pack_ref.py
## Nguyen tac: chi DOC du lieu khai bao + GLB/glTF; khong bao gio chay ma trong goi. Chuyen doi FBX/OBJ/DAE/BLEND chi qua
## script Blender tin cay cua tool (blender/bs_convert.py). Generator khai bao (blockstory_parts) dung hinh bang Godot roi xuat GLB.

const NodeLifecycle: GDScript = preload("res://scripts/core/node_lifecycle.gd")
const GlbRuntime: GDScript = preload("res://scripts/assets/glb_runtime.gd")
const ALLOWED_EXT: Array[String] = ["json", "glb", "gltf", "bin", "png", "jpg", "jpeg", "txt", "md", "fbx", "obj", "mtl", "dae", "blend"]
const CONVERT_EXT: Array[String] = ["fbx", "obj", "dae", "blend"]
const COPY_EXT: Array[String] = ["glb", "gltf", "bin", "png", "jpg", "jpeg", "txt", "md"]
const LICENSES: Array[String] = ["CC0-1.0", "CC-BY-4.0", "CC-BY-3.0", "MIT", "Apache-2.0", "LicenseRef-Own"]
const NEED_AUTHOR: Array[String] = ["CC-BY-4.0", "CC-BY-3.0", "MIT", "Apache-2.0"]
const EXT_OK: Array[String] = ["KHR_materials_emissive_strength", "KHR_texture_transform", "KHR_materials_unlit", "KHR_mesh_quantization", "KHR_materials_specular", "KHR_materials_ior"]
const RIG_NEED: Array[String] = ["Hips", "Spine", "UpperArmL", "UpperArmR", "ForearmL", "ForearmR", "ThighL", "ThighR", "ShinL", "ShinR"]
const SHAPES: Array[String] = ["box", "cylinder", "sphere", "cone"]
const LIMIT_FILE_MB: int = 64
const LIMIT_TRIS: int = 200000
const LIMIT_NODES: int = 2000
const LIMIT_IMAGES: int = 16
const LIMIT_PARTS: int = 400
const TEMPLATE_CHR: String = "chr_ari"

var issues: Array = []        # [{level, code, msg}]


func _e(code: String, msg: String) -> void:
	issues.append({"level": "E", "code": code, "msg": msg})


func _w(code: String, msg: String) -> void:
	issues.append({"level": "W", "code": code, "msg": msg})


func errors() -> Array:
	return issues.filter(func(i: Dictionary) -> bool: return i["level"] == "E")


func codes() -> Array:
	var d: Dictionary = {}
	for i: Dictionary in issues:
		d[i["code"]] = true
	var k: Array = d.keys()
	k.sort()
	return k


func report_text() -> String:
	var out: PackedStringArray = []
	for i: Dictionary in issues:
		out.append("%s %s %s" % [i["level"], i["code"], i["msg"]])
	out.append("ASSET_PACK=%s" % ("FAIL" if not errors().is_empty() else "PASS"))
	return "\n".join(out)


# ------------------------------------------------------------------ doc GLB / glTF (khong chay gi)
static func gltf_json(path: String) -> Dictionary:
	## -> {json} hoac {code, msg}
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"code": "A007", "msg": "không mở được file"}
	var raw: PackedByteArray = f.get_buffer(f.get_length())
	f.close()
	if path.to_lower().ends_with(".gltf"):
		var j: Variant = JSON.parse_string(raw.get_string_from_utf8())
		return {"json": j} if j is Dictionary else {"code": "A009", "msg": "glTF JSON hỏng"}
	if raw.size() < 20 or raw.slice(0, 4).get_string_from_ascii() != "glTF":
		return {"code": "A008", "msg": "không phải GLB (thiếu 'glTF')"}
	var ver: int = raw.decode_u32(4)
	var total: int = raw.decode_u32(8)
	if ver != 2 or total != raw.size():
		return {"code": "A008", "msg": "GLB sai phiên bản (%d) hoặc độ dài (%d / %d)" % [ver, total, raw.size()]}
	var clen: int = raw.decode_u32(12)
	if raw.slice(16, 20).get_string_from_ascii() != "JSON" or 20 + clen > raw.size():
		return {"code": "A008", "msg": "GLB thiếu khối JSON"}
	var j2: Variant = JSON.parse_string(raw.slice(20, 20 + clen).get_string_from_utf8())
	return {"json": j2} if j2 is Dictionary else {"code": "A009", "msg": "GLB có JSON hỏng"}


## -> {issues:[[lvl,code,msg]], triangles, nodes:[ten], anims:[ten], skinned}
static func inspect_gltf(path: String) -> Dictionary:
	var out: Array = []
	var info: Dictionary = {"triangles": 0, "nodes": [], "anims": [], "skinned": false}
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f != null and f.get_length() > LIMIT_FILE_MB * 1024 * 1024:
		out.append(["E", "A012", "file > %d MB" % LIMIT_FILE_MB])
		info["issues"] = out
		return info
	var r: Dictionary = gltf_json(path)
	if not r.has("json"):
		out.append(["E", str(r["code"]), str(r["msg"])])
		info["issues"] = out
		return info
	var g: Dictionary = r["json"]
	if str(g.get("asset", {}).get("version", "")) != "2.0":
		out.append(["E", "A009", "glTF phải là phiên bản 2.0"])
		info["issues"] = out
		return info
	for ext: Variant in g.get("extensionsRequired", []):
		if not EXT_OK.has(str(ext)):
			out.append(["E", "A011", "phần mở rộng không hỗ trợ: %s" % str(ext)])
	for kind: String in ["buffers", "images"]:
		for bv: Variant in g.get(kind, []):
			if not (bv is Dictionary) or not (bv as Dictionary).has("uri"):
				continue
			var u: String = str(bv["uri"])
			if u.begins_with("data:"):
				continue
			if u.contains(":") or u.begins_with("/") or u.begins_with("\\") or u.replace("\\", "/").split("/").has(".."):
				out.append(["E", "A010", "đường dẫn ngoài gói không được phép: %s" % u])
			elif not FileAccess.file_exists(path.get_base_dir().path_join(u)):
				out.append(["E", "A007", "thiếu file %s" % u])
	var acc: Array = g.get("accessors", [])
	var tri: int = 0
	for m: Variant in g.get("meshes", []):
		for p: Variant in (m as Dictionary).get("primitives", []):
			var pd: Dictionary = p
			if int(pd.get("mode", 4)) != 4:
				continue
			if pd.has("indices") and int(pd["indices"]) < acc.size():
				tri += int((acc[int(pd["indices"])] as Dictionary).get("count", 0)) / 3
			elif int(pd.get("attributes", {}).get("POSITION", -1)) >= 0 and int(pd["attributes"]["POSITION"]) < acc.size():
				tri += int((acc[int(pd["attributes"]["POSITION"])] as Dictionary).get("count", 0)) / 3
	info["triangles"] = tri
	var names: Array = []
	for n: Variant in g.get("nodes", []):
		names.append(str((n as Dictionary).get("name", "")))
	info["nodes"] = names
	var an: Array = []
	for a: Variant in g.get("animations", []):
		an.append(str((a as Dictionary).get("name", "")))
	info["anims"] = an
	info["skinned"] = (g.get("skins", []) as Array).size() > 0
	if tri > LIMIT_TRIS:
		out.append(["E", "A012", "quá nặng: %d tam giác (tối đa %d)" % [tri, LIMIT_TRIS]])
	if names.size() > LIMIT_NODES:
		out.append(["E", "A012", "quá nhiều node: %d" % names.size()])
	if (g.get("images", []) as Array).size() > LIMIT_IMAGES:
		out.append(["E", "A012", "quá nhiều ảnh: %d" % (g.get("images", []) as Array).size()])
	info["issues"] = out
	return info


static func _hex(s: String) -> bool:
	return RegEx.create_from_string("^#[0-9a-fA-F]{6}$").search(s) != null


static func _num(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT


func _check_generator(gen: Variant, w: String) -> void:
	if not (gen is Dictionary) or str((gen as Dictionary).get("kind", "")) != "blockstory_parts" or not ((gen as Dictionary).get("parts") is Array) or ((gen as Dictionary)["parts"] as Array).is_empty():
		_e("A016", "%s: generator phải là {kind: blockstory_parts, parts: [...]}" % w)
		return
	var parts: Array = gen["parts"]
	if parts.size() > LIMIT_PARTS:
		_e("A016", "%s: quá %d phần" % [w, LIMIT_PARTS])
	for i: int in range(parts.size()):
		var p: Variant = parts[i]
		if not (p is Dictionary) or not SHAPES.has(str((p as Dictionary).get("shape", ""))):
			_e("A016", "%s.parts[%d]: shape phải là %s" % [w, i, str(["box", "cone", "cylinder", "sphere"])])
			continue
		var pd: Dictionary = p
		if not _hex(str(pd.get("color", ""))):
			_e("A016", "%s.parts[%d]: color phải dạng #rrggbb" % [w, i])
		var c: Variant = pd.get("center", [0, 0, 0])
		var c_ok: bool = c is Array and (c as Array).size() == 3
		if c_ok:
			for x: Variant in c:
				c_ok = c_ok and _num(x) and absf(float(x)) <= 50.0
		if not c_ok:
			_e("A016", "%s.parts[%d]: center phải là [x,y,z] trong ±50 m" % [w, i])
		if str(pd["shape"]) == "box":
			var s: Variant = pd.get("size", null)
			var s_ok: bool = s is Array and (s as Array).size() == 3
			if s_ok:
				for x2: Variant in s:
					s_ok = s_ok and _num(x2) and float(x2) > 0.0 and float(x2) <= 50.0
			if not s_ok:
				_e("A016", "%s.parts[%d]: size phải là [x,y,z] > 0" % [w, i])
		else:
			if not (_num(pd.get("radius", null)) and float(pd["radius"]) > 0.0 and float(pd["radius"]) <= 25.0):
				_e("A016", "%s.parts[%d]: radius phải > 0" % [w, i])
			if ["cylinder", "cone"].has(str(pd["shape"])) and not (_num(pd.get("height", null)) and float(pd["height"]) > 0.0 and float(pd["height"]) <= 50.0):
				_e("A016", "%s.parts[%d]: height phải > 0" % [w, i])


static func _walk_files(dir_path: String, rel: String, out: Array) -> void:
	var d: DirAccess = DirAccess.open(dir_path)
	if d == null:
		return
	var files: Array = Array(d.get_files())
	files.sort()
	for f: String in files:
		out.append(rel + f if rel == "" else rel.path_join(f))
	for sub: String in d.get_directories():
		_walk_files(dir_path.path_join(sub), sub if rel == "" else rel.path_join(sub), out)


## Kiem tra goi. existing: id da co (registry); blender_ok: co Blender de chuyen FBX/OBJ...
func check(pack_dir: String, existing: Array = [], blender_ok: bool = false) -> Dictionary:
	issues.clear()
	var mp: String = pack_dir.path_join("asset_pack.json")
	if not FileAccess.file_exists(mp):
		_e("A001", "thiếu asset_pack.json")
		return {}
	var m: Variant = JSON.parse_string(FileAccess.get_file_as_string(mp))
	if m == null:
		_e("A001", "asset_pack.json hỏng")
		return {}
	if not (m is Dictionary) or str((m as Dictionary).get("schema", "")) != "blockstory.asset_pack/1":
		_e("A002", "schema phải là blockstory.asset_pack/1")
		return {}
	var all_files: Array = []
	_walk_files(pack_dir, "", all_files)
	for f: String in all_files:
		if not ALLOWED_EXT.has(f.get_extension().to_lower()):
			_e("A004", "file không được phép trong gói: %s (gói không được chứa mã chạy được)" % f)
	var md: Dictionary = m
	var pid: String = str(md.get("pack", {}).get("pack_id", ""))
	if RegEx.create_from_string("^[a-z0-9]+(_[a-z0-9]+)*$").search(pid) == null:
		_e("A003", "pack_id sai mẫu: '%s'" % pid)
	var seen: Dictionary = {}
	for x: Variant in existing:
		seen[str(x)] = true
	var assets: Variant = md.get("assets", [])
	if not (assets is Array) or (assets as Array).is_empty():
		_e("A005", "gói không có assets")
		assets = []
	var id_re: RegEx = RegEx.create_from_string("^(chr|prp)_usr_[a-z0-9]+(_[a-z0-9]+)*$")
	var infos: Dictionary = {}
	for i: int in range((assets as Array).size()):
		var w: String = "assets[%d]" % i
		var av: Variant = assets[i]
		if not (av is Dictionary):
			_e("A005", w + " không phải object")
			continue
		var a: Dictionary = av
		var aid: String = str(a.get("id", ""))
		var typ: String = str(a.get("type", ""))
		if id_re.search(aid) == null or {"chr": "character", "prp": "prop"}[aid.substr(0, 3)] != typ:
			_e("A005", "%s: id '%s' phải là chr_usr_* (character) hoặc prp_usr_* (prop) khớp type '%s'" % [w, aid, typ])
		elif seen.has(aid):
			_e("A014", "%s: id '%s' đã có" % [w, aid])
		seen[aid] = true
		var lic: Variant = a.get("license", {})
		var spdx: String = str((lic as Dictionary).get("spdx", "")) if lic is Dictionary else ""
		if not LICENSES.has(spdx):
			_e("A006", "%s: giấy phép '%s' không nằm trong danh sách cho phép %s" % [w, spdx, str(["Apache-2.0", "CC-BY-3.0", "CC-BY-4.0", "CC0-1.0", "LicenseRef-Own", "MIT"])])
		elif NEED_AUTHOR.has(spdx) and str((lic as Dictionary).get("author", "")).strip_edges() == "":
			_e("A006", "%s: giấy phép %s cần ghi tác giả" % [w, spdx])
		if str(a.get("ai_hint", "")).strip_edges() == "":
			_w("W001", "%s: nên có ai_hint" % w)
		var h: Variant = a.get("height_m", 1.0)
		if not _num(h) or float(h) < 0.05 or float(h) > 30.0:
			_e("A005", "%s: height_m phải trong 0.05..30" % w)
		if a.has("generator"):
			if typ != "prop":
				_e("A016", "%s: generator chỉ dùng cho đồ vật" % w)
			_check_generator(a["generator"], w)
			continue
		var f2: String = str(a.get("file", ""))
		if f2 == "" or f2.replace("\\", "/").split("/").has("..") or f2.begins_with("/") or f2.contains(":"):
			_e("A007", "%s: file không hợp lệ '%s'" % [w, f2])
			continue
		var fp: String = pack_dir.path_join(f2)
		if not FileAccess.file_exists(fp):
			_e("A007", "%s: thiếu file %s" % [w, f2])
			continue
		var ext: String = f2.get_extension().to_lower()
		if CONVERT_EXT.has(ext):
			if not blender_ok:
				_e("A015", "%s: %s cần Blender để đổi sang GLB (chưa tìm thấy Blender)" % [w, f2])
			continue
		if ext != "glb" and ext != "gltf":
			_e("A007", "%s: file phải là .glb/.gltf (hoặc .fbx/.obj/.dae/.blend khi có Blender)" % w)
			continue
		var info: Dictionary = inspect_gltf(fp)
		var bad: bool = false
		for it: Array in info["issues"]:
			issues.append({"level": it[0], "code": it[1], "msg": "%s: %s" % [w, it[2]]})
			bad = bad or it[0] == "E"
		if bad:
			continue
		infos[aid] = info
		if typ == "character":
			if str(a.get("rig_map", "blockstory_parts")) != "blockstory_parts":
				_e("A013", "%s: rig_map chỉ hỗ trợ 'blockstory_parts'" % w)
			var miss: Array = []
			for nm: String in RIG_NEED:
				if not (info["nodes"] as Array).has(nm):
					miss.append(nm)
			if not miss.is_empty():
				_e("A013", "%s: thiếu phần rig %s (tên node phải theo rig blocky_v1)" % [w, ",".join(miss)])
		var anim: String = str(a.get("anim", ""))
		if anim != "" and not (info["anims"] as Array).has(anim):
			_e("A017", "%s: không có hoạt ảnh '%s' (có: %s)" % [w, anim, ",".join(info["anims"]) if not (info["anims"] as Array).is_empty() else "không"])
	return {"manifest": md, "infos": infos}


# ------------------------------------------------------------------ generator khai bao -> Node3D -> GLB
static func build_generator(gen: Dictionary) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Generated"
	var mats: Dictionary = {}
	var k: int = 0
	for p: Dictionary in gen.get("parts", []):
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "part_%03d" % k
		k += 1
		match str(p["shape"]):
			"box":
				var bm: BoxMesh = BoxMesh.new()
				bm.size = Vector3(float(p["size"][0]), float(p["size"][1]), float(p["size"][2]))
				mi.mesh = bm
			"sphere":
				var sm: SphereMesh = SphereMesh.new()
				sm.radius = float(p["radius"])
				sm.height = 2.0 * float(p["radius"])
				sm.radial_segments = 16
				sm.rings = 8
				mi.mesh = sm
			_:
				var cm: CylinderMesh = CylinderMesh.new()
				cm.bottom_radius = float(p["radius"])
				cm.top_radius = 0.0 if str(p["shape"]) == "cone" else float(p["radius"])
				cm.height = float(p["height"])
				cm.radial_segments = 16
				mi.mesh = cm
				match str(p.get("axis", "y")):
					"x":
						mi.rotation.z = PI / 2.0
					"z":
						mi.rotation.x = PI / 2.0
		var col: String = str(p["color"])
		if not mats.has(col):
			var m: StandardMaterial3D = StandardMaterial3D.new()
			m.albedo_color = Color(col)
			m.roughness = 0.7
			mats[col] = m
		mi.set_surface_override_material(0, mats[col])
		mi.position = Vector3(float(p["center"][0]), float(p["center"][1]), float(p["center"][2]))
		root.add_child(mi)
	return root


static func write_glb(root: Node3D, path: String) -> int:
	var doc: GLTFDocument = GLTFDocument.new()
	var st: GLTFState = GLTFState.new()
	var err: int = doc.append_from_scene(root, st)
	if err != OK:
		return err
	return doc.write_to_filesystem(st, path)


static func _copy(src: String, dst: String) -> bool:
	var f: FileAccess = FileAccess.open(src, FileAccess.READ)
	if f == null:
		return false
	var data: PackedByteArray = f.get_buffer(f.get_length())
	f.close()
	var o: FileAccess = FileAccess.open(dst, FileAccess.WRITE)
	if o == null:
		return false
	o.store_buffer(data)
	o.close()
	return true


static func _rm_tree(path: String) -> void:
	var d: DirAccess = DirAccess.open(path)
	if d == null:
		return
	for f: String in d.get_files():
		d.remove(f)
	for sub: String in d.get_directories():
		_rm_tree(path.path_join(sub))
	DirAccess.remove_absolute(path)


## Cai goi vao <packs_root>/<pack_id>/ : chep file, chuyen doi (Blender), sinh GLB tu generator, ghi pack.json cho registry.
## registry: de lay mau nhan vat + id da co. blender: BlenderBridge (co the null).
func install(pack_dir: String, packs_root: String, registry: RefCounted, blender: RefCounted = null) -> Dictionary:
	var existing: Array = registry.assets.keys() if registry != null else []
	var ck: Dictionary = check(pack_dir, existing, blender != null and bool(blender.call("available")))
	if not errors().is_empty():
		return {"ok": false, "report": report_text()}
	var md: Dictionary = ck["manifest"]
	var pid: String = str(md["pack"]["pack_id"])
	var dest: String = packs_root.path_join(pid)
	DirAccess.make_dir_recursive_absolute(packs_root)
	if DirAccess.dir_exists_absolute(dest):
		_rm_tree(dest)        # cai lai cung goi: thay ban cu (thu muc do tool tao)
	DirAccess.make_dir_recursive_absolute(dest)
	var all_files: Array = []
	_walk_files(pack_dir, "", all_files)
	for f: String in all_files:
		if COPY_EXT.has(f.get_extension().to_lower()):
			DirAccess.make_dir_recursive_absolute(dest.path_join(f).get_base_dir())
			if not _copy(pack_dir.path_join(f), dest.path_join(f)):
				_e("A007", "Không sao chép được " + f)
	if not _copy(pack_dir.path_join("asset_pack.json"), dest.path_join("asset_pack.json")):
		_e("A007", "Không sao chép được manifest")
	if not errors().is_empty(): return {"ok": false, "report": report_text()}
	var reg_assets: Array = []
	var log: PackedStringArray = []
	for a: Dictionary in md["assets"]:
		var aid: String = str(a["id"])
		var file: String = str(a.get("file", ""))
		if a.has("generator"):
			file = "gen_%s.glb" % aid
			var gn: Node3D = build_generator(a["generator"])
			var err: int = write_glb(gn, dest.path_join(file))
			NodeLifecycle.free_tree(gn)
			if err != OK:
				_e("A016", "%s: không xuất được GLB từ generator (lỗi %d)" % [aid, err])
				continue
			log.append("%s: generator -> %s" % [aid, file])
		elif CONVERT_EXT.has(file.get_extension().to_lower()):
			var out_glb: String = file.get_basename() + ".glb"
			var cv: Dictionary = blender.call("convert", pack_dir.path_join(file), dest.path_join(out_glb), {"scale": float(a.get("import_scale", 1.0))})
			if not bool(cv.get("ok", false)):
				_e("A015", "%s: Blender chuyển đổi thất bại: %s" % [aid, str(cv.get("log", "")).right(300)])
				continue
			var ii: Dictionary = inspect_gltf(dest.path_join(out_glb))
			if not (ii["issues"] as Array).is_empty():
				_e("A008", "%s: GLB sau chuyển đổi không đạt: %s" % [aid, str(ii["issues"])])
				continue
			file = out_glb
			log.append("%s: Blender %s -> %s" % [aid, a["file"], out_glb])
		var b: Dictionary = {"kind": "glb", "file": file, "height_m": float(a.get("height_m", 1.0)), "forward": str(a.get("forward", "+Z"))}
		if a.has("anim"):
			b["anim"] = str(a["anim"])
		var lic: Dictionary = a.get("license", {})
		var base: Dictionary = {"id": aid, "type": str(a["type"]), "name": a.get("name", {"vi": aid, "en": aid}), "version": str(md["pack"].get("version", "1.0.0")),
			"status": "ready", "license": {"spdx": str(lic.get("spdx", "")), "redistributable": str(lic.get("spdx", "")) != "LicenseRef-Own",
			"author": str(lic.get("author", "")), "source": str(lic.get("source", ""))}, "ai_hint": str(a.get("ai_hint", "")), "tags": a.get("tags", []), "builder": b,
			"source_pack": pid}
		if str(a["type"]) == "character":
			var tpl: Dictionary = registry.get_asset(TEMPLATE_CHR) if registry != null else {}
			var ch: Dictionary = tpl.duplicate(true)
			for kk: String in ["_pack", "_dir", "path"]:
				ch.erase(kk)
			ch.merge(base, true)
			b["keep_face"] = bool(a.get("keep_face", true))
			b["rig_map"] = "blockstory_parts"
			ch["height_m"] = float(a.get("height_m", 1.9))
			var slots: Dictionary = ch.get("appearance_slots", {})
			for k2: String in (a.get("appearance", {}) as Dictionary).keys():
				if slots.has(k2):
					(slots[k2] as Dictionary)["default"] = a["appearance"][k2]
			reg_assets.append(ch)
		else:
			# kich thuoc that sau khi chuan hoa (de cam/dat do)
			var tmp: Dictionary = base.duplicate(true)
			tmp["_dir"] = dest
			var pn: Node3D = GlbRuntime.make_prop(tmp)
			var box: AABB = GlbRuntime.aabb_of(pn)
			NodeLifecycle.free_tree(pn)
			base["size_m"] = [snappedf(box.size.x, 0.01), snappedf(box.size.y, 0.01), snappedf(box.size.z, 0.01)]
			reg_assets.append(base)
	if not errors().is_empty():
		return {"ok": false, "report": report_text()}
	var pack_json: Dictionary = {"schema": "blockstory.pack/1", "pack": {"pack_id": "usr_" + pid, "name": md["pack"].get("name", {}), "version": str(md["pack"].get("version", "1.0.0")),
		"author": str(md["pack"].get("author", "")), "source": "asset_pack"}, "assets": reg_assets}
	var o: FileAccess = FileAccess.open(dest.path_join("pack.json"), FileAccess.WRITE)
	if o == null: return {"ok": false, "report": "Không ghi được pack.json"}
	o.store_string(JSON.stringify(pack_json, " "))
	o.close()
	var rep: String = report_text() + "\n" + "\n".join(log) + "\nINSTALLED=%d -> %s" % [reg_assets.size(), dest]
	var o2: FileAccess = FileAccess.open(dest.path_join("install_report.txt"), FileAccess.WRITE)
	if o2 != null:
		o2.store_string(rep)
		o2.close()
	return {"ok": true, "dest": dest, "count": reg_assets.size(), "ids": reg_assets.map(func(x: Dictionary) -> String: return str(x["id"])), "report": rep}
