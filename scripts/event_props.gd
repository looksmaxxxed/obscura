extends Node3D

const Style := preload("res://scripts/chapter_style.gd")
const TableTravel := preload("res://scripts/card_table_view.gd")
const SURFACE := preload("res://shaders/event_surface.gdshader")
const MANUSCRIPT := preload("res://shaders/event_manuscript.gdshader")
const MANUSCRIPT_ART := [preload("res://assets/book/confession_thorns.svg"),
	preload("res://assets/book/confession_candle.svg"), preload("res://assets/book/confession_seal.svg")]
const VOW_STROKE := preload("res://assets/book/confession_vow.svg")
const QUILL_STROKE := preload("res://assets/book/confession_hover.svg")
const PAGE_SIZE := Vector2(0.327, 0.346)
const CONDITION_SIZE := Vector2(0.298, 0.095)
const LAYER := 1 << 7
const BOOK_ANGLE := PI + 0.17
const BOWL_SIZE := 0.62
const BOWL_RIM_HEIGHT := 0.186
const BOWL_RELIEF_BED := 0.178
const BOWL_RELIEF_RADIUS := 0.0028
const BOWL_INNER_PROFILE := [Vector2(0.134, 0.178), Vector2(0.130, 0.156),
	Vector2(0.116, 0.134), Vector2(0.090, 0.117), Vector2(0.052, 0.109), Vector2(0, 0.109)]
const CHEST_SIZE := 0.82
const CHEST_CENTER_Z := -0.135

var kind := ""
var chapter := 1
var stamp: Node3D
var lid: Node3D
var cover: Node3D
var pages: Node3D
var glow: StandardMaterial3D
var flame_light: OmniLight3D
var flames: Array[MeshInstance3D] = []
var channels: Array[MeshInstance3D] = []
var instruments: Array[Node3D] = []
var condition_pages: Array[Node3D] = []
var manuscript: Array[MeshInstance3D] = []
var _body: Node3D
var _book_root: Node3D
var _chest_root: Node3D
var _fold_threads: MeshInstance3D
var _fold_open := -1.0
var _stamp_home := Transform3D.IDENTITY
var _stone: ShaderMaterial
var _metal: ShaderMaterial
var _dark: ShaderMaterial
var _bone: ShaderMaterial
var _wood: ShaderMaterial
var _wax: ShaderMaterial
var _ink: ShaderMaterial
var _paper: ShaderMaterial
var _embers: StandardMaterial3D
var _theme: Dictionary


func setup(event_kind: String, local_chapter: int) -> void:
	kind = event_kind
	chapter = local_chapter
	_theme = Style.palette(chapter)
	_stone = surface([Color("#293126"), Color("#414641"), Color("#352929")][chapter - 1],
		_theme.bone, 0.0, 0.9, 97.0)
	_metal = surface(_theme.metal.darkened(0.16), _theme.metal.lightened(0.23), 0.76, 0.48, 180.0)
	_dark = surface(_theme.dark_metal.darkened(0.3), _theme.dark_metal, 0.65, 0.7, 130.0)
	_bone = surface(_theme.bone.darkened(0.25), _theme.bone, 0.05, 0.78, 105.0)
	_wood = surface([Color("#292417"), Color("#202423"), Color("#36201b")][chapter - 1],
		[Color("#62503a"), Color("#4b5048"), Color("#71513a")][chapter - 1], 0.0, 0.8, 145.0, 1.0)
	_wax = surface([Color("#9a652e"), Color("#6a4e42"), Color("#8d302a")][chapter - 1],
		_theme.metal, 0.02, 0.55, 75.0)
	_ink = surface(Color("#171813"), _theme.dark_metal, 0.12, 0.95, 98.0)
	_paper = surface(_theme.paper.darkened(0.1), _theme.paper, 0.0, 0.95, 250.0)
	glow = StandardMaterial3D.new()
	glow.albedo_color = _theme.metal
	glow.emission_enabled = true
	glow.emission = [Color("#ffb54f"), Color("#93c1b6"), Color("#fb7050")][chapter - 1]
	glow.emission_energy_multiplier = 0.0
	glow.roughness = 0.62
	match kind:
		"altar":
			_altar()
		"sacrifice":
			_bowl()
		"ritual":
			_ritual()
		"confession":
			_book()
		"treasury":
			_chest()
	_lights()


