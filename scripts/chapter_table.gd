extends Node3D

const Carving := preload("res://scripts/route_scenery.gd")
const TABLE_SURFACE := preload("res://shaders/chapter_table_surface.gdshader")
const Room := preload("res://scripts/chapter_room.gd")
const ForestTable := preload("res://scripts/chapter_nave_table.gd")
const CANDLES := [
	Vector3(-0.960, 0.780, 0.43),
	Vector3(0.857, 0.780, -0.31),
]
const STANDS := [0.233, 0.156]
const WAX_HEIGHTS := [0.185, 0.172]
const WAX_RADII := [0.040, 0.037]
const FINISHES := [
	["#554c35", "#252a1f", "#4b432e", "#373925", "#a18348", "#444c30", "#c3b38b", "#765735", "#68754a"],
	["#98998b", "#303735", "#6a685a", "#464b47", "#7d8175", "#454c49", "#c5bd9f", "#70614f", "#6c7464"],
	["#414640", "#181e1c", "#34362e", "#222824", "#bd9b50", "#3c473e", "#c7b380", "#7c3028", "#605c3b"],
]

var _model: Node
var _table_parts: Array[MeshInstance3D] = []
var _chapter := 0
var _ensembles: Dictionary = {}
var _surfaces: Dictionary = {}
var _metals: Dictionary = {}
var _room: Room


func setup(model: Node) -> void:
	if _model == model:
		return
	_model = model
	_chapter = 0
	if model is Node3D:
		global_transform = (model as Node3D).global_transform
	if _room == null:
		_room = Room.new()
		_room.name = "ChapterRoomDecor"
		add_child(_room)
	_table_parts.clear()
	for part in model.find_children("Table_*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		if mesh != null and not _is_restraint(String(mesh.name)):
			_table_parts.append(mesh)


func set_chapter(chapter: int) -> void:
	if _model == null:
		return
	var next := clampi(chapter, 1, 3)
	_room.set_chapter(next)
	if _chapter == next:
		return
	for ensemble: Node3D in _ensembles.values():
		ensemble.hide()
	if not _ensembles.has(next):
		_build_materials(next)
		var ensemble := Node3D.new()
		ensemble.name = "ChapterTable_%d" % next
		add_child(ensemble)
		_build_carvings(ensemble, next)
		_ensembles[next] = ensemble
	for part in _table_parts:
		var label := String(part.name)
		var material: Material
		if label.begins_with("Table_SevenCutPlanks") or label.begins_with("Table_BevelledRim"):
			material = _surfaces[next][0]
		elif label.begins_with("Table_Underframe") or label.begins_with("Table_RecessFloors") \
				or label.begins_with("Table_LaneBrass") or label.begins_with("Table_LaneEngraving") \
				or label.begins_with("Table_RecessInlay"):
			material = _surfaces[next][1]
		elif label.begins_with("Table_HandInkedFibres") or label.begins_with("Table_SplitGrain"):
			material = _metals[next][1]
		elif label.begins_with("Table_WaxSpills"):
			material = _metals[next][2]
		else:
			material = _metals[next][0]
		# Instance-only overrides: never edit shared glTF materials or background candles.
		part.material_override = material
	var current: Node3D = _ensembles[next]
	current.show()
	_chapter = next


static func _is_restraint(label: String) -> bool:
	for prefix in ["Table_IronAnchors", "Table_ForegroundChains", "Table_OpenShackles", "Table_ShacklePins"]:
		if label.begins_with(prefix):
			return true
	return false


func _build_materials(chapter: int) -> void:
	var surfaces: Array[ShaderMaterial] = []
	var tints := [Color("#463f2b"), Color("#74776b"), Color("#3d413b")]
	for role in 2:
		var material := ShaderMaterial.new()
		material.shader = TABLE_SURFACE
		material.set_shader_parameter("chapter", chapter)
		material.set_shader_parameter("tint", tints[chapter - 1])
		material.set_shader_parameter("shade", 1.0 if role == 0 else 0.94)
		material.set_shader_parameter("recessed", role == 1)
		surfaces.append(material)
	_surfaces[chapter] = surfaces
	var metal := _material(Color(FINISHES[chapter - 1][4]), 0.64, 0.70)
	var dark := _material(Color(FINISHES[chapter - 1][1]), 0.89, 0.18)
	var wax := _material(Color("#854438") if chapter == 3 else \
		Color(FINISHES[chapter - 1][6]), 0.95, 0.0)
	_metals[chapter] = [metal, dark, wax]


func _build_carvings(parent: Node3D, chapter: int) -> void:
	var s := Carving.new()
	# Z-up sculpt coordinates become Y-up chapel coordinates, without moving glTF.
	s.set_pose(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO))
	for index in FINISHES[chapter - 1].size():
		var material := _material(Color(FINISHES[chapter - 1][index]),
			0.62 if index == Carving.METAL else 0.91, 0.68 if index == Carving.METAL else 0.0)
		s.set_material(index, material)
	_border(s, chapter)
	if chapter == 1:
		ForestTable.build(parent)
	else:
		_field_frame(s, chapter)
		_slot_carvings(s, chapter)
		_still_lifes(s, chapter)
		_visible_offerings(s, chapter)
	for index in CANDLES.size():
		_candle(s, chapter, index)
	s.finish(parent, "CarvedTableAndLifeCandlesticks")


