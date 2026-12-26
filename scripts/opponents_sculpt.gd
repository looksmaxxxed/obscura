extends RefCounted

# Authored in chapel coordinates, +Z toward the player. One surface per material
# and moving part, not one MeshInstance per finger, stitch or pipe.
var _surfaces: Array[SurfaceTool] = []
var _materials: Array = []
var _origin := Vector3.ZERO


func _init(materials: Array, origin: Vector3) -> void:
	_materials = materials
	_origin = origin
	_surfaces.resize(materials.size())


static func widths(count: int, radius: float) -> Array[float]:
	var result: Array[float] = []
	result.resize(count)
	result.fill(radius)
	return result


func triangle(a: Vector3, b: Vector3, c: Vector3, material: int, smooth := true) -> void:
	var surface := _surfaces[material]
	if surface == null:
		surface = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(_materials[material])
		_surfaces[material] = surface
	surface.set_smooth_group(0 if smooth else -1)
	# Callers supply mathematical outward winding; Godot fronts are clockwise.
	for point in [a, c, b]:
		surface.add_vertex(point - _origin)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		material: int, smooth := true) -> void:
	triangle(a, b, c, material, smooth)
	triangle(a, c, d, material, smooth)


func tube(points: Array[Vector3], radii: Array[float], material: int,
		sides := 10, flatten := 1.0, folds := 0.0, cap_ends := true, smooth := true) -> void:
	var rings: Array[PackedVector3Array] = []
	var frames := _sweep_frames(points)
	for i in points.size():
		var u := frames[i].x
		var v := frames[i].y
		var ring := PackedVector3Array()
		for j in sides:
			var angle := TAU * j / sides
			var radius := radii[i] * (1.0 + folds * sin(angle * 7.0 + i * 0.7))
			ring.append(points[i] + radius * (u * cos(angle) + v * sin(angle) * flatten))
		rings.append(ring)
	for i in rings.size() - 1:
		for j in sides:
			var k := (j + 1) % sides
			quad(rings[i][j], rings[i][k], rings[i + 1][k], rings[i + 1][j], material, smooth)
	if cap_ends:
		for j in sides:
			var k := (j + 1) % sides
			triangle(points[0], rings[0][k], rings[0][j], material, smooth)
			triangle(points[-1], rings[-1][j], rings[-1][k], material, smooth)


func _sweep_frames(points: Array[Vector3]) -> Array[Basis]:
	var result: Array[Basis] = []
	var previous_u := Vector3.ZERO
	var closed := points[0].is_equal_approx(points[-1])
	for i in points.size():
		var tangent := (points[mini(i + 1, points.size() - 1)] -
				points[maxi(0, i - 1)]).normalized()
		if closed and (i == 0 or i == points.size() - 1):
			tangent = (points[1] - points[-2]).normalized()
		var reference := Vector3.UP if absf(tangent.y) < 0.94 else Vector3.FORWARD
		var u := tangent.cross(reference).normalized()
		if previous_u != Vector3.ZERO:
			var carried := previous_u - tangent * previous_u.dot(tangent)
			if carried.length_squared() > 0.000001:
				u = carried.normalized()
		result.append(Basis(u, tangent.cross(u).normalized(), tangent))
		previous_u = u
	if closed:
		result[-1] = result[0]
	return result


func ellipsoid(center: Vector3, size: Vector3, material: int, sides := 20, latitudes := 10) -> void:
	# Half-step latitudes avoid degenerate triangles at the poles.
	var rings: Array[PackedVector3Array] = []
	for row in latitudes + 1:
		var a := PI * (row + 0.05) / (latitudes + 0.1)
		var ring := PackedVector3Array()
		for j in sides:
			var b := TAU * j / sides
			ring.append(center + Vector3(size.x * sin(a) * cos(b),
					size.y * cos(a), size.z * sin(a) * sin(b)))
		rings.append(ring)
	for row in latitudes:
		for j in sides:
			var k := (j + 1) % sides
			quad(rings[row][j], rings[row][k], rings[row + 1][k], rings[row + 1][j], material)
	for j in sides:
		var k := (j + 1) % sides
		triangle(center + Vector3(0, size.y, 0), rings[0][k], rings[0][j], material)
		triangle(center - Vector3(0, size.y, 0), rings[-1][j], rings[-1][k], material)


