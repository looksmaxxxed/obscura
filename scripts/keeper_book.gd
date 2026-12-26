extends Node3D

signal sound_requested(action: String)

const BookPage := preload("res://scripts/book_page.gd")
const ChapterStyle := preload("res://scripts/chapter_style.gd")
const RunState := preload("res://scripts/run_state.gd")
const CardTable := preload("res://scripts/card_table.gd")
const LEAF_SHADER := preload("res://shaders/book_leaf.gdshader")
const LEATHER_SHADER := preload("res://shaders/book_leather.gdshader")
const BOOK_POSITION := Vector3(0.765, 0.783, 0.380)
const BOOK_YAW := -0.12
const COVER_WIDTH := 0.188
const COVER_HEIGHT := 0.246
const PAGE_WIDTH := 0.182
const PAGE_HEIGHT := 0.234
const PAPER_Z := 0.0142
const OPEN_DURATION := 0.72
const CLOSE_DURATION := 0.58
const TURN_DURATION := 0.48
const VIEW_HEIGHT := 0.83
const COVER_LAYER := 1 << 3

enum State { TABLE, OPENING, READING, CLOSING }

var page_index := 0
var _state := State.TABLE
var _camera: Camera3D
var _body: Node3D
var _lid: Node3D
var _stacks: Array[Node3D] = []
var _rims: Array[Node3D] = []
var _cover_light: OmniLight3D
var _left_page: MeshInstance3D
var _right_page: MeshInstance3D
var _leaf: MeshInstance3D
var _left_material: ShaderMaterial
var _right_material: ShaderMaterial
var _turn_material: ShaderMaterial
var _clasp_material: StandardMaterial3D
var _viewports: Array[SubViewport] = []
var _pages: Array[BookPage] = []
var _rendered: Array[int] = [-1, -1, -1, -1]
var _pair := 0
var _openness := 0.0
var _attention := 0.0
var _turn_direction := 0
var _turn_target := -1
var _turn_clock := 0.0
var _turn_wait := 0
var _close_pending := false
var _chapter := 3
var _leather: ShaderMaterial
var _chapter_materials: Dictionary[String, StandardMaterial3D] = {}
var _chapter_detail: Node3D
var _clasp_base := Color("#c09a50")
var _collection: Array[Dictionary] = []


func setup(target_kind: int, camera: Camera3D) -> void:
	_camera = camera
	if _collection.is_empty():
		_collection = BookPage.spreads(_chapter)
	if _body == null:
		_build()
		var target := Area3D.new()
		target.name = "BookTarget"
		target.transform = Transform3D(Basis(Vector3.UP, BOOK_YAW), BOOK_POSITION + Vector3(0, 0.022, 0))
		target.collision_layer = 2
		target.collision_mask = 0
		target.monitoring = false
		target.set_meta("target_kind", target_kind)
		target.set_meta("target_index", 0)
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(COVER_WIDTH + 0.008, 0.044, COVER_HEIGHT + 0.008)
		collision.shape = shape
		target.add_child(collision)
		add_child(target)
	reset()


func reset() -> void:
	_state = State.TABLE
	page_index = 0
	_pair = 0
	_openness = 0.0
	_attention = 0.0
	_turn_direction = 0
	_turn_target = -1
	_turn_clock = 0.0
	_turn_wait = 0
	_close_pending = false
	if _body == null:
		return
	_clasp_material.albedo_color = _clasp_base
	_clasp_material.emission_energy_multiplier = 0.0
	_rendered.fill(-1)
	_clear_page_hover()
	_render_pair(_pair, page_index)
	_bind_current()
	_leaf.hide()
	_pose()


func set_chapter(value: int) -> void:
	var target := clampi(value, 1, 3)
	if _chapter == target and _chapter_detail != null:
		return
	_chapter = target
	if _body != null:
		_apply_chapter()


