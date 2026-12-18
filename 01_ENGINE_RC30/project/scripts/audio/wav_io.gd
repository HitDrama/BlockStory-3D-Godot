extends RefCounted
## V0.9: doc file giong (WAV PCM 8/16/24/32-bit, float32, mono/stereo; MP3 chi do do dai) KHONG can FFmpeg.
## load_audio(path) -> {ok, error, stream, duration, env (PackedFloat32Array 0..1), env_fps, trimmed_s, format}
## WAV: gop ve mono, cat im lang dau/cuoi (nguong -45 dBFS, giu dem 30 ms) -> do dai sau khi cat la thoi luong cau.

const ENV_FPS: float = 60.0


static func load_audio(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "Không có file: " + path}
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if bytes.size() < 16:
		return {"ok": false, "error": "File rỗng hoặc hỏng: " + path}
	if bytes.slice(0, 4).get_string_from_ascii() == "RIFF" and bytes.slice(8, 12).get_string_from_ascii() == "WAVE":
		var d: Dictionary = decode_wav(bytes)
		if not bool(d.get("ok", false)):
			return d
		var rate: int = int(d["rate"])
		var full: PackedFloat32Array = d["samples"]
		var cut: PackedFloat32Array = trim_silence(full, rate, -45.0, 0.03)
		if cut.size() < rate / 50:
			return {"ok": false, "error": "File chỉ có im lặng: " + path}
		return {"ok": true, "format": "wav", "stream": to_stream(cut, rate), "duration": float(cut.size()) / float(rate),
			"env": envelope(cut, rate), "env_fps": ENV_FPS, "trimmed_s": float(full.size() - cut.size()) / float(rate), "rate": rate, "samples": cut}
	var is_mp3: bool = bytes.slice(0, 3).get_string_from_ascii() == "ID3" or (bytes[0] == 0xFF and (bytes[1] & 0xE0) == 0xE0)
	if is_mp3:
		# V1.0: giai ma MP3 -> PCM qua FFmpeg (de tron vao MP4 + khau hinh theo do lon); khong co FFmpeg -> chi phat xem truoc
		var wav: String = mp3_to_wav(path, bytes)
		if wav != "":
			var r: Dictionary = load_audio(wav)
			if bool(r.get("ok", false)):
				r["format"] = "mp3"
				r["decoded_wav"] = wav
				return r
		var mp3: AudioStreamMP3 = AudioStreamMP3.new()
		mp3.data = bytes
		var len_s: float = mp3.get_length()
		if len_s <= 0.05:
			return {"ok": false, "error": "MP3 không đọc được: " + path}
		return {"ok": true, "format": "mp3", "stream": mp3, "duration": len_s, "env": PackedFloat32Array(), "env_fps": ENV_FPS, "trimmed_s": 0.0}
	return {"ok": false, "error": "Không phải WAV/MP3: " + path}


## MP3 -> WAV mono 48 kHz trong cache (khoa = md5 noi dung). "" neu khong co FFmpeg / loi.
static func mp3_to_wav(path: String, bytes: PackedByteArray) -> String:
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(bytes)
	var key: String = ctx.finish().hex_encode()
	var dir: String = OS.get_user_data_dir().path_join("mp3_cache")
	DirAccess.make_dir_recursive_absolute(dir)
	var out: String = dir.path_join(key + ".wav")
	if FileAccess.file_exists(out) and FileAccess.get_file_as_bytes(out).size() > 44:
		return out
	var ff: String = load("res://scripts/render/render_job.gd").find_ffmpeg("")
	if ff == "":
		return ""
	var o: Array = []
	var code: int = OS.execute(ff, ["-hide_banner", "-loglevel", "error", "-y", "-i", ProjectSettings.globalize_path(path), "-ac", "1", "-ar", "48000", "-c:a", "pcm_s16le", out], o, true)
	return out if code == 0 and FileAccess.file_exists(out) else ""


