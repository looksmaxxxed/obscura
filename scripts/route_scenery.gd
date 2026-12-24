extends RefCounted

# All sculptures use +Z up. Broad recipes fit radius 1.30; narrow leaning
# pockets have separate ground/full bounds. RouteDiorama reserves their height.
# Each material is one batched surface for the WHOLE sheet, not for each prop.
enum { STONE, DARK, SOIL, WOOD, METAL, AMBER, BONE, RED, MOSS }
const COLORS := [
	"#8c846d", "#242e27", "#6a5942", "#51432e", "#a78142",
	"#b77b31", "#d0bf94", "#72372b", "#758363",
]
const TEMPLATE_VARIANTS := 6
const WIDTH_SCALE := 1.10
const POCKET_KIND := 8
const POCKET_FOOTPRINT := 2.0
const POCKET_BASE_RADIUS := 0.70
const MOUND_SIDES := 7
const NEEDLE_SIDES := 10
const ARCH_SEGMENTS := 5
# Conservative height bounds across the six cached variants of each recipe.
const RECIPE_HEIGHTS := [
	[2.49, 1.20, 2.54, 1.04, 0.77, 1.04, 0.60, 0.88, 3.10],
	[2.18, 2.60, 0.93, 0.95, 0.89, 1.25, 1.10, 0.49, 2.50],
	[2.12, 2.61, 2.55, 0.61, 1.36, 1.55, 1.23, 1.02, 3.10],
]
static var _templates: Dictionary = {}
static var _silhouettes: Dictionary = {}

var _tools: Array[SurfaceTool] = []
var _materials: Array[Material] = []
var _counts: Array[int] = []
var _pose := Transform3D.IDENTITY
var _salt := 0
var _height_scale := 1.0
var _building_template := false
var _batch_vertices: Array[PackedVector3Array] = []
var _batch_normals: Array[PackedVector3Array] = []
var _batch_colors: Array[PackedColorArray] = []
var _collect_shapes := false
var _piece_vertices := PackedVector3Array()
var _pieces: Array[Dictionary] = []


func _init() -> void:
	for index in COLORS.size():
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(COLORS[index])
		material.vertex_color_use_as_albedo = true
		material.roughness = 0.94
		if index == METAL:
			material.metallic = 0.62
			material.roughness = 0.62
		elif index == AMBER:
			material.roughness = 0.35
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(material)
		_tools.append(surface)
		_materials.append(material)
		_counts.append(0)
		_batch_vertices.append(PackedVector3Array())
		_batch_normals.append(PackedVector3Array())
		_batch_colors.append(PackedColorArray())


func group(chapter: int, kind: int, position: Vector3, size: float, angle: float,
		salt: int, height_scale: float = 1.0) -> void:
	if not _building_template:
		_append_template(chapter, kind, salt, Transform3D(
			Basis(Vector3(0, 0, 1), angle).scaled(
				Vector3(size * WIDTH_SCALE, size * WIDTH_SCALE, size * height_scale)), position))
		return
	_pose = Transform3D(Basis(Vector3(0, 0, 1), angle).scaled(Vector3.ONE * size), position)
	_salt = salt
	_height_scale = height_scale
	if kind == POCKET_KIND:
		_pocket(chapter)
		return
	# Broken, overlapping ground wedges rather than identical round display bases.
	var ground := MOSS if chapter == 1 else SOIL
	_mound(Vector3(-0.24, 0.08, 0), Vector3(0.84, 0.72, 0.13), ground, salt)
	_mound(Vector3(0.40, -0.12, 0), Vector3(0.62, 0.55, 0.12), ground, salt + 19)
	match chapter:
		1:
			match kind:
				0: _crooked_tree()
				1: _stump()
				2: _forest_totem()
				3: _mushrooms(Vector3.ZERO, 1.0, 5)
				4: _deadfall()
				5: _forest_bones()
				6: _forest_roots()
				7: _herbs()
		2:
			match kind:
				0: _crypt()
				1: _columns()
				2: _graveyard()
				3: _sarcophagus()
				4: _graves()
				5: _ossuary()
				6: _grave(Vector3(0, 0, 0.12), 0.95, salt % 3)
				7: _bones()
		3:
			match kind:
				0: _altar()
				1: _chapel()
				2: _statue()
				3: _roots()
				4: _votives()
				5: _reliquary()
				6: _thorn_bush()
				7: _wax_stones()
	# Small chips at the plinth edge tie objects to their physical ground.
	for index in 2:
		var a := index * 1.63 + _noise(index + salt) * 0.4
		_mound(Vector3(cos(a) * 0.80, sin(a) * 0.67, 0.025),
			Vector3(0.14, 0.11, 0.11 + _noise(index + 11) * 0.10),
			MOSS if chapter == 1 else STONE, index + salt)


func _pocket(chapter: int) -> void:
	# Crooked trunks and leaning ruins rise toward the reader, rather than
	# casting their whole height across the next row of printed roads.
	_pose.basis.z = Vector3(0, -0.45, 1)
	_collect_shapes = true
	_mound(Vector3.ZERO, Vector3(0.47, 0.34, 0.08), MOSS if chapter == 1 else SOIL, _salt)
	match chapter:
		1:
			_pocket_pine(Vector3(-0.02, -0.04, 0.08), 2.92, 0.27, _salt)
			_pocket_pine(Vector3(-0.24, 0.08, 0.06), 2.18, 0.20, _salt + 31)
			_pocket_pine(Vector3(0.24, 0.06, 0.06), 1.72, 0.18, _salt + 67)
		2:
			_arch(Vector3(0, 0.02, 0.10), 0.25, 1.75)
			_box(Vector3(0, -0.08, 0.23), Vector3(0.40, 0.54, 0.26), DARK)
			_box(Vector3(0, -0.08, 0.40), Vector3(0.44, 0.58, 0.08), STONE, 0.03)
			for side: float in [-1, 1]:
				_box(Vector3(side * 0.34, 0.08, 0.35), Vector3(0.08, 0.14, 0.50), STONE, side * 0.09)
		3:
			_box(Vector3(0, 0, 0.13), Vector3(0.34, 0.40, 0.18), STONE)
			_tube([Vector3(0, 0, 0.22), Vector3(0, 0.03, 1.10), Vector3(0, 0.03, 1.78)],
				[0.17, 0.22, 0.075], DARK, 6)
			_ellipsoid(Vector3(0, 0.01, 1.96), Vector3(0.11, 0.10, 0.17), STONE, 6)
			for side: float in [-1, 1]:
				_tube([Vector3(side * 0.29, 0.10, 0.10), Vector3(side * 0.28, 0.10, 1.62),
					Vector3(side * 0.30, 0.10, 3.0)], [0.07, 0.045, 0.002], STONE, 5)
				_tube([Vector3(side * 0.10, -0.01, 1.55), Vector3(side * 0.22, -0.05, 1.22),
					Vector3(side * 0.12, -0.10, 1.04)], [0.045, 0.035, 0.02], STONE, 4)
				var thorn: Array[Vector3] = [Vector3(side * 0.40, 0.14, 0.08),
					Vector3(side * 0.33, 0.17, 0.52), Vector3(side * 0.36, 0.13, 1.12)]
				_tube(thorn, [0.045, 0.025, 0.002], DARK, 4)
				_tube([thorn[1], Vector3(side * 0.46, 0.12, 0.78)], [0.025, 0.002], DARK, 4)
	_start_piece()
	_collect_shapes = false


