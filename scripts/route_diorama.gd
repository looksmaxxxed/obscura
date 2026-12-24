extends Node3D

const Scenery := preload("res://scripts/route_scenery.gd")
const Ink := preload("res://scripts/route_ink.gd")
const RoutePaper := preload("res://scripts/route_paper.gd")
const Folio := preload("res://scripts/opponents_folio.gd")
const PAPER_PIXELS := Vector2(1280, 1440)
const FOOTPRINT := 1.30
const PROP_LIFT := 0.001
const HEIGHT_GAIN := 1.10
const MAX_VISIBLE_TRIANGLES := 70000
const MAX_BANK_TRIANGLES := 4000
const MAX_PROP_TRIANGLES := MAX_VISIBLE_TRIANGLES - MAX_BANK_TRIANGLES
const FRAME_HALF_HEIGHT := tan(deg_to_rad(47.0) * 0.5)
const FRAME_ASPECT := 16.0 / 9.0
const SCATTER_KINDS := [
	[0, 0, 0, 2, 1, 6],
	[1, 1, 0, 5, 3, 4],
	[1, 2, 2, 0, 6, 5],
]
const SCATTER_DETAILS := [
	[1, 3, 4, 5, 6, 7],
	[2, 3, 4, 6, 7],
	[3, 4, 5, 6, 7],
]
const ROAD_MARGIN := 0.022
# Widest hovered trail: (15 px stroke + 7 px halo) / 2, plus 2 px antialias guard.
const ROAD_INK_RADIUS_PIXELS := 13.0
const PAWN_MARGIN := 0.105
# Unrotated recipe-space X extent, verified alongside the circular FOOTPRINT.
# Placement uses FOOTPRINT in both axes because props can rotate freely.
const GROUND_EXTENT := 1.22
# MAP_POSITION and BOARD_POSITION expressed in the resting sheet's coordinates.
# Perspective projects elevated geometry away from the eye: +Y and outward in X.
const EYES: Array[Vector3] = [Vector3(0.06, -1.0940, 0.8980), Vector3(0, -1.0476, 0.9952)]

var _sheet := Vector2(1.18, 1.30)
var _sign_rects: Array[Rect2] = []
var _roads: Array[PackedVector2Array] = []
var _road_bounds: Array[Rect2] = []
var _road_segment_bounds: Array = []
var _occupied: Array[Vector3] = []
var _pawn := Vector2.ZERO
var _sculpt: Scenery
var _composition: Dictionary = {}
var _windows: Array[Vector2] = []
var _pawn_windows: Array = []
var _placements: Array[Dictionary] = []
var _banks_catalog: Array[Dictionary] = []
var _window_triangles: Array[int] = []
var _bank_triangles: Array[int] = []
var _catalog_key := ""
var _frame_pose := Transform3D(Basis.from_euler(Vector3(-0.72, 0.04, 0)),
	Vector3(0.06, 1.66, 1.12)).affine_inverse() * Folio.rest_pose(true)


