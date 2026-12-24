extends RefCounted

# These are skins on the existing moving assemblies, never replacement mechanisms.
# Built lazily once/chapter and baked with RitualProps' own material batching.
static func palette(p, chapter: int) -> void:
	var colors: Array = {
		1: ["#655d3e", "#bdad83", "#303424", "#292d1d", "#aa8849", "#51603b"],
		2: ["#4c5451", "#b8b09a", "#262b2a", "#191d1b", "#b7ad94", "#605f52"],
		3: ["#242927", "#c3a15c", "#171b1a", "#321b19", "#c2a15a", "#642f28"],
	}[chapter]
	var mats: Array[StandardMaterial3D] = [p._brass, p._edge, p._iron,
		p._engraving, p._bell_trim, p._patina]
	for index in mats.size():
		mats[index].albedo_color = Color(colors[index])
		mats[index].metallic = 0.08 if chapter == 2 and index == 1 else \
			(0.72 if index in [1, 4] else 0.46)
		mats[index].roughness = 0.87 if chapter == 2 else (0.53 if chapter == 3 else 0.71)
		if chapter == 1:
			mats[index].metallic = 0.40 if index == 4 else (0.20 if index == 0 else 0.0)
			mats[index].roughness = 0.78 if index == 4 else 0.92
	p._trim_base = Color(colors[4])
	p._trim_warm = Color("#f0d39b") if chapter != 2 else Color("#ddd5bf")
	p._bell_trim.emission = p._trim_warm


static func build(p, chapter: int) -> Array[Node3D]:
	var roots: Array[Node3D] = []
	var bell: Node3D = p._node(p._bell, "ChapterBell_%d" % chapter, Vector3.ZERO)
	var dome: Node3D = p._node(p._dome, "ChapterDome_%d" % chapter, Vector3.ZERO)
	var stand: Node3D = p._node(p._stand, "ChapterStand_%d" % chapter, Vector3.ZERO)
	var beam: Node3D = p._node(p._beam, "ChapterBeam_%d" % chapter, Vector3.ZERO)
	roots.assign([bell, dome, stand, beam])
	match chapter:
		1:
			_forest(p, bell, dome, stand, beam)
		2:
			_crypt(p, bell, dome, stand, beam)
		3:
			_altar(p, bell, dome, stand, beam)
	# The lower eye must follow THIS chapter's wider foot, not the old core shaft.
	p._profile_seal(stand, _stand_profile(chapter), 0.055, PI * 0.5, 0.025, 0.009, 0.007)
	for hanger: Node3D in p._hangers:
		var rim: Node3D = p._node(hanger, "ChapterPan_%d" % chapter, Vector3.ZERO)
		_pan(p, rim, chapter)
		roots.append(rim)
	for root in roots:
		p._bake(root)
	return roots


static func _ring(p, parent: Node3D, radius: float, y: float,
		mat: Material, width: float = 0.002) -> void:
	var points := PackedVector3Array()
	for index in 49:
		var a := TAU * index / 48.0
		points.append(Vector3(cos(a) * radius, y, sin(a) * radius))
	p._tube(parent, points, width, mat)


static func _slab(p, parent: Node3D, at: Vector3, x: float, z: float,
		thickness: float, mat: Material) -> void:
	var cut := minf(x, z) * 0.19
	var outline: Array[Vector2] = [Vector2(-x + cut, -z), Vector2(x - cut, -z),
		Vector2(x, -z + cut), Vector2(x, z - cut), Vector2(x - cut, z),
		Vector2(-x + cut, z), Vector2(-x, z - cut), Vector2(-x, -z + cut)]
	var plate: MeshInstance3D = p._panel(parent, outline, at, thickness, mat)
	plate.rotation.x = -PI * 0.5


static func _stand_profile(chapter: int) -> Array[Vector2]:
	var result: Array[Vector2] = []
	result.assign({
		1: [Vector2(0, 0.035), Vector2(0.079, 0.035), Vector2(0.058, 0.062),
			Vector2(0.028, 0.107), Vector2(0.026, 0.284), Vector2(0.036, 0.306), Vector2(0, 0.306)],
		2: [Vector2(0, 0.034), Vector2(0.076, 0.034), Vector2(0.050, 0.068),
			Vector2(0.034, 0.108), Vector2(0.034, 0.282), Vector2(0.040, 0.307),
			Vector2(0.034, 0.331), Vector2(0, 0.331)],
		3: [Vector2(0, 0.035), Vector2(0.085, 0.035), Vector2(0.066, 0.065),
			Vector2(0.035, 0.104), Vector2(0.035, 0.287), Vector2(0.040, 0.309),
			Vector2(0.027, 0.336), Vector2(0, 0.336)],
	}[chapter])
	return result


