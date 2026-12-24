extends RefCounted

const Sculpt := preload("res://scripts/opponents_sculpt.gd")
const Detail := preload("res://scripts/chapter_decor_mesh.gd")
enum { AMBER, CUT, BONE, MOSS, FUNGUS, WOOD, LICHEN, CORD }


static func build(parent: Node3D) -> void:
	var materials: Array[Material] = []
	for color: String in ["#a78446", "#22261b", "#c4b58b", "#465332",
			"#917044", "#413a28", "#788260", "#69583a"]:
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(color)
		material.roughness = 0.92
		materials.append(material)
	(materials[AMBER] as StandardMaterial3D).metallic = 0.12
	var s := Sculpt.new(materials, Vector3.ZERO)
	_root_carvings(s)
	_slot_finishes(s)
	# Crests occupy the exposed rails rather than hidden socket centres.
	# The far face sits between intent cards; the near antlers clear both rows.
	_horned_skull(s, Vector2(0, -0.72), 0.68)
	_horned_skull(s, Vector2(-0.02, 0.485), 1.0)
	_side_offerings(s)
	s.finish(parent, "RootCarvingsHornedSkullAndForestOfferings")


static func _height(point: Vector2, margin: float = 0.0) -> float:
	for lane in 4:
		if absf(point.x - (lane - 1.5) * 0.26) < 0.1175 + margin:
			if absf(absf(point.y) - 0.18) < 0.1625 + margin:
				return 0.77435
	return 0.78035


static func _engrave(s: Sculpt, points: Array[Vector2], material: int, radius: float,
		taper: bool = false, surface_y: float = -1.0) -> void:
	# Drop the entire width below a socket lip, never bridge a card support.
	var sampled: Array[Vector2] = []
	for span in points.size() - 1:
		var count := maxi(1, ceili(points[span].distance_to(points[span + 1]) / 0.0025))
		for step in count:
			sampled.append(points[span].lerp(points[span + 1], float(step) / count))
	sampled.append(points[-1])
	var run: Array[Vector3] = []
	var radii: Array[float] = []
	for index in sampled.size():
		var point := sampled[index]
		var lift := 0.00012 if material == CUT else 0.00042
		var y := _height(point, radius) + lift if surface_y < 0.0 else surface_y
		var at := Vector3(point.x, y, point.y)
		if not run.is_empty() and absf(run[-1].y - at.y) > 0.001:
			if run.size() > 1:
				s.tube(run, radii, material, 8, 0.00012 / radius)
			run.clear()
			radii.clear()
		var width := radius
		if taper:
			width *= 0.10 + 0.90 * pow(1.0 - float(index) / (sampled.size() - 1), 0.65)
		var straight := false
		if not taper and run.size() > 1:
			var a := (run[-1] - run[-2]).normalized()
			var b := (at - run[-1]).normalized()
			straight = a.dot(b) > 0.0 and a.cross(b).length_squared() < 0.00000001
		if straight:
			run[-1] = at
			radii[-1] = width
		else:
			run.append(at)
			radii.append(width)
	if run.size() > 1:
		s.tube(run, radii, material, 8, 0.00012 / radius)


static func _root_carvings(s: Sculpt) -> void:
	for side: float in [-1, 1]:
		for root in 3:
			var start := Vector2(side * (0.58 + root * 0.035), -0.37 + root * 0.24)
			var path: Array[Vector2] = [start,
				start + Vector2(-side * 0.15, 0.025),
				start + Vector2(-side * 0.31, -0.028),
				start + Vector2(-side * (0.46 + root * 0.023), 0.015)]
			_engrave(s, path, CUT, 0.011, true)
			_engrave(s, path, WOOD, 0.0065, true)
			_engrave(s, path, AMBER, 0.0015, true)
			for twig in 3:
				var at := path[twig + 1]
				_engrave(s, [at, at + Vector2(side * 0.014, -0.038),
					at + Vector2(-side * 0.055, -0.079)], CUT, 0.0038, true)
		for split in 5:
			var at := Vector2(side * (0.66 + split * 0.108), -0.48 + split * 0.20)
			_engrave(s, [at, at + Vector2(side * 0.040, 0.016),
				at + Vector2(side * 0.068, -0.016),
				at + Vector2(side * 0.115, -0.011)], CUT, 0.0028, true)


