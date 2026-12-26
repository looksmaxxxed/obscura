extends RefCounted

# Geometry is authored once in canonical sheet coordinates, never rescaled
# copies of a finite prop library. Each material remains one batched surface.
enum { STONE, DARK, SOIL, WOOD, METAL, AMBER, BONE, RED, MOSS }
const COLORS := [
	"#8c846d", "#242e27", "#6a5942", "#51432e", "#a78142",
	"#b77b31", "#d0bf94", "#72372b", "#758363",
]
const CONIFER_RISE := [0.0, 0.27, 0.31, 0.55, 0.59, 0.82]
const CONIFER_SPREAD := [1.0, 0.53, 0.80, 0.29, 0.50, 0.11]

var _pose := Transform3D.IDENTITY
var _pieces: Array[Dictionary] = []
var _faces := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _material := -1
var _table_mode := true
var _tools: Array[SurfaceTool] = []
var _table_counts: Array[int] = []
var _conifer_salt := -1
var _conifer_footprint := Vector2.ZERO
var _conifer_base := PackedVector3Array()
var _conifer_levels: Array[PackedFloat64Array] = []


func _init() -> void:
	for index in COLORS.size():
		var material := _make_material(index, true)
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(material)
		_tools.append(tool)
		_table_counts.append(0)


static func _make_material(index: int, table_mode: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(COLORS[index])
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.94
	if index == METAL:
		material.metallic = 0.62 if table_mode else 0.58
		material.roughness = 0.62 if table_mode else 0.64
	elif index == AMBER and table_mode:
		material.roughness = 0.35
	return material


func _begin(pose: Transform3D = Transform3D.IDENTITY) -> void:
	_table_mode = false
	_pose = pose
	_pieces = []
	_faces = PackedVector3Array()
	_normals = PackedVector3Array()
	_colors = PackedColorArray()
	_material = -1


func _flush() -> void:
	if _faces.is_empty():
		return
	var unique: Dictionary = {}
	var bounds := Rect2(Vector2(_faces[0].x, _faces[0].y), Vector2.ZERO)
	var low := INF
	var high := -INF
	for point in _faces:
		unique[point] = true
		bounds = bounds.expand(Vector2(point.x, point.y))
		low = minf(low, point.z)
		high = maxf(high, point.z)
	_pieces.append({"faces": _faces, "points": PackedVector3Array(unique.keys()),
		"normals": _normals, "colors": _colors, "material": _material,
		"bounds": bounds, "low": low, "high": high, "triangles": _faces.size() / 3})
	_faces = PackedVector3Array()
	_normals = PackedVector3Array()
	_colors = PackedColorArray()


func _take() -> Array[Dictionary]:
	_flush()
	return _pieces


# ChapterTable also consumes these primitives; its existing immediate builder,
# custom materials and indexed finish are independent of the route catalog.
func set_pose(pose: Transform3D) -> void:
	_pose = pose
	_table_mode = true


func set_material(index: int, material: Material) -> void:
	_tools[index].set_material(material)


func finish(parent: Node3D, label: String = "HandSculptedChapterTerrain") -> void:
	var mesh := ArrayMesh.new()
	for index in _tools.size():
		if _table_counts[index] == 0:
			continue
		var tool := _tools[index]
		tool.index()
		tool.commit(mesh)
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.layers = 2
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(instance)


static func mesh_for(pieces: Array[Dictionary], shift: Vector3) -> ArrayMesh:
	var vertices: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	var colors: Array[PackedColorArray] = []
	for index in COLORS.size():
		vertices.append(PackedVector3Array())
		normals.append(PackedVector3Array())
		colors.append(PackedColorArray())
	var translation := Transform3D(Basis.IDENTITY, shift)
	for piece in pieces:
		var index: int = piece.material
		vertices[index].append_array(translation * (piece.faces as PackedVector3Array))
		normals[index].append_array(piece.normals)
		colors[index].append_array(piece.colors)
	var mesh := ArrayMesh.new()
	for index in COLORS.size():
		if vertices[index].is_empty():
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices[index]
		arrays[Mesh.ARRAY_NORMAL] = normals[index]
		arrays[Mesh.ARRAY_COLOR] = colors[index]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _make_material(index, false))
	return mesh