static func _forest(p, bell: Node3D, dome: Node3D, stand: Node3D, beam: Node3D) -> void:
	# Root-bound mechanisms retain their button, pointer and moving cup clearance.
	var bell_base: Array[Vector2] = [Vector2(0, 0.001), Vector2(0.117, 0.001),
		Vector2(0.122, 0.008), Vector2(0.119, 0.018), Vector2(0.108, 0.025),
		Vector2(0, 0.025)]
	p._lathe(bell, bell_base, Vector3.ZERO, p._brass, 24)
	p._lathe(stand, _stand_profile(1), Vector3.ZERO, p._brass, 12)
	for root in 7:
		var a := TAU * root / 7.0
		var foot := Vector3(cos(a) * 0.112, 0.015, sin(a) * 0.112)
		p._tube(bell, PackedVector3Array([foot,
			Vector3(cos(a + 0.16) * 0.107, 0.034, sin(a + 0.16) * 0.107),
			Vector3(cos(a + 0.25) * 0.092, 0.055, sin(a + 0.25) * 0.092)]),
			0.0045, p._patina)
		var start := Vector3(cos(a) * 0.078, 0.022, sin(a) * 0.078)
		p._tube(stand, PackedVector3Array([start,
			Vector3(cos(a + 0.24) * 0.047, 0.075, sin(a + 0.24) * 0.047),
			Vector3(cos(a + 0.43) * 0.032, 0.14, sin(a + 0.43) * 0.032),
			Vector3(cos(a + 0.55) * 0.026, 0.28, sin(a + 0.55) * 0.026)]),
			0.0035, p._brass)
	for side: float in [-1, 1]:
		var root := PackedVector3Array([Vector3(side * 0.024, -0.009, -0.011),
			Vector3(side * 0.065, 0.010, -0.013), Vector3(side * 0.108, 0.007, -0.011),
			Vector3(side * 0.123, 0.001, -0.008)])
		p._tube(beam, root, 0.0035, p._patina)
		for twig in 2:
			var at := root[twig + 1]
			p._tube(beam, PackedVector3Array([at, at + Vector3(side * 0.008, 0.014, 0),
				at + Vector3(side * 0.017, 0.022, -0.001)]), 0.0020, p._edge)
		# Two small bound bone charms stay behind the scale's calibrated eye.
		var at := Vector3(side * 0.049, 0.11, -0.032)
		p._rod(stand, at, at + Vector3(side * 0.009, 0.042, 0), 0.0045, p._edge)
		p._rod(stand, at + Vector3(-0.006, 0.018, 0.004),
			at + Vector3(0.009, 0.023, 0.004), 0.002, p._engraving)
	_ring(p, bell, 0.113, 0.020, p._edge, 0.0017)
	_ring(p, dome, 0.103, 0.044, p._patina, 0.0027)
	_ring(p, stand, 0.082, 0.024, p._patina, 0.003)


