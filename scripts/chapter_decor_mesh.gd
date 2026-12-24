extends RefCounted

const Sculpt := preload("res://scripts/opponents_sculpt.gd")


static func box(s: Sculpt, center: Vector3, size: Vector3, material: int, bevel := 0.015) -> void:
	var edge := minf(bevel, minf(size.x, minf(size.y, size.z)) * 0.22)
	var rings: Array[PackedVector3Array] = []
	for row in 4:
		var inset := edge if row == 0 or row == 3 else 0.0
		var x := size.x * 0.5 - inset
		var z := size.z * 0.5 - inset
		var cut := minf(x, z) * 0.18
		var y: float = [-size.y * 0.5, -size.y * 0.5 + edge, size.y * 0.5 - edge, size.y * 0.5][row]
		var ring := PackedVector3Array()
		for p in [Vector2(-x, -z + cut), Vector2(-x + cut, -z), Vector2(x - cut, -z),
				Vector2(x, -z + cut), Vector2(x, z - cut), Vector2(x - cut, z),
				Vector2(-x + cut, z), Vector2(-x, z - cut)]:
			ring.append(center + Vector3(p.x, y, p.y))
		rings.append(ring)
	for row in 3:
		for side in 8:
			var next := (side + 1) % 8
			s.quad(rings[row][side], rings[row + 1][side],
					rings[row + 1][next], rings[row][next], material, false)
	for side in 8:
		var next := (side + 1) % 8
		s.triangle(center + Vector3(0, size.y * 0.5, 0), rings[-1][next], rings[-1][side], material, false)
		s.triangle(center - Vector3(0, size.y * 0.5, 0), rings[0][side], rings[0][next], material, false)


static func bone(s: Sculpt, a: Vector3, b: Vector3, radius: float, material: int) -> void:
	s.curve([a, a.lerp(b, 0.48) + Vector3(0, radius, 0), b],
			[radius, radius * 0.61, radius * 0.92], material, 10, 4)
	for end in [a, b]:
		for side: float in [-1, 1]:
			s.ellipsoid(end + Vector3(side * radius * 0.65, 0, 0),
					Vector3(radius * 1.05, radius * 1.2, radius), material, 12, 8)


static func widths(count: int, radius: float) -> Array[float]:
	var result: Array[float] = []
	result.resize(count)
	result.fill(radius)
	return result


static func profile_prism(s: Sculpt, at: Vector3, outline: Array[Vector2],
		depth: float, material: int, pose: Basis = Basis.IDENTITY) -> void:
	# Convex XY profiles, with a real front, recess depth and flat side facets.
	var shape: Array[Vector2] = outline.duplicate()
	var area := 0.0
	for index in shape.size():
		area += shape[index].cross(shape[(index + 1) % shape.size()])
	if area < 0:
		shape.reverse()
	var front := at + pose * Vector3(0, 0, depth * 0.5)
	var back := at - pose * Vector3(0, 0, depth * 0.5)
	for index in shape.size():
		var a := pose * Vector3(shape[index].x, shape[index].y, 0)
		var b := pose * Vector3(shape[(index + 1) % shape.size()].x, shape[(index + 1) % shape.size()].y, 0)
		s.triangle(front, front + a, front + b, material, false)
		s.triangle(back, back + b, back + a, material, false)
		s.quad(back + a, back + b, front + b, front + a, material, false)


static func twisted_trunk(s: Sculpt, points: Array[Vector3], radii: Array[float],
		material: int, phase: float) -> void:
	var rings: Array[PackedVector3Array] = []
	for row in points.size():
		var ring := PackedVector3Array()
		for side in 8:
			var angle := TAU * float(side) / 8.0 + phase + row * 0.31
			ring.append(points[row] + Vector3(cos(angle), 0, sin(angle) * 0.72) * radii[row])
		rings.append(ring)
	for row in rings.size() - 1:
		for side in 8:
			var next := (side + 1) % 8
			s.quad(rings[row][side], rings[row + 1][side],
				rings[row + 1][next], rings[row][next], material, false)
	for side in 8:
		var next := (side + 1) % 8
		s.triangle(points[0], rings[0][side], rings[0][next], material, false)
		s.triangle(points[-1], rings[-1][next], rings[-1][side], material, false)


static func arc(s: Sculpt, center: Vector3, radii: Vector2, start: float,
		finish: float, thickness: float, material: int, steps: int = 24) -> void:
	var points: Array[Vector3] = []
	for step in steps + 1:
		var angle := lerpf(start, finish, float(step) / steps)
		points.append(center + Vector3(cos(angle) * radii.x, sin(angle) * radii.y, 0))
	s.tube(points, widths(points.size(), thickness), material, 6)


