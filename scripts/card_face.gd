extends RefCounted

const CardTable := preload("res://scripts/card_table.gd")
const Glyphs := preload("res://scripts/card_glyphs.gd")
const SEAL_CARDS := {"colony": "sporeling", "armor": "rib_sentinel", "penance": "scourged"}
const ALTAR_MARK_RECT := Rect2i(456, 160, 48, 48)
const ALTAR_MARK := """
<g transform="translate(480 184) rotate(-5)" fill="none" stroke-linecap="round">
<circle r="22" stroke="#49351e" stroke-width="4"/>
<path d="M-13 0h26M0-14v28" stroke="#49351e" stroke-width="5"/>
<circle r="18" stroke="#b48b47" stroke-width="1.5"/>
<path d="M-11-1h22M-1-12v24" stroke="#d2af70" stroke-width="1.4"/>
</g>
"""
const HIGH_DIGITS := [
	"M0 0h37v6L16 48H8L29 8H7l-3 9H0Z",
	"M18-1C-2-1-5 18 8 23-8 31-1 50 18 49c22 0 25-20 10-26C43 14 36-2 18-1ZM18 3c13 0 13 17 0 17S5 3 18 3ZM18 27c15 0 15 18 0 18S3 27 18 27Z",
	"M7 47v-5c18 4 22-10 23-18C18 37-2 27 0 12 2 0 14-4 25 1c16 7 14 30 3 41-6 6-15 9-21 5ZM29 19C32 0 8-1 9 16c1 11 15 12 20 3Z",
]

static var _textures: Dictionary[String, Texture2D] = {}
static var _base_images: Dictionary[String, Image] = {}
static var _seals: Dictionary[String, Image] = {}
static var _digits: Dictionary[int, Texture2D] = {}


static func texture(id: String) -> Texture2D:
	var base := CardTable.base_id(id)
	var stats := CardTable.card_stats(id)
	var original := CardTable.card_stats(base)
	var power := stats.y
	var life := stats.z
	var price := stats.x
	var seals := CardTable.seals(id)
	var changed_seals := seals != CardTable.seals(base)
	var altar := int(CardTable._edits(id)[3])
	if stats == original and not changed_seals and altar == 0:
		return load("res://assets/cards/%s.svg" % base) as Texture2D
	# Identity is intentionally absent: identical faces share a bounded cache,
	# while the model and card metadata retain the individual copy's identity.
	var key := "%s:%d:%d:%d:%s:%d" % [base, power, life, price, ",".join(seals), altar]
	if _textures.has(key):
		return _textures[key]
	var image := _base_image(base).duplicate() as Image
	var ink := ""
	if power != original.y:
		ink += _plate(121, power)
	if life != original.z:
		ink += _plate(424, life)
	if price != original.x:
		ink += '<path d="M239 158h162v51H239Z" fill="#e4ca94"/>'
		for drop in price:
			ink += '<g transform="translate(%s 180)">%s</g>' % [
					320.0 + (drop - (price - 1) * 0.5) * 40.0, Glyphs.DROP]
	if changed_seals:
		ink += '<path d="M250 760h140v125H250Z" fill="#e4ca94"/>'
	if altar != 0:
		ink += ALTAR_MARK
	if not ink.is_empty():
		var overlay := Image.new()
		var error := overlay.load_svg_from_string(
				'<svg xmlns="http://www.w3.org/2000/svg" width="640" height="928">%s</svg>' % ink)
		if error != OK:
			push_error("Could not render card face: %s" % error_string(error))
			return load("res://assets/cards/%s.svg" % base) as Texture2D
		overlay.convert(Image.FORMAT_RGBA8)
		image.blend_rect(overlay, Rect2i(0, 0, 640, 928), Vector2i.ZERO)
	if changed_seals:
		for index in seals.size():
			var stamp := _seal(seals[index]).duplicate() as Image
			var rect := seal_rect(index, seals.size())
			stamp.resize(rect.size.x, rect.size.y, Image.INTERPOLATE_LANCZOS)
			image.blend_rect(stamp, Rect2i(Vector2i.ZERO, rect.size), rect.position)
	image.generate_mipmaps()
	var result := ImageTexture.create_from_image(image)
	if _textures.size() >= 32:
		_textures.erase(_textures.keys()[0])
	_textures[key] = result
	return result