func set_collection(run: RunState, battle: CardTable = null) -> void:
	var carried: Array[String] = run.deck.duplicate()
	carried.append_array(run.offers)
	# The codex describes the species; individual upgrades belong on the
	# physical card and in inspection, never in the global bestiary entry.
	for index in carried.size():
		carried[index] = CardTable.base_id(carried[index])
	# Pre-23.12 v2 battles can still hold their original soul without being v1 decks.
	if run.stage == RunState.Stage.BATTLE and battle != null:
		for row: Array in [battle.hand, battle.lanes, battle._souls, battle._opening_hand]:
			if "lost_soul" in row:
				carried.append("lost_soul")
				break
	# A resumed v1 encounter still uses its old enemy plan until the next chapter.
	if run._legacy_deck:
		carried.append("lost_soul")
		var tactics: Array[String] = []
		if run.stage in [RunState.Stage.BATTLE, RunState.Stage.REWARD] and not run.path.is_empty():
			tactics.append(String(run.nodes[run.path.back()].foe))
		else:
			for index in run.available():
				var tactic: String = run.nodes[index].foe
				if tactic not in tactics:
					tactics.append(tactic)
		for tactic in tactics:
			for plan: Array in [CardTable.FOE_PLANS[tactic], CardTable.BOSS_PLANS[tactic]]:
				for id: String in plan:
					if not id.is_empty():
						carried.append(id)
		carried.append_array(["executioner", "faceless"])
	var next := BookPage.spreads(_chapter if run.nodes.is_empty() else run.chapter, carried)
	if next == _collection:
		return
	_collection = next
	reset()


func _apply_chapter() -> void:
	var theme := ChapterStyle.palette(_chapter)
	_leather.set_shader_parameter("chapter", _chapter)
	_chapter_materials.metal.albedo_color = theme.metal
	_chapter_materials.dark.albedo_color = theme.dark_metal
	_chapter_materials.blind.albedo_color = theme.dark_metal
	_chapter_materials.bone.albedo_color = theme.bone
	_chapter_materials.accent.albedo_color = theme.accent
	_chapter_materials.ribbon.albedo_color = theme.ribbon
	_clasp_base = theme.metal
	_clasp_material.albedo_color = _clasp_base
	_clasp_material.emission = theme.accent
	for page in _pages:
		page.set_chapter(_chapter)
	for viewport in _viewports:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_rendered.fill(-1)
	if _chapter_detail != null:
		_lid.remove_child(_chapter_detail)
		_chapter_detail.free()
	_chapter_detail = Node3D.new()
	_chapter_detail.name = "ChapterCoverTooling"
	_lid.add_child(_chapter_detail)
	var metal: Material = _chapter_materials.metal
	var bone: Material = _chapter_materials.bone
	match _chapter:
		1:
			for y: float in [-0.099, 0.098]:
				for arch in 5:
					var x := -0.164 + arch * 0.035
					for step in 12:
						var a := PI * float(step) / 12.0
						var b := PI * float(step + 1) / 12.0
						_rod(_chapter_detail, Vector3(x + cos(a) * 0.012, y + sin(a) * 0.009, -0.019),
								Vector3(x + cos(b) * 0.012, y + sin(b) * 0.009, -0.019), 0.0009, metal)
					_rod(_chapter_detail, Vector3(x - 0.012, y, -0.019),
							Vector3(x - 0.012, y - 0.008, -0.019), 0.001, metal)
		2:
			for x: float in [-0.171, -0.019]:
				_box(_chapter_detail, Vector3(x, 0, -0.019), Vector3(0.008, 0.195, 0.003), metal)
				for y: float in [-0.089, -0.056, 0.056, 0.089]:
					_boss(_chapter_detail, Vector3(x, y, -0.022), Vector3(0.004, 0.004, 0.002), bone)
					_rod(_chapter_detail, Vector3(x - 0.007, y - 0.007, -0.021),
							Vector3(x + 0.007, y + 0.007, -0.021), 0.0015, bone)
		3:
			for side: int in [-1, 1]:
				var x := -0.095 + side * 0.076
				for branch in 10:
					var y := -0.098 + branch * 0.020
					var a := Vector3(x + sin(branch * 0.9) * 0.003, y, -0.020)
					var b := Vector3(x + sin((branch + 1) * 0.9) * 0.003, y + 0.020, -0.020)
					_rod(_chapter_detail, a, b, 0.0011, metal)
					_stamp(_chapter_detail, a, a + Vector3(-side * 0.010, 0.010, 0), 0.002, metal)
	_bake(_chapter_detail)