func surface(color: Color, worn: Color, metallic: float, rough: float,
		scale_value: float, timber: float = 0.0) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SURFACE
	material.set_shader_parameter("pigment", color)
	material.set_shader_parameter("wear", worn)
	material.set_shader_parameter("metalness", metallic)
	material.set_shader_parameter("roughness", rough)
	material.set_shader_parameter("grain", scale_value)
	material.set_shader_parameter("timber", timber)
	return material


func _instrument(label: String, at: Vector3, contact: String) -> Node3D:
	var node := Node3D.new()
	node.name = label
	node.position = at
	node.set_meta("contact", contact)
	add_child(node)
	instruments.append(node)
	_body = node
	return node


func _altar() -> void:
	_instrument("AltarSlab", Vector3(0, -0.0665, 0), "scale")
	bevel(self, Vector3(0, 0.094, -0.29), Vector3(0.69, 0.055, 0.36), _stone)
	bevel(self, Vector3(0, 0.127, -0.29), Vector3(0.65, 0.02, 0.33), _metal)
	bevel(self, Vector3(0, 0.141, -0.29), Vector3(0.62, 0.012, 0.30), _stone)
	for mark in 13:
		var x := -0.29 + mark * 0.048
		box(self, Vector3(x, 0.1485, -0.45), Vector3(0.003, 0.003, 0.014), _metal)
	_instrument("Brand", Vector3(0.46, 0, -0.29), "bell")
	stamp = Node3D.new()
	stamp.name = "BrandingIron"
	_stamp_home = Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0, 0.038, 0))
	stamp.transform = _stamp_home
	_body.add_child(stamp)
	cylinder(stamp, Vector3(0, 0.012, 0), 0.038, 0.024, _dark)
	ring(stamp, Vector3(0, 0.001, 0), 0.027, 0.003, glow)
	box(stamp, Vector3(0, -0.001, 0), Vector3(0.036, 0.003, 0.004), glow)
	box(stamp, Vector3(0, -0.001, 0), Vector3(0.004, 0.003, 0.036), glow)
	cylinder(stamp, Vector3(0, 0.053, 0), 0.007, 0.065, _metal)
	cylinder(stamp, Vector3(0, 0.09, 0), 0.021, 0.035, _wood)
	ring(stamp, Vector3(0, 0.11, 0), 0.017, 0.003, _metal)