static func decode_wav(b: PackedByteArray) -> Dictionary:
	var pos: int = 12
	var fmt_tag: int = 0
	var ch: int = 0
	var rate: int = 0
	var bits: int = 0
	var data_off: int = -1
	var data_len: int = 0
	while pos + 8 <= b.size():
		var id: String = b.slice(pos, pos + 4).get_string_from_ascii()
		var sz: int = b.decode_u32(pos + 4)
		if id == "fmt ":
			fmt_tag = b.decode_u16(pos + 8)
			ch = b.decode_u16(pos + 10)
			rate = b.decode_u32(pos + 12)
			bits = b.decode_u16(pos + 22)
			if fmt_tag == 0xFFFE and sz >= 26:
				fmt_tag = b.decode_u16(pos + 32)   # WAVE_FORMAT_EXTENSIBLE: lay kieu that trong SubFormat
		elif id == "data":
			data_off = pos + 8
			data_len = mini(sz, b.size() - data_off)
			break
		pos += 8 + sz + (sz & 1)
	if data_off < 0 or ch < 1 or rate < 8000:
		return {"ok": false, "error": "WAV thiếu fmt/data"}
	if not ((fmt_tag == 1 and bits in [8, 16, 24, 32]) or (fmt_tag == 3 and bits == 32)):
		return {"ok": false, "error": "WAV kiểu %d/%d bit chưa hỗ trợ" % [fmt_tag, bits]}
	var bps: int = bits / 8
	var frames: int = data_len / (bps * ch)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(frames)
	for i: int in range(frames):
		var acc: float = 0.0
		for c: int in range(ch):
			var o: int = data_off + (i * ch + c) * bps
			var v: float
			if fmt_tag == 3:
				v = b.decode_float(o)
			elif bits == 16:
				v = float(b.decode_s16(o)) / 32768.0
			elif bits == 24:
				var x: int = b[o] | (b[o + 1] << 8) | (b[o + 2] << 16)
				if x & 0x800000:
					x -= 0x1000000
				v = float(x) / 8388608.0
			elif bits == 32:
				v = float(b.decode_s32(o)) / 2147483648.0
			else:
				v = (float(b[o]) - 128.0) / 128.0
			acc += v
		out[i] = acc / float(ch)
	return {"ok": true, "rate": rate, "samples": out}


static func trim_silence(s: PackedFloat32Array, rate: int, db: float, pad_s: float) -> PackedFloat32Array:
	var thr: float = pow(10.0, db / 20.0)
	var win: int = maxi(1, rate / 100)   # 10 ms
	var first: int = -1
	var last: int = -1
	var i: int = 0
	while i < s.size():
		var pk: float = 0.0
		for k: int in range(i, mini(i + win, s.size())):
			pk = maxf(pk, absf(s[k]))
		if pk >= thr:
			if first < 0:
				first = i
			last = mini(i + win, s.size())
		i += win
	if first < 0:
		return PackedFloat32Array()
	var pad: int = int(pad_s * rate)
	return s.slice(maxi(0, first - pad), mini(s.size(), last + pad))


static func to_stream(s: PackedFloat32Array, rate: int) -> AudioStreamWAV:
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(s.size() * 2)
	for i: int in range(s.size()):
		pcm.encode_s16(i * 2, clampi(int(round(s[i] * 32767.0)), -32768, 32767))
	var st: AudioStreamWAV = AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = rate
	st.stereo = false
	st.data = pcm
	return st


## Do lon theo khung (RMS, 60 khung/giay), chuan hoa 0..1 theo dinh cua cau.
static func envelope(s: PackedFloat32Array, rate: int) -> PackedFloat32Array:
	var hop: int = maxi(1, int(float(rate) / ENV_FPS))
	var n: int = int(ceil(float(s.size()) / float(hop)))
	var env: PackedFloat32Array = PackedFloat32Array()
	env.resize(n)
	var peak: float = 0.0001
	for f: int in range(n):
		var acc: float = 0.0
		var cnt: int = 0
		for k: int in range(f * hop, mini((f + 1) * hop, s.size())):
			acc += s[k] * s[k]
			cnt += 1
		env[f] = sqrt(acc / maxf(1.0, float(cnt)))
		peak = maxf(peak, env[f])
	for f2: int in range(n):
		env[f2] = clampf(env[f2] / peak, 0.0, 1.0)
	return env


## Ghi WAV 16-bit mono (dung cho kiem thu va xuat).
static func write_wav16(path: String, s: PackedFloat32Array, rate: int) -> bool:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	var n: int = s.size()
	f.store_buffer("RIFF".to_ascii_buffer())
	f.store_32(36 + n * 2)
	f.store_buffer("WAVEfmt ".to_ascii_buffer())
	f.store_32(16)
	f.store_16(1)
	f.store_16(1)
	f.store_32(rate)
	f.store_32(rate * 2)
	f.store_16(2)
	f.store_16(16)
	f.store_buffer("data".to_ascii_buffer())
	f.store_32(n * 2)
	for i: int in range(n):
		var v: int = clampi(int(round(s[i] * 32767.0)), -32768, 32767)
		f.store_16(v & 0xFFFF)
	f.close()
	return true