static func seal_rect(index: int, count: int) -> Rect2i:
	return Rect2i(252 + index * 68, 788, 68, 68) if count > 1 else Rect2i(260, 762, 120, 120)


static func imprint_texture(seal: String = "") -> Texture2D:
	var image: Image
	if seal.is_empty():
		image = Image.new()
		var rect := ALTAR_MARK_RECT
		var error := image.load_svg_from_string(
			'<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="%d %d %d %d">%s</svg>' % [
				rect.size.x, rect.size.y, rect.position.x, rect.position.y,
				rect.size.x, rect.size.y, ALTAR_MARK])
		if error != OK:
			push_error("Could not render altar imprint: %s" % error_string(error))
			return null
	else:
		image = _seal(seal).duplicate() as Image
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func stat_plate(number: int) -> Texture2D:
	number = maxi(0, number)
	if _digits.has(number):
		return _digits[number]
	var image := Image.new()
	var error := image.load_svg_from_string(
			'<svg xmlns="http://www.w3.org/2000/svg" width="90" height="112" viewBox="0 770 90 112">%s</svg>' % _plate(0, number, false))
	if error != OK:
		push_error("Could not render stat numeral: %s" % error_string(error))
		return null
	image.generate_mipmaps()
	var result := ImageTexture.create_from_image(image)
	_digits[number] = result
	return result


static func _plate(x: int, number: int, altered: bool = true) -> String:
	var text := str(maxi(0, number))
	var size := minf(2.15, 88.0 / (text.length() * 40.0))
	var svg := '<path d="M%d 770h90v112h-90Z" fill="#e4ca94"/>' % x
	var left := x + 45.0 - (text.length() * 40.0 - 4.0) * size * 0.5
	for index in text.length():
		var digit := int(text[index])
		var path: String = Glyphs.DIGITS[digit] if digit < 7 else HIGH_DIGITS[digit - 7]
		svg += '<path transform="translate(%s %s) scale(%s)" fill="%s" fill-rule="evenodd" d="%s"/>' % [
				left + index * 40.0 * size, 826.0 - 24.0 * size, size,
				"#753b22" if altered else "#211913", path]
	if altered:
		svg += '<path d="M%s 885h48m-24-3 3 3-3 3-3-3Z" fill="none" stroke="#8c4f2e" stroke-width="1.8"/>' % (x + 21)
	return svg


static func _base_image(base: String) -> Image:
	if _base_images.has(base):
		return _base_images[base]
	var source := (load("res://assets/cards/%s.svg" % base) as Texture2D).get_image()
	if source.is_compressed():
		source.decompress()
	source.convert(Image.FORMAT_RGBA8)
	source.resize(640, 928, Image.INTERPOLATE_LANCZOS)
	if _base_images.size() >= 24:
		_base_images.erase(_base_images.keys()[0])
	_base_images[base] = source
	return source


static func _seal(seal: String) -> Image:
	if _seals.has(seal):
		return _seals[seal]
	var id: String = SEAL_CARDS.get(seal, seal)
	var stamp := _base_image(id).get_region(Rect2i(260, 762, 120, 120))
	# Transfer the existing red seal engraving, not the donor's vellum.
	for y in 120:
		for x in 120:
			var pixel := stamp.get_pixel(x, y)
			pixel.a = clampf((pixel.r - pixel.g * 1.5) * 8.0, 0.0, 1.0) \
					* (1.0 - smoothstep(0.65, 0.85, pixel.g / maxf(pixel.r, 0.001)))
			pixel.r = 0.475
			pixel.g = 0.161
			pixel.b = 0.129
			stamp.set_pixel(x, y, pixel)
	_seals[seal] = stamp
	return stamp