func active() -> bool:
	return _state != State.TABLE


func open() -> void:
	if _body == null or active():
		return
	page_index = 0
	_pair = 0
	_turn_target = -1
	_turn_direction = 0
	_turn_wait = 0
	_close_pending = false
	_clear_page_hover()
	_render_pair(_pair, 0, true)
	_bind_current()
	_leaf.hide()
	_state = State.OPENING
	sound_requested.emit("open")


func close() -> void:
	if _state in [State.TABLE, State.CLOSING]:
		return
	_clear_page_hover()
	if _turn_direction != 0:
		_close_pending = true
		return
	_state = State.CLOSING
	sound_requested.emit("close")


func turn(direction: int) -> void:
	if direction != 0:
		_go_to(page_index + signi(direction))


func _go_to(target: int) -> void:
	if _state != State.READING or _turn_direction != 0:
		return
	if target == page_index or target < 0 or target >= _collection.size():
		return
	_clear_page_hover()
	_turn_target = target
	_turn_direction = signi(target - page_index)
	_turn_clock = 0.0
	_turn_wait = 2
	_render_pair(2 - _pair, target)
	sound_requested.emit("turn")


func click_page(position: Vector2) -> void:
	if _state != State.READING or _turn_direction != 0:
		return
	var hit := _page_hit(position)
	if hit.is_empty():
		return
	var side: int = hit.side
	var page: BookPage = _pages[_pair + side]
	var link := page.link_at(hit.point)
	if link >= 0:
		_go_to(page.links[link].target)
	elif not BookPage.is_contents(page_index):
		turn(-1 if side == 0 else 1)
	elif hit.point.x <= BookPage.PAGE_SIZE.x * 0.12 and side == 0:
		turn(-1)
	elif side == 1 and hit.point.x >= BookPage.PAGE_SIZE.x * 0.88:
		turn(1)


func _page_hit(position: Vector2) -> Dictionary:
	var inverse := _body.global_transform.affine_inverse()
	var origin := inverse * _camera.project_ray_origin(position)
	var direction := inverse.basis * _camera.project_ray_normal(position)
	if absf(direction.z) < 0.00001:
		return {}
	var time := (PAPER_Z - origin.z) / direction.z
	if time < 0.0:
		return {}
	var point := origin + direction * time
	if absf(point.y) > PAGE_HEIGHT * 0.5 or absf(point.x) > PAGE_WIDTH:
		return {}
	if absf(point.x) < .012:
		return {}
	var side := 0 if point.x < 0 else 1
	return {"side": side, "point": Vector2(
			(point.x / PAGE_WIDTH + float(1 - side)) * BookPage.PAGE_SIZE.x,
			(.5 - point.y / PAGE_HEIGHT) * BookPage.PAGE_SIZE.y)}


func _clear_page_hover() -> void:
	for slot in _pages.size():
		if _pages[slot].hovered_link >= 0 and _pages[slot].hover_at(Vector2.INF):
			_viewports[slot].render_target_update_mode = SubViewport.UPDATE_ONCE


func _update_page_hover() -> void:
	var hit := _page_hit(_camera.get_viewport().get_mouse_position())
	for side in 2:
		var point := Vector2.INF
		if not hit.is_empty() and int(hit.side) == side:
			point = hit.point
		var slot := _pair + side
		if _pages[slot].hover_at(point):
			_viewports[slot].render_target_update_mode = SubViewport.UPDATE_ONCE


func animate(delta: float, hovered: bool) -> void:
	if _body == null:
		return
	var step := maxf(delta, 0.0)
	_attention = lerpf(_attention, 1.0 if hovered and not active() else 0.0,
			1.0 - exp(-step * 12.0))
	_clasp_material.albedo_color = _clasp_base.lerp(Color("#e1c383"), _attention)
	_clasp_material.emission_energy_multiplier = 0.13 * _attention
	if _state == State.OPENING:
		_openness = minf(1.0, _openness + step / OPEN_DURATION)
		if _openness == 1.0:
			_state = State.READING
	elif _state == State.CLOSING:
		_openness = maxf(0.0, _openness - step / CLOSE_DURATION)
		if _openness == 0.0:
			_state = State.TABLE
	if _turn_direction != 0:
		_animate_turn(step)
	_pose()
	if _state == State.READING and _turn_direction == 0:
		_update_page_hover()


