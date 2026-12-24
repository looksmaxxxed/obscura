extends RefCounted

const Sculpt := preload("res://scripts/opponents_sculpt.gd")
const M := preload("res://scripts/opponents_materials.gd")
const HOOD_RIM := [
	Vector3(0, 0.145, 0.182), Vector3(0.087, 0.132, 0.178),
	Vector3(0.144, 0.080, 0.158), Vector3(0.161, -0.035, 0.130),
	Vector3(0.140, -0.163, 0.126), Vector3(0.080, -0.233, 0.130),
	Vector3(0, -0.257, 0.132), Vector3(-0.080, -0.233, 0.130),
	Vector3(-0.150, -0.154, 0.115), Vector3(-0.173, -0.030, 0.135),
	Vector3(-0.151, 0.080, 0.170), Vector3(-0.079, 0.126, 0.184),
]


static func build(parent: Node3D, materials: Array[Material], home: Vector3, cantor: bool) -> void:
	var s := Sculpt.new(materials, home)
	if cantor:
		_cantor(s, home)
	else:
		_sexton(s, home)
	s.finish(parent, "ForesterAsymmetricBranchingAntlersAndVotiveBindings" if cantor else "HeavyGreasedGravediggersHood")


static func _cantor(s: Sculpt, home: Vector3) -> void:
	for side: float in [-1, 1]:
		# Unequal beams spread sideways, leaving the skull and each tine readable.
		var beam: Array[Vector3] = [
			home + Vector3(side * 0.092, 0.156, -0.035),
			home + Vector3(side * 0.205, 0.255, -0.10),
			home + Vector3(side * 0.39, 0.33 if side < 0 else 0.295, -0.145),
			home + Vector3(side * 0.58, 0.38 if side < 0 else 0.32, -0.10),
			home + Vector3(side * 0.73, 0.52 if side < 0 else 0.43, -0.025)]
		s.facet_chain(beam, [0.036, 0.032, 0.025, 0.015, 0.0007], M.ANTLER, 7, 0.85)
		for tine in 3:
			var root := beam[tine + 1]
			var height := (0.22 - tine * 0.035) if side < 0 else (0.18 + (2 - tine) * 0.035)
			var bend := -side * (0.035 + tine * 0.009)
			var tip := root + Vector3(bend + side * 0.035, height, 0.03 + tine * 0.012)
			var branch: Array[Vector3] = [root, root + Vector3(bend, height * 0.58, -0.025),
					tip - Vector3(side * 0.012, 0.027, 0.008), tip]
			s.facet_chain(branch,
					[0.021 - tine * 0.003, 0.013 - tine * 0.002, 0.005, 0.0005], M.ANTLER, 6, 0.87)
			if (side < 0 and tine != 1) or (side > 0 and tine == 1):
				var fork := branch[0].lerp(branch[1], 0.63)
				s.facet_chain([fork, fork + Vector3(side * 0.07, 0.05, 0.025),
						fork + Vector3(side * 0.12, 0.08, 0.055)],
						[0.010, 0.006, 0.0005], M.ANTLER, 5)
		var brow := beam[0].lerp(beam[1], 0.40)
		s.facet_chain([brow, brow + Vector3(-side * 0.025, 0.05, 0.11),
				brow + Vector3(-side * 0.015, 0.14, 0.17)],
				[0.019, 0.012, 0.0005], M.ANTLER, 6)
		for binding in 4:
			var p := beam[0].lerp(beam[1], 0.13 + binding * 0.11)
			s.hoop(p, (beam[1] - beam[0]).normalized(), 0.037, 0.034, 0.003, M.BARK, 12)
		var charm := beam[2] + Vector3(side * 0.015, -0.14, 0.02)
		s.curve([beam[2], charm, charm + Vector3(side * 0.01, -0.07, 0)],
				[0.0025, 0.002, 0.0015], M.BARK, 7)
		s.facet_chain([charm, charm + Vector3(-side * 0.009, -0.043, 0.005),
				charm + Vector3(side * 0.003, -0.067, 0.014)],
				[0.012, 0.008, 0.0005], M.BONE, 5)


