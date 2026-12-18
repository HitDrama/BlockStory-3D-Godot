extends RefCounted
## RC04: local data-only ZIP. Reject traversal, duplicate names, unsupported files,
## ZIP64, oversized declared expansion. No execution of files in the archive.
const AP: GDScript = preload("res://scripts/assets/asset_pack.gd")
const MAX_FILE: int = 64 * 1024 * 1024
const MAX_TOTAL: int = 256 * 1024 * 1024
const MAX_ARCHIVE: int = 128 * 1024 * 1024
const MAX_ENTRIES: int = 1000


static func _fail(message: String) -> Dictionary:
	return {"ok": false, "error": message}


static func _safe_name(name: String) -> bool:
	if name.is_empty() or name.length() > 220 or name.begins_with("/") or name.contains("\\"):
		return false
	var reserved: RegEx = RegEx.create_from_string("^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(?:[.]|$)")
	var pattern: RegEx = RegEx.create_from_string("^[a-zA-Z0-9_. -]+$")
	for piece: String in name.trim_suffix("/").split("/", true):
		if piece == "" or piece == "." or piece == ".." or piece.ends_with(".") or piece.ends_with(" ") or pattern.search(piece) == null or reserved.search(piece.to_upper()) != null:
			return false
	return true


## Read central directory first to bound extraction; regular single-disk ZIP only.
static func _metadata(path: String) -> Dictionary:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null: return _fail("Không đọc được ZIP.")
	var length: int = f.get_length()
	if length < 22 or length > MAX_ARCHIVE: return _fail("ZIP phải nhỏ hơn 128 MiB.")
	var tail_start: int = maxi(0, length - 65557)
	f.seek(tail_start)
	var tail: PackedByteArray = f.get_buffer(length - tail_start)
	var e: int = -1
	for i: int in range(tail.size() - 22, -1, -1):
		if tail.decode_u32(i) == 0x06054b50 and i + 22 + tail.decode_u16(i + 20) == tail.size():
			e = i
			break
	if e < 0: return _fail("ZIP thiếu bảng dữ liệu cuối.")
	var count: int = tail.decode_u16(e + 10)
	var size: int = tail.decode_u32(e + 12)
	var offset: int = tail.decode_u32(e + 16)
	if tail.decode_u16(e + 4) != 0 or tail.decode_u16(e + 6) != 0 or tail.decode_u16(e + 8) != count or count <= 0 or count > MAX_ENTRIES or size > 4 * 1024 * 1024 or offset + size != tail_start + e:
		return _fail("ZIP chia nhiều phần, ZIP64 hoặc bảng dữ liệu không hỗ trợ.")
	f.seek(offset)
	var cd: PackedByteArray = f.get_buffer(size)
	f.close()
	var pos: int = 0
	var total: int = 0
	var entries: Dictionary = {}
	var seen: Dictionary = {}
	for n: int in range(count):
		if pos + 46 > cd.size() or cd.decode_u32(pos) != 0x02014b50:
			return _fail("Bảng dữ liệu ZIP hỏng.")
		var flags: int = cd.decode_u16(pos + 8)
		var method: int = cd.decode_u16(pos + 10)
		var compressed: int = cd.decode_u32(pos + 20)
		var uncompressed: int = cd.decode_u32(pos + 24)
		var nl: int = cd.decode_u16(pos + 28)
		var xl: int = cd.decode_u16(pos + 30)
		var cl: int = cd.decode_u16(pos + 32)
		var next: int = pos + 46 + nl + xl + cl
		if nl <= 0 or next > cd.size() or (flags & 1) != 0 or not (method in [0, 8]) or compressed > MAX_ARCHIVE or uncompressed > MAX_FILE:
			return _fail("ZIP mã hóa, file quá lớn hoặc định dạng nén không hỗ trợ.")
		var name: String = cd.slice(pos + 46, pos + 46 + nl).get_string_from_utf8()
		var unix_kind: int = (cd.decode_u32(pos + 38) >> 16) & 0xf000
		if not _safe_name(name) or seen.has(name.trim_suffix("/").to_lower()) or unix_kind == 0xa000:
			return _fail("Tên file không an toàn, link hoặc tên trùng: " + name)
		seen[name.trim_suffix("/").to_lower()] = true
		if not name.ends_with("/"):
			if not AP.ALLOWED_EXT.has(name.get_extension().to_lower()): return _fail("File không được phép: " + name)
			entries[name] = uncompressed
		total += uncompressed
		if total > MAX_TOTAL: return _fail("Tổng dung lượng giải nén vượt 256 MiB.")
		pos = next
	if pos != cd.size(): return _fail("Bảng ZIP không khớp.")
	return {"ok": true, "entries": entries}


