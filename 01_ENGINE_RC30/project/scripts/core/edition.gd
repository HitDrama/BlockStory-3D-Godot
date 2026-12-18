extends RefCounted
## RC24: BlockStory editions. Free by default; Pro is unlocked by an offline key signed with the vendor's RSA key
## and bound to this computer's machine code. Only the PUBLIC key lives in the engine; keys are made with the
## separate vendor tool (TAO_KEY_PRO). Rules for each edition live here so UI and render share one source of truth.

const PUBLIC_KEY_PEM: String = """-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAwT8CywGxsx7Ul/FZceDh
iTIXSqrQV2cj6BHfySsvs3naBgoscK1ZeHrzqgq0t897meS4sCWBEhsNDdaqy6bd
rfrhsloyayw3PN91gYH0zgVtJkb5Xij6bOXyZSzo6HwvvdxEfbskAhSGIQiW24ZR
vj6aaV9F7r0YuXwkyfVat9hIY+1qclzWjVNK8ZKHEOLhmS4KraatWpwwDmLinDWW
IW7dvqfAMdSD2J9bC25Mf3O5TAp6R7RWiWD9+ASnGeyxG8vBtcoWENw4wIyDVzrF
vgwi/hBzfwcwQZ8SpT0ma9VTr7AyGkXUEmKsbrGmn+/ls1Iky7eHD1XLPy/J73M2
5QIDAQAB
-----END PUBLIC KEY-----
"""
const LEGACY_PUBLIC_KEY_PEM: String = """-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAtsnfBbI9jk4iFgqr9azj
KWAx+EAnYZdDQyEamrY9RCRtcp4l5joAvjEZB7znw/00GmBoWJ+1MsukHZBsjViC
XrH0WwSJMglcrFdisXMnAoBiIB0AHG2JHe8U19r+1UP9uFYV+e8EaDuWMIStnGOK
etydrMORw6ESj0swA+zfVLMRITqMEwY7g5CNBG0WG+oHefdz+TMDX6LALOzh/bLP
mk4yqoiAD8YTQ3Nr8B+BKxWQ82M3rqihq5XoHRCM/B5mQRIvygpPcViTs5s/wEY6
sWk5Ce/D7jRKwodQBqzbEQfT8Dq9+0hSXKnQfXjmDD4tI2giZWYKTwWw1mJCEsgp
DQIDAQAB
-----END PUBLIC KEY-----
"""
const WATERMARK: String = "Blockstory3D Tool"

const RULES: Dictionary = {
	"free": {"label": "BẢN FREE", "max_landscape_s": 299.0, "max_short_s": 30.0, "landscape_per_day": 2, "short_per_day": 3,
		"qualities": ["fast"], "watermark": true, "capcut": false, "voice_api": false, "text_templates": false, "custom_cast": false, "batch": false},
	"pro": {"label": "BẢN PRO", "max_landscape_s": -1.0, "max_short_s": 180.0, "landscape_per_day": -1, "short_per_day": -1,
		"qualities": ["fast", "cinematic", "ultra"], "watermark": false, "capcut": true, "voice_api": true, "text_templates": true, "custom_cast": true, "batch": true},
}


static func machine_code() -> String:
	var raw: String = OS.get_unique_id()
	if raw.is_empty():
		raw = OS.get_name() + "|" + OS.get_processor_name() + "|" + str(OS.get_processor_count())
	var h: String = ("BS3D|" + raw).sha256_text().to_upper()
	return "%s-%s-%s-%s" % [h.substr(0, 4), h.substr(4, 4), h.substr(8, 4), h.substr(12, 4)]


static func _b64u_dec(s: String) -> PackedByteArray:
	var t: String = s.replace("-", "+").replace("_", "/")
	while t.length() % 4 != 0:
		t += "="
	return Marshalls.base64_to_raw(t)


