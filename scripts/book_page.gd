extends Node2D

const CardTable := preload("res://scripts/card_table.gd")
const Entries := preload("res://scripts/book_entries.gd")
const CardGlyphs := preload("res://scripts/card_glyphs.gd")
const ChapterStyle := preload("res://scripts/chapter_style.gd")
const ChapterCards := preload("res://scripts/chapter_cards.gd")
const RunState := preload("res://scripts/run_state.gd")
const RouteInk := preload("res://scripts/route_ink.gd")
const PAGE_SIZE := Vector2i(896, 1152)
const INK := Color("#30251e")
const RUBRIC := Color("#763b30")
const HOVER_INK := Color("#a65343")
const FADED := Color("#796044")
const BODY_SIZE := 38
const TEXT_WIDTH := 704.0
const ART_RECT := Rect2(138, 282, 620, 620)
const ART_CROP := Rect2(64, 218, 512, 512)
const ART_OFFSET := Vector2(0, -40)
const STAT_RECT := Rect2(128, 954, 640, 136.470588)
const COST_RECT := Rect2(352, 895, 192, 56)
const COST_SCALE := 1.18
const ROMAN: Array[String] = ["", "I", "II", "III"]

static var papers: Dictionary[Vector2i, ImageTexture] = {}
static var stat_plates: Dictionary[Vector2i, ImageTexture] = {}
static var cost_plates: Dictionary[int, ImageTexture] = {}
var page_index := 0
var right_page := false
var body := SystemFont.new()
var heading := SystemFont.new()
var italic := SystemFont.new()
var illustration: Texture2D
var seal: Texture2D
var entry_id := ""
var family := ""
var links: Array[Dictionary] = []
var ornaments: Array[Dictionary] = []
var hovered_link := -1
var chapter := 3
var blocks: Array[Dictionary] = []
var divisions: Array[float] = []
var collection: Array[Dictionary] = []


func _init() -> void:
	body.font_names = PackedStringArray(["Georgia", "Times New Roman", "Times"])
	heading.font_names = body.font_names
	heading.font_weight = 700
	italic.font_names = body.font_names
	italic.font_italic = true


func set_chapter(value: int) -> void:
	chapter = clampi(value, 1, 3)
	queue_redraw()


static func spreads(chapter: int = 1, carried: Array[String] = []) -> Array[Dictionary]:
	var pages: Array[Dictionary] = [{"kind": "contents", "id": "", "family": "", "origin": ""}]
	var pool: Array = ChapterCards.POOLS[chapter - 1]
	for faction: String in ChapterCards.FACTIONS[chapter - 1]:
		pages.append({"kind": "chapter", "id": "", "family": faction, "origin": "local"})
		for id: String in pool:
			if CardTable.family(id) == faction:
				pages.append({"kind": "entry", "id": id, "family": faction, "origin": "local"})
	var sacrifice: String = ChapterCards.SACRIFICES[chapter - 1]
	pages.append({"kind": "entry", "id": sacrifice, "family": CardTable.family(sacrifice), "origin": "soul"})
	var extra: Array[String] = []
	for id in carried:
		if id not in pool and id != sacrifice and id not in extra:
			extra.append(id)
	var inherited := 0
	for id in extra:
		inherited += int(not CardTable.is_sacrifice(id))
	for id in extra:
		pages.append({"kind": "entry", "id": id, "family": CardTable.family(id),
			"origin": "legacy" if CardTable.is_sacrifice(id) else ("carry" if inherited == 1 else "legacy")})
	if "crypt_larva" in extra and "crypt_imago" not in extra:
		pages.append({"kind": "entry", "id": "crypt_imago",
			"family": CardTable.family("crypt_imago"), "origin": "form"})
	pages.append({"kind": "commanders", "id": "", "family": "", "origin": ""})
	for kind: String in ["altar", "sacrifice", "ritual", "confession", "treasury", "elite", "boss"]:
		pages.append({"kind": "encounter", "id": kind, "family": "", "origin": ""})
	return pages


func set_collection(pages: Array[Dictionary]) -> void:
	collection = pages


static func is_contents(index: int) -> bool:
	return index == 0


static func left_page(index: int) -> int:
	return index * 2 + 1