func _bowl() -> void:
	var bowl := _instrument("SacrificialBowl",
		Vector3(0, -0.071 * BOWL_SIZE, -0.285 * (1.0 - BOWL_SIZE)), "scale")
	bowl.scale = Vector3.ONE * BOWL_SIZE
	var bronze := surface(Color("#423924"), Color("#b38a50"), 0.78, 0.55, 155.0)
	var patina := surface(Color("#223c32"), Color("#6a7350"), 0.44, 0.83, 93.0)
	var soot := surface(Color("#090b09"), Color("#292821"), 0.06, 0.98, 160.0)
	var center := Vector3(0, 0.071, -0.285)
	var profile := PackedVector2Array([Vector2(0, 0), Vector2(0.090, 0),
		Vector2(0.098, 0.012), Vector2(0.094, 0.026), Vector2(0.070, 0.035),
		Vector2(0.064, 0.062), Vector2(0.106, 0.082), Vector2(0.147, 0.106),
		Vector2(0.176, 0.144), Vector2(0.184, 0.164), Vector2(0.184, 0.178),
		Vector2(0.176, BOWL_RIM_HEIGHT), Vector2(0.1725, BOWL_RIM_HEIGHT),
		Vector2(0.1725, BOWL_RELIEF_BED), Vector2(0.1455, BOWL_RELIEF_BED),
		Vector2(0.1455, BOWL_RIM_HEIGHT), Vector2(0.142, BOWL_RIM_HEIGHT),
		BOWL_INNER_PROFILE[0]])
	lathe(self, center, profile, bronze).name = "CenserBronzeBody"
	lathe(self, center, PackedVector2Array(BOWL_INNER_PROFILE), soot).name = "CenserBlackenedInterior"
	# The relief is seated on a recessed bronze bed; only the narrow lips carry
	# the card. Its full stroke stays clear of both lips and below their tops.
	for leaf in 24:
		var angle := TAU * leaf / 24.0
		var relief := PackedVector3Array()
		for step in 13:
			var phase := TAU * step / 12.0
			var a := angle + sin(phase) * 0.070
			var r := 0.159 + cos(phase) * 0.010
			relief.append(center + Vector3(cos(a) * r, BOWL_RELIEF_BED + BOWL_RELIEF_RADIUS, sin(a) * r))
		tube(self, relief, BOWL_RELIEF_RADIUS, patina if leaf % 3 == 0 else bronze).name = "CenserRelief_%d" % leaf
	for side: int in [-1, 1]:
		var handle := PackedVector3Array()
		for step in 33:
			var a := TAU * step / 32.0
			handle.append(center + Vector3(side * (0.183 + 0.0205 * (1.0 + cos(a)) + 0.010 * sin(2.0 * a)),
				0.154 + 0.012 * cos(a) + 0.006 * cos(2.0 * a), 0.058 * sin(a)))
		tube(self, handle, 0.0095, bronze).name = "CenserScrollHandle_%d" % side
		for end: int in [-1, 1]:
			sphere(self, center + Vector3(side * 0.177, 0.151, end * 0.047),
				Vector3(0.017, 0.014, 0.018), bronze)
	_embers = StandardMaterial3D.new()
	_embers.albedo_color = Color("#63200c")
	_embers.emission_enabled = true
	_embers.emission = Color("#f26721")
	_embers.emission_energy_multiplier = 0.55
	_embers.roughness = 0.93
	for index in 23:
		var a := index * 2.399963
		var radius := 0.092 * sqrt((index + 0.5) / 23.0)
		var coal_size := Vector3(0.012 + (index % 3) * 0.003, 0.006 + (index % 2) * 0.002, 0.014)
		var at := center + Vector3(cos(a) * radius, _bowl_bed_height(radius) + coal_size.y * 0.65, sin(a) * radius)
		var coal := sphere(self, at, coal_size, soot)
		coal.name = "CenserCoal_%d" % index
		coal.rotation.y = a
		var fissure := PackedVector3Array()
		var turn := Basis(Vector3.UP, a)
		for point: Vector2 in [Vector2(-0.006, -0.003), Vector2(0, 0.002), Vector2(0.005, 0.004)]:
			var top := coal_size.y * sqrt(1.0 - pow(point.x / coal_size.x, 2.0) - pow(point.y / coal_size.z, 2.0))
			fissure.append(at + turn * Vector3(point.x, top + 0.0002, point.y))
		tube(self, fissure, 0.0012, _embers).name = "CenserEmber_%d" % index
	_fire(Vector3(0, 0.17, -0.285))


func _bowl_bed_height(radius: float) -> float:
	for index in BOWL_INNER_PROFILE.size() - 1:
		var outer: Vector2 = BOWL_INNER_PROFILE[index]
		var inner: Vector2 = BOWL_INNER_PROFILE[index + 1]
		if radius >= inner.x:
			return lerpf(inner.y, outer.y, inverse_lerp(inner.x, outer.x, radius))
	return BOWL_INNER_PROFILE[-1].y


