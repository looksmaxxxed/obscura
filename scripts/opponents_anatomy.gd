extends RefCounted

const Sculpt := preload("res://scripts/opponents_sculpt.gd")
const M := preload("res://scripts/opponents_materials.gd")
const SEXTON_SECTIONS := [
	Vector2(0.170, 0.075), Vector2(0.132, 0.110), Vector2(0.084, 0.125),
	Vector2(0.059, 0.129), Vector2(0.034, 0.132), Vector2(0.008, 0.130),
	Vector2(-0.030, 0.122), Vector2(-0.061, 0.112), Vector2(-0.085, 0.105),
	Vector2(-0.105, 0.099), Vector2(-0.135, 0.082), Vector2(-0.158, 0.060), Vector2(-0.172, 0.040),
]


static func head(parent: Node3D, jaw_parent: Node3D, materials: Array[Material],
		home: Vector3, jaw_home: Vector3, cantor: bool) -> void:
	if cantor:
		_stag_head(parent, jaw_parent, materials, home, jaw_home)
		return
	var s := Sculpt.new(materials, home)
	_sexton_shell(s, home, false)
	_sexton_eyes(s, home)
	_sexton_fixings(s, home)
	var jaw := Sculpt.new(materials, jaw_home)
	_sexton_mouth(s, jaw, home)
	s.finish(parent, "CastFaceLidsSocketsAndFixings")
	jaw.finish(jaw_parent, "LowerJawTeethAndTongue")


static func _sexton_width(y: float) -> float:
	for step in SEXTON_SECTIONS.size() - 1:
		var a: Vector2 = SEXTON_SECTIONS[step]
		var b: Vector2 = SEXTON_SECTIONS[step + 1]
		if y >= b.x:
			return lerpf(a.y, b.y, clampf((a.x - y) / (a.x - b.x), 0, 1))
	var last: Vector2 = SEXTON_SECTIONS[-1]
	return last.y


static func _sexton_depth(x: float, y: float) -> float:
	var u := clampf(x / _sexton_width(y), -1.0, 1.0)
	var z := 0.022 + 0.070 * sqrt(maxf(0, 1.0 - u * u))
	z += 0.042 * _gauss(x, 0.021) * _gauss(y + 0.004, 0.055)
	z += 0.018 * _gauss(x, 0.026) * _gauss(y + 0.028, 0.020)
	z += 0.020 * _gauss(absf(x) - 0.087, 0.029) * _gauss(y + 0.022, 0.033)
	z -= 0.016 * _gauss(absf(x) - 0.064, 0.031) * _gauss(y - 0.043, 0.023)
	z += 0.012 * _gauss(absf(x) - 0.064, 0.043) * _gauss(y - 0.075, 0.016)
	z -= 0.013 * _gauss(absf(x) - 0.076, 0.027) * _gauss(y + 0.061, 0.026)
	z += 0.007 * _gauss(x, 0.046) * _gauss(y + 0.083, 0.017)
	z += 0.015 * _gauss(x, 0.040) * _gauss(y + 0.128, 0.040)
	return z


static func _gauss(value: float, width: float) -> float:
	return exp(-pow(value / width, 2.0))


static func _sexton_shell(s: Sculpt, home: Vector3, lower: bool) -> void:
	var levels: Array[float] = []
	levels.assign([-0.078, -0.105, -0.135, -0.158, -0.172] if lower else
			[0.170, 0.132, 0.084, 0.059, 0.034, 0.008, -0.030, -0.061, -0.085])
	var columns: Array[float] = [0.0, 0.020, 0.025, 0.053, 0.082, 0.110]
	var rows: Array[PackedVector3Array] = []
	for row in levels.size():
		var level := levels[row]
		var width := _sexton_width(-0.085 if lower and row == 0 else level)
		var scale_x := minf(1.0, width / 0.118)
		var ring := PackedVector3Array()
		for col in 13:
			var index := absi(col - 6)
			var x := width if index == 6 else columns[index] * scale_x
			x *= -1.0 if col < 6 else 1.0
			var y := level
			if not lower and row == levels.size() - 1:
				y = _sexton_lip(x) + 0.003 if absf(x) < 0.058 else -0.093
			elif lower and row == 0:
				y = _sexton_lip(x) - 0.003 if absf(x) < 0.058 else -0.077
			var z := _sexton_depth(x, y)
			if lower and row == 0 and absf(x) >= 0.058:
				z -= 0.006
			ring.append(home + Vector3(x, y, z))
		for back in [Vector3(0.94, 0, -0.065), Vector3(0.55, 0, -0.110),
				Vector3(0, 0, -0.125), Vector3(-0.55, 0, -0.110), Vector3(-0.94, 0, -0.065)]:
			ring.append(home + Vector3(back.x * width, level, back.z))
		rows.append(ring)
	for row in rows.size() - 1:
		for edge in rows[row].size():
			# The two exact rectangular boundaries are filled by the orbital patches.
			if not lower and row >= 2 and row < 5 and edge in [1, 2, 3, 8, 9, 10]:
				continue
			var next := (edge + 1) % rows[row].size()
			s.quad(rows[row][edge], rows[row + 1][edge],
					rows[row + 1][next], rows[row][next], M.SKIN)
	for edge in rows[0].size():
		var next := (edge + 1) % rows[0].size()
		s.triangle(home + Vector3(0, levels[0], -0.025), rows[0][edge], rows[0][next], M.SKIN)
		s.triangle(home + Vector3(0, levels[-1], -0.025), rows[-1][next], rows[-1][edge], M.SKIN)