func _render_pair(pair: int, index: int, force: bool = false) -> void:
	for side in 2:
		var slot := pair + side
		if force or _rendered[slot] != index:
			_pages[slot].set_collection(_collection)
			_pages[slot].show_page(index, side == 1)
			_viewports[slot].render_target_update_mode = SubViewport.UPDATE_ONCE
			_rendered[slot] = index


func _bind_current() -> void:
	_left_material.set_shader_parameter("front_texture", _viewports[_pair].get_texture())
	_right_material.set_shader_parameter("front_texture", _viewports[_pair + 1].get_texture())


func _animate_turn(delta: float) -> void:
	var next_pair := 2 - _pair
	if _turn_wait > 0:
		_turn_wait -= 1
		if _turn_wait > 0:
			return
		# Both new textures have had a render frame before they are exposed.
		var front := _pair + 1 if _turn_direction > 0 else next_pair + 1
		var back := next_pair if _turn_direction > 0 else _pair
		_turn_material.set_shader_parameter("front_texture", _viewports[front].get_texture())
		_turn_material.set_shader_parameter("back_texture", _viewports[back].get_texture())
		_turn_material.set_shader_parameter("direction", float(_turn_direction))
		_turn_material.set_shader_parameter("progress", 0.0)
		if _turn_direction > 0:
			_right_material.set_shader_parameter("front_texture", _viewports[next_pair + 1].get_texture())
		else:
			_left_material.set_shader_parameter("front_texture", _viewports[next_pair].get_texture())
		_leaf.show()
	_turn_clock = minf(TURN_DURATION, _turn_clock + delta)
	_turn_material.set_shader_parameter("progress", smoothstep(0.0, TURN_DURATION, _turn_clock))
	if _turn_clock == TURN_DURATION:
		page_index = _turn_target
		_turn_target = -1
		_pair = next_pair
		_turn_direction = 0
		_bind_current()
		_leaf.hide()
		if _close_pending:
			_close_pending = false
			close()


func _rest_pose() -> Transform3D:
	var basis := Basis(Vector3.UP, BOOK_YAW) * Basis(Vector3.RIGHT, -PI * 0.5)
	return Transform3D(basis, BOOK_POSITION + Vector3(0, 0.0155, 0)
			- basis * Vector3(COVER_WIDTH * 0.5, 0, 0))


func _pose() -> void:
	var rest := _rest_pose()
	var distance := PAGE_HEIGHT / (2.0 * tan(deg_to_rad(_camera.fov) * 0.5) * VIEW_HEIGHT) + PAPER_Z
	var view := Transform3D(_camera.global_basis,
			_camera.to_global(Vector3(0, 0, -distance)))
	# Finish approaching only after the cover has cleared its upright sweep.
	var fly := smoothstep(0.0, 1.0, _openness)
	var pose := rest.interpolate_with(view, fly)
	pose.origin.y += sin(fly * PI) * 0.075
	_body.global_transform = pose
	var spread := smoothstep(0.18, 0.95, _openness)
	_lid.rotation.y = PI * (1.0 - spread)
	for stack in _stacks:
		stack.scale.z = lerpf(0.5, 1.0, spread)
		stack.position.z = 0.006 * (1.0 - spread)
	for rim in _rims:
		rim.position.z = lerpf(-0.014, 0.013, spread)
	var fill := smoothstep(0.0, 0.15, _openness) * (1.0 - smoothstep(0.72, 1.0, _openness))
	_cover_light.light_energy = 0.28 * fill
	_cover_light.visible = fill > 0.0
	_left_page.visible = spread > 0.04
	_right_page.visible = spread > 0.04


