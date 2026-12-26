extends Node3D

const Scenery := preload("res://scripts/route_scenery.gd")
const RoutePaper := preload("res://scripts/route_paper.gd")
const Folio := preload("res://scripts/opponents_folio.gd")
const MAP_FOV := 43.0
const MAP_ROTATION := Vector3(-0.735, 0, 0)
const PAPER_PIXELS := Vector2(1280, 1440)
const MAX_VISIBLE_TRIANGLES := 70000
const OBSTACLE_STEP := 0.10
const PROP_LIFT := 0.001
const PAWN_MARGIN := 0.060
const ROAD_MARGIN := 0.022
const ROAD_INK_RADIUS_PIXELS := 16.0
const FRAME_HALF_HEIGHT := tan(deg_to_rad(MAP_FOV) * 0.5)
const FRAME_ASPECT := 16.0 / 9.0
const EYES: Array[Vector3] = [Vector3(0.06, -1.0940, 0.8980), Vector3(0, -1.0476, 0.9952)]

var _sheet := Vector2(1.18, 1.30)
var _sign_rects: Array[Rect2] = []
var _roads: Array[PackedVector2Array] = []
var _road_segment_bounds: Array = []
var _road_bounds: Array = []
var _road_buckets: Dictionary = {}
var _sign_buckets: Dictionary = {}
var _windows: Array[Vector2] = []
var _window_rects: Array[Rect2] = []
var _pawn_windows: Array = []
var _window_triangles: Array[int] = []
var _placements: Array[Dictionary] = []
var _pieces: Array[Dictionary] = []
var _reserves: Array[Rect2] = []
var _crowns: Array[Vector3] = []
var _crown_polygons: Array[PackedVector2Array] = []
var _crown_buckets: Dictionary = {}
var _meshes: Dictionary = {}
var _bottom := 0.0
var _top := 0.0
var _chapter := 1
var _sculpt: Scenery
var _catalog_key := ""
var _ravine := Vector2.ZERO
var composition_stats: Dictionary = {}
var _rejections: Dictionary = {}
var _frame_pose := Transform3D(Basis.from_euler(MAP_ROTATION),
	Vector3(0.06, 1.66, 1.12)).affine_inverse() * Folio.rest_pose()


static func key_for(paper: RoutePaper, sheet_size: Vector2) -> String:
	return str(paper.chapter) + ":" + str(sheet_size) + ":" + JSON.stringify(paper.nodes)


func prepare(paper: RoutePaper, sheet_size: Vector2) -> void:
	if not paper.pawn_point.is_finite():
		return
	var key := key_for(paper, sheet_size)
	if key == _catalog_key:
		return
	_reset_catalog(paper, sheet_size)
	_prepare_obstacles(paper)
	_prepare_windows(paper)
	_build_composition(paper)
	_catalog_key = key


func _reset_catalog(paper: RoutePaper, sheet_size: Vector2) -> void:
	_sheet = sheet_size
	_chapter = clampi(paper.chapter, 1, 3)
	_sign_rects.clear()
	_roads.clear()
	_road_segment_bounds.clear()
	_road_bounds.clear()
	_road_buckets.clear()
	_sign_buckets.clear()
	_windows.clear()
	_window_rects.clear()
	_pawn_windows.clear()
	_pieces.clear()
	_placements.clear()
	_reserves.clear()
	_crowns.clear()
	_crown_polygons.clear()
	_crown_buckets.clear()
	_meshes.clear()
	_rejections.clear()


func _prepare_obstacles(paper: RoutePaper) -> void:
	for index in paper.world_points.size():
		var point := paper.world_points[index]
		if not point.is_finite():
			continue
		var ink := Vector2(127, 157) * 1.15 if bool(paper.nodes[index].boss) else Vector2(104, 116)
		var pixel_extent := ink * paper.stamp_scale(index)
		var padding := Vector2(7, 7)
		if _chapter == 1 and not bool(paper.nodes[index].boss):
			# Bounds include the actual scaled strokes, not the selectable
			# circle or a common oversized rectangle around every glyph.
			var kind: String = paper.nodes[index].get("kind", "battle")
			match kind:
				"battle", "elite":
					match String(paper.nodes[index].foe):
						"cantor":
							pixel_extent = Vector2(66, 77)
						"sexton":
							pixel_extent = Vector2(64, 63)
						"warden":
							pixel_extent = Vector2(56, 65)
				"altar":
					pixel_extent = Vector2(62, 51)
				"sacrifice":
					pixel_extent = Vector2(47, 64)
				"ritual":
					pixel_extent = Vector2(54, 60)
				"confession":
					pixel_extent = Vector2(51, 58)
				"treasury":
					pixel_extent = Vector2(52, 61)
			padding = Vector2(4, 4)
		if paper.nodes[index].get("kind", "") == "elite":
			pixel_extent.x = maxf(pixel_extent.x, 86.0)
			pixel_extent.y = maxf(pixel_extent.y, 86.0)
		var extent := (pixel_extent + padding) * _sheet / PAPER_PIXELS
		_sign_rects.append(Rect2(_on_sheet(point) - extent, extent * 2.0))
	# All saved curves reserve physical and projected space, even before a
	# branch is highlighted. Progress changes the window, not the landscape.
	for curve in paper.world_roads:
		var line := PackedVector2Array()
		for point in curve:
			line.append(_on_sheet(point))
		_roads.append(line)
		var segments: Array[Rect2] = []
		var bounds: Array[Rect2] = []
		for segment in line.size() - 1:
			var rect := Rect2(line[segment], Vector2.ZERO).expand(line[segment + 1])
			bounds.append(rect)
			segments.append(rect.grow(ROAD_MARGIN))
		_road_segment_bounds.append(segments)
		_road_bounds.append(bounds)
	for index in _sign_rects.size():
		_bucket_add(_sign_buckets, _sign_rects[index], index)
	for route in _roads.size():
		for segment in _roads[route].size() - 1:
			_bucket_add(_road_buckets, _road_segment_bounds[route][segment], Vector2i(route, segment))


