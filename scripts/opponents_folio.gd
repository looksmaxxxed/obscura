extends RefCounted

const Clock := preload("res://scripts/route_clock.gd")

# Only the route scroll is carried by the host.
const MAP_SIZE := Vector2(1.18, 1.30)
const MAP_POSITION := Vector3(0, 0.835, -0.03)
const MAP_PITCH := -PI * 0.5 + 0.065
const CORE := 0.018
const PACK := 0.0041
const TABLE_TOP := 0.78
const SOURCE := Vector3(0, 0.60, -0.935)
const CORRIDOR_Z := -0.98
const BODY_BACK := 0.14
const MAP_OPEN_DURATION := 2.45
const MAP_RETRACT_DURATION := 1.80
const PALM_LEVELS := {
	"cantor": Vector2(0.838, 0.838),
	"sexton": Vector2(0.838, 0.838),
	"warden": Vector2(0.810, 0.830),
}
const CARRY_LOWERING := {"cantor": 0.0048, "sexton": 0.012, "warden": 0.007}


static func tempo(foe: String) -> float:
	return 0.96 if foe == "cantor" else (0.99 if foe == "warden" else 1.0)


static func duration(foe: String) -> float:
	return Clock.duration(false) * tempo(foe)


static func retract_duration(foe: String) -> float:
	return Clock.duration(true) * tempo(foe)


static func age_at(authored_time: float, foe: String, closing: bool = false) -> float:
	return Clock.seconds_at(authored_time, closing) * tempo(foe)


static func rest_pose() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, MAP_PITCH), MAP_POSITION)


static func radius(length: float, opening: float) -> float:
	return sqrt(CORE * CORE + PACK * length * (1.0 - opening) / PI)


static func front(length: float, opening: float) -> float:
	return lerpf(length * 0.5 - radius(length, 0.0) - 0.006,
			-length * 0.5 - CORE, opening)


static func _bundle_path(seated: Vector3, progress: float) -> Vector3:
	return SOURCE.bezier_interpolate(Vector3(0, TABLE_TOP + 0.20, CORRIDOR_Z),
			Vector3(0, maxf(seated.y + 0.055, TABLE_TOP + 0.105), CORRIDOR_Z), seated, progress)


