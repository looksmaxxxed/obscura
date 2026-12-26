extends RefCounted

const CardTable := preload("res://scripts/card_table.gd")
const HALF_WIDTH := 0.10
const HALF_LENGTH := 0.145
const THICKNESS := 0.0028
const BOARD_Y := 0.776
const TABLE_Y := 0.78025
const SOCKET_HALF := Vector2(0.1175, 0.1625)
const RIM_APPROACH := 0.015
const FLOOR_GAP := 0.0002
const CONTACT_GAP := 0.004
const INTERCEPT_Y := 0.98
const ARRIVAL_FLIGHT := 0.48
const IDS := [
	"lost_soul", "possessed", "bell_ringer", "acolyte", "grave_worm", "mourner",
	"blind_monk", "executioner", "stone_guardian", "confessor", "faceless",
	"dead_choir", "fallen_saint", "ash_moth", "carrion_crow", "bone_hound",
	"thorn_martyr", "crypt_larva", "crypt_imago",
]


static func kind(id: String) -> int:
	return IDS.find(_motion_id(id)) + 1


static func _motion_id(id: String) -> String:
	var seal := CardTable.mechanic(id)
	return {"colony": "acolyte", "armor": "stone_guardian", "penance": "thorn_martyr"}.get(seal, seal)


static func impact_at(step: CardTable.Step) -> float:
	if step.kind in ["phase", "sentence", "evolve"]:
		return 0.42
	if step.kind == "arrive":
		return ARRIVAL_FLIGHT
	if step.kind != "hit":
		return 0.22
	if CardTable.mechanic(step.card_id) in ["executioner", "stone_guardian"]:
		return 0.32
	if CardTable.flies(step.card_id):
		return 0.30
	return 0.22


static func duration(step: CardTable.Step) -> float:
	match step.kind:
		"phase":
			return 1.65
		"sentence":
			return 0.95
		"move":
			return 0.78 if CardTable.has_seal(step.card_id, "stone_guardian") else 0.54
		"dive", "rise":
			return 0.48
		"evolve":
			return 0.92
		"arrive":
			return 0.58
	if CardTable.mechanic(step.card_id) in ["executioner", "stone_guardian", "fallen_saint"]:
		return 0.92
	if CardTable.flies(step.card_id) or CardTable.has_seal(step.card_id, "faceless"):
		return 0.84
	return 0.72


static func pitch(id: String) -> float:
	id = _motion_id(id)
	match id:
		"stone_guardian":
			return 0.62
		"executioner":
			return 0.73
		"grave_worm", "faceless", "fallen_saint":
			return 0.82
		"ash_moth", "crypt_imago":
			return 1.14
		"bone_hound":
			return 1.07
	return 1.0


static func idle(home: Transform3D, id: String, clock: float, phase: float, buried: bool) -> Transform3D:
	var airborne := CardTable.flies(id)
	id = _motion_id(id)
	var pose := home
	var wave := clock + phase
	if id == "grave_worm" and buried:
		# The engraved sheet folds into its rift; its solid carrier never crosses the wood.
		return pose
	if airborne:
		var rate := 4.0 if id == "ash_moth" else (2.4 if id == "carrion_crow" else 1.5)
		pose.origin.y += 0.027 + sin(wave * rate) * 0.004
		pose.basis = pose.basis * Basis(Vector3.FORWARD, sin(wave * rate * 0.7) * 0.018)
	elif id == "lost_soul":
		pose.origin += Vector3(sin(wave * 13.0) * 0.0007, 0.011 + sin(wave * 2.0) * 0.003, 0)
	elif id == "possessed":
		var twitch := pow(maxf(0.0, sin(wave * 5.3)), 12.0)
		pose.origin.x += twitch * sin(wave * 37.0) * 0.0015
	elif id == "grave_worm":
		pose.basis = pose.basis * Basis(Vector3.UP, sin(wave * 2.8) * 0.012)
	elif id == "faceless":
		pose.origin.x += sin(wave * 0.8) * 0.002
	elif id == "stone_guardian":
		pose.basis = pose.basis * Basis(Vector3.UP, sin(wave * 0.35) * 0.002)
	elif id == "crypt_larva":
		pose.basis = pose.basis * Basis(Vector3.UP, sin(wave * 3.8) * 0.010)
	elif id == "bone_hound":
		pose.origin.z += sin(wave * 2.8) * 0.0015
	elif id in ["acolyte", "blind_monk", "confessor", "bell_ringer"]:
		pose.origin.y += (sin(wave * 1.4) + 1.0) * 0.0008
	return pose