func curve(points: Array[Vector3], radii: Array[float], material: int,
		sides := 12, subdivisions := 4, flatten := 1.0, folds := 0.0) -> void:
	var sampled: Array[Vector3] = []
	var widths: Array[float] = []
	for span in points.size() - 1:
		for step in subdivisions:
			var t := float(step) / subdivisions
			sampled.append(points[span].cubic_interpolate(points[span + 1],
					points[maxi(0, span - 1)], points[mini(points.size() - 1, span + 2)], t))
			widths.append(lerpf(radii[span], radii[span + 1], t))
	sampled.append(points[-1])
	widths.append(radii[-1])
	tube(sampled, widths, material, sides, flatten, folds)


func hoop(center: Vector3, axis: Vector3, width: float, height: float,
		radius: float, material: int, sides := 28) -> void:
	var normal := axis.normalized()
	var reference := Vector3.UP if absf(normal.y) < 0.94 else Vector3.FORWARD
	var u := normal.cross(reference).normalized()
	var v := normal.cross(u).normalized()
	var points: Array[Vector3] = []
	var widths: Array[float] = []
	for step in sides + 1:
		var angle := TAU * float(step) / sides
		points.append(center + u * cos(angle) * width + v * sin(angle) * height)
		widths.append(radius)
	tube(points, widths, material, 8, 1.0, 0.0, false)


func ribbon(points: Array[Vector3], widths: Array[float], material: int,
		fray := 0.0, relief := 0.008) -> void:
	var rows: Array[PackedVector3Array] = []
	for span in points.size() - 1:
		for step in 5:
			var t := float(step) / 5.0
			var center := points[span].lerp(points[span + 1], t)
			var width := lerpf(widths[span], widths[span + 1], t)
			var row := PackedVector3Array()
			for col in 9:
				var u := float(col) / 8.0
				var point := center + Vector3((u - 0.5) * width, 0,
						sin(u * PI * 3.0 + center.y * 4.0) * relief)
				if span == points.size() - 2:
					point.y += fray * pow(t, 3) * (sin(col * 2.19) - 0.5)
				row.append(point)
			rows.append(row)
	var bottom := PackedVector3Array()
	for col in 9:
		var u := float(col) / 8.0
		bottom.append(points[-1] + Vector3((u - 0.5) * widths[-1],
				fray * (sin(col * 2.19) - 0.5), sin(u * PI * 3.0 + points[-1].y * 4.0) * relief))
	rows.append(bottom)
	for row in rows.size() - 1:
		for col in 8:
			quad(rows[row][col], rows[row + 1][col], rows[row + 1][col + 1], rows[row][col + 1],
					material)


func faceted_loft(sections: Array[Vector4], depths: Array[float],
		material: int, sides := 12) -> void:
	# Deliberate section changes carry the silhouette; no interpolated bulges.
	var rings: Array[PackedVector3Array] = []
	for row in sections.size():
		var section := sections[row]
		var ring := PackedVector3Array()
		for step in sides:
			var angle := TAU * float(step) / sides
			ring.append(Vector3(section.x + sin(angle) * section.w,
					section.y, section.z + cos(angle) * depths[row]))
		rings.append(ring)
	var bottom := sections[0]
	var top := sections[-1]
	loft_rings(rings, Vector3(bottom.x, bottom.y, bottom.z),
			Vector3(top.x, top.y, top.z), material)


func loft_rings(rings: Array[PackedVector3Array], bottom: Vector3, top: Vector3,
		material: int, smooth := false) -> void:
	var sides := rings[0].size()
	for row in rings.size() - 1:
		for step in sides:
			var next := (step + 1) % sides
			quad(rings[row][step], rings[row][next],
					rings[row + 1][next], rings[row + 1][step], material, smooth)
	for step in sides:
		var next := (step + 1) % sides
		triangle(bottom, rings[0][next], rings[0][step], material, false)
		triangle(top, rings[-1][step], rings[-1][next], material, false)