static func _sexton_eyes(s: Sculpt, home: Vector3) -> void:
	var rectangle: Array[Vector2] = [Vector2(0.025, 0.084), Vector2(0.053, 0.084),
			Vector2(0.082, 0.084), Vector2(0.110, 0.084), Vector2(0.110, 0.059),
			Vector2(0.110, 0.034), Vector2(0.110, 0.008), Vector2(0.082, 0.008),
			Vector2(0.053, 0.008), Vector2(0.025, 0.008), Vector2(0.025, 0.034), Vector2(0.025, 0.059)]
	var contour: Array[Vector2] = [Vector2(0.034, 0.046), Vector2(0.044, 0.058),
			Vector2(0.060, 0.063), Vector2(0.079, 0.063), Vector2(0.093, 0.055),
			Vector2(0.097, 0.043), Vector2(0.090, 0.031), Vector2(0.076, 0.026),
			Vector2(0.058, 0.027), Vector2(0.044, 0.030), Vector2(0.035, 0.035), Vector2(0.032, 0.040)]
	for side: float in [-1, 1]:
		var outer: Array[Vector3] = []
		var opening: Array[Vector3] = []
		for point in rectangle:
			outer.append(home + Vector3(side * point.x, point.y, _sexton_depth(point.x, point.y)))
		for point in contour:
			opening.append(home + Vector3(side * point.x, point.y, _sexton_depth(point.x, point.y) - 0.004))
		s.socket(outer, opening, M.SKIN, 0.018, M.DARK, true)
		var lid: Array[Vector3] = []
		var eye_z := 0.0
		for point in opening:
			lid.append(point + Vector3(0, 0, 0.001))
			eye_z += point.z
		eye_z = eye_z / opening.size() - 0.010
		lid.append(lid[0])
		s.tube(lid, _radii(lid.size(), 0.0018), M.EYE, 6, 1.0, 0.0, false)
		var eye := Vector3(home.x + side * 0.064, home.y + 0.043, eye_z)
		s.ellipsoid(eye, Vector3(0.013, 0.006, 0.005), M.EYE, 12, 4)
		s.ellipsoid(eye + Vector3(0, 0, 0.004), Vector3(0.003, 0.004, 0.0015), M.PUPIL, 8, 4)
		s.ellipsoid(eye + Vector3(-side * 0.003, 0.0015, 0.005),
				Vector3(0.0010, 0.0012, 0.0007), M.PAPER, 8, 3)
		var nostril := Vector3(side * 0.012, -0.034, _sexton_depth(0.012, -0.034) + 0.0007)
		s.ellipsoid(home + nostril, Vector3(0.003, 0.0016, 0.001), M.DARK, 8, 3)


static func _sexton_lip(x: float) -> float:
	return -0.084 + x * 0.065


static func _sexton_mouth(s: Sculpt, jaw: Sculpt, home: Vector3) -> void:
	_sexton_shell(jaw, home, true)
	var upper: Array[Vector3] = []
	var lower: Array[Vector3] = []
	for step in 7:
		var x := lerpf(-0.052, 0.052, float(step) / 6.0)
		var y := _sexton_lip(x)
		var z := _sexton_depth(x, y) + 0.001
		upper.append(home + Vector3(x, y + 0.0017, z))
		lower.append(home + Vector3(x, y - 0.0017, z))
	for step in upper.size() - 1:
		s.quad(upper[step] - Vector3(0, 0, 0.002), lower[step] - Vector3(0, 0, 0.002),
				lower[step + 1] - Vector3(0, 0, 0.002),
				upper[step + 1] - Vector3(0, 0, 0.002), M.DARK, false)
	s.tube(upper, _radii(upper.size(), 0.0015), M.SKIN, 6)
	jaw.tube(lower, _radii(lower.size(), 0.0015), M.SKIN, 6)


