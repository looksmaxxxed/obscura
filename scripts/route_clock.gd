extends RefCounted

# X: real seconds before host tempo; Y: the established authored pose clock;
# Z: d(authored)/d(real). Equal Y knots are the shared set-down pause.
# Midpoint timing: X = (old X + Y) / 2; Z = 2 * old Z / (1 + old Z).
const OPEN_COMMON: Array[Vector3] = [
	Vector3(0, 0, 4.0 / 5.0), Vector3(0.225, 0.18, 4.0 / 5.0),
	Vector3(1.075, 0.88, 0), Vector3(1.135, 0.88, 0),
	Vector3(1.235, 0.96, 1), Vector3(2.175, 1.90, 1),
]
const MAP_TAIL: Array[Vector3] = [
	Vector3(2.725, 2.45, 1),
]
const REWARD_TAIL: Array[Vector3] = [
	Vector3(2.25, 1.96, 4.0 / 5.0), Vector3(3.55, 3.00, 4.0 / 5.0),
]
const MAP_OPEN: Array[Vector3] = OPEN_COMMON + MAP_TAIL
const REWARD_OPEN: Array[Vector3] = OPEN_COMMON + REWARD_TAIL
const MAP_CLOSE: Array[Vector3] = [
	Vector3(0, 0, 6.0 / 7.0), Vector3(0.325, 0.28, 1),
	Vector3(1.105, 1.06, 1), Vector3(1.23, 1.16, 8.0 / 11.0),
	Vector3(1.89, 1.64, 8.0 / 11.0), Vector3(2.085, 1.80, 8.0 / 11.0),
]
const REWARD_CLOSE: Array[Vector3] = [
	Vector3(0, 0, 40.0 / 49.0), Vector3(0.9555, 0.78, 40.0 / 49.0),
	Vector3(1.1025, 0.90, 1), Vector3(1.6025, 1.40, 1),
	Vector3(1.7275, 1.50, 8.0 / 11.0), Vector3(2.3875, 1.98, 8.0 / 11.0),
	Vector3(2.5625, 2.12, 4.0 / 5.0),
]


static func knots(map_mode: bool, closing: bool) -> Array[Vector3]:
	if closing:
		return MAP_CLOSE if map_mode else REWARD_CLOSE
	return MAP_OPEN if map_mode else REWARD_OPEN


static func duration(map_mode: bool, closing: bool) -> float:
	return knots(map_mode, closing).back().x


static func authored(seconds: float, map_mode: bool, closing: bool) -> float:
	return _sample(seconds, knots(map_mode, closing))


static func seconds_at(authored_time: float, map_mode: bool, closing: bool) -> float:
	var clock := knots(map_mode, closing)
	var lo := 0.0
	var hi: float = clock.back().x
	var wanted := clampf(authored_time, 0.0, clock.back().y)
	for knot in clock:
		if absf(wanted - knot.y) <= 0.0000001:
			return knot.x
	# Lower inverse: the first instant of a held pose, not the end of its pause.
	for iteration in 32:
		var middle := (lo + hi) * 0.5
		if _sample(middle, clock) < wanted:
			lo = middle
		else:
			hi = middle
	return hi


static func _sample(seconds: float, clock: Array[Vector3]) -> float:
	if seconds <= 0.0:
		return 0.0
	for index in range(1, clock.size()):
		var a := clock[index - 1]
		var b := clock[index]
		if seconds > b.x:
			continue
		var span := b.x - a.x
		var t := (seconds - a.x) / span
		var t2 := t * t
		var t3 := t2 * t
		return (2 * t3 - 3 * t2 + 1) * a.y + (t3 - 2 * t2 + t) * span * a.z \
			+ (-2 * t3 + 3 * t2) * b.y + (t3 - t2) * span * b.z
	return clock.back().y