# Coordinates match RoutePaper: X right, Y into the sheet, Z out of its face.
# No camera, input, light, animation or run-state ownership belongs here.
func prepare(paper: RoutePaper, sheet_size: Vector2) -> void:
	if not paper.pawn_point.is_finite():
		return
	var key := str(paper.chapter) + ":" + str(sheet_size) + ":" + JSON.stringify(paper.nodes)
	if key == _catalog_key:
		return
	_sheet = sheet_size
	_sign_rects.clear()
	_roads.clear()
	_road_bounds.clear()
	_road_segment_bounds.clear()
	_occupied.clear()
	var chapter := paper.chapter
	var points := paper.world_points
	var roads := paper.world_roads
	_composition = paper.world_composition
	for index in points.size():
		var point := points[index]
		if point != Vector2.INF:
			var stamp_scale := paper.stamp_scale(index)
			var ink := Vector2(127, 157) * 1.15 if index == points.size() - 1 else Vector2(104, 116)
			var extent := (ink * stamp_scale + Vector2(6, 6)) * _sheet / PAPER_PIXELS
			_sign_rects.append(Rect2(_on_sheet(point) - extent, extent * 2.0))
	for road in roads:
		var line := PackedVector2Array()
		for point in road:
			line.append(_on_sheet(point))
		_roads.append(line)
		var bounds := Rect2()
		if not line.is_empty():
			bounds = Rect2(line[0], Vector2.ZERO)
			for point in line:
				bounds = bounds.expand(point)
		_road_bounds.append(bounds.grow(ROAD_MARGIN))
		var segments: Array[Rect2] = []
		for index in maxi(0, line.size() - 1):
			segments.append(Rect2(line[index], Vector2.ZERO).expand(line[index + 1]).grow(ROAD_MARGIN))
		_road_segment_bounds.append(segments)
	_pawn = _on_sheet(_composition.pawn)
	_windows.clear()
	_pawn_windows.clear()
	for progress in 6:
		var offset := Vector2(0, -maxf(0, progress * RoutePaper.ROW_STEP - 40) * _sheet.y / PAPER_PIXELS.y)
		_windows.append(offset)
		var pawns: Array[Vector2] = []
		if progress == 0:
			pawns.append(_pawn)
		else:
			for index in paper.nodes.size():
				if int(paper.nodes[index].row) == progress - 1:
					pawns.append(_on_sheet(points[index]))
		_pawn_windows.append(pawns)
	_sculpt = Scenery.new()
	var theme := clampi(chapter, 1, 3)
	_placements.clear()
	_banks_catalog.clear()
	_window_triangles.assign([0, 0, 0, 0, 0, 0])
	_bank_triangles.assign([0, 0, 0, 0, 0, 0])
	_landmarks(theme)
	_interior(theme)
	_banks(theme)
	_sculpt = null
	_catalog_key = key


func rebuild(paper: RoutePaper, sheet_size: Vector2) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if not paper.pawn_point.is_finite():
		return
	prepare(paper, sheet_size)
	_sculpt = Scenery.new()
	var theme := clampi(paper.chapter, 1, 3)
	var shift := Vector3(0, -paper.window_offset.y * _sheet.y / PAPER_PIXELS.y, 0)
	for group in _placements:
		var center: Vector3 = group.position + shift
		if absf(center.y) > _sheet.y * 0.5 + float(group.radius):
			continue
		_sculpt.group(theme, group.kind, center, group.size, group.angle, group.salt, group.height_scale)
	for bank in _banks_catalog:
		var shifted: Array[Vector3] = []
		var lo := INF
		var hi := -INF
		for point: Vector3 in bank.points:
			shifted.append(point + shift)
			lo = minf(lo, point.y + shift.y)
			hi = maxf(hi, point.y + shift.y)
		if hi < -_sheet.y * 0.5 - 0.06 or lo > _sheet.y * 0.5 + 0.06:
			continue
		_sculpt.bank(theme, shifted, bank.widths, bank.heights)
	_sculpt.finish(self)
	_sculpt = null


func _landmarks(chapter: int) -> void:
	# Reserve the internal pockets before broad edge masses or low scatter.
	# Keep full-size masses when they fit; use narrow silhouettes for the rest.
	_inner_landmarks(chapter)
	var center: Vector2 = _composition.center
	if chapter in [2, 3]:
		_mass(chapter, 0, center, 0.078, chapter * 101)
	for band in range(-1, 7):
		for slot in 3:
			var salt := chapter * 101 + (band + 1) * 29 + slot * 17
			var at := Vector2(170 + slot * 470, 1200 - band * 400)
			at += Vector2(_noise(salt) - 0.5, _noise(salt + 13) - 0.5) * 65
			var kind := 0 if chapter == 1 else (1 if chapter == 2 else (1 if (band + slot) % 2 == 0 else 2))
			_mass(chapter, kind, at, 0.065 + _noise(salt + 7) * 0.011, salt)


