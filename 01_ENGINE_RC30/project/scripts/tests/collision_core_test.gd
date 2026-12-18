extends SceneTree
## Standalone RC17C runtime gate, run with --headless --script.
const Core: GDScript = preload("res://scripts/engines/collision_core.gd")
const SetBuilder: GDScript = preload("res://scripts/set/set_builder.gd")
var failures: int = 0
var checks: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("COLLISION_TEST ", "PASS " if ok else "FAIL ", label)

func _run() -> void:
	var lo: Vector2 = Vector2(-0.05, -1.0)
	var hi: Vector2 = Vector2(0.05, 1.0)
	_check("short crossing thin wall", Core.segment_hits_rect(Vector2(-0.1, 0), Vector2(0.1, 0), lo, hi))
	_check("blocked endpoint", Core.segment_hits_rect(Vector2(-2, 0), Vector2(0, 0), lo, hi))
	_check("zero length within wall", Core.segment_hits_rect(Vector2.ZERO, Vector2.ZERO, lo, hi))
	_check("clear parallel segment", not Core.segment_hits_rect(Vector2(-2, 1.2), Vector2(2, 1.2), lo, hi))
	_check("clear segment outside wall", not Core.segment_hits_rect(Vector2(-2, 0), Vector2(-1, 0), lo, hi))
	var adult: float = Core.body_radius(1.9, "standard")
	var strong: float = Core.body_radius(2.09, "muscular")
	var child: float = Core.body_radius(1.14, "child")
	_check("radius order muscular adult child", strong > adult and adult > child)
	var sb: RefCounted = SetBuilder.new()
	sb.bounds_min = Vector3(-4, 0, -4)
	sb.bounds_max = Vector3(4, 3, 4)
	sb.obstacles = [{"id":"wall", "center":[0, 1, 0], "size":[0.1, 2, 8]}]
	var a: Vector3 = Vector3(-2, 0, 0)
	var b: Vector3 = Vector3(2, 0, 0)
	_check("direct wall crossing rejected", not sb._clear_line(a, b, adult))
	_check("no route through sealed wall", sb.find_path(a, b, adult, true).is_empty())
	_check("authored route with blocked segment rejected", not Core.route_clear([a, Vector3.ZERO, b], sb, adult))
	_check("inside start rejected", sb.find_path(Vector3.ZERO, b, adult, true).is_empty())
	sb.obstacles = [{"id":"table", "center":[0, 0.5, 0], "size":[1, 1, 1]}]
	var detour: Array = sb.find_path(a, b, adult, true)
	_check("detour exists and every segment clear", detour.size() >= 3 and Core.route_clear(detour, sb, adult))
	# Opening width 1.0 m: small actor fits, standard actor cannot cross.
	sb.obstacles = [{"id":"north", "center":[0, 1, -2.25], "size":[0.1, 2, 3.5]}, {"id":"south", "center":[0, 1, 2.25], "size":[0.1, 2, 3.5]}]
	_check("child can pass narrow opening", sb._clear_line(a, b, child))
	_check("muscular actor cannot pass same opening", not sb._clear_line(a, b, strong))
	var axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	var box_a: Dictionary = {"center": Vector3.ZERO, "axes": axes, "half": Vector3(0.5, 0.5, 0.5)}
	var box_b: Dictionary = {"center": Vector3(0.3, 0, 0), "axes": axes, "half": Vector3(0.5, 0.5, 0.5)}
	_check("OBB overlap detected", Core.overlap(box_a, box_b) > 0.6)
	box_b["center"] = Vector3(1.0, 0, 0)
	_check("contact without penetration allowed", Core.overlap(box_a, box_b) == 0.0)
	box_b["center"] = Vector3(1.2, 0, 0)
	_check("separated OBBs", Core.overlap(box_a, box_b) == 0.0)
	var r: Basis = Basis(Vector3.UP, PI / 4.0)
	box_b["axes"] = [r.x, r.y, r.z]
	box_b["center"] = Vector3(0.3, 0, 0)
	_check("rotated OBB overlap", Core.overlap(box_a, box_b) > 0.0)
	print("COLLISION_CORE_RESULT ", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