func _ritual() -> void:
	for x: float in [-0.225, 0.225]:
		_instrument("DonorStone" if x < 0 else "RecipientStone", Vector3(0, -0.0685, 0), "scale")
		bevel(self, Vector3(x, 0.107, -0.29), Vector3(0.325, 0.077, 0.36), _stone)
		bevel(self, Vector3(x, 0.15, -0.29), Vector3(0.30, 0.012, 0.335), _dark)
		for corner in 4:
			var angle := PI * 0.25 + corner * PI * 0.5
			cylinder(self, Vector3(x + cos(angle) * 0.171, 0.1585,
				-0.29 + sin(angle) * 0.19), 0.011, 0.005, _bone)
		ring(self, Vector3(x, 0.1585, -0.29), 0.118, 0.0025, _metal)
		for tine in 8:
			var a := TAU * tine / 8.0
			var points := PackedVector3Array([Vector3(x + cos(a) * 0.12, 0.1585, -0.29 + sin(a) * 0.12),
				Vector3(x + cos(a + 0.09) * 0.136, 0.1585, -0.29 + sin(a + 0.09) * 0.136)])
			tube(self, points,
				0.0025, _bone)
			var segment := tube(self, points, 0.0026, glow)
			segment.hide()
			channels.append(segment)
		if x < 0:
			_fire(Vector3(x, 0.17, -0.29))


func _book() -> void:
	var book := _instrument("BookOfDeals", Vector3(0, -0.069, 0.03), "deck")
	_book_root = book
	bevel(book, Vector3(0.177, 0.075, -0.29), Vector3(0.375, 0.012, 0.38), _wood)
	box(book, Vector3(0, 0.105, -0.29), Vector3(0.021, 0.035, 0.365), _dark)
	pages = Node3D.new()
	book.add_child(pages)
	bevel(pages, Vector3(0.177, 0.092, -0.29), Vector3(0.331, 0.017, 0.35), _paper)
	for leaf in 8:
		box(pages, Vector3(0.179, 0.0845 + leaf * 0.002, -0.109),
			Vector3(0.328, 0.0006, 0.001), _bone)
	for x: float in [0.043, 0.312]:
		cylinder(pages, Vector3(x, 0.104, -0.15), 0.016, 0.006, _wax)
		ring(pages, Vector3(x, 0.108, -0.15), 0.010, 0.0015, _metal)
	cover = Node3D.new()
	cover.name = "ConfessionCoverHinge"
	cover.position = Vector3(0, 0.16, -0.29)
	book.add_child(cover)
	bevel(cover, Vector3(0.177, 0.005, 0), Vector3(0.358, 0.021, 0.377), _wood)
	# The left page bundle turns with the cover, not through a stationary leaf.
	bevel(cover, Vector3(0.177, -0.022, 0), Vector3(0.331, 0.033, 0.35), _paper)
	for leaf in 8:
		box(cover, Vector3(0.179, -0.036 + leaf * 0.0035, 0.176),
			Vector3(0.328, 0.0006, 0.001), _bone)
	var left_condition := Node3D.new()
	left_condition.name = "LeftPageCondition"
	cover.add_child(left_condition)
	left_condition.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.BACK, PI),
		Vector3(0.177, -0.0389, -0.115))
	var right_condition := Node3D.new()
	right_condition.name = "RightPageCondition"
	pages.add_child(right_condition)
	right_condition.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.177, 0.1009, -0.405))
	condition_pages.assign([left_condition, right_condition])
	_book_manuscript()
	for z: float in [-0.15, 0.15]:
		box(cover, Vector3(0.177, 0.018, z), Vector3(0.35, 0.004, 0.02), _metal)
	ring(cover, Vector3(0.177, 0.019, 0), 0.06, 0.005, _metal)
	for ray in 8:
		var a := TAU * ray / 8.0
		tube(cover, PackedVector3Array([Vector3(0.177 + cos(a) * 0.066, 0.02, sin(a) * 0.066),
			Vector3(0.177 + cos(a) * 0.086, 0.02, sin(a) * 0.086)]), 0.003, _metal)
	for boss in 4:
		sphere(cover, Vector3(0.04 if boss % 2 == 0 else 0.31, 0.023,
			-0.15 if boss < 2 else 0.15), Vector3.ONE * 0.009, _metal)