func _inner_landmarks(chapter: int) -> void:
	for band in 8:
		for lane in 3:
			var salt := chapter * 503 + band * 137 + lane * 41
			var desired := Vector2(420 + lane * 220, 1010 - band * 400)
			desired.y += -90.0 if lane == 1 else (35.0 if lane == 2 else 0.0)
			var candidates: Array[Vector2] = []
			for y in range(-120, 121, 24):
				for x in range(-120, 121, 24):
					var dx := float(x)
					var dy := float(y)
					var at := desired + Vector2(dx, dy)
					if at.x >= 320 and at.x <= 960 \
							and _clear(_on_sheet(at), 0.052 * Scenery.POCKET_BASE_RADIUS, PROP_LIFT + 0.0052):
						candidates.append(at)
			candidates.sort_custom(func(a: Vector2, b: Vector2) -> bool:
				return a.distance_squared_to(desired) < b.distance_squared_to(desired))
			var placed := false
			var broad_kind := 0 if chapter == 1 else (1 if chapter == 2 else 2)
			for at in candidates:
				if _group(chapter, broad_kind, at, 0.068, -0.08 + _noise(salt) * 0.16, salt):
					placed = true
					break
			if placed:
				continue
			var middle := lane == 1 and chapter != 2
			for size: float in [0.066, 0.058, 0.052]:
				var height_scale: float = 0.09 / (size * Scenery.RECIPE_HEIGHTS[chapter - 1][Scenery.POCKET_KIND]) if middle else 1.0
				for at in candidates:
					if _group(chapter, Scenery.POCKET_KIND, at, size,
							-0.08 + _noise(salt) * 0.16, salt, height_scale, false, 0.76 if middle else 0.48):
						placed = true
						break
				if placed:
					break
			if not placed and not middle:
				var size := 0.052
				var height_scale: float = 0.12 / (size * Scenery.RECIPE_HEIGHTS[chapter - 1][Scenery.POCKET_KIND])
				for at in candidates:
					if _group(chapter, Scenery.POCKET_KIND, at, size,
							-0.08 + _noise(salt) * 0.16, salt, height_scale):
						break


func _mass(chapter: int, kind: int, desired: Vector2, requested: float, salt: int) -> bool:
	# Canonical pockets are solved once against ALL row windows, never repacked
	# because the player chose another seal or the camera sees a new fragment.
	var candidates: Array[Vector2] = [desired]
	for ring in range(1, 5):
		for direction in 12:
			var a := TAU * direction / 12.0 + _noise(salt) * 0.4
			candidates.append(desired + Vector2(cos(a), sin(a)) * ring * 48)
	candidates.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return a.distance_squared_to(desired) < b.distance_squared_to(desired))
	for gain: float in [1.0, 0.85, 0.70]:
		for at in candidates:
			if not _group(chapter, kind, at, requested * gain,
					-0.18 + _noise(salt + 3) * 0.36, salt, 0.96):
				continue
			return true
	return false


func _interior(chapter: int) -> void:
	var masses: Array[Vector3] = []
	for row in 25:
		for column in 11:
			var salt := chapter * 193 + row * 71 + column * 23
			var at := Vector2(72 + column * 114, 1390 - row * 140)
			at += Vector2(_noise(salt) - 0.5, _noise(salt + 17) - 0.5) * 40.0
			masses.append(Vector3(at.x, at.y, salt))
	var details: Array[Vector3] = []
	for row in 36:
		for column in 16:
			var salt := chapter * 307 + row * 83 + column * 31
			var at := Vector2(42 + column * 80, 1400 - row * 96)
			at += Vector2(_noise(salt) - 0.5, _noise(salt + 11) - 0.5) * 27.0
			details.append(Vector3(at.x, at.y, salt))
	# Row-order packing spent each shared window's budget on its near edge.
	# Stable salt order distributes the same budget throughout the full chapter.
	for candidates: Array[Vector3] in [masses, details]:
		candidates.sort_custom(func(a: Vector3, b: Vector3) -> bool:
			return _noise(int(a.z) + 211) < _noise(int(b.z) + 211))
		for candidate in candidates:
			_scatter(chapter, Vector2(candidate.x, candidate.y), int(candidate.z), candidates == details)


