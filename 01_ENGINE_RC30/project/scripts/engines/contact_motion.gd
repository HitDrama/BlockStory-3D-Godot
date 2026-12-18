extends RefCounted
## RC17: deterministic use gesture with a real rig mouth anchor.
static func supports(asset_id: String, kind: String) -> bool:
	return (asset_id == "prp_cup_01" and kind == "drink") or (asset_id == "prp_banana_01" and kind == "eat")

static func smooth(u: float) -> float:
	var x: float = clampf(u, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

static func weight(age: float, duration: float) -> float:
	if age < 0.0 or age >= duration:
		return 0.0
	var u: float = age / maxf(duration, 0.001)
	return smooth(u / 0.30) if u < 0.30 else (1.0 if u <= 0.67 else smooth((1.0 - u) / 0.33))

static func pitch(kind: String, w: float) -> float:
	return 0.65 * w if kind == "drink" else 0.0

static func contact_local(kind: String) -> Vector3:
	return Vector3(0, 0.11, 0.043) if kind == "drink" else Vector3(0, 0.04, 0.075)

static func grip_target(mouth: Vector3, b: Basis, grip: Vector3, contact: Vector3) -> Vector3:
	return mouth - b * (contact - grip)

## RC18B: small controlled variation during the hold, zero at both boundaries.
static func use_pitch(kind: String, w: float, age: float, duration: float) -> float:
	if kind != "drink":
		return 0.0
	var u: float = clampf(age/maxf(duration,0.001),0.0,1.0)
	var hold: float = smooth((u-0.30)/0.10)*smooth((0.67-u)/0.10)
	return pitch(kind,w)+0.09*hold*sin(TAU*(u-0.30)/0.37)
