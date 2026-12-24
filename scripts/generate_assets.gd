extends SceneTree
## Reproducible original parchment card SVGs.

const CardGlyphs := preload("res://scripts/card_glyphs.gd")
const CardTable := preload("res://scripts/card_table.gd")
const ChapterCards := preload("res://scripts/chapter_cards.gd")

const CARD_NAMES := ChapterCards.CARD_NAMES
const NUMERALS := ["I", "II", "III", "IV", "V", "VI"]
# Cost, attack, health. New plates never consume the original six cards' RNG.
const CARD_STATS := CardTable.STATS
# Original engraved capitals: 48-unit cap height, cut serifs and open counters.
const LETTERS: Dictionary[String, String] = {
	"А": "M0 48v-3h4L17 0h4l13 45h3v3H22v-3h5l-4-14H11L7 45h5v3ZM12 27h10l-5-17Z",
	"Б": "M1 0h32v11h-3l-2-7H12v16h8c22 0 22 28 0 28H1v-3h5V3H1ZM12 24v20h7c12 0 12-20 0-20Z",
	"В": "M1 0h19c19 0 20 19 6 23 18 4 14 25-6 25H1v-3h5V3H1ZM12 4v17h7c12 0 12-17 0-17ZM12 25v19h8c13 0 13-19 0-19Z",
	"Д": "M0 44h3C10 33 11 15 11 3H7V0h25v3h-4v41h7v13h-4l-3-9H7l-3 9H0ZM8 44h14V4h-7C15 21 13 34 8 44Z",
	"Е": "M1 0h32v11h-3l-2-7H12v17h12v-6h3v17h-3v-7H12v19h16l3-9h3v13H1v-3h5V3H1Z",
	"Ж": "M0 0h11v3H7l10 18V3h-4V0h14v3h-4v18L33 3h-4V0h11v3h-3L26 23l12 22h3v3H28v-3h3l-8-17v17h4v3H13v-3h4V28L8 45h4v3H0v-3h3l12-22L3 3H0Z",
	"З": "M2 3Q19-5 30 4c9 8 4 17-5 20 15 4 14 25-7 25Q8 49 1 43V32h3q2 13 13 13c14 0 14-18 0-18h-6v-5h6c13 0 13-18 1-18Q6 4 5 15H2Z",
	"И": "M0 0h16v3h-5v31L27 8V3h-5V0h16v3h-5v42h5v3H22v-3h5V15L11 41v4h5v3H0v-3h5V3H0Z",
	"Й": "M0 0h16v3h-5v31L27 8V3h-5V0h16v3h-5v42h5v3H22v-3h5V15L11 41v4h5v3H0v-3h5V3H0ZM8-12h4q7 8 14 0h4q-3 14-11 13Q11 2 8-12Z",
	"Л": "M1 0h34v3h-5v42h5v3H18v-3h6V4H14c0 24-1 45-10 45q-7 0-5-8h4q3 10 5-7 2-13 2-31H1Z",
	"М": "M0 0h12l9 34L31 0h12v3h-5v42h5v3H27v-3h5V9L21 48h-3L7 9v36h5v3H0v-3h4V3H0Z",
	"Н": "M0 0h16v3h-5v18h16V3h-5V0h16v3h-5v42h5v3H22v-3h5V25H11v20h5v3H0v-3h5V3H0Z",
	"О": "M18-1C-5-1-5 49 18 49S41-1 18-1ZM18 3C4 3 4 45 18 45S32 3 18 3Z",
	"Р": "M1 0h19c23 0 23 27 0 27h-8v18h6v3H1v-3h5V3H1ZM12 4v19h7c14 0 14-19 0-19Z",
	"У": "M0 0h16v3h-5l11 25 9-25h-5V0h13v3h-4L21 39q-4 12-13 10-7-2-4-9h4q2 11 10-5L4 3H0Z",
	"Ш": "M0 0h15v3h-4v41h12V3h-4V0h14v3h-4v41h12V3h-4V0h15v3h-5v42h5v3H0v-3h5V3H0Z",
	"Ы": "M0 0h16v3h-5v17h6c23 0 23 28 0 28H0v-3h5V3H0ZM11 24v20h6c14 0 14-20 0-20ZM30 0h16v3h-5v42h5v3H30v-3h5V3h-5Z",
	"Ь": "M1 0h17v3h-6v17h8c23 0 23 28 0 28H1v-3h5V3H1ZM12 24v20h7c14 0 14-20 0-20Z",
	"Я": "M34 0v3h-5v42h5v3H18v-3h5V28h-5L7 48H-2v-3h4l11-19C-5 20-1 0 16 0ZM23 4h-6c-13 0-13 20 0 20h6Z",
	"Ю": "M0 0h16v3h-5v18h9C21-7 58-7 58 24S21 55 20 26h-9v19h5v3H0v-3h5V3H0ZM39 3C22 3 22 45 39 45S56 3 39 3Z",
	"Г": "M1 0h32v13h-3l-2-9H12v41h6v3H1v-3h5V3H1Z",
	"К": "M0 0h16v3h-5v19h5L30 3h-5V0h13v3h-3L20 23l15 22h4v3H24v-3h4L15 26h-4v19h5v3H0v-3h5V3H0Z",
	"П": "M0 0h38v3h-5v42h5v3H22v-3h5V4H11v41h5v3H0v-3h5V3H0Z",
	"С": "M32 2v13h-3C27 3 16-2 10 12c-5 13-1 33 9 33 7 0 11-6 13-13h4C33 50 12 56 3 39-8 17 4-9 25 1l4 2V0Z",
	"Т": "M0 0h38v13h-3l-3-9h-10v41h6v3H10v-3h6V4H6l-3 9H0Z",
	"Х": "M0 0h16v3h-5l10 16L31 3h-5V0h13v3h-4L23 22l14 23h3v3H24v-3h5L18 27 7 45h5v3H-1v-3h4l13-21L3 3H0Z",
	"Ф": "M15 0h20v3h-6v4c29 0 29 34 0 34v4h6v3H15v-3h6v-4C-8 41-8 7 21 7V3h-6ZM21 11C1 11 1 37 21 37ZM29 11v26c20 0 20-26 0-26Z",
	"Ц": "M0 0h16v3h-5v41h16V3h-5V0h16v3h-5v41h7v13h-4l-3-9H0v-3h5V3H0Z",
	"Ч": "M0 0h16v3h-5v15q0 11 16 8V3h-5V0h16v3h-5v42h5v3H22v-3h5V30C9 35 5 26 5 18V3H0Z",
	"Щ": "M0 0h15v3h-4v41h12V3h-4V0h14v3h-4v41h12V3h-4V0h15v3h-5v41h9v13h-4l-3-9H0v-3h5V3H0Z",
	"-": "M3 21h22v6H3Z",
	"0": CardGlyphs.DIGITS[0],
	"1": CardGlyphs.DIGITS[1],
	"2": CardGlyphs.DIGITS[2],
	"3": CardGlyphs.DIGITS[3],
	"4": CardGlyphs.DIGITS[4],
	"5": CardGlyphs.DIGITS[5],
	"6": CardGlyphs.DIGITS[6],
}
var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.seed = 198713
	DirAccess.make_dir_recursive_absolute("res://assets/cards")
	for i in NUMERALS.size():
		_make_card(i)
	for i in range(NUMERALS.size(), CARD_NAMES.size()):
		if not _make_creature(i):
			quit(1)
			return
	print("Generated six original plates and %d creature forms" % (CARD_NAMES.size() - NUMERALS.size()))
	quit()