func _prepare_windows(paper: RoutePaper) -> void:
	var count := 1
	for node in paper.nodes:
		count = maxi(count, int(node.row) + 1)
	for window in count:
		var pixels := maxf(0.0, window * paper.row_step() - 40.0)
		_windows.append(Vector2(0, -pixels * _sheet.y / PAPER_PIXELS.y))
		_window_rects.append(Rect2(-_sheet * 0.5 - _windows.back(), _sheet))
		var pawns: Array[Vector2] = []
		if window == 0:
			pawns.append(_on_sheet(paper.world_composition.pawn))
		else:
			for index in paper.nodes.size():
				if int(paper.nodes[index].row) == window - 1:
					pawns.append(_on_sheet(paper.world_points[index]))
		_pawn_windows.append(pawns)
	_window_triangles.resize(count)
	_window_triangles.fill(0)
	_bottom = -_sheet.y * 0.5 + 0.004
	_top = _sheet.y * 0.5 + maxf(0, (count - 1) * paper.row_step() - 40) * _sheet.y / PAPER_PIXELS.y - 0.004
	_ravine = _on_sheet(Vector2(965, -380))


func _build_composition(paper: RoutePaper) -> void:
	_sculpt = Scenery.new()
	var before := Time.get_ticks_usec()
	if _chapter == 1:
		_forest()
	elif _chapter == 2:
		_necropolis(paper)
	else:
		_temple(paper)
	var decor_ms := (Time.get_ticks_usec() - before) / 1000.0
	_sculpt = null
	var counts: Dictionary = {}
	for feature in _placements:
		counts[feature.kind] = int(counts.get(feature.kind, 0)) + 1
	composition_stats = {"features": counts, "triangles": _window_triangles.duplicate(),
		"mesh_cache_windows": 0, "decor_ms": decor_ms, "rejections": _rejections.duplicate()}


func rebuild(paper: RoutePaper, sheet_size: Vector2) -> void:
	if not paper.pawn_point.is_finite():
		for child in get_children():
			remove_child(child)
			child.queue_free()
		return
	prepare(paper, sheet_size)
	var offset := -paper.window_offset.y * _sheet.y / PAPER_PIXELS.y
	var window := str(paper.window_offset.y)
	if not _meshes.has(window):
		var visible: Array[Dictionary] = []
		for piece in _pieces:
			var bounds: Rect2 = piece.bounds
			if bounds.end.y + offset < -_sheet.y * 0.5 or bounds.position.y + offset > _sheet.y * 0.5:
				continue
			visible.append(piece)
		_meshes[window] = Scenery.mesh_for(visible, Vector3(0, offset, 0))
		composition_stats.mesh_cache_windows = _meshes.size()
	if get_child_count() == 1 and (get_child(0) as MeshInstance3D).mesh == _meshes[window]:
		return
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var instance := MeshInstance3D.new()
	instance.name = "ChapterMiniatures"
	instance.mesh = _meshes[window]
	instance.layers = 2
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(instance)


func _land_clearance(point: Vector2, minimum: float = -INF) -> float:
	var distance := minf(_sheet.x * 0.5 - 0.004 - absf(point.x),
		minf(point.y - _bottom, _top - point.y))
	if distance < minimum:
		return distance
	var nearby := Rect2(point - Vector2.ONE * 0.08, Vector2.ONE * 0.16)
	for hit: Vector2i in _bucket_hits(_road_buckets, nearby):
		distance = minf(distance, _segment_distance(point, _roads[hit.x][hit.y],
			_roads[hit.x][hit.y + 1]) - 0.044)
		if distance < minimum:
			return distance
	for index: int in _bucket_hits(_sign_buckets, nearby):
		var rect := _sign_rects[index]
		var q := (point - rect.get_center()).abs() - rect.size * 0.5
		var outside := Vector2(maxf(q.x, 0), maxf(q.y, 0)).length()
		distance = minf(distance, outside + minf(maxf(q.x, q.y), 0) - 0.008)
		if distance < minimum:
			return distance
	for pawns: Array in _pawn_windows:
		for pawn: Vector2 in pawns:
			distance = minf(distance, point.distance_to(pawn) - PAWN_MARGIN - 0.006)
			if distance < minimum:
				return distance
	for offset in _windows:
		if absf(point.y + offset.y) > _sheet.y * 0.5:
			continue
		var framed := _frame_pose * Vector3(point.x, point.y + offset.y, _paper_clearance(point))
		var half_height := -framed.z * FRAME_HALF_HEIGHT * 0.985
		distance = minf(distance, minf(half_height - absf(framed.y),
			(half_height * FRAME_ASPECT - absf(framed.x)) / FRAME_ASPECT))
		if distance < minimum:
			return distance
	return distance