func conifer(at: Vector3, height: float, footprint: Vector2, angle: float,
		lean: Vector2, salt: int) -> Array[Dictionary]:
	_begin(Transform3D(Basis(Vector3(0, 0, 1), angle), at))
	var rings := _conifer_rings(height, footprint, angle, lean, salt)
	var sides := rings[0].size()
	var local_lean := lean.rotated(-angle)
	var tip := Vector3(local_lean.x, local_lean.y, height)
	for side in sides:
		var next := (side + 1) % sides
		var tone := 0.66 + _noise(salt + side * 17) * 0.35
		for level in rings.size() - 1:
			_quad(rings[level][side], rings[level][next], rings[level + 1][next],
				rings[level + 1][side], MOSS, tone * (0.94 + level * 0.035))
		_tri(rings.back()[side], rings.back()[next], tip, MOSS, tone * 1.04)
		_tri(Vector3.ZERO, rings[0][next], rings[0][side], MOSS, tone * 0.70)
	return _take()


func conifer_outline(at: Vector3, height: float, footprint: Vector2, angle: float,
		lean: Vector2, salt: int) -> Array[Dictionary]:
	var rings := _conifer_rings(height, footprint, angle, lean, salt)
	var pose := Transform3D(Basis(Vector3(0, 0, 1), angle), at)
	var points := PackedVector3Array()
	for ring in rings:
		points.append_array(pose * ring)
	var local_lean := lean.rotated(-angle)
	points.append(pose * Vector3(local_lean.x, local_lean.y, height))
	points.append(at)
	return _conifer_bounds(points, rings[0].size())


func conifer_base(at: Vector3, footprint: Vector2, angle: float, salt: int) -> Array[Dictionary]:
	_conifer_profile(footprint, salt)
	var pose := Transform3D(Basis(Vector3(0, 0, 1), angle), at)
	var points := pose * _conifer_base
	points.append(at)
	return _conifer_bounds(points, _conifer_base.size())


func _conifer_bounds(points: PackedVector3Array, sides: int) -> Array[Dictionary]:
	var bounds := Rect2(Vector2(points[0].x, points[0].y), Vector2.ZERO)
	var low := INF
	var high := -INF
	for point in points:
		bounds = bounds.expand(Vector2(point.x, point.y))
		low = minf(low, point.z)
		high = maxf(high, point.z)
	return [{"points": points, "faces": PackedVector3Array(), "bounds": bounds,
		"low": low, "high": high, "sides": sides}]


static func conifer_faces(points: PackedVector3Array, sides: int) -> PackedVector3Array:
	var faces := PackedVector3Array()
	var levels := (points.size() - 2) / sides
	for side in sides:
		var next := (side + 1) % sides
		for level in levels - 1:
			var a := level * sides + side
			var b := level * sides + next
			var c := (level + 1) * sides + next
			var d := (level + 1) * sides + side
			for index in [a, c, b, a, d, c]:
				faces.append(points[index])
		for index in [(levels - 1) * sides + side, levels * sides, (levels - 1) * sides + next,
				levels * sides + 1, side, next]:
			faces.append(points[index])
	return faces


func _conifer_rings(height: float, footprint: Vector2, angle: float,
		lean: Vector2, salt: int) -> Array[PackedVector3Array]:
	_conifer_profile(footprint, salt)
	if _conifer_levels.is_empty():
		for level in CONIFER_RISE.size():
			var rise: float = CONIFER_RISE[level]
			var heights := PackedFloat64Array()
			for side in _conifer_base.size():
				var cut := 0.0 if level == 0 else (_noise(salt + side * 7 + level) - 0.5) * 0.020
				heights.append(rise + cut)
			_conifer_levels.append(heights)
	var rings: Array[PackedVector3Array] = []
	var local_lean := lean.rotated(-angle)
	for level in CONIFER_RISE.size():
		var rise: float = CONIFER_RISE[level]
		var spread: float = CONIFER_SPREAD[level]
		var ring := PackedVector3Array()
		for side in _conifer_base.size():
			var point := Vector2(_conifer_base[side].x, _conifer_base[side].y) * spread
			point += local_lean * rise
			ring.append(Vector3(point.x, point.y, height * _conifer_levels[level][side]))
		rings.append(ring)
	return rings