func _make_creature(index: int) -> bool:
	var name_id: String = CARD_NAMES[index]
	var source := FileAccess.get_file_as_string("res://art/cards/%s.svg" % name_id)
	if source.is_empty():
		push_error("Missing engraving: art/cards/%s.svg" % name_id)
		return false
	var body_start := source.find(">") + 1
	var engraving := source.substr(body_start, source.rfind("</svg>") - body_start)
	var stats: Vector3i = CARD_STATS[name_id]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="1280" height="1856" viewBox="0 0 640 928">'
	svg += '<defs><radialGradient id="vellum" cx=".49" cy=".43" r=".7"><stop stop-color="#f0ddb4"/><stop offset=".65" stop-color="#e4ca94"/><stop offset=".88" stop-color="#c5a16b"/><stop offset="1" stop-color="#947044"/></radialGradient></defs>'
	svg += '<path d="M12 12 131 9 246 12 391 8 523 11 627 9 630 150 627 301 631 471 628 636 631 781 627 916 505 919 378 916 246 920 117 917 10 919 12 778 8 624 12 456 9 294 12 149Z" fill="url(#vellum)" stroke="#785332" stroke-width="2"/>'
	svg += _paper_grain(index)
	svg += _ritual_frame()
	# All rays and the faded wax aureole are behind the complete head silhouette.
	svg += '<circle cx="320" cy="435" r="172" fill="#985448" opacity=".32"/>'
	svg += '<g fill="none" stroke="#792921">'
	svg += '<circle cx="320" cy="435" r="178" stroke-width="1.5" opacity=".42"/><circle cx="320" cy="435" r="166" opacity=".3"/>'
	for ray in 60:
		svg += '<path d="M320 251v-%d" transform="rotate(%d 320 435)" stroke-width="%s" opacity=".45"/>' % [
			27 if ray % 5 == 0 else 14, ray * 6, "2" if ray % 5 == 0 else "1"]
	svg += '</g><g transform="translate(64 218)">%s</g>' % engraving
	svg += _creature_title(index)
	for drop in stats.x:
		var x := 320.0 + (float(drop) - float(stats.x - 1) * 0.5) * 40.0
		svg += '<g transform="translate(%.1f 180)">%s</g>' % [x, CardGlyphs.DROP]
	svg += '<path d="M67 750h184l69 10 69-10h184M67 755h158m190 0h158" fill="none" stroke="#5b3e29" stroke-width="1.6"/>'
	svg += _lettering(str(stats.y), Vector2(166, 775), 2.15)
	svg += _lettering(str(stats.z), Vector2(469, 775), 2.15)
	# Blade and heart stay as large isolated silhouettes, not labels or badges.
	svg += CardGlyphs.BLADE
	svg += CardGlyphs.HEART
	svg += _creature_seal(name_id)
	svg += '<path d="M85 893h159m152 0h159M272 893h27l21-7 21 7h27M313 893l7 7 7-7-7-7Z" fill="none" stroke="#6b4c32" stroke-width="1.5"/>'
	svg += '</svg>'
	FileAccess.open("res://assets/cards/%s.svg" % name_id, FileAccess.WRITE).store_string(svg)
	return true