func _paper_clearance(point: Vector2) -> float:
	return PROP_LIFT + 0.004 * pow(absf(point.x * 2.0 / _sheet.x), 12.0)


func _ground_at(point: Vector2) -> float:
	if absf(point.x) > _sheet.x * 0.5 - 0.004 \
			or point.y < _bottom or point.y > _top:
		return INF
	return _paper_clearance(point)


func _fallen_tree() -> void:
	# All future paths are physical corridors. Fit a single windthrow to a
	# free bank pocket instead of allowing a picturesque log to block a path.
	for gain: float in [0.55, 0.42, 0.35]:
		for angle: float in [-0.55, 0, 0.55, -1.0, 1.0]:
			for attempt in 77:
				var center := _ravine + Vector2((attempt % 11 - 5) * 0.030, (attempt / 11 - 3) * 0.030)
				if _land_clearance(center) < 0.008 * gain:
					continue
				var across := Vector2(0.075, 0.085).rotated(0.29 + angle) * gain
				var a := center - across
				var b := center + across
				var ah := _ground_at(a)
				var bh := _ground_at(b)
				if not is_finite(ah) or not is_finite(bh):
					continue
				var first := Vector3(a.x, a.y, ah)
				var last := Vector3(b.x, b.y, bh)
				var supported := true
				# Fit actual cap vertices, including radii, to each paper bank.
				for fit in 4:
					var feet := Scenery.uprooted_feet(first, last, 1103, gain)
					var shifts: Array[float] = [-INF, -INF]
					for end in 2:
						for point in feet[end]:
							var ground := _ground_at(Vector2(point.x, point.y))
							if not is_finite(ground):
								supported = false
								break
							shifts[end] = maxf(shifts[end], ground - point.z)
					if not supported:
						break
					if shifts[0] == 0.0 and shifts[1] == 0.0:
						break
					first.z += shifts[0]
					last.z += shifts[1]
				if supported and _accept(_sculpt.uprooted(first, last, 1103, gain), "ravine_trunk"):
					return


func _forest() -> void:
	_fallen_tree()
	# One world-anchored stand covers the sheet. Paths and signs subtract
	# clearings from it; there are no separate rim walls or grove centres.
	var spacing := 0.032
	var seeds: Array[Vector3] = []
	for row in ceili((_top - _bottom) / spacing):
		for column in ceili((_sheet.x - 0.04) / spacing):
			var salt := row * 193 + column * 71 + 113
			var at := Vector2(-_sheet.x * 0.5 + 0.02 + column * spacing,
				_bottom + 0.02 + row * spacing)
			at += Vector2(_noise(salt) - 0.5, _noise(salt + 13) - 0.5) * spacing * 0.80
			at += Vector2(sin(at.y * 13.0 + at.x * 5.0),
				cos(at.x * 11.0 - at.y * 7.0)) * 0.012
			seeds.append(Vector3(at.x, at.y, salt))
	seeds.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return _noise(int(a.z) + 211) < _noise(int(b.z) + 211))
	var accents: Array[Vector3] = []
	for candidate in seeds:
		var at := Vector2(candidate.x, candidate.y)
		var salt := int(candidate.z)
		if not is_finite(_ground_at(at)) or _land_clearance(at, 0.0) < 0:
			continue
		var age := smoothstep(-1.3, 1.3, sin(at.x * 9.0 + at.y * 4.0)
			+ cos(at.y * 6.0 - at.x * 5.0) * 0.65)
		var edge := smoothstep(_sheet.x * 0.34, _sheet.x * 0.48, absf(at.x))
		var grove := 0.5 + sin(at.y * 5.1 + signf(at.x) * 1.7) * 0.5
		if grove > 0.82 and _noise(salt + 59) < edge * 0.65:
			continue
		age = lerpf(age, age * (0.28 + grove * 0.62), edge)
		var rise := 0.085 + age * 0.125 + (_noise(salt + 47) - 0.5) * 0.026
		rise *= lerpf(1.0, 0.62 + grove * 0.38, edge)
		var footprint := Vector2(0.030 - age * 0.006, 0.026 - age * 0.004)
		footprint *= 0.88 + _noise(salt + 23) * 0.25
		var lean := Vector2(sin(at.y * 5.0), cos(at.x * 7.0 + at.y * 4.0)) * 0.004
		if _forest_tree(at, rise, footprint, lean, salt * 0.17, salt) and posmod(salt, 23) == 0:
			accents.append(candidate)
	for candidate in accents:
		var at := Vector2(candidate.x, candidate.y) + Vector2(0.027, -0.015)
		var ground := _ground_at(at)
		if is_finite(ground) and _land_clearance(at, 0.0) >= 0:
			_accept(_sculpt.undergrowth(Vector3(at.x, at.y, ground), int(candidate.z)), "undergrowth", true)