func _conifer_profile(footprint: Vector2, salt: int) -> void:
	if salt == _conifer_salt and footprint == _conifer_footprint:
		return
	_conifer_salt = salt
	_conifer_footprint = footprint
	_conifer_base.clear()
	_conifer_levels.clear()
	var sides := 6 + posmod(salt, 2)
	for side in sides:
		var turn := side * TAU / sides + (_noise(salt + side * 13) - 0.5) * 0.16
		var radius := 0.82 + _noise(salt + side * 31) * 0.18
		var point := Vector2(cos(turn), sin(turn)) * footprint * radius
		_conifer_base.append(Vector3(point.x, point.y, 0))


static func uprooted_feet(a: Vector3, b: Vector3, salt: int,
		detail_scale: float) -> Array[PackedVector3Array]:
	var shape := _uprooted_profile(a, b, salt, detail_scale)
	var rings := _tube_rings(shape.path, shape.radii, 7)
	var result: Array[PackedVector3Array] = []
	for end in [0, 2]:
		var cap := PackedVector3Array([shape.path[end]])
		cap.append_array(rings[end])
		result.append((shape.pose as Transform3D) * cap)
	return result


static func _uprooted_profile(a: Vector3, b: Vector3, salt: int, detail_scale: float) -> Dictionary:
	var pose := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * detail_scale), a)
	b = (b - a) / detail_scale
	a = Vector3.ZERO
	var direction := (b - a).normalized()
	var across := Vector3(-direction.y, direction.x, 0).normalized()
	var radius := 0.014 + _noise(salt) * 0.005
	var first := a + Vector3(0, 0, radius)
	var last := b + Vector3(0, 0, radius * 0.68)
	var middle := first.lerp(last, 0.46) + across * 0.009 + Vector3(0, 0, radius * 0.42)
	var path: Array[Vector3] = [first, middle, last]
	var radii: Array[float] = [radius, radius * 1.14, radius * 0.68]
	return {"pose": pose, "path": path, "radii": radii, "direction": direction, "across": across}


func uprooted(a: Vector3, b: Vector3, salt: int, detail_scale: float = 1.0) -> Array[Dictionary]:
	var shape := _uprooted_profile(a, b, salt, detail_scale)
	var first: Vector3 = shape.path[0]
	var middle: Vector3 = shape.path[1]
	var last: Vector3 = shape.path[2]
	var radius: float = shape.radii[0]
	var direction: Vector3 = shape.direction
	var across: Vector3 = shape.across
	_begin(shape.pose)
	_tube(shape.path, shape.radii, WOOD, 7, 1.22)
	_tube([last - direction * 0.0007, last + direction * 0.0008],
		[radius * 0.60, radius * 0.58], SOIL, 7, 1.12)
	for stripe in 5:
		var angle := PI * (0.13 + stripe * 0.18)
		var ridge := across * cos(angle) * radius * 1.01 + Vector3(0, 0, sin(angle) * radius * 1.01)
		_tube([first + ridge, middle + ridge * 1.14, last + ridge * 0.68],
			[0.0007, 0.0010, 0.0005], DARK, 3)
	for branch in 5:
		var foot := first.lerp(last, 0.22 + branch * 0.15)
		var sign := -1.0 if branch % 2 else 1.0
		var elbow := foot + across * sign * (0.031 + branch * 0.004) + Vector3(0, 0, 0.019)
		var tip := elbow + across * sign * 0.028 + direction * 0.021 + Vector3(0, 0, 0.011)
		_tube([foot, elbow, tip], [radius * 0.29, radius * 0.15, 0.0007], WOOD, 4)
		_tube([elbow, elbow - direction * 0.027 + across * sign * 0.015 + Vector3(0, 0, 0.023)],
			[radius * 0.12, 0.0005], WOOD, 3)
	# An open fan of roots, not a solid vertical root disc or a bare log.
	for root in 9:
		var angle := root * PI / 8.0
		var out := across * cos(angle) * (0.056 + _noise(salt + root) * 0.016) \
			+ Vector3(0, 0, 0.013 + sin(angle) * 0.071)
		var elbow := first - direction * 0.020 + out * 0.57
		var tip := first - direction * 0.036 + out
		_tube([first, elbow, tip], [0.0062, 0.0030, 0.0006], WOOD, 4)
		if root % 2 == 0:
			_tube([elbow, tip + across * 0.014 - direction * 0.015 + Vector3(0, 0, 0.008)],
				[0.0023, 0.0004], WOOD, 3)
	return _take()