func _book_manuscript() -> void:
	for side in 2:
		var ink := ShaderMaterial.new()
		ink.shader = MANUSCRIPT
		ink.set_shader_parameter("engraving", MANUSCRIPT_ART[chapter - 1])
		ink.set_shader_parameter("signature", VOW_STROKE)
		ink.set_shader_parameter("quill", QUILL_STROKE)
		ink.set_shader_parameter("paper", _theme.paper.darkened(0.1))
		ink.set_shader_parameter("page_side", float(side))
		var leaf := QuadMesh.new()
		leaf.size = PAGE_SIZE
		var drawing := part(condition_pages[side], leaf, Vector3(0, -0.115, 0.0001), ink)
		drawing.name = "ConfessionManuscript_%d" % side
		drawing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		manuscript.append(drawing)
	if chapter == 3:
		var thread := StandardMaterial3D.new()
		thread.vertex_color_use_as_albedo = true
		thread.roughness = 1.0
		thread.metallic_specular = 0.08
		_fold_threads = part(_book_root, ArrayMesh.new(), Vector3.ZERO, thread)
		_fold_threads.name = "ConfessionFoldThreads"
		_fold_threads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fold_threads.hide()


func set_vow_state(slot: int, selected: bool, hovered: bool) -> void:
	var ink := manuscript[slot].material_override as ShaderMaterial
	ink.set_shader_parameter("vow_selected", 1.0 if selected else 0.0)
	ink.set_shader_parameter("vow_hover", 1.0 if hovered else 0.0)


func _book_fold_threads(weight: float) -> void:
	if _fold_threads == null or is_equal_approx(weight, _fold_open):
		return
	_fold_open = weight
	_fold_threads.visible = weight > 0.75
	if not _fold_threads.visible:
		return
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Each pair of ink lines ends on the real moving pages, not across the air.
	for row: float in [664.0, 736.0, 808.0]:
		var y := -0.115 + PAGE_SIZE.y * (0.5 - row / 952.0)
		var a := cover.transform * condition_pages[0].transform * Vector3(PAGE_SIZE.x * 0.5, y, 0.0001)
		var b := pages.transform * condition_pages[1].transform * Vector3(-PAGE_SIZE.x * 0.5, y, 0.0001)
		var bend := Vector3((a.x + b.x) * 0.5, maxf(a.y, b.y) + 0.006, a.z)
		for step in 16:
			var t0 := float(step) / 16.0
			var t1 := float(step + 1) / 16.0
			var p := a.lerp(bend, t0).lerp(bend.lerp(b, t0), t0)
			var q := a.lerp(bend, t1).lerp(bend.lerp(b, t1), t1)
			var normal := (q - p).cross(Vector3.FORWARD).normalized()
			mesh.set_normal(normal)
			for strand in 2:
				var half_width := 0.00085 if strand == 0 else 0.00035
				var offset := Vector3.FORWARD * half_width
				var lift := normal * (0.00006 if strand == 1 else 0.0)
				mesh.set_color(Color("#30221b") if strand == 0 else Color("#b84230"))
				for point: Vector3 in [p - offset, q + offset, q - offset,
						p - offset, p + offset, q + offset]:
					mesh.add_vertex(point + lift)
	_fold_threads.mesh = mesh.commit()