static func _crypt(p, bell: Node3D, dome: Node3D, stand: Node3D, beam: Node3D) -> void:
	# Iron corner brackets with bone teeth transform the bell's outer silhouette.
	_slab(p, bell, Vector3(0, 0.011, 0), 0.123, 0.119, 0.022, p._iron)
	_slab(p, bell, Vector3(0, 0.025, 0), 0.112, 0.108, 0.009, p._edge)
	_slab(p, stand, Vector3(0, 0.016, 0), 0.110, 0.098, 0.032, p._iron)
	p._lathe(stand, _stand_profile(2), Vector3.ZERO, p._iron, 8)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			var foot := Vector3(x * 0.084, 0.008, z * 0.084)
			p._rod(bell, foot, foot + Vector3(0, 0.064, 0), 0.011, p._iron)
			p._rod(bell, foot + Vector3(0, 0.042, 0),
				Vector3(x * 0.060, 0.095, z * 0.060), 0.007, p._edge)
			var profile: Array[Vector2] = [Vector2(0, 0), Vector2(0.012, 0.003),
				Vector2(0.009, 0.010), Vector2(0, 0.012)]
			p._lathe(bell, profile, foot + Vector3(0, 0.047, 0), p._edge, 8)
	for index in 8:
		var a := TAU * index / 8.0
		var rib := PackedVector3Array([Vector3(cos(a) * 0.100, 0.045, sin(a) * 0.100),
			Vector3(cos(a) * 0.082, 0.088, sin(a) * 0.082),
			Vector3(cos(a) * 0.043, 0.115, sin(a) * 0.043)])
		p._tube(dome, rib, 0.0034, p._edge)
	for side in [-1.0, 1.0]:
		# Brackets wrap the rear of the shaft, outside the two falling corridors.
		p._tube(stand, PackedVector3Array([Vector3(side * 0.060, 0.045, -0.025),
			Vector3(side * 0.030, 0.127, -0.024), Vector3(side * 0.020, 0.284, -0.025),
			Vector3(side * 0.030, 0.320, -0.025)]), 0.004, p._edge)
		for rib in 4:
			var y := 0.13 + rib * 0.039
			var outside := lerpf(0.030, 0.020, (y - 0.127) / (0.284 - 0.127))
			p._tube(stand, PackedVector3Array([Vector3(side * 0.018, y - 0.008, -0.027),
				Vector3(side * (outside + 0.005), y + 0.014, -0.025),
				Vector3(side * outside, y, -0.024)]), 0.0025, p._edge)
		var outline: Array[Vector2] = [Vector2(side * 0.025, 0.003), Vector2(side * 0.118, 0.007),
			Vector2(side * 0.101, -0.016), Vector2(side * 0.047, -0.024)]
		p._panel(beam, outline, Vector3(0, 0, 0.009), 0.005, p._iron)
		p._rod(beam, Vector3(side * 0.050, 0.001, 0.006),
			Vector3(side * 0.050, 0.001, 0.022), 0.004, p._iron)
		p._rod(beam, Vector3(side * 0.028, 0.004, 0.005),
			Vector3(side * 0.117, 0.004, 0.005), 0.004, p._edge)
	_ring(p, stand, 0.087, 0.018, p._iron, 0.005)


static func _altar(p, bell: Node3D, dome: Node3D, stand: Node3D, beam: Node3D) -> void:
	var profile: Array[Vector2] = [Vector2(0, 0.001), Vector2(0.124, 0.001),
		Vector2(0.124, 0.012), Vector2(0.114, 0.023), Vector2(0, 0.023)]
	p._lathe(bell, profile, Vector3.ZERO, p._brass, 8)
	var skirt: Array[Vector2] = [Vector2(0.108, 0.023), Vector2(0.123, 0.030),
		Vector2(0.115, 0.051), Vector2(0.095, 0.072), Vector2(0.093, 0.069)]
	p._lathe(dome, skirt, Vector3.ZERO, p._brass, 8)
	p._lathe(stand, _stand_profile(3), Vector3.ZERO, p._brass, 6)
	_ring(p, bell, 0.114, 0.028, p._edge, 0.0025)
	for index in 9:
		var a := TAU * index / 9.0
		var foot := Vector3(cos(a) * 0.108, 0.026, sin(a) * 0.108)
		var elbow := Vector3(cos(a + 0.11) * 0.119, 0.071, sin(a + 0.11) * 0.119)
		var tip := Vector3(cos(a - 0.04) * 0.099, 0.112 + index % 3 * 0.007,
			sin(a - 0.04) * 0.099)
		p._tube(dome, PackedVector3Array([foot, elbow, tip]), 0.0045, p._edge)
	for side in [-1.0, 1.0]:
		var thorn := PackedVector3Array([Vector3(side * 0.066, 0.035, -0.034),
			Vector3(side * 0.030, 0.12, -0.030), Vector3(side * 0.019, 0.29, -0.030),
			Vector3(side * 0.025, 0.382, -0.030), Vector3(side * 0.014, 0.430, -0.027)])
		p._tube(stand, thorn, 0.0035, p._brass)
		for index in 4:
			var y := 0.13 + index * 0.063
			var outside := lerpf(0.030, 0.019, (y - 0.120) / 0.170) if y <= 0.290 else \
				lerpf(0.019, 0.025, (y - 0.290) / 0.092)
			var root := Vector3(side * outside, y, -0.030)
			p._rod(stand, Vector3(side * 0.015, y - 0.008, -0.020), root, 0.0020, p._brass)
			p._rod(stand, root, root + Vector3(side * 0.008, 0.018, 0.003), 0.0020, p._edge)
		for index in 3:
			var x: float = side * (0.046 + index * 0.028)
			p._tube(beam, PackedVector3Array([Vector3(x, 0.001, 0),
				Vector3(x + side * 0.007, 0.032, -0.012),
				Vector3(x - side * 0.009, 0.048, -0.010)]), 0.0021, p._edge)
	_ring(p, stand, 0.087, 0.029, p._edge, 0.0025)