func undergrowth(at: Vector3, salt: int) -> Array[Dictionary]:
	_begin(Transform3D(Basis.IDENTITY, at))
	if posmod(salt, 2) == 0:
		for mushroom in 3:
			var foot := Vector3((_noise(salt + mushroom * 7) - 0.5) * 0.020,
				(_noise(salt + mushroom * 13) - 0.5) * 0.017, 0)
			var rise := 0.012 + _noise(salt + mushroom * 17) * 0.012
			var cap := foot + Vector3(0, 0, rise)
			_tube([foot, cap], [0.0012, 0.0007], BONE, 4)
			_crown(cap, Vector3(rise * 0.48, rise * 0.43, rise * 0.17), salt + mushroom, AMBER)
	else:
		for frond in 4:
			var angle := salt * 0.13 + frond * 2.399
			var out := Vector3(cos(angle), sin(angle), 0) * (0.014 + _noise(salt + frond) * 0.010)
			var across := Vector3(-sin(angle), cos(angle), 0) * 0.004
			var knee := out * 0.52 + Vector3(0, 0, 0.015)
			_quad(Vector3.ZERO, knee - across, out, knee + across, MOSS, 0.76)
	return _take()


func wall(a: Vector3, b: Vector3, height: float, salt: int) -> Array[Dictionary]:
	var axis := Vector2(b.x - a.x, b.y - a.y)
	var angle := axis.angle()
	var center := (a + b) * 0.5
	center.z = minf(a.z, b.z)
	_begin(Transform3D(Basis(Vector3(0, 0, 1), angle), center))
	var length := axis.length() + 0.002
	var thickness := 0.038
	var slots := maxi(1, floori(length / 0.075))
	for niche in slots:
		var x := (niche + 0.5) * length / slots - length * 0.5
		var width := length / slots
		var spring := maxf(0.018, height - width * 0.47)
		_box(Vector3(x, thickness * 0.43, height * 0.43),
			Vector3(width * 0.88, 0.005, height * 0.86), DARK)
		for side: float in [-1, 1]:
			_box(Vector3(x + side * width * 0.43, 0, spring * 0.5),
				Vector3(width * 0.14, thickness, spring), STONE, 0, 0.90)
		_box(Vector3(x, 0, 0.004), Vector3(width, thickness + 0.003, 0.008), STONE, 0, 0.76)
		_arch(Vector3(x, 0, spring), width * 0.99, thickness, width * 0.14, salt + niche)
		if (salt + niche) % 3 == 0:
			_crown(Vector3(x, -0.004, 0.017), Vector3(0.007, 0.006, 0.008),
				salt + niche, BONE)
	return _take()


func sarcophagus(at: Vector3, angle: float, salt: int) -> Array[Dictionary]:
	_begin(Transform3D(Basis(Vector3(0, 0, 1), angle), at))
	for coffin in 1 + posmod(salt, 2):
		var center := Vector3((coffin - (posmod(salt, 2)) * 0.5) * 0.049, 0, 0)
		var width := 0.037 + _noise(salt + coffin) * 0.006
		var length := 0.071 + _noise(salt + coffin + 3) * 0.014
		var outline := PackedVector2Array([Vector2(-0.31, -0.5), Vector2(0.31, -0.5),
			Vector2(0.5, -0.17), Vector2(0.40, 0.5), Vector2(-0.40, 0.5), Vector2(-0.5, -0.17)])
		for course in 2:
			var low := course * 0.023
			var high := low + (0.023 if course == 0 else 0.010)
			var gain := 1.0 if course == 0 else 1.10
			for side in outline.size():
				var next := (side + 1) % outline.size()
				var a := center + Vector3(outline[side].x * width * gain, outline[side].y * length * gain, low)
				var b := center + Vector3(outline[next].x * width * gain, outline[next].y * length * gain, low)
				var top := Vector3(0, 0, high - low)
				_quad(a, b, b + top, a + top, STONE, 0.77 + course * 0.20)
				_tri(center + Vector3(0, 0, high), a + top, b + top, STONE, 0.93)
				_tri(center + Vector3(0, 0, low), b, a, STONE, 0.70)
		_tube([center + Vector3(0, -length * 0.30, 0.034),
			center + Vector3(0, length * 0.28, 0.034)], [0.0015, 0.0015], DARK, 3)
		_tube([center + Vector3(-width * 0.24, -length * 0.10, 0.034),
			center + Vector3(width * 0.24, -length * 0.10, 0.034)], [0.0014, 0.0014], DARK, 3)
	return _take()