func _scatter(chapter: int, pixels: Vector2, salt: int, detail: bool) -> void:
	var kinds: Array = SCATTER_KINDS[chapter - 1]
	var details: Array = SCATTER_DETAILS[chapter - 1]
	for attempt in 9:
		var offset := Vector2.ZERO if attempt == 0 else \
			Vector2(cos(attempt * 2.4 + _noise(salt) * TAU),
				sin(attempt * 2.4 + _noise(salt) * TAU)) * (26 + attempt * 5)
		var choices := details if detail else kinds
		var kind: int = choices[posmod(salt + attempt * 3, choices.size())]
		var size := (0.021 if detail else 0.038) * (0.84 + _noise(salt + 47) * 0.32)
		if attempt >= 5:
			size *= 0.80
		var height := 0.90 + _noise(salt + 59) * 0.20
		if _group(chapter, kind, pixels + offset, size, _noise(salt + attempt) * TAU,
				salt + attempt, height, detail, 0.95 if detail else 0.76):
			return


func _on_sheet(point: Vector2) -> Vector2:
	return Vector2((point.x / PAPER_PIXELS.x - 0.5) * _sheet.x,
		(0.5 - point.y / PAPER_PIXELS.y) * _sheet.y)


func _group(chapter: int, kind: int, pixels: Vector2, size: float, angle: float,
		salt: int, height_scale: float = 1.0, undergrowth: bool = false, quota: float = 0.48) -> bool:
	var center := _on_sheet(pixels)
	var radius := size * (Scenery.POCKET_FOOTPRINT if kind == Scenery.POCKET_KIND else FOOTPRINT)
	var ground_radius := size * Scenery.POCKET_BASE_RADIUS if kind == Scenery.POCKET_KIND else radius
	var recipe_height: float = size * Scenery.RECIPE_HEIGHTS[chapter - 1][kind] * height_scale
	if absf(center.x) + radius > _sheet.x * 0.5 - 0.0005 \
			or center.y - radius < -_sheet.y * 0.5 + 0.004 \
			or center.y + radius > _sheet.y * 0.5 - _windows.back().y - 0.004:
		return false
	for other in _occupied:
		var separation := maxf(ground_radius, other.z) * 0.90 if undergrowth else ground_radius + other.z + 0.004
		if center.distance_to(Vector2(other.x, other.y)) < separation:
			return false
	if not _clear_group(chapter, kind, center, size, angle, salt, height_scale):
		return false
	var gain := HEIGHT_GAIN
	if not _clear_group(chapter, kind, center, size, angle, salt, height_scale * gain):
		gain = 1.0
	var cost := _sculpt.triangle_cost(chapter, kind, salt)
	for window in _windows.size():
		if absf(center.y + _windows[window].y) <= _sheet.y * 0.5 + radius \
				and _window_triangles[window] + cost > int(MAX_PROP_TRIANGLES * quota):
			return false
	for window in _windows.size():
		if absf(center.y + _windows[window].y) <= _sheet.y * 0.5 + radius:
			_window_triangles[window] += cost
	_occupied.append(Vector3(center.x, center.y, ground_radius))
	_placements.append({"position": Vector3(center.x, center.y, PROP_LIFT), "radius": radius,
		"kind": kind, "size": size, "angle": angle, "salt": salt, "height_scale": height_scale * gain,
		"height": PROP_LIFT + recipe_height * gain, "triangles": cost,
		"stratum": "low" if undergrowth else ("high" if quota < 0.5 else "middle")})
	return true


