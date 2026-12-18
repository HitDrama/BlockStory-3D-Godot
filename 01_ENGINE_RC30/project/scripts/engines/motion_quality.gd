extends RefCounted
## RC18A: deterministic timing + distance-driven walk, no frame-history state.
## All distances in the gait are expressed in the original 1.90 m rig's units.
static func smooth(x: float) -> float:
	var u: float = clampf(x, 0.0, 1.0)
	return u*u*(3.0-2.0*u)

## Integrated trapezoidal speed with eased acceleration and deceleration.
## Endpoints and total distance remain exact; peak speed = nominal / (1-ramp).
static func progress(u: float, ramp: float) -> float:
	u = clampf(u, 0.0, 1.0)
	ramp = clampf(ramp, 0.001, 0.45)
	if u < ramp:
		var x: float = u/ramp
		return ramp*(x*x*x-0.5*x*x*x*x)/(1.0-ramp)
	if u > 1.0-ramp:
		return 1.0-progress(1.0-u, ramp)
	return (u-0.5*ramp)/(1.0-ramp)

static func move_distance(move: Dictionary, t: float) -> float:
	var span: float = maxf(0.001,float(move["end"])-float(move["start"]))
	return float(move["speed"])*span*progress((t-float(move["start"]))/span,minf(0.28/span,0.28))

static func motion_weight(age: float, span: float) -> float:
	var edge: float = minf(0.24, maxf(0.001,span*0.35))
	return smooth(age/edge)*smooth((span-age)/edge)

## A foot's stance moves backward relative to the root by exactly the travelled distance.
## Swing resets the foot with a zero-end-slope lift and smooth travel.
static func foot_track(distance: float, cycle: float, offset: float, duty: float = 0.60) -> Vector2:
	var p: float = fposmod(distance/maxf(cycle,0.001)+offset,1.0)
	var a: float = 0.5*duty*cycle
	if p < duty:
		return Vector2(a-p*cycle,0.0)
	var u: float = (p-duty)/(1.0-duty)
	# Match stance endpoint velocity (-cycle per unit phase), not a hard ease-to-stop.
	var m: float = -cycle*(1.0-duty)
	var x: float = (2.0*u*u*u-3.0*u*u+1.0)*(-a)+(u*u*u-2.0*u*u+u)*m+(-2.0*u*u*u+3.0*u*u)*a+(u*u*u-u*u)*m
	return Vector2(x,0.12*pow(sin(PI*u),2.0))

## 2-bone sagittal IK. The shin bends in the opposite direction to the thigh.
static func leg_angles(forward: float, down: float) -> Vector2:
	var l1: float = 0.36
	var l2: float = 0.34
	var dist: float = clampf(Vector2(forward,down).length(),0.021,l1+l2-0.001)
	var knee: float = acos(clampf((dist*dist-l1*l1-l2*l2)/(2.0*l1*l2),-1.0,1.0))
	var thigh: float = atan2(forward,down)+atan2(l2*sin(knee),l1+l2*cos(knee))
	return Vector2(thigh,knee)

static func walk_pose(distance: float, scale_factor: float, gait: String, base: Dictionary) -> Dictionary:
	var d: float = distance/maxf(0.1,scale_factor)
	var cycle: float = 1.00 if gait == "act_walk_fast" else (0.72 if gait == "act_walk_slow" else 0.88)
	var p: Dictionary = base.duplicate()
	var phase: float = d/cycle*TAU
	# Keep pelvis under reach; independent shoe joint keeps sole level.
	var hip: float = 0.625+0.008*(1.0-cos(2.0*phase))
	var lean: float = 0.035
	p["hips_y"] = hip-0.70
	p["hips_pitch"] = lean
	p["hips_roll"] = 0.0
	p["body_yaw"] = 0.0
	p["spine_pitch"] = sin(phase*2.0)*0.016
	p["neck_pitch"] = -0.035+sin(phase*2.0)*0.013
	p["neck_yaw"] = sin(phase)*0.025
	p["arm_l_swing"] = -sin(phase+0.8)*0.30
	p["arm_r_swing"] = sin(phase+0.8)*0.30
	p["elbow_l"] = 0.26+0.12*maxf(0.0,-sin(phase))
	p["elbow_r"] = 0.26+0.12*maxf(0.0,sin(phase))
	for side: String in ["l","r"]:
		var foot: Vector2 = foot_track(d,cycle,0.0 if side == "l" else 0.5)
		# Foot pivot is 0.0125 m above the bottom of the sole.
		var ang: Vector2 = leg_angles(foot.x,hip-0.0125-foot.y)
		p["leg_"+side+"_swing"] = ang.x+lean
		p["knee_"+side] = ang.y
		p["foot_"+side+"_pitch"] = -(ang.x-ang.y)
	return p

## Shape-preserving cubic interpolation: continuous nonzero velocity through intermediate
## monotonic keys, zero tangent at direction changes. No overshoot.
static func tangent(a: float,b: float) -> float:
	return 0.0 if a*b <= 0.0 else 2.0*a*b/(a+b)

static func channel_segment(track: Array, i: int, u: float) -> float:
	var x0: float = float(track[i][0])
	var x1: float = float(track[i+1][0])
	var y0: float = float(track[i][1])
	var y1: float = float(track[i+1][1])
	var dx: float = maxf(0.0001,x1-x0)
	var slope: float = (y1-y0)/dx
	var m0: float = 0.0
	var m1: float = 0.0
	if i > 0:
		m0 = tangent((y0-float(track[i-1][1]))/maxf(0.0001,x0-float(track[i-1][0])),slope)
	if i+2 < track.size():
		m1 = tangent(slope,(float(track[i+2][1])-y1)/maxf(0.0001,float(track[i+2][0])-x1))
	var k: float = clampf((u-x0)/dx,0.0,1.0)
	var v: float = (2*k*k*k-3*k*k+1)*y0+(k*k*k-2*k*k+k)*dx*m0+(-2*k*k*k+3*k*k)*y1+(k*k*k-k*k)*dx*m1
	return clampf(v,minf(y0,y1),maxf(y0,y1))