static func state(age: float, foe: String, closing: bool = false) -> Dictionary:
	var total := MAP_RETRACT_DURATION if closing else MAP_OPEN_DURATION
	var t := clampf(Clock.authored(age / tempo(foe), closing), 0.0, total)
	var rest := rest_pose()
	var half := MAP_SIZE.y * 0.5
	var closed_radius := radius(MAP_SIZE.y, 0.0)
	var growth: Vector2 = PALM_LEVELS[foe] - PALM_LEVELS["warden"]
	var carry_grip := Vector3(0, closed_radius + 0.054 - float(CARRY_LOWERING[foe]), -0.115)
	var right_carry_grip := carry_grip + Vector3(0, 0.020, 0)
	carry_grip.y += growth.x
	right_carry_grip.y += growth.y
	var center := Vector3(0, (half + CORE + front(MAP_SIZE.y, 0.0)) * 0.5,
			(CORE + closed_radius) * 0.5)
	var seated := rest * center
	var bundle := SOURCE
	var opening := 0.0
	var contact := 0.0
	var left := 0.0
	var right := 0.0
	var left_target := Vector3.ZERO
	var right_target := Vector3.ZERO
	var left_hold := rest * Vector3(-0.35, half + 0.10, 0.067) + Vector3(0, 0.008, -0.082)
	var right_hold := rest * Vector3(0.35, half + 0.10, 0.067) + Vector3(0, 0.016, -0.095)
	left_hold.y += growth.x
	right_hold.y += growth.y
	if foe == "cantor":
		right_hold.y += 0.024
	var camera := 0.0
	var phase := "fetch"
	var far_spin := 0.0
	var roll_start := 0.28
	var roll_end := 1.06
	var pickup := roll_end + 0.10
	if not closing:
		bundle = _bundle_path(seated, blend_weight(0.18, 0.88, t))
		opening = blend_weight(0.96, 1.90, t)
		contact = blend_weight(0.72, 0.88, t)
		left = blend_weight(0.0, 0.18, t) * (1.0 - blend_weight(1.90, 2.10, t))
		right = blend_weight(0.0, 0.18, t) * (1.0 - blend_weight(1.10, 1.28, t))
		left_target = (bundle + Vector3(-0.35, 0, 0) + carry_grip).lerp(
				left_hold, blend_weight(0.80, 0.96, t))
		right_target = (bundle + Vector3(0.35, 0, 0) + right_carry_grip).lerp(
				right_hold + Vector3(0, 0.025, 0.020 * blend_weight(0.96, 1.12, t)),
				blend_weight(0.82, 0.96, t))
		camera = blend_weight(0.92, 2.36, t)
		phase = "push" if t >= 0.88 else "fetch"
	else:
		opening = 1.0 - blend_weight(roll_start, roll_end, t)
		bundle = _bundle_path(seated, 1.0 - blend_weight(pickup, pickup + 0.48, t))
		contact = 1.0 - blend_weight(pickup, pickup + 0.16, t)
		var turn := blend_weight(roll_start - 0.08, roll_start + 0.12, t)
		far_spin = PI * 0.5 * turn
		var turn_touch := Vector3(0, 0.004 * sin(PI * turn), 0.003 * sin(TAU * turn))
		left_target = left_hold + turn_touch
		right_target = right_hold + turn_touch
		left = blend_weight(0.0, 0.24, t)
		right = blend_weight(0.0, 0.24, t)
		var carry := blend_weight(roll_end, pickup, t)
		left_target = left_target.lerp(bundle + Vector3(-0.35, 0, 0) + carry_grip, carry)
		right_target = right_target.lerp(bundle + Vector3(0.35, 0, 0) + right_carry_grip, carry)
		var release_bundle := blend_weight(pickup + 0.43, pickup + 0.52, t)
		left_target.y += 0.35 * release_bundle
		right_target.y += 0.35 * release_bundle
		left *= 1.0 - blend_weight(pickup + 0.48, total, t)
		right *= 1.0 - blend_weight(pickup + 0.48, total, t)
		camera = 1.0 - blend_weight(0.0, 0.40, t)
		phase = ("turn" if t < roll_start else "roll_back") if t < pickup else "withdraw"
		left_target.y += 0.070 * sin(PI * blend_weight(0.0, 0.24, t))
		right_target.y += 0.070 * sin(PI * blend_weight(0.0, 0.24, t))
		left_target.y += 0.040 * sin(PI * carry)
		right_target.y += 0.040 * sin(PI * carry)
	if not closing:
		var edge_lift := 0.35 * (1.0 - blend_weight(0.10, 0.18, t))
		left_target.y += edge_lift
		right_target.y += edge_lift
		left_target.y += 0.050 * sin(PI * blend_weight(0.80, 0.96, t))
		right_target.y += 0.040 * sin(PI * blend_weight(0.82, 0.96, t))
		var release := blend_weight(1.0, 1.10, t)
		right_target.x = lerpf(right_target.x, 0.70, release)
		right_target.z -= 0.10 * release
		right_target.y += 0.025 * sin(PI * release)
		var release_left := blend_weight(1.70, 1.90, t)
		left_target.x = lerpf(left_target.x, -0.70, release_left)
		left_target.z -= 0.10 * release_left
		left_target.y += 0.025 * sin(PI * release_left)
	var pose := Transform3D(rest.basis, bundle - rest.basis * center)
	var near_radius := radius(MAP_SIZE.y, opening)
	var near_y := front(MAP_SIZE.y, opening)
	var body_back := 0.0
	var lean := 0.0
	if closing:
		var retreat := blend_weight(pickup - 0.40, pickup + 0.14, t)
		var lean_out := 1.0 - blend_weight(pickup - 0.18, pickup + 0.24, t)
		lean = 0.22 * blend_weight(0.0, 0.40, t) * lean_out
		body_back = BODY_BACK * retreat * (1.0 - blend_weight(pickup + 0.32, total, t))
	else:
		var retreat := blend_weight(0.0, 0.30, t)
		var settle := blend_weight(0.76, 1.26, t)
		body_back = BODY_BACK * retreat * (1.0 - settle)
		lean = 0.22 * settle * (1.0 - blend_weight(1.80, MAP_OPEN_DURATION, t))
	var span := front(MAP_SIZE.y, 0.0) - front(MAP_SIZE.y, 1.0)
	var spin := span * 2.0 * (closed_radius - near_radius) / (PACK * MAP_SIZE.y / PI)
	return {
		"pose": pose, "time": t, "map": true, "closing": closing, "phase": phase,
		"left_target": left_target, "right_target": right_target,
		"left": left, "right": right, "grip": 0.65,
		"lean": lean, "body_back": body_back, "camera": camera, "contact": contact,
		"roll": opening, "near_y": near_y, "far_spin": far_spin,
		"near_radius": near_radius, "near_spin": spin,
	}


static func blend_weight(start: float, end: float, value: float) -> float:
	var t := clampf((value - start) / maxf(0.00001, end - start), 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