func _build() -> void:
	for i in 4:
		var viewport := SubViewport.new()
		viewport.name = "BookPageBuffer%d" % i
		viewport.disable_3d = true
		viewport.size = BookPage.PAGE_SIZE
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var page := BookPage.new()
		viewport.add_child(page)
		add_child(viewport)
		_viewports.append(viewport)
		_pages.append(page)
	_body = Node3D.new()
	_body.name = "KeeperCodex"
	add_child(_body)
	var right := Node3D.new()
	_body.add_child(right)
	_lid = Node3D.new()
	_lid.name = "HingedCover"
	_body.add_child(_lid)
	var leather := ShaderMaterial.new()
	leather.shader = LEATHER_SHADER
	_leather = leather
	var brass := _material(Color("#a08046"), 0.48, 0.72)
	var blind := _material(Color("#49321e"), 0.88, 0.0)
	var old_gold := _material(Color("#62452c"), 0.72, 0.56)
	var amber := _material(Color("#b66c20"), 0.30, 0.08)
	var pupil := _material(Color("#100d09"), 0.38, 0.0)
	var edges := _material(Color("#bba980"), 0.94, 0.0)
	_box(right, Vector3(COVER_WIDTH * 0.5, 0, -0.014), Vector3(COVER_WIDTH, COVER_HEIGHT, 0.003), leather)
	_box(_lid, Vector3(-COVER_WIDTH * 0.5, 0, -0.014), Vector3(COVER_WIDTH, COVER_HEIGHT, 0.003), leather)
	_rod(right, Vector3(0.005, -COVER_HEIGHT * 0.5, 0),
			Vector3(0.005, COVER_HEIGHT * 0.5, 0), 0.012, leather)
	for i in 5:
		var y := (float(i) - 2.0) * 0.042
		_rod(right, Vector3(0.005, y - 0.002, 0), Vector3(0.005, y + 0.002, 0), 0.013, blind)
	for side: float in [-1, 1]:
		var parent := _lid if side < 0 else right
		var stack := Node3D.new()
		parent.add_child(stack)
		_stacks.append(stack)
		for i in 24:
			var z := -0.0115 + float(i) * 0.001
			var width := PAGE_WIDTH + sin(float(i) * 2.17) * 0.00065
			var height := PAGE_HEIGHT + sin(float(i) * 1.71) * 0.0007
			_box(stack, Vector3(side * width * 0.5, 0, z), Vector3(width, height, 0.001), edges)
		_bake(stack, 1)
		_build_rim(parent, side, leather, edges)
		if side > 0:
			# Keep the rear fittings shallow: this board rests directly above the tabletop.
			for x: float in [0.014, COVER_WIDTH - 0.014]:
				for y: float in [-1, 1]:
					var at := Vector3(x, y * (COVER_HEIGHT * 0.5 - 0.010), -0.0165)
					_box(parent, at, Vector3(0.028, 0.005, 0.002), brass)
					_box(parent, at + Vector3(0.010 if x > 0.05 else -0.010, -y * 0.008, 0),
							Vector3(0.004, 0.022, 0.002), brass)
			continue
		for x: float in [0.019, COVER_WIDTH - 0.019]:
			for y: float in [-1, 1]:
				var at := Vector3(side * x, y * (COVER_HEIGHT * 0.5 - 0.018), -0.0166)
				var inward := side if x < 0.05 else -side
				_box(parent, at, Vector3(0.032, 0.009, 0.0022), brass)
				_box(parent, at + Vector3(-inward * 0.0115, -y * 0.010, 0),
						Vector3(0.009, 0.029, 0.0022), brass)
				_stamp(parent, at + Vector3(inward * 0.012, -y * 0.003, -0.0007),
						at + Vector3(-inward * 0.009, -y * 0.022, -0.0007), 0.003, old_gold)
				_boss(parent, at + Vector3(-inward * 0.010, -y * 0.001, -0.0013),
						Vector3(0.0024, 0.0024, 0.0009), old_gold)
	_build_medallion(brass, old_gold, amber, pupil)
	var ribbon := _material(Color("#642b32"), 0.96, 0.0)
	_chapter_materials = {"metal": brass, "dark": old_gold, "blind": blind,
			"bone": edges, "accent": amber, "ribbon": ribbon}
	_box(right, Vector3(0.125, -0.126, -0.010), Vector3(0.006, 0.030, 0.0008), ribbon)
	_bake(right)
	_bake(_lid)
	_clasp_material = _material(Color("#a68a51"), 0.48, 0.65)
	_clasp_material.emission_enabled = true
	_clasp_material.emission = Color("#d0a76b")
	_clasp_material.emission_energy_multiplier = 0.0
	_box(_lid, Vector3(-0.177, 0, -0.0165), Vector3(0.020, 0.014, 0.002), _clasp_material)
	_box(_lid, Vector3(-0.180, 0, -0.0182), Vector3(0.009, 0.022, 0.002), _clasp_material)
	_boss(_lid, Vector3(-0.180, 0, -0.0198), Vector3(0.0032, 0.005, 0.0012), old_gold)
	_left_material = _page_material()
	_right_material = _page_material()
	_turn_material = _page_material()
	_turn_material.set_shader_parameter("turning", true)
	_left_page = _page(_lid, true, _left_material)
	_right_page = _page(_body, false, _right_material)
	_leaf = _page(_body, false, _turn_material)
	_leaf.name = "TurningLeaf"
	_leaf.custom_aabb = AABB(Vector3(-PAGE_WIDTH, -PAGE_HEIGHT * 0.5, -0.02),
			Vector3(PAGE_WIDTH * 2, PAGE_HEIGHT, PAGE_WIDTH + 0.05))
	_leaf.hide()
	# Render layer 4 is separate from the table (1) and cards (2).
	_cover_light = OmniLight3D.new()
	_cover_light.name = "CoverReflectedLight"
	_cover_light.position = Vector3(-0.078, 0.040, -0.160)
	_cover_light.light_color = Color("#ffe0ae")
	_cover_light.light_cull_mask = COVER_LAYER
	_cover_light.light_bake_mode = Light3D.BAKE_DISABLED
	_cover_light.omni_range = 0.40
	_cover_light.omni_attenuation = 1.0
	_cover_light.light_specular = 0.0
	_cover_light.light_indirect_energy = 0.0
	_cover_light.light_volumetric_fog_energy = 0.0
	_cover_light.shadow_enabled = false
	_cover_light.light_energy = 0.0
	_cover_light.hide()
	_lid.add_child(_cover_light)
	_apply_chapter()