func vault(a: Vector3, b: Vector3, rise: float, salt: int, broken: bool) -> Array[Dictionary]:
	var axis := Vector2(b.x - a.x, b.y - a.y)
	var center := (a + b) * 0.5
	center.z = minf(a.z, b.z)
	_begin(Transform3D(Basis(Vector3(0, 0, 1), axis.angle()), center))
	var width := axis.length()
	var spring := maxf(0.018, rise - width * 0.5)
	for side: float in [-1, 1]:
		_box(Vector3(side * width * 0.45, 0, spring * 0.5),
			Vector3(0.018, 0.028, spring), STONE, 0, 0.85)
	_arch(Vector3(0, 0, spring), width, 0.026, 0.014, salt, broken)
	return _take()


func fallen_drum(at: Vector3, angle: float, salt: int) -> Array[Dictionary]:
	_begin(Transform3D(Basis(Vector3(0, 0, 1), angle), at))
	var radius := 0.011 + _noise(salt + 3) * 0.004
	for drum in 3:
		var x := (drum - 1) * 0.024
		var y := (_noise(salt + drum * 7) - 0.5) * 0.006
		_tube([Vector3(x - 0.010, y, radius), Vector3(x + 0.010, y + 0.001, radius)],
			[radius, radius * (0.84 + _noise(salt + drum) * 0.13)], STONE, 7)
	return _take()


func _arch(center: Vector3, width: float, depth: float, thickness: float,
		salt: int, broken: bool = false) -> void:
	var outer := width * 0.5
	var inner := maxf(outer - thickness, outer * 0.55)
	for stone in 9:
		if broken and stone in [3, 4, 5]:
			continue
		var a := stone * PI / 9.0
		var b := (stone + 1) * PI / 9.0 - 0.012
		var front := PackedVector3Array()
		for point in [Vector2(cos(a), sin(a)) * outer, Vector2(cos(b), sin(b)) * outer,
				Vector2(cos(b), sin(b)) * inner, Vector2(cos(a), sin(a)) * inner]:
			front.append(center + Vector3(point.x, -depth * 0.5, point.y))
		var back := front.duplicate()
		for index in back.size():
			back[index].y += depth
		var tone := 0.78 + _noise(salt + stone * 7) * 0.22
		_quad(front[0], front[1], front[2], front[3], STONE, tone)
		_quad(back[3], back[2], back[1], back[0], STONE, tone * 0.83)
		for side in 4:
			var next := (side + 1) % 4
			_quad(front[side], back[side], back[next], front[next], STONE, tone * 0.91)


func grave(at: Vector3, angle: float, salt: int) -> Array[Dictionary]:
	_begin(Transform3D(Basis(Vector3(0, 0, 1), angle), at))
	var width := 0.023 + _noise(salt + 3) * 0.010
	var length := 0.042 + _noise(salt + 7) * 0.021
	var height := 0.023 + _noise(salt + 13) * 0.038
	_box(Vector3(0, -length * 0.12, 0.004), Vector3(width, length, 0.008), DARK)
	_box(Vector3(0, length * 0.29, height * 0.45),
		Vector3(width * 0.76, 0.007, height * 0.90), STONE, (_noise(salt) - 0.5) * 0.16)
	match salt % 3:
		0:
			_crown(Vector3(0, length * 0.29, height * 0.91),
				Vector3(width * 0.38, 0.004, height * 0.16), salt, STONE)
		1:
			_box(Vector3(width * 0.07, length * 0.29, height * 0.92),
				Vector3(width * 0.63, 0.009, height * 0.17), STONE, -0.13)
		2:
			_tube([Vector3(-width * 0.34, length * 0.29, height * 0.85),
				Vector3(width * 0.10, length * 0.29, height * 1.13)],
				[0.004, 0.002], STONE, 4)
	return _take()


func stairs(at: Vector3, angle: float, width: float, depth: float,
		rise: float) -> Array[Dictionary]:
	_begin(Transform3D(Basis(Vector3(0, 0, 1), angle), at))
	for step in 6:
		var h := rise * (step + 1) / 6.0
		var d := depth * (1.0 - step / 7.0)
		_box(Vector3(0, (depth - d) * 0.5, h * 0.5),
			Vector3(width * (1.0 - step * 0.035), d, h), STONE, 0, 0.86 + step * 0.02)
	return _take()


