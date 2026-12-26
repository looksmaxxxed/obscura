extends RefCounted

const SIZE := Vector2(1280, 1440)
const PAPER := Color("#d9c299")
static var _paper_texture: ImageTexture
static var _stamp_seed := 0
static var _landscape_layout: Array = []
static var _landscape_lines: Array[PackedVector2Array] = []
static var _landscape_colors: Array[PackedColorArray] = []
static var _ink_obstacles: Dictionary = {}
static var landscape_stats: Dictionary = {}
const LANDSCAPE_WIDTHS := [2.4, 1.8, 1.25]


static func composition(_chapter: int) -> Dictionary:
	return {"pawn": Vector2(640, 1360)}


static func paper(canvas: CanvasItem, chapter: int) -> void:
	if _paper_texture == null:
		var image := Image.create_empty(320, 360, false, Image.FORMAT_RGBA8)
		for y in 360:
			for x in 320:
				var uv := Vector2(float(x) / 319.0, float(y) / 359.0)
				var rim := minf(minf(uv.x, 1.0 - uv.x), minf(uv.y, 1.0 - uv.y))
				var grain := _hash(x, y)
				var cloud := _paper_noise(uv * Vector2(8.7, 11.3))
				var pulp := _paper_noise(uv * Vector2(43.1, 29.7) + Vector2(19, 7))
				var shade := pow(1.0 - clampf(rim * 7.0, 0.0, 1.0), 2.0)
				shade *= 0.12 + cloud * 0.10
				var color := PAPER * (0.955 + grain * 0.035 + cloud * 0.045 + pulp * 0.022 - shade)
				color = color.lerp(Color("#725c45"), shade * 0.24)
				color.a = 1.0
				image.set_pixel(x, y, color)
		_paper_texture = ImageTexture.create_from_image(image)
	canvas.draw_texture_rect(_paper_texture, Rect2(Vector2.ZERO, SIZE), false)
	for index in 420:
		var x := _hash(index, 17) * SIZE.x
		var y := _hash(index, 31) * SIZE.y
		var point := Vector2(x, y)
		var length := 5.0 + _hash(index, 53) * 19.0
		var rise := (_hash(index, 61) - 0.5) * 5.0
		var fiber := PackedVector2Array([point, point + Vector2(length * 0.48, rise * 0.65 + 0.4),
				point + Vector2(length, rise)])
		var color := Color("#80633b") if index % 3 else Color("#fff1cc")
		color.a = 0.12 + _hash(index, 73) * 0.10
		canvas.draw_polyline(fiber, color, 0.75, true)
	# A broad, uneven fold and two old creases, never a printed grid or border.
	for fold in 3:
		var x: float = [265.0, 701.0, 1110.0][fold] + chapter * 8.0
		var crease := PackedVector2Array()
		for step in 25:
			var y := step * 60.0
			var drift := (_paper_noise(Vector2(fold * 7.3, step * 0.31)) - 0.5) * 20.0
			crease.append(Vector2(x + drift, y))
		canvas.draw_polyline(crease, Color("#6f482a0b"), 8.0, true)
		canvas.draw_polyline(crease, Color("#7652351a"), 2.0, true)
		for slot in crease.size():
			crease[slot].x += 4.0
		canvas.draw_polyline(crease, Color("#fff1c824"), 1.4, true)