func _build_medallion(brass: Material, old_gold: Material, amber: Material, pupil: Material) -> void:
	# All parts are direct lid children: _bake must collect them into the same cover/light layer.
	var center := Vector3(-0.094, 0.008, -0.0169)
	_boss(_lid, center, Vector3(0.050, 0.065, 0.0014), old_gold)
	_boss(_lid, center + Vector3(0, 0, -0.0012), Vector3(0.043, 0.057, 0.0008), pupil)
	for ring in 2:
		var radius := Vector2(0.048, 0.062) if ring == 0 else Vector2(0.041, 0.055)
		var depth := -0.0185 if ring == 0 else -0.0192
		for i in 48:
			var a := float(i) * TAU / 48.0
			var b := float(i + 1) * TAU / 48.0
			_rod(_lid, Vector3(center.x + cos(a) * radius.x, center.y + sin(a) * radius.y, depth),
					Vector3(center.x + cos(b) * radius.x, center.y + sin(b) * radius.y, depth),
					0.0015 if ring == 0 else 0.0008, brass if ring == 0 else old_gold)
	for i in 12:
		var angle := (float(i) + 0.5) * TAU / 12.0
		var ray := Vector2(cos(angle), sin(angle))
		var inner := Vector3(center.x + ray.x * 0.049, center.y + ray.y * 0.064, -0.0165)
		var outer := Vector3(center.x + ray.x * (0.069 if i % 2 == 0 else 0.062),
				center.y + ray.y * (0.091 if i % 2 == 0 else 0.083), -0.0165)
		_stamp(_lid, inner, outer, 0.0042 if i % 2 == 0 else 0.0032, brass)
	# Broad almond lids surround a domed amber iris and a recessed-looking narrow pupil.
	for half: float in [-1, 1]:
		for i in 16:
			var a := -1.0 + float(i) / 8.0
			var b := -1.0 + float(i + 1) / 8.0
			_rod(_lid, Vector3(center.x + a * 0.035, center.y + half * 0.016 * (1-a*a), -0.0203),
					Vector3(center.x + b * 0.035, center.y + half * 0.016 * (1-b*b), -0.0203),
					0.00135, brass)
	_boss(_lid, Vector3(center.x, center.y, -0.0216), Vector3(0.0145, 0.017, 0.003), amber)
	_boss(_lid, Vector3(center.x, center.y, -0.0247), Vector3(0.0022, 0.0125, 0.0007), pupil)


