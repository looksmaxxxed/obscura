extends RefCounted

const Sculpt := preload("res://scripts/opponents_sculpt.gd")
const M := preload("res://scripts/opponents_materials.gd")
const RELIQUARY_OFFSET := Vector2(-0.105, -0.120)


class ContactSurface:
	var vertices := PackedVector3Array()
	var triangles: Array[Vector3i] = []

	func _init(mesh: MeshInstance3D, anchor: Node3D) -> void:
		var pose := anchor.global_transform.affine_inverse() * mesh.global_transform
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var offset := vertices.size()
			for point in points:
				vertices.append(pose * point)
			for slot in range(0, indices.size(), 3):
				triangles.append(Vector3i(indices[slot], indices[slot + 1], indices[slot + 2])
						+ Vector3i.ONE * offset)

	func front_at(point: Vector2) -> float:
		var front := -INF
		for triangle in triangles:
			var a := vertices[triangle.x]
			var b := vertices[triangle.y]
			var c := vertices[triangle.z]
			var ab := Vector2(b.x - a.x, b.y - a.y)
			var ac := Vector2(c.x - a.x, c.y - a.y)
			var p := point - Vector2(a.x, a.y)
			var determinant := ab.cross(ac)
			if absf(determinant) < 0.00000001:
				continue
			var u := p.cross(ac) / determinant
			var v := ab.cross(p) / determinant
			if u >= -0.0001 and v >= -0.0001 and u + v <= 1.0001:
				front = maxf(front, a.z + (b.z - a.z) * u + (c.z - a.z) * v)
		return front

	func project(point: Vector2, lift := 0.003) -> Vector3:
		var front := front_at(point)
		if is_finite(front):
			return Vector3(point.x, point.y, front + lift)
		# The torn hood has real holes. Clamp a fixing to cloth, never bridge a void.
		var closest := vertices[0]
		var distance := INF
		for vertex in vertices:
			var d := Vector2(vertex.x, vertex.y).distance_squared_to(point)
			if d < distance:
				distance = d
				closest = vertex
		return closest + Vector3(0, 0, lift)

	func front_in_box(low: Vector2, high: Vector2) -> float:
		# Clip real triangles to the footprint, including narrow fold crests
		# between probe points. Projecting a centre or a sparse grid misses them.
		var front := -INF
		for triangle in triangles:
			var a := vertices[triangle.x]
			var b := vertices[triangle.y]
			var c := vertices[triangle.z]
			if maxf(a.x, maxf(b.x, c.x)) < low.x or minf(a.x, minf(b.x, c.x)) > high.x \
					or maxf(a.y, maxf(b.y, c.y)) < low.y or minf(a.y, minf(b.y, c.y)) > high.y:
				continue
			var polygon: Array[Vector3] = [a, b, c]
			polygon = _clip(polygon, 0, low.x, true)
			polygon = _clip(polygon, 0, high.x, false)
			polygon = _clip(polygon, 1, low.y, true)
			polygon = _clip(polygon, 1, high.y, false)
			for point in polygon:
				front = maxf(front, point.z)
		return front

	func _clip(polygon: Array[Vector3], axis: int, edge: float, lower: bool) -> Array[Vector3]:
		var result: Array[Vector3] = []
		if polygon.is_empty():
			return result
		var a := polygon[-1]
		var da: float = (a[axis] - edge) * (1.0 if lower else -1.0)
		for b in polygon:
			var db: float = (b[axis] - edge) * (1.0 if lower else -1.0)
			if (da >= 0.0) != (db >= 0.0):
				result.append(a.lerp(b, da / (da - db)))
			if db >= 0.0:
				result.append(b)
			a = b
			da = db
		return result

	func line(points: Array[Vector2], lift := 0.003) -> Array[Vector3]:
		var result: Array[Vector3] = []
		for span in points.size() - 1:
			for step in 7:
				var point := project(points[span].lerp(points[span + 1], float(step) / 7.0), lift)
				if result.is_empty() or result[-1].distance_squared_to(point) > 0.00000001:
					result.append(point)
		var last := project(points[-1], lift)
		if result.is_empty() or result[-1].distance_squared_to(last) > 0.00000001:
			result.append(last)
		return result


