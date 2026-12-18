extends RefCounted
## Kiem tra JSON Schema (tap con Draft 2020-12 du cho scenes.schema.json):
## type, $ref (#/$defs/..), required, properties, additionalProperties, enum, const, pattern, minimum, maximum,
## minLength, maxLength, minItems, maxItems, items, oneOf, anyOf, allOf, not, if/then/else.
## Khong thuc thi gi tu du lieu. Tra ve danh sach {path, msg}.

var root: Dictionary = {}
var _re_cache: Dictionary = {}


func _init(schema: Dictionary) -> void:
	root = schema


func validate(data: Variant) -> Array:
	var errs: Array = []
	_check(data, root, "", errs)
	return errs


func _ok(data: Variant, schema: Dictionary) -> bool:
	var e: Array = []
	_check(data, schema, "", e)
	return e.is_empty()


func _resolve_ref(ref: String) -> Dictionary:
	if not ref.begins_with("#/"):
		return {}
	var node: Variant = root
	for part: String in ref.substr(2).split("/"):
		if node is Dictionary and (node as Dictionary).has(part):
			node = node[part]
		else:
			return {}
	return node if node is Dictionary else {}


func _type_ok(data: Variant, t: String) -> bool:
	match t:
		"object": return data is Dictionary
		"array": return data is Array
		"string": return data is String
		"boolean": return data is bool
		"null": return data == null
		"number": return (data is float or data is int) and not (data is bool)
		"integer":
			if data is int:
				return true
			return data is float and is_finite(data) and floorf(data) == data
	return false


func _regex(p: String) -> RegEx:
	if not _re_cache.has(p):
		_re_cache[p] = RegEx.create_from_string(p)
	return _re_cache[p]


func _eq(a: Variant, b: Variant) -> bool:
	if (a is float or a is int) and (b is float or b is int) and not (a is bool) and not (b is bool):
		return float(a) == float(b)
	if typeof(a) != typeof(b):
		return false
	return a == b


func _check(data: Variant, s: Dictionary, path: String, errs: Array) -> void:
	var where: String = path if path != "" else "(goc)"
	if s.has("$ref"):
		_check(data, _resolve_ref(str(s["$ref"])), path, errs)
	if s.has("type"):
		var types: Array = s["type"] if s["type"] is Array else [s["type"]]
		var any: bool = false
		for t: Variant in types:
			if _type_ok(data, str(t)):
				any = true
		if not any:
			errs.append({"path": where, "msg": "kiểu sai: cần %s" % "/".join(types)})
			return
	if s.has("enum"):
		var found: bool = false
		for v: Variant in s["enum"]:
			if _eq(v, data):
				found = true
		if not found:
			errs.append({"path": where, "msg": "giá trị %s không hợp lệ, chọn một trong: %s" % [JSON.stringify(data), JSON.stringify(s["enum"])]})
	if s.has("const") and not _eq(s["const"], data):
		errs.append({"path": where, "msg": "phải bằng %s" % JSON.stringify(s["const"])})
	if data is String:
		var st: String = data
		if s.has("pattern") and _regex(str(s["pattern"])).search(st) == null:
			errs.append({"path": where, "msg": "'%s' không khớp mẫu %s" % [st.left(60), s["pattern"]]})
		if s.has("minLength") and st.length() < int(s["minLength"]):
			errs.append({"path": where, "msg": "chuỗi quá ngắn"})
		if s.has("maxLength") and st.length() > int(s["maxLength"]):
			errs.append({"path": where, "msg": "chuỗi dài quá %d ký tự" % int(s["maxLength"])})
	if (data is float or data is int) and not (data is bool):
		if s.has("minimum") and float(data) < float(s["minimum"]):
			errs.append({"path": where, "msg": "%s nhỏ hơn %s" % [data, s["minimum"]]})
		if s.has("maximum") and float(data) > float(s["maximum"]):
			errs.append({"path": where, "msg": "%s lớn hơn %s" % [data, s["maximum"]]})
	if data is Array:
		var arr: Array = data
		if s.has("minItems") and arr.size() < int(s["minItems"]):
			errs.append({"path": where, "msg": "cần ít nhất %d phần tử" % int(s["minItems"])})
		if s.has("maxItems") and arr.size() > int(s["maxItems"]):
			errs.append({"path": where, "msg": "tối đa %d phần tử" % int(s["maxItems"])})
		if s.has("items") and s["items"] is Dictionary:
			for i: int in range(arr.size()):
				_check(arr[i], s["items"], "%s/%d" % [path, i] if path != "" else str(i), errs)
	if data is Dictionary:
		var obj: Dictionary = data
		for r: Variant in s.get("required", []):
			if not obj.has(r):
				errs.append({"path": where, "msg": "thiếu trường bắt buộc '%s'" % r})
		var props: Dictionary = s.get("properties", {})
		for k: Variant in obj.keys():
			var sub: String = "%s/%s" % [path, k] if path != "" else str(k)
			if props.has(k):
				_check(obj[k], props[k], sub, errs)
			elif s.has("additionalProperties"):
				var ap: Variant = s["additionalProperties"]
				if ap is bool and ap == false:
					errs.append({"path": where, "msg": "trường lạ '%s' không được phép" % k})
				elif ap is Dictionary:
					_check(obj[k], ap, sub, errs)
	for sub_s: Variant in s.get("allOf", []):
		_check(data, sub_s, path, errs)
	if s.has("anyOf"):
		var okc: bool = false
		for sub_s2: Variant in s["anyOf"]:
			if _ok(data, sub_s2):
				okc = true
				break
		if not okc:
			errs.append({"path": where, "msg": "không khớp dạng nào (anyOf)"})
	if s.has("oneOf"):
		var n: int = 0
		for sub_s3: Variant in s["oneOf"]:
			if _ok(data, sub_s3):
				n += 1
		if n != 1:
			errs.append({"path": where, "msg": "phải khớp đúng một dạng (oneOf), đang khớp %d" % n})
	if s.has("not") and _ok(data, s["not"]):
		errs.append({"path": where, "msg": "dạng này không được phép (not)"})
	if s.has("if"):
		if _ok(data, s["if"]):
			if s.has("then"):
				_check(data, s["then"], path, errs)
		elif s.has("else"):
			_check(data, s["else"], path, errs)
