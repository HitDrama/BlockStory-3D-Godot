extends RefCounted
## RC18X MotionBake: deterministic whole-shot arm solve (replaces the forward-only RC18C rate guard).
## 1) raw stateless pose per frame (authored pose + contact IK + RC17C guard),
## 2) collision-aware optimisation of each penetrating frame (shoulder 3 DOF + elbow, grip goal weighted by contact),
## 3) re-timing of discontinuities with min-jerk slerp windows (zero-phase, no lag, contacts pinned),
## 4) re-check after re-timing; remaining penetration is REPORTED (never filtered).
## Preview seek and sequential render read the same baked track -> identical poses.
const Core: GDScript = preload("res://scripts/engines/collision_core.gd")
const FPS: int = 60
const JOINTS: Array[String] = ["UpperArmL", "ForearmL", "UpperArmR", "ForearmR"]
const VMAX_DEG: float = 480.0          # arm joint speed target (natural gesture range)
const MAX_WINDOW_S: float = 0.9
const PIN_W: float = 0.5               # contact weight above which a frame is pinned


## Penetration of one arm (upper arm trimmed at the shoulder joint, forearm, palm, 2 fingers) against obstacles.
static func arm_pen(rig: Dictionary, side: String, obstacles: Array) -> float:
	return Core.arm_score(rig, side, obstacles)


## Coordinate-descent optimiser. Cost = penetration (dominant) + contact error (weighted) + deviation from reference.
## Deterministic: fixed step schedule and parameter order.
static func solve_arm(rig: Dictionary, side: String, obstacles: Array, goal: Vector3, contact_w: float, prev: Array = []) -> Dictionary:
	var u: Node3D = rig["UpperArm" + side]
	var f: Node3D = rig["Forearm" + side]
	var grip: Node3D = rig["Grip" + side]
	var u0: Vector3 = u.rotation
	var f0: float = f.rotation.x
	var sign_out: float = -1.0 if side == "L" else 1.0
	var p: Array[float] = [u0.x, u0.y, u0.z, f0]
	var cost_of: Callable = func(q: Array[float]) -> Array:
		u.rotation = Vector3(q[0], q[1], q[2])
		f.rotation = Vector3(q[3], 0.0, 0.0)
		var pen: float = arm_pen(rig, side, obstacles)
		var err: float = grip.global_position.distance_to(goal)
		var dev: float = absf(q[0] - u0.x) + absf(q[1] - u0.y) * 1.4 + absf(q[2] - u0.z) + absf(q[3] - f0) * 0.7
		# inward adduction (arm crossing the chest) is penalised more than outward abduction
		var inward: float = maxf(0.0, -(q[2] - u0.z) * sign_out)
		var coh: float = 0.0
		if prev.size() == 4:
			coh = absf(wrapf(q[0] - float(prev[0]), -PI, PI)) + absf(wrapf(q[1] - float(prev[1]), -PI, PI)) + absf(wrapf(q[2] - float(prev[2]), -PI, PI)) + absf(q[3] - float(prev[3]))
		return [pen * 60.0 + err * (4.0 + 26.0 * contact_w) + dev * 0.18 + inward * 0.25 + coh * 0.9, pen, err]
	var best: Array = cost_of.call(p)
	var start_pen: float = float(best[1])
	if start_pen <= 0.000001:
		u.rotation = u0
		f.rotation.x = f0
		return {"pen": 0.0, "err": float(best[2]), "changed": false}
	# A few deterministic seeds: current pose, elbow out (abduct), forearm across front, arm forward.
	var seeds: Array = [p.duplicate()] if prev.size() != 4 else [prev.duplicate(), p.duplicate()]
	seeds.append_array([ [u0.x, u0.y, u0.z + sign_out * 0.45, f0], [u0.x - 0.35, u0.y, u0.z + sign_out * 0.25, f0 + 0.25],
		[u0.x - 0.6, u0.y - sign_out * 0.3, u0.z + sign_out * 0.15, maxf(0.0, f0 - 0.3)]])
	var best_p: Array = p.duplicate()
	for sd: Array in seeds:
		var q: Array[float] = []
		q.assign(sd)
		q[3] = clampf(q[3], 0.0, 2.6)
		var c: Array = cost_of.call(q)
		for step: float in [0.32, 0.16, 0.08, 0.04, 0.02]:
			var improved: bool = true
			var guard_n: int = 0
			while improved and guard_n < 8:
				improved = false
				guard_n += 1
				for k: int in range(4):
					for dirn: float in [1.0, -1.0]:
						var trial: Array[float] = q.duplicate()
						trial[k] += dirn * step * (0.6 if k == 1 else 1.0)
						trial[3] = clampf(trial[3], 0.0, 2.6)
						trial[1] = clampf(trial[1], u0.y - 1.2, u0.y + 1.2)
						trial[2] = clampf(trial[2], -2.6, 2.6)
						var tc: Array = cost_of.call(trial)
						if float(tc[0]) < float(c[0]) - 0.00001:
							q = trial
							c = tc
							improved = true
		if float(c[0]) < float(best[0]):
			best = c
			best_p = q.duplicate()
		if float(best[1]) <= 0.000001 and float(best[2]) < 0.02:
			break
	u.rotation = Vector3(best_p[0], best_p[1], best_p[2])
	f.rotation = Vector3(best_p[3], 0.0, 0.0)
	return {"pen": float(best[1]), "err": float(best[2]), "changed": true, "start_pen": start_pen}