func column(at: Vector3, height: float, radius: float, salt: int,
		broken: bool) -> Array[Dictionary]:
	_begin(Transform3D(Basis.IDENTITY, at))
	_box(Vector3(0, 0, 0.009), Vector3(radius * 3.2, radius * 3.2, 0.018), DARK)
	_tube([Vector3(0, 0, 0.014), Vector3(0.001, 0, height * 0.48),
		Vector3(-0.001, 0.001, height)], [radius * 1.15, radius, radius * 0.83], STONE, 7)
	if broken:
		_crown(Vector3(0, 0, height), Vector3(radius, radius * 0.85, radius * 0.75), salt, STONE)
	else:
		_box(Vector3(-0.001, 0.001, height + 0.006),
			Vector3(radius * 2.9, radius * 2.8, 0.012), STONE)
	return _take()


func beam(a: Vector3, b: Vector3, width: float, height: float) -> Array[Dictionary]:
	_begin()
	var across := Vector3(-(b.y - a.y), b.x - a.x, 0).normalized() * width * 0.5
	var top := Vector3(0, 0, height)
	var points := [a - across, b - across, b + across, a + across]
	_quad(points[0], points[3], points[2], points[1], STONE, 0.79)
	_quad(points[0] + top, points[1] + top, points[2] + top, points[3] + top, STONE)
	for side in 4:
		var next := (side + 1) % 4
		_quad(points[side], points[next], points[next] + top, points[side] + top, STONE, 0.87)
	return _take()


func choir(at: Vector3, angle: float, salt: int) -> Array[Dictionary]:
	_begin(Transform3D(Basis(Vector3(0, 0, 1), angle), at))
	for row in 3:
		var y := (row - 1) * 0.029
		var rise := 0.010 + row * 0.008
		_box(Vector3(0, y, rise * 0.5), Vector3(0.098 - row * 0.008, 0.034, rise), STONE)
		var seats := 3 + (salt + row) % 2
		for seat in seats:
			var x := (seat - (seats - 1) * 0.5) * 0.023
			if (salt + row * 3 + seat) % 7 == 0:
				continue
			var curve := x * x * 3.8
			_box(Vector3(x, y + curve, rise + 0.006), Vector3(0.021, 0.020, 0.012), WOOD)
			var top := rise + 0.043 + _noise(salt + seat) * 0.010
			var back := y + curve + 0.008
			_box(Vector3(x, back, rise + 0.022), Vector3(0.018, 0.004, 0.030), DARK)
			_tube([Vector3(x - 0.009, back, rise + 0.017),
				Vector3(x - 0.008, back, top - 0.008), Vector3(x, back, top),
				Vector3(x + 0.008, back, top - 0.008), Vector3(x + 0.009, back, rise + 0.017)],
				[0.0013, 0.0013, 0.0011, 0.0013, 0.0013], METAL, 4)
	return _take()


func altar(at: Vector3, height: float) -> Array[Dictionary]:
	_begin(Transform3D(Basis.IDENTITY, at))
	for step in 4:
		var h := 0.010 + step * 0.009
		_box(Vector3(0, step * 0.014, h * 0.5),
			Vector3(0.37 - step * 0.035, 0.27 - step * 0.038, h), STONE, 0, 0.72 + step * 0.06)
	for side: float in [-1, 1]:
		_box(Vector3(side * 0.087, 0.036, height * 0.43),
			Vector3(0.051, 0.105, height * 0.72), STONE)
	_box(Vector3(0, 0.032, height * 0.88),
		Vector3(0.29, 0.147, height * 0.20), STONE)
	_box(Vector3(0, 0.026, height * 0.987),
		Vector3(0.252, 0.114, 0.004), RED)
	for cut in 4:
		var x := -0.101 + cut * 0.063
		_tube([Vector3(x, -0.025, height * 0.992), Vector3(x + 0.012, 0.054, height * 0.993)],
			[0.0012, 0.0007], DARK, 3)
	var summit := Vector3(0, 0.032, height * 0.987)
	_tube([summit, summit + Vector3(0, 0, height * 0.17),
		summit + Vector3(0, 0, height * 0.29)],
		[0.012, 0.004, 0.014], METAL, 8)
	_crown(summit + Vector3(0, 0, height * 0.31), Vector3(0.021, 0.019, height * 0.09), 191, RED)
	for side: float in [-1, 1]:
		_tube([Vector3(side * 0.11, 0.066, height * 0.987),
			Vector3(side * 0.11, 0.066, height * 1.20)], [0.0035, 0.0025], METAL, 5)
	return _take()


