extends Node2D

const CardTable := preload("res://scripts/card_table.gd")
const Entries := preload("res://scripts/book_entries.gd")
const CardGlyphs := preload("res://scripts/card_glyphs.gd")
const PAGE_SIZE := Vector2i(896, 1152)
const IDS: Array[String] = [
	"lost_soul", "mourner", "dead_choir",
	"acolyte", "bell_ringer", "blind_monk", "confessor",
	"possessed", "executioner", "faceless", "thorn_martyr",
	"grave_worm", "ash_moth", "carrion_crow", "bone_hound", "crypt_larva", "crypt_imago",
	"stone_guardian", "fallen_saint",
]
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
const ROMAN: Array[String] = ["", "I", "II", "III", "IV", "V"]

static var _spreads: Array[Dictionary] = []
static var papers: Dictionary[bool, ImageTexture] = {}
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
var blocks: Array[Dictionary] = []
var divisions: Array[float] = []


func _init() -> void:
	body.font_names = PackedStringArray(["Georgia", "Times New Roman", "Times"])
	heading.font_names = body.font_names
	heading.font_weight = 700
	italic.font_names = body.font_names
	italic.font_italic = true


static func spreads() -> Array[Dictionary]:
	if _spreads.is_empty():
		_spreads.append({"kind": "contents", "id": "", "family": "", "chapter": 0})
		var families: Array[String] = []
		for id in IDS:
			var name := CardTable.family(id)
			if not families.has(name):
				families.append(name)
				_spreads.append({"kind": "chapter", "id": "", "family": name, "chapter": families.size()})
			_spreads.append({"kind": "entry", "id": id, "family": name, "chapter": families.find(name) + 1})
	return _spreads


static func left_page(index: int) -> int:
	return index * 2 + 1


func show_page(index: int, right: bool) -> void:
	page_index = clampi(index, 0, spreads().size() - 1)
	right_page = right
	hovered_link = -1
	var item: Dictionary = spreads()[page_index]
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
	var item: Dictionary = spreads()[page_index]
	if item.kind == "contents":
		_contents_layout()
	elif item.kind == "chapter":
		_chapter_layout(item.chapter)
	else:
		_entry_layout()
	var number := left_page(page_index) + int(right_page)
	_block(str(number), Vector2(326, 1094), 244, 30, body, FADED, true)


func _entry_layout() -> void:
	var id := entry_id
	var entry: Dictionary = Entries.ENTRIES[id]
	if not right_page:
		_block(family.to_upper(), Vector2(92, 72), TEXT_WIDTH, 32, body, RUBRIC, true)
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
	var y := 210.0
	for index in range(1, spreads().size()):
		var item: Dictionary = spreads()[index]
		if (item.chapter > 3) != right_page:
			continue
		if item.kind == "chapter":
			if y > 210.0:
				y += 28.0
			var slug: String = Entries.CHAPTERS[item.family].slug
			var coat := load("res://assets/book/%s_seal.svg" % slug) as Texture2D
			_link_row("%s. %s" % [ROMAN[item.chapter], item.family], index, y, "chapter", coat)
			y += 62.0
		else:
			_link_row(Entries.ENTRIES[item.id].name, index, y, "entry")
			y += 42.0


func _link_row(text: String, target: int, y: float, kind: String, coat: Texture2D = null) -> void:
	var chapter := kind == "chapter"
	var font: Font = heading if chapter else body
	var size := 32 if chapter else 29
	var x := 148.0 if chapter else 132.0
	var color := RUBRIC if chapter else INK
	var link := links.size()
	links.append({"rect": Rect2(76, y - 4, 748, 52 if chapter else 40),
			"target": target, "kind": kind})
	if coat != null:
		ornaments.append({"rect": Rect2(86, y - 3, 46, 46), "texture": coat, "link": link})
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_block(text, Vector2(x, y), width + 1, size, font, color)
	blocks[-1]["link"] = link
	var start := x + width + 14.0
	var dot := body.get_string_size(".", HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
	var count := maxi(0, floori((756.0 - start) / dot))
	if count > 0:
		_block(".".repeat(count), Vector2(start, y + float(size - 25)), count * dot + 1, 25, body, FADED)
		blocks[-1]["link"] = link
	_block(str(left_page(target)), Vector2(768, y + float(size - 29)), 48, 29, body, color, true)
	blocks[-1]["link"] = link


func _chapter_layout(number: int) -> void:
	if not right_page:
		return
	var chapter: Dictionary = Entries.CHAPTERS[family]
	ornaments.append({"rect": Rect2(378, 52, 140, 140), "texture": seal, "link": -1})
	_block("Глава " + ROMAN[number], Vector2(92, 212), TEXT_WIDTH, 30, heading, RUBRIC, true)
	_block(family, Vector2(92, 266), TEXT_WIDTH, 52, heading, RUBRIC, true)
	var y := _drop_cap(chapter.lore, 350.0)
	divisions.append(y + 28)
	y += 64
	_block(chapter.tactics, Vector2(112, y), TEXT_WIDTH, BODY_SIZE, italic)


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
	if not papers.has(right_page):
		var image := Image.create(224, 288, false, Image.FORMAT_RGBA8)
		for y in image.get_height():
			for x in image.get_width():
				var uv := Vector2(float(x) / 223.0, float(y) / 287.0)
				var edge := minf(minf(uv.x, 1.0 - uv.x), minf(uv.y, 1.0 - uv.y))
				var spine := uv.x if right_page else 1.0 - uv.x
				var grain := sin(x * 1.71 + y * 0.13) * sin(y * 1.13) * 0.012
				grain += sin(x * 0.073 + y * 0.029) * 0.009
				var shade := exp(-spine * 16.0) * 0.20 + exp(-edge * 29.0) * 0.065
				shade += pow(absf(uv.y - 0.47), 3.0) * 0.08
				var color := Color("#e8d9b7") * (1.0 - shade + grain)
				color.a = 1.0
				image.set_pixel(x, y, color)
		papers[right_page] = ImageTexture.create_from_image(image)
	return papers[right_page]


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
	draw_rect(Rect2(Vector2.ZERO, Vector2(PAGE_SIZE)), Color("#e8d9b7"))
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
	for ornament in ornaments:
		var color := Color.WHITE
		if hovered_link >= 0 and ornament.link == hovered_link:
			color = Color("#cba99c")
		draw_texture_rect(ornament.texture, ornament.rect, false, color)
	for block in blocks:
		var rect: Rect2 = block.rect
		var color: Color = block.color
		if hovered_link >= 0 and int(block.get("link", -1)) == hovered_link:
			color = color.lerp(HOVER_INK, .32)
		draw_multiline_string(block.font, rect.position + Vector2(0, block.font.get_ascent(block.size)),
				block.text, block.alignment, rect.size.x, block.size, -1, color)