func _boss(parent: Node3D, at: Vector3, radii: Vector3, material: Material) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 24
	mesh.rings = 8
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = at
	part.scale = radii
	part.layers = COVER_LAYER
	parent.add_child(part)


func _stamp(parent: Node3D, a: Vector3, b: Vector3, width: float, material: Material) -> void:
	var direction := b - a
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, direction.length(), 0.002)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = (a + b) * 0.5
	part.rotation.z = -atan2(direction.x, direction.y)
	part.layers = COVER_LAYER
	parent.add_child(part)


func _build_rim(parent: Node3D, side: float, leather: Material, paper: Material) -> void:
	var rim := Node3D.new()
	rim.name = "LeatherLipAndPaperSteps"
	parent.add_child(rim)
	_rims.append(rim)
	var layers: Array[Vector4] = [
		Vector4(COVER_WIDTH, COVER_HEIGHT, 0.006, 0.0),
		Vector4(PAGE_WIDTH + 0.0028, PAGE_HEIGHT + 0.0056, 0.0034, 0.00075),
		Vector4(PAGE_WIDTH + 0.0014, PAGE_HEIGHT + 0.0028, 0.0020, 0.00095),
	]
	for i in layers.size():
		var edge := layers[i]
		var depth := 0.0012 if i == 0 else 0.0003
		var material := leather if i == 0 else paper
		_box(rim, Vector3(side * (edge.x - edge.z * 0.5), 0, edge.w),
				Vector3(edge.z, edge.y, depth), material)
		for end: float in [-1, 1]:
			_box(rim, Vector3(side * (edge.x - edge.z) * 0.5,
					end * (edge.y - edge.z) * 0.5, edge.w),
					Vector3(edge.x - edge.z, edge.z, depth), material)
	_bake(rim)


func _page_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = LEAF_SHADER
	material.set_shader_parameter("page_width", PAGE_WIDTH)
	material.set_shader_parameter("paper_z", PAPER_Z)
	return material


func _page(parent: Node3D, left: bool, material: ShaderMaterial) -> MeshInstance3D:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in 33:
		var u := float(i) / 32.0
		for v: float in [0, 1]:
			vertices.append(Vector3((u - (1.0 if left else 0.0)) * PAGE_WIDTH,
					(0.5 - v) * PAGE_HEIGHT, PAPER_Z))
			normals.append(Vector3.BACK)
			uvs.append(Vector2(u, v))
	for i in 32:
		var a := i * 2
		indices.append_array(PackedInt32Array([a, a + 2, a + 1, a + 1, a + 2, a + 3]))
	var mesh := ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


func _material(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


func _box(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = at
	part.layers = COVER_LAYER
	parent.add_child(part)


func _rod(parent: Node3D, a: Vector3, b: Vector3, radius: float, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 12
	mesh.rings = 1
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = (a + b) * 0.5
	part.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	part.layers = COVER_LAYER
	parent.add_child(part)


func _bake(parent: Node3D, layers: int = COVER_LAYER) -> void:
	var groups: Dictionary[Material, Array] = {}
	var parts: Array[MeshInstance3D] = []
	for child in parent.get_children():
		if child is MeshInstance3D:
			parts.append(child)
			var material: Material = child.material_override
			if not groups.has(material):
				groups[material] = []
			groups[material].append(child)
	for material: Material in groups:
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var indices := PackedInt32Array()
		for part: MeshInstance3D in groups[material]:
			var arrays := part.mesh.surface_get_arrays(0)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var directions: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var triangles: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var start := vertices.size()
			var normal_matrix := part.basis.inverse().transposed()
			for i in points.size():
				vertices.append(part.transform * points[i])
				normals.append((normal_matrix * directions[i]).normalized())
			for index in triangles:
				indices.append(start + index)
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var joined := MeshInstance3D.new()
		joined.mesh = mesh
		joined.material_override = material
		joined.layers = layers
		parent.add_child(joined)
	for part in parts:
		part.free()
