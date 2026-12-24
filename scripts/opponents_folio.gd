extends RefCounted

const RewardArt := preload("res://scripts/ritual_reward.gd")
const Clock := preload("res://scripts/route_clock.gd")

# One pauseable clock drives cloth, shafts, cards and world-space palms.
const MAP_SIZE := Vector2(1.18, 1.30)
const REWARD_SIZE := Vector2(1.18, 0.944)
const MAP_POSITION := Vector3(0, 0.835, -0.03)
const MAP_PITCH := -PI * 0.5 + 0.065
const REST := Vector3(0, 0.7985, -0.04)
const CORE := 0.018
const PACK := 0.0041
const TABLE_TOP := 0.78
const SOURCE := Vector3(0, 0.60, -0.935)
const CORRIDOR_Z := -0.98
const BODY_BACK := 0.14
const CARD_SOURCE := Vector3(0, 1.02, -0.66)
const CARD_STOW := Vector3(0, 0.56, -0.95)
const CARD_LIFT := Vector3(0, 1.00, -0.95)
const CARD_RETURN := Vector3(0, 0.94, -0.66)
const CARD_STOW_PITCH := -0.35
const MAP_OPEN_DURATION := 2.45
const REWARD_OPEN_DURATION := 3.0
const MAP_RETRACT_DURATION := 1.80
const REWARD_RETRACT_DURATION := 2.12
const PALM_LEVELS := {
	"cantor": Vector2(0.838, 0.838),
	"sexton": Vector2(0.838, 0.838),
	"warden": Vector2(0.810, 0.830),
}
const CARRY_LOWERING := {"cantor": 0.0048, "sexton": 0.012, "warden": 0.007}


static func tempo(foe: String) -> float:
	return 0.96 if foe == "cantor" else (0.99 if foe == "warden" else 1.0)


static func duration(foe: String, map_mode: bool = false) -> float:
	return Clock.duration(map_mode, false) * tempo(foe)


static func retract_duration(foe: String, map_mode: bool) -> float:
	return Clock.duration(map_mode, true) * tempo(foe)


static func age_at(authored_time: float, foe: String, map_mode: bool, closing: bool) -> float:
	return Clock.seconds_at(authored_time, map_mode, closing) * tempo(foe)


static func rest_pose(map_mode: bool) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, MAP_PITCH if map_mode else -PI * 0.5),
		MAP_POSITION if map_mode else REST)


static func radius(length: float, opening: float) -> float:
	return sqrt(CORE * CORE + PACK * length * (1.0 - opening) / PI)


static func front(length: float, opening: float) -> float:
	return lerpf(length * 0.5 - radius(length, 0.0) - 0.006,
		-length * 0.5 - CORE, opening)


static func _bundle_path(seated: Vector3, progress: float) -> Vector3:
	# Both controls stay behind the tabletop edge: forward travel starts late,
	# once the complete closed cylinders are already above the edge.
	return _bezier(SOURCE, Vector3(0, TABLE_TOP + 0.20, CORRIDOR_Z),
		Vector3(0, maxf(seated.y + 0.055, TABLE_TOP + 0.105), CORRIDOR_Z), seated, progress)