func _chest() -> void:
	var chest := _instrument("TreasuryChest",
		Vector3(0, -0.0665 * CHEST_SIZE, CHEST_CENTER_Z + 0.29 * CHEST_SIZE), "scale")
	_chest_root = chest
	chest.scale = Vector3.ONE * CHEST_SIZE
	bevel(chest, Vector3(0, 0.089, -0.29), Vector3(0.73, 0.045, 0.39), _wood)
	for side: int in [-1, 1]:
		bevel(chest, Vector3(side * 0.35, 0.167, -0.29), Vector3(0.03, 0.13, 0.38), _wood)
		for x: float in [-0.22, 0.22]:
			box(chest, Vector3(x, 0.16, -0.29 + side * 0.183), Vector3(0.03, 0.14, 0.012), _metal)
	for z: float in [-0.47, -0.11]:
		bevel(chest, Vector3(0, 0.164, z), Vector3(0.70, 0.13, 0.024), _wood)
		for rivet in 12:
			sphere(chest, Vector3(-0.319 + rivet * 0.058, 0.211, z + 0.014),
				Vector3.ONE * 0.0045, _metal)
	bevel(chest, Vector3(0, 0.117, -0.29), Vector3(0.66, 0.012, 0.31), _wax)
	for fold in 11:
		tube(chest, PackedVector3Array([Vector3(-0.3 + fold * 0.06, 0.126, -0.43),
			Vector3(-0.31 + fold * 0.06, 0.129, -0.3),
			Vector3(-0.3 + fold * 0.06, 0.126, -0.15)]), 0.004, _wax)
	lid = Node3D.new()
	lid.name = "TreasuryLidHinge"
	lid.position = Vector3(0, 0.232, -0.475)
	chest.add_child(lid)
	bevel(lid, Vector3(0, 0.015, 0.185), Vector3(0.75, 0.041, 0.395), _wood)
	for x: float in [-0.22, 0.22]:
		box(lid, Vector3(x, 0.039, 0.185), Vector3(0.034, 0.009, 0.39), _metal)
		var hinge := cylinder(chest, Vector3(x, 0.232, -0.475), 0.012, 0.062, _metal)
		hinge.rotation.z = PI * 0.5
	tube(lid, PackedVector3Array([Vector3(0.17, 0.04, 0.045),
		Vector3(0.17, 0.073, 0.045), Vector3(0.27, 0.073, 0.045),
		Vector3(0.27, 0.04, 0.045)]), 0.007, _metal)
	bevel(lid, Vector3(0, 0.04, 0.185), Vector3(0.13, 0.006, 0.15), _metal)
	box(lid, Vector3(0, 0.047, 0.185), Vector3(0.018, 0.002, 0.07), _dark)
	box(chest, Vector3(0, 0.186, -0.092), Vector3(0.054, 0.076, 0.012), _metal)
	sphere(chest, Vector3(0, 0.19, -0.083), Vector3(0.008, 0.01, 0.003), _ink)


func chest_stack_pose(level: int) -> Transform3D:
	# The lining folds peak at .133 locally; card thickness/spacing stay unscaled.
	var top := _chest_root.transform * Vector3(0, 0.133, -0.29)
	top.y += 0.0028 + (level - 1) * TableTravel.HAND_STEP
	return Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), top)


func _fire(at: Vector3) -> void:
	for index in 12:
		var flame := sphere(self, at, Vector3(0.009, 0.03, 0.009), glow)
		flame.set_meta("origin", at)
		flame.hide()
		flames.append(flame)
	flame_light = OmniLight3D.new()
	flame_light.position = at + Vector3(0, 0.07, 0)
	flame_light.light_color = glow.emission
	flame_light.light_energy = 0.0
	flame_light.omni_range = 0.55
	flame_light.light_cull_mask = LAYER
	flame_light.light_volumetric_fog_energy = 0.0
	_body.add_child(flame_light)