func facet_chain(points: Array[Vector3], radii: Array[float],
		material: int, sides := 8, flatten := 1.0) -> void:
	var closed := points[0].is_equal_approx(points[-1])
	tube(points, radii, material, sides, flatten, 0.0, not closed, false)


func folded_leaf(root: Vector3, tip: Vector3, width: float, material: int) -> void:
	var axis := (tip - root).normalized()
	var across := Vector3(-axis.y, axis.x, 0).normalized()
	var centers: Array[Vector3] = [root, root.lerp(tip, 0.30) + Vector3(0, 0, 0.018),
			root.lerp(tip, 0.62) + Vector3(0, 0, 0.026), tip]
	var breadths: Array[float] = [width * 0.18, width * 0.50, width * 0.37, 0.0]
	for span in 3:
		var a := centers[span]
		var b := centers[span + 1]
		var left_a := a - across * breadths[span] - Vector3(0, 0, 0.020)
		var right_a := a + across * breadths[span] - Vector3(0, 0, 0.020)
		var left_b := b - across * breadths[span + 1] - Vector3(0, 0, 0.020)
		var right_b := b + across * breadths[span + 1] - Vector3(0, 0, 0.020)
		if span == 2:
			triangle(left_a, tip, a, material, false)
			triangle(a, tip, right_a, material, false)
		else:
			quad(left_a, left_b, b, a, material, false)
			quad(a, b, right_b, right_a, material, false)


func leaf_plate(root: Vector3, tip: Vector3, width: float, material: int,
		facing := Vector3.BACK) -> void:
	var axis := (tip - root).normalized()
	var normal := (facing - axis * facing.dot(axis)).normalized()
	var across := normal.cross(axis).normalized()
	var sections: Array[PackedVector3Array] = []
	var stations: Array[Vector3] = [Vector3(0.22, 0.50, 0.014),
			Vector3(0.58, 0.42, 0.024), Vector3(0.82, 0.20, 0.012)]
	for station in stations:
		var center := root.lerp(tip, station.x) + normal * sin(PI * station.x) * 0.006
		sections.append(PackedVector3Array([center - across * width * station.y,
				center + across * width * station.y, center + normal * station.z]))
	for edge in 3:
		var next := (edge + 1) % 3
		triangle(root, sections[0][next], sections[0][edge], material, false)
		for span in sections.size() - 1:
			quad(sections[span][edge], sections[span][next],
					sections[span + 1][next], sections[span + 1][edge], material, false)
		triangle(tip, sections[-1][edge], sections[-1][next], material, false)


func socket(outer: Array[Vector3], opening: Array[Vector3],
		material: int, depth: float, darkness: int, smooth := false) -> void:
	# A polygonal orbital rim with actual recessed walls, not a raised torus.
	if (opening[1] - opening[0]).cross(opening[2] - opening[0]).z < 0:
		outer = outer.duplicate()
		opening = opening.duplicate()
		outer.reverse()
		opening.reverse()
	var center := Vector3.ZERO
	for point in opening:
		center += point
	center /= opening.size()
	center.z -= depth
	for step in opening.size():
		var next := (step + 1) % opening.size()
		var a := opening[step]
		var b := opening[next]
		quad(outer[step], outer[next], b, a, material, smooth)
		quad(a, b, b - Vector3(0, 0, depth),
				a - Vector3(0, 0, depth), material, smooth)
		triangle(center, a - Vector3(0, 0, depth),
				b - Vector3(0, 0, depth), darkness, false)


func finish(parent: Node3D, node_name: String) -> void:
	var mesh := ArrayMesh.new()
	for i in _surfaces.size():
		if _surfaces[i] == null:
			continue
		_surfaces[i].generate_normals()
		_surfaces[i].index()
		_surfaces[i].commit(mesh)
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	parent.add_child(instance)