static func add_to(warden: Node3D) -> void:
	# This authored GLB has transform nodes, not a Skeleton3D. LivingHead/Body
	# are the actual WardenMotion children of the two animated GLB pivots.
	var head := warden.find_child("LivingHead", true, false) as Node3D
	var body := warden.find_child("LivingBody", true, false) as Node3D
	var arms := warden.find_child("WardenArms", true, false) as Node3D
	var hood := warden.find_child("Warden02_TornShroud", true, false) as MeshInstance3D
	var robe := warden.find_child("Warden02_HunchedBurialCloth", true, false) as MeshInstance3D
	var sleeves := warden.find_child("Warden02_UnequalSleeves", true, false) as MeshInstance3D
	if head == null or body == null or arms == null or hood == null or robe == null or sleeves == null:
		push_error("Warden ornaments require the authored GLB and initialized WardenMotion")
		return
	var materials := M.make(false, true)
	_hood_details(head, ContactSurface.new(hood, head), materials)
	_body_details(body, ContactSurface.new(robe, body), materials)
	_cuff_details(arms, ContactSurface.new(sleeves, arms), materials)


static func _hood_details(anchor: Node3D, surface: ContactSurface, mats: Array[Material]) -> void:
	var s := Sculpt.new(mats, Vector3.ZERO)
	var left: Array[Vector2] = [Vector2(-0.24, 0.12), Vector2(-0.24, 0.26),
			Vector2(-0.17, 0.40), Vector2(-0.045, 0.475)]
	var right: Array[Vector2] = [Vector2(0.16, 0.12), Vector2(0.17, 0.25),
			Vector2(0.105, 0.40), Vector2(-0.045, 0.475)]
	for seam: Array[Vector2] in [left, right]:
		var line := surface.line(seam, 0.004)
		_contact_strokes(s, line, 0.0042, M.HOOD)
		for pin in range(2, line.size() - 2, 4):
			var at := line[pin]
			s.tube([at + Vector3(-0.005, -0.004, 0), at + Vector3(0.005, 0.004, 0)],
					[0.0014, 0.0014], M.BRASS, 4)
	var earring := surface.project(Vector2(0.16, 0.21), 0.005)
	s.hoop(earring, Vector3.BACK, 0.012, 0.018, 0.0024, M.BRASS, 12)
	for link in 3:
		var center := earring + Vector3(0.003 * sin(link), -0.026 - link * 0.016, 0)
		s.hoop(center, Vector3.BACK if link % 2 == 0 else Vector3.RIGHT,
				0.0045, 0.008, 0.0014, M.BRASS, 8)
	s.finish(anchor, "BoundHoodRivetsAndSeamRelief")