static func _sexton_fixings(s: Sculpt, home: Vector3) -> void:
	for x in [-0.041, -0.015, 0.014, 0.039]:
		var y := _sexton_lip(x)
		var z := _sexton_depth(x, y)
		s.facet_chain([home + Vector3(x - 0.002, y + 0.010, z + 0.002),
				home + Vector3(x - 0.002, y + 0.006, z + 0.008),
				home + Vector3(x + 0.002, y - 0.006, z + 0.008),
				home + Vector3(x + 0.002, y - 0.010, z + 0.002)],
				[0.0020, 0.0026, 0.0026, 0.0020], M.IRON, 5)
	for stitch in 3:
		var x := -0.102 + stitch * 0.008
		var y := -0.026 - stitch * 0.016
		s.facet_chain([home + Vector3(x - 0.006, y - 0.004,
				_sexton_depth(x - 0.006, y - 0.004) + 0.001),
				home + Vector3(x + 0.006, y + 0.004,
				_sexton_depth(x + 0.006, y + 0.004) + 0.001)], [0.0011, 0.0011], M.IRON, 5)


static func _stag_head(parent: Node3D, jaw_parent: Node3D, materials: Array[Material],
		home: Vector3, jaw_home: Vector3) -> void:
	var s := Sculpt.new(materials, home)
	s.faceted_loft([
		Vector4(home.x, home.y - 0.015, home.z - 0.045, 0.080),
		Vector4(home.x, home.y + 0.100, home.z - 0.045, 0.122),
		Vector4(home.x, home.y + 0.185, home.z - 0.040, 0.090),
		Vector4(home.x, home.y + 0.213, home.z - 0.025, 0.045),
	], [0.065, 0.074, 0.060, 0.030], M.BONE, 10)
	for side: float in [-1, 1]:
		var outer := _points(home, side, [
			Vector3(0.014, 0.120, 0.176), Vector3(0.115, 0.181, 0.045),
			Vector3(0.155, 0.094, 0.015), Vector3(0.130, -0.020, 0.080),
			Vector3(0.033, -0.015, 0.192)])
		var opening := _points(home, side, [
			Vector3(0.040, 0.073, 0.164), Vector3(0.115, 0.131, 0.098),
			Vector3(0.134, 0.099, 0.090), Vector3(0.115, 0.035, 0.120),
			Vector3(0.071, 0.018, 0.155)])
		var rim: Array[Vector3] = []
		var cut: Array[Vector3] = []
		for corner in opening.size():
			var previous := posmod(corner - 1, opening.size())
			var next := (corner + 1) % opening.size()
			rim.append(outer[corner])
			rim.append(outer[corner].lerp(outer[next], 0.5))
			cut.append(opening[corner].lerp(opening[previous], 0.16))
			cut.append(opening[corner].lerp(opening[next], 0.16))
		s.socket(rim, cut, M.BONE, 0.047, M.DARK)
		var eye := home + Vector3(side * 0.093, 0.068, 0.085)
		s.ellipsoid(eye, Vector3(0.0036, 0.0045, 0.0025), M.EMBER, 8, 4)
		_patch(s, home, side, [Vector3(0.090, 0.185, 0.020),
				Vector3(0.115, 0.181, 0.045), Vector3(0.014, 0.120, 0.176),
				Vector3(0, 0.140, 0.199), Vector3(0, 0.213, 0.065)], M.MASK)
		# A central keel and narrow nasal plates replace the old inflated face.
		_patch(s, home, side, [Vector3(0, 0.140, 0.199), Vector3(0.014, 0.120, 0.176),
				Vector3(0.033, -0.015, 0.192), Vector3(0.027, -0.160, 0.250),
				Vector3(0, -0.185, 0.285), Vector3(0, -0.025, 0.246)], M.MASK)
		_patch(s, home, side, [Vector3(0.033, -0.015, 0.192),
				Vector3(0.130, -0.020, 0.080), Vector3(0.106, -0.040, 0.115),
				Vector3(0.038, -0.120, 0.227), Vector3(0.027, -0.160, 0.250)], M.BONE)
		# The zygomatic arch spans an empty cheek; there is no backing face here.
		s.facet_chain(_points(home, side, [Vector3(0.130, -0.020, 0.080),
				Vector3(0.116, -0.097, 0.100), Vector3(0.056, -0.187, 0.223),
				Vector3(0.044, -0.272, 0.254)]),
				[0.014, 0.011, 0.008, 0.006], M.BONE, 5, 0.70)
	# One cavity across the midline, with no doubled sagittal wall.
	var nasal := _points(home, 1, [Vector3(0, -0.185, 0.285),
			Vector3(0.027, -0.160, 0.250), Vector3(0.043, -0.237, 0.254),
			Vector3(0.032, -0.296, 0.266), Vector3(0, -0.309, 0.269),
			Vector3(-0.032, -0.296, 0.266), Vector3(-0.043, -0.237, 0.254),
			Vector3(-0.027, -0.160, 0.250)])
	var aperture := _points(home, 1, [Vector3(0, -0.202, 0.279),
			Vector3(0.016, -0.200, 0.266), Vector3(0.024, -0.242, 0.266),
			Vector3(0.016, -0.283, 0.274), Vector3(0, -0.295, 0.279),
			Vector3(-0.016, -0.283, 0.274), Vector3(-0.024, -0.242, 0.266),
			Vector3(-0.016, -0.200, 0.266)])
	s.socket(nasal, aperture, M.BONE, 0.024, M.DARK)
	s.facet_chain([home + Vector3(0.004, 0.194, 0.108),
			home + Vector3(-0.013, 0.162, 0.163), home + Vector3(-0.008, 0.142, 0.190),
			home + Vector3(-0.025, 0.122, 0.180)], [0.0012, 0.001, 0.0008, 0.0004], M.BARK, 4)
	s.finish(parent, "ForesterLongDeerSkullOpenOrbitsAndNasalCavity")
	var jaw := Sculpt.new(materials, jaw_home)
	for side: float in [-1, 1]:
		jaw.facet_chain(_points(home, side, [Vector3(0.105, -0.014, 0.005),
				Vector3(0.100, -0.138, 0.041), Vector3(0.054, -0.284, 0.204),
				Vector3(0.025, -0.325, 0.262), Vector3(0, -0.327, 0.266)]),
				[0.016, 0.015, 0.010, 0.008, 0.007], M.BONE, 6, 0.70)
		for tooth in 5:
			var t := tooth / 4.0
			var p := home + Vector3(side * lerpf(0.071, 0.031, t), lerpf(-0.245, -0.313, t),
					lerpf(0.154, 0.249, t))
			jaw.facet_chain([p - Vector3(0, 0.007, 0), p + Vector3(0, 0.008, 0.005)],
					[0.007, 0.004], M.MASK, 5, 0.75)
	jaw.finish(jaw_parent, "ForesterExposedMandibleAndWornTeeth")


