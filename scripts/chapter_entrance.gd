extends Node3D

const SURFACE := preload("res://shaders/chapter_entrance.gdshader")
const FOREST := preload("res://shaders/chapter_forest.gdshader")
const RunState := preload("res://scripts/run_state.gd")
const MASK_SIZES: Array[Vector2i] = [
	Vector2i(1280, 1440), Vector2i(1536, 820), Vector2i(1536, 680),
]
const STONE_ROTATION := Vector3(-0.35, 0, 0)
const STONE_SIZE := Vector2(1.16, 0.62)
const TABLE_TOP := 0.78
const STONE_BASE_HEIGHT := 0.06
const STONE_POSITION := Vector3(0,
		TABLE_TOP + STONE_BASE_HEIGHT + 0.31 * 1.025 * cos(0.35) + 0.027 * sin(0.35), -0.28)
const NIGHT_SWAP := 3.60
const NIGHT_END := 10.70
const STONE_END := 9.10
const CLOTH_LAYER := 1 << 7


class TitleInk extends Node2D:
	var chapter := 1
	var font: SystemFont
	var mask_size := Vector2i.ZERO
	var caption := ""
	var _title_clearance := Rect2()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(mask_size)), Color.BLACK)
		var number: String = "Глава " + ["I", "II", "III"][chapter - 1]
		if chapter == 1:
			_forest_shadows(number)
		_line(number, [540, 220, 110][chapter - 1], 90)
		font.draw_multiline_string(get_canvas_item(), Vector2(60, [750, 410, 260][chapter - 1]),
				caption, HORIZONTAL_ALIGNMENT_CENTER, mask_size.x - 120, 146)

	func _line(text: String, baseline: float, size: int) -> void:
		font.draw_string(get_canvas_item(), Vector2(60, baseline), text,
				HORIZONTAL_ALIGNMENT_CENTER, mask_size.x - 120, size, Color.WHITE)

	func _forest_shadows(number: String) -> void:
		var lines := caption.split("\n")
		var width := font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, 90).x
		for line: String in lines:
			width = maxf(width, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 146).x)
		var top := 540.0 - font.get_ascent(90)
		var bottom := 750.0 + font.get_height(146) * (lines.size() - 1) + font.get_descent(146)
		_title_clearance = Rect2((mask_size.x - width) * 0.5, top, width, bottom - top).grow(56)
		var trunks: Array[PackedVector2Array] = [
			PackedVector2Array([Vector2(-0.07, 1.03), Vector2(0.18, 0.79),
				Vector2(-0.04, 0.37), Vector2(0.14, 0.02)]),
			PackedVector2Array([Vector2(1.05, 1.08), Vector2(0.83, 0.78),
				Vector2(1.02, 0.52), Vector2(0.88, 0.09)]),
			PackedVector2Array([Vector2(-0.10, 0.02), Vector2(0.19, 0.20),
				Vector2(0.60, -0.045), Vector2(1.04, 0.18)]),
			PackedVector2Array([Vector2(-0.10, 0.99), Vector2(0.28, 0.78),
				Vector2(0.65, 1.10), Vector2(1.08, 0.87)]),
		]
		var widths: Array[float] = [34.0, 28.0, 25.0, 31.0]
		for index in trunks.size():
			var curve: PackedVector2Array = trunks[index]
			for point in curve.size():
				curve[point] *= Vector2(mask_size)
			var phase := 0.8 + index * 2.9
			_shadow_limb(curve, widths[index], phase)
			for fork in 6:
				var t := 0.14 + fork * 0.15
				var side := 1.0 if (fork + index) % 2 == 0 else -1.0
				var origin := _branch_point(curve, t, widths[index], phase)
				var direction := _branch_tangent(curve, t)
				var twig_width := widths[index] * pow(1.0 - t, 1.35) * 0.45
				var reach := widths[index] * sqrt(1.0 - t) * (5.5 + 0.8 * sin(phase + fork))
				var twig_phase := phase + fork * 1.7
				var twig := _offshoot(origin, direction, side, reach, twig_width, twig_phase)
				if twig.is_empty():
					continue
				_shadow_limb(twig, twig_width, twig_phase)
				for tip in 2:
					var at := 0.40 + tip * 0.27
					var small := twig_width * pow(1.0 - at, 1.35) * 0.38
					var shoot := _offshoot(_branch_point(twig, at, twig_width, twig_phase),
							_branch_tangent(twig, at), -side if tip == 0 else side,
							reach * (0.32 - tip * 0.06), small, twig_phase + tip + 1.1)
					if not shoot.is_empty():
						_shadow_limb(shoot, small, twig_phase + tip + 1.1)

	func _offshoot(origin: Vector2, direction: Vector2, side: float,
			reach: float, width: float, phase: float) -> PackedVector2Array:
		if width < 0.55:
			return PackedVector2Array()
		var normal := Vector2(-direction.y, direction.x)
		var end_direction := direction.rotated(side * (0.60 + 0.18 * sin(phase)))
		for attempt in 5:
			var curve := PackedVector2Array([origin,
				origin + direction * reach * 0.31 + normal * side * reach * 0.08,
				origin + end_direction * reach * 0.76 - normal * side * reach * 0.16,
				origin + end_direction * reach])
			if _branch_clear(curve, width, phase):
				return curve
			reach *= 0.72
		return PackedVector2Array()

	func _branch_clear(curve: PackedVector2Array, width: float, phase: float) -> bool:
		var guard := _title_clearance.grow(width * 0.65)
		for step in 33:
			if guard.has_point(_branch_point(curve, step / 32.0, width, phase)):
				return false
		return true

	func _shadow_limb(curve: PackedVector2Array, width: float, phase: float) -> void:
		var left := PackedVector2Array()
		var right := PackedVector2Array()
		for step in 64:
			var t := step / 64.0
			var point := _branch_point(curve, t, width, phase)
			var tangent := _branch_tangent(curve, t)
			var normal := Vector2(-tangent.y, tangent.x)
			var radius := width * 0.5 * pow(1.0 - t, 1.35)
			var bark := 0.12 * sin(t * 57.0 + phase) + 0.06 * sin(t * 113.0 + phase * 1.9)
			left.append(point + normal * radius * (1.0 + bark))
			right.append(point - normal * radius * (1.0 - bark * 0.7))
		left.append(curve[3]) # One pointed end, no round caps or duplicate tip.
		right.reverse()
		left.append_array(right)
		# Red remains exclusively the lettering; green carries the one-shot shadows.
		draw_colored_polygon(left, Color(0, 1, 0))

	func _branch_point(curve: PackedVector2Array, t: float, width: float, phase: float) -> Vector2:
		var point := curve[0].bezier_interpolate(curve[1], curve[2], curve[3], t)
		var tangent := _branch_tangent(curve, t)
		var sway := sin(PI * t) * width * (
				0.10 * sin(t * 12.0 + phase) + 0.05 * sin(t * 31.0 + phase * 1.7))
		return point + Vector2(-tangent.y, tangent.x) * sway

	func _branch_tangent(curve: PackedVector2Array, t: float) -> Vector2:
		var a := 1.0 - t
		return (a * a * (curve[1] - curve[0]) + 2.0 * a * t * (curve[2] - curve[1])
				+ t * t * (curve[3] - curve[2])).normalized()