static func landscape(canvas: CanvasItem, chapter: int, offset: Vector2,
		marks: Array[Vector3], roads: Array[PackedVector2Array]) -> void:
	var layout: Array = [chapter, offset, marks, roads]
	if layout != _landscape_layout:
		_landscape_layout = layout.duplicate(true)
		_landscape_lines = [PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
		_landscape_colors = [PackedColorArray(), PackedColorArray(), PackedColorArray()]
		_ink_obstacles.clear()
		for mark in marks:
			var extent := Vector2(1.0, 1.12) * (mark.z + 22)
			_ink_bucket(Rect2(Vector2(mark.x, mark.y) - extent, extent * 2.0), {"mark": mark})
		for road in roads:
			for index in road.size() - 1:
				_ink_bucket(Rect2(road[index], Vector2.ZERO).expand(road[index + 1]).grow(40),
					{"a": road[index], "b": road[index + 1]})
		if chapter != 1:
			_landscape_field(chapter, offset)
		landscape_stats = {"segments": _landscape_lines[0].size() / 2
			+ _landscape_lines[1].size() / 2 + _landscape_lines[2].size() / 2,
			"chapter": chapter, "offset": offset}
	for batch in LANDSCAPE_WIDTHS.size():
		if not _landscape_lines[batch].is_empty():
			canvas.draw_multiline_colors(_landscape_lines[batch], _landscape_colors[batch],
				LANDSCAPE_WIDTHS[batch], true)


static func _ink_bucket(bounds: Rect2, item: Dictionary) -> void:
	var low := (bounds.position / 160.0).floor()
	var high := (bounds.end / 160.0).floor()
	for row in range(int(low.y), int(high.y) + 1):
		for column in range(int(low.x), int(high.x) + 1):
			var key := Vector2i(column, row)
			if not _ink_obstacles.has(key):
				_ink_obstacles[key] = []
			_ink_obstacles[key].append(item)


static func _ink_fade(point: Vector2) -> float:
	var fade := 1.0
	var key := Vector2i(floori(point.x / 160.0), floori(point.y / 160.0))
	for item: Dictionary in _ink_obstacles.get(key, []):
		if item.has("mark"):
			var mark: Vector3 = item.mark
			var local := (point - Vector2(mark.x, mark.y)) / Vector2(1.0, 1.12)
			fade = minf(fade, smoothstep(mark.z * 0.80, mark.z + 22, local.length()))
		else:
			var a: Vector2 = item.a
			var b: Vector2 = item.b
			var nearest := Geometry2D.get_closest_point_to_segment(point, a, b)
			var fringe := 8.0 * sin(point.x * 0.031 + point.y * 0.019)
			fade = minf(fade, lerpf(0.06, 1.0, smoothstep(11, 32 + fringe, point.distance_to(nearest))))
	var rim := minf(minf(point.x, SIZE.x - point.x), minf(point.y, SIZE.y - point.y))
	return fade * smoothstep(3, 25, rim)


static func _ink_path(points: PackedVector2Array, alpha: float, batch: int = 1) -> void:
	for index in points.size() - 1:
		var first := points[index]
		var last := points[index + 1]
		var steps := maxi(1, ceili(first.distance_to(last) / 8.0))
		for step in steps:
			var a := first.lerp(last, step / float(steps))
			var b := first.lerp(last, (step + 1) / float(steps))
			if not Rect2(Vector2(2, 2), SIZE - Vector2(4, 4)).has_point(a) \
					or not Rect2(Vector2(2, 2), SIZE - Vector2(4, 4)).has_point(b):
				continue
			var opacity := alpha * _ink_fade((a + b) * 0.5)
			if opacity < 0.004:
				continue
			_landscape_lines[batch].append_array(PackedVector2Array([a, b]))
			_landscape_colors[batch].append(Color(Color("#443b29"), opacity))


static func _landscape_field(chapter: int, offset: Vector2) -> void:
	# Sparse floor incisions belong to the same world as the architecture.
	# The actual saved paths fade them out, including inactive future choices.
	var first := floori((-offset.y - 140) / 140.0)
	var last := ceili((SIZE.y - offset.y + 140) / 140.0)
	for row in range(first, last):
		for column in 9:
			var salt := row * 193 + column * 71 + chapter * 307
			var world := Vector2(column * 154.0 + (_hash(salt, 7) - 0.5) * 35,
				row * 140.0 + (_hash(salt, 13) - 0.5) * 35)
			var at := world + offset
			if chapter == 2:
				var arch := PackedVector2Array()
				for step in 13:
					var angle := PI + step * PI / 12.0
					arch.append(at + Vector2(cos(angle) * 43, sin(angle) * 30))
				_ink_path(arch, 0.13, 2)
				_ink_path(PackedVector2Array([at + Vector2(-43, 0), at + Vector2(-43, 22),
					at + Vector2(43, 22), at + Vector2(43, 0)]), 0.10, 2)
			else:
				var shift := 31.0 if posmod(row, 2) else -13.0
				_ink_path(PackedVector2Array([at + Vector2(-49, -30), at + Vector2(38, -30),
					at + Vector2(46, -22), at + Vector2(46, 28)]), 0.12, 2)
				_ink_path(PackedVector2Array([at + Vector2(34, 30), at + Vector2(-45, 30),
					at + Vector2(-49, 18), at + Vector2(-49, -22)]), 0.10, 2)
				if posmod(salt, 4) == 0:
					_ink_path(PackedVector2Array([at + Vector2(shift, -30), at + Vector2(shift - 8, -3),
						at + Vector2(shift + 11, 12), at + Vector2(shift + 6, 30)]), 0.19, 2)


static func contacts(canvas: CanvasItem, marks: Array[Dictionary]) -> void:
	for index in marks.size():
		var mark: Dictionary = marks[index]
		var at: Vector2 = mark.at
		var radius: Vector2 = mark.radius
		for layer in 3:
			var ring := PackedVector2Array()
			for side in 13:
				var angle := side * TAU / 13.0
				var ripple := 0.82 + _hash(int(mark.salt) + side, 79) * 0.18
				ring.append(at + Vector2(cos(angle), sin(angle)) * radius * ripple * (1.0 - layer * 0.22))
			canvas.draw_colored_polygon(ring, Color(Color("#302619"), 0.018 + layer * 0.016))


static func _hash(x: int, y: int) -> float:
	var value := (x * 374761393 + y * 668265263) & 0x7fffffff
	value = ((value ^ (value >> 13)) * 1274126177) & 0x7fffffff
	return float(value ^ (value >> 16)) / 2147483647.0


static func _paper_noise(point: Vector2) -> float:
	var x := floori(point.x)
	var y := floori(point.y)
	var u := point.x - x
	var v := point.y - y
	u = u * u * (3.0 - 2.0 * u)
	v = v * v * (3.0 - 2.0 * v)
	return lerpf(lerpf(_hash(x, y), _hash(x + 1, y), u),
			lerpf(_hash(x, y + 1), _hash(x + 1, y + 1), u), v)


static func _grain(x: int, y: int) -> float:
	return float((x * 1973 + y * 9277 + x * y * 31) % 1021) / 1020.0


static func trail(canvas: CanvasItem, line: PackedVector2Array, color: Color,
		width: float, seed: int, start_radius: float, end_radius: float) -> void:
	var lengths: Array[float] = [0.0]
	for slot in range(1, line.size()):
		lengths.append(lengths.back() + line[slot].distance_to(line[slot - 1]))
	var limit: float = lengths.back() - end_radius
	var cursor := start_radius
	var dash := 0
	while cursor < limit:
		var span := 24.0 + _grain(seed + dash, 17) * 17.0
		var stop := minf(cursor + span, limit)
		if stop - cursor > 5.0:
			var left := PackedVector2Array()
			var right := PackedVector2Array()
			var centerline := PackedVector2Array()
			for section in 7:
				var distance := lerpf(cursor, stop, float(section) / 6.0)
				var point := _along(line, lengths, distance)
				var forward := _along(line, lengths, minf(distance + 2.0, limit))
				var backward := _along(line, lengths, maxf(0.0, distance - 2.0))
				var normal := (forward - backward).normalized().orthogonal()
				var tooth := 0.65 + _grain(seed + dash * 13 + section, 31) * 0.55
				left.append(point + normal * width * tooth * 0.5)
				right.append(point - normal * width * (1.3 - tooth * 0.5) * 0.5)
				centerline.append(point)
			var polygon := left
			for slot in range(right.size() - 1, -1, -1):
				polygon.append(right[slot])
			canvas.draw_polyline(centerline, Color(color, 0.14), width + 7, true)
			canvas.draw_colored_polygon(polygon, color)
		cursor = stop + 14.0 + _grain(dash, seed) * 12.0
		dash += 1


static func _along(line: PackedVector2Array, lengths: Array[float], distance: float) -> Vector2:
	for slot in range(1, line.size()):
		if distance <= lengths[slot]:
			var span := lengths[slot] - lengths[slot - 1]
			return line[slot - 1].lerp(line[slot], (distance - lengths[slot - 1]) / span)
	return line[line.size() - 1]


static func stamp(canvas: CanvasItem, at: Vector2, foe: String, boss: bool,
		size: float, color: Color, seed: int, chapter: int = 1) -> void:
	var scale := size * (1.15 if boss else 1.0)
	var rotation := sin(seed * 0.73) * 0.035
	_stamp_seed = seed
	canvas.draw_set_transform(at, rotation, Vector2.ONE * scale)
	if boss:
		_reliquary(canvas, color)
	if chapter == 1:
		match foe:
			"cantor":
				_cantor(canvas, color)
			"sexton":
				_spore_mother(canvas, color)
			"warden":
				_bear(canvas, color)
	elif chapter == 2:
		match foe:
			"cantor":
				_sexton(canvas, color)
			"sexton":
				_bone_collector(canvas, color)
			"warden":
				_warden(canvas, color)
	else:
		match foe:
			"cantor":
				_empty_cantor(canvas, color)
			"sexton":
				_rack_judge(canvas, color)
			"warden":
				_seraph(canvas, color)
	canvas.draw_set_transform(Vector2.ZERO)


static func elite_ring(canvas: CanvasItem, at: Vector2, color: Color, size: float = 1.0) -> void:
	canvas.draw_arc(at, 82 * size, 0, TAU, 49, color, 3.2 * size, true)
	for side in [-1.0, 1.0]:
		canvas.draw_line(at + Vector2(-72, side * 72) * size,
				at + Vector2(72, -side * 72) * size, color, 4.0 * size, true)


static func event_stamp(canvas: CanvasItem, at: Vector2, kind: String,
		size: float, color: Color) -> void:
	canvas.draw_set_transform(at, 0, Vector2.ONE * size)
	match kind:
		"altar":
			canvas.draw_polyline(PackedVector2Array([Vector2(-74, 62), Vector2(-60, -14),
					Vector2(60, -14), Vector2(74, 62), Vector2(-74, 62)]), color, 6, true)
			canvas.draw_line(Vector2(-85, -22), Vector2(85, -22), color, 10, true)
			for side in [-1.0, 1.0]:
				canvas.draw_line(Vector2(side * 28, -35), Vector2(side * 28, -72), color, 5, true)
			canvas.draw_circle(Vector2(0, -57), 14, color, false, 4, true)
		"sacrifice":
			canvas.draw_arc(Vector2(0, -17), 61, 0, PI, 33, color, 8, true)
			canvas.draw_line(Vector2(-64, -17), Vector2(64, -17), color, 5, true)
			canvas.draw_line(Vector2(0, 44), Vector2(0, 76), color, 8, true)
			canvas.draw_line(Vector2(-40, 76), Vector2(40, 76), color, 6, true)
			canvas.draw_polyline(PackedVector2Array([Vector2(0, -92), Vector2(-16, -58),
					Vector2(0, -36), Vector2(16, -58), Vector2(0, -92)]), color, 5, true)
		"ritual":
			for side in [-1.0, 1.0]:
				canvas.draw_rect(Rect2(side * 47 - 29, -70, 58, 114), color, false, 6)
			canvas.draw_line(Vector2(-18, 68), Vector2(41, 68), color, 6, true)
			canvas.draw_polyline(PackedVector2Array([Vector2(21, 51), Vector2(43, 68),
					Vector2(21, 85)]), color, 5, true)
		"confession":
			canvas.draw_polyline(PackedVector2Array([Vector2(0, -62), Vector2(-71, -82),
					Vector2(-71, 65), Vector2(0, 82), Vector2(71, 65),
					Vector2(71, -82), Vector2(0, -62), Vector2(0, 82)]), color, 6, true)
			for row in 4:
				for side in [-1.0, 1.0]:
					canvas.draw_line(Vector2(side * 19, -35 + row * 22),
							Vector2(side * 54, -44 + row * 22), color, 3, true)
		"treasury":
			canvas.draw_rect(Rect2(-73, -13, 146, 88), color, false, 7)
			canvas.draw_arc(Vector2(0, -13), 73, PI, TAU, 33, color, 7, true)
			canvas.draw_rect(Rect2(-14, -30, 28, 57), color, false, 5)
			canvas.draw_circle(Vector2(0, -6), 5, color, true, -1, true)
	canvas.draw_set_transform(Vector2.ZERO)


static func _spore_mother(canvas: CanvasItem, color: Color) -> void:
	_fill(canvas, [Vector2(-94, -15), Vector2(-72, -65), Vector2(-25, -94),
		Vector2(26, -88), Vector2(70, -59), Vector2(91, -8), Vector2(46, 8),
		Vector2(19, 3), Vector2(30, 66), Vector2(48, 91), Vector2(-47, 91),
		Vector2(-27, 62), Vector2(-20, 6), Vector2(-63, 9)], color)
	for x in [-53.0, -27.0, 0.0, 27.0, 53.0]:
		_stroke(canvas, [Vector2(x, -8), Vector2(x * 0.45, -35), Vector2(x * 0.3, -64)], PAPER, 3.5)
	for side in [-1, 1]:
		_stroke(canvas, [Vector2(side * 13, 61), Vector2(side * 53, 78),
			Vector2(side * 78, 64)], color, 6)


static func _bear(canvas: CanvasItem, color: Color) -> void:
	_fill(canvas, [Vector2(-62, -49), Vector2(-74, -71), Vector2(-59, -89),
		Vector2(-37, -78), Vector2(36, -79), Vector2(58, -93), Vector2(77, -74),
		Vector2(63, -49), Vector2(78, -8), Vector2(64, 40), Vector2(28, 79),
		Vector2(-30, 80), Vector2(-70, 38), Vector2(-81, -6)], color)
	_fill(canvas, [Vector2(-41, -21), Vector2(-14, -12), Vector2(-25, 4), Vector2(-47, -1)], PAPER)
	_fill(canvas, [Vector2(42, -24), Vector2(14, -11), Vector2(26, 5), Vector2(48, -1)], PAPER)
	canvas.draw_arc(Vector2(0, 35), 25, 0, TAU, 27, PAPER, 7, true)
	_fill(canvas, [Vector2(-12, 16), Vector2(13, 16), Vector2(0, 29)], PAPER)
	for x in [-17.0, 0.0, 17.0]:
		canvas.draw_line(Vector2(x, 58), Vector2(x, 71), PAPER, 3.5, true)


static func _bone_collector(canvas: CanvasItem, color: Color) -> void:
	for side in [-1, 1]:
		_stroke(canvas, [Vector2(side * 65, -79), Vector2(-side * 58, 76)], color, 13)
		for end in [-1, 1]:
			var at := Vector2(side * end * 63, -end * 78)
			canvas.draw_circle(at + Vector2(6, 0), 9, color, true, -1, true)
			canvas.draw_circle(at - Vector2(6, 0), 9, color, true, -1, true)
	_fill(canvas, [Vector2(-39, -39), Vector2(-20, -58), Vector2(23, -57),
		Vector2(44, -33), Vector2(32, 4), Vector2(17, 15), Vector2(16, 43),
		Vector2(-18, 43), Vector2(-21, 14), Vector2(-34, 3)], color)
	for side in [-1, 1]:
		canvas.draw_circle(Vector2(side * 18, -17), 10, PAPER, true, -1, true)
	for x in [-9.0, 0.0, 9.0]:
		canvas.draw_line(Vector2(x, 23), Vector2(x, 41), PAPER, 3, true)


static func _empty_cantor(canvas: CanvasItem, color: Color) -> void:
	_fill(canvas, [Vector2(0, -103), Vector2(-51, -65), Vector2(-48, -18),
		Vector2(-65, 16), Vector2(-83, 80), Vector2(79, 81),
		Vector2(62, 16), Vector2(45, -18), Vector2(49, -65)], color)
	_fill(canvas, [Vector2(0, -68), Vector2(-25, -43), Vector2(-23, -4),
		Vector2(0, 22), Vector2(25, -4), Vector2(26, -45)], PAPER)
	canvas.draw_circle(Vector2(0, -17), 13, color, true, -1, true)
	for side in [-1, 1]:
		_stroke(canvas, [Vector2(side * 26, 49), Vector2(side * 53, 39),
			Vector2(side * 65, 62)], PAPER, 4)
		_stroke(canvas, [Vector2(side * 74, -47), Vector2(side * 98, -56)], color, 6)
		canvas.draw_circle(Vector2(side * 87, -70), 8, color, true, -1, true)


static func _rack_judge(canvas: CanvasItem, color: Color) -> void:
	for x in [-68.0, 68.0]:
		_stroke(canvas, [Vector2(x, 89), Vector2(x, -85)], color, 12)
	_stroke(canvas, [Vector2(-81, -70), Vector2(81, -70)], color, 13)
	canvas.draw_arc(Vector2(0, 10), 49, 0, TAU, 40, color, 10, true)
	for spoke in 6:
		var a := spoke * TAU / 6.0
		canvas.draw_line(Vector2.ZERO + Vector2(0, 10),
			Vector2(cos(a), sin(a)) * 49 + Vector2(0, 10), color, 6, true)
	_stroke(canvas, [Vector2(-23, -78), Vector2(24, 87)], color, 10)
	_fill(canvas, [Vector2(-8, -58), Vector2(29, -70), Vector2(57, -43),
		Vector2(43, -11), Vector2(7, -21)], color)


static func _seraph(canvas: CanvasItem, color: Color) -> void:
	for side in [-1, 1]:
		_fill(canvas, [Vector2(side * 12, 27), Vector2(side * 41, -46),
			Vector2(side * 102, -75), Vector2(side * 87, -24),
			Vector2(side * 99, -13), Vector2(side * 63, 23),
			Vector2(side * 77, 42), Vector2(side * 27, 65)], color)
		_stroke(canvas, [Vector2(side * 30, 22), Vector2(side * 57, -14),
			Vector2(side * 83, -44)], PAPER, 4)
	canvas.draw_arc(Vector2(0, -58), 29, 0, TAU, 32, color, 7, true)
	_fill(canvas, [Vector2(0, -23), Vector2(-18, 16), Vector2(-12, 78),
		Vector2(0, 101), Vector2(12, 78), Vector2(19, 16)], color)
	canvas.draw_line(Vector2(0, 1), Vector2(0, 69), PAPER, 4, true)


static func _cantor(canvas: CanvasItem, color: Color) -> void:
	# The internal tactic key stays cantor; its seal is a long deer skull.
	_fill(canvas, [Vector2(-32, -31), Vector2(-43, -9), Vector2(-33, 22),
			Vector2(-20, 33), Vector2(-12, 72), Vector2(0, 83), Vector2(13, 69),
			Vector2(20, 32), Vector2(36, 18), Vector2(42, -11), Vector2(29, -34)], color)
	_fill(canvas, [Vector2(-31, -5), Vector2(-13, 3), Vector2(-20, 22), Vector2(-33, 12)], PAPER)
	_fill(canvas, [Vector2(29, -7), Vector2(13, 4), Vector2(20, 21), Vector2(33, 10)], PAPER)
	_stroke(canvas, [Vector2(0, -22), Vector2(-3, 10), Vector2(1, 44)], PAPER, 4.0)
	_fill(canvas, [Vector2(-6, 53), Vector2(0, 44), Vector2(7, 54), Vector2(1, 68)], PAPER)
	for side: int in [-1, 1]:
		var high := -105.0 if side > 0 else -89.0
		_stroke(canvas, [Vector2(side * 24, -26), Vector2(side * 48, -45),
				Vector2(side * 67, -67), Vector2(side * 77, high)], color, 10.0)
		_stroke(canvas, [Vector2(side * 47, -45), Vector2(side * 40, -66),
				Vector2(side * 44, -88)], color, 6.0)
		_stroke(canvas, [Vector2(side * 66, -65), Vector2(side * 87, -72),
				Vector2(side * 95, -91)], color, 6.0)
		if side > 0:
			_stroke(canvas, [Vector2(72, -85), Vector2(58, -98), Vector2(57, -111)], color, 5.0)


static func _sexton(canvas: CanvasItem, color: Color) -> void:
	_fill(canvas, [Vector2(-65, 29), Vector2(-45, 7), Vector2(-35, -44),
			Vector2(-20, -66), Vector2(14, -72), Vector2(35, -48),
			Vector2(43, -1), Vector2(68, 23), Vector2(61, 38),
			Vector2(8, 45), Vector2(-51, 42)], color)
	_stroke(canvas, [Vector2(-23, -44), Vector2(-30, 3), Vector2(-39, 21),
			Vector2(20, 20), Vector2(39, 27)], PAPER, 6.0)
	_stroke(canvas, [Vector2(-39, 32), Vector2(-3, 35), Vector2(37, 31)], PAPER, 3.0)
	canvas.draw_circle(Vector2(0, 48), 9, color, true, -1, true)
	_stroke(canvas, [Vector2(-10, -70), Vector2(-14, -95),
			Vector2(5, -103), Vector2(18, -87), Vector2(10, -74)], color, 8.0)
	# The sexton's off-axis iron key makes his silhouette unlike the two faces.
	_stroke(canvas, [Vector2(-75, 58), Vector2(43, -19)], color, 10.0)
	canvas.draw_arc(Vector2(-77, 60), 14, 0, TAU, 24, color, 7.0, true)
	_stroke(canvas, [Vector2(30, -10), Vector2(42, 7), Vector2(54, 0)], color, 7.0)
	_stroke(canvas, [Vector2(39, -17), Vector2(53, -1), Vector2(65, -8)], color, 7.0)


static func _warden(canvas: CanvasItem, color: Color) -> void:
	# A barred watch-shield identifies the defensive plan in every chapter.
	_fill(canvas, [Vector2(-73, -58), Vector2(-22, -92), Vector2(25, -87),
			Vector2(76, -48), Vector2(65, 34), Vector2(5, 100),
			Vector2(-59, 43)], color)
	_stroke(canvas, [Vector2(-59, -49), Vector2(-18, -76), Vector2(21, -71),
			Vector2(60, -41), Vector2(51, 30), Vector2(4, 79),
			Vector2(-46, 36), Vector2(-59, -49)], PAPER, 4.0)
	_fill(canvas, [Vector2(-44, -15), Vector2(-11, -34), Vector2(15, -33),
			Vector2(46, -13), Vector2(12, 4), Vector2(-12, 5)], PAPER)
	canvas.draw_circle(Vector2(1, -14), 9, color, true, -1, true)
	for side: int in [-1, 1]:
		canvas.draw_line(Vector2(side * 28, 21), Vector2(side * 28, 44), PAPER, 4.0, true)
	canvas.draw_line(Vector2(-39, 32), Vector2(40, 32), PAPER, 6.0, true)


static func _reliquary(canvas: CanvasItem, color: Color) -> void:
	# A broken, ribbed burial arch, not a crown or a shared circular enclosure.
	for side: int in [-1, 1]:
		_stroke(canvas, [Vector2(side * 104, 57), Vector2(side * 105, -43),
				Vector2(side * 86, -90), Vector2(side * 36, -125)], color, 7.0)
		_stroke(canvas, [Vector2(side * 115, 62), Vector2(side * 116, -41),
				Vector2(side * 99, -86)], color, 3.0)
		for cut in 4:
			var y := -31.0 + cut * 23.0
			canvas.draw_line(Vector2(side * 103, y), Vector2(side * 116, y + 6), color, 3.0, true)
		_stroke(canvas, [Vector2(side * 94, 77), Vector2(side * 82, 99),
				Vector2(side * 112, 99), Vector2(side * 104, 78)], color, 5.0)
		canvas.draw_line(Vector2(side * 97, 77), Vector2(side * 97, 52), color, 5.0, true)
		_fill(canvas, [Vector2(side * 97, 48), Vector2(side * 92, 60),
				Vector2(side * 99, 65), Vector2(side * 102, 59)], color)
	_stroke(canvas, [Vector2(-23, -131), Vector2(-9, -145),
			Vector2(6, -139), Vector2(18, -145)], color, 5.0)


static func _fill(canvas: CanvasItem, points: Array[Vector2], color: Color) -> void:
	var polygon := PackedVector2Array(points)
	canvas.draw_colored_polygon(polygon, color)
	var outline := polygon.duplicate()
	outline.append(polygon[0])
	canvas.draw_polyline(outline, Color(color, 0.48), 1.3, true)
	if color != PAPER:
		_engrave_fill(canvas, polygon)


static func _engrave_fill(canvas: CanvasItem, polygon: PackedVector2Array) -> void:
	var slope := -0.46
	var low := INF
	var high := -INF
	var area := 0.0
	for edge in polygon.size():
		var a := polygon[edge]
		var b := polygon[(edge + 1) % polygon.size()]
		low = minf(low, a.y - slope * a.x)
		high = maxf(high, a.y - slope * a.x)
		area += a.x * b.y - b.x * a.y
	var scan := low + 5.0
	var row := 0
	while scan < high - 4.0:
		var cuts: Array[float] = []
		for edge in polygon.size():
			var a := polygon[edge]
			var b := polygon[(edge + 1) % polygon.size()]
			var ka := a.y - slope * a.x
			var kb := b.y - slope * b.x
			if (ka <= scan) != (kb <= scan):
				cuts.append(lerpf(a.x, b.x, (scan - ka) / (kb - ka)))
		cuts.sort()
		for slot in range(0, cuts.size() - 1, 2):
			var start := cuts[slot] + 4.0
			var end := cuts[slot + 1] - 4.0
			if end - start > 10:
				var inset := _hash(row + slot, _stamp_seed) * minf(11.0, (end - start) * 0.15)
				var a := Vector2(start + inset, scan + slope * (start + inset))
				var b := Vector2(end - inset, scan + slope * (end - inset))
				canvas.draw_line(a, b, Color(PAPER, 0.54), 1.8, true)
				if row % 4 == 1 and end - start > 35:
					var at := a.lerp(b, 0.3 + _hash(row, 47) * 0.4)
					var first := at + Vector2(-4, 6)
					var last := at + Vector2(6, -7)
					if Geometry2D.is_point_in_polygon(first, polygon) \
							and Geometry2D.is_point_in_polygon(last, polygon):
						canvas.draw_line(first, last, Color(PAPER, 0.42), 1.1, true)
		scan += 6.0 + _hash(row, _stamp_seed + 11) * 4.5
		row += 1
	# Shallow chips leave the large contour intact, but break its digital perfection.
	for edge in polygon.size():
		var a := polygon[edge]
		var b := polygon[(edge + 1) % polygon.size()]
		var direction := b - a
		if direction.length() < 18.0:
			continue
		var tangent := direction.normalized()
		var inward := Vector2(-tangent.y, tangent.x) * (1.0 if area > 0 else -1.0)
		for cut in 2:
			if _hash(edge * 5 + cut, _stamp_seed) < 0.40:
				continue
			var at := a.lerp(b, 0.18 + _hash(edge, cut + _stamp_seed) * 0.64)
			var span := 1.4 + _hash(edge + cut, 83) * 1.6
			var depth := 0.8 + _hash(edge, 97 + cut) * 1.5
			canvas.draw_colored_polygon(PackedVector2Array([at - tangent * span,
					at + inward * depth, at + tangent * span]), Color(PAPER, 0.85))


static func _stroke(canvas: CanvasItem, points: Array[Vector2], color: Color,
		width: float) -> void:
	canvas.draw_polyline(PackedVector2Array(points), color, width, true)
	if color != PAPER and width >= 5.0:
		for slot in range(1, points.size()):
			var a := points[slot - 1]
			var b := points[slot]
			if a.distance_to(b) < 13:
				continue
			var at := a.lerp(b, 0.25 + _hash(slot, _stamp_seed) * 0.5)
			var direction := (b - a).normalized()
			canvas.draw_line(at - direction * 2.5, at + direction * 3.5,
					Color(PAPER, 0.48), 0.9, true)