func show_page(index: int, right: bool) -> void:
	if collection.is_empty():
		collection = spreads(chapter)
	page_index = clampi(index, 0, collection.size() - 1)
	right_page = right
	hovered_link = -1
	var item: Dictionary = collection[page_index]
	entry_id = item.id
	family = item.family
	illustration = null
	seal = null
	if item.kind == "entry":
		illustration = load("res://assets/cards/%s.svg" % entry_id) as Texture2D
	elif item.kind == "chapter":
		var slug: String = Entries.CHAPTERS[family].slug
		illustration = load("res://assets/book/%s.svg" % slug) as Texture2D
		seal = load("res://assets/book/%s_seal.svg" % slug) as Texture2D
	_layout()
	queue_redraw()


func link_at(point: Vector2) -> int:
	for index in links.size():
		var rect: Rect2 = links[index].rect
		if rect.has_point(point):
			return index
	return -1


func hover_at(point: Vector2) -> bool:
	var next := link_at(point)
	if next == hovered_link:
		return false
	hovered_link = next
	queue_redraw()
	return true


func _block(text: String, point: Vector2, width: float, size: int,
		font: Font, color: Color = INK, center: bool = false) -> float:
	var alignment := HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	var measured := font.get_multiline_string_size(text, alignment, width, size)
	blocks.append({"text": text, "rect": Rect2(point, Vector2(width, measured.y)),
			"font": font, "size": size, "color": color, "alignment": alignment})
	return measured.y


func _layout() -> void:
	blocks.clear()
	divisions.clear()
	links.clear()
	ornaments.clear()
	var item: Dictionary = collection[page_index]
	if item.kind == "contents":
		_contents_layout()
	elif item.kind == "chapter":
		_chapter_layout()
	elif item.kind == "commanders":
		_commanders_layout()
	elif item.kind == "encounter":
		_encounter_layout()
	else:
		_entry_layout()
	var number := left_page(page_index) + int(right_page)
	_block(str(number), Vector2(326, 1094), 244, 30, body, FADED, true)


func _entry_layout() -> void:
	var id := entry_id
	var entry: Dictionary = Entries.entry(id)
	if not right_page:
		var origin: String = collection[page_index].origin
		var title: String = {"carry": "Унаследованная карта", "legacy": "Прежний забег",
			"form": "Превращение Личинки"}.get(origin, family)
		_block(title.to_upper(), Vector2(92, 72), TEXT_WIDTH, 32, body, RUBRIC, true)
		links.append({"rect": Rect2(92, 68, TEXT_WIDTH, 43),
			"target": 0, "kind": "contents"})
		blocks[-1]["link"] = 0
		_block(entry.name, Vector2(92, 124), TEXT_WIDTH, 56, heading, INK, true)
		if id == "crypt_imago":
			_block("Только превращение Личинки", Vector2(92, 902), TEXT_WIDTH, BODY_SIZE, body, RUBRIC, true)
	else:
		var y := _drop_cap(entry.lore, 90.0)
		divisions.append(y + 23.0)
		y += 57.0
		_block("Печать", Vector2(112, y), TEXT_WIDTH, 34, heading, RUBRIC)
		y += 55.0
		var rule := CardTable.ability(id)
		if rule.is_empty():
			rule = "Без печати."
		y += _block(rule, Vector2(112, y), TEXT_WIDTH, BODY_SIZE, body)
		divisions.append(y + 23.0)
		y += 57.0
		_block("Как разыграть", Vector2(112, y), TEXT_WIDTH, 34, heading, RUBRIC)
		y += 53.0
		_block(entry.example, Vector2(112, y), TEXT_WIDTH, BODY_SIZE, italic)