static func skull(s: Sculpt, at: Vector3, size: float, bone_material: int,
		dark_material: int, rotation: Vector3 = Vector3.ZERO) -> void:
	# at is the shelf contact, not a guessed head centre. A broken maxilla
	# replaces the upturned U-shaped jaw; each posed tooth is seated exactly.
	var pose := Basis.from_euler(rotation)
	var lengths: Array[float] = [0.009, 0.013, 0.008, 0.015, 0.010, 0.006]
	var teeth: Array[Vector3] = []
	var lowest := INF
	for tooth in 6:
		var center := Vector3((tooth - 2.5) * 0.011,
			-0.047 - lengths[tooth] * 0.4 + sin(tooth * 2.1) * 0.002,
			0.064 - absf(tooth - 2.5) * 0.0025)
		teeth.append(center)
		if tooth == 2:
			continue
		for x: float in [-0.0035, 0.0035]:
			for y: float in [-lengths[tooth], lengths[tooth]]:
				for z: float in [-0.0035, 0.0035]:
					lowest = minf(lowest, (pose * (center + Vector3(x, y, z))).y)
	var frame := Transform3D(pose.scaled(Vector3.ONE * size), at - Vector3(0, lowest * size, 0))
	var rings: Array[PackedVector3Array] = []
	for row in 4:
		var ring := PackedVector3Array()
		var y: float = [-0.030, 0.022, 0.070, 0.091][row]
		var width: float = [0.053, 0.074, 0.064, 0.036][row]
		var depth: float = [0.034, 0.057, 0.048, 0.026][row]
		for side in 8:
			var angle := TAU * float(side) / 8.0
			ring.append(frame * Vector3(cos(angle) * width, y, sin(angle) * depth))
		rings.append(ring)
	for row in 3:
		for side in 8:
			if row < 2 and side in [0, 1, 2, 3]:
				continue
			var next := (side + 1) % 8
			s.quad(rings[row][side], rings[row + 1][side],
				rings[row + 1][next], rings[row][next], bone_material, false)
	for side in 8:
		s.triangle(frame * Vector3(0, 0.096, 0),
			rings[-1][(side + 1) % 8], rings[-1][side], bone_material, false)
	s.quad(frame * Vector3(-0.055, 0.070, 0.036),
		frame * Vector3(-0.060, 0.040, 0.050),
		frame * Vector3(0.060, 0.040, 0.050),
		frame * Vector3(0.055, 0.070, 0.036), bone_material, false)
	var socket: Array[Vector2] = [Vector2(0.020, 0.002), Vector2(0.013, 0.018),
		Vector2(-0.009, 0.021), Vector2(-0.021, 0.008), Vector2(-0.022, -0.010),
		Vector2(-0.010, -0.021), Vector2(0.012, -0.018), Vector2(0.022, -0.006)]
	for side: float in [-1, 1]:
		var eye := Vector3(side * 0.030, 0.008 + side * 0.003, 0.058)
		for step in 8:
			var a := socket[step]
			var b := socket[(step + 1) % 8]
			var outer_a := eye + Vector3(a.x * 1.40, a.y * 1.45, -0.005)
			var outer_b := eye + Vector3(b.x * 1.40, b.y * 1.45, -0.005)
			var inner_a := eye + Vector3(a.x, a.y, 0.002)
			var inner_b := eye + Vector3(b.x, b.y, 0.002)
			var back_a := inner_a - Vector3(0, 0, 0.031)
			var back_b := inner_b - Vector3(0, 0, 0.031)
			s.quad(frame * outer_a, frame * outer_b,
				frame * inner_b, frame * inner_a, bone_material, false)
			s.quad(frame * inner_a, frame * inner_b,
				frame * back_b, frame * back_a, dark_material, false)
			s.triangle(frame * (eye - Vector3(0, 0, 0.034)),
				frame * back_a, frame * back_b, dark_material, false)
		var faces: Array[Vector3] = [
			Vector3(side * 0.074, 0.022, 0), Vector3(side * 0.061, 0.033, 0.050),
			Vector3(side * 0.064, -0.015, 0.035),
			Vector3(side * 0.064, -0.015, 0.035), Vector3(side * 0.018, -0.025, 0.062),
			Vector3(side * 0.045, -0.049, 0.057),
			Vector3(side * 0.008, 0.034, 0.065), Vector3(0, -0.016, 0.070),
			Vector3(side * 0.020, -0.020, 0.061)]
		for face in range(0, faces.size(), 3):
			var b := faces[face + (1 if side > 0 else 2)]
			var c := faces[face + (2 if side > 0 else 1)]
			s.triangle(frame * faces[face], frame * b, frame * c, bone_material, false)
	s.triangle(frame * Vector3(-0.012, -0.040, 0.064),
		frame * Vector3(0.012, -0.040, 0.064),
		frame * Vector3(0, -0.014, 0.066), dark_material, false)
	profile_prism(s, frame * Vector3(0, -0.045, 0.058),
		[Vector2(-0.040, 0.013), Vector2(0.037, 0.012), Vector2(0.033, -0.009),
		Vector2(0.010, -0.016), Vector2(-0.024, -0.013), Vector2(-0.037, -0.003)],
		0.018, bone_material, frame.basis)
	for tooth in 6:
		if tooth == 2:
			continue
		var h := lengths[tooth]
		profile_prism(s, frame * teeth[tooth], [Vector2(-0.0035, -h), Vector2(0.0035, -h),
			Vector2(0.0035, h), Vector2(-0.0035, h)], 0.007, bone_material, frame.basis)


static func ossuary_bone(s: Sculpt, a: Vector3, b: Vector3, radius: float,
		material: int) -> void:
	s.tube([a, a.lerp(b, 0.48) + Vector3(0, radius, 0), b],
		[radius, radius * 0.58, radius * 0.90], material, 6)
	for end in [a, b]:
		for side: float in [-1, 1]:
			s.ellipsoid(end + Vector3(side * radius * 0.65, 0, 0),
				Vector3(radius * 1.05, radius * 1.15, radius), material, 6, 3)
