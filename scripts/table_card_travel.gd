extends RefCounted

const TableTravel := preload("res://scripts/card_table_view.gd")
const CardMotion := preload("res://scripts/card_motion.gd")


static func carry_pose(source: Transform3D, destination: Transform3D, phase: float,
		ceiling: float, size: Vector2) -> Transform3D:
	# XY quads use the combat XZ carrier with their real support extents.
	var axes := Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(
			size.x / (CardMotion.HALF_WIDTH * 2.0), 1.0,
			size.y / (CardMotion.HALF_LENGTH * 2.0)))
	var carrier := Transform3D(axes, Vector3.ZERO)
	var pose := TableTravel.carry_pose(source * carrier, destination * carrier, phase, ceiling)
	return pose * carrier.affine_inverse()