static func _slot_finishes(s: Sculpt) -> void:
	for lane in 4:
		for row in 2:
			var center := Vector2((lane - 1.5) * 0.26, -0.18 + row * 0.36)
			for side: float in [-1, 1]:
				var edge: Array[Vector2] = [center + Vector2(side * 0.095, -0.147),
					center + Vector2(side * 0.108, -0.122),
					center + Vector2(side * 0.105, 0.072),
					center + Vector2(side * 0.095, 0.145)]
				_engrave(s, edge, CUT, 0.0048)
				_engrave(s, edge, WOOD, 0.0017)
				for notch in 3:
					var at := center + Vector2(side * 0.105, -0.100 + notch * 0.09)
					_engrave(s, [at, at + Vector2(-side * 0.016, 0.012),
						at + Vector2(-side * 0.023, 0.034)], CORD, 0.0019, true)
			_slot_crest(s, center)


static func _slot_crest(s: Sculpt, center: Vector2) -> void:
	# Shallow wood-on-wood tooling, not eight bright bone plaques.
	_inlay(s, center, [Vector2(-0.085, -0.148), Vector2(0.085, -0.148),
		Vector2(0.100, -0.125), Vector2(0.095, 0.135), Vector2(0.073, 0.148),
		Vector2(-0.073, 0.148), Vector2(-0.095, 0.135), Vector2(-0.100, -0.125)],
		WOOD, 1.0, 0.0, 0.77453)
	var at := center + Vector2(0, 0.010)
	var skull: Array[Vector2] = [Vector2(-0.047, -0.045), Vector2(0, -0.061),
		Vector2(0.047, -0.045), Vector2(0.060, -0.010), Vector2(0.050, 0.021),
		Vector2(0.025, 0.058), Vector2(0.017, 0.115), Vector2(-0.017, 0.115),
		Vector2(-0.025, 0.058), Vector2(-0.050, 0.021), Vector2(-0.060, -0.010)]
	var outline: Array[Vector2] = []
	for point in skull:
		outline.append(at + point)
	outline.append(outline[0])
	_engrave(s, outline, WOOD, 0.0040, false, 0.77465)
	for side: float in [-1, 1]:
		var horn: Array[Vector2] = []
		for point in [Vector2(0.036, -0.041), Vector2(0.062, -0.064),
				Vector2(0.084, -0.095), Vector2(0.090, -0.134)]:
			horn.append(center + Vector2(side * point.x, point.y))
		_engrave(s, horn, WOOD, 0.0090, true, 0.77465)
		_engrave(s, horn, CORD, 0.0058, true, 0.77480)
		for tine in 2:
			var start := horn[tine + 1]
			var end := center + Vector2(side * (0.028 + tine * 0.024), -0.107 - tine * 0.033)
			_engrave(s, [start, start.lerp(end, 0.55) + Vector2(-side * 0.008, 0.004), end],
				CORD, 0.0042, true, 0.77480)
		var roots: Array[Vector2] = [center + Vector2(side * 0.012, 0.104),
			center + Vector2(side * 0.044, 0.122), center + Vector2(side * 0.078, 0.132),
			center + Vector2(side * 0.092, 0.116)]
		_engrave(s, roots, WOOD, 0.0048, true, 0.77465)
		_engrave(s, roots, CORD, 0.0018, true, 0.77480)
		_engrave(s, [roots[1], center + Vector2(side * 0.062, 0.102),
			center + Vector2(side * 0.076, 0.081)], WOOD, 0.0030, true, 0.77465)
		_engrave(s, [center + Vector2(side * 0.044, 0.122),
			center + Vector2(side * 0.046, 0.137), center + Vector2(side * 0.061, 0.145)],
			WOOD, 0.0025, true, 0.77465)
	_inlay(s, at, skull, CORD, 1.0, 0.0, 0.77474)
	for side: float in [-1, 1]:
		_inlay(s, at, [Vector2(side * 0.015, -0.017), Vector2(side * 0.041, -0.028),
			Vector2(side * 0.044, -0.001), Vector2(side * 0.021, 0.017)],
			CUT, 1.0, 0.0, 0.77487)
	_inlay(s, at, [Vector2(-0.009, 0.076), Vector2(0.009, 0.076),
		Vector2(0.006, 0.099), Vector2(-0.006, 0.099)], CUT, 1.0, 0.0, 0.77487)
	_engrave(s, [at + Vector2(0, -0.052), at + Vector2(-0.007, -0.022),
		at + Vector2(0.004, 0.004), at + Vector2(0, 0.043)], CUT, 0.0016, false, 0.77492)
	for tie in 2:
		var z := 0.087 + tie * 0.012
		_engrave(s, [center + Vector2(-0.026, z - 0.003), center + Vector2(0, z + 0.003),
			center + Vector2(0.026, z)], WOOD, 0.0021, false, 0.77492)