## -> {"ok": bool, "edition": "free"|"pro", "name": str, "error": str}
static func verify_key(key: String, mid: String = "") -> Dictionary:
	var k: String = key.strip_edges().replace(" ", "").replace("\n", "").replace("\r", "")
	if mid.is_empty():
		mid = machine_code()
	if not k.begins_with("BS3D-") or not k.contains("."):
		return {"ok": false, "edition": "free", "error": "Key không đúng định dạng (phải bắt đầu bằng BS3D-)."}
	var parts: PackedStringArray = k.trim_prefix("BS3D-").split(".")
	if parts.size() != 2:
		return {"ok": false, "edition": "free", "error": "Key không đúng định dạng."}
	var payload: PackedByteArray = _b64u_dec(parts[0])
	var sig: PackedByteArray = _b64u_dec(parts[1])
	if payload.is_empty() or sig.is_empty():
		return {"ok": false, "edition": "free", "error": "Key không đúng định dạng."}
	var hc: HashingContext = HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(payload)
	var digest: PackedByteArray = hc.finish()
	var crypto: Crypto = Crypto.new()
	var loaded_any: bool = false
	var sig_ok: bool = false
	for pem: String in [PUBLIC_KEY_PEM, LEGACY_PUBLIC_KEY_PEM]:
		var pk: CryptoKey = CryptoKey.new()
		if pk.load_from_string(pem, true) != OK:
			continue
		loaded_any = true
		if crypto.verify(HashingContext.HASH_SHA256, digest, sig, pk):
			sig_ok = true
			break
	if not loaded_any:
		return {"ok": false, "edition": "free", "error": "Lỗi khóa công khai trong tool."}
	if not sig_ok:
		return {"ok": false, "edition": "free", "error": "Key không hợp lệ (sai chữ ký)."}
	var data: Variant = JSON.parse_string(payload.get_string_from_utf8())
	if not data is Dictionary:
		return {"ok": false, "edition": "free", "error": "Key hỏng."}
	if str(data.get("mid", "")) != mid:
		return {"ok": false, "edition": "free", "error": "Key này dành cho máy khác (mã máy %s)." % str(data.get("mid", ""))}
	var exp: String = str(data.get("exp", ""))
	if exp != "" and Time.get_date_string_from_system() > exp:
		return {"ok": false, "edition": "free", "error": "Key đã hết hạn ngày " + exp + "."}
	var ed: String = str(data.get("ed", "pro"))
	if not RULES.has(ed):
		ed = "free"
	return {"ok": true, "edition": ed, "name": str(data.get("name", "")), "exp": exp, "error": ""}


static func license_path(root: String) -> String:
	return (root.path_join("config") if root != "" else OS.get_user_data_dir()).path_join("license.key")


## Current edition from the saved key (Free when there is none or it is invalid).
static func current(root: String) -> Dictionary:
	var p: String = license_path(root)
	if not FileAccess.file_exists(p):
		return {"ok": false, "edition": "free", "error": ""}
	return verify_key(FileAccess.get_file_as_string(p))


static func save_key(root: String, key: String) -> Dictionary:
	var v: Dictionary = verify_key(key)
	if not bool(v["ok"]):
		return v
	DirAccess.make_dir_recursive_absolute(license_path(root).get_base_dir())
	var f: FileAccess = FileAccess.open(license_path(root), FileAccess.WRITE)
	if f == null:
		return {"ok": false, "edition": "free", "error": "Không ghi được file key (kiểm tra quyền ghi)."}
	f.store_string(key.strip_edges())
	f.close()
	return v


static func rules(edition: String) -> Dictionary:
	return RULES.get(edition, RULES["free"])


# ---------------------------------------------------------------- daily quota (Free)
static func usage_path(root: String) -> String:
	return (root.path_join("config") if root != "" else OS.get_user_data_dir()).path_join("usage.json")


static func usage_today(root: String) -> Dictionary:
	var today: String = Time.get_date_string_from_system()
	var d: Dictionary = {}
	if FileAccess.file_exists(usage_path(root)):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(usage_path(root)))
		if v is Dictionary:
			d = v
	if str(d.get("date", "")) != today:
		d = {"date": today, "landscape": 0, "short": 0}
	return d


static func count_render(root: String, vertical: bool) -> void:
	var d: Dictionary = usage_today(root)
	var k: String = "short" if vertical else "landscape"
	d[k] = int(d.get(k, 0)) + 1
	DirAccess.make_dir_recursive_absolute(usage_path(root).get_base_dir())
	var f: FileAccess = FileAccess.open(usage_path(root), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))
		f.close()


## Can this film be rendered now? -> {"ok": bool, "reason": str}
static func can_render(root: String, edition: String, vertical: bool, duration_s: float, quality: String) -> Dictionary:
	var r: Dictionary = rules(edition)
	if not (r["qualities"] as Array).has(quality):
		return {"ok": false, "reason": "%s chỉ xuất được 720p 30 FPS. 1080p 60 FPS là tính năng Pro." % r["label"]}
	var lim: float = float(r["max_short_s"] if vertical else r["max_landscape_s"])
	if lim > 0.0 and duration_s > lim + 0.05:
		return {"ok": false, "reason": "%s: video %s tối đa %s, phim này dài %s. Rút ngắn kịch bản hoặc nâng cấp Pro." % [r["label"], "dọc (Short)" if vertical else "ngang", _fmt(lim), _fmt(duration_s)]}
	var per: int = int(r["short_per_day"] if vertical else r["landscape_per_day"])
	if per >= 0:
		var u: Dictionary = usage_today(root)
		var used: int = int(u.get("short" if vertical else "landscape", 0))
		if used >= per:
			return {"ok": false, "reason": "%s: hôm nay đã xuất %d/%d video %s. Quay lại ngày mai hoặc nâng cấp Pro." % [r["label"], used, per, "dọc" if vertical else "ngang"]}
	return {"ok": true, "reason": ""}


static func _fmt(s: float) -> String:
	return "%d:%02d" % [int(s) / 60, int(s) % 60]
