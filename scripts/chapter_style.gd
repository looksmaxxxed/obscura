extends RefCounted

const PALETTES: Array[Dictionary] = [
	{"paper": Color("#ded0aa"), "ink": Color("#2c3020"), "rubric": Color("#53603a"),
		"metal": Color("#a18148"), "dark_metal": Color("#414a2e"), "bone": Color("#c4b58e"),
		"accent": Color("#7d8956"), "ribbon": Color("#465133")},
	{"paper": Color("#dcd7c2"), "ink": Color("#292923"), "rubric": Color("#655443"),
		"metal": Color("#535451"), "dark_metal": Color("#2a302e"), "bone": Color("#d1c6a9"),
		"accent": Color("#aaa187"), "ribbon": Color("#57544c")},
	{"paper": Color("#e5d1b3"), "ink": Color("#30201b"), "rubric": Color("#80332c"),
		"metal": Color("#c09a50"), "dark_metal": Color("#795b31"), "bone": Color("#b7a080"),
		"accent": Color("#a63c32"), "ribbon": Color("#712328")},
]


static func palette(chapter: int) -> Dictionary:
	return PALETTES[clampi(chapter, 1, 3) - 1]


static func margins(canvas: CanvasItem, size: Vector2, chapter: int,
		draw_bottom_rule: bool = true) -> void:
	var theme := palette(chapter)
	var ink: Color = theme.rubric
	var top := 38.0
	var bottom := size.y - 36.0
	var rules: Array[float] = [top]
	if draw_bottom_rule:
		rules.append(bottom)
	match chapter:
		1:
			# Root cuts and herb fronds stay in the blank outer margin.
			for y in rules:
				var root := PackedVector2Array()
				for step in 41:
					var x := 78.0 + (size.x - 156.0) * float(step) / 40.0
					root.append(Vector2(x, y + sin(step * 0.46) * 2.4))
				canvas.draw_polyline(root, Color(ink, 0.65), 2.1, true)
				for twig in range(3, 39, 5):
					var at := root[twig]
					var dy := 1.0 if y == top else -1.0
					canvas.draw_polyline(PackedVector2Array([at,
						at + Vector2(8, dy * 6), at + Vector2(21, dy * 8)]),
						Color(ink, 0.65), 1.3, true)
			for side: int in [-1, 1]:
				var x := 40.0 if side < 0 else size.x - 40.0
				for mark in 5:
					var y := 126.0 + mark * (size.y - 252.0) / 4.0
					canvas.draw_polyline(PackedVector2Array([Vector2(x - 3, y + 24),
						Vector2(x + 2, y + 4), Vector2(x - 2, y - 22)]), ink, 1.8, true)
					for leaf in 4:
						var at := Vector2(x, y + 15 - leaf * 9)
						for sign_x: int in [-1, 1]:
							var tip := at + Vector2(sign_x * (12 - leaf * 2), -8)
							canvas.draw_polyline(PackedVector2Array([at,
								tip + Vector2(-sign_x * 5, 1), tip]), Color(ink, 0.78), 1.5, true)
		2:
			# Stone-cut corner staples and a beaded bone rule.
			for x in [38.0, size.x - 38.0]:
				for y in [top, bottom]:
					var dx := 1.0 if x < size.x * 0.5 else -1.0
					var dy := 1.0 if y < size.y * 0.5 else -1.0
					canvas.draw_polyline(PackedVector2Array([Vector2(x + dx * 54, y),
							Vector2(x, y), Vector2(x, y + dy * 54)]), ink, 4.0, true)
					canvas.draw_circle(Vector2(x + dx * 9, y + dy * 9), 4, ink, true, -1, true)
				for mark in 11:
					var y := 128.0 + mark * (size.y - 256.0) / 10.0
					canvas.draw_line(Vector2(x - 6, y), Vector2(x + 6, y), Color(ink, 0.7), 2, true)
					canvas.draw_circle(Vector2(x, y), 2.5, ink, true, -1, true)
		3:
			# Barbed vines, deliberately confined to the blank outer margin.
			for x in [40.0, size.x - 40.0]:
				var vine := PackedVector2Array()
				for step in 65:
					var y := 75.0 + (size.y - 150.0) * float(step) / 64.0
					vine.append(Vector2(x + sin(step * 0.39) * 6.0, y))
				canvas.draw_polyline(vine, ink, 2.6, true)
				for mark in range(2, 63, 5):
					var at := vine[mark]
					var sign_x := -1.0 if mark % 2 == 0 else 1.0
					canvas.draw_polyline(PackedVector2Array([at + Vector2(-sign_x * 3, 10),
							at + Vector2(sign_x * 10, -5), at + Vector2(sign_x * 3, 1)]),
							ink, 2.2, true)
			for y in rules:
				canvas.draw_line(Vector2(90, y), Vector2(size.x - 90, y), Color(ink, 0.55), 1.6, true)