func _pocket_pine(center: Vector3, height: float, width: float, salt: int) -> void:
	var lean := Vector3(sin(salt * 0.71) * 0.05, cos(salt * 0.51) * 0.035, 0)
	_tube([center, center + lean * 0.6 + Vector3(0, 0, height * 0.54),
		center + lean + Vector3(0, 0, height)], [0.045, 0.025, 0.002], WOOD, 5)
	var tiers := 4 if height > 2.5 else 3
	for tier in tiers:
		var t := 0.32 + tier * 0.19
		_needle_whorl(center + lean * t + Vector3(0, 0, height * t),
			Vector2(width, width * 0.82) * (1.0 - tier * 0.20),
			0.11 * (1.0 - tier * 0.12), salt + tier)


func set_pose(pose: Transform3D) -> void:
	_pose = pose


func _append_template(chapter: int, kind: int, salt: int, pose: Transform3D) -> void:
	# A finite local-space cache; bulk packed-array transforms run natively.
	# append_from multiplies normals by the vertex basis, which is incorrect for
	# these nonuniform heights, so transform normals by inverse transpose explicitly.
	var parts := _template(chapter, kind, salt)
	var normal_pose := Transform3D(pose.basis.inverse().transposed(), Vector3.ZERO)
	for index in parts.size():
		var arrays: Array = parts[index]
		if arrays[Mesh.ARRAY_VERTEX] == null:
			continue
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		_batch_vertices[index].append_array(pose * vertices)
		_batch_normals[index].append_array(normal_pose * normals)
		_batch_colors[index].append_array(arrays[Mesh.ARRAY_COLOR])


func triangle_cost(chapter: int, kind: int, salt: int) -> int:
	var total := 0
	for arrays: Array in _template(chapter, kind, salt):
		if arrays[Mesh.ARRAY_VERTEX] != null:
			total += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return total


func silhouettes(chapter: int, kind: int, salt: int) -> Array[Dictionary]:
	var key := Vector3i(chapter, kind, posmod(salt, TEMPLATE_VARIANTS))
	_template(chapter, kind, salt)
	return _silhouettes[key]


func _template(chapter: int, kind: int, salt: int) -> Array:
	var key := Vector3i(chapter, kind, posmod(salt, TEMPLATE_VARIANTS))
	if not _templates.has(key):
		var builder = get_script().new()
		builder._building_template = true
		builder.group(chapter, kind, Vector3.ZERO, 1.0, 0.0, key.z)
		var parts: Array = []
		for tool: SurfaceTool in builder._tools:
			parts.append(tool.commit_to_arrays())
		_templates[key] = parts
		var shapes: Array[Dictionary] = []
		var width := Transform3D(Basis.IDENTITY.scaled(Vector3(WIDTH_SCALE, WIDTH_SCALE, 1)), Vector3.ZERO)
		for piece: Dictionary in builder._pieces:
			shapes.append({"points": width * (piece.points as PackedVector3Array),
				"faces": width * (piece.faces as PackedVector3Array)})
		_silhouettes[key] = shapes
	return _templates[key]


func bank(chapter: int, points: Array[Vector3], widths: Array[float], heights: Array[float]) -> void:
	_pose = Transform3D.IDENTITY
	_height_scale = 1.0
	var sections: Array[PackedVector3Array] = []
	for index in points.size():
		var section := PackedVector3Array()
		var tangent := points[mini(index + 1, points.size() - 1)] - points[maxi(0, index - 1)]
		var across := Vector3(-tangent.y, tangent.x, 0).normalized()
		var taper := 0.15 if index == 0 or index == points.size() - 1 else 1.0
		var width := widths[index] * taper
		var height := heights[index] * taper
		for rib in 5:
			var x := (rib - 2) * 0.5
			var rise := 1.0 - absf(x)
			section.append(points[index] + across * x * width + Vector3(0, 0, height * rise))
		sections.append(section)
	var material := SOIL if chapter <= 2 else DARK
	for index in sections.size() - 1:
		for rib in 4:
			_quad(sections[index][rib], sections[index + 1][rib],
				sections[index + 1][rib + 1], sections[index][rib + 1],
				MOSS if chapter == 1 and (index + rib) % 7 == 0 else material,
				0.78 + _noise(index + rib * 11) * 0.20)


func set_material(index: int, material: Material) -> void:
	_materials[index] = material
	_tools[index].set_material(material)


func finish(parent: Node3D, label: String = "HandSculptedChapterTerrain") -> void:
	var mesh := ArrayMesh.new()
	for index in _tools.size():
		if not _batch_vertices[index].is_empty():
			var arrays: Array
			if _counts[index] > 0:
				arrays = _tools[index].commit_to_arrays()
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
				vertices.append_array(_batch_vertices[index])
				normals.append_array(_batch_normals[index])
				colors.append_array(_batch_colors[index])
				arrays[Mesh.ARRAY_VERTEX] = vertices
				arrays[Mesh.ARRAY_NORMAL] = normals
				arrays[Mesh.ARRAY_COLOR] = colors
			else:
				arrays = []
				arrays.resize(Mesh.ARRAY_MAX)
				arrays[Mesh.ARRAY_VERTEX] = _batch_vertices[index]
				arrays[Mesh.ARRAY_NORMAL] = _batch_normals[index]
				arrays[Mesh.ARRAY_COLOR] = _batch_colors[index]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(mesh.get_surface_count() - 1, _materials[index])
		elif _counts[index] > 0:
			_tools[index].index()
			_tools[index].commit(mesh)
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.layers = 2
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(instance)