func _paper_grain(index: int) -> String:
	var grain := RandomNumberGenerator.new()
	grain.seed = 41973 + index * 101
	var svg := '<g stroke="#795333" fill="#795333">'
	for fiber in 190:
		svg += '<path d="M%.1f %.1fl%.1f %.1f" opacity=".13" stroke-width=".8"/>' % [
			grain.randf_range(19, 621), grain.randf_range(20, 908),
			grain.randf_range(1, 6), grain.randf_range(-1, 1)]
	for stain in 46:
		var x := grain.randf_range(18, 53) if stain % 2 == 0 else grain.randf_range(587, 621)
		svg += '<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" opacity=".065" stroke="none"/>' % [
			x, grain.randf_range(20, 908), grain.randf_range(3, 12), grain.randf_range(5, 23)]
	svg += '</g><path d="M14 163l12 4-9 5M626 331l-13 8 15 4M12 672l15 5-16 5M628 857l-12-4" fill="none" stroke="#80613c" stroke-width="2" opacity=".4"/>'
	return svg


func _ritual_frame() -> String:
	var svg := '<g fill="none" stroke="#3b291e" stroke-linejoin="round">'
	svg += '<path d="M45 31H595l14 16v834l-15 17H46l-15-17V47Z" stroke-width="3"/><path d="M49 40h542l9 10v826l-10 13H50l-10-13V50Z" stroke-width="1"/>'
	svg += '<path d="M53 248V60h61M526 60h61v188M53 701v164h58M529 865h58V701" stroke-width="2"/>'
	svg += '<path d="M54 706V363q0-80 80-113M586 706V363q0-80-80-113" stroke-width="2.5"/><path d="M61 700V367q0-72 66-105M579 700V367q0-72-66-105" stroke-width="1" opacity=".6"/>'
	svg += '<path d="M134 250Q230 239 320 214Q410 239 506 250" stroke-width="1.5" opacity=".65"/>'
	svg += '</g>'
	for mirrored in [false, true]:
		svg += '<g transform="%s" fill="none" stroke="#5b3e29" stroke-width="1.6">' % (
			"translate(640 0) scale(-1 1)" if mirrored else "translate(0 0)")
		svg += '<path d="M54 149q9-22 0-44-11 13-4 25 3-13 14-17-1 19-10 36ZM54 98V72q23 0 31-12M63 77q16 4 23-7-17-3-23 7ZM54 85Q36 74 47 59q16 6 7 26Z"/>'
		svg += '<path d="M54 778q16 18 0 41-15-23 0-41Zm0 41v33q18 1 28 13M62 843q19-7 23 7-15 8-23-7Z"/>'
		svg += '<path d="M47 229l7-15 7 15-7 15ZM47 729l7-15 7 15-7 15Z" fill="#792921" stroke="none"/>'
		svg += '<path d="M46 504h16m-8-14v28M50 549l4-9 4 9-4 9Z" stroke-width="1"/>'
		svg += '</g>'
	# Small breaks in the plate stop the frame looking digitally pristine.
	svg += '<path d="M29 193h4m-4 3h4m565 423h4m-4 3h4M188 29v4m3-4v4M427 896v4" stroke="#ddc18d" stroke-width="2"/>'
	svg += '<path d="M291 49h18l11-10 11 10h18M307 54h26M316 49l4 4 4-4" fill="none" stroke="#792921" stroke-width="1.5"/>'
	return svg