func _tri(a: Vector3, b: Vector3, c: Vector3, material: int, tone: float = 1.0) -> void:
	if _table_mode:
		var cross_normal := (b - a).cross(c - a)
		if cross_normal.length_squared() < 0.000000000001:
			return
		var normal := (_pose.basis * cross_normal).normalized()
		for point in [a, c, b]:
			_tools[material].set_normal(normal)
			_tools[material].set_color(Color(tone, tone, tone))
			_tools[material].add_vertex(_pose * point)
		_table_counts[material] += 3
		return
	if _material != material:
		_flush()
		_material = material
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 0.000000000001:
		return
	normal = (_pose.basis.inverse().transposed() * normal).normalized()
	for point in [a, c, b]:
		_faces.append(_pose * point)
		_normals.append(normal)
		_colors.append(Color(tone, tone, tone))


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, material: int,
		tone: float = 1.0) -> void:
	_tri(a, b, c, material, tone)
	_tri(a, c, d, material, tone)


func _box(center: Vector3, size: Vector3, material: int, angle: float = 0.0,
		tone: float = 1.0) -> void:
	_flush()
	var points: Array[Vector3] = []
	var basis := Basis(Vector3(0, 0, 1), angle)
	for z: float in [-1, 1]:
		for y: float in [-1, 1]:
			for x: float in [-1, 1]:
				points.append(center + basis * (Vector3(x, y, z) * size * 0.5))
	for face in [[0, 2, 3, 1], [4, 5, 7, 6], [0, 1, 5, 4],
			[2, 6, 7, 3], [0, 4, 6, 2], [1, 3, 7, 5]]:
		_quad(points[face[0]], points[face[1]], points[face[2]], points[face[3]], material, tone)


func _tube(path: Array[Vector3], radii: Array[float], material: int,
		sides: int = 7, tone: float = 1.0) -> void:
	_flush()
	var rings := _tube_rings(path, radii, sides)
	for row in rings.size() - 1:
		for side in sides:
			var next := (side + 1) % sides
			_quad(rings[row][side], rings[row][next], rings[row + 1][next], rings[row + 1][side], material, tone)
	for side in sides:
		var next := (side + 1) % sides
		_tri(path[0], rings[0][next], rings[0][side], material, tone)
		_tri(path[-1], rings[-1][side], rings[-1][next], material, tone)


static func _tube_rings(path: Array[Vector3], radii: Array[float],
		sides: int) -> Array[PackedVector3Array]:
	var rings: Array[PackedVector3Array] = []
	for index in path.size():
		var tangent := (path[mini(index + 1, path.size() - 1)] - path[maxi(index - 1, 0)]).normalized()
		var reference := Vector3(0, 0, 1) if absf(tangent.z) < 0.95 else Vector3(0, 1, 0)
		var u := tangent.cross(reference).normalized()
		var v := tangent.cross(u).normalized()
		var ring := PackedVector3Array()
		for side in sides:
			var angle := TAU * side / sides
			ring.append(path[index] + (u * cos(angle) + v * sin(angle)) * radii[index])
		rings.append(ring)
	return rings


func _band(center: Vector3, radius: float, width: float, height: float,
		material: int, sides: int = 18) -> void:
	for index in sides:
		var a := TAU * index / sides
		var b := TAU * (index + 1) / sides
		var ca := Vector3(cos(a), sin(a), 0)
		var cb := Vector3(cos(b), sin(b), 0)
		var outer := radius + width * 0.5
		var inner := radius - width * 0.5
		var top := Vector3(0, 0, height)
		_quad(center + ca * outer, center + cb * outer,
			center + cb * outer + top, center + ca * outer + top, material)
		_quad(center + cb * inner, center + ca * inner,
			center + ca * inner + top, center + cb * inner + top, material, 0.86)
		_quad(center + ca * outer + top, center + cb * outer + top,
			center + cb * inner + top, center + ca * inner + top, material, 1.08)
		_quad(center + ca * inner, center + cb * inner,
			center + cb * outer, center + ca * outer, material)