func _forest_tree(at: Vector2, rise: float, footprint: Vector2, lean: Vector2,
		angle: float, salt: int) -> bool:
	var ground := _ground_at(at)
	for width: float in [1.0, 0.76]:
		var base := _sculpt.conifer_base(Vector3(at.x, at.y, ground), footprint * width, angle, salt)
		var reserved := false
		for rect in _reserves:
			if rect.intersects(base[0].bounds):
				reserved = true
				break
		if reserved:
			continue
		var outline := PackedVector2Array()
		for point: Vector3 in base[0].points:
			outline.append(Vector2(point.x, point.y))
		if not _crown_space(base) or not _clear_walk_polygon(Geometry2D.convex_hull(outline), 0.041):
			continue
		var root := _sculpt.conifer_outline(Vector3(at.x, at.y, ground), 0.045,
			footprint * width, angle, Vector2.ZERO, salt)
		var seated := _seat(root, true)
		if seated.is_empty() or not _clear_feature(seated, true):
			continue
		var walking := {0.0: true}
		for height: float in [rise, rise * 0.78, rise * 0.56, 0.045]:
			for bow: float in [1.0, 0.0]:
				var parts := _sculpt.conifer_outline(Vector3(at.x, at.y, ground),
					height, footprint * width, angle, lean * bow, salt)
				if not _crown_space(parts):
					continue
				if not walking.has(bow):
					outline.clear()
					for point: Vector3 in parts[0].points:
						outline.append(Vector2(point.x, point.y))
					walking[bow] = _clear_walk_polygon(Geometry2D.convex_hull(outline), 0.041)
				if not bool(walking[bow]):
					continue
				var tested := _seat(parts, true)
				if tested.is_empty() or not _clear_feature(tested, true):
					continue
				parts = _sculpt.conifer(Vector3(at.x, at.y, ground),
					height, footprint * width, angle, lean * bow, salt)
				if _accept(parts, "canopy_" + str(posmod(salt, 3)), true):
					_occupy_canopy(parts)
					return true
	return false


func _architecture_axis(track: int, y: float) -> Vector2:
	var x: float = [-0.48, -0.21, 0.21, 0.48][track]
	x += sin(y * 3.2 + track * 1.1) * 0.055 if _chapter == 2 else sin(y * 0.7) * 0.012
	return Vector2(x, y)


func _architecture_stairs(paper: RoutePaper, kind: String) -> void:
	var rows: Dictionary = {}
	for index in paper.nodes.size():
		if bool(paper.nodes[index].boss):
			continue
		var row: int = paper.nodes[index].row
		if not rows.has(row):
			rows[row] = []
		rows[row].append(paper.world_points[index])
	for row: int in rows:
		var points: Array = rows[row]
		if points.size() < 2:
			continue
		var side := posmod(row, points.size() - 1)
		var desired := _on_sheet((points[side] + points[side + 1]) * 0.5 + Vector2(0, -70))
		_place_stairs(desired, sin(row * 1.7) * 0.24, 0.082, 0.106, 0.038, kind)


func _masonry_points(spacing: float, seed_value: int) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for row in ceili((_top - _bottom) / spacing):
		for column in ceili((_sheet.x - 0.04) / spacing):
			var salt := row * 157 + column * 71 + seed_value
			var at := Vector2(-_sheet.x * 0.5 + 0.025 + column * spacing,
				_bottom + 0.025 + row * spacing)
			at += Vector2(_noise(salt) - 0.5, _noise(salt + 17) - 0.5) * spacing * 0.28
			if is_finite(_ground_at(at)) and _land_clearance(at, 0.0) >= 0:
				result.append(Vector3(at.x, at.y, salt))
	result.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return _noise(int(a.z) + 211) < _noise(int(b.z) + 211))
	return result


