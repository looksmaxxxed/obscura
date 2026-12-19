extends SceneTree
## Reproducible original parchment card SVGs.

const CARD_NAMES := ["bell", "moth", "eye", "vessel", "keys", "gate"]
const NUMERALS := ["I", "II", "III", "IV", "V", "VI"]
var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.seed = 198713
	DirAccess.make_dir_recursive_absolute("res://assets/cards")
	for i in CARD_NAMES.size():
		_make_card(i)
	print("Generated six original parchment cards")
	quit()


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