var forest_active := false
var night_active := false
var _root: Node3D
var _route
var _forest_open_duration := 0.0
var _material: ShaderMaterial
var _support_material: ShaderMaterial
var _stone: Node3D
var _dust: CPUParticles3D
var _dust_started := false
var _rod: MeshInstance3D
var _key: OmniLight3D
var _fill: OmniLight3D
var _flash: OmniLight3D
var _lights: Array[Dictionary] = []
var _environment: Environment
var _ambient := 0.0
var _fog_ambient := 0.0
var _fog_light := 0.0
var _far_z := -6.0
var _near_z := 0.5


func reset() -> void:
	restore_lighting()
	if forest_active:
		_route.restore_forest_reveal()
	forest_active = false
	night_active = false
	_route = null
	_forest_open_duration = 0.0
	if _root != null:
		_root.hide()
		_root.queue_free()
		_root = null
	_stone = null
	_dust = null
	_dust_started = false
	_rod = null
	_key = null
	_fill = null
	_flash = null
	_material = null
	_support_material = null


func _begin(chapter: int) -> void:
	reset()
	_root = Node3D.new()
	_root.name = "WorldChapterEntrance"
	add_child(_root)
	var viewport := SubViewport.new()
	viewport.name = "EtchedChapterMask"
	viewport.disable_3d = true
	viewport.size = MASK_SIZES[chapter - 1]
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_root.add_child(viewport)
	var ink := TitleInk.new()
	ink.chapter = chapter
	ink.mask_size = viewport.size
	ink.caption = RunState.CHAPTERS[chapter - 1].replace(" ", "\n")
	ink.font = SystemFont.new()
	ink.font.font_names = PackedStringArray(["Georgia", "Times New Roman", "Times"])
	ink.font.allow_system_fallback = true
	viewport.add_child(ink)
	_material = ShaderMaterial.new()
	_material.shader = FOREST if chapter == 1 else SURFACE
	if chapter != 1:
		_material.set_shader_parameter("chapter", chapter)
	_material.set_shader_parameter("title_mask", viewport.get_texture())