func _ellipsoid(center: Vector3, size: Vector3, material: int, sides: int = 10) -> void:
	_flush()
	var rings: Array[PackedVector3Array] = []
	for row in range(1, 6):
		var latitude := PI * row / 6.0
		var ring := PackedVector3Array()
		for side in sides:
			var angle := TAU * side / sides
			ring.append(center + Vector3(size.x * sin(latitude) * cos(angle),
				size.y * sin(latitude) * sin(angle), size.z * cos(latitude)))
		rings.append(ring)
	for row in rings.size() - 1:
		for side in sides:
			var next := (side + 1) % sides
			_quad(rings[row][side], rings[row + 1][side], rings[row + 1][next],
				rings[row][next], material)
	for side in sides:
		var next := (side + 1) % sides
		_tri(center + Vector3(0, 0, size.z), rings[0][side], rings[0][next], material)
		_tri(center - Vector3(0, 0, size.z), rings[-1][next], rings[-1][side], material)


func _mound(center: Vector3, size: Vector3, material: int, salt: int) -> void:
	_flush()
	var bottom := PackedVector3Array()
	var rim := PackedVector3Array()
	var crown := PackedVector3Array()
	for index in 11:
		var angle := TAU * index / 11.0
		var radius := 0.85 + _noise(salt + index * 3) * 0.15
		bottom.append(center + Vector3(cos(angle) * size.x * radius, sin(angle) * size.y * radius, 0))
		rim.append(center + Vector3(cos(angle) * size.x * radius * 0.87,
			sin(angle) * size.y * radius * 0.87, size.z * (0.45 + _noise(index + salt) * 0.23)))
		crown.append(center + Vector3(cos(angle) * size.x * 0.45,
			sin(angle) * size.y * 0.45, size.z * (0.82 + _noise(index + salt + 7) * 0.18)))
	for index in 11:
		var next := (index + 1) % 11
		var tone := 0.86 + _noise(index + salt) * 0.20
		_quad(bottom[index], bottom[next], rim[next], rim[index], material, tone)
		_quad(rim[index], rim[next], crown[next], crown[index], material, tone)
		_tri(crown[index], crown[next], center + Vector3(0, 0, size.z * 0.93), material, tone)
		_tri(center, bottom[next], bottom[index], material, 0.8)


func _skull(center: Vector3, size: float) -> void:
	_ellipsoid(center, Vector3(0.15, 0.12, 0.17) * size, BONE)
	for side: float in [-1, 1]:
		_ellipsoid(center + Vector3(side * 0.060, -0.109, 0.03) * size,
			Vector3(0.042, 0.021, 0.055) * size, DARK, 8)
	_box(center + Vector3(0, -0.05, -0.14) * size, Vector3(0.18, 0.12, 0.07) * size, BONE)
	for tooth in 4:
		_box(center + Vector3((tooth - 1.5) * 0.038, -0.12, -0.10) * size,
			Vector3(0.025, 0.03, 0.07) * size, BONE)


func _crown(center: Vector3, size: Vector3, salt: int, material: int) -> void:
	_flush()
	var lower := PackedVector3Array()
	var shoulder := PackedVector3Array()
	var sides := 5 + posmod(salt, 3)
	var tip := center + Vector3(size.x * (_noise(salt + 7) - 0.5) * 0.40,
		size.y * (_noise(salt + 13) - 0.5) * 0.40, size.z)
	for side in sides:
		var angle := side * TAU / sides + salt * 0.31
		var radius := 0.73 + _noise(salt + side * 17) * 0.27
		lower.append(center + Vector3(cos(angle) * size.x * radius,
			sin(angle) * size.y * radius, -size.z * (0.30 + _noise(side + salt) * 0.32)))
		shoulder.append(center + Vector3(cos(angle) * size.x * radius * 0.83,
			sin(angle) * size.y * radius * 0.83, size.z * (0.25 + _noise(side + salt + 19) * 0.34)))
	for side in sides:
		var next := (side + 1) % sides
		var tone := 0.72 + _noise(salt + side * 3) * 0.25
		_quad(lower[side], lower[next], shoulder[next], shoulder[side], material, tone)
		_tri(shoulder[side], shoulder[next], tip, material, tone)
		_tri(center - Vector3(0, 0, size.z * 0.30), lower[next], lower[side], material, tone * 0.81)


static func _noise(salt: int) -> float:
	return fposmod(sin(float(salt) * 12.9898 + 4.1414) * 43758.5453, 1.0)