static func _material(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	material.vertex_color_use_as_albedo = true
	return material


func _border(s: Carving, chapter: int) -> void:
	# All new relief stays on the outer rails/corners, away from slots, deck seats,
	# the book, chain anchors and either instrument's original landing footprint.
	for side in [-1.0, 1.0]:
		var x: float = side * 1.255
		if chapter == 1:
			for line in 2:
				var path: Array[Vector3] = []
				for index in 33:
					var depth := -0.70 + index * 1.40 / 32.0
					path.append(Vector3(x + sin(index * 0.28 + line * 2.3) * 0.014,
						-depth, 0.784 + line * 0.003))
				s._tube(path, _radii(path.size(), 0.0040 - line * 0.0015),
					Carving.WOOD if line == 0 else Carving.MOSS, 7)
				for root in 5:
					var start: Vector3 = path[3 + root * 6]
					s._tube([start, start + Vector3(-side * 0.017, 0.024, -0.001),
						start + Vector3(-side * 0.032, 0.053, -0.003)],
						[0.0026, 0.0018, 0.0004], Carving.DARK, 6)
		elif chapter == 2:
			for index in 14:
				var depth := -0.68 + index * 0.103
				s._box(Vector3(x, -depth, 0.787), Vector3(0.046, 0.081, 0.015), Carving.BONE)
				s._box(Vector3(x, -depth, 0.796), Vector3(0.015, 0.050, 0.006), Carving.DARK)
				for sign in [-1.0, 1.0]:
					s._box(Vector3(x + sign * 0.027, -depth, 0.779),
						Vector3(0.012, 0.036, 0.030), Carving.METAL)
		else:
			for line in 2:
				var path: Array[Vector3] = []
				for index in 81:
					var t := index / 80.0
					path.append(Vector3(x + sin(t * TAU * 8 + line * PI) * 0.014,
						0.72 - t * 1.44, 0.785 + cos(t * TAU * 8 + line * PI) * 0.004))
				s._tube(path, _radii(path.size(), 0.003), Carving.METAL if line == 0 else Carving.RED)
			for index in 14:
				var y := 0.67 - index * 0.10
				s._tube([Vector3(x, y, 0.787), Vector3(x - side * 0.024, y - 0.019, 0.807),
					Vector3(x - side * 0.037, y - 0.029, 0.794)],
					[0.004, 0.002, 0.0007], Carving.DARK, 6)
		for depth in [-0.70, 0.70]:
			var center := Vector3(side * 1.13, -depth, 0.795)
			if chapter == 1:
				for root in 3:
					var at := center + Vector3((root - 1) * 0.020, 0.035, 0)
					s._tube([at, at + Vector3(side * 0.025, -0.022, 0.003),
						at + Vector3(side * 0.010, -0.065, 0)],
						[0.0036, 0.0025, 0.0007], Carving.MOSS, 6)
			elif chapter == 2:
				s._box(center, Vector3(0.12, 0.12, 0.016), Carving.BONE, PI * 0.25)
				for line in 3:
					s._box(center + Vector3(0, (line - 1) * 0.019, 0.009),
						Vector3(0.064 - line * 0.012, 0.005, 0.004), Carving.DARK)
			else:
				s._band(center, 0.055, 0.006, 0.004, Carving.METAL)
				for index in 5:
					var a := TAU * index / 5.0
					s._tube([center + Vector3(cos(a) * 0.055, sin(a) * 0.055, 0),
						center + Vector3(cos(a + 0.12) * 0.075, sin(a + 0.12) * 0.075, 0.012),
						center + Vector3(cos(a) * 0.080, sin(a) * 0.080, 0.003)],
						[0.0025, 0.002, 0.0005], Carving.METAL)


func _field_frame(s: Carving, chapter: int) -> void:
	# Fine relief inside the empty seam between the two rows, never over a card.
	# Existing socket lips remain the frame; no bright enclosing UI rectangle.
	if chapter == 2:
		for side in [-1.0, 1.0]:
			for index in 3:
				var x: float = side * (0.115 + index * 0.15)
				s._box(Vector3(x, 0, 0.781), Vector3(0.108, 0.0028, 0.001), Carving.BONE)
				s._box(Vector3(x, 0, 0.7816), Vector3(0.063, 0.001, 0.0006), Carving.DARK)
	else:
		for side in [-1.0, 1.0]:
			var path: Array[Vector3] = []
			for index in 37:
				var x: float = side * (0.043 + index * 0.013)
				path.append(Vector3(x, sin(index * 0.50) * 0.003, 0.781))
			s._tube(path, _radii(path.size(), 0.0008), Carving.METAL, 5)
			for thorn in 4:
				var x: float = side * (0.12 + thorn * 0.11)
				s._tube([Vector3(x, 0, 0.781), Vector3(x + side * 0.010, -0.010, 0.7816),
					Vector3(x + side * 0.020, -0.014, 0.781)],
					[0.0009, 0.0006, 0.0002], Carving.METAL, 5)


func _etch(s: Carving, center: Vector3, points: Array[Vector2],
		material: int = Carving.BONE, width: float = 0.00085) -> void:
	var path: Array[Vector3] = []
	for point in points:
		path.append(center + Vector3(point.x * 0.086, point.y * 0.118, 0))
	s._tube(path, _radii(path.size(), width), material, 5, 0.74)


func _slot_carvings(s: Carving, chapter: int) -> void:
	# All embossing is below 0.776 m, the existing card support plane.
	# It belongs to the socket floor, not a clickable object or floating overlay.
	for lane in 4:
		for row in 2:
			var center := Vector3((lane - 1.5) * 0.26, 0.18 - row * 0.36, 0.7746)
			for side in [-1.0, 1.0]:
				var border: Array[Vector2] = []
				for step in 25:
					var y := -1.20 + step * 0.10
					var x: float = side * (1.21 - pow(absf(y) / 1.20, 6.0) * 0.13)
					border.append(Vector2(x + sin(step * 0.8 + lane) * 0.008, y))
				_etch(s, center, border, Carving.STONE, 0.0010)
				for end in [-1.0, 1.0]:
					_etch(s, center, [Vector2(side * 1.05, end * 1.20),
						Vector2(side * 0.77, end * 1.12), Vector2(side * 0.48, end * 1.20),
						Vector2(0, end * 1.24)], Carving.STONE, 0.0008)
					for leaf in 3:
						var x: float = side * (0.82 - leaf * 0.18)
						_inlay(s, center, [Vector2(x, end * 1.18),
							Vector2(x + side * 0.06, end * 1.02),
							Vector2(x + side * 0.20, end * 1.13)], Carving.STONE, 0.0001, 0.70)
			_slot_fill(s, chapter, center, lane)


func _inlay(s: Carving, center: Vector3, outline: Array[Vector2], material: int,
		lift: float = 0.0, tone: float = 0.82) -> void:
	# Convex, broad matte cuts occupy planes, never lift the card support surface.
	var middle := Vector2.ZERO
	var area := 0.0
	for index in outline.size():
		var point := outline[index]
		middle += point / float(outline.size())
		area += point.cross(outline[(index + 1) % outline.size()])
	var hub := center + Vector3(middle.x * 0.086, middle.y * 0.118, lift)
	for index in outline.size():
		var a := outline[index]
		var b := outline[(index + 1) % outline.size()]
		if area < 0:
			a = outline[(index + 1) % outline.size()]
			b = outline[index]
		s._tri(hub, center + Vector3(a.x * 0.086, a.y * 0.118, lift),
			center + Vector3(b.x * 0.086, b.y * 0.118, lift), material, tone)


func _slot_fill(s: Carving, chapter: int, center: Vector3, lane: int) -> void:
	if chapter == 2:
		_inlay(s, center, [Vector2(-0.75, -0.98), Vector2(0.75, -0.98),
			Vector2(0.85, 0.43), Vector2(0.43, 1.03), Vector2(-0.43, 1.03),
			Vector2(-0.85, 0.43)], Carving.SOIL, 0.0001, 0.86)
		var skull: Array[Vector2] = []
		for index in 12:
			var a := TAU * index / 12.0
			skull.append(Vector2(cos(a) * 0.56, 0.28 + sin(a) * 0.53))
		_inlay(s, center, skull, Carving.STONE, 0.0003, 0.85)
		_inlay(s, center, [Vector2(-0.34, -0.36), Vector2(0.34, -0.36),
			Vector2(0.43, 0.05), Vector2(-0.43, 0.05)], Carving.STONE, 0.0003, 0.79)
		for side in [-1.0, 1.0]:
			_inlay(s, center, [Vector2(side * 0.08, 0.23), Vector2(side * 0.24, 0.42),
				Vector2(side * 0.42, 0.22), Vector2(side * 0.18, 0.08)], Carving.DARK, 0.00045)
			for rib in 3:
				var y := -0.48 - rib * 0.16
				_inlay(s, center, [Vector2(side * 0.07, y), Vector2(side * 0.56, y + 0.12),
					Vector2(side * 0.63, y + 0.02), Vector2(side * 0.08, y - 0.08)],
					Carving.STONE, 0.0003, 0.76)
		_inlay(s, center, [Vector2(-0.08, -0.03), Vector2(0.08, -0.03),
			Vector2(0, 0.18)], Carving.DARK, 0.00045)
		for tooth in 4:
			var x := -0.24 + tooth * 0.16
			_inlay(s, center, [Vector2(x - 0.023, -0.32), Vector2(x + 0.023, -0.32),
				Vector2(x + 0.023, -0.15), Vector2(x - 0.023, -0.15)], Carving.DARK, 0.00045)
	else:
		_inlay(s, center, [Vector2(0, -1.02), Vector2(0.59, -0.34),
			Vector2(0.52, 0.52), Vector2(0, 1.06), Vector2(-0.52, 0.52),
			Vector2(-0.59, -0.34)], Carving.SOIL, 0.0001, 0.82)
		_inlay(s, center, [Vector2(0, -0.84), Vector2(0.34, -0.32),
			Vector2(0.30, 0.43), Vector2(0, 0.85), Vector2(-0.30, 0.43),
			Vector2(-0.34, -0.32)], Carving.STONE, 0.0003, 0.77)
		_inlay(s, center, [Vector2(0, -0.64), Vector2(0.15, -0.12),
			Vector2(0.02, 0.55), Vector2(-0.17, -0.05)], Carving.RED, 0.00045)
		for side in [-1.0, 1.0]:
			for thorn in 6:
				var y := -0.85 + thorn * 0.29
				var x: float = side * (0.69 + sin(thorn * 1.2 + lane) * 0.055)
				_inlay(s, center, [Vector2(x - 0.04, y - 0.05), Vector2(x + 0.04, y - 0.05),
					Vector2(x + 0.04, y + 0.32), Vector2(x - 0.04, y + 0.32)],
					Carving.MOSS, 0.0002, 0.85)
				_inlay(s, center, [Vector2(x, y), Vector2(x + side * 0.23, y + 0.21),
					Vector2(x, y + 0.12)], Carving.STONE, 0.0004, 0.76)


func _still_lifes(s: Carving, chapter: int) -> void:
	# Leave the whole moving scroll corridor |X| < 0.64 clear of raised objects,
	# plus the book, decks, resting/arriving instruments, hands and shackles.
	var places: Array[Vector2] = [Vector2(-1.135, -0.49), Vector2(-1.16, 0.13),
		Vector2(1.13, -0.13), Vector2(-0.79, -0.70), Vector2(0.79, -0.70)]
	for index in places.size():
		var at := Vector3(places[index].x, -places[index].y, 0.781)
		if chapter == 2:
			# Bone drawers, a key bunch and wax form one keeper's work area.
			var shelf := at + Vector3(-0.032, 0.031, 0.003)
			if index % 3 == 0:
				s._box(shelf + Vector3(0, 0, 0.024), Vector3(0.115, 0.057, 0.047), Carving.DARK)
			for skull in (3 if index % 3 == 0 else 0):
				var head := shelf + Vector3((skull - 1) * 0.034, -0.029, 0.030)
				s._skull(head, 0.082)
				s._box(head + Vector3(0, 0.009, -0.018), Vector3(0.032, 0.030, 0.004), Carving.BONE)
			for key in (3 if index % 3 != 0 else 1):
				var base := at + Vector3(-0.035 + key * 0.031, -0.040 + key * 0.013, 0.004)
				s._band(base, 0.012, 0.003, 0.003, Carving.METAL, 12)
				var end := base + Vector3(0.047, -0.023 - key * 0.008, 0)
				s._tube([base + Vector3(0.010, -0.003, 0), end], [0.0027, 0.0022], Carving.METAL, 6)
				for tooth in 2:
					s._box(end + Vector3(-tooth * 0.008, -0.006, 0.001),
						Vector3(0.004, 0.015, 0.003), Carving.METAL, -0.3)
			for bone in (5 if index % 3 == 1 else 2):
				var a := at + Vector3(0.048, 0.004 + bone * 0.022, 0.006)
				var b := a + Vector3(0.045 - bone * 0.006, 0.015, 0.005)
				s._tube([a, b], [0.0035, 0.0028], Carving.BONE, 6)
				s._ellipsoid(a, Vector3(0.005, 0.004, 0.005), Carving.BONE, 6)
			_wax(s, at + Vector3(0.073, 0.048, 0.001), false, index)
		else:
			if index % 3 != 1:
				_cloth_scrap(s, at + Vector3(-0.009, 0.008, 0.001), index)
			for branch in (5 if index % 3 == 1 else 2):
				var a := at + Vector3(-0.095, -0.048 + branch * 0.030, 0.005)
				var b := at + Vector3(0.095, 0.035 + branch * 0.017, 0.009)
				var elbow := a.lerp(b, 0.55) + Vector3(0, -0.011, 0.014)
				s._tube([a, elbow, b], [0.004, 0.003, 0.001], Carving.DARK, 6)
				for thorn in 4:
					var foot := a.lerp(elbow, 0.24 + thorn * 0.22)
					s._tube([foot, foot + Vector3(0.009, 0.008, 0.020),
						foot + Vector3(0.016, 0.010, 0.010)], [0.002, 0.0013, 0.0002], Carving.DARK, 5)
			if index % 3 == 0:
				var relic := at + Vector3(0.035, 0.019, 0.017)
				s._box(relic, Vector3(0.052, 0.034, 0.025), Carving.METAL, 0.18)
				s._box(relic + Vector3(0, 0, 0.013), Vector3(0.039, 0.023, 0.002), Carving.DARK, 0.18)
				s._tube([relic + Vector3(-0.013, 0, 0.016), relic + Vector3(0.013, 0, 0.016)],
					[0.0026, 0.0022], Carving.BONE, 6)
			_wax(s, at + Vector3(-0.044, -0.045, 0.001), true, index)


func _visible_offerings(s: Carving, chapter: int) -> void:
	# Front strips are BETWEEN the socket lips and iron plates, not under them.
	# The right strip also leaves the closed book's rotated footprint clear.
	var left := Vector3(-0.66, -0.420, 0.781)
	var right := Vector3(0.568, -0.420, 0.781)
	var far := Vector3(0.02, 0.735, 0.781)
	var candle := Vector3(0.65, 0.38, 0.781)
	if chapter == 2:
		s._box(left, Vector3(0.170, 0.066, 0.003), Carving.DARK, -0.09)
		for bone in 4:
			var a := left + Vector3(-0.067, -0.020 + bone * 0.015, 0.005)
			var b := a + Vector3(0.112 - bone * 0.009, 0.010, 0.002)
			s._tube([a, b], [0.0045, 0.0037], Carving.BONE, 7)
			s._ellipsoid(a, Vector3(0.007, 0.006, 0.005), Carving.BONE, 7)
			s._ellipsoid(b, Vector3(0.006, 0.005, 0.004), Carving.BONE, 7)
		for key in 2:
			var base := right + Vector3((key - 0.5) * 0.024, 0.040, 0.004)
			s._band(base, 0.012, 0.003, 0.002, Carving.METAL, 12)
			s._box(base - Vector3(0, 0.048, 0), Vector3(0.004, 0.075, 0.003), Carving.METAL)
			s._box(base - Vector3(-0.006, 0.076, 0), Vector3(0.016, 0.007, 0.003), Carving.BONE)
		_inlay(s, far, [Vector2(-1.36, -0.27), Vector2(1.35, -0.27),
			Vector2(1.20, 0.29), Vector2(-1.25, 0.33)], Carving.BONE, 0.001, 0.90)
		for carving in 5:
			s._box(far + Vector3(-0.087 + carving * 0.044, 0, 0.003),
				Vector3(0.020, 0.040, 0.001), Carving.DARK, (carving - 2) * 0.15)
		s._mound(candle, Vector3(0.046, 0.033, 0.005), Carving.BONE, 61)
		s._box(candle + Vector3(0.012, 0.003, 0.005), Vector3(0.030, 0.004, 0.001), Carving.METAL, 0.5)
	else:
		_cloth_scrap(s, left, 3)
		_wax(s, left + Vector3(0.052, -0.014, 0.001), true, 53)
		s._box(right, Vector3(0.043, 0.111, 0.004), Carving.DARK, -0.06)
		s._box(right + Vector3(0, 0, 0.003), Vector3(0.031, 0.097, 0.001), Carving.BONE, -0.06)
		s._box(right + Vector3(0.001, 0, 0.004), Vector3(0.012, 0.074, 0.001), Carving.RED, -0.06)
		_inlay(s, far, [Vector2(-1.35, -0.33), Vector2(1.42, -0.16),
			Vector2(1.24, 0.31), Vector2(-1.43, 0.21)], Carving.BONE, 0.001, 0.82)
		_inlay(s, far, [Vector2(-1.18, -0.24), Vector2(1.31, -0.12),
			Vector2(1.16, 0.23), Vector2(-1.25, 0.15)], Carving.RED, 0.002, 0.88)
		for stitch in 5:
			s._box(far + Vector3(-0.082 + stitch * 0.043, 0, 0.003),
				Vector3(0.006, 0.038, 0.001), Carving.BONE, 0.35)
		s._mound(candle, Vector3(0.043, 0.030, 0.002), Carving.BONE, 44)
		s._mound(candle + Vector3(0.007, 0.002, 0.002), Vector3(0.020, 0.019, 0.003), Carving.RED, 22)
		s._band(candle + Vector3(0.007, 0.002, 0.004), 0.014, 0.0025, 0.001, Carving.METAL, 12)


func _cloth_scrap(s: Carving, at: Vector3, variant: int) -> void:
	for strip in 7:
		var x := -0.087 + strip * 0.024
		var lift := 0.001 + sin(strip * 1.6 + variant) * 0.0008
		var left := at + Vector3(x, -0.018 - (strip % 3) * 0.005, lift)
		var right := at + Vector3(x + 0.025, -0.018 - ((strip + 1) % 3) * 0.005, lift)
		s._quad(left, right, right + Vector3(0, 0.059, 0.001),
			left + Vector3(0, 0.062, 0.001), Carving.RED, 0.76 + strip % 2 * 0.08)
		for stitch in 4:
			var y := stitch * 0.008 - 0.010
			s._tube([at + Vector3(x, y, lift + 0.0016), at + Vector3(x + 0.024, y, lift + 0.0016)],
				[0.00065, 0.00065], Carving.METAL, 4)
		s._tube([at + Vector3(x + 0.006, -0.010, lift + 0.002), at + Vector3(x + 0.017, 0.018, lift + 0.002),
			at + Vector3(x + 0.025, 0.003, lift + 0.002)], [0.0008, 0.0008, 0.0006], Carving.METAL, 5)


func _wax(s: Carving, at: Vector3, red: bool, variant: int) -> void:
	var material := Carving.RED if red else Carving.BONE
	s._mound(at, Vector3(0.029, 0.022, 0.006), material, variant)
	if red:
		s._band(at + Vector3(0, 0, 0.005), 0.017, 0.003, 0.001, Carving.METAL, 12)
		s._box(at + Vector3(0, 0, 0.006), Vector3(0.016, 0.003, 0.001), Carving.DARK, 0.4)
	else:
		s._tube([at + Vector3(0, 0, 0.003), at + Vector3(0, 0, 0.037)],
			[0.011, 0.009], material, 9)
		for drip in 4:
			var a := drip * TAU / 4.0
			var offset := Vector3(cos(a) * 0.010, sin(a) * 0.010, 0)
			s._tube([at + offset + Vector3(0, 0, 0.034), at + offset + Vector3(0, 0, 0.012)],
				[0.002, 0.003], material, 5)


func _candle(s: Carving, chapter: int, index: int) -> void:
	var location: Vector3 = CANDLES[index]
	var base := Vector3(location.x, -location.z, location.y)
	var stand: float = STANDS[index]
	var radius: float = WAX_RADII[index]
	var height: float = WAX_HEIGHTS[index]
	var wax_base := base + Vector3(0, 0, stand)
	if chapter == 1:
		s._band(base + Vector3(0, 0, 0.017), 0.085, 0.012, 0.020, Carving.WOOD, 12)
		for arm in 5:
			var a := TAU * arm / 5.0
			s._tube([base + Vector3(cos(a) * 0.089, sin(a) * 0.089, 0.012),
				base + Vector3(cos(a + 0.20) * 0.042, sin(a + 0.20) * 0.042, stand * 0.52),
				wax_base + Vector3(cos(a) * 0.059, sin(a) * 0.059, -0.012)],
				[0.010, 0.006, 0.004], Carving.WOOD)
			var tie := base + Vector3(cos(a) * 0.057, sin(a) * 0.057, stand * 0.68)
			s._tube([tie, tie + Vector3(cos(a) * 0.009, sin(a) * 0.009, -0.042)],
				[0.0040, 0.0023], Carving.BONE, 7)
			s._ellipsoid(base + Vector3(cos(a) * 0.069, sin(a) * 0.069, 0.028),
				Vector3(0.018, 0.012, 0.008), Carving.MOSS, 8)
		s._band(wax_base - Vector3(0, 0, 0.018), 0.065, 0.009, 0.017, Carving.BONE, 12)
		for tie in 2:
			s._band(wax_base - Vector3(0, 0, 0.030 + tie * 0.009),
				0.057, 0.002, 0.002, Carving.WOOD, 16)
	elif chapter == 2:
		s._box(base + Vector3(0, 0, 0.015), Vector3(0.19, 0.17, 0.030), Carving.DARK)
		for side in [-1.0, 1.0]:
			s._tube([base + Vector3(side * 0.065, -0.016, 0.029),
				base + Vector3(side * 0.039, -0.016, stand * 0.56),
				wax_base + Vector3(side * 0.057, -0.016, -0.010)],
				[0.013, 0.008, 0.014], Carving.BONE)
		s._band(wax_base - Vector3(0, 0, 0.020), 0.067, 0.016, 0.020, Carving.DARK, 8)
		for pin in 8:
			var a := TAU * pin / 8.0
			s._tube([wax_base + Vector3(cos(a) * 0.063, sin(a) * 0.063, -0.017),
				wax_base + Vector3(cos(a) * 0.063, sin(a) * 0.063, 0.020)],
				[0.006, 0.005], Carving.BONE)
	else:
		s._box(base + Vector3(0, 0, 0.016), Vector3(0.19, 0.19, 0.032), Carving.DARK, PI * 0.25)
		s._band(base + Vector3(0, 0, 0.024), 0.096, 0.007, 0.011, Carving.METAL, 8)
		for arm in 6:
			var a := TAU * arm / 6.0
			s._tube([base + Vector3(cos(a) * 0.074, sin(a) * 0.074, 0.031),
				base + Vector3(cos(a + 0.15) * 0.033, sin(a + 0.15) * 0.033, stand * 0.55),
				wax_base + Vector3(cos(a) * 0.067, sin(a) * 0.067, 0.002),
				wax_base + Vector3(cos(a - 0.10) * 0.052, sin(a - 0.10) * 0.052, 0.044)],
				[0.007, 0.005, 0.004, 0.0009], Carving.METAL)
	# Opaque sleeves affect ONLY these two life candles, never Candles_* batches.
	var wax := Carving.RED if chapter == 3 else Carving.BONE
	s._tube([wax_base + Vector3(0, 0, 0.009), wax_base + Vector3(0, 0, height - 0.020)],
		[radius + 0.004, radius + 0.003], wax, 16)
	for drip in 7:
		var a := TAU * drip / 7.0 + index * 0.3
		var offset := Vector3(cos(a), sin(a), 0) * (radius + 0.005)
		s._tube([wax_base + offset + Vector3(0, 0, height - 0.022),
			wax_base + offset + Vector3(0, 0, height * (0.20 + drip % 3 * 0.17))],
			[0.0024, 0.0034], wax, 6)


static func _radii(count: int, radius: float) -> Array[float]:
	var values: Array[float] = []
	values.resize(count)
	values.fill(radius)
	return values