func begin_forest(route) -> void:
	_begin(1)
	_route = route
	forest_active = true
	_forest_open_duration = route.begin_forest_reveal(_material)
	_key = _lamp(Vector3(-0.84, 1.18, 0.44), Color("#ffc477"), 0.32, 1.7)
	_key.light_cull_mask = route.MAP_LAYER | route.PILGRIM_LAYER
	_key.shadow_opacity = 0.0


func update_forest(age: float) -> bool:
	if not forest_active:
		return true
	var opened := _forest_open_duration
	var dissolve := smoothstep(opened + 3.8, opened + 5.2, age)
	_material.set_shader_parameter("clock", age)
	_material.set_shader_parameter("settle", smoothstep(opened * 0.45, opened + 0.25, age))
	_material.set_shader_parameter("reveal", dissolve)
	_route.update_forest_reveal(dissolve)
	_key.light_energy = 0.32 * (1.0 - dissolve)
	_key.shadow_opacity = dissolve
	if age >= opened + 5.2:
		reset()
		return true
	return false


func begin_stone() -> void:
	_begin(2)
	_stone = Node3D.new()
	_stone.name = "CarvedWakeStone"
	_stone.position = STONE_POSITION
	_stone.rotation = STONE_ROTATION
	_root.add_child(_stone)
	# The rear bottom bevel rests exactly on the .84 m plinth, whose underside
	# is on the real .78 m tabletop. A back brace supports the leaning slab.
	var outline := PackedVector2Array([
		Vector2(-0.50, -0.50), Vector2(0.43, -0.50), Vector2(0.50, -0.40),
		Vector2(0.50, 0.37), Vector2(0.40, 0.50), Vector2(-0.44, 0.50),
		Vector2(-0.50, 0.41), Vector2(-0.50, -0.39),
	])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in outline.size():
		var next := (index + 1) % outline.size()
		var a := outline[index] * STONE_SIZE
		var b := outline[next] * STONE_SIZE
		_triangle(tool, Vector3(0, 0, 0.027), Vector3(a.x, a.y, 0.027),
				Vector3(b.x, b.y, 0.027), STONE_SIZE, true)
		var outer_a := a * 1.025
		var outer_b := b * 1.025
		_triangle(tool, Vector3(a.x, a.y, 0.027), Vector3(outer_a.x, outer_a.y, -0.027),
				Vector3(b.x, b.y, 0.027), STONE_SIZE)
		_triangle(tool, Vector3(b.x, b.y, 0.027), Vector3(outer_a.x, outer_a.y, -0.027),
				Vector3(outer_b.x, outer_b.y, -0.027), STONE_SIZE)
		_triangle(tool, Vector3(0, 0, -0.027), Vector3(outer_b.x, outer_b.y, -0.027),
				Vector3(outer_a.x, outer_a.y, -0.027), STONE_SIZE)
	tool.generate_normals()
	tool.generate_tangents()
	var surface := MeshInstance3D.new()
	surface.mesh = tool.commit()
	surface.material_override = _material
	_stone.add_child(surface)
	_support_material = _material.duplicate() as ShaderMaterial
	_support_material.set_shader_parameter("inscription", 0.0)
	var base := MeshInstance3D.new()
	base.name = "WakeStoneFooting"
	var box := BoxMesh.new()
	box.size = Vector3(1.28, STONE_BASE_HEIGHT, 0.54)
	base.mesh = box
	base.position = Vector3(0, TABLE_TOP + STONE_BASE_HEIGHT * 0.5, -0.235)
	base.material_override = _support_material
	_root.add_child(base)
	_build_stone_brace()
	_setup_stone_dust()
	_key = _lamp(Vector3(-0.72, 1.48, 0.40), Color("#d6c6a9"), 0.85, 2.0)
	_root.hide()