static func burrow_amount(submerged: bool, step: CardTable.Step, time: float, enemy: bool) -> float:
	if step != null and step.enemy == enemy and step.kind in ["dive", "rise"]:
		var progress := smoothstep(0.0, duration(step), time)
		return progress if step.kind == "dive" else 1.0 - progress
	return 1.0 if submerged else 0.0


static func envelope(step: CardTable.Step, time: float) -> float:
	var impact := impact_at(step)
	if time < impact:
		var progress := clampf(time / impact, 0.0, 1.0)
		if CardTable.has_seal(step.card_id, "possessed"):
			return progress * progress * progress
		return smoothstep(0.0, 1.0, progress)
	return 1.0 - smoothstep(0.0, 1.0, (time - impact) / (duration(step) - impact - 0.08))


static func support(pose: Transform3D, axis: Vector3) -> float:
	return absf(axis.dot(pose.basis.x)) * HALF_WIDTH \
			+ absf(axis.dot(pose.basis.y)) * THICKNESS * 0.5 \
			+ absf(axis.dot(pose.basis.z)) * HALF_LENGTH


static func center(pose: Transform3D) -> Vector3:
	return pose.origin - pose.basis.y * THICKNESS * 0.5


static func socket_margin(pose: Transform3D) -> float:
	var point := center(pose)
	var extent_x := support(pose, Vector3.RIGHT)
	var extent_z := support(pose, Vector3.BACK)
	var margin := -INF
	for lane in CardTable.LANES:
		for row in [-0.18, 0.18]:
			margin = maxf(margin, minf(SOCKET_HALF.x - extent_x - absf(point.x - (lane - 1.5) * 0.26),
					SOCKET_HALF.y - extent_z - absf(point.z - row)))
	return margin


static func surface_below(pose: Transform3D) -> float:
	# Finish lifting while the entire footprint is still inside a recess.
	return lerpf(TABLE_Y, BOARD_Y, smoothstep(0.0, RIM_APPROACH, socket_margin(pose)))


static func above_board(pose: Transform3D) -> Transform3D:
	# The mesh origin is on its face, not at the middle of its thickness.
	var bottom := center(pose).y - support(pose, Vector3.UP)
	pose.origin.y += maxf(0.0, surface_below(pose) + FLOOR_GAP - bottom)
	return pose


static func idle_ceiling(home: Transform3D, id: String) -> float:
	var airborne := CardTable.flies(id)
	id = _motion_id(id)
	if airborne:
		return home.origin.y + 0.031 + HALF_WIDTH * sin(0.018)
	if id == "lost_soul":
		return home.origin.y + 0.014
	if id in ["acolyte", "blind_monk", "confessor", "bell_ringer"]:
		return home.origin.y + 0.0016
	return home.origin.y


static func attacker(home: Transform3D, target: Vector3, step: CardTable.Step, time: float) -> Transform3D:
	var pose := home
	var amount := envelope(step, time)
	var delta := target - home.origin
	delta.y = 0.0
	var direction := delta.normalized()
	if CardTable.flies(step.card_id):
		if step.direct:
			pose.origin += delta * amount
		pose.origin.y += sqrt(amount) * 0.18
		pose.basis = pose.basis * Basis(Vector3.FORWARD, direction.x * amount * 0.22)
		if not step.direct:
			pose.basis = pose.basis * Basis(Vector3.RIGHT, direction.z * amount * 0.10)
	elif CardTable.has_seal(step.card_id, "dead_choir"):
		pose.origin.y += sin(time * 29.0) * amount * 0.0015
	elif CardTable.has_seal(step.card_id, "stone_guardian"):
		pose.origin += direction * amount * 0.09
		pose.basis = pose.basis * Basis(Vector3.RIGHT, direction.z * amount * 0.06)
	elif CardTable.has_seal(step.card_id, "executioner"):
		pose.origin += direction * amount * 0.14
		pose.origin.y += sin(amount * PI) * 0.055
		pose.basis = pose.basis * Basis(Vector3.RIGHT, direction.z * amount * 0.32)
	elif CardTable.has_seal(step.card_id, "faceless"):
		pose.origin += direction * amount * 0.15
	else:
		pose.origin += direction * amount * (0.15 if CardTable.has_seal(step.card_id, "possessed") else 0.11)
		pose.origin.y += sin(amount * PI) * 0.028
	if step.retaliation > 0 and time >= impact_at(step):
		var recoil := sin(PI * clampf((time - impact_at(step)) / 0.28, 0.0, 1.0))
		pose.origin -= direction * recoil * 0.02
	if not CardTable.flies(step.card_id) and not CardTable.has_seal(step.card_id, "dead_choir"):
		pose.origin.y += smoothstep(0.0, 0.08, amount) * (TABLE_Y - BOARD_Y + 0.0016)
	return above_board(pose)