static func _points(home: Vector3, side: float, points: Array[Vector3]) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for point in points:
		result.append(home + Vector3(point.x * side, point.y, point.z))
	return result


static func _patch(s: Sculpt, home: Vector3, side: float,
		points: Array[Vector3], material: int) -> void:
	var vertices := _points(home, side, points)
	for step in range(1, vertices.size() - 1):
		if side > 0:
			s.triangle(vertices[0], vertices[step + 1], vertices[step], material, false)
		else:
			s.triangle(vertices[0], vertices[step], vertices[step + 1], material, false)


static func hand(s: Sculpt, home: Vector3, side: float, heavy: bool) -> void:
	if heavy:
		_digger_hand(s, home, side)
		return
	var width := 0.047
	s.ellipsoid(home, Vector3(width, 0.018, 0.073), M.SKIN, 28, 14)
	for finger in 4:
		var x := home.x + (finger - 1.5) * width * 0.45
		var length := 0.171 - absf(finger - 1.0) * 0.020
		var points: Array[Vector3] = [Vector3(x, home.y + 0.006, home.z + 0.043),
				Vector3(x - side * 0.007, home.y + 0.008, home.z + length * 0.75),
				Vector3(x - side * 0.013, 0.797, home.z + length),
				Vector3(x - side * 0.014, 0.785, home.z + length + 0.015)]
		_finger(s, points, 0.0078, Vector3.UP)
		for joint in [points[1], points[2]]:
			s.ellipsoid(joint + Vector3(0, 0.004, 0),
					Vector3(0.009, 0.008, 0.012), M.BONE, 14, 8)
		s.curve([home + Vector3((x - home.x) * 0.45, 0.023, -0.034),
				home + Vector3(x - home.x, 0.026, 0.019), points[0] + Vector3(0, 0.010, 0)],
				[0.0015, 0.0018, 0.0013], M.BONE, 6)
	var thumb: Array[Vector3] = [home + Vector3(-side * width * 0.65, 0.014, -0.009),
			home + Vector3(-side * (width + 0.018), 0.007, 0.025),
			home + Vector3(-side * (width + 0.024), -0.004, 0.053),
			home + Vector3(-side * (width + 0.013), -0.014, 0.065)]
	_finger(s, thumb, 0.012, Vector3.UP)