func update_stone(age: float, revealed: bool) -> void:
	_root.visible = revealed
	_material.set_shader_parameter("clock", age)
	# The supported stone stays still as the eye lifts; the vision crumbles
	# into dust in place instead of flying through the player or the wood.
	var departure := smoothstep(6.8, 8.25, age)
	_material.set_shader_parameter("departure", departure)
	_support_material.set_shader_parameter("departure", departure)
	if age >= 6.8 and not _dust_started:
		_dust_started = true
		_dust.emitting = true
	_key.light_energy = 0.85 * (1.0 - smoothstep(7.0, 8.6, age))


func begin_cloth() -> void:
	_begin(3)
	var cloth := MeshInstance3D.new()
	cloth.name = "BurgundyHangingBehindHost"
	var mesh := PlaneMesh.new()
	mesh.orientation = PlaneMesh.FACE_Z
	mesh.size = Vector2(2.64, 2.35)
	mesh.subdivide_width = 56
	mesh.subdivide_depth = 40
	cloth.mesh = mesh
	cloth.layers = CLOTH_LAYER
	cloth.position = Vector3(0, 1.92, -1.94)
	cloth.material_override = _material
	_root.add_child(cloth)
	# A suspension rod grounds the hanging in the room, not in camera space.
	_rod = MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.019
	cylinder.bottom_radius = 0.019
	cylinder.height = 2.84
	_rod.mesh = cylinder
	_rod.layers = CLOTH_LAYER
	_rod.position = Vector3(0, 3.105, -1.94)
	_rod.rotation.z = PI * 0.5
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("#302725")
	iron.metallic = 0.72
	iron.roughness = 0.64
	_rod.material_override = iron
	_root.add_child(_rod)
	_key = _lamp(Vector3(-0.92, 2.53, -0.65), Color("#ed947c"), 0.0, 2.4)
	_fill = _lamp(Vector3(0.82, 2.70, -0.90), Color("#f0c4a0"), 0.0, 3.4)
	_fill.light_cull_mask = CLOTH_LAYER
	_fill.shadow_enabled = false
	_flash = _lamp(Vector3(0.70, 1.14, 0.35), Color("#ff0a05"), 0.0, 4.5)
	# Cloth appears only after the actual room/host swap; the flash stays outside.
	_flash.reparent(self)
	_root.hide()
	night_active = true