static func defender(home: Transform3D, step: CardTable.Step, time: float) -> Transform3D:
	var pose := home
	if not step.direct and CardTable.flies(step.card_id):
		var direction := -1.0 if step.enemy else 1.0
		pose.basis = pose.basis * Basis(Vector3.RIGHT, direction * envelope(step, time) * 0.12)
	if time >= impact_at(step):
		var recoil := sin(PI * clampf((time - impact_at(step)) / 0.28, 0.0, 1.0))
		pose.origin.z += (1.0 if step.enemy else -1.0) * recoil * 0.025
	return above_board(pose)


static func hit_poses(home: Transform3D, target: Transform3D, step: CardTable.Step,
		time: float) -> Array[Transform3D]:
	var attack := attacker(home, target.origin, step, time)
	var defense := defender(target, step, time)
	if not step.direct:
		var axis := Vector3.BACK if target.origin.z > home.origin.z else Vector3.FORWARD
		if CardTable.flies(step.card_id):
			var amount := envelope(step, time)
			var start := center(home)
			var end := center(target)
			var middle := (start.z + end.z) * 0.5
			var attack_center := center(attack)
			var defense_center := center(defense)
			attack_center.z = lerpf(start.z,
					middle - axis.z * (support(attack, axis) + CONTACT_GAP * 0.5), amount)
			defense_center.z = lerpf(defense_center.z,
					middle + axis.z * (support(defense, axis) + CONTACT_GAP * 0.5), amount)
			attack_center.y = lerpf(start.y, INTERCEPT_Y, sqrt(amount))
			defense_center.y = lerpf(end.y, INTERCEPT_Y, sqrt(amount))
			attack.origin = attack_center + attack.basis.y * THICKNESS * 0.5
			defense.origin = defense_center + defense.basis.y * THICKNESS * 0.5
		else:
			# A separating row axis remains valid even when pitch changes a card's footprint.
			var gap := (center(defense) - center(attack)).dot(axis) \
					- support(attack, axis) - support(defense, axis)
			attack.origin -= axis * maxf(0.0, CONTACT_GAP - gap)
	return [above_board(attack), above_board(defense)]


static func bridge(start: Transform3D, home: Transform3D, progress: float,
		clearance: float, hump: float = 0.0) -> Transform3D:
	var traverse := smoothstep(0.22, 0.78, progress)
	var pose := start.interpolate_with(home, traverse)
	var high := maxf(start.origin.y, home.origin.y)
	high = maxf(high, clearance + THICKNESS + CONTACT_GAP + FLOOR_GAP)
	var lift := smoothstep(0.0, 0.22, progress) * (1.0 - smoothstep(0.78, 1.0, progress))
	pose.origin.y = lerpf(pose.origin.y, high, lift)
	pose.origin.y += sin(traverse * PI) * hump
	return above_board(pose)


static func ghost(home: Transform3D, target: Vector3, ceiling: float,
		step: CardTable.Step, time: float) -> Transform3D:
	var amount := envelope(step, time)
	var pose := home
	target.y = maxf(target.y, ceiling) + 0.012
	pose.origin = home.origin.lerp(target, amount) + Vector3(0, sin(amount * PI) * 0.035, 0)
	return above_board(pose)


static func evolve(home: Transform3D, time: float) -> Transform3D:
	var pose := home
	var cocoon := sin(PI * clampf(time / 0.92, 0.0, 1.0))
	pose.basis = pose.basis.scaled(Vector3(1.0 - cocoon * 0.12, 1.0, 1.0 - cocoon * 0.08))
	pose.origin.y += cocoon * 0.014
	return above_board(pose)


static func ghost_shader() -> Shader:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D illustration : source_color, filter_linear_mipmap_anisotropic;
uniform float opacity = 0.0;
void fragment() {
	vec3 plate = texture(illustration, UV).rgb;
	float ink = 1.0 - smoothstep(0.04, 0.18, dot(plate, vec3(0.2126, 0.7152, 0.0722)));
	float body = smoothstep(0.22, 0.25, UV.y) * (1.0 - smoothstep(0.77, 0.79, UV.y));
	body *= smoothstep(0.10, 0.13, UV.x) * (1.0 - smoothstep(0.87, 0.90, UV.x));
	ALBEDO = vec3(0.025, 0.020, 0.018);
	ALPHA = ink * body * opacity;
}
"""
	return shader