func _necropolis(paper: RoutePaper) -> void:
	_architecture_stairs(paper, "necropolis_stair")
	for candidate in _masonry_points(0.094, 293):
		var at := Vector2(candidate.x, candidate.y)
		var salt := int(candidate.z)
		if posmod(salt, 3) != 0:
			continue
		var angle := sin(at.y * 3.2 + at.x * 4.0) * 0.27
		_accept(_sculpt.sarcophagus(Vector3(at.x, at.y, _ground_at(at)), angle, salt), "sarcophagus", true)
	for track in 4:
		var previous := -1
		for step in ceili((_top - _bottom - 0.06) / 0.077):
			var y := _bottom + 0.03 + step * 0.077
			var a := _architecture_axis(track, y)
			var b := _architecture_axis(track, y + 0.078)
			var ah := _ground_at(a)
			var bh := _ground_at(b)
			if not is_finite(ah) or not is_finite(bh):
				previous = -1
				continue
			var salt := track * 197 + step * 31 + 257
			var accepted := false
			for height: float in [0.105, 0.078, 0.055]:
				var parts := _sculpt.wall(Vector3(a.x, a.y, ah), Vector3(b.x, b.y, bh), height, salt)
				if _accept(parts, "niche_wall", true, true, [previous]):
					previous = _reserves.size() - 1
					accepted = true
					break
			if not accepted:
				previous = -1
	for candidate in _masonry_points(0.060, 431):
		var at := Vector2(candidate.x, candidate.y)
		if absf(sin(at.y * 13.0 + sin(at.x * 6.0) * 0.8)) > 0.58:
			continue
		var salt := int(candidate.z)
		var angle := -cos(at.x * 6.0) * 0.35
		var axis := Vector2(0.032, 0).rotated(angle)
		if not is_finite(_ground_at(at - axis)) or not is_finite(_ground_at(at + axis)):
			continue
		for height: float in [0.092, 0.066, 0.048]:
			var parts := _sculpt.wall(Vector3(at.x - axis.x, at.y - axis.y, _ground_at(at - axis)),
				Vector3(at.x + axis.x, at.y + axis.y, _ground_at(at + axis)), height, salt)
			if _accept(parts, "niche_wall", true):
				break
	for candidate in _masonry_points(0.048, 257):
		var at := Vector2(candidate.x, candidate.y)
		var salt := int(candidate.z)
		_accept(_sculpt.grave(Vector3(at.x, at.y, _ground_at(at)),
			sin(at.y * 3.2 + at.x * 4.0) * 0.27, salt), "burial_row", true)


func _temple(paper: RoutePaper) -> void:
	# One terminal altar belongs to the architecture, not one altar per window.
	var boss: Vector2 = paper.world_points.back()
	var desired := _on_sheet(boss + Vector2(0, -480))
	for attempt in 9:
		var at := desired + Vector2((attempt % 3 - 1) * 0.035, (attempt / 3 - 1) * 0.035)
		for height: float in [0.145, 0.115, 0.085]:
			if _accept(_sculpt.altar(Vector3(at.x, at.y, PROP_LIFT), height), "single_great_altar", false):
				break
		if not _placements.is_empty() and _placements.back().kind == "single_great_altar":
			break
	_architecture_stairs(paper, "temple_stair")
	for candidate in _masonry_points(0.120, 593):
		if posmod(int(candidate.z), 4) != 0:
			continue
		var at := Vector2(candidate.x, candidate.y)
		if at.x < 0.08:
			continue
		_accept(_sculpt.choir(Vector3(at.x, at.y, _ground_at(at)), sin(at.y * 0.7) * 0.12,
			int(candidate.z)), "right_choir", true)
	for track in 4:
		var previous := Vector3.INF
		var previous_column := -1
		var previous_arch := -1
		for bay in ceili((_top - _bottom - 0.08) / 0.130):
			var salt := track * 193 + bay * 137 + 307
			var at := _architecture_axis(track, _bottom + 0.04 + bay * 0.130)
			var ground := _ground_at(at)
			if not is_finite(ground):
				previous = Vector3.INF
				previous_arch = -1
				continue
			var point := Vector3(at.x, at.y, ground)
			var broken := posmod(salt, 4) == 1
			if not _accept(_sculpt.column(point, 0.054 if broken else 0.105,
					0.011 + _noise(salt + 7) * 0.002, salt, broken), "basilica_column", true):
				previous = Vector3.INF
				previous_arch = -1
				continue
			var column := _reserves.size() - 1
			if previous != Vector3.INF:
				var joined := _accept(_sculpt.vault(previous, point, 0.115 if broken else 0.145, salt,
					broken or posmod(salt, 5) == 0), "vault_arch", true, true,
					[previous_column, column, previous_arch])
				previous_arch = _reserves.size() - 1 if joined else -1
			previous = point
			previous_column = column
	for candidate in _masonry_points(0.078, 647):
		var at := Vector2(candidate.x, candidate.y)
		if absf(sin(at.y * 11.0 + sin(at.x * 5.0) * 0.6)) > 0.64:
			continue
		var salt := int(candidate.z)
		var axis := Vector2(0.043, 0).rotated(sin(at.y * 0.7) * 0.14)
		if not is_finite(_ground_at(at - axis)) or not is_finite(_ground_at(at + axis)):
			continue
		var a := Vector3(at.x - axis.x, at.y - axis.y, _ground_at(at - axis))
		var b := Vector3(at.x + axis.x, at.y + axis.y, _ground_at(at + axis))
		for height: float in [0.100, 0.075, 0.061]:
			var parts := _sculpt.vault(a, b, height, salt, posmod(salt, 3) == 0)
			if _accept(parts, "vault_arch", true):
				break
	for candidate in _masonry_points(0.065, 409):
		var at := Vector2(candidate.x, candidate.y)
		var salt := int(candidate.z)
		_accept(_sculpt.fallen_drum(Vector3(at.x, at.y, _ground_at(at)),
			sin(at.y * 0.7) * 0.12 + salt * 0.19, salt), "fallen_colonnade", true)


func _place_stairs(desired: Vector2, angle: float, width: float, depth: float,
		rise: float, kind: String) -> void:
	for attempt in 45:
		var at := desired + Vector2((attempt % 9 - 4) * 0.028, (attempt / 9 - 2) * 0.027)
		var support := _ground_at(at)
		if is_finite(support) and _accept(_sculpt.stairs(Vector3(at.x, at.y, support),
				angle, width, depth, rise), kind, true):
			return