func _start_piece() -> void:
	if not _collect_shapes or _piece_vertices.is_empty():
		return
	var unique: Dictionary = {}
	for point in _piece_vertices:
		unique[point] = true
	_pieces.append({"points": PackedVector3Array(unique.keys()), "faces": _piece_vertices.duplicate()})
	_piece_vertices.clear()


func _tri(a: Vector3, b: Vector3, c: Vector3, material: int, tone: float = 1.0) -> void:
	a = Vector3(a.x, a.y, a.z * _height_scale)
	b = Vector3(b.x, b.y, b.z * _height_scale)
	c = Vector3(c.x, c.y, c.z * _height_scale)
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 0.000000000001:
		return
	var normal_basis := _pose.basis.inverse().transposed() if _collect_shapes else _pose.basis
	normal = (normal_basis * normal).normalized()
	var surface := _tools[material]
	# Mathematical outward normals, Godot clockwise front faces.
	for point in [a, c, b]:
		surface.set_normal(normal)
		surface.set_color(Color(tone, tone, tone))
		var transformed: Vector3 = _pose * point
		surface.add_vertex(transformed)
		if _collect_shapes:
			_piece_vertices.append(transformed)
	_counts[material] += 3


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, material: int,
		tone: float = 1.0) -> void:
	_tri(a, b, c, material, tone)
	_tri(a, c, d, material, tone)


func _box(center: Vector3, size: Vector3, material: int, angle: float = 0.0,
		tone: float = 1.0) -> void:
	_start_piece()
	var points: Array[Vector3] = []
	var basis := Basis(Vector3(0, 0, 1), angle)
	for z in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			for x in [-1.0, 1.0]:
				points.append(center + basis * (Vector3(x, y, z) * size * 0.5))
	for face in [[0, 2, 3, 1], [4, 5, 7, 6], [0, 1, 5, 4],
			[2, 6, 7, 3], [0, 4, 6, 2], [1, 3, 7, 5]]:
		_quad(points[face[0]], points[face[1]], points[face[2]], points[face[3]], material, tone)


func _tube(path: Array[Vector3], radii: Array[float], material: int,
		sides: int = 7, tone: float = 1.0) -> void:
	_start_piece()
	var rings: Array[PackedVector3Array] = []
	for index in path.size():
		var tangent := (path[mini(index + 1, path.size() - 1)] -
			path[maxi(0, index - 1)]).normalized()
		var reference := Vector3(0, 0, 1) if absf(tangent.z) < 0.95 else Vector3(0, 1, 0)
		var u := tangent.cross(reference).normalized()
		var v := tangent.cross(u).normalized()
		var ring := PackedVector3Array()
		for side in sides:
			var angle := TAU * side / sides
			ring.append(path[index] + radii[index] * (u * cos(angle) + v * sin(angle)))
		rings.append(ring)
	for row in rings.size() - 1:
		for side in sides:
			var next := (side + 1) % sides
			_quad(rings[row][side], rings[row][next], rings[row + 1][next],
				rings[row + 1][side], material, tone)
	for side in sides:
		var next := (side + 1) % sides
		_tri(path[0], rings[0][next], rings[0][side], material, tone)
		_tri(path[-1], rings[-1][side], rings[-1][next], material, tone)


func _mound(center: Vector3, size: Vector3, material: int, salt: int) -> void:
	_start_piece()
	var bottom := PackedVector3Array()
	var rim := PackedVector3Array()
	var crown := PackedVector3Array()
	var sides := MOUND_SIDES if _building_template else 11
	for index in sides:
		var a := TAU * index / float(sides)
		var radius := 0.85 + _noise(salt + index * 3) * 0.15
		bottom.append(center + Vector3(cos(a) * size.x * radius, sin(a) * size.y * radius, 0))
		rim.append(center + Vector3(cos(a) * size.x * radius * 0.87,
			sin(a) * size.y * radius * 0.87, size.z * (0.45 + _noise(index + salt) * 0.23)))
		crown.append(center + Vector3(cos(a) * size.x * 0.45,
			sin(a) * size.y * 0.45, size.z * (0.82 + _noise(index + salt + 7) * 0.18)))
	for index in sides:
		var next := (index + 1) % sides
		var tone := 0.86 + _noise(index + salt) * 0.20
		_quad(bottom[index], bottom[next], rim[next], rim[index], material, tone)
		_quad(rim[index], rim[next], crown[next], crown[index], material, tone)
		_tri(crown[index], crown[next], center + Vector3(0, 0, size.z * 0.93), material, tone)
		_tri(center, bottom[next], bottom[index], material, 0.8)


func _ellipsoid(center: Vector3, size: Vector3, material: int, sides: int = 10) -> void:
	_start_piece()
	if _building_template:
		sides = mini(sides, 8)
	var latitudes := 4 if _building_template else 6
	var rings: Array[PackedVector3Array] = []
	for row in range(1, latitudes):
		var latitude := PI * row / float(latitudes)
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