static func _body_details(anchor: Node3D, surface: ContactSurface, mats: Array[Material]) -> void:
	var s := Sculpt.new(mats, Vector3.ZERO)
	# All fittings are in LivingBody space; the candle cage is a rigid volume
	# suspended in front of the robe, not a grille projected onto its surface.
	var cage := reliquary_center(surface)
	var crown := cage + Vector3(0, 0.172, 0)
	for side: float in [-1, 1]:
		var path := _suspension(surface, Vector2(side * 0.29, 0.33), crown)
		_chain(s, path)
		var brooch := surface.project(Vector2(side * 0.29, 0.33), 0.008)
		var clasp := path[0] - Vector3(0, 0, 0.005)
		s.tube([brooch, clasp], [0.009, 0.009], M.BRASS, 6)
		s.tube([clasp - Vector3(0, 0, 0.003), clasp + Vector3(0, 0, 0.003)],
				[0.022, 0.020], M.BRASS, 8)
		s.tube([clasp + Vector3(-0.010, 0, 0.004), clasp + Vector3(0.010, 0, 0.004)],
				[0.0013, 0.0013], M.IRON, 4)
	for height: float in [-0.105, 0.091]:
		var rim: Array[Vector3] = []
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
			rim.append(cage + Vector3(corner.x * 0.053, height, corner.y * 0.034))
		s.tube(rim, _widths(rim.size(), 0.0038), M.BRASS, 6, 1.0, 0.0, false)
	for x: float in [-0.053, 0.053]:
		for z: float in [-0.034, 0.034]:
			s.tube([cage + Vector3(x, -0.105, z), cage + Vector3(x, 0.091, z), crown],
					[0.0026, 0.0026, 0.0023], M.BRASS, 6)
	var candle := cage + Vector3(0, -0.084, 0)
	# A crossbar joins both lower side rails; its stem carries the candle plate.
	s.tube([cage + Vector3(-0.053, -0.105, 0), cage + Vector3(0.053, -0.105, 0)],
			[0.0032, 0.0032], M.BRASS, 6)
	s.tube([cage + Vector3(0, -0.105, 0), cage + Vector3(0, -0.087, 0)],
			[0.008, 0.008], M.BRASS, 6)
	s.tube([cage + Vector3(0, -0.088, 0), cage + Vector3(0, -0.083, 0)],
			[0.024, 0.024], M.BRASS, 10)
	s.tube([candle, candle + Vector3(0.001, 0.087, 0)], [0.020, 0.018], M.BONE, 10)
	s.hoop(candle + Vector3(0.001, 0.088, 0), Vector3.UP, 0.015, 0.015, 0.003, M.BONE, 10)
	s.tube([candle + Vector3(0.001, 0.087, 0), candle + Vector3(0.003, 0.101, 0)],
			[0.0016, 0.0011], M.DARK, 4)
	for drip in 3:
		var x := -0.012 + drip * 0.011
		s.tube([candle + Vector3(x, 0.085, 0.016),
				candle + Vector3(x + 0.002, 0.063 - drip * 0.012, 0.019)],
				[0.0034, 0.0013], M.BONE, 5)
	_shoulder_wax(s, surface)
	s.finish(anchor, "SuspendedBurialReliquaryAndMantleClasps")


static func reliquary_center(surface: ContactSurface) -> Vector3:
	# Public placement contract for both the sculpture and external contact probe.
	# The whole rigid cage shares LivingBody space, so this clearance survives
	# breathing, delivery and the shared waist-space lean without a second clock.
	var front := surface.front_in_box(RELIQUARY_OFFSET + Vector2(-0.060, -0.112),
			RELIQUARY_OFFSET + Vector2(0.060, 0.192))
	assert(is_finite(front), "Reliquary footprint must overlap the authored robe")
	return Vector3(RELIQUARY_OFFSET.x, RELIQUARY_OFFSET.y, front + 0.034 + 0.0038 + 0.014)


static func _suspension(surface: ContactSurface, start: Vector2, crown: Vector3) -> Array[Vector3]:
	var finish := Vector2(crown.x, crown.y)
	var control := Vector2(lerpf(start.x, finish.x, 0.54), finish.y + 0.012)
	var points: Array[Vector3] = []
	var distances: Array[float] = [0.0]
	for step in 33:
		var t := float(step) / 32.0
		var xy := start * (1.0 - t) * (1.0 - t) + control * 2.0 * t * (1.0 - t) + finish * t * t
		var front := surface.front_in_box(xy - Vector2.ONE * 0.013, xy + Vector2.ONE * 0.013)
		assert(is_finite(front), "Suspension must stay over the authored robe")
		points.append(Vector3(xy.x, xy.y, front + 0.018))
		if step > 0:
			distances.append(distances[-1] + xy.distance_to(Vector2(points[-2].x, points[-2].y)))
	points[-1] = crown
	# A tensioned upper hull spans valleys rather than diving between overlapping
	# sheets. Its depth slope cannot zigzag over successive cloth folds.
	var hull: Array[int] = []
	for i in points.size():
		while hull.size() >= 2:
			var a := hull[-2]
			var b := hull[-1]
			var cross := (distances[b] - distances[a]) * (points[i].z - points[a].z) \
					- (points[b].z - points[a].z) * (distances[i] - distances[a])
			if cross < 0.0:
				break
			hull.pop_back()
		hull.append(i)
	var span := 0
	for i in points.size():
		while span < hull.size() - 2 and i > hull[span + 1]:
			span += 1
		var a := hull[span]
		var b := hull[span + 1]
		var weight := (distances[i] - distances[a]) / (distances[b] - distances[a])
		points[i].z = lerpf(points[a].z, points[b].z, weight)
	return points