func _clear_group(chapter: int, kind: int, center: Vector2, size: float, angle: float,
		salt: int, height_scale: float) -> bool:
	var radius := size * (Scenery.POCKET_FOOTPRINT if kind == Scenery.POCKET_KIND else FOOTPRINT)
	var height: float = PROP_LIFT + size * Scenery.RECIPE_HEIGHTS[chapter - 1][kind] * height_scale
	if kind != Scenery.POCKET_KIND:
		return _clear(center, radius, height)
	# A broad ground mound is not the silhouette of the whole tall sculpture.
	# Project each mesh component's convex hull, keeping the crypt portal empty.
	# Boundary components are clipped to the same physical sheet as the shader.
	if not _clear(center, size * Scenery.POCKET_BASE_RADIUS, PROP_LIFT + size * 0.10):
		return false
	var pose := Transform3D(Basis(Vector3(0, 0, 1), angle).scaled(
		Vector3(size, size, size * height_scale)), Vector3(center.x, center.y, PROP_LIFT))
	var pieces: Array[Dictionary] = []
	for piece in _sculpt.silhouettes(chapter, kind, salt):
		var points: PackedVector3Array = pose * (piece.points as PackedVector3Array)
		var bounds := Rect2(Vector2(points[0].x, points[0].y), Vector2.ZERO)
		for point in points:
			bounds = bounds.expand(Vector2(point.x, point.y))
		pieces.append({"points": points, "bounds": bounds, "faces": piece.faces})
	for window in _windows.size():
		var local := center + _windows[window]
		if absf(local.y) > _sheet.y * 0.5 + radius:
			continue
		var sheet_rect := Rect2(-_sheet * 0.5 - _windows[window], _sheet)
		var in_frame := _in_frame(local, radius, height)
		for piece in pieces:
			var points: PackedVector3Array = piece.points
			var bounds: Rect2 = piece.bounds
			if not bounds.grow(0.000001).intersects(sheet_rect):
				continue
			if not sheet_rect.encloses(bounds):
				var vertices: PackedVector3Array = pose * (piece.faces as PackedVector3Array)
				points = PackedVector3Array()
				for triangle in vertices.size() / 3:
					var polygon: Array[Vector3] = [vertices[triangle * 3], vertices[triangle * 3 + 1], vertices[triangle * 3 + 2]]
					for axis in 2:
						polygon = _clip_face(polygon, axis, sheet_rect.position[axis], false)
						polygon = _clip_face(polygon, axis, sheet_rect.end[axis], true)
					points.append_array(PackedVector3Array(polygon))
			if points.is_empty():
				continue
			if not in_frame:
				for point in points:
					var framed := _frame_pose * Vector3(point.x + _windows[window].x, point.y + _windows[window].y, point.z)
					var ndc := Vector2(framed.x / FRAME_ASPECT, framed.y) / (-framed.z * FRAME_HALF_HEIGHT)
					if framed.z >= 0 or absf(ndc.x) >= 0.985 or absf(ndc.y) >= 0.985:
						return false
			for eye in EYES:
				var origin := Vector2(eye.x, eye.y) - _windows[window]
				var projected := PackedVector2Array()
				for point in points:
					var base := Vector2(point.x, point.y)
					projected.append(origin + (base - origin) * eye.z / (eye.z - point.z))
				var hull := Geometry2D.convex_hull(projected)
				if not _clear_polygon(hull, window, sheet_rect):
					return false
	return true


static func _clip_face(polygon: Array[Vector3], axis: int, limit: float, upper: bool) -> Array[Vector3]:
	var result: Array[Vector3] = []
	if polygon.is_empty():
		return result
	var previous := polygon[-1]
	var before := (previous[axis] - limit) * (1.0 if upper else -1.0)
	for point in polygon:
		var distance := (point[axis] - limit) * (1.0 if upper else -1.0)
		if (distance <= 0) != (before <= 0):
			result.append(previous.lerp(point, before / (before - distance)))
		if distance <= 0:
			result.append(point)
		previous = point
		before = distance
	return result