## Min-jerk (quintic) easing; peak normalised speed 1.875.
static func min_jerk(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return u * u * u * (10.0 + u * (-15.0 + 6.0 * u))


static func _frame_speed(a: Array, b: Array) -> float:
	var m: float = 0.0
	for j: int in range(a.size()):
		m = maxf(m, (a[j] as Quaternion).angle_to(b[j]))
	return rad_to_deg(m) * FPS


## Replace discontinuities by min-jerk slerp windows. Frames with pin weight >= PIN_W are kept
## unless both sides are pinned (then the shortest symmetric window is used and reported).
static func retime(track: Array, pins: PackedFloat32Array, fixed: PackedByteArray) -> Dictionary:
	var n: int = track.size()
	var windows: int = 0
	var pinned_broken: int = 0
	var max_win: int = int(MAX_WINDOW_S * FPS)
	var i: int = 1
	var guard: int = 0
	while i < n and guard < 4 * n:
		guard += 1
		if _frame_speed(track[i - 1], track[i]) <= VMAX_DEG:
			i += 1
			continue
		var a: int = i - 1
		var b: int = i
		var ok: bool = false
		while not ok:
			var ang: float = 0.0
			for j: int in range(track[a].size()):
				ang = maxf(ang, (track[a][j] as Quaternion).angle_to(track[b][j]))
			var need: int = ceili(1.875 * rad_to_deg(ang) / VMAX_DEG * FPS)
			if b - a >= need or b - a >= max_win:
				ok = true
				break
			var can_left: bool = a > 0 and pins[a - 1] < PIN_W
			var can_right: bool = b < n - 1 and pins[b + 1] < PIN_W
			if not can_left and not can_right:
				can_left = a > 0
				can_right = b < n - 1
				if not can_left and not can_right:
					ok = true
					break
				pinned_broken += 1
			# grow toward the side whose next frame is closer to the chord (keeps motion shape)
			if can_left and (not can_right or (b - i) >= (i - a)):
				a -= 1
			elif can_right:
				b += 1
		var qa: Array = track[a].duplicate()
		var qb: Array = track[b].duplicate()
		for k: int in range(a + 1, b):
			var s: float = min_jerk(float(k - a) / float(b - a))
			var row: Array = []
			for j2: int in range(qa.size()):
				var x: Quaternion = qa[j2]
				var y: Quaternion = qb[j2]
				if x.dot(y) < 0.0:
					y = -y
				row.append(x.slerp(y, s).normalized())
			track[k] = row
			fixed[k] = 1
		windows += 1
		i = b + 1
	return {"windows": windows, "pinned_windows": pinned_broken}


## Collision-aware re-timing. pen_fn(k: int, row: Array) -> float evaluates penetration of a candidate pose
## at frame k without re-running the actor. A window is accepted only when its peak speed <= VMAX and it
## adds no penetration above tol; otherwise the least-penetrating window up to MAX_WINDOW_S is used.
static func retime_safe(track: Array, pins: PackedFloat32Array, pen_fn: Callable, tol: float = 0.002) -> Dictionary:
	var n: int = track.size()
	var windows: int = 0
	var compromised: int = 0
	var max_win: int = int(MAX_WINDOW_S * FPS)
	var i: int = 1
	var guard: int = 0
	while i < n and guard < 4 * n:
		guard += 1
		if _frame_speed(track[i - 1], track[i]) <= VMAX_DEG * 1.05:
			i += 1
			continue
		var best: Array = []
		var best_pen: float = INF
		var a: int = i - 1
		var b: int = i
		var accepted: bool = false
		while true:
			var ang: float = 0.0
			for j: int in range(track[a].size()):
				ang = maxf(ang, (track[a][j] as Quaternion).angle_to(track[b][j]))
			var need: int = ceili(1.875 * rad_to_deg(ang) / VMAX_DEG * FPS)
			if b - a >= need:
				var rows: Array = []
				var worst: float = 0.0
				for k: int in range(a + 1, b):
					var s: float = min_jerk(float(k - a) / float(b - a))
					var row: Array = []
					for j2: int in range(track[a].size()):
						var x: Quaternion = track[a][j2]
						var y: Quaternion = track[b][j2]
						if x.dot(y) < 0.0:
							y = -y
						row.append(x.slerp(y, s).normalized())
					rows.append(row)
					worst = maxf(worst, float(pen_fn.call(k, row)))
					if worst > best_pen:
						break
				if worst < best_pen:
					best_pen = worst
					best = [a, b, rows]
				if worst <= tol:
					accepted = true
					break
			if b - a >= max_win:
				break
			var can_left: bool = a > 0 and (pins[a - 1] < PIN_W or b >= n - 1)
			var can_right: bool = b < n - 1
			if can_left and (not can_right or (b - i) >= (i - a)):
				a -= 1
			elif can_right:
				b += 1
			elif can_left:
				a -= 1
			else:
				break
		if best.is_empty():
			i += 1
			continue
		var rows2: Array = best[2]
		for k2: int in range(rows2.size()):
			track[int(best[0]) + 1 + k2] = rows2[k2]
		windows += 1
		if not accepted:
			compromised += 1
		i = int(best[1]) + 1
	return {"windows": windows, "compromised": compromised}


## Projected smoothing (CHOMP-like, deterministic Jacobi): pull spike neighbourhoods toward the neighbour
## average, keep a step only if it stays collision-free (project_fn may repair it). Pinned contact frames fixed.
static func smooth_projected(track: Array, pins: PackedFloat32Array, pen_fn: Callable, project_fn: Callable, iters: int = 14, tol: float = 0.002) -> Dictionary:
	var n: int = track.size()
	var moved: int = 0
	for _it: int in range(iters):
		var active: PackedByteArray = PackedByteArray()
		active.resize(n)
		var any: bool = false
		for i: int in range(1, n):
			if _frame_speed(track[i - 1], track[i]) > VMAX_DEG:
				any = true
				for k: int in range(maxi(1, i - 18), mini(n - 1, i + 18)):
					active[k] = 1
		if not any:
			break
		var nxt: Array = track.duplicate()
		for k2: int in range(1, n - 1):
			if active[k2] == 0 or pins[k2] >= 0.9:
				continue
			var row: Array = []
			for j: int in range(track[k2].size()):
				var p0: Quaternion = track[k2 - 1][j]
				var p1: Quaternion = track[k2 + 1][j]
				if p0.dot(p1) < 0.0:
					p1 = -p1
				var mid: Quaternion = p0.slerp(p1, 0.5)
				var cur: Quaternion = track[k2][j]
				if cur.dot(mid) < 0.0:
					mid = -mid
				row.append(cur.slerp(mid, 0.6).normalized())
			if float(pen_fn.call(k2, row)) <= tol:
				nxt[k2] = row
				moved += 1
			else:
				var fixed_row: Array = project_fn.call(k2, row)
				if not fixed_row.is_empty() and float(pen_fn.call(k2, fixed_row)) <= tol:
					nxt[k2] = fixed_row
					moved += 1
		for k3: int in range(n):
			track[k3] = nxt[k3]
	return {"moved": moved}
