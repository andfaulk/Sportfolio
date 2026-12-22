class_name WalkSim
extends RefCounted
## Physics for the Gait Trainer minigame, kept free of rendering so it can be
## tuned headlessly (tests/walk_check.gd).
##
## The robot is an inverted pendulum: tilt grows on its own (gravity), motors
## jitter (noise), and your lean input arrives late (lag). Space takes a step,
## which moves you forward but kicks the body forward too, so every step needs
## a counter-lean. Tip past the segment's limit and you fall, then restart from
## the last checkpoint. Upgrades (Gyro, Leg Actuators, Balance Model; 0..5)
## make it much calmer.

## The course: segments in order. limit = radians of tilt before you fall.
const COURSE := [
	{"name": "Floor", "len": 8.0, "limit": 0.95, "noise": 0.45, "kick": 1.0, "bits": 0.4},
	{"name": "Balance beam", "len": 7.0, "limit": 0.65, "noise": 0.85, "kick": 1.0, "bits": 0.8},
	{"name": "Stairs", "len": 6.0, "limit": 0.8, "noise": 0.6, "kick": 1.55, "bits": 0.6},
]
const FALL_TIME := 1.4

var gyro := 0           # Gyro Stabilizer: less gravity pull and jitter
var stride_lvl := 0     # Leg Actuators: longer, quicker steps
var balance := 0        # Balance Model: self-righting, snappier lean; tip further

var x := 0.0            # meters along the course
var tilt := 0.0         # radians, + = leaning forward
var vel := 0.0          # tilt velocity
var lean := 0.0         # the lean the motors are actually applying (lags input)
var fallen := 0.0       # > 0 while lying on the floor
var step_cd := 0.0
var leg_phase := 0.0    # 0..1, animates the legs after each step
var checkpoint := 0.0
var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.randomize()


static func total_len() -> float:
	var t := 0.0
	for s in COURSE:
		t += float(s.len)
	return t


static func segment_index(at: float) -> int:
	var start := 0.0
	for i in COURSE.size():
		start += float(COURSE[i].len)
		if at < start:
			return i
	return COURSE.size() - 1


static func segment_start(i: int) -> float:
	var start := 0.0
	for k in i:
		start += float(COURSE[k].len)
	return start


func segment() -> Dictionary:
	return COURSE[segment_index(x)]


func gravity() -> float:
	return 2.2 * (1.0 - 0.09 * gyro)


func noise() -> float:
	return 0.9 * float(segment().noise) * (1.0 - 0.12 * gyro)


func torque() -> float:
	return 4.2


func lag_rate() -> float:
	return 3.5 * (1.0 + 0.2 * balance)   # how fast the motors follow your input


## Passive self-righting from the Balance Model (pulls tilt back to upright).
func assist() -> float:
	return 0.4 * balance


## Extra damping from the Gyro Stabilizer (calms wobbles).
func damping() -> float:
	return 1.4 + 0.3 * gyro


func limit() -> float:
	return float(segment().limit) * (1.0 + 0.07 * balance)


func stride() -> float:
	return 0.5 * (1.0 + 0.2 * stride_lvl)


func step_time() -> float:
	return 0.5 * (1.0 - 0.08 * stride_lvl)


func kick() -> float:
	return 0.75 * float(segment().kick) * (1.0 - 0.06 * gyro)


## Advance the physics. lean_input: -1 (lean back) .. 1 (lean forward).
## Returns "fell", "up" (back on your feet) or "".
func update(dt: float, lean_input: float) -> String:
	leg_phase = maxf(0.0, leg_phase - dt / maxf(0.1, step_time()))
	if fallen > 0.0:
		fallen -= dt
		if fallen <= 0.0:
			x = checkpoint
			tilt = 0.0
			vel = 0.0
			lean = 0.0
			return "up"
		return ""
	step_cd -= dt
	lean += (clampf(lean_input, -1.0, 1.0) - lean) * minf(1.0, dt * lag_rate())
	vel += (tilt * (gravity() - assist()) + lean * torque()) * dt
	vel += rng.randfn(0.0, 1.0) * noise() * sqrt(dt)
	vel *= 1.0 - minf(0.9, damping() * dt)
	tilt += vel * dt
	if absf(tilt) > limit():
		fallen = FALL_TIME
		tilt = signf(tilt) * 1.45
		return "fell"
	return ""


## Try to take a step. Returns {ok, bits, event} where event is "",
## "checkpoint" or "finish"; ok false with a "why" when you can't step.
func step() -> Dictionary:
	if fallen > 0.0:
		return {"ok": false, "why": "down"}
	if step_cd > 0.0:
		return {"ok": false, "why": "wait"}
	if tilt < -0.3:
		vel -= 0.5   # stepping while leaning back makes it worse
		return {"ok": false, "why": "Lean forward to step!"}
	var seg := segment()
	var before := segment_index(x)
	step_cd = step_time()
	leg_phase = 1.0
	x += stride()
	vel += kick() * rng.randf_range(0.85, 1.25)
	if tilt > 0.35:
		vel += 0.5   # stepping while already pitching forward: stumble
	var event := ""
	if x >= total_len():
		event = "finish"
		x = 0.0
		checkpoint = 0.0
		tilt = 0.0
		vel = 0.0
		lean = 0.0
	elif segment_index(x) != before:
		checkpoint = segment_start(segment_index(x))
		event = "checkpoint"
	return {"ok": true, "bits": float(seg.bits), "event": event}