func _clear_polygon(polygon: PackedVector2Array, window: int, sheet_rect: Rect2) -> bool:
	var sweep := Rect2(polygon[0], Vector2.ZERO)
	for point in polygon:
		sweep = sweep.expand(point)
	var ink_margin := ROAD_INK_RADIUS_PIXELS * maxf(_sheet.x / PAPER_PIXELS.x, _sheet.y / PAPER_PIXELS.y)
	for pawn: Vector2 in _pawn_windows[window]:
		if sweep.grow(PAWN_MARGIN).has_point(pawn) and _point_polygon_distance(pawn, polygon) < PAWN_MARGIN:
			return false
	for rect in _sign_rects:
		if not rect.intersects(sheet_rect) or not rect.intersects(sweep):
			continue
		var visible := rect.intersection(sheet_rect)
		if Geometry2D.is_point_in_polygon(visible.position, polygon):
			return false
		for edge in polygon.size() - 1:
			if _rect_distance(polygon[edge], polygon[edge + 1], visible) < 0.000001:
				return false
	for route in _roads.size():
		if not _road_bounds[route].intersects(sheet_rect) or not _road_bounds[route].intersects(sweep):
			continue
		var road := _roads[route]
		var segments: Array = _road_segment_bounds[route]
		for index in road.size() - 1:
			if not segments[index].intersects(sheet_rect) or not segments[index].intersects(sweep):
				continue
			var line := _clip_line(road[index], road[index + 1], sheet_rect.grow(ink_margin))
			if line.is_empty():
				continue
			if Geometry2D.is_point_in_polygon(line[0], polygon):
				return false
			for edge in polygon.size() - 1:
				if _segments_distance(polygon[edge], polygon[edge + 1], line[0], line[1]) < ink_margin:
					return false
	return true


static func _point_polygon_distance(point: Vector2, polygon: PackedVector2Array) -> float:
	if Geometry2D.is_point_in_polygon(point, polygon):
		return 0.0
	var distance := INF
	for edge in polygon.size() - 1:
		distance = minf(distance, _segment_distance(point, polygon[edge], polygon[edge + 1]))
	return distance


static func _clip_line(a: Vector2, b: Vector2, rect: Rect2) -> PackedVector2Array:
	var lo := 0.0
	var hi := 1.0
	var direction := b - a
	for axis in 2:
		if absf(direction[axis]) < 0.00000001:
			if a[axis] < rect.position[axis] or a[axis] > rect.end[axis]:
				return PackedVector2Array()
			continue
		var first := (rect.position[axis] - a[axis]) / direction[axis]
		var last := (rect.end[axis] - a[axis]) / direction[axis]
		lo = maxf(lo, minf(first, last))
		hi = minf(hi, maxf(first, last))
		if lo > hi:
			return PackedVector2Array()
	return PackedVector2Array([a + direction * lo, a + direction * hi])


func _in_frame(center: Vector2, radius: float, height: float) -> bool:
	# Both aspects share horizontal bounds; 16:9 has the stricter vertical bound.
	for x: float in [-1, 1]:
		for y: float in [-1, 1]:
			for z: float in [0, height]:
				var at := _frame_pose * Vector3(
					clampf(center.x + x * radius, -_sheet.x * 0.5, _sheet.x * 0.5),
					clampf(center.y + y * radius, -_sheet.y * 0.5, _sheet.y * 0.5), z)
				var ndc := Vector2(at.x / FRAME_ASPECT, at.y) / (-at.z * FRAME_HALF_HEIGHT)
				if at.z >= 0 or absf(ndc.x) >= 0.985 or absf(ndc.y) >= 0.985:
					return false
	return true