static func state(age: float, foe: String, map_mode: bool = false,
		closing: bool = false, offers: int = 3) -> Dictionary:
	var total := MAP_OPEN_DURATION if map_mode else REWARD_OPEN_DURATION
	if closing:
		total = MAP_RETRACT_DURATION if map_mode else REWARD_RETRACT_DURATION
	var t := clampf(Clock.authored(age / tempo(foe), map_mode, closing), 0.0, total)
	var size := MAP_SIZE if map_mode else REWARD_SIZE
	var rest := rest_pose(map_mode)
	var half := size.y * 0.5
	var closed_radius := radius(size.y, 0.0)
	var growth: Vector2 = PALM_LEVELS[foe] - PALM_LEVELS["warden"]
	var carry_grip := Vector3(0, closed_radius + 0.054 - float(CARRY_LOWERING[foe]), -0.115)
	var right_carry_grip := carry_grip + Vector3(0, 0.020, 0)
	carry_grip.y += growth.x
	right_carry_grip.y += growth.y
	var card_hold := _card_hold(foe, offers)
	var center := Vector3(0, (half + CORE + front(size.y, 0.0)) * 0.5,
		(CORE + closed_radius) * 0.5)
	var seated := rest * center
	var bundle := SOURCE
	var opening := 0.0
	var contact := 0.0
	var left := 0.0
	var right := 0.0
	var left_target := Vector3.ZERO
	var right_target := Vector3.ZERO
	var left_hold := rest * Vector3(-0.35, half + 0.10, 0.067)
	var right_hold := rest * Vector3(0.35, half + 0.10, 0.067)
	var release_y := right_hold.y + (0.016 if foe == "warden" else 0.0)
	left_hold += Vector3(0, 0.008, -0.082)
	right_hold += Vector3(0, 0.016, -0.095)
	left_hold.y += growth.x
	right_hold.y += growth.y
	if foe == "cantor":
		right_hold.y += 0.024
	var card_source := CARD_STOW
	var card_pitch := CARD_STOW_PITCH
	var camera := 0.0
	var phase := "fetch"
	var far_spin := 0.0
	var roll_start := 0.28 if map_mode else 0.90
	var roll_end := 1.06 if map_mode else 1.40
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
		camera = blend_weight(0.92, 2.36 if map_mode else 2.65, t)
		phase = "push" if t >= 0.88 else "fetch"
		if not map_mode:
			card_source = CARD_STOW.lerp(CARD_LIFT, blend_weight(1.66, 1.94, t))
			var show_stack := blend_weight(1.94, 2.14, t)
			card_source = card_source.lerp(CARD_SOURCE, show_stack)
			card_pitch = lerpf(CARD_STOW_PITCH, -PI * 0.5, show_stack)
			if t >= 1.28:
				phase = "deal"
				left_target = left_hold
				right_target = _deal_target(t, card_source, card_hold, show_stack, release_y, offers)
				right = blend_weight(1.28, 1.68, t) * (1.0 - blend_weight(2.84, REWARD_OPEN_DURATION, t))
	else:
		opening = 1.0 - blend_weight(roll_start, roll_end, t)
		bundle = _bundle_path(seated, 1.0 - blend_weight(pickup, pickup + 0.48, t))
		contact = 1.0 - blend_weight(pickup, pickup + 0.16, t)
		var turn := blend_weight(roll_start - 0.08, roll_start + 0.12, t)
		far_spin = PI * 0.5 * turn
		var turn_touch := Vector3(0, 0.004 * sin(PI * turn), 0.003 * sin(TAU * turn))
		left_target = left_hold + turn_touch
		right_target = right_hold + turn_touch
		left = blend_weight(0.0 if map_mode else 0.25, 0.24 if map_mode else 0.50, t)
		right = blend_weight(0.0, 0.24 if map_mode else 0.30, t)
		var hide_stack := blend_weight(0.40, 0.50, t)
		card_source = CARD_RETURN.lerp(CARD_LIFT, hide_stack)
		card_source = card_source.lerp(CARD_STOW, blend_weight(0.50, 0.64, t))
		card_pitch = lerpf(-PI * 0.5, CARD_STOW_PITCH, hide_stack)
		if not map_mode:
			right_target = _collect_target(t, card_source, card_hold, hide_stack, right_target, roll_start)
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
		if not map_mode and t < 0.64:
			phase = "collect"
		left_target.y += 0.070 * sin(PI * blend_weight(0.0 if map_mode else 0.25,
			0.24 if map_mode else 0.50, t))
		if map_mode:
			right_target.y += 0.070 * sin(PI * blend_weight(0.0, 0.24, t))
		left_target.y += 0.040 * sin(PI * carry)
		right_target.y += 0.040 * sin(PI * carry)
	if not closing:
		if phase != "deal":
			var edge_lift := 0.35 * (1.0 - blend_weight(0.10, 0.18, t))
			left_target.y += edge_lift
			right_target.y += edge_lift
			left_target.y += 0.050 * sin(PI * blend_weight(0.80, 0.96, t))
			right_target.y += 0.040 * sin(PI * blend_weight(0.82, 0.96, t))
			var release := blend_weight(1.0, 1.10, t)
			right_target.x = lerpf(right_target.x, 0.70, release)
			right_target.z -= 0.10 * release # Empty-hand release, not a pull on the sheet.
			right_target.y += 0.025 * sin(PI * release)
		if phase != "deal" or foe == "warden":
			var release_left := blend_weight(1.70, 1.90, t)
			left_target.x = lerpf(left_target.x, -0.70, release_left)
			left_target.z -= 0.10 * release_left
			left_target.y += 0.025 * sin(PI * release_left)
	var pose := Transform3D(rest.basis, bundle - rest.basis * center)
	var near_radius := radius(size.y, opening)
	var near_y := front(size.y, opening)
	# Time windows straddle the full cylinders' edge passage, never a narrow
	# spatial threshold that can move the whole torso in two rendered frames.
	var body_back := 0.0
	var lean := 0.0
	if closing:
		var retreat := blend_weight(pickup - 0.40, pickup + 0.14, t)
		var lean_out := 1.0 - blend_weight(pickup - 0.18, pickup + 0.24, t)
		lean = 0.22 * blend_weight(0.0, 0.40, t) * lean_out
		if not map_mode:
			retreat = maxf(retreat, blend_weight(0.08, 0.38, t))
			lean = 0.18 * blend_weight(0.82, 1.28, t) * lean_out
		body_back = BODY_BACK * retreat * (1.0 - blend_weight(pickup + 0.32, total, t))
	else:
		var retreat := blend_weight(0.0, 0.30, t)
		if map_mode:
			var settle := blend_weight(0.76, 1.26, t)
			body_back = BODY_BACK * retreat * (1.0 - settle)
			lean = 0.22 * settle * (1.0 - blend_weight(1.80, MAP_OPEN_DURATION, t))
		else:
			var paper_lean := blend_weight(0.62, 1.10, t) * (1.0 - blend_weight(1.24, 1.66, t))
			body_back = BODY_BACK * retreat * (1.0 - 0.45 * paper_lean) \
				* (1.0 - blend_weight(2.14, 2.70, t))
			lean = 0.12 * paper_lean
	var span := front(size.y, 0.0) - front(size.y, 1.0)
	var spin := span * 2.0 * (closed_radius - near_radius) / (PACK * size.y / PI)
	var card_grip := 0.0
	if not map_mode:
		card_grip = 1.0 - blend_weight(0.60, 0.90, t) if closing else blend_weight(1.28, 1.68, t)
	return {
		"pose": pose, "time": t, "map": map_mode, "closing": closing, "phase": phase,
		"left_target": left_target, "right_target": right_target,
		"left": left, "right": right, "grip": lerpf(0.65, 0.10, card_grip),
		"lean": lean, "body_back": body_back, "camera": camera, "contact": contact,
		"roll": opening, "near_y": near_y, "far_spin": far_spin,
		"near_radius": near_radius, "near_spin": spin,
		"card_source": Transform3D(Basis(Vector3.RIGHT, card_pitch), card_source),
		"offers": offers,
	}