func _lights() -> void:
	var key := SpotLight3D.new()
	key.position = Vector3(-0.45, 0.95, 0.42)
	add_child(key)
	key.transform = Transform3D(Basis.IDENTITY, key.position).looking_at(Vector3(0, 0.1, -0.15), Vector3.UP)
	key.light_color = Color("#ffe4bd")
	key.light_energy = 1.5
	key.spot_range = 2.2
	key.spot_angle = 59.0
	key.spot_attenuation = 0.65
	key.shadow_enabled = true
	key.shadow_bias = 0.012
	key.shadow_normal_bias = 0.09
	key.light_size = 0.045
	key.light_cull_mask = LAYER
	key.shadow_caster_mask = LAYER
	key.light_volumetric_fog_energy = 0.0
	var fill := OmniLight3D.new()
	fill.position = Vector3(0.45, 0.45, -0.3)
	fill.light_energy = 0.26
	fill.light_color = [Color("#adc2a2"), Color("#afc3cf"), Color("#e6a18b")][chapter - 1]
	fill.omni_range = 1.35
	fill.light_cull_mask = LAYER
	fill.light_volumetric_fog_energy = 0.0
	add_child(fill)


func opening(weight: float) -> void:
	if lid != null:
		lid.rotation.x = -1.65 * weight
	if cover != null:
		cover.rotation.z = BOOK_ANGLE * weight
		_book_fold_threads(weight)


func effect(seconds: float) -> void:
	var active := seconds >= 0.0
	var t := maxf(seconds, 0.0)
	var heat := smoothstep(0.35, 0.8, t) * (1.0 - smoothstep(1.9, 2.55, t)) if active else 0.0
	glow.emission_energy_multiplier = heat * 1.25
	if _embers != null:
		_embers.emission_energy_multiplier = 0.55 + heat * 1.1
	if stamp != null:
		var raised := Transform3D(Basis.IDENTITY, Vector3(-0.29, 0.29, 0))
		if not active:
			stamp.transform = _stamp_home
		elif t < 0.68:
			var reach := _ease(t / 0.68)
			stamp.transform = _stamp_home.interpolate_with(raised, reach)
			stamp.position.y += 0.12 * sin(PI * reach)
		elif t < 1.60:
			stamp.transform = raised
			stamp.position.y -= 0.2042 * _ease((t - 0.68) / 0.30) * (1.0 - _ease((t - 1.30) / 0.30))
		else:
			var retract := _ease((t - 1.60) / 0.80)
			stamp.transform = raised.interpolate_with(_stamp_home, retract)
			stamp.position.y += 0.12 * sin(PI * retract)
	for index in channels.size():
		var phase := float(index) / maxf(channels.size() - 1, 1)
		channels[index].visible = active and t > 0.7 + phase * 0.8 and t < 2.45
	for index in flames.size():
		var flame := flames[index]
		flame.visible = heat > 0.005
		var origin: Vector3 = flame.get_meta("origin")
		var phase := fposmod(t * (0.64 + float(index % 3) * 0.13) + index * 0.173, 1.0)
		var angle := index * 2.4 + t * 1.7
		flame.position = origin + Vector3(cos(angle) * 0.037 * (1.0 - phase),
			0.015 + phase * 0.16, sin(angle) * 0.041 * (1.0 - phase))
		flame.scale = Vector3(0.009, 0.03, 0.009) * Vector3(
			0.6 + heat, heat * (0.6 + (1.0 - phase) * 1.4), 0.6 + heat)
	if flame_light != null:
		flame_light.light_energy = heat * (0.44 + sin(t * 19.0) * 0.055)


func _ease(value: float) -> float:
	return TableTravel.weighted(value)


func selection_pose(slot: int = 0) -> Transform3D:
	var basis := Basis(Vector3.RIGHT, -PI * 0.5)
	match kind:
		"altar":
			return Transform3D(basis, Vector3(0.17, 0.0833, -0.29))
		"sacrifice":
			return Transform3D(basis, Vector3(0, BOWL_RIM_HEIGHT * BOWL_SIZE + 0.0028, -0.285))
		"ritual":
			return Transform3D(basis, Vector3(-0.225 if slot == 0 else 0.225, 0.0953, -0.29))
		"confession":
			if slot == 0:
				var hinge := Transform3D(Basis(Vector3.BACK, BOOK_ANGLE), cover.position)
				return _book_root.transform * hinge * Transform3D(
					Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.BACK, PI), Vector3(0.177, -0.0421, 0.06))
			return _book_root.transform * Transform3D(basis, Vector3(0.177, 0.1041, -0.23))
	return Transform3D(basis, Vector3(0, 0.0033, 0.23))