func _clear(center: Vector2, radius: float, height: float) -> bool:
	for window in _windows.size():
		var local := center + _windows[window]
		if absf(local.y) > _sheet.y * 0.5 + radius:
			continue
		# Partial boundary groups are clipped to the physical sheet, not moved.
		if not _in_frame(local, radius, height):
			return false
		if not _clear_window(center, radius, height, window):
			return false
	return true


func _clear_window(center: Vector2, radius: float, height: float, window: int) -> bool:
	for eye in EYES:
		var origin := Vector2(eye.x, eye.y) - _windows[window]
		# One enclosing sweep rejects distant obstacles before the four exact
		# capsule intervals, without changing their margins or height coverage.
		var top_scale := eye.z / (eye.z - height)
		var top := origin + (center - origin) * top_scale
		var sweep_bounds := Rect2(center, Vector2.ZERO).expand(top).grow(radius * top_scale)
		var signs: Array[Rect2] = []
		for rect in _sign_rects:
			if rect.intersects(sweep_bounds):
				signs.append(rect)
		var routes: Array[int] = []
		for route in _roads.size():
			if _road_bounds[route].intersects(sweep_bounds):
				routes.append(route)
		var previous := center
		for sample in range(1, 5):
			var z := height * sample / 4.0
			var scale := eye.z / (eye.z - z)
			var probe := origin + (center - origin) * scale
			var projected_radius := radius * scale
			var sweep := Rect2(previous, Vector2.ZERO).expand(probe).grow(projected_radius)
			# Each short interval is enclosed in a capsule with its largest radius.
			# This protects all heights, not just sampled points at the foot/top.
			for pawn: Vector2 in _pawn_windows[window]:
				if _segment_distance(pawn, previous, probe) < projected_radius + PAWN_MARGIN:
					return false
			for sign_rect in signs:
				if not sign_rect.intersects(sweep):
					continue
				if _rect_distance(previous, probe, sign_rect) < projected_radius:
					return false
			for route in routes:
				var road := _roads[route]
				var segments: Array = _road_segment_bounds[route]
				for index in maxi(0, road.size() - 1):
					if not segments[index].intersects(sweep):
						continue
					if _segments_distance(previous, probe, road[index], road[index + 1]) < projected_radius + ROAD_MARGIN:
						return false
			previous = probe
	return true


func _banks(chapter: int) -> void:
	# Low, joined ground in the same internal pockets; every strip still goes
	# through the full road/seal/pawn projection test and the old bank budget.
	for band in 17:
		for lane in 3:
			var salt := chapter * 631 + band * 59 + lane * 29
			var at := Vector2(400 + lane * 240, 1280 - band * 200)
			at += Vector2(_noise(salt) - 0.5, _noise(salt + 11) - 0.5) * 32
			var kink := 14.0 if chapter == 1 else (-12.0 if chapter == 3 else 0.0)
			var ridge := PackedVector2Array([at + Vector2(-42, 10),
				at + Vector2(0, kink), at + Vector2(44, -10)])
			_bank_path(chapter, ridge, 0.022, 0.012)
	if chapter == 1:
		var spine := Ink.river_path(_composition)
		for side in [-1.0, 1.0]:
			var roots := PackedVector2Array()
			for index in range(1, spine.size() - 1):
				var tangent := (spine[index + 1] - spine[index - 1]).normalized()
				var spread: float = side * (65 + sin(index * 0.71 + side) * 34)
				roots.append(spine[index] + Vector2(-tangent.y, tangent.x) * spread)
			_bank_path(chapter, roots, 0.035, 0.014)
	elif chapter == 2:
		var center: Vector2 = _composition.center
		for side in [-1.0, 1.0]:
			var graves := PackedVector2Array()
			for index in 25:
				var a := PI * index / 24.0
				graves.append(center + Vector2(side * sin(a) * 320, cos(a) * 420))
			_bank_path(chapter, graves, 0.037, 0.012)
	else:
		for row in range(-1, 8):
			var edge := PackedVector2Array()
			for index in 15:
				edge.append(Vector2(100 + index * 77, 1200 - row * 400 + sin(index * 0.7) * 8))
			_bank_path(chapter, edge, 0.030, 0.018)