static func _digger_hand(s: Sculpt, home: Vector3, side: float) -> void:
	s.ellipsoid(home + Vector3(-side * 0.005, 0.001, -0.005),
			Vector3(0.078, 0.033, 0.069), M.SKIN, 32, 16)
	for finger in 4:
		var x := home.x + (finger - 1.5) * 0.032
		var length := 0.126 - absf(finger - 1.0) * 0.014
		if side < 0 and finger >= 2:
			length *= 0.76
		var points: Array[Vector3] = [Vector3(x, home.y + 0.004, home.z + 0.039),
				Vector3(x + side * 0.002, home.y + 0.020, home.z + length * 0.60),
				Vector3(x - side * 0.012, 0.812 if finger < 2 else 0.802, home.z + length * 0.89),
				Vector3(x - side * 0.024, 0.785, home.z + length + 0.010)]
		_finger(s, points, 0.015 - finger * 0.0012, Vector3.UP)
		var tendon := home + Vector3((x - home.x) * 0.68, 0.030, -0.008)
		s.curve([tendon, points[0] + Vector3(0, 0.015, -0.015), points[1] + Vector3(0, 0.006, 0)],
				[0.003, 0.004, 0.002], M.SKIN, 8)
	_finger(s, [home + Vector3(-side * 0.055, 0.012, -0.018),
			home + Vector3(-side * 0.090, 0.024, 0.012),
			home + Vector3(-side * 0.103, -0.018, 0.042),
			home + Vector3(-side * 0.082, -0.035, 0.054)], 0.019, Vector3.UP)
	s.curve([home + Vector3(-0.040, 0.020, -0.016), home + Vector3(0, 0.032, 0.009),
			home + Vector3(0.034, 0.024, 0.036)], [0.0018, 0.0025, 0.0015], M.LEATHER, 7)
	for stitch in 3:
		var p := home + Vector3(-0.024 + stitch * 0.019, 0.031, stitch * 0.012)
		s.tube([p + Vector3(-0.003, -0.002, -0.005), p + Vector3(0.003, 0.001, 0.005)],
				[0.0011, 0.0011], M.IRON, 6)


static func _finger(s: Sculpt, points: Array[Vector3], radius: float, back: Vector3) -> void:
	s.curve(points, [radius, radius * 0.87, radius * 0.70, radius * 0.48], M.SKIN, 12, 5)
	for joint in range(1, 3):
		var r := radius * (0.99 if joint == 1 else 0.78)
		s.ellipsoid(points[joint], Vector3(r, r, r), M.SKIN, 16, 10)
		var crease := points[joint] + back * r * 0.85
		s.curve([crease + Vector3(-r * 0.65, 0, 0), crease + back * 0.0006,
				crease + Vector3(r * 0.65, -0.001, 0)], [0.0008, 0.001, 0.0008], M.LEATHER, 6, 3)
	var tangent := (points[-1] - points[-2]).normalized()
	var normal := back if absf(tangent.dot(back)) < 0.90 else Vector3.BACK
	normal = (normal - tangent * normal.dot(tangent)).normalized()
	var across := tangent.cross(normal).normalized()
	var a := points[-2].lerp(points[-1], 0.30) + normal * radius * 0.62
	var b := points[-2].lerp(points[-1], 0.90) + normal * radius * 0.40
	s.quad(a - across * radius * 0.60, a + across * radius * 0.60,
			b + across * radius * 0.35, b - across * radius * 0.35, M.NAIL, false)


static func _radii(count: int, radius: float) -> Array[float]:
	var result: Array[float] = []
	result.resize(count)
	result.fill(radius)
	return result