func _arch(center: Vector3, half: float, spring: float, broken: bool = false) -> void:
	for side in [-1.0, 1.0]:
		for course in 4:
			_box(center + Vector3(side * half, 0, (course + 0.5) * spring / 4.0),
				Vector3(0.24, 0.34, spring / 4.0 - 0.014), STONE, 0, 0.86 + course * 0.045)
		_box(center + Vector3(side * half, 0, 0.075), Vector3(0.40, 0.49, 0.15), DARK)
		var segments := ARCH_SEGMENTS if _building_template else 7
		for segment in segments:
			if broken and side > 0 and segment >= (3 if _building_template else 4):
				continue
			var a := (PI / 3.0) * (segment + 0.035) / float(segments)
			var b := (PI / 3.0) * (segment + 0.965) / float(segments)
			var points: Array[Vector3] = []
			for depth in [-0.17, 0.17]:
				for radius in [half * 2.0 - 0.12, half * 2.0 + 0.12]:
					for theta in [a, b]:
						points.append(center + Vector3(side * (-half + radius * cos(theta)),
							depth, spring + radius * sin(theta)))
			_start_piece()
			for face in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1],
					[2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
				# Mirroring a voussoir also reverses its face orientation.
				var f: Array = face.duplicate()
				if side > 0:
					f.reverse()
				_quad(points[f[0]], points[f[1]], points[f[2]], points[f[3]],
					STONE, 0.83 + _noise(segment + _salt) * 0.24)


func _crooked_tree() -> void:
	var lean := -1.0 if _salt % 2 == 0 else 1.0
	var trunk: Array[Vector3] = [Vector3(0, 0, 0.12), Vector3(-0.20 * lean, 0.04, 0.72),
		Vector3(0.12 * lean, 0.08, 1.29), Vector3(-0.13 * lean, 0.15, 1.91),
		Vector3(0.13 * lean, 0.11, 2.48)]
	_tube(trunk, [0.24, 0.17, 0.13, 0.075, 0.009], WOOD, 8)
	for index in 5:
		var a := index * 2.40 + _salt * 0.31
		var origin := trunk[1 + index % 3]
		var end := origin + Vector3(cos(a) * 0.76, sin(a) * 0.66, 0.24)
		var elbow := origin.lerp(end, 0.57) - Vector3(0, 0, 0.12)
		_tube([origin, elbow, end], [0.070, 0.037, 0.004], WOOD, 6)
		_tube([elbow, end + Vector3(-cos(a) * 0.12, sin(a) * 0.10, 0.29)],
			[0.025, 0.003], WOOD, 5)
		if index % 3 == 0:
			_mound(elbow - Vector3(0, 0, 0.02), Vector3(0.22, 0.14, 0.10), MOSS, index)
	# Separate, torn whorls on a crooked spine, never a stack of cone primitives.
	for tier in 4:
		var origin := trunk[1 + mini(2, tier)]
		origin.z = 0.72 + tier * 0.39
		origin += Vector3(0.06 * sin(_salt + tier), -0.035 * tier, 0)
		_needle_whorl(origin, Vector2(0.78 - tier * 0.14, 0.64 - tier * 0.11),
			0.27 - tier * 0.025, _salt * 19 + tier)
	# One lower companion breaks the silhouette into a small asymmetric grove.
	var sapling := Vector3(0.56 * lean, -0.29, 0.12)
	_tube([sapling, sapling + Vector3(-0.09 * lean, 0.04, 0.74),
		sapling + Vector3(-0.15 * lean, 0.07, 1.37)], [0.105, 0.057, 0.004], WOOD, 6)
	for tier in 2:
		_needle_whorl(sapling + Vector3(-0.09 * lean, 0.03, 0.58 + tier * 0.36),
			Vector2(0.31 - tier * 0.08, 0.28 - tier * 0.07), 0.17, _salt + tier + 71)
	_young_pine(Vector3(-0.54 * lean, -0.40, 0.10), 0.66, _salt + 113)
	_young_pine(Vector3(0.40 * lean, 0.44, 0.10), 0.55, _salt + 167)
	for index in 5:
		var a := index * 2.4
		_tube([trunk[0] + Vector3(0, 0, 0.30), Vector3(cos(a) * 0.41, sin(a) * 0.33, 0.14),
			Vector3(cos(a) * 0.90, sin(a) * 0.74, 0.06)], [0.13, 0.055, 0.008], WOOD, 6)
	_mound(Vector3(-0.15 * lean, -0.08, 0.20), Vector3(0.29, 0.25, 0.15), MOSS, _salt)
	_mushrooms(Vector3(0.48, -0.45, 0.10), 0.37, 3)
	_ellipsoid(Vector3(-0.12 * lean, -0.125, 1.03), Vector3(0.06, 0.035, 0.13), AMBER, 6)


func _young_pine(center: Vector3, size: float, salt: int) -> void:
	var lean := Vector3(sin(salt) * 0.15, cos(salt * 0.7) * 0.09, 0)
	_tube([center, center + (lean + Vector3(0, 0, 0.84)) * size,
		center + (lean * 0.6 + Vector3(0, 0, 1.88)) * size],
		[0.12 * size, 0.075 * size, 0.003 * size], WOOD, 6)
	for tier in 3:
		_needle_whorl(center + (lean + Vector3(0, 0, 0.66 + tier * 0.42)) * size,
			Vector2(0.57 - tier * 0.14, 0.48 - tier * 0.12) * size,
			0.23 * size, salt + tier)


func _needle_whorl(center: Vector3, radius: Vector2, depth: float, salt: int) -> void:
	_start_piece()
	var inner := PackedVector3Array()
	var shoulder := PackedVector3Array()
	var torn := PackedVector3Array()
	var underside := PackedVector3Array()
	var sides := NEEDLE_SIDES if _building_template else 16
	for segment in sides:
		var a := TAU * segment / float(sides) + salt * 0.31
		var spread := 0.70 + 0.30 * _noise(salt * 13 + segment)
		if segment % 3 == 0:
			spread *= 0.63
		var direction := Vector3(cos(a) * radius.x, sin(a) * radius.y, 0)
		inner.append(center + direction * 0.16 + Vector3(0, 0, depth * 0.82))
		shoulder.append(center + direction * 0.66 + Vector3(0, 0, depth * (0.25 + 0.30 * _noise(segment + salt))))
		torn.append(center + direction * spread - Vector3(0, 0, depth * (0.44 + 0.40 * _noise(salt + segment * 7))))
		underside.append(center + direction * 0.38 - Vector3(0, 0, depth * 0.30))
	for segment in sides:
		var next := (segment + 1) % sides
		var tone := 0.56 + 0.40 * _noise(salt + segment * 3)
		_tri(center + Vector3(0, 0, depth * 0.95), inner[segment], inner[next], MOSS, tone)
		_quad(inner[segment], shoulder[segment], shoulder[next], inner[next], MOSS, tone)
		_quad(shoulder[segment], torn[segment], torn[next], shoulder[next], MOSS, tone * 0.83)
		_quad(torn[next], torn[segment], underside[segment], underside[next], DARK, 0.78)
		_tri(center - Vector3(0, 0, depth * 0.31), underside[next], underside[segment], DARK, 0.65)


func _columns() -> void:
	# A broken, walk-through vault has a readable mass at ordinary map distance.
	_arch(Vector3(0, -0.27, 0.12), 0.47, 1.30, true)
	_arch(Vector3(0, 0.29, 0.12), 0.47, 1.30)
	_arch(Vector3(0, 0.02, 0.12), 0.47, 1.30, _salt % 2 == 0)
	for side: float in [-1, 1]:
		_box(Vector3(side * 0.53, 0.01, 0.80), Vector3(0.15, 0.88, 1.10), DARK)
		_box(Vector3(side * 0.50, 0.02, 1.52), Vector3(0.26, 0.88, 0.17), STONE, side * 0.05)
	for slab in 3:
		_box(Vector3(-0.38 + slab * 0.31, -0.35 + slab % 2 * 0.51, 0.20),
			Vector3(0.39, 0.33, 0.18), STONE, -0.24 + slab * 0.17, 0.82 + slab * 0.07)
	_box(Vector3(0, 0.04, 0.35), Vector3(0.52, 0.78, 0.36), DARK)
	_box(Vector3(0, 0.04, 0.57), Vector3(0.61, 0.88, 0.12), STONE, 0.07)


func _mushrooms(center: Vector3, size: float, count: int) -> void:
	for index in count:
		var a := index * 2.39
		var foot := center + Vector3(cos(a) * 0.56, sin(a) * 0.46, 0.13) * size
		var height := (0.32 + _noise(_salt + index) * 0.46) * size
		var cap := foot + Vector3(0.07, -0.03, height)
		var width := (0.20 + _noise(_salt + index * 7) * 0.13) * size
		_tube([foot, cap], [0.045 * size, 0.032 * size], BONE, 6)
		_ellipsoid(cap, Vector3(width, width * 0.85, width * 0.39), AMBER if index % 2 else WOOD, 8)
		_band(cap - Vector3(0, 0, width * 0.05), width * 0.77, width * 0.12, 0.012 * size, BONE, 8)


func _stump() -> void:
	_tube([Vector3(0, 0, 0.12), Vector3(-0.06, 0.03, 0.62), Vector3(0.08, 0, 1.08)],
		[0.47, 0.33, 0.38], WOOD, 9)
	_mound(Vector3(0.08, 0, 1.08), Vector3(0.31, 0.30, 0.025), SOIL, _salt)
	for ring in 3:
		_band(Vector3(0.08, 0, 1.10), 0.07 + ring * 0.08, 0.014, 0.014, DARK, 12)
	for index in 5:
		var a := index * 2.4
		_tube([Vector3(0, 0, 0.53), Vector3(cos(a) * 0.42, sin(a) * 0.35, 0.17),
			Vector3(cos(a) * 0.87, sin(a) * 0.74, 0.06)], [0.13, 0.09, 0.009], WOOD, 6)
	_mound(Vector3(-0.24, -0.22, 0.48), Vector3(0.23, 0.19, 0.15), MOSS, _salt)
	_mushrooms(Vector3(0.37, -0.35, 0.12), 0.47, 3)


func _deadfall() -> void:
	_tube([Vector3(-0.77, -0.24, 0.31), Vector3(0.02, 0.03, 0.40),
		Vector3(0.74, 0.26, 0.26)], [0.22, 0.26, 0.16], WOOD, 8)
	_tube([Vector3(-0.775, -0.24, 0.31), Vector3(-0.78, -0.24, 0.31)],
		[0.17, 0.17], SOIL, 8)
	for index in 3:
		var foot := Vector3((index - 1) * 0.38, index * 0.13 - 0.10, 0.42)
		_tube([foot, foot + Vector3(-0.12, 0.31, 0.27),
			foot + Vector3(-0.28, 0.44, 0.34)], [0.07, 0.04, 0.008], WOOD, 6)
		_mound(foot, Vector3(0.20, 0.22, 0.11), MOSS, index)
	_mushrooms(Vector3(0.28, -0.40, 0.10), 0.42, 3)


func _deer_skull(center: Vector3, size: float) -> void:
	_ellipsoid(center, Vector3(0.25, 0.20, 0.28) * size, BONE, 8)
	_tube([center + Vector3(0, -0.08, -0.04) * size,
		center + Vector3(0, -0.38, -0.24) * size], [0.17 * size, 0.075 * size], BONE, 6)
	for side in [-1.0, 1.0]:
		_ellipsoid(center + Vector3(side * 0.17, -0.14, 0.025) * size,
			Vector3(0.07, 0.07, 0.085) * size, DARK, 6)
		var antler: Array[Vector3] = [center + Vector3(side * 0.15, 0, 0.20) * size,
			center + Vector3(side * 0.43, 0.06, 0.50) * size,
			center + Vector3(side * 0.67, 0.12, 0.75) * size,
			center + Vector3(side * 0.76, 0.07, 1.04 - (0.16 if side < 0 else 0.0)) * size]
		_tube(antler, [0.065 * size, 0.045 * size, 0.026 * size, 0.003 * size], BONE, 6)
		for tine in 2:
			_tube([antler[tine + 1], antler[tine + 1] + Vector3(-side * 0.16, -0.06, 0.34) * size],
				[0.034 * size, 0.003 * size], BONE, 5)


func _forest_totem() -> void:
	_tube([Vector3(0, 0.04, 0.13), Vector3(-0.06, 0.08, 1.57)],
		[0.24, 0.17], WOOD, 7)
	for band in 3:
		_band(Vector3(-0.02, 0.06, 0.38 + band * 0.33), 0.21, 0.045, 0.07, MOSS, 8)
		_box(Vector3(-0.02, -0.155, 0.52 + band * 0.30), Vector3(0.10, 0.025, 0.15), BONE, band * 0.17)
	_deer_skull(Vector3(-0.03, -0.06, 1.59), 0.86)
	for side in [-1.0, 1.0]:
		_tube([Vector3(side * 0.10, 0.04, 0.32), Vector3(side * 0.70, 0.18, 0.10)],
			[0.10, 0.014], WOOD, 6)
	_mushrooms(Vector3(0.45, -0.40, 0.09), 0.38, 2)


func _forest_bones() -> void:
	_bones()
	_deer_skull(Vector3(0.27, 0.17, 0.33), 0.64)
	_mound(Vector3(-0.34, 0.22, 0.13), Vector3(0.37, 0.29, 0.10), MOSS, _salt)


func _forest_roots() -> void:
	for index in 5:
		var a := index * 2.4
		var elbow := Vector3(cos(a + 0.3) * 0.42, sin(a + 0.3) * 0.35, 0.28)
		_tube([Vector3(0, 0, 0.48), elbow, Vector3(cos(a) * 0.91, sin(a) * 0.75, 0.06)],
			[0.14, 0.09, 0.009], WOOD, 6)
		_mound(elbow, Vector3(0.18, 0.14, 0.07), MOSS, index)
	_mushrooms(Vector3(-0.31, -0.30, 0.12), 0.40, 3)


func _herbs() -> void:
	for index in 9:
		var a := index * 2.4
		var foot := Vector3(cos(a) * 0.46, sin(a) * 0.38, 0.12)
		var tip := foot + Vector3(cos(a) * 0.18, sin(a) * 0.15, 0.43 + index % 3 * 0.16)
		_tube([foot, foot.lerp(tip, 0.55), tip], [0.024, 0.018, 0.002], MOSS, 5)
		for side in [-1.0, 1.0]:
			var middle := foot.lerp(tip, 0.55)
			_tri(middle, middle + Vector3(side * 0.20, 0.07, 0.12),
				middle + Vector3(0, 0, 0.18), MOSS, 1.1)
	_mushrooms(Vector3(-0.23, -0.35, 0.09), 0.35, 2)


func _crypt() -> void:
	_box(Vector3(0, 0.07, 0.23), Vector3(1.65, 1.25, 0.22), DARK)
	_box(Vector3(0, 0.42, 0.85), Vector3(1.37, 0.21, 1.06), STONE)
	for side in [-1.0, 1.0]:
		_box(Vector3(side * 0.63, 0.04, 0.90), Vector3(0.24, 0.97, 1.16), STONE)
		_box(Vector3(side * 0.67, -0.38, 0.94), Vector3(0.20, 0.21, 1.31), DARK)
	# Portal has real depth between jambs, not a black decal on a solid box.
	_box(Vector3(0, 0.27, 0.78), Vector3(0.86, 0.05, 0.90), DARK)
	_arch(Vector3(0, -0.38, 0.34), 0.40, 0.64)
	for side in [-1.0, 1.0]:
		var top := Vector3(0, -0.55, 2.17)
		var eave := Vector3(side * 0.87, -0.55, 1.46)
		var back := Vector3(side * 0.87, 0.65, 1.46)
		var ridge := Vector3(0, 0.65, 2.17)
		if side > 0:
			_quad(top, eave, back, ridge, DARK)
		else:
			_quad(eave, top, ridge, back, DARK)
		for line in 4:
			var a := top.lerp(eave, (line + 1) / 5.0)
			_tube([a, a + Vector3(0, 1.18, 0)], [0.018, 0.018], MOSS, 5)
	_tri(Vector3(-0.87, -0.55, 1.46), Vector3(0.87, -0.55, 1.46),
		Vector3(0, -0.55, 2.17), STONE)
	_box(Vector3(0, -0.57, 1.66), Vector3(0.15, 0.055, 0.23), METAL)
	_grave(Vector3(-0.72, -0.49, 0.12), 0.42, 0)
	_grave(Vector3(0.69, -0.43, 0.12), 0.40, 2)


func _grave(center: Vector3, size: float, variant: int) -> void:
	_box(center + Vector3(0, -0.13, 0.03) * size, Vector3(0.63, 1.06, 0.12) * size, DARK)
	_box(center + Vector3(0, 0.23, 0.39) * size, Vector3(0.50, 0.16, 0.68) * size,
		STONE, 0.04 if variant == 1 else -0.035)
	if variant == 0:
		_ellipsoid(center + Vector3(0, 0.23, 0.73) * size,
			Vector3(0.25, 0.085, 0.22) * size, STONE)
	elif variant == 1:
		_box(center + Vector3(0, 0.23, 0.78) * size, Vector3(0.36, 0.18, 0.25) * size,
			STONE, PI * 0.25)
	else:
		for side in [-1.0, 1.0]:
			_tube([center + Vector3(side * 0.24, 0.23, 0.66) * size,
				center + Vector3(0, 0.23, 0.99) * size], [0.075 * size, 0.055 * size], STONE)
	for line in 3:
		_box(center + Vector3(0, 0.141, 0.39 + line * 0.09) * size,
			Vector3(0.26 - line * 0.045, 0.016, 0.018) * size, DARK)
	_box(center + Vector3(0, -0.13, 0.102) * size, Vector3(0.12, 0.56, 0.015) * size, MOSS)


func _graveyard() -> void:
	_grave(Vector3(-0.42, 0.10, 0.13), 0.83, 0)
	_grave(Vector3(0.40, 0.17, 0.13), 0.72, 2)
	for side in [-1.0, 1.0]:
		var x: float = side * 0.88
		for index in 5:
			var y := -0.66 + index * 0.31
			_mound(Vector3(x, y, 0.02), Vector3(0.08, 0.08, 0.14), STONE, index)
			_tube([Vector3(x, y, 0.08), Vector3(x, y, 0.76 + index % 2 * 0.08)],
				[0.025, 0.015], METAL, 6)
			_ellipsoid(Vector3(x, y, 0.78 + index % 2 * 0.08),
				Vector3(0.035, 0.035, 0.065), METAL, 6)
		_tube([Vector3(x, -0.69, 0.42), Vector3(x, 0.64, 0.42)], [0.02, 0.02], METAL)
		_tube([Vector3(x, -0.69, 0.66), Vector3(x, 0.64, 0.66)], [0.02, 0.02], METAL)


func _sarcophagus() -> void:
	_box(Vector3(0, 0, 0.32), Vector3(1.45, 0.79, 0.35), DARK)
	for side in [-1.0, 1.0]:
		_box(Vector3(0, side * 0.36, 0.59), Vector3(1.42, 0.12, 0.29), STONE)
		_box(Vector3(side * 0.66, 0, 0.59), Vector3(0.12, 0.78, 0.29), STONE)
		_box(Vector3(side * 0.38, 0, 0.81 + side * 0.035),
			Vector3(0.63, 0.89, 0.16), STONE, side * 0.08)
		_box(Vector3(side * 0.38, -0.02, 0.90 + side * 0.035),
			Vector3(0.33, 0.43, 0.02), METAL, side * 0.08)
	for index in 4:
		var x := -0.19 + index * 0.13
		_tube([Vector3(x, -0.22, 0.61), Vector3(x + 0.06, 0.22, 0.65)], [0.022, 0.018], BONE)


func _graves() -> void:
	_grave(Vector3(-0.42, 0.22, 0.13), 0.71, 0)
	_grave(Vector3(0.40, 0.10, 0.13), 0.83, 1)
	_mound(Vector3(-0.30, -0.34, 0.13), Vector3(0.46, 0.30, 0.15), SOIL, _salt)


func _skull(center: Vector3, size: float) -> void:
	_ellipsoid(center, Vector3(0.15, 0.12, 0.17) * size, BONE)
	for side in [-1.0, 1.0]:
		_ellipsoid(center + Vector3(side * 0.060, -0.109, 0.03) * size,
			Vector3(0.042, 0.021, 0.055) * size, DARK, 8)
	_box(center + Vector3(0, -0.05, -0.14) * size, Vector3(0.18, 0.12, 0.07) * size, BONE)
	for tooth in 4:
		_box(center + Vector3((tooth - 1.5) * 0.038, -0.12, -0.10) * size,
			Vector3(0.025, 0.03, 0.07) * size, BONE)


func _ossuary() -> void:
	for row in 3:
		for column in 4:
			var x := (column - 1.5) * 0.38
			var z := 0.29 + row * 0.32
			_box(Vector3(x, 0.23, z), Vector3(0.35, 0.30, 0.29), DARK)
			_box(Vector3(x, 0.045, z - 0.13), Vector3(0.37, 0.12, 0.06), STONE)
			if (column + row) % 2 == 0:
				_skull(Vector3(x, 0.025, z + 0.03), 0.68)
	_box(Vector3(0, 0.22, 1.18), Vector3(1.66, 0.49, 0.13), STONE)


func _bones() -> void:
	_skull(Vector3(-0.28, -0.20, 0.31), 1.0)
	for index in 4:
		var a := index * 1.81
		var start := Vector3(cos(a) * 0.52, sin(a) * 0.42, 0.21)
		var end := start + Vector3(-cos(a) * 0.61, sin(a + 0.4) * 0.25, 0.07)
		_tube([start, end], [0.045, 0.034], BONE)
		_ellipsoid(start, Vector3(0.07, 0.06, 0.06), BONE, 8)


func _altar() -> void:
	for step in 3:
		_box(Vector3(0, 0.08, 0.13 + step * 0.105),
			Vector3(1.73 - step * 0.20, 1.20 - step * 0.15, 0.10), DARK, 0, 0.92 + step * 0.06)
	for side in [-1.0, 1.0]:
		_box(Vector3(side * 0.48, 0.02, 0.62), Vector3(0.24, 0.59, 0.62), STONE)
		_tube([Vector3(side * 0.48, -0.29, 0.40), Vector3(side * 0.48, -0.29, 0.91)],
			[0.055, 0.045], METAL)
	_box(Vector3(0, -0.03, 0.99), Vector3(1.55, 0.91, 0.20), STONE)
	_box(Vector3(0, -0.04, 1.10), Vector3(1.34, 0.73, 0.035), RED)
	_arch(Vector3(0, 0.47, 0.23), 0.57, 0.80, true)
	_band(Vector3(0, -0.10, 1.13), 0.23, 0.045, 0.02, METAL)
	_tube([Vector3(-0.57, 0.14, 1.13), Vector3(-0.18, -0.12, 1.14),
		Vector3(0.47, -0.24, 1.13)], [0.024, 0.017, 0.008], DARK)
	_skull(Vector3(0.35, 0.04, 1.27), 0.68)
	for side in [-1.0, 1.0]:
		_tube([Vector3(side * 0.87, 0.31, 0.16), Vector3(side * 0.82, 0.35, 0.94),
			Vector3(side * 0.91, 0.30, 1.73)], [0.15, 0.09, 0.015], DARK)
		_tube([Vector3(side * 0.86, 0.25, 0.38), Vector3(side * 0.78, 0.25, 0.92),
			Vector3(side * 0.90, 0.28, 1.69)], [0.019, 0.012, 0.002], METAL)


func _chapel() -> void:
	_box(Vector3(0, 0.12, 0.23), Vector3(1.48, 1.24, 0.22), DARK)
	_box(Vector3(0, 0.53, 0.99), Vector3(1.22, 0.17, 1.35), STONE)
	for side in [-1.0, 1.0]:
		_box(Vector3(side * 0.59, 0.13, 0.99), Vector3(0.18, 0.94, 1.35), STONE)
		_box(Vector3(side * 0.43, -0.38, 0.93), Vector3(0.18, 0.19, 1.24), DARK)
		var roof: Array[Vector3] = [Vector3(0, -0.51, 2.13), Vector3(side * 0.78, -0.51, 1.58),
			Vector3(side * 0.78, 0.72, 1.58), Vector3(0, 0.72, 2.13)]
		if side < 0:
			roof.reverse()
		_quad(roof[0], roof[1], roof[2], roof[3], RED if side < 0 else DARK)
		_tube([Vector3(side * 0.76, -0.52, 1.58), Vector3(0, -0.52, 2.14)],
			[0.026, 0.020], METAL, 5)
		_candle(Vector3(side * 0.66, -0.56, 0.15), 0.45 + side * 0.12, side < 0)
	_arch(Vector3(0, -0.38, 0.32), 0.30, 0.64)
	_box(Vector3(0, 0.40, 0.78), Vector3(0.71, 0.08, 0.88), DARK)
	_tube([Vector3(0, -0.05, 2.10), Vector3(0, -0.05, 2.60)], [0.036, 0.029], METAL, 6)
	_tube([Vector3(-0.17, -0.05, 2.42), Vector3(0.17, -0.05, 2.42)],
		[0.028, 0.028], METAL, 6)


func _statue() -> void:
	_box(Vector3(0, 0, 0.23), Vector3(1.02, 0.92, 0.24), DARK)
	_box(Vector3(0, 0, 0.40), Vector3(0.77, 0.68, 0.13), STONE)
	_tube([Vector3(0, 0.05, 0.47), Vector3(0, 0.06, 1.13), Vector3(0, 0.05, 1.77)],
		[0.37, 0.25, 0.33], STONE, 8)
	_ellipsoid(Vector3(0, 0.03, 2.04), Vector3(0.26, 0.24, 0.38), STONE, 8)
	_ellipsoid(Vector3(0, -0.175, 2.02), Vector3(0.16, 0.08, 0.22), DARK, 8)
	for fold in 5:
		var a := -PI + fold * PI / 4.0
		_tube([Vector3(cos(a) * 0.32, sin(a) * 0.29, 0.48),
			Vector3(cos(a) * 0.22, sin(a) * 0.22, 1.10),
			Vector3(cos(a) * 0.29, sin(a) * 0.24, 1.70)], [0.028, 0.024, 0.019], BONE, 5)
	for side in [-1.0, 1.0]:
		_tube([Vector3(side * 0.25, 0, 1.65), Vector3(side * 0.44, -0.19, 1.26),
			Vector3(side * 0.12, -0.38, 1.51)], [0.13, 0.10, 0.065], STONE, 7)
		_candle(Vector3(side * 0.64, -0.31, 0.13), 0.43 + side * 0.17)
	_box(Vector3(0, -0.39, 1.53), Vector3(0.17, 0.13, 0.28), METAL, 0.12)
	for side: float in [-1, 1]:
		_box(Vector3(side * 0.74, 0.34, 0.24), Vector3(0.26, 0.28, 0.25), DARK)
		_tube([Vector3(side * 0.74, 0.34, 0.32), Vector3(side * 0.72, 0.35, 1.42),
			Vector3(side * 0.76, 0.33, 2.50)], [0.12, 0.073, 0.004], STONE, 6)
		var vine: Array[Vector3] = [Vector3(side * 0.47, 0.27, 0.13),
			Vector3(side * 0.37, 0.22, 0.84), Vector3(side * 0.48, 0.20, 1.63),
			Vector3(side * 0.33, 0.23, 2.30)]
		_tube(vine, [0.065, 0.049, 0.035, 0.006], DARK, 6)
		for thorn in 3:
			var at := vine[thorn + 1]
			_tube([at, at + Vector3(side * 0.18, -0.07, 0.15)],
				[0.034, 0.002], METAL if thorn == 1 else BONE, 5)


func _roots(size: float = 1.0) -> void:
	_mound(Vector3(0, 0, 0.10) * size, Vector3(0.29, 0.28, 0.51) * size, DARK, _salt)
	for index in 7:
		var a := index * 2.40
		var foot := Vector3(cos(a) * 0.14, sin(a) * 0.14, 0.47) * size
		var elbow := Vector3(cos(a + 0.3) * 0.53, sin(a + 0.3) * 0.48, 0.20) * size
		var end := Vector3(cos(a) * 0.94, sin(a) * 0.77, 0.035) * size
		_tube([foot, elbow, end], [0.10 * size, 0.056 * size, 0.009 * size], DARK)
		_tube([foot + Vector3(0, -0.018, 0.02), elbow + Vector3(0, -0.02, 0.02), end],
			[0.018 * size, 0.012 * size, 0.003 * size], RED, 5)


func _candle(center: Vector3, height: float, red: bool = false) -> void:
	_band(center, 0.12, 0.045, 0.08, METAL, 10)
	var wax := RED if red else BONE
	_tube([center + Vector3(0, 0, 0.03), center + Vector3(0.008, -0.01, height)],
		[0.079, 0.071], wax, 9)
	for index in 3:
		var a := index * 2.09
		var offset := Vector3(cos(a), sin(a), 0) * 0.072
		_tube([center + offset + Vector3(0, 0, height - 0.04),
			center + offset + Vector3(0, 0, height * (0.24 + index * 0.16))],
			[0.019, 0.025], wax, 5)
	_tube([center + Vector3(0.008, -0.01, height),
		center + Vector3(0.015, -0.012, height + 0.065)], [0.009, 0.006], DARK, 5)


func _votives() -> void:
	_band(Vector3(0, 0, 0.14), 0.67, 0.055, 0.045, METAL)
	for index in 7:
		var a := index * 2.40
		_candle(Vector3(cos(a) * 0.60, sin(a) * 0.54, 0.15),
			0.35 + _noise(index + _salt) * 0.80, index % 3 == 0)
	_skull(Vector3(0.02, -0.02, 0.32), 0.9)


func _reliquary() -> void:
	_box(Vector3(0, 0.15, 0.22), Vector3(1.40, 0.85, 0.18), DARK)
	for side in [-1.0, 1.0]:
		_box(Vector3(side * 0.54, 0.17, 0.63), Vector3(0.16, 0.55, 0.77), STONE)
		_tube([Vector3(side * 0.54, -0.13, 0.30), Vector3(side * 0.54, -0.13, 1.10),
			Vector3(0, -0.13, 1.53)], [0.038, 0.027, 0.021], METAL)
		_box(Vector3(side * 0.23, 0.24, 1.03), Vector3(0.35, 0.59, 0.16), DARK, side * 0.12)
	_box(Vector3(0, 0.43, 0.66), Vector3(1.02, 0.08, 0.85), RED)
	_skull(Vector3(0, 0.04, 0.61), 1.10)
	for index in 4:
		var x := (index - 1.5) * 0.18
		_tube([Vector3(x, 0.02, 0.34), Vector3(x + 0.08, -0.06, 0.57)],
			[0.025, 0.018], BONE)
	_candle(Vector3(-0.75, -0.38, 0.14), 0.41, true)


func _thorn_bush() -> void:
	for index in 5:
		var a := index * 2.4
		var path: Array[Vector3] = [Vector3(cos(a) * 0.72, sin(a) * 0.59, 0.13),
			Vector3(cos(a + 0.30) * 0.38, sin(a + 0.30) * 0.36, 0.62),
			Vector3(cos(a + 0.75) * 0.54, sin(a + 0.75) * 0.48, 1.22)]
		_tube(path, [0.069, 0.047, 0.006], DARK, 6)
		for thorn in 3:
			var t := 0.25 + thorn * 0.25
			var foot := path[0].lerp(path[1], t) if thorn < 2 else path[1].lerp(path[2], 0.55)
			_tube([foot, foot + Vector3(cos(a) * 0.17, sin(a) * 0.15, 0.17)],
				[0.032, 0.001], BONE if thorn == 1 else DARK, 5)
	_mound(Vector3(0.16, -0.22, 0.11), Vector3(0.36, 0.25, 0.03), RED, _salt)


func _wax_stones() -> void:
	for index in 3:
		var a := index * 2.40
		var center := Vector3(cos(a) * 0.45, sin(a) * 0.37, 0.13)
		_mound(center, Vector3(0.35, 0.27, 0.18), DARK, index + _salt)
		_candle(center + Vector3(0, 0, 0.16), 0.32 + index * 0.17, index == 1)


static func _noise(salt: int) -> float:
	return fposmod(sin(float(salt) * 12.9898 + 4.1414) * 43758.5453, 1.0)