static func _pan(p, parent: Node3D, chapter: int) -> void:
	if chapter == 1:
		_ring(p, parent, 0.075, -0.154, p._patina, 0.0020)
		for tie in 5:
			var a := TAU * tie / 5.0
			p._rod(parent, Vector3(cos(a) * 0.073, -0.157, sin(a) * 0.073),
				Vector3(cos(a + 0.07) * 0.060, -0.179, sin(a + 0.07) * 0.060),
				0.0022, p._edge)
	elif chapter == 2:
		_ring(p, parent, 0.069, -0.170, p._edge, 0.0025)
	else:
		_ring(p, parent, 0.077, -0.155, p._edge, 0.0016)
		for index in 9:
			var a := TAU * index / 9.0
			p._tube(parent, PackedVector3Array([
				Vector3(cos(a) * 0.075, -0.161, sin(a) * 0.075),
				Vector3(cos(a + 0.07) * 0.084, -0.170, sin(a + 0.07) * 0.084),
				Vector3(cos(a) * 0.080, -0.180, sin(a) * 0.080)]), 0.0015, p._edge)


static func weight_mesh(chapter: int) -> ArrayMesh:
	# One opaque surface is shared by the pans and falling weights.
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = [0.30, 0.94, 0.53][chapter - 1]
	material.metallic = 0.72 if chapter == 3 else 0.0
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(material)
	if chapter == 2:
		_skull(tool)
	else:
		var count := 10 if chapter == 1 else 12
		var rings: Array[PackedVector3Array] = []
		for ring in 4:
			var points := PackedVector3Array()
			var radius: float = [0.35, 0.94, 1.0, 0.72][ring]
			var z: float = [-0.014, -0.010, 0.004, 0.010][ring]
			for index in count:
				var a := TAU * index / count
				var irregular := 1.0 + 0.05 * sin(index * 2.4) if chapter == 1 else 1.0
				points.append(Vector3(cos(a) * 0.013 * radius * irregular,
					sin(a) * 0.015 * radius * irregular, z))
			rings.append(points)
		var color := Color("#b17a2e") if chapter == 1 else Color("#b18a3d")
		for ring in 3:
			for index in count:
				var next := (index + 1) % count
				var tone := 0.88 + 0.12 * sin(index * 2.1 + ring)
				_weight_tri(tool, rings[ring][index], rings[ring + 1][index],
					rings[ring + 1][next], color * tone)
				_weight_tri(tool, rings[ring][index], rings[ring + 1][next],
					rings[ring][next], color * tone)
		for index in count:
			var next := (index + 1) % count
			_weight_tri(tool, Vector3(0, 0, -0.014), rings[0][next], rings[0][index], color * 0.65)
			_weight_tri(tool, Vector3(0, 0, 0.010), rings[3][index], rings[3][next], color * 1.08)
		if chapter == 1:
			var dark := Color("#34291a")
			_weight_rod(tool, Vector3(0, -0.005, 0.0106), Vector3(0, 0.0045, 0.0106), 0.0009, dark)
			for side: float in [-1, 1]:
				for leg in 3:
					var at := Vector3(0, -0.003 + leg * 0.0026, 0.0106)
					var end := at + Vector3(side * 0.0044, -0.002 + leg * 0.001, 0)
					_weight_rod(tool, at, end, 0.00032, dark)
				_weight_rod(tool, Vector3(side * 0.0003, 0.004, 0.0106),
					Vector3(side * 0.0025, 0.0075, 0.0106), 0.00025, dark)
		else:
			var dark := Color("#554225")
			for side: float in [-1, 1]:
				for segment in 6:
					var x := -1.0 + segment / 3.0
					var next_x := -1.0 + (segment + 1) / 3.0
					_weight_rod(tool, Vector3(x * 0.007, side * (1 - x * x) * 0.0031, 0.0106),
						Vector3(next_x * 0.007, side * (1 - next_x * next_x) * 0.0031, 0.0106),
						0.00038, dark)
			_weight_rod(tool, Vector3(0, -0.0018, 0.0108), Vector3(0, 0.0018, 0.0108),
				0.0011, Color("#cfad60"))
	tool.index()
	return tool.commit()