func _creature_title(index: int) -> String:
	var id: String = CARD_NAMES[index]
	if ChapterCards.ENTRIES.has(id):
		var title: String = String(ChapterCards.ENTRIES[id].name).to_upper().replace("Ё", "Е")
		var words := title.split(" ", false, 1)
		if words.size() == 1:
			return _lettering(title, Vector2(320, 91), _title_scale(title, 1.15))
		return _title_pair(words[0], words[1], _title_scale(words[0], 1.0), _title_scale(words[1], 0.68))
	match CARD_NAMES[index]:
		"lost_soul":
			return _lettering("ЗАБЛУДШАЯ", Vector2(320, 71), 1.08) + _lettering("ДУША", Vector2(320, 143), 0.9)
		"possessed":
			return _lettering("ОДЕРЖИМЫЙ", Vector2(320, 99), 1.08)
		"bell_ringer":
			return _lettering("ЗВОНАРЬ", Vector2(320, 91), 1.35)
		"acolyte":
			return _lettering("ПОСЛУШНИК", Vector2(320, 91), 1.12)
		"grave_worm":
			return _title_pair("МОГИЛЬНЫЙ", "ЧЕРВЬ", 1.0, 0.72)
		"mourner":
			return _lettering("ПЛАКАЛЬЩИЦА", Vector2(320, 91), 0.96)
		"blind_monk":
			return _title_pair("СЛЕПОЙ", "МОНАХ", 1.0, 0.72)
		"executioner":
			return _lettering("ПАЛАЧ", Vector2(320, 88), 1.4)
		"stone_guardian":
			return _title_pair("КАМЕННЫЙ", "СТРАЖ", 1.0, 0.72)
		"confessor":
			return _title_pair("КРОВАВЫЙ", "ИСПОВЕДНИК", 0.96, 0.6)
		"faceless":
			return _lettering("БЕЗЛИКИЙ", Vector2(320, 91), 1.25)
		"dead_choir":
			return _title_pair("ХОР", "МЕРТВЕЦОВ", 1.08, 0.62)
		"fallen_saint":
			return _title_pair("ПАДШИЙ", "СВЯТОЙ", 0.92, 0.72)
		"ash_moth":
			return _title_pair("ПЕПЕЛЬНАЯ", "МОЛЬ", 1.0, 0.72)
		"carrion_crow":
			return _title_pair("ВОРОН-", "ПАДАЛЬЩИК", 1.0, 0.6)
		"bone_hound":
			return _title_pair("КОСТЯНАЯ", "ГОНЧАЯ", 1.0, 0.72)
		"thorn_martyr":
			return _title_pair("ТЕРНОВЫЙ", "МУЧЕНИК", 0.96, 0.72)
		"crypt_larva":
			return _title_pair("ЛИЧИНКА", "СКЛЕПА", 1.04, 0.72)
		"crypt_imago":
			return _title_pair("КРЫЛАТАЯ", "СКВЕРНА", 1.0, 0.72)
	return ""


func _title_scale(word: String, preferred: float) -> float:
	var width := -8.0
	for letter in word:
		width += _letter_advance(letter)
	return minf(preferred, 440.0 / maxf(1.0, width))


func _title_pair(upper: String, lower: String, upper_size: float, lower_size: float) -> String:
	return _lettering(upper, Vector2(320, 67), upper_size) + _lettering(lower, Vector2(320, 125), lower_size)


func _lettering(word: String, center_top: Vector2, size: float) -> String:
	var width := 0.0
	for letter in word:
		width += _letter_advance(letter)
	width -= 8.0
	var svg := '<g transform="translate(%.2f %.2f) scale(%.3f)" fill="#211913" fill-rule="evenodd">' % [
		center_top.x - width * size * 0.5, center_top.y, size]
	var x := 0.0
	for letter in word:
		if letter != " ":
			svg += '<path transform="translate(%.1f 0)" d="%s"/>' % [x, LETTERS[letter]]
		x += _letter_advance(letter)
	return svg + '</g>'


func _letter_advance(letter: String) -> float:
	match letter:
		" ":
			return 25.0
		"Ю":
			return 65.0
		"Ф":
			return 58.0
		"-":
			return 32.0
		"Щ":
			return 64.0
		"Ц":
			return 48.0
		"Ш":
			return 59.0
		"Ы":
			return 54.0
		"М":
			return 51.0
		"Ж":
			return 49.0
	return 44.0


func _bell_seal() -> String:
	return '<g transform="translate(320 822) rotate(-8)" fill="none" stroke="#792921" stroke-linecap="round" stroke-linejoin="round"><path d="M-54-9C-52-43-23-57 2-54c31-5 55 18 53 49 5 24-17 57-47 59-33 9-65-21-62-49Z" stroke-width="4"/><path d="M-47-25q20-33 54-22m33 15q25 40-12 70M-37 33q-18-17-13-37M-7 49l18-2" stroke-width="2.3"/><path d="M-10-21v-8q9-13 19 0v8M-27 21l8-12 3-27q15-9 30 0l5 27 9 12q-27 11-55 0ZM-4 30q5 14 11 0" stroke-width="4"/><path d="M3-20-4-7 6 0-2 11 2 22" stroke-width="3.5"/><path d="M-38-16l-8-3m80 1 9-4M-34 34l-7 6M33 31l6 7M-10-47l3 5M17 43l-3-5" stroke-width="2.5"/></g>'


