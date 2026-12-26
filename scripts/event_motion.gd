extends RefCounted

const TableTravel := preload("res://scripts/card_table_view.gd")
const CardTravel := preload("res://scripts/table_card_travel.gd")
const TABLE_Y := 0.78
const CAMERA_DURATION := 0.35
const COLLECT_START := 0.40
const PROP_DURATION := 0.62
const PROP_STAGGER := 0.12
const HINGE_DURATION := 0.34
const EFFECT_DURATION := 2.65


static func blend(a: float, b: float, value: float) -> float:
	return TableTravel.weighted((value - a) / (b - a))


static func carry_pose(source: Transform3D, destination: Transform3D, phase: float,
		ceiling: float, size: Vector2) -> Transform3D:
	if phase <= 0.0:
		return source
	if phase >= 1.0:
		return destination
	return CardTravel.carry_pose(source, destination, phase, ceiling, size)


static func inspection_pose(from: Transform3D, to: Transform3D, clock: float,
		returning: bool, clearance: float = 0.035) -> Transform3D:
	var home := to if returning else from
	var released := home
	released.origin.y += clearance
	if returning:
		if clock < 0.70:
			var progress := blend(0, 0.70, clock)
			var approach := from.interpolate_with(released, progress)
			approach.origin.y += 0.05 * sin(PI * progress)
			return approach
		var seated := home
		seated.origin.y += clearance * (1.0 - blend(0.70, 0.88, clock))
		return seated
	if clock < 0.30:
		var departing := from
		departing.origin.y += clearance * blend(0.12, 0.30, clock)
		return departing
	var progress := blend(0.30, 1.0, clock)
	var offered := released.interpolate_with(to, progress)
	offered.origin.y += 0.05 * sin(PI * progress)
	return offered
