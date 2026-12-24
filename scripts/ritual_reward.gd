extends RefCounted

const ChapterStyle := preload("res://scripts/chapter_style.gd")
const SIZE := Vector2i(1600, 1280)
const CARD_SIZE := Vector2(400, 580)
const REFUSAL := Rect2(430, 1092, 740, 88)
const GROUNDS: Array[Color] = [Color("#17211d"), Color("#1b2027"), Color("#28171e")]
const GOLDS: Array[Color] = [Color("#ba9b62"), Color("#b7ad88"), Color("#c59f5e")]
const PALE := Color("#bfa983")
const BRIGHT := Color("#f0dbad")


static func card_rect(index: int, count: int = 3) -> Rect2:
	if count <= 3:
		var x := 800.0 + (index - (count - 1) * 0.5) * 465.0 - CARD_SIZE.x * 0.5
		return Rect2(Vector2(x, 244.0 if index == 1 else 260.0), CARD_SIZE)
	var columns := ceili(sqrt(float(count) * 1.5))
	var rows := ceili(float(count) / columns)
	var height := minf(580.0, (680.0 - (rows - 1) * 30.0) / rows)
	height = minf(height, (1330.0 - (columns - 1) * 34.0) / columns * 1.45)
	var size := Vector2(height / 1.45, height)
	var row := index / columns
	var in_row := mini(columns, count - row * columns)
	var x := 800.0 + (index % columns - (in_row - 1) * 0.5) * (size.x + 34.0) - size.x * 0.5
	return Rect2(Vector2(x, 238.0 + row * (height + 30.0)), size)


static func draw(canvas: Node2D, chapter: int, offers: Array[String],
		refusal_weight: float, lifts: Array[float],
		body: Font, heading: Font, inheritance: bool = false) -> void:
	var theme := clampi(chapter, 1, 3) - 1
	var gold := GOLDS[theme]
	_ground(canvas, GROUNDS[theme], chapter)
	_borders(canvas, gold, chapter)
	_text(canvas, "Взять в следующую главу" if inheritance else "Плата за победу",
			Rect2(150, 88, 1300, 112), 74 if inheritance else 82, heading, gold)
	for index in offers.size():
		var rect := card_rect(index, offers.size())
		var lift := smoothstep(0, 1, lifts[index])
		var offset := Vector2(5.0 + lift * 9.0, 8.0 + lift * 13.0)
		for halo in range(8, 0, -1):
			var shadow: Rect2 = rect.grow(halo * (1.4 + lift * 1.1))
			shadow.position += offset
			canvas.draw_rect(shadow, Color(0, 0, 0, 0.038 - lift * 0.010))
		_sunk_frame(canvas, rect.grow(12), gold)
	_crest(canvas, Vector2(800, 982), chapter, Color(gold, 0.72))
	var focus := smoothstep(0, 1, refusal_weight)
	_text(canvas, "Уйти без награды", REFUSAL, 46, body, PALE.lerp(BRIGHT, focus))
	if focus > 0.001:
		var ink := Color(gold, focus * 0.75)
		var half_width := lerpf(250, 338, focus)
		canvas.draw_line(Vector2(800 - half_width, 1166), Vector2(800 + half_width, 1166),
				ink, 1.8, true)
		for x in [430.0, 1170.0]:
			_diamond(canvas, Vector2(x, 1136), 8, ink, 1.8)
			var sign_x := -1.0 if x < 800 else 1.0
			canvas.draw_line(Vector2(x + sign_x * 18, 1136), Vector2(x + sign_x * 33, 1136),
					Color(gold, focus * 0.45), 1.5, true)


static func _ground(canvas: Node2D, ground: Color, chapter: int) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE)), ground)
	for band in 48:
		var inset := float(band) * 4.0
		canvas.draw_rect(Rect2(inset, inset, SIZE.x - inset * 2, SIZE.y - inset * 2),
				Color(Color("#07090b"), 0.012), false, 4)
	for grain in 1900:
		var at := Vector2(fposmod(grain * 233.713, 1594) + 3, fposmod(grain * 119.371, 1274) + 3)
		var length := 1.3 + float(grain % 8) * 0.7
		var angle := sin(grain * 2.71) * 0.4
		var tint := Color(Color("#a5a18e"), 0.025 + float(grain % 5) * 0.007)
		if chapter == 2:
			length *= 1.9
			angle += PI * 0.5
		canvas.draw_line(at, at + Vector2(cos(angle), sin(angle)) * length, tint, 1.1, true)
	for fold in 11:
		var line := PackedVector2Array()
		var x := 71.0 + fold * 145.0
		for step in 33:
			var y := 38.0 + step * 37.5
			line.append(Vector2(x + sin(y * 0.008 + fold) * 13.0, y))
		canvas.draw_polyline(line, Color(Color("#000000"), 0.10), 4.0, true)
		canvas.draw_polyline(line, Color(Color("#b7a587"), 0.025), 1.0, true)