static func _hood_point(t: float, edge: float) -> Vector3:
	var index := floori(edge)
	var a: Vector3 = HOOD_RIM[posmod(index, HOOD_RIM.size())]
	var b: Vector3 = HOOD_RIM[posmod(index + 1, HOOD_RIM.size())]
	var rim := a.lerp(b, edge - index)
	var swell := sin(PI * t)
	var crown := maxf(0.0, (rim.y - 0.07) / 0.075) \
			* maxf(0.0, 1.0 - absf(rim.x) / 0.12) * 0.055 * swell
	var point := Vector3(rim.x * (1.0 + 0.26 * swell) - 0.035 * t,
			rim.y * (1.0 + 0.16 * swell) + 0.045 * t + 0.034 * swell + crown,
			rim.z - 0.40 * t)
	# The lower cowl folds forward over the coat, rather than continuing through it.
	var lower := 1.0 - smoothstep(-0.20, -0.06, rim.y)
	point.y += lower * (0.020 + 0.060 * t)
	point.z = lerpf(point.z, maxf(point.z, -0.025), lower * smoothstep(0.15, 0.65, t))
	return point


static func _sexton(s: Sculpt, home: Vector3) -> void:
	var shell: Array[PackedVector3Array] = []
	var rim: Array[Vector3] = []
	for row in 5:
		var ring := PackedVector3Array()
		for step in HOOD_RIM.size():
			ring.append(home + _hood_point(float(row) / 4.0, float(step)))
			if row == 0:
				rim.append(ring[-1])
		shell.append(ring)
	for row in shell.size() - 1:
		for step in HOOD_RIM.size():
			var next := (step + 1) % HOOD_RIM.size()
			s.quad(shell[row][step], shell[row][next],
					shell[row + 1][next], shell[row + 1][step], M.HOOD, false)
	var back := home + Vector3(-0.035, -0.025, -0.250)
	for step in HOOD_RIM.size():
		var next := (step + 1) % HOOD_RIM.size()
		s.triangle(back, shell[-1][step], shell[-1][next], M.HOOD, false)
		var a := rim[step]
		var b := rim[next]
		var inner_a := home + (a - home) * Vector3(0.91, 0.93, 1) - Vector3(0, 0, 0.060)
		var inner_b := home + (b - home) * Vector3(0.91, 0.93, 1) - Vector3(0, 0, 0.060)
		s.quad(b, a, inner_a, inner_b, M.HOOD, false)
	rim.append(rim[0])
	var widths: Array[float] = []
	for point in rim:
		widths.append(0.017 + 0.006 * smoothstep(0.0, 0.10, point.y - home.y))
	s.facet_chain(rim, widths, M.HOOD, 6, 0.72)
	for edge: float in [0.0, 1.6, 3.2, 8.8, 10.4]:
		var seam: Array[Vector3] = []
		for step in 5:
			seam.append(home + _hood_point(step / 4.0, edge) + Vector3(0, 0.004, 0.004))
		s.facet_chain(seam, _widths(seam.size(), 0.0025), M.LEATHER, 5)
		for stitch in 8:
			var t := 0.04 + stitch * 0.105
			var a := home + _hood_point(t, edge - 0.09) + Vector3(0, 0.005, 0.005)
			var b := home + _hood_point(t + 0.016, edge + 0.09) + Vector3(0, 0.005, 0.005)
			s.facet_chain([a, a.lerp(b, 0.5) + Vector3(0, 0.003, 0.003), b],
					[0.0018, 0.0023, 0.0018], M.BONE, 5)


static func _widths(count: int, radius: float) -> Array[float]:
	var result: Array[float] = []
	result.resize(count)
	result.fill(radius)
	return result