static func _chain(s: Sculpt, points: Array[Vector3]) -> void:
	var total := 0.0
	for span in points.size() - 1:
		total += points[span].distance_to(points[span + 1])
	var link_count := maxi(1, roundi(total / 0.014))
	var pitch := total / float(link_count)
	var distance := 0.0
	var next_link := 0.0
	var link := 0
	for span in points.size() - 1:
		var length := points[span].distance_to(points[span + 1])
		if length < 0.00001:
			continue
		var along := (points[span + 1] - points[span]) / length
		var across := along.cross(Vector3.BACK).normalized()
		while link <= link_count and next_link <= distance + length + 0.000001:
			var center := points[span] + along * (next_link - distance)
			var short_axis := across if link % 2 == 0 else (across * 0.40 + Vector3.BACK * 0.92).normalized()
			var loop: Array[Vector3] = []
			for step in 9:
				var angle := TAU * float(step) / 8.0
				loop.append(center + along * cos(angle) * 0.009 + short_axis * sin(angle) * 0.0045)
			s.tube(loop, _widths(loop.size(), 0.0018), M.BRASS, 4, 1.0, 0.0, false)
			link += 1
			next_link = float(link) * pitch
		distance += length


static func _shoulder_wax(s: Sculpt, surface: ContactSurface) -> void:
	# A solid lobed accumulation, with a skirt seated in the actual shoulder.
	# No nearest-vertex fallback: it would leave detached wax over a torn edge.
	var outline: Array[Vector2] = [Vector2(0.300, 0.480), Vector2(0.322, 0.497),
			Vector2(0.354, 0.502), Vector2(0.386, 0.480), Vector2(0.416, 0.468),
			Vector2(0.450, 0.435), Vector2(0.447, 0.416), Vector2(0.420, 0.424),
			Vector2(0.389, 0.444), Vector2(0.350, 0.454), Vector2(0.315, 0.448)]
	var edge: Array[Vector2] = []
	for i in outline.size():
		edge.append(outline[i])
		edge.append(outline[i].lerp(outline[(i + 1) % outline.size()], 0.5))
	var center_xy := Vector2(0.365, 0.472)
	var center := Vector3(center_xy.x, center_xy.y, surface.front_at(center_xy) + 0.026)
	var rings: Array[PackedVector3Array] = []
	for row in 4:
		var t := float(row + 1) / 4.0
		var ring := PackedVector3Array()
		for i in edge.size():
			var xy := center_xy.lerp(edge[i], t)
			var skin := surface.front_at(xy)
			assert(is_finite(skin), "Wax mound must rest on shoulder cloth")
			var height := 0.006 + 0.018 * (1.0 - t * t) + 0.005 * sin(float(i) * 2.3) * sin(PI * t)
			ring.append(Vector3(xy.x, xy.y, skin + height))
		rings.append(ring)
		for i in edge.size():
			var next := (i + 1) % edge.size()
			if row == 0:
				s.triangle(center, ring[next], ring[i], M.BONE)
			else:
				s.quad(rings[-2][i], rings[-2][next], ring[next], ring[i], M.BONE)
	for i in edge.size():
		var next := (i + 1) % edge.size()
		var a := Vector3(edge[i].x, edge[i].y, surface.front_at(edge[i]) - 0.0005)
		var b := Vector3(edge[next].x, edge[next].y, surface.front_at(edge[next]) - 0.0005)
		s.quad(b, a, rings[-1][i], rings[-1][next], M.BONE)
	_wax_run(s, surface, [Vector2(0.316, 0.470), Vector2(0.302, 0.452),
			Vector2(0.310, 0.432), Vector2(0.320, 0.419)], [0.012, 0.011, 0.007, 0.0018])
	_wax_run(s, surface, [Vector2(0.348, 0.473), Vector2(0.370, 0.424),
			Vector2(0.326, 0.374), Vector2(0.337, 0.326)], [0.018, 0.010, 0.005, 0.0010])
	_wax_run(s, surface, [Vector2(0.385, 0.461), Vector2(0.405, 0.438),
			Vector2(0.382, 0.403), Vector2(0.407, 0.379)], [0.014, 0.009, 0.005, 0.0014])
	_wax_run(s, surface, [Vector2(0.423, 0.444), Vector2(0.442, 0.423),
			Vector2(0.424, 0.393), Vector2(0.441, 0.360)], [0.009, 0.007, 0.004, 0.0009])


