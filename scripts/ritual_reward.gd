extends RefCounted

const SIZE := Vector2i(1600, 1280)
const WORLD_SIZE := Vector2(1.18, 0.944)
const REST := Vector3(0, 0.7835, -0.04)
const CARD_SIZE := Vector2(400, 580)
const GOLDS: Array[Color] = [Color("#ba9b62"), Color("#b7ad88"), Color("#c59f5e")]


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


static func draw(canvas: Node2D, chapter: int, heading: Font,
		inheritance: bool = false, elite: bool = false) -> void:
	# Only the heading is ink; actions are physical InspectAction buttons.
	var gold := GOLDS[clampi(chapter, 1, 3) - 1]
	_text(canvas, "Взять в следующую главу" if inheritance else (
			"Плата за элиту" if elite else "Плата за победу"),
			Rect2(150, 88, 1300, 112), 74 if inheritance else 82, heading, gold)


static func _text(canvas: Node2D, text: String, rect: Rect2, size: int, font: Font, ink: Color) -> void:
	var fitted := size
	while fitted > 30 and font.get_multiline_string_size(
			text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fitted).y > rect.size.y:
		fitted -= 1
	canvas.draw_multiline_string(font, rect.position + Vector2(0, font.get_ascent(fitted)),
			text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fitted, -1, ink)