static func _borders(canvas: Node2D, gold: Color, chapter: int) -> void:
	for inset in [27.0, 36.0, 66.0]:
		canvas.draw_rect(Rect2(inset, inset, SIZE.x - inset * 2, SIZE.y - inset * 2),
				Color(gold, 0.65 if inset != 36 else 0.24), false, 2.0)
	for side in 2:
		var x := 48.0 if side == 0 else SIZE.x - 48.0
		for stitch in 83:
			var y := 43.0 + stitch * 14.5
			canvas.draw_line(Vector2(x - 2, y), Vector2(x + 2, y + 5), Color(gold, 0.42), 1.4, true)
	for side in 2:
		var y := 48.0 if side == 0 else SIZE.y - 48.0
		for stitch in 103:
			var x := 48.0 + stitch * 14.5
			canvas.draw_line(Vector2(x, y - 2), Vector2(x + 5, y + 2), Color(gold, 0.42), 1.4, true)
	for sx: float in [-1, 1]:
		for sy: float in [-1, 1]:
			var at := Vector2(800 + sx * 715, 640 + sy * 555)
			for rib in 3:
				var reach := 94.0 - rib * 18.0
				var line := PackedVector2Array([
					at - Vector2(sx * reach, 0), at, at - Vector2(0, sy * reach)])
				canvas.draw_polyline(line, Color(gold, 0.75 - rib * 0.17), 2.2, true)
			_rosette(canvas, at - Vector2(sx * 19, sy * 19), 12, gold)
	for side in [-1.0, 1.0]:
		var origin := Vector2(800 + side * 605, 158)
		_scroll(canvas, origin, side, Color(gold, 0.68))
		_motif(canvas, Vector2(800 + side * 622, 983), chapter, Color(gold, 0.55), 0.66)
	# The route's chapter vocabulary is retained, but printed in worn gilt.
	var accent: Color = ChapterStyle.palette(chapter).accent
	for y in [219.0, 1112.0]:
		for x in [125.0, 1475.0]:
			_diamond(canvas, Vector2(x, y), 5, accent.lerp(gold, 0.65), 1.5)


static func _sunk_frame(canvas: Node2D, rect: Rect2, gold: Color) -> void:
	canvas.draw_rect(rect.grow(5), Color(Color("#050707"), 0.65), false, 4)
	canvas.draw_rect(rect, Color(gold, 0.45), false, 1.6)
	for x in [rect.position.x, rect.end.x]:
		for y in [rect.position.y, rect.end.y]:
			var sx := 1.0 if x < rect.get_center().x else -1.0
			var sy := 1.0 if y < rect.get_center().y else -1.0
			canvas.draw_polyline(PackedVector2Array([
				Vector2(x + sx * 34, y), Vector2(x, y), Vector2(x, y + sy * 34)]),
				Color(gold, 0.86), 2.8, true)
			canvas.draw_circle(Vector2(x + sx * 6, y + sy * 6), 2.2, Color(gold, 0.65), true, -1, true)


static func _crest(canvas: Node2D, at: Vector2, chapter: int, gold: Color) -> void:
	var shield := PackedVector2Array([
		at + Vector2(-61, -58), at + Vector2(61, -58), at + Vector2(56, 32),
		at + Vector2(35, 57), at + Vector2(0, 77), at + Vector2(-35, 57),
		at + Vector2(-56, 32), at + Vector2(-61, -58)])
	canvas.draw_polyline(shield, gold, 2.5, true)
	var inner := PackedVector2Array()
	for point in shield:
		inner.append(at + (point - at) * 0.88)
	canvas.draw_polyline(inner, Color(gold, gold.a * 0.45), 1.2, true)
	_motif(canvas, at + Vector2(0, -1), chapter, gold, 1.0)
	for side in [-1.0, 1.0]:
		_scroll(canvas, at + Vector2(side * 113, 6), side, Color(gold, gold.a * 0.8))
		canvas.draw_line(at + Vector2(side * 210, 8), at + Vector2(side * 395, 8),
				Color(gold, gold.a * 0.38), 1.5, true)
		_diamond(canvas, at + Vector2(side * 420, 8), 6, gold, 1.7)