static func extract(path: String, target: String) -> Dictionary:
	var meta: Dictionary = _metadata(path)
	if not bool(meta.get("ok", false)): return meta
	var entries: Dictionary = meta["entries"]
	var manifests: Array[String] = []
	for name: String in entries:
		if name.get_file() == "asset_pack.json": manifests.append(name)
	if manifests.size() != 1: return _fail("ZIP phải có đúng một asset_pack.json.")
	var prefix: String = manifests[0].get_base_dir()
	if prefix != "":
		prefix += "/"
		for name: String in entries:
			if not name.begins_with(prefix): return _fail("File nằm ngoài thư mục gói.")
	var z: ZIPReader = ZIPReader.new()
	if z.open(path) != OK: return _fail("Không mở được ZIP.")
	var names: PackedStringArray = z.get_files()
	for name: String in entries:
		if not names.has(name):
			z.close()
			return _fail("Tên file ZIP không khớp bảng kiểm tra.")
	if DirAccess.make_dir_recursive_absolute(target) != OK:
		z.close()
		return _fail("Không tạo được thư mục kiểm tra.")
	for name: String in entries:
		var data: PackedByteArray = z.read_file(name, true)
		if data.size() != int(entries[name]):
			z.close()
			return _fail("Giải nén không khớp kích thước: " + name)
		var dst: String = target.path_join(name.substr(prefix.length()))
		if DirAccess.make_dir_recursive_absolute(dst.get_base_dir()) != OK:
			z.close()
			return _fail("Không tạo được thư mục con.")
		var f: FileAccess = FileAccess.open(dst, FileAccess.WRITE)
		if f == null:
			z.close()
			return _fail("Không ghi được: " + name)
		f.store_buffer(data)
		f.close()
	z.close()
	return {"ok": true, "dir": target}


## Validate local unpacked directory before calling recursive legacy installer.
static func check_folder(path: String) -> Dictionary:
	var counters: Dictionary = {"files": 0, "bytes": 0, "dirs": 0}
	if not FileAccess.file_exists(path.path_join("asset_pack.json")):
		return _fail("Thiếu asset_pack.json trong thư mục gói.")
	return _check_dir(path, counters, 0)


static func _check_dir(path: String, counters: Dictionary, depth: int) -> Dictionary:
	if depth > 12: return _fail("Thư mục gói quá sâu.")
	var d: DirAccess = DirAccess.open(path)
	if d == null: return _fail("Không đọc được thư mục gói.")
	counters["dirs"] += 1
	if int(counters["dirs"]) > MAX_ENTRIES: return _fail("Quá nhiều thư mục.")
	for name: String in d.get_files():
		if d.is_link(name) or not _safe_name(name) or not AP.ALLOWED_EXT.has(name.get_extension().to_lower()):
			return _fail("File không được phép: " + name)
		var f: FileAccess = FileAccess.open(path.path_join(name), FileAccess.READ)
		if f == null: return _fail("Không đọc được " + name)
		var size: int = f.get_length()
		f.close()
		counters["files"] += 1
		counters["bytes"] += size
		if size > MAX_FILE or int(counters["files"]) > MAX_ENTRIES or int(counters["bytes"]) > MAX_TOTAL:
			return _fail("Gói vượt giới hạn số file hoặc dung lượng.")
	for name: String in d.get_directories():
		if d.is_link(name) or not _safe_name(name): return _fail("Thư mục không được phép: " + name)
		var result: Dictionary = _check_dir(path.path_join(name), counters, depth + 1)
		if not bool(result.get("ok", false)): return result
	return {"ok": true}