static func _inlay(s: Sculpt, at: Vector2, outline: Array[Vector2],
		material: int, size: float, lift: float, plane_y: float = 0.78035) -> void:
	var center := Vector2.ZERO
	var area := 0.0
	for index in outline.size():
		center += outline[index] / float(outline.size())
		area += outline[index].cross(outline[(index + 1) % outline.size()])
	var hub := at + center * size
	for index in outline.size():
		var a := at + outline[index] * size
		var b := at + outline[(index + 1) % outline.size()] * size
		if area < 0:
			a = at + outline[(index + 1) % outline.size()] * size
			b = at + outline[index] * size
		s.triangle(Vector3(hub.x, plane_y + lift, hub.y),
			Vector3(b.x, plane_y + lift, b.y),
			Vector3(a.x, plane_y + lift, a.y), material, false)


static func _horned_skull(s: Sculpt, at: Vector2, size: float) -> void:
	var skull: Array[Vector2] = [Vector2(-0.068, -0.060), Vector2(0, -0.082),
		Vector2(0.068, -0.060), Vector2(0.079, -0.014), Vector2(0.036, 0.045),
		Vector2(0.019, 0.098), Vector2(-0.019, 0.098), Vector2(-0.036, 0.045),
		Vector2(-0.079, -0.014)]
	_inlay(s, at, skull, BONE, size, 0.00036)
	var outline: Array[Vector2] = []
	for point in skull:
		outline.append(at + point * size)
	outline.append(outline[0])
	_engrave(s, outline, CUT, 0.0038 * size)
	for side: float in [-1, 1]:
		_inlay(s, at, [Vector2(side * 0.018, -0.021), Vector2(side * 0.061, -0.033),
			Vector2(side * 0.052, 0.006), Vector2(side * 0.025, 0.014)], CUT, size, 0.00056)
		var horn: Array[Vector2] = []
		for p in [Vector2(0.051, -0.057), Vector2(0.109, -0.069),
				Vector2(0.171, -0.052), Vector2(0.236, -0.085), Vector2(0.277, -0.117)]:
			horn.append(at + Vector2(side * p.x, p.y) * size)
		_engrave(s, horn, CUT, 0.0105 * size, true)
		_engrave(s, horn, BONE, 0.0063 * size, true)
		for tine in 3:
			var start := horn[tine + 1]
			var length := 0.025 + tine * 0.006 + (0.008 if side < 0 else 0.0)
			var tip := start + Vector2(-side * 0.008, -length) * size
			_engrave(s, [start, start.lerp(tip, 0.55) + Vector2(side * 0.012, 0), tip],
				BONE, 0.0048 * size, true)
	_inlay(s, at, [Vector2(-0.012, 0.059), Vector2(0.012, 0.059),
		Vector2(0, 0.080)], CUT, size, 0.00056)
	_engrave(s, [at + Vector2(0, -0.075) * size, at + Vector2(-0.010, -0.038) * size,
		at + Vector2(0.004, -0.007) * size, at + Vector2(0, 0.039) * size],
		CUT, 0.0016, false, 0.78094)