func capture_lighting(scene: Node3D, dynamic_lights: Array[Light3D],
		candles: Array[Dictionary], flames: Array[MeshInstance3D]) -> void:
	_lights.clear()
	var owners := {}
	for candle in candles:
		for light: Light3D in candle.lights:
			owners[light] = candle.flame.global_position
	_far_z = INF
	_near_z = -INF
	var last_flame: MeshInstance3D
	for flame in flames:
		_far_z = minf(_far_z, flame.global_position.z)
		_near_z = maxf(_near_z, flame.global_position.z)
		if _flash != null and flame.visible and (
				last_flame == null or flame.global_position.z > last_flame.global_position.z):
			last_flame = flame
	if last_flame != null:
		_flash.global_position = last_flame.global_position + Vector3(0, 0.02, 0.08)
	for node in scene.find_children("*", "Light3D", true, false):
		var light := node as Light3D
		if is_ancestor_of(light):
			continue
		_lights.append({"node": light, "energy": light.light_energy,
			"dynamic": light in dynamic_lights, "point": owners.get(light, light.global_position)})
	_environment = (scene.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	_ambient = _environment.ambient_light_energy
	_fog_ambient = _environment.volumetric_fog_ambient_inject
	_fog_light = _environment.fog_light_energy


func restore_lighting() -> void:
	for item in _lights:
		item.node.light_energy = item.energy
	_lights.clear()
	if _environment != null:
		_environment.ambient_light_energy = _ambient
		_environment.volumetric_fog_ambient_inject = _fog_ambient
		_environment.fog_light_energy = _fog_light
		_environment = null
	if _flash != null:
		_flash.hide()
		_flash.queue_free()
		_flash = null


func flame_gain(point: Vector3, age: float) -> float:
	if not night_active:
		return 1.0
	var order := inverse_lerp(_far_z, _near_z, point.z)
	var start := lerpf(1.15, 2.85, clampf(order, 0.0, 1.0))
	return maxf(1.0 - smoothstep(start, start + 0.65, age), smoothstep(3.95, 5.15, age))


func apply_night_lighting(age: float) -> void:
	if not night_active:
		return
	for item in _lights:
		var energy: float = item.node.light_energy if item.dynamic else item.energy
		item.node.light_energy = energy * flame_gain(item.point, age)
	var room := maxf(1.0 - smoothstep(1.2, 3.5, age), smoothstep(3.95, 5.15, age))
	_environment.ambient_light_energy = _ambient * room
	_environment.volumetric_fog_ambient_inject = _fog_ambient * room
	_environment.fog_light_energy = _fog_light * room
	# The final near flame's red return lights the actual room, never a HUD wash.
	if _flash != null:
		_flash.light_energy = 3.0 * smoothstep(3.15, 3.30, age) \
				* (1.0 - smoothstep(3.32, 3.52, age))
	_root.visible = age > NIGHT_SWAP
	var title_light := smoothstep(3.95, 4.9, age) * (1.0 - smoothstep(8.0, 9.4, age))
	_key.light_energy = 1.1 * title_light
	_fill.light_energy = 0.85 * title_light
	_material.set_shader_parameter("clock", age)
	_material.set_shader_parameter("settle", smoothstep(4.0, 5.0, age) \
			* (1.0 - smoothstep(8.0, 9.0, age)))
	var departure := smoothstep(9.0, 10.3, age)
	_material.set_shader_parameter("departure", departure)
	_rod.transparency = departure


func finish_journey() -> void:
	# Both visions and their keys are already fully gone before input is freed.
	reset()


func _build_stone_brace() -> void:
	var foot := _stone.transform * Vector3(0, -STONE_SIZE.y * 0.5 * 1.025, -0.027)
	var top := foot + Vector3(0, 0.18, -0.18 * tan(0.35))
	var back := Vector3(0, foot.y, -0.47)
	var points: Array[Vector3] = []
	for x: float in [-0.16, 0.16]:
		for point in [foot, top, back]:
			points.append(point + Vector3(x, 0, 0))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tri: Array in [[0, 1, 2], [3, 5, 4], [0, 3, 1], [1, 3, 4],
			[1, 4, 2], [2, 4, 5], [2, 5, 0], [0, 5, 3]]:
		_triangle(tool, points[tri[0]], points[tri[1]], points[tri[2]], Vector2.ONE)
	tool.generate_normals()
	tool.generate_tangents()
	var brace := MeshInstance3D.new()
	brace.name = "WakeStoneBackBrace"
	brace.mesh = tool.commit()
	brace.material_override = _support_material
	_root.add_child(brace)


func _setup_stone_dust() -> void:
	_dust = CPUParticles3D.new()
	_dust.name = "DissolvingStoneDust"
	_dust.process_mode = Node.PROCESS_MODE_PAUSABLE
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust.emitting = false
	_dust.one_shot = true
	_dust.amount = 64
	_dust.lifetime = 0.85
	_dust.explosiveness = 0.0
	_dust.randomness = 0.6
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(0.54, 0.27, 0.025)
	_dust.transform = _stone.transform
	_dust.direction = Vector3(0, 1, 0.15)
	_dust.spread = 32.0
	_dust.initial_velocity_min = 0.025
	_dust.initial_velocity_max = 0.10
	_dust.gravity = Vector3(0, 0.015, 0)
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	ramp.colors = PackedColorArray([Color(0.54, 0.51, 0.42, 0),
			Color(0.54, 0.51, 0.42, 0.6), Color(0.54, 0.51, 0.42, 0)])
	_dust.color_ramp = ramp
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.007, 0.007)
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mesh.material = material
	_dust.mesh = mesh
	_root.add_child(_dust)


func _lamp(point: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = point
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 1.0
	light.light_volumetric_fog_energy = 0.0
	light.shadow_enabled = true
	light.light_size = 0.045
	_root.add_child(light)
	return light


static func _triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		size: Vector2, inscription: bool = false) -> void:
	var normal := (b - a).cross(c - a).abs()
	for point in [a, c, b]:
		var uv := Vector2(point.x, -point.y)
		if normal.x > normal.z and normal.x >= normal.y:
			uv = Vector2(point.z, -point.y)
		elif normal.y > normal.z:
			uv = Vector2(point.x, -point.z)
		tool.set_uv(uv / size + Vector2(0.5, 0.5))
		tool.set_color(Color.WHITE if inscription else Color(0, 0, 0, 1))
		tool.add_vertex(point)