func box(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return part(parent, mesh, at, material)


func bevel(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_smooth_group(-1)
	var inset := minf(0.009, minf(size.y * 0.24, minf(size.x, size.z) * 0.22))
	var levels := [Vector2(-size.y * 0.5, inset), Vector2(-size.y * 0.5 + inset, 0),
		Vector2(size.y * 0.5 - inset, 0), Vector2(size.y * 0.5, inset)]
	var loops: Array[PackedVector3Array] = []
	for level: Vector2 in levels:
		var x := size.x * 0.5 - level.y
		var z := size.z * 0.5 - level.y
		loops.append(PackedVector3Array([Vector3(-x, level.x, -z), Vector3(-x, level.x, z),
			Vector3(x, level.x, z), Vector3(x, level.x, -z)]))
	for row in 3:
		for side in 4:
			var next := (side + 1) % 4
			for point: Vector3 in [loops[row][side], loops[row + 1][next], loops[row][next],
				loops[row][side], loops[row + 1][side], loops[row + 1][next]]:
				mesh.add_vertex(point)
	for top in 2:
		var ring_points: PackedVector3Array = loops[3 if top == 1 else 0]
		var indices := [0, 2, 1, 0, 3, 2] if top == 1 else [0, 1, 2, 0, 2, 3]
		for index: int in indices:
			mesh.add_vertex(ring_points[index])
	mesh.generate_normals()
	return part(parent, mesh.commit(), at, material)


func cylinder(parent: Node3D, at: Vector3, radius: float, height: float,
		material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 32
	return part(parent, mesh, at, material)


func sphere(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	var result := part(parent, mesh, at, material)
	result.scale = size
	return result


func ring(parent: Node3D, at: Vector3, radius: float, thickness: float,
		material: Material) -> MeshInstance3D:
	var points := PackedVector3Array()
	for index in 49:
		var angle := TAU * index / 48.0
		points.append(at + Vector3(cos(angle) * radius, 0, sin(angle) * radius))
	return tube(parent, points, thickness, material)


func tube(parent: Node3D, points: PackedVector3Array, radius: float,
		material: Material) -> MeshInstance3D:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	for index in points.size():
		var direction := (points[mini(index + 1, points.size() - 1)]
			- points[maxi(index - 1, 0)]).normalized()
		var across := direction.cross(Vector3.UP).normalized()
		if across.length_squared() < 0.01:
			across = Vector3.RIGHT
		var up := across.cross(direction).normalized()
		var loop := PackedVector3Array()
		for side in 8:
			var angle := TAU * side / 8.0
			loop.append(points[index] + (across * cos(angle) + up * sin(angle)) * radius)
		rings.append(loop)
	for row in rings.size() - 1:
		for side in 8:
			var next := (side + 1) % 8
			for vertex: Vector3 in [rings[row][side], rings[row + 1][next], rings[row + 1][side],
				rings[row][side], rings[row][next], rings[row + 1][next]]:
				mesh.add_vertex(vertex)
	mesh.generate_normals()
	return part(parent, mesh.commit(), Vector3.ZERO, material)


func lathe(parent: Node3D, at: Vector3, profile: PackedVector2Array,
		material: Material) -> MeshInstance3D:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in profile.size() - 1:
		for side in 64:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1),
				Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var sample := profile[row + corner.y]
				var angle := TAU * (side + corner.x) / 64.0
				mesh.add_vertex(Vector3(cos(angle) * sample.x, sample.y, sin(angle) * sample.x))
	mesh.generate_normals()
	return part(parent, mesh.commit(), at, material)


func part(parent: Node3D, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var result := MeshInstance3D.new()
	result.mesh = mesh
	result.material_override = material
	result.position = at
	result.layers = LAYER
	(_body if parent == self else parent).add_child(result)
	return result