static func _wax_run(s: Sculpt, surface: ContactSurface, control: Array[Vector2],
		width: Array[float]) -> void:
	var rows: Array[PackedVector3Array] = []
	var count := maxi(12, ceili(control[0].distance_to(control[3]) / 0.003))
	for row in count + 1:
		var t := float(row) / float(count)
		var u := 1.0 - t
		var xy := control[0] * u * u * u + control[1] * 3.0 * u * u * t \
				+ control[2] * 3.0 * u * t * t + control[3] * t * t * t
		var tangent := (control[1] - control[0]) * 3.0 * u * u \
				+ (control[2] - control[1]) * 6.0 * u * t + (control[3] - control[2]) * 3.0 * t * t
		var across := Vector2(-tangent.y, tangent.x).normalized()
		var radius := width[0] * u * u * u + width[1] * 3.0 * u * u * t \
				+ width[2] * 3.0 * u * t * t + width[3] * t * t * t
		var points := PackedVector3Array()
		for column in 9:
			var q := float(column) / 4.0 - 1.0
			var at := xy + across * radius * q
			var skin := surface.front_at(at)
			assert(is_finite(skin), "Wax run must stay on the shoulder")
			points.append(Vector3(at.x, at.y, skin \
					+ (0.005 + radius * 0.55) * sqrt(maxf(0, 1.0 - q * q))))
		rows.append(points)
		if row > 0:
			for column in 8:
				s.quad(rows[-2][column + 1], rows[-2][column],
						points[column], points[column + 1], M.BONE)


static func _cuff_details(anchor: Node3D, surface: ContactSurface, mats: Array[Material]) -> void:
	var s := Sculpt.new(mats, Vector3.ZERO)
	for side: float in [-1, 1]:
		var hem := surface.line([Vector2(side * 0.63, 0.95), Vector2(side * 0.60, 0.90),
				Vector2(side * 0.55, 0.86)], 0.005)
		s.tube(hem, _widths(hem.size(), 0.0027), M.LEATHER, 8)
		for stitch in range(1, hem.size() - 1, 2):
			var at := hem[stitch]
			s.tube([at + Vector3(-0.005, -0.004, 0), at + Vector3(0.005, 0.004, 0)],
					[0.0012, 0.0012], M.BONE, 6)
			if stitch % 4 == 1:
				s.tube([at, at + Vector3(0, 0, 0.003)], [0.0025, 0.002], M.BRASS, 5)
	s.finish(anchor, "SleeveLacingAttachedToActualSleeves")


static func _widths(count: int, radius: float) -> Array[float]:
	var result: Array[float] = []
	result.resize(count)
	result.fill(radius)
	return result


static func _contact_strokes(s: Sculpt, points: Array[Vector3], radius: float, material: int) -> void:
	var run: Array[Vector3] = []
	for point in points:
		if not run.is_empty() and run[-1].distance_to(point) > 0.045:
			if run.size() > 1:
				s.tube(run, _widths(run.size(), radius), material, 8)
			run.clear()
		run.append(point)
	if run.size() > 1:
		s.tube(run, _widths(run.size(), radius), material, 8)