func _creature_seal(name_id: String) -> String:
	name_id = CardTable.mechanic(name_id)
	var mark := ""
	if CardGlyphs.EXTRA_SEALS.has(name_id):
		mark = CardGlyphs.EXTRA_SEALS[name_id]
	match name_id:
		"bell_ringer":
			return _bell_seal()
		"grave_worm": # Decay: a skull split through the brow and teeth.
			mark = '<path d="M-25 8C-45-28-19-40 1-37 33-41 42-11 24 9l-7 3v19h-35V13ZM-15 19v13m10-13v13m10-13v13m10-13v13M1-36-6-21 4-12-5 2 3 12-1 30" stroke-width="4"/><path d="M-23-12q10-8 18 2-7 15-17 6Zm32 2q8-11 18-3l-3 10q-12 5-15-7ZM-3 3l-5 8H5Z" fill="#792921" stroke-width="2"/>'
		"mourner": # Sorrow: one heavy eyelid, three long tears.
			mark = '<path d="M-39-8Q-4-43 38-7 0 23-39-8ZM-33-14q34-30 65 0M-17 16v14m18-11v20m20-23v11" stroke-width="4"/><path d="M-16-9a15 15 0 1 0 30 0 15 15 0 1 0-30 0ZM-17 29q-9 12 0 13 9-1 0-13ZM1 37q-9 13 0 14 9-2 0-14ZM21 25q-8 11 0 12 8-1 0-12Z" fill="#792921" stroke-width="2"/>'
		"blind_monk": # Insight: an open eye enclosed by an angular triangle.
			mark = '<path d="M-44 32-1-43 45 32ZM-34 26-1-32 34 26M-27 4Q0-21 27 4 0 26-27 4Z" stroke-width="4"/><path d="M-6 4a6 9 0 1 0 12 0 6 9 0 1 0-12 0Z" fill="#792921" stroke-width="2"/><path d="M0-15v-7m-23 12-5-6m51 6 5-6M-14 40h29" stroke-width="2.5"/>'
		"confessor": # Atonement: a broad chalice beneath a suspended drop.
			mark = '<path d="M-28-9q28 10 56 0-1 31-24 34v13h18M-4 25v13h-18M-29-10q27-11 57 0M-22-3q3 19 17 21" stroke-width="4"/><path d="M0-44C-4-36-12-29-11-23c1 13 23 12 22 0C11-30 3-38 0-44Z" fill="#792921" stroke-width="2"/><path d="M-35-31l7 6m62-5-7 5M-31 45h61" stroke-width="2.5"/>'
		"dead_choir": # Choir: three unmistakable gaping mouths, no eyes.
			mark = '<path d="M-35-19q9-16 19 0l-2 20q-8 14-16-1ZM-8-31q9-15 19 0L9 5Q0 22-7 6ZM20-17q9-16 19 0L37 5q-8 14-16-1Z" stroke-width="4"/><path d="M-30-14v10m29-20V3m29-14v11M-32 21l-4 9m35-6v15m29-17 5 8M-15 43q16 8 30 0" stroke-width="2.5"/>'
		"fallen_saint": # Retribution: a full halo pierced by a descending blade.
			mark = '<path d="M-9-24C-44-35-48 18-12 26M11-24C46-28 45 19 12 26M-11-16C-31-25-35 12-13 17M13-16C35-22 32 12 14 17M-17-33l33 4M-16-37l-3 10m35-2 3-9" stroke-width="4"/><path d="M-4-29 8-28 10 24 3 42-5 25Z" fill="#792921" stroke-width="2"/><path d="M1-46v12M-34-31l-6-6m76 9 7-5M-38 29l-7 5m79-3 7 5" stroke-width="2.5"/>'
		"ash_moth", "crypt_imago": # Flight: two raised wings and an ascending shaft.
			mark = '<path d="M-7 20C-24 13-38-4-42-31-23-27-12-15-7-2M7 20C24 13 38-4 42-31 23-27 12-15 7-2M-34-16l17 11m-12 1 16 10m-9 1 13 9M34-16 17-5m12 1L13 6m9 1L9 16M0 32V-34m-9 10 9-11 9 11" stroke-width="4"/>'
		"carrion_crow": # Carrion feast: spread wings over a skull, rising through death.
			mark = '<path d="M-6 2C-21-2-34-12-43-31-22-31-10-19-6-8M6 2C21-2 34-12 43-31 22-31 10-19 6-8M-33-19l16 8m-9 1 15 7M33-19 17-11m9 1L11-3M0-11v-28m-7 8 7-9 7 9M-14 29C-32 4-8-4 2-1c21-3 31 16 13 30v11h-28Z" stroke-width="3.5"/><path d="M-13 10q5-6 10 0l-2 8-7-2ZM5 9q6-5 10 1l-2 7-7 1ZM0 19l-5 7h8Z" fill="#792921" stroke-width="2"/><path d="M-6 32v8m7-8v8m6-8v8" stroke-width="2.5"/>'
		"bone_hound": # Pursuit: a running paw following a sweeping arrow.
			mark = '<path d="M-24 31Q4 47 35 12m-13 1 14-3-1 14M-36 20l-7-2m10-8-7-2" stroke-width="4"/><path d="M-21 7q-2-14 7-18 7-4 13 6 14 4 14 15-1 11-14 7-9 5-16-1-8 1-4-9ZM-29-14q-6-15 2-18 9-2 12 11 1 9-8 10ZM-11-24q-2-15 6-16 10 0 10 14-2 10-10 10ZM11-18q1-14 9-12 10 3 3 16-6 9-12 2Z" fill="#792921" stroke-width="2"/>'
		"thorn_martyr": # Thorns: hooked branches enclosing a single wounded drop.
			mark = '<path d="M-29 29C-42 6-33-22-11-30 12-39 36-18 31 8q-2 19-25 27M-31 14q19-15 39-48M-17 33q27-10 45-36" stroke-width="4"/><path d="M-32-3-44-15-29-10ZM-21-25-22-41-12-30ZM6-31 20-44 15-27ZM30-13 43-20 33-4ZM25 20 38 29 18 27ZM-10 33-15 45 0 35ZM-25 25-41 31-31 16ZM-2-9C-4-1-11 5-9 12c2 11 20 11 20-1C10 5 4-2-2-9Z" fill="#792921" stroke-width="2"/>'
		"crypt_larva": # Pupation: a suspended, tightly wrapped chrysalis.
			mark = '<path d="M0-28v-15m-10 2 10-5 10 5M-18-26Q0-37 18-26c13 20 4 44-18 65-22-21-31-46-18-65ZM-19-18l35 13M-22-6 19 8M-19 7 11 20M-11 23 1 29M0-27-6-15 1-4" stroke-width="3.5"/>'
		"executioner": # Verdict: a broad execution axe above a wounded drop.
			mark = '<path d="M-14-38 14 38M-22-36l14-4M7 40l14-4" stroke-width="5"/><path d="M-10-28C8-43 26-35 37-23L31-4 14 4-1-2Z" fill="#792921" stroke-width="3"/><path d="M12-28q11-2 17 6M-27 13c-3 8-10 14-9 20 1 12 20 11 19 0-1-7-7-12-10-20Z" stroke-width="3"/><path d="M-39-5l7-1m-5 8 8-1" stroke-width="2.5"/>'
		"stone_guardian": # Watch: a crenellated shield with an open guarding eye.
			mark = '<path d="M-29-29h11v-10h11v10H7v-10h11v10h11V4Q27 26 0 41-27 26-29 4ZM-20-20v23q1 18 20 29M-21 0Q0-20 21 0 0 20-21 0Z" stroke-width="4"/><path d="M-5 0a5 8 0 1 0 10 0 5 8 0 1 0-10 0Z" fill="#792921" stroke-width="2"/><path d="M35-6h8m-86 0h8M0 22v5" stroke-width="2.5"/>'
	if mark.is_empty():
		return ""
	return '<g transform="translate(320 822) rotate(-6)" fill="none" stroke="#792921" stroke-linecap="round" stroke-linejoin="round"><path d="M-53-16C-46-47-18-56 8-52 39-52 59-24 53 9 52 40 26 55-4 53-32 59-61 30-53-16ZM-46-22q16-28 45-25m37 16q23 35 1 63M-37 33q-15-15-12-31M-17 48l19 2" stroke-width="2.5"/>' + mark + '</g>'