func _bank_path(chapter: int, path: PackedVector2Array, span: float, rise: float) -> void:
	var run: Array[Vector3] = []
	var widths: Array[float] = []
	var heights: Array[float] = []
	for index in path.size():
		var center := _on_sheet(path[index])
		var width := span * (0.85 + _noise(index + chapter * 19) * 0.30)
		width = minf(width, _sheet.x * 0.5 - absf(center.x) - 0.003)
		var height := rise * (0.82 + _noise(index + chapter * 31) * 0.25)
		var valid := width > 0.008 and _clear(center, width, height + PROP_LIFT)
		if valid and not run.is_empty():
			var before := Vector2(run.back().x, run.back().y)
			# One envelope covers the entire joined strip, not only its midpoint.
			valid = _clear(before.lerp(center, 0.5),
				maxf(width, widths.back()) + before.distance_to(center) * 0.5,
				maxf(height, heights.back()) + PROP_LIFT)
		if not valid:
			if run.size() > 1:
				_store_bank(run, widths, heights)
			run.clear()
			widths.clear()
			heights.clear()
			continue
		run.append(Vector3(center.x, center.y, 0.001))
		widths.append(width)
		heights.append(height)
	if run.size() > 1:
		_store_bank(run, widths, heights)


func _store_bank(points: Array[Vector3], widths: Array[float], heights: Array[float]) -> void:
	var cost := (points.size() - 1) * 8
	var lo := points[0].y
	var hi := lo
	for point in points:
		lo = minf(lo, point.y)
		hi = maxf(hi, point.y)
	for window in _windows.size():
		if hi + _windows[window].y < -_sheet.y * 0.5 - 0.06 \
				or lo + _windows[window].y > _sheet.y * 0.5 + 0.06:
			continue
		if _bank_triangles[window] + cost > MAX_BANK_TRIANGLES:
			return
	for window in _windows.size():
		if hi + _windows[window].y >= -_sheet.y * 0.5 - 0.06 \
				and lo + _windows[window].y <= _sheet.y * 0.5 + 0.06:
			_bank_triangles[window] += cost
	_banks_catalog.append({"points": points.duplicate(), "widths": widths.duplicate(), "heights": heights.duplicate()})


static func _rect_distance(a: Vector2, b: Vector2, rect: Rect2) -> float:
	if rect.has_point(a) or rect.has_point(b):
		return 0.0
	var top_right := Vector2(rect.end.x, rect.position.y)
	var bottom_left := Vector2(rect.position.x, rect.end.y)
	return minf(minf(_segments_distance(a, b, rect.position, top_right),
		_segments_distance(a, b, top_right, rect.end)),
		minf(_segments_distance(a, b, rect.end, bottom_left),
		_segments_distance(a, b, bottom_left, rect.position)))


static func _segments_distance(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> float:
	var u := b - a
	var v := d - c
	var denominator := u.cross(v)
	if absf(denominator) > 0.00000001:
		var t := (c - a).cross(v) / denominator
		var s := (c - a).cross(u) / denominator
		if t >= 0.0 and t <= 1.0 and s >= 0.0 and s <= 1.0:
			return 0.0
	return minf(minf(_segment_distance(a, c, d), _segment_distance(b, c, d)),
		minf(_segment_distance(c, a, b), _segment_distance(d, a, b)))


static func _segment_distance(point: Vector2, a: Vector2, b: Vector2) -> float:
	var segment := b - a
	var t := 0.0 if segment.length_squared() < 0.00000001 else \
		clampf((point - a).dot(segment) / segment.length_squared(), 0.0, 1.0)
	return point.distance_to(a + segment * t)


static func _noise(salt: int) -> float:
	return fposmod(sin(float(salt) * 12.9898 + 4.1414) * 43758.5453, 1.0)