static func _weight_tri(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	a = _weight_point(a)
	b = _weight_point(b)
	c = _weight_point(c)
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 1.0e-20:
		return
	tool.set_normal(normal.normalized())
	tool.set_color(Color(color.r, color.g, color.b, 1))
	for point in [a, c, b]:
		tool.add_vertex(point)


static func _weight_point(point: Vector3) -> Vector3:
	# Stay inside the solid rear vault of the former skull, away from its sockets.
	# Its already verified seat/flight corridors therefore remain applicable.
	var center := Vector3(0, 0.004, -0.0012)
	var radii := Vector3(0.0128, 0.0122, 0.0133)
	var at := point * Vector3(0.78, 0.70, 0.62) + Vector3(0, 0.004, -0.0045)
	var q := (at - center) / radii
	if q.length() > 0.965:
		at = center + q.normalized() * 0.965 * radii
	return at


static func _weight_rod(tool: SurfaceTool, a: Vector3, b: Vector3, radius: float, color: Color) -> void:
	var tangent := (b - a).normalized()
	var u := tangent.cross(Vector3.BACK).normalized()
	var v := tangent.cross(u)
	for index in 6:
		var angle := TAU * index / 6.0
		var next := TAU * (index + 1) / 6.0
		var p := radius * (u * cos(angle) + v * sin(angle))
		var q := radius * (u * cos(next) + v * sin(next))
		_weight_tri(tool, a + p, a + q, b + q, color)
		_weight_tri(tool, a + p, b + q, b + p, color)
		_weight_tri(tool, a, a + q, a + p, color)
		_weight_tri(tool, b, b + p, b + q, color)


static func _skull(tool: SurfaceTool) -> void:
	# A closed vault with recessed orbital bowls, a nasal cavity and a separate
	# U-shaped mandible. All ten teeth are geometry, not painted marks.
	var bone := Color("#b8b09a")
	for ring in 20:
		for segment in 32:
			var a := _skull_point(ring, segment)
			var b := _skull_point(ring + 1, segment)
			var c := _skull_point(ring + 1, segment + 1)
			var d := _skull_point(ring, segment + 1)
			_weight_tri(tool, a, c, b, _skull_color((a + b + c) / 3.0, bone))
			_weight_tri(tool, a, d, c, _skull_color((a + c + d) / 3.0, bone))
	for side: float in [-1, 1]:
		var jaw := PackedVector3Array([Vector3(side * 0.0087, -0.003, 0.0015),
			Vector3(side * 0.0078, -0.0122, 0.0045),
			Vector3(side * 0.0044, -0.0141, 0.0092), Vector3(0, -0.0145, 0.0104)])
		for index in jaw.size() - 1:
			_weight_rod(tool, jaw[index] * 0.86, jaw[index + 1] * 0.86, 0.0015 * 0.86, bone * 0.86)
		_weight_rod(tool, Vector3(side * 0.009, -0.003, 0.006) * 0.86,
			Vector3(side * 0.0055, -0.007, 0.010) * 0.86, 0.0020 * 0.86, bone)
		for tooth in 3:
			var at := Vector3(side * (0.0011 + tooth * 0.0022),
				-0.0097, 0.0115 - tooth * tooth * 0.00024)
			_weight_rod(tool, (at + Vector3(0, -0.0015, 0)) * 0.86,
				(at + Vector3(0, 0.0015, 0)) * 0.86, 0.00083 * 0.86, bone * 1.08)
		for tooth in 2:
			var at := Vector3(side * (0.00105 + tooth * 0.0021),
				-0.01235, 0.0110 - tooth * 0.0003)
			_weight_rod(tool, (at + Vector3(0, -0.0009, 0)) * 0.86,
				(at + Vector3(0, 0.0009, 0)) * 0.86, 0.00078 * 0.86, bone * 1.03)


static func _skull_point(ring: int, segment: int) -> Vector3:
	var latitude := PI * ring / 20.0
	var angle := TAU * segment / 32.0
	var point := Vector3(sin(latitude) * cos(angle) * 0.0128,
		0.004 + cos(latitude) * 0.0122, -0.0012 + sin(latitude) * sin(angle) * 0.0133)
	if point.z > 0.003:
		var recess := _skull_recess(point)
		point.z -= 0.0085 * recess
	return point * 0.86


static func _skull_recess(point: Vector3) -> float:
	var eyes := Vector2((absf(point.x) - 0.0054) / 0.0041, (point.y - 0.0016) / 0.0042)
	var nose := Vector2(point.x / 0.0018, (point.y + 0.0042) / 0.0025)
	return sqrt(maxf(0.0, 1.0 - minf(eyes.length_squared(), nose.length_squared())))


static func _skull_color(point: Vector3, bone: Color) -> Color:
	point /= 0.86
	var recess := _skull_recess(point) if point.z > 0.0 else 0.0
	return bone * lerpf(0.96, 0.12, smoothstep(0.18, 0.8, recess))