func _make_card(index: int) -> void:
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="320" height="464" viewBox="0 0 320 464">'
	svg += '<defs><radialGradient id="paper"><stop stop-color="#ead6a4"/><stop offset=".76" stop-color="#d6bc85"/><stop offset="1" stop-color="#a88651"/></radialGradient>'
	svg += '<pattern id="hatch" width="7" height="7" patternUnits="userSpaceOnUse"><path d="M0 7 7 0" stroke="#a4773c" stroke-width=".6" opacity=".45"/></pattern></defs>'
	svg += '<path d="M3 5 78 3 165 5 247 2 316 5 318 91 315 189 318 296 315 389 317 459 238 462 158 459 84 462 4 459 2 370 5 279 2 183Z" fill="url(#paper)"/>'
	# Sparse, deterministic fibers and worn flecks, not a photographic texture.
	for j in 145:
		var x := rng.randf_range(8.0, 312.0)
		var y := rng.randf_range(7.0, 457.0)
		svg += '<path d="M%.1f %.1f l%.1f %.1f" stroke="#75603e" stroke-width=".7" opacity=".13"/>' % [
			x, y, rng.randf_range(0.7, 3.2), rng.randf_range(-0.4, 0.4)]
	svg += '<rect x="14" y="16" width="292" height="432" rx="3" fill="none" stroke="#281b13" stroke-width="3"/>'
	svg += '<rect x="22" y="24" width="276" height="416" fill="none" stroke="#a4773c" stroke-width="1.5"/>'
	for corner in [Vector2(29, 31), Vector2(291, 31), Vector2(29, 433), Vector2(291, 433)]:
		svg += '<path d="M%f %f l5 -5 5 5 -5 5Z" fill="#681e19"/>' % [corner.x - 5, corner.y]
	svg += '<path d="M45 79 Q160 31 275 79 M45 385 Q160 432 275 385" fill="none" stroke="#281b13" stroke-width="2"/>'
	svg += '<path d="M43 91 Q160 43 277 91 M43 373 Q160 421 277 373" fill="none" stroke="#a4773c" stroke-width="1"/>'
	svg += _illustration(index)
	svg += '<g fill="#281b13" stroke="none">'
	# Hand-built Roman marks keep SVGs independent of installed fonts.
	var numeral: String = NUMERALS[index]
	var x := 160.0 - numeral.length() * 5.0
	for mark in numeral:
		if mark == "I":
			svg += '<path d="M%f 410 h3 v16 h-3Z"/>' % x
		elif mark == "V":
			svg += '<path d="M%f 410 h3 l4 12 4 -12 h3 l-6 16 h-2Z"/>' % x
		x += 10.0
	svg += '</g></svg>'
	FileAccess.open("res://assets/cards/%s.svg" % CARD_NAMES[index], FileAccess.WRITE).store_string(svg)