func _crown_space(parts: Array[Dictionary]) -> bool:
	var bounds := _feature_bounds(parts)
	var center := bounds.get_center()
	var radius := _feature_radius(parts, center)
	var polygon := _feature_hull(parts)
	for index: int in _bucket_hits(_crown_buckets, bounds):
		var crown := _crowns[index]
		if center.distance_to(Vector2(crown.x, crown.y)) >= radius + crown.z:
			continue
		if not Geometry2D.intersect_polygons(polygon, _crown_polygons[index]).is_empty():
			return false
	return true


func _feature_hull(parts: Array[Dictionary]) -> PackedVector2Array:
	var points := PackedVector2Array()
	var center := _feature_bounds(parts).get_center()
	# Only the inner canopy competes for space: outer boughs may interweave,
	# while the separate projection test still checks every emitted vertex.
	for piece in parts:
		for point: Vector3 in piece.points:
			points.append(center + (Vector2(point.x, point.y) - center) * 0.78)
	return Geometry2D.convex_hull(points)


func _occupy_canopy(parts: Array[Dictionary]) -> void:
	var bounds := _feature_bounds(parts)
	var center := bounds.get_center()
	_bucket_add(_crown_buckets, bounds, _crowns.size())
	_crowns.append(Vector3(center.x, center.y, _feature_radius(parts, center)))
	_crown_polygons.append(_feature_hull(parts))


func _feature_radius(parts: Array[Dictionary], center: Vector2) -> float:
	var radius := 0.0
	for piece in parts:
		for point: Vector3 in piece.points:
			radius = maxf(radius, center.distance_to(Vector2(point.x, point.y)))
	return radius


func _feature_bounds(parts: Array[Dictionary]) -> Rect2:
	var bounds: Rect2 = parts[0].bounds
	for piece in parts:
		bounds = bounds.merge(piece.bounds)
	return bounds


func _accept(parts: Array[Dictionary], kind: String, check_reserves: bool = false,
		check_geometry: bool = true, joints: Array[int] = []) -> bool:
	if parts.is_empty():
		return false
	var grounded := kind.begins_with("canopy_") or kind in ["undergrowth", "niche_wall", "sarcophagus",
		"burial_row", "necropolis_stair", "single_great_altar", "right_choir",
		"fallen_colonnade", "basilica_column", "vault_arch", "temple_stair"]
	if grounded:
		parts = _seat(parts, kind.begins_with("canopy_") or kind == "undergrowth")
		if parts.is_empty():
			return _reject(kind, "seat")
	for piece in parts:
		for point: Vector3 in piece.points:
			if point.z < _paper_clearance(Vector2(point.x, point.y)) - 0.000001:
				return _reject(kind, "paper")
	var bounds := _feature_bounds(parts)
	if check_reserves:
		# Only adjacent longitudinal masonry may share its named end joints.
		# Transverse pieces pass no exemptions and test every current reserve.
		for index in _reserves.size():
			if index not in joints and _reserves[index].intersects(bounds):
				return _reject(kind, "reserve")
	if check_geometry and not _clear_feature(parts):
		return _reject(kind, "projection")
	var costs: Array[int] = []
	costs.resize(_windows.size())
	costs.fill(0)
	for piece in parts:
		var rect: Rect2 = piece.bounds
		for window in _windows.size():
			if rect.end.y + _windows[window].y >= -_sheet.y * 0.5 \
					and rect.position.y + _windows[window].y <= _sheet.y * 0.5:
				costs[window] += int(piece.triangles)
	for window in _windows.size():
		if _window_triangles[window] + costs[window] > MAX_VISIBLE_TRIANGLES:
			return _reject(kind, "budget")
	for window in _windows.size():
		_window_triangles[window] += costs[window]
	var first_piece := _pieces.size()
	_pieces.append_array(parts)
	var low := INF
	var high := -INF
	for piece in parts:
		low = minf(low, float(piece.low))
		high = maxf(high, float(piece.high))
	_placements.append({"kind": kind, "bounds": bounds, "triangles": costs.duplicate(),
		"first_piece": first_piece, "piece_count": parts.size(), "grounded": grounded,
		"low": low, "high": high})
	if not kind.begins_with("canopy"):
		_reserves.append(bounds.grow(0.002))
	return true


func _reject(kind: String, reason: String) -> bool:
	var key := kind + ":" + reason
	_rejections[key] = int(_rejections.get(key, 0)) + 1
	return false