static func _mushroom(s: Sculpt, at: Vector3, size: float) -> void:
	var top := at + Vector3(0.006, 0.047, 0) * size
	s.curve([at, at + Vector3(-0.002, 0.026, 0) * size, top],
		[0.006 * size, 0.004 * size, 0.005 * size], BONE, 8)
	s.ellipsoid(top, Vector3(0.028, 0.010, 0.024) * size, BONE, 16, 8)
	s.ellipsoid(top + Vector3(0, 0.005, 0) * size,
		Vector3(0.030, 0.014, 0.026) * size, FUNGUS, 16, 8)
	for fleck in 4:
		var a := fleck * 2.4
		s.ellipsoid(top + Vector3(cos(a) * 0.014, 0.017, sin(a) * 0.011) * size,
			Vector3(0.003, 0.0014, 0.002) * size, LICHEN, 8, 6)


static func _herbs(s: Sculpt, at: Vector3, salt: int) -> void:
	for stem in 5:
		var foot := at + Vector3((stem - 2) * 0.008, 0.003, 0)
		var end := foot + Vector3(-0.018 + stem * 0.007, 0.006, -0.10 - stem % 3 * 0.015)
		s.curve([foot, foot.lerp(end, 0.5) + Vector3(0.008, 0.003, 0), end],
			[0.0016, 0.0012, 0.0003], CORD, 6)
		for leaf in 4:
			var center := foot.lerp(end, 0.25 + leaf * 0.17)
			var sign_x := -1.0 if (leaf + stem + salt) % 2 == 0 else 1.0
			s.ellipsoid(center + Vector3(sign_x * 0.009, 0.002, -0.004),
				Vector3(0.013, 0.002, 0.006), MOSS, 10, 6)
	s.tube([at + Vector3(-0.025, 0.007, -0.024), at + Vector3(0.026, 0.007, -0.029)],
		[0.0021, 0.0021], CORD, 7)


static func _side_offerings(s: Sculpt) -> void:
	# Raised pieces keep the previous still-life footprints, outside |X| < .64.
	var places: Array[Vector3] = [Vector3(-1.14, 0.7805, 0.13),
		Vector3(1.13, 0.7805, -0.13), Vector3(-0.795, 0.7805, -0.706),
		Vector3(0.795, 0.7805, -0.706)]
	for index in places.size():
		var at := places[index]
		s.curve([at + Vector3(-0.079, 0.003, 0.035), at + Vector3(-0.012, 0.010, 0.012),
			at + Vector3(0.061, 0.005, -0.042)], [0.010, 0.007, 0.001], WOOD, 9)
		for clump in 6:
			var a := clump * 2.4 + index
			s.ellipsoid(at + Vector3(cos(a) * 0.051, 0.003, sin(a) * 0.039),
				Vector3(0.020, 0.0045, 0.014), MOSS, 10, 6)
		for mushroom in (3 if index < 2 else 2):
			_mushroom(s, at + Vector3(-0.036 + mushroom * 0.030, 0.004, 0.011 * sin(mushroom)),
				0.65 + mushroom * 0.20)
		if index < 2:
			_herbs(s, at + Vector3(0.025, 0, 0.053), index)
		else:
			Detail.bone(s, at + Vector3(-0.061, 0.007, 0.040),
				at + Vector3(0.053, 0.011, 0.050), 0.006, BONE)
	var charm := Vector3(-0.705, 0.7825, 0.424)
	s.hoop(charm, Vector3.UP, 0.046, 0.032, 0.002, CORD, 24)
	for twig in 3:
		var a := charm + Vector3(-0.032 + twig * 0.022, 0.002, -0.023)
		var b := a + Vector3(0.015 - twig * 0.007, 0.003, 0.048)
		Detail.bone(s, a, b, 0.004, BONE)
		s.tube([a.lerp(b, 0.35) + Vector3(-0.007, 0.004, 0),
			a.lerp(b, 0.65) + Vector3(0.006, 0.004, 0)], [0.0018, 0.0018], CORD, 6)
	s.ellipsoid(charm + Vector3(0.014, 0.005, 0.005), Vector3(0.009, 0.004, 0.008), AMBER, 12, 8)