func _illustration(index: int) -> String:
	var art := ""
	match index:
		0: # A submerged bell, its sound engraved into the water.
			art = '<circle cx="160" cy="219" r="103" fill="#281b13"/>'
			art += '<circle cx="160" cy="219" r="94" fill="none" stroke="#a4773c" stroke-width="2"/>'
			art += '<path d="M149 147 v-13 q11 -14 22 0 v13 M130 159 Q160 139 190 159 L204 258 222 273 Q160 300 98 273 L116 258Z" fill="#d6bc85" stroke="#a4773c" stroke-width="4"/>'
			art += '<path d="M135 170 l-10 87 M148 166 l-4 93 M188 258 q-28 12 -56 0" fill="none" stroke="#281b13" stroke-width="3"/>'
			art += '<ellipse cx="160" cy="275" rx="52" ry="10" fill="#281b13"/><path d="M156 273 v23 q4 10 8 0 v-23" fill="#a4773c"/>'
			for y in [319, 331, 343]:
				art += '<path d="M62 %d q24 -9 48 0 t48 0 48 0 48 0" fill="none" stroke="#681e19" stroke-width="3"/>' % y
			art += '<path d="M160 106 v19 M94 130 l13 14 M226 130 l-13 14" stroke="#a4773c" stroke-width="3"/>'
		1: # Ash moth: broad graphic wings, tiny engraved eyes.
			art = '<circle cx="160" cy="218" r="94" fill="#681e19"/><circle cx="160" cy="218" r="84" fill="none" stroke="#d6bc85" stroke-width="1"/>'
			art += '<path d="M156 226 Q114 147 61 151 Q42 187 83 226 Q40 256 77 310 Q127 308 157 246 M164 226 Q206 147 259 151 Q278 187 237 226 Q280 256 243 310 Q193 308 163 246" fill="#281b13" stroke="#a4773c" stroke-width="3"/>'
			art += '<path d="M151 220 Q105 168 75 165 M169 220 Q215 168 245 165 M149 246 L87 294 M171 246 L233 294" stroke="#d6bc85" stroke-width="2" fill="none"/>'
			for x in [103, 217]:
				art += '<path d="M%d 208 q17 -24 34 0 q-17 24 -34 0" fill="#d6bc85"/>' % (x - 17)
				art += '<circle cx="%d" cy="208" r="7" fill="#681e19"/><circle cx="%d" cy="208" r="3" fill="#281b13"/>' % [x, x]
			art += '<path d="M156 207 Q147 188 137 185 M164 207 Q173 188 183 185" stroke="#281b13" stroke-width="3" fill="none"/>'
			art += '<path d="M160 199 Q148 227 160 275 Q172 227 160 199" fill="#a4773c"/>'
			art += '<path d="M126 120 l4 -13 4 13 -4 13Z M188 332 l4 -13 4 13 -4 13Z" fill="#281b13"/>'
		2: # A cut-out eye above an impossible well.
			art = '<path d="M160 105 265 231 160 360 55 231Z" fill="#281b13"/><path d="M160 118 254 231 160 347 66 231Z" fill="url(#hatch)" stroke="#a4773c" stroke-width="2"/>'
			art += '<path d="M77 213 Q160 132 243 213 Q160 287 77 213" fill="#d6bc85" stroke="#281b13" stroke-width="5"/>'
			art += '<circle cx="160" cy="213" r="36" fill="#681e19"/><circle cx="160" cy="213" r="24" fill="#281b13"/><path d="M157 191 h6 v44 h-6Z" fill="#ead6a4"/>'
			art += '<path d="M160 271 v25 M140 268 v14 M180 268 v14" stroke="#d6bc85" stroke-width="3"/>'
			art += '<ellipse cx="160" cy="310" rx="35" ry="11" fill="#d6bc85"/><ellipse cx="160" cy="312" rx="25" ry="6" fill="#281b13"/>'
			for x in [92, 126, 160, 194, 228]:
				art += '<path d="M%d 146 v-12" stroke="#281b13" stroke-width="2"/>' % x
		3: # A porcelain vessel split by a thorn, not a conventional chalice.
			art = '<path d="M58 123 h204 v232 H58Z" fill="#681e19"/><path d="M67 131 h186 v216 H67Z" fill="none" stroke="#a4773c" stroke-width="1"/>'
			art += '<path d="M128 150 h64 l-9 29 q-10 11 8 32 q38 60 15 96 q-46 27 -92 0 q-23 -36 15 -96 q18 -21 8 -32Z" fill="#ead6a4" stroke="#281b13" stroke-width="4"/>'
			art += '<ellipse cx="160" cy="150" rx="32" ry="7" fill="#281b13"/><path d="M165 177 l-12 33 16 26 -18 19 10 27 -8 30" fill="none" stroke="#681e19" stroke-width="3"/>'
			art += '<path d="M93 340 Q217 280 109 197 Q88 172 110 112 M116 321 l-24 -7 17 -8 M160 293 l24 -6 -11 -12 M167 254 l25 1 -11 -18 M129 215 l-25 8 8 -21 M102 161 l-23 -9 24 -5" fill="none" stroke="#281b13" stroke-width="5"/>'
			art += '<path d="M109 111 q-21 -15 -10 -32 q26 5 10 32" fill="#681e19" stroke="#281b13" stroke-width="2"/>'
			art += '<path d="M124 287 q-7 -26 9 -49 M135 301 l8 3" fill="none" stroke="#a4773c" stroke-width="3"/>'
		4: # Unequal keys interlock, with an eclipse above them.
			art = '<circle cx="160" cy="145" r="36" fill="#681e19"/><circle cx="173" cy="133" r="28" fill="#d6bc85"/>'
			art += '<path d="M69 356 247 178 M73 342 l14 14 M235 191 l17 17 M218 208 l18 18" stroke="#281b13" stroke-width="11" fill="none"/>'
			art += '<circle cx="91" cy="212" r="29" fill="none" stroke="#281b13" stroke-width="11"/><circle cx="91" cy="212" r="13" fill="none" stroke="#a4773c" stroke-width="2"/>'
			art += '<path d="M111 232 232 353 M210 331 l-18 17 M226 347 l-18 17 M112 231 l-8 9" stroke="#681e19" stroke-width="12" fill="none"/>'
			art += '<circle cx="236" cy="188" r="24" fill="none" stroke="#281b13" stroke-width="9"/>'
			art += '<path d="M123 245 155 277 M177 299 217 339" stroke="#a4773c" stroke-width="3"/>'
			art += '<path d="M53 274 h37 M230 274 h37 M160 346 v34" stroke="#a4773c" stroke-width="2"/>'
			art += '<path d="M160 227 l12 15 -12 15 -12 -15Z" fill="#281b13"/>'
		5: # A crescent over a stair disappearing inside an arched gate.
			art = '<path d="M77 353 V211 A83 83 0 0 1 243 211 V353Z" fill="#281b13" stroke="#a4773c" stroke-width="4"/>'
			art += '<path d="M93 350 V211 A67 67 0 0 1 227 211 V350" fill="none" stroke="#d6bc85" stroke-width="3"/>'
			art += '<path d="M112 350 V211 A48 48 0 0 1 208 211 V350" fill="none" stroke="#a4773c" stroke-width="2"/>'
			art += '<circle cx="163" cy="213" r="28" fill="#ead6a4"/><circle cx="176" cy="201" r="25" fill="#281b13"/>'
			art += '<path d="M112 350 h96 M121 334 h78 M130 319 h60 M138 305 h44 M145 292 h30 M151 280 h18 M156 269 h8" stroke="#d6bc85" stroke-width="4"/>'
			art += '<path d="M160 90 v20 M119 100 l7 17 M201 100 l-7 17 M77 121 l13 13 M243 121 l-13 13" stroke="#681e19" stroke-width="3"/>'
			art += '<path d="M64 366 h192 M64 372 h192" stroke="#681e19" stroke-width="3"/>'
	return art