func _seat(parts: Array[Dictionary], conform: bool) -> Array[Dictionary]:
	# Rigid miniature feet keep their treads level; their bottom vertices and
	# plants follow the paper's small edge curl, not a raised terrain platform.
	# All decisions use emitted vertices, including tube radii and rotated feet.
	if conform and parts.size() == 1 and (parts[0].faces as PackedVector3Array).is_empty():
		var piece: Dictionary = parts[0].duplicate()
		var points: PackedVector3Array = piece.points.duplicate()
		var low: float = piece.low
		piece.low = INF
		piece.high = -INF
		for index in points.size():
			var point := points[index]
			var ground := _ground_at(Vector2(point.x, point.y))
			if not is_finite(ground):
				return []
			point.z = ground + point.z - low
			points[index] = point
			piece.low = minf(float(piece.low), points[index].z)
			piece.high = maxf(float(piece.high), points[index].z)
		piece.points = points
		return [piece]
	var low := INF
	var ground_high := -INF
	for piece in parts:
		low = minf(low, float(piece.low))
		for point: Vector3 in piece.points:
			var height := _ground_at(Vector2(point.x, point.y))
			if not is_finite(height):
				return []
			ground_high = maxf(ground_high, height)
	var seated: Array[Dictionary] = []
	for source in parts:
		var piece: Dictionary = source.duplicate()
		var faces: PackedVector3Array = source.faces.duplicate()
		for index in faces.size():
			var point := faces[index]
			var ground := _ground_at(Vector2(point.x, point.y))
			point.z = ground + point.z - low if conform else ground_high + point.z - low
			if not conform and absf(faces[index].z - low) < 0.000001:
				point.z = ground
			faces[index] = point
		piece.faces = faces
		var unique: Dictionary = {}
		for point in faces:
			unique[point] = true
		piece.points = PackedVector3Array(unique.keys())
		var normals := PackedVector3Array()
		for triangle in faces.size() / 3:
			var at := triangle * 3
			var normal := (faces[at + 2] - faces[at]).cross(faces[at + 1] - faces[at]).normalized()
			normals.append_array(PackedVector3Array([normal, normal, normal]))
		piece.normals = normals
		piece.low = INF
		piece.high = -INF
		for point: Vector3 in piece.points:
			piece.low = minf(float(piece.low), point.z)
			piece.high = maxf(float(piece.high), point.z)
		seated.append(piece)
	return seated


func _clear_feature(parts: Array[Dictionary], walk_checked: bool = false) -> bool:
	for piece in parts:
		var points: PackedVector3Array = piece.points
		if not walk_checked and float(piece.low) <= 0.17:
			var footprint := PackedVector2Array()
			for point in points:
				footprint.append(Vector2(point.x, point.y))
			if not _clear_walk_polygon(Geometry2D.convex_hull(footprint), 0.041 if float(piece.low) <= 0.014 else 0.031):
				return false
		for window in _windows.size():
			var sheet_rect := _window_rects[window]
			var bounds: Rect2 = piece.bounds
			if not bounds.grow(0.000001).intersects(sheet_rect):
				continue
			var clipped := points
			if not sheet_rect.encloses(bounds):
				clipped = PackedVector3Array()
				var faces: PackedVector3Array = piece.faces
				if faces.is_empty():
					faces = Scenery.conifer_faces(points, int(piece.sides))
				for triangle in faces.size() / 3:
					var polygon: Array[Vector3] = [faces[triangle * 3], faces[triangle * 3 + 1], faces[triangle * 3 + 2]]
					for axis in 2:
						polygon = _clip_face(polygon, axis, sheet_rect.position[axis], false)
						polygon = _clip_face(polygon, axis, sheet_rect.end[axis], true)
					clipped.append_array(PackedVector3Array(polygon))
			if clipped.is_empty():
				continue
			for point in clipped:
				var framed := _frame_pose * (point + Vector3(0, _windows[window].y, 0))
				var ndc := Vector2(framed.x / FRAME_ASPECT, framed.y) / (-framed.z * FRAME_HALF_HEIGHT)
				if framed.z >= 0 or absf(ndc.x) >= 0.985 or absf(ndc.y) >= 0.985:
					return false
			for eye in EYES:
				var origin := Vector2(eye.x, eye.y) - _windows[window]
				var projected := PackedVector2Array()
				for point in clipped:
					var base := Vector2(point.x, point.y)
					projected.append(origin + (base - origin) * eye.z / (eye.z - point.z))
				if not _clear_polygon(Geometry2D.convex_hull(projected), window, sheet_rect):
					return false
	return true


func _clear_walk_polygon(polygon: PackedVector2Array, radius: float) -> bool:
	var bounds := Rect2(polygon[0], Vector2.ZERO)
	for point in polygon:
		bounds = bounds.expand(point)
	bounds = bounds.grow(radius)
	for hit: Vector2i in _bucket_hits(_road_buckets, bounds):
		if not bounds.intersects(_road_bounds[hit.x][hit.y], true):
			continue
		var a := _roads[hit.x][hit.y]
		var b := _roads[hit.x][hit.y + 1]
		if Geometry2D.is_point_in_polygon(a, polygon):
			return false
		for edge in polygon.size() - 1:
			if _segments_distance(a, b, polygon[edge], polygon[edge + 1]) < radius:
				return false
	return true


