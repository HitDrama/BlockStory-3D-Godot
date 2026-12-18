extends Node
## Bake mat 2D thanh ImageTexture qua SubViewport (mot lan cho moi to hop), cache theo khoa.
## Che do headless (khong ve duoc): tra ve texture trong suot 1x1 va danh dau headless.

const FacePainter: GDScript = preload("res://scripts/engines/face_painter.gd")
const SIZE: int = 256

var cache: Dictionary = {}
var headless: bool = false
# QA005: offline render explicitly awaits the final face for each captured frame.
var manual_render: bool = false
var rendered_bakes: int = 0
var bake_wait_ms: int = 0
var _vp: SubViewport
var _painter: Node2D
var _busy: bool = false
var _placeholder: ImageTexture


func _ready() -> void:
	headless = DisplayServer.get_name() == "headless"
	var img: Image = Image.create(1, 1, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_placeholder = ImageTexture.create_from_image(img)
	_vp = SubViewport.new()
	_vp.size = Vector2i(SIZE, SIZE)
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.disable_3d = true
	add_child(_vp)
	_painter = FacePainter.new()
	_vp.add_child(_painter)


static func key_of(p: Dictionary) -> String:
	return JSON.stringify(p, "", true)


func has_texture(p: Dictionary) -> bool:
	return cache.has(key_of(p))


func get_cached(p: Dictionary) -> Texture2D:
	return cache.get(key_of(p), _placeholder)


## Bake (tuan tu). Tra ve texture.
func bake(p: Dictionary) -> Texture2D:
	var key: String = key_of(p)
	if cache.has(key):
		return cache[key]
	if headless:
		cache[key] = _placeholder
		return _placeholder
	while _busy:
		await get_tree().process_frame
	if cache.has(key):
		return cache[key]
	_busy = true
	var bake_started: int = Time.get_ticks_msec()
	_painter.set("params", p)
	_painter.queue_redraw()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var img: Image = _vp.get_texture().get_image()
	img.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	cache[key] = tex
	rendered_bakes += 1
	bake_wait_ms += Time.get_ticks_msec() - bake_started
	_busy = false
	return tex
