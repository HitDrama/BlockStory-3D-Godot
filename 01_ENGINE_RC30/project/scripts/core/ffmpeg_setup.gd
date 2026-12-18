extends Node
## RC27: one-click FFmpeg for the customer build. FFmpeg is not shipped inside the product; on the customer's request
## the official BtbN Windows build is downloaded from GitHub and ffmpeg.exe + ffprobe.exe are extracted to
## <root>/runtime/ffmpeg/bin (the place RenderJob.find_ffmpeg looks first). Signals progress and the result.

signal progress(done_bytes: int, total_bytes: int, msg: String)
signal finished(ok: bool, msg: String)

const URL_WIN: String = "https://github.com/BtbN/FFmpeg-Builds/releases/download/latest/ffmpeg-master-latest-win64-gpl.zip"
var http: HTTPRequest
var zip_path: String = ""
var bin_dir: String = ""
var busy: bool = false


static func target_dir(root: String) -> String:
	return (root if root != "" else OS.get_user_data_dir()).path_join("runtime").path_join("ffmpeg").path_join("bin")


func start(root: String, url: String = URL_WIN) -> void:
	if busy:
		return
	if not is_inside_tree():
		await ready
	busy = true
	bin_dir = target_dir(root)
	DirAccess.make_dir_recursive_absolute(bin_dir)
	zip_path = bin_dir.get_base_dir().path_join("ffmpeg_download.zip")
	http = HTTPRequest.new()
	http.download_file = zip_path
	http.use_threads = true
	http.max_redirects = 10
	http.timeout = 0
	add_child(http)
	http.request_completed.connect(_on_done)
	var err: Error = http.request(url)
	if err != OK:
		_finish(false, "Không bắt đầu tải được (mã %d)." % err)


func _process(_delta: float) -> void:
	if busy and is_instance_valid(http) and http.get_http_client_status() == HTTPClient.STATUS_BODY:
		progress.emit(http.get_downloaded_bytes(), http.get_body_size(), "Đang tải FFmpeg")


func _on_done(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_finish(false, "Tải FFmpeg thất bại (kết quả %d, HTTP %d). Kiểm tra mạng rồi thử lại." % [result, code])
		return
	progress.emit(1, 1, "Đang giải nén FFmpeg")
	_finish_extract.call_deferred()


func _finish_extract() -> void:
	var r: String = extract(zip_path, bin_dir)
	DirAccess.remove_absolute(zip_path)
	_finish(r == "", "✔ Đã cài FFmpeg vào " + bin_dir if r == "" else r)


## Extracts bin/ffmpeg(.exe) and bin/ffprobe(.exe) from a release zip. -> "" or error text
static func extract(zip_file: String, out_dir: String) -> String:
	var z: ZIPReader = ZIPReader.new()
	if z.open(zip_file) != OK:
		return "File tải về không phải ZIP hợp lệ."
	var got: int = 0
	for f: String in z.get_files():
		var nm: String = f.get_file()
		if f.get_base_dir().get_file() == "bin" and nm in ["ffmpeg.exe", "ffprobe.exe", "ffmpeg", "ffprobe"]:
			var data: PackedByteArray = z.read_file(f)
			var w: FileAccess = FileAccess.open(out_dir.path_join(nm), FileAccess.WRITE)
			if w == null:
				z.close()
				return "Không ghi được " + out_dir.path_join(nm)
			w.store_buffer(data)
			w.close()
			got += 1
	z.close()
	return "" if got >= 2 else "Trong ZIP không có ffmpeg/ffprobe."


func _finish(ok: bool, msg: String) -> void:
	busy = false
	if is_instance_valid(http):
		http.queue_free()
	finished.emit(ok, msg)