func _clear_polygon(polygon: PackedVector2Array, window: int, sheet_rect: Rect2) -> bool:
	var sweep := Rect2(polygon[0], Vector2.ZERO)
	for point in polygon:
		sweep = sweep.expand(point)
	var ink_margin := ROAD_INK_RADIUS_PIXELS * maxf(_sheet.x / PAPER_PIXELS.x, _sheet.y / PAPER_PIXELS.y)
	var road_sweep := sweep.grow(ink_margin)
	for pawn: Vector2 in _pawn_windows[window]:
		if sweep.grow(PAWN_MARGIN).has_point(pawn) and _point_polygon_distance(pawn, polygon) < PAWN_MARGIN:
			return false
	for index: int in _bucket_hits(_sign_buckets, sweep):
		var rect := _sign_rects[index]
		if not rect.intersects(sheet_rect) or not rect.intersects(sweep):
			continue
		var visible := rect.intersection(sheet_rect)
		if Geometry2D.is_point_in_polygon(visible.position, polygon):
			return false
		for edge in polygon.size() - 1:
			if _rect_distance(polygon[edge], polygon[edge + 1], visible) < 0.000001:
				return false
	for hit: Vector2i in _bucket_hits(_road_buckets, road_sweep):
		if not road_sweep.intersects(_road_bounds[hit.x][hit.y], true):
			continue
		if not _road_segment_bounds[hit.x][hit.y].intersects(sheet_rect):
			continue
		var line := _clip_line(_roads[hit.x][hit.y], _roads[hit.x][hit.y + 1], sheet_rect.grow(ink_margin))
		if line.is_empty():
			continue
		if Geometry2D.is_point_in_polygon(line[0], polygon):
			return false
		for edge in polygon.size() - 1:
			if _segments_distance(polygon[edge], polygon[edge + 1], line[0], line[1]) < ink_margin:
				return false
	return true


static func _bucket_add(buckets: Dictionary, bounds: Rect2, item: Variant) -> void:
	var low := Vector2i(floori(bounds.position.x / OBSTACLE_STEP), floori(bounds.position.y / OBSTACLE_STEP))
	var high := Vector2i(floori(bounds.end.x / OBSTACLE_STEP), floori(bounds.end.y / OBSTACLE_STEP))
	for row in range(low.y, high.y + 1):
		for column in range(low.x, high.x + 1):
			var key := Vector2i(column, row)
			if not buckets.has(key):
				buckets[key] = []
			buckets[key].append(item)


static func _bucket_hits(buckets: Dictionary, bounds: Rect2) -> Array:
	var unique: Dictionary = {}
	var low := Vector2i(floori(bounds.position.x / OBSTACLE_STEP), floori(bounds.position.y / OBSTACLE_STEP))
	var high := Vector2i(floori(bounds.end.x / OBSTACLE_STEP), floori(bounds.end.y / OBSTACLE_STEP))
	for row in range(low.y, high.y + 1):
		for column in range(low.x, high.x + 1):
			for item: Variant in buckets.get(Vector2i(column, row), []):
				unique[item] = true
	return unique.keys()


func _on_sheet(point: Vector2) -> Vector2:
	return Vector2((point.x / PAPER_PIXELS.x - 0.5) * _sheet.x, (0.5 - point.y / PAPER_PIXELS.y) * _sheet.y)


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
		if first > last:
			var swap := first
			first = last
			last = swap
		lo = maxf(lo, first)
		hi = minf(hi, last)
		if lo > hi:
			return PackedVector2Array()
	return PackedVector2Array([a + direction * lo, a + direction * hi])


static func _point_polygon_distance(point: Vector2, polygon: PackedVector2Array) -> float:
	if Geometry2D.is_point_in_polygon(point, polygon):
		return 0.0
	var distance := INF
	for edge in polygon.size() - 1:
		distance = minf(distance, _segment_distance(point, polygon[edge], polygon[edge + 1]))
	return distance


static func _rect_distance(a: Vector2, b: Vector2, rect: Rect2) -> float:
	if rect.has_point(a) or rect.has_point(b):
		return 0.0
	var top_right := Vector2(rect.end.x, rect.position.y)
	var bottom_left := Vector2(rect.position.x, rect.end.y)
	return minf(minf(_segments_distance(a, b, rect.position, top_right), _segments_distance(a, b, top_right, rect.end)),
		minf(_segments_distance(a, b, rect.end, bottom_left), _segments_distance(a, b, bottom_left, rect.position)))


static func _segments_distance(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> float:
	var u := b - a
	var v := d - c
	var denominator := u.cross(v)
	if absf(denominator) > 0.00000001:
		var t := (c - a).cross(v) / denominator
		var s := (c - a).cross(u) / denominator
		if t >= 0 and t <= 1 and s >= 0 and s <= 1:
			return 0.0
	return minf(minf(_segment_distance(a, c, d), _segment_distance(b, c, d)),
		minf(_segment_distance(c, a, b), _segment_distance(d, a, b)))


static func _segment_distance(point: Vector2, a: Vector2, b: Vector2) -> float:
	var direction := b - a
	var t := 0.0 if direction.length_squared() < 0.00000001 else clampf((point - a).dot(direction) / direction.length_squared(), 0, 1)
	return point.distance_to(a + direction * t)


static func _noise(salt: int) -> float:
	return fposmod(sin(float(salt) * 12.9898 + 4.1414) * 43758.5453, 1.0)