static func _motif(canvas: Node2D, at: Vector2, chapter: int, gold: Color, scale: float) -> void:
	match chapter:
		1:
			for side in [-1.0, 1.0]:
				canvas.draw_polyline(PackedVector2Array([
					at + Vector2(side * 8, 10) * scale, at + Vector2(side * 22, 0) * scale,
					at + Vector2(side * 32, -8) * scale, at + Vector2(side * 40, -20) * scale]),
					gold, 2.3, true)
				for tine in 3:
					var root := Vector2(side * (15 + tine * 10), 5 - tine * 8)
					canvas.draw_polyline(PackedVector2Array([
						at + root * scale, at + (root + Vector2(-side * 3, -9)) * scale,
						at + (root + Vector2(-side * 1, -14 + tine * 3)) * scale]),
						gold, 1.8, true)
				canvas.draw_polyline(PackedVector2Array([
					at + Vector2(0, 5) * scale, at + Vector2(side * 12, 16) * scale,
					at + Vector2(side * 5, 34) * scale, at + Vector2(0, 40) * scale]),
					gold, 2.0, true)
				canvas.draw_line(at + Vector2(side * 5, 16) * scale,
						at + Vector2(side * 8, 21) * scale, gold, 2.8, true)
		2:
			canvas.draw_arc(at + Vector2(0, -11) * scale, 24 * scale, PI, TAU, 25, gold, 2.4, true)
			canvas.draw_polyline(PackedVector2Array([
				at + Vector2(-24, -11) * scale, at + Vector2(-24, 30) * scale,
				at + Vector2(24, 30) * scale, at + Vector2(24, -11) * scale]), gold, 2.4, true)
			for x in [-9.0, 9.0]:
				canvas.draw_circle(at + Vector2(x, -6) * scale, 3.5 * scale, gold, false, 1.5, true)
			canvas.draw_line(at + Vector2(-12, 12) * scale, at + Vector2(12, 12) * scale, gold, 1.9, true)
			for x in [-8.0, 0.0, 8.0]:
				canvas.draw_line(at + Vector2(x, 7) * scale, at + Vector2(x, 17) * scale, gold, 1.4, true)
			canvas.draw_line(at + Vector2(-38, 39) * scale, at + Vector2(38, 39) * scale, gold, 2.1, true)
		3:
			canvas.draw_arc(at, 34 * scale, 0, TAU, 49, gold, 2.3, true)
			for thorn in 12:
				var angle := thorn * TAU / 12
				var point := at + Vector2(cos(angle), sin(angle)) * 34 * scale
				var tip := at + Vector2(cos(angle + 0.09), sin(angle + 0.09)) * 45 * scale
				canvas.draw_polyline(PackedVector2Array([
					point - Vector2(-sin(angle), cos(angle)) * 5 * scale, tip, point]), gold, 1.7, true)
			_diamond(canvas, at, 16 * scale, gold, 2.2)


static func _scroll(canvas: Node2D, at: Vector2, side: float, gold: Color) -> void:
	var line := PackedVector2Array()
	for step in 49:
		var t := float(step) / 48.0
		var angle := t * TAU * 1.2
		var radius := 31.0 * (1.0 - t) + 2
		line.append(at + Vector2(cos(angle) * radius * side, sin(angle) * radius * 0.48))
	canvas.draw_polyline(line, gold, 2.0, true)
	for branch in 4:
		var p := at + Vector2(side * (30 + branch * 17), branch % 2 * 4)
		canvas.draw_polyline(PackedVector2Array([
			p, p + Vector2(side * 9, -15), p + Vector2(side * 18, -4)]), gold, 1.6, true)


static func _rosette(canvas: Node2D, at: Vector2, radius: float, gold: Color) -> void:
	canvas.draw_arc(at, radius, 0, TAU, 33, gold, 1.8, true)
	for petal in 8:
		var angle := petal * TAU / 8
		canvas.draw_line(at + Vector2(cos(angle), sin(angle)) * radius * 0.35,
				at + Vector2(cos(angle), sin(angle)) * radius * 0.8, gold, 1.4, true)


static func _diamond(canvas: Node2D, at: Vector2, radius: float, ink: Color, width: float) -> void:
	canvas.draw_polyline(PackedVector2Array([
		at + Vector2(0, -radius), at + Vector2(radius * 0.6, 0),
		at + Vector2(0, radius), at + Vector2(-radius * 0.6, 0),
		at + Vector2(0, -radius)]), ink, width, true)


static func _text(canvas: Node2D, text: String, rect: Rect2, size: int, font: Font, ink: Color) -> void:
	var fitted := size
	while fitted > 30 and font.get_multiline_string_size(
			text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fitted).y > rect.size.y:
		fitted -= 1
	canvas.draw_multiline_string(font, rect.position + Vector2(0, font.get_ascent(fitted)),
			text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fitted, -1, ink)