func _contents_layout() -> void:
	if not right_page:
		_block("Оглавление", Vector2(92, 82), TEXT_WIDTH, 62, heading, RUBRIC, true)
		_block(RunState.CHAPTERS[chapter - 1], Vector2(92, 156), TEXT_WIDTH, 30, body, FADED, true)
	var y := 210.0
	var faction: String = ChapterCards.FACTIONS[chapter - 1][int(right_page)]
	var extra: Array[int] = []
	for index in range(1, collection.size()):
		var item: Dictionary = collection[index]
		if item.origin != "local":
			extra.append(index)
			continue
		if item.family != faction:
			continue
		if item.kind == "chapter":
			var slug: String = Entries.CHAPTERS[item.family].slug
			var coat := load("res://assets/book/%s_seal.svg" % slug) as Texture2D
			_link_row(item.family, index, y, "chapter", coat)
			y += 62.0
		else:
			_link_row(Entries.entry(item.id).name, index, y, "entry")
			y += 42.0
	y += 30.0
	var sections := _contents_sections(extra)
	var capacity := maxi(2, floori((1040.0 - y) / 42.0))
	var columns := _contents_columns(sections, capacity)
	var column_count := 2 if columns.size() <= 2 else 4
	while columns.size() > column_count:
		capacity += 1
		columns = _contents_columns(sections, capacity)
	var gap := minf(42.0, (1040.0 - y) / capacity)
	var per_page := 1 if column_count == 2 else 2
	var width := (748.0 - 32.0 * (per_page - 1)) / per_page
	for column in per_page:
		var slot := int(right_page) * per_page + column
		if slot >= columns.size():
			break
		var rows := columns[slot]
		var left := 76.0 + column * (width + 32.0)
		for row in rows.size():
			var at := y + row * gap
			var target: int = rows[row].target
			if target < 0:
				var title: String = rows[row].title
				var size := mini(30, int(gap - 8.0))
				while size > 1 and heading.get_string_size(
						title, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width - 56.0:
					size -= 1
				_block(title, Vector2(left + 56.0, at), width - 56.0, size, heading, RUBRIC)
				continue
			var item: Dictionary = collection[target]
			var text: String = "Печати встреч"
			if item.kind == "encounter":
				text = Entries.encounter(item.id, chapter).name
			elif item.kind != "commanders":
				text = Entries.entry(item.id).name
			_link_row(text, target, at, "entry", null, mini(29, int(gap - 9.0)), left, width)


func _contents_sections(extra: Array[int]) -> Array[Dictionary]:
	var sections: Array[Dictionary] = [
		{"title": "Жертвенная стопка", "indices": []},
		{"title": "Перенесённые карты", "indices": []},
		{"title": "Карты прежнего забега", "indices": []},
		{"title": "Превращения", "indices": []},
		{"title": "Знаки пути", "indices": []},
		{"title": "Противники", "indices": []},
	]
	for index in extra:
		var item: Dictionary = collection[index]
		var section := 2
		if item.kind == "commanders" or (item.kind == "encounter" and item.id in ["elite", "boss"]):
			section = 5
		elif item.kind == "encounter":
			section = 4
		else:
			match item.origin:
				"soul": section = 0
				"carry": section = 1
				"form": section = 3
		sections[section].indices.append(index)
	return sections.filter(func(section: Dictionary) -> bool: return not section.indices.is_empty())


func _contents_columns(sections: Array[Dictionary], capacity: int) -> Array[Array]:
	var columns: Array[Array] = [[]]
	for section in sections:
		var indices: Array = section.indices
		var start := 0
		while start < indices.size():
			var rows := columns[-1]
			var available := capacity - rows.size()
			var needed := indices.size() - start + 1
			# Keep a section together when it fits a column; repeat its rubric
			# when a larger legacy collection must continue in the next one.
			if available < 2 or (start == 0 and needed <= capacity and needed > available):
				columns.append([])
				rows = columns[-1]
				available = capacity
			rows.append({"title": section.title, "target": -1})
			var count := mini(indices.size() - start, available - 1)
			for index in range(start, start + count):
				rows.append({"target": indices[index]})
			start += count
			if start < indices.size():
				columns.append([])
	return columns


func _link_row(text: String, target: int, y: float, kind: String, coat: Texture2D = null,
		entry_size: int = 29, column_left: float = 76.0, column_width: float = 748.0) -> void:
	var chapter := kind == "chapter"
	var font: Font = heading if chapter else body
	var size := 32 if chapter else entry_size
	var x := column_left + (72.0 if chapter else 56.0)
	var number_x := column_left + column_width - 56.0
	while size > 1 and font.get_string_size(
			text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > number_x - x - 26.0:
		size -= 1
	var color := RUBRIC if chapter else INK
	var link := links.size()
	links.append({"rect": Rect2(column_left, y - 4, column_width, 52 if chapter else size + 8),
			"target": target, "kind": kind})
	if coat != null:
		ornaments.append({"rect": Rect2(86, y - 3, 46, 46), "texture": coat, "link": link})
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_block(text, Vector2(x, y), width + 1, size, font, color)
	blocks[-1]["link"] = link
	var start := x + width + 14.0
	var dot_size := mini(25, size)
	var dot := body.get_string_size(".", HORIZONTAL_ALIGNMENT_LEFT, -1, dot_size).x
	var count := maxi(0, floori((number_x - 12.0 - start) / dot))
	if count > 0:
		_block(".".repeat(count), Vector2(start, y + float(size - dot_size)), count * dot + 1, dot_size, body, FADED)
		blocks[-1]["link"] = link
	var number_size := mini(29, size)
	while number_size > 1 and body.get_string_size(
			str(left_page(target)), HORIZONTAL_ALIGNMENT_LEFT, -1, number_size).x > 48.0:
		number_size -= 1
	_block(str(left_page(target)), Vector2(number_x, y + float(size - number_size)),
		48, number_size, body, color, true)
	blocks[-1]["link"] = link


func _chapter_layout() -> void:
	if not right_page:
		return
	var chapter: Dictionary = Entries.CHAPTERS[family]
	ornaments.append({"rect": Rect2(378, 52, 140, 140), "texture": seal, "link": -1})
	_block("Глава " + ROMAN[self.chapter], Vector2(92, 212), TEXT_WIDTH, 30, heading, RUBRIC, true)
	links.append({"rect": Rect2(92, 208, TEXT_WIDTH, 43),
		"target": 0, "kind": "contents"})
	blocks[-1]["link"] = 0
	_block(family, Vector2(92, 266), TEXT_WIDTH, 52, heading, RUBRIC, true)
	var y := _drop_cap(chapter.lore, 350.0)
	divisions.append(y + 28)
	y += 64
	_block(chapter.tactics, Vector2(112, y), TEXT_WIDTH, BODY_SIZE, italic)


func _commanders_layout() -> void:
	_block("Печати встреч" if not right_page else "Приёмы командиров",
		Vector2(92, 82), TEXT_WIDTH, 52, heading, RUBRIC, true)
	links.append({"rect": Rect2(92, 78, TEXT_WIDTH, 68), "target": 0, "kind": "contents"})
	blocks[-1]["link"] = 0
	if not right_page:
		_block(RunState.CHAPTERS[chapter - 1], Vector2(92, 158), TEXT_WIDTH, 32, body, FADED, true)
	for index in RunState.FOES.size():
		var tactic: String = RunState.FOES[index]
		var name: String = ChapterCards.COMMANDERS[chapter - 1][tactic]
		if right_page:
			var y := 220.0 + index * 275.0
			_block(name, Vector2(112, y), TEXT_WIDTH, 38, heading, RUBRIC)
			_block(ChapterCards.COMMANDER_TACTICS[chapter - 1][tactic],
				Vector2(112, y + 57.0), TEXT_WIDTH, 34, body)
		else:
			_block(name, Vector2(344, 302 + index * 275), 440, 38, heading)


func _encounter_layout() -> void:
	var entry := Entries.encounter(collection[page_index].id, chapter)
	if not right_page:
		_block(entry.name, Vector2(92, 82), TEXT_WIDTH, 50, heading, RUBRIC, true)
		links.append({"rect": Rect2(92, 78, TEXT_WIDTH, 68), "target": 0, "kind": "contents"})
		blocks[-1]["link"] = 0
		_block(RunState.CHAPTERS[chapter - 1], Vector2(92, 158), TEXT_WIDTH, 32, body, FADED, true)
		if collection[page_index].id == "elite":
			for index in RunState.FOES.size():
				_block(ChapterCards.COMMANDERS[chapter - 1][RunState.FOES[index]],
						Vector2(344, 302 + index * 275), 440, 38, heading)
	else:
		var size := BODY_SIZE
		while size > 28 and body.get_multiline_string_size(
				entry.rule, HORIZONTAL_ALIGNMENT_LEFT, TEXT_WIDTH, size).y > 944.0:
			size -= 1
		_block(entry.rule, Vector2(112, 82), TEXT_WIDTH, size, body)


func _drop_cap(text: String, y: float) -> float:
	var cap_height := _block(text.left(1), Vector2(112, y - 5), 96, 91, heading, RUBRIC)
	var words := text.substr(1).strip_edges().split(" ", false)
	var lines := PackedStringArray()
	for _line in 2:
		if words.is_empty():
			break
		var line := words[0]
		words.remove_at(0)
		while not words.is_empty() and body.get_string_size(
				line + " " + words[0], HORIZONTAL_ALIGNMENT_LEFT, -1, BODY_SIZE).x <= TEXT_WIDTH - 108:
			line += " " + words[0]
			words.remove_at(0)
		lines.append(line)
	var first_height := _block("\n".join(lines), Vector2(220, y), TEXT_WIDTH - 108, BODY_SIZE, body)
	var bottom := maxf(y - 5.0 + cap_height, y + first_height)
	if not words.is_empty():
		bottom += _block(" ".join(words), Vector2(112, bottom),
				TEXT_WIDTH, BODY_SIZE, body)
	return bottom


func _paper() -> ImageTexture:
	var key := Vector2i(chapter, int(right_page))
	if not papers.has(key):
		var image := Image.create(224, 288, false, Image.FORMAT_RGBA8)
		var paper_color: Color = ChapterStyle.palette(chapter).paper
		for y in image.get_height():
			for x in image.get_width():
				var uv := Vector2(float(x) / 223.0, float(y) / 287.0)
				var edge := minf(minf(uv.x, 1.0 - uv.x), minf(uv.y, 1.0 - uv.y))
				var spine := uv.x if right_page else 1.0 - uv.x
				var grain := sin(x * 1.71 + y * 0.13) * sin(y * 1.13) * 0.012
				grain += sin(x * 0.073 + y * 0.029) * 0.009
				var shade := exp(-spine * 16.0) * 0.20 + exp(-edge * 29.0) * 0.065
				shade += pow(absf(uv.y - 0.47), 3.0) * 0.08
				var color := paper_color * (1.0 - shade + grain)
				color.a = 1.0
				image.set_pixel(x, y, color)
		papers[key] = ImageTexture.create_from_image(image)
	return papers[key]


func _divider(y: float) -> void:
	draw_line(Vector2(112, y), Vector2(394, y), Color(FADED, 0.55), 1.2, true)
	draw_line(Vector2(430, y), Vector2(816, y), Color(FADED, 0.55), 1.2, true)
	draw_polyline(PackedVector2Array([Vector2(402, y), Vector2(412, y - 6),
			Vector2(422, y), Vector2(412, y + 6), Vector2(402, y)]), RUBRIC, 1.5, true)


func _engraving() -> void:
	draw_set_transform(ART_OFFSET)
	var edge := PackedVector2Array([Vector2(130, 278), Vector2(304, 274), Vector2(479, 279),
			Vector2(762, 275), Vector2(766, 488), Vector2(761, 704), Vector2(765, 906),
			Vector2(546, 910), Vector2(321, 906), Vector2(130, 911), Vector2(126, 678)])
	draw_colored_polygon(edge, Color("#c7b28a"))
	draw_texture_rect_region(illustration, ART_RECT,
			Rect2(ART_CROP.position * illustration.get_size() / Vector2(640, 928),
					ART_CROP.size * illustration.get_size() / Vector2(640, 928)))
	# Feather the mounted engraving into the sheet, then add hand-ruled corners rather than a UI frame.
	for i in 12:
		var weight := float(12 - i) / 12.0
		draw_rect(ART_RECT.grow(-float(i)), Color(0.82, 0.72, 0.54, weight * 0.20), false, 1.0)
	var outline := edge.duplicate()
	outline.append(edge[0])
	draw_polyline(outline, Color(FADED, 0.62), 1.3, true)
	for x in [118.0, 778.0]:
		var inward := 1.0 if x < 448 else -1.0
		for y in [264.0, 922.0]:
			var down := 1.0 if y < 576 else -1.0
			draw_polyline(PackedVector2Array([Vector2(x + inward * 40, y),
					Vector2(x, y), Vector2(x, y + down * 40)]), RUBRIC, 2.0, true)
	draw_set_transform(Vector2.ZERO)


func _cost_engraving() -> ImageTexture:
	var id := entry_id
	var cost: int = CardTable.STATS[id].x
	if cost == 0 or id == "crypt_imago":
		return null
	if not cost_plates.has(cost):
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="192" height="56" viewBox="0 0 192 56">'
		for drop in cost:
			var x := COST_RECT.size.x * 0.5 + (float(drop) - float(cost - 1) * 0.5) * 40.0 * COST_SCALE
			svg += '<g transform="translate(%.2f 22) scale(%.2f)">%s</g>' % [x, COST_SCALE, CardGlyphs.DROP]
		svg += "</svg>"
		var image := Image.new()
		image.load_svg_from_string(svg, 2.0)
		cost_plates[cost] = ImageTexture.create_from_image(image)
	return cost_plates[cost]


func _stat_engraving() -> ImageTexture:
	var stats: Vector3i = CardTable.STATS[entry_id]
	var key := Vector2i(stats.y, stats.z)
	if not stat_plates.has(key):
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="544" height="116" viewBox="48 770 544 116">'
		svg += CardGlyphs.BLADE + CardGlyphs.HEART
		for i in 2:
			var value := key[i]
			var x := (166.0 if i == 0 else 469.0) - 36.0 * 2.15 * 0.5
			svg += '<g transform="translate(%.2f 775) scale(2.15)" fill="#211913" fill-rule="evenodd"><path d="%s"/></g>' % [
					x, CardGlyphs.DIGITS[value]]
		svg += "</svg>"
		var image := Image.new()
		image.load_svg_from_string(svg, 2.0)
		stat_plates[key] = ImageTexture.create_from_image(image)
	return stat_plates[key]


func _draw() -> void:
	var theme := ChapterStyle.palette(chapter)
	draw_rect(Rect2(Vector2.ZERO, Vector2(PAGE_SIZE)), theme.paper)
	draw_texture_rect(_paper(), Rect2(Vector2.ZERO, Vector2(PAGE_SIZE)), false)
	for i in 38:
		var x := 38.0 + fposmod(float(i) * 173.3, 812.0)
		var y := 38.0 + fposmod(float(i) * 241.7, 1070.0)
		draw_line(Vector2(x, y), Vector2(x + 12 + i % 9, y + 1), Color(FADED, 0.10), 0.7, true)
	for y in divisions:
		_divider(y)
	if not right_page and illustration != null:
		if not entry_id.is_empty():
			_engraving()
			var cost := _cost_engraving()
			if cost != null:
				draw_texture_rect(cost, COST_RECT, false)
			draw_texture_rect(_stat_engraving(), STAT_RECT, false)
		else:
			var size := illustration.get_size()
			size *= minf(840.0 / size.x, 1040.0 / size.y)
			draw_texture_rect(illustration, Rect2(Vector2((PAGE_SIZE.x - size.x) * .5, 32), size), false)
	if not right_page and not collection.is_empty() and collection[page_index].kind == "commanders":
		for index in RunState.FOES.size():
			RouteInk.stamp(self, Vector2(214, 348 + index * 275), RunState.FOES[index],
				false, 0.72, theme.rubric, chapter * 107 + index * 31, chapter)
	if not right_page and not collection.is_empty() and collection[page_index].kind == "encounter":
		var kind: String = collection[page_index].id
		var at := Vector2(448, 655)
		if kind == "elite":
			for index in RunState.FOES.size():
				var center := Vector2(214, 348 + index * 275)
				RouteInk.stamp(self, center, RunState.FOES[index], false, 0.72,
						theme.rubric, chapter * 107 + index * 31, chapter)
				RouteInk.elite_ring(self, center, theme.rubric, 1.08)
		elif kind == "boss":
			RouteInk.stamp(self, at, RunState.FOES[chapter - 1], true,
					2.0, theme.rubric, chapter * 107, chapter)
		else:
			RouteInk.event_stamp(self, at, kind, 2.4, theme.rubric)
	ChapterStyle.margins(self, Vector2(PAGE_SIZE), chapter, false)
	for ornament in ornaments:
		var color := Color.WHITE
		if hovered_link >= 0 and ornament.link == hovered_link:
			color = Color("#cba99c")
		draw_texture_rect(ornament.texture, ornament.rect, false, color)
	for block in blocks:
		var rect: Rect2 = block.rect
		var color: Color = block.color
		if color == INK:
			color = theme.ink
		elif color == RUBRIC:
			color = theme.rubric
		elif color == FADED:
			color = Color(theme.ink, 0.72)
		if hovered_link >= 0 and int(block.get("link", -1)) == hovered_link:
			color = color.lerp(HOVER_INK, .32)
		draw_multiline_string(block.font, rect.position + Vector2(0, block.font.get_ascent(block.size)),
				block.text, block.alignment, rect.size.x, block.size, -1, color)