static func _card_hold(foe: String, offers: int) -> Vector3:
	var card_edge := RewardArt.card_rect(0, offers).size.x / float(RewardArt.SIZE.x) * REWARD_SIZE.x * 0.5
	return Vector3(card_edge + (0.1215 if foe == "sexton" else 0.0975),
		0.041 + maxi(0, offers - 1) * 0.0028, 0)


static func _deal_target(t: float, card_source: Vector3, card_hold: Vector3,
		show_stack: float, release_y: float, offers: int) -> Vector3:
	var right_target := card_source + card_hold + Vector3(0,
		0.30 * (1.0 - blend_weight(1.56, 1.66, t)), -0.12 * (1.0 - show_stack))
	var release_at := card_start(0, offers)
	for index in offers:
		if RewardArt.card_rect(index, offers).get_center().x > RewardArt.SIZE.x * 0.5:
			release_at = card_start(index, offers)
			break
	right_target += Vector3(0.080, 0.012, -0.180) \
		* blend_weight(release_at - 0.18, release_at - 0.04, t)
	right_target = right_target.lerp(Vector3(0.67, release_y, -0.94),
		blend_weight(release_at - 0.04, 2.84, t))
	return right_target


static func _collect_target(t: float, card_source: Vector3, card_hold: Vector3,
		hide_stack: float, right_target: Vector3, roll_start: float) -> Vector3:
	var stack_hold := card_source + card_hold \
		+ Vector3(0, 0.10 * (1.0 - blend_weight(0.33, 0.46, t)), -0.12 * hide_stack)
	stack_hold.y = lerpf(stack_hold.y, 1.06, blend_weight(0.64, 0.74, t))
	return stack_hold.lerp(right_target, blend_weight(0.74, roll_start, t))


static func card_start(index: int, count: int) -> float:
	return 2.18 + (0.36 * index / float(count - 1) if count > 1 else 0.0)


static func card_pose(state: Dictionary, index: int, home: Transform3D, picked: int) -> Transform3D:
	var t: float = state.time
	var count: int = state.offers
	var source: Transform3D = state.card_source
	source.origin += source.basis.z * (index * 0.0028)
	if not state.closing:
		var weight := blend_weight(card_start(index, count), card_start(index, count) + 0.30, t)
		var pose := source.interpolate_with(home, weight)
		# Slide out below the holding fingers before descending to the cloth.
		pose.origin = _bezier(source.origin, source.origin + Vector3(0, 0, 0.50),
			home.origin + Vector3(0, 0.18, -0.06), home.origin, weight)
		return pose
	var delay := index * 0.018
	var weight := blend_weight(delay, delay + 0.28, t)
	var target := source
	if index == picked:
		target.origin = Vector3(home.origin.x * 0.25, 0.98, 1.60)
	var pose := home.interpolate_with(target, weight)
	pose.origin = _bezier(home.origin,
		home.origin + Vector3(0, 0.20 if index == picked else 0.18, 0 if index == picked else -0.06),
		target.origin + Vector3(0, 0.12, -0.08) if index == picked \
			else target.origin + Vector3(0, 0.08, 0.50), target.origin, weight)
	return pose


static func _bezier(a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: float) -> Vector3:
	var u := 1.0 - t
	return a * u * u * u + b * 3.0 * u * u * t + c * 3.0 * u * t * t + d * t * t * t


static func blend_weight(start: float, end: float, value: float) -> float:
	var t := clampf((value - start) / maxf(0.00001, end - start), 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
