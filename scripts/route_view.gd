extends Node3D

signal walk_finished
signal cue(action: String, point: Vector3)
signal folio_pose(state: Dictionary)

const RunState := preload("res://scripts/run_state.gd")
const RoutePaper := preload("res://scripts/route_paper.gd")
const RouteDiorama := preload("res://scripts/route_diorama.gd")
const RoutePilgrim := preload("res://scripts/route_pilgrim.gd")
const RewardArt := preload("res://scripts/ritual_reward.gd")
const Folio := preload("res://scripts/opponents_folio.gd")
const Scroll := preload("res://scripts/route_scroll.gd")
const PARCHMENT := preload("res://shaders/parchment.gdshader")
const MAP_SHADER := preload("res://shaders/route_sheet.gdshader")
const REWARD_LAYER := 1 << 4
const MAP_LAYER := 1 << 5
# Carved relief shares the pilgrim's side reflection, never the paper's layer.
const PILGRIM_LAYER := 1 << 6
const MAP_KEY_ENERGY := 0.92
const MAP_FILL_ENERGY := 0.13
const PILGRIM_REFLEX_ENERGY := 0.17
const SHEET_SIZE := Folio.MAP_SIZE
const SHEET_POSITION := Folio.MAP_POSITION
const SHEET_PITCH := Folio.MAP_PITCH
const REWARD_SIZE := Folio.REWARD_SIZE

var _camera: Camera3D
var _body: Node3D
var _viewport: SubViewport
var _paper: RoutePaper
var _face: MeshInstance3D
var _diorama: RouteDiorama
var _pilgrim: RoutePilgrim
var _map_key: SpotLight3D
var _map_fill: OmniLight3D
var _pilgrim_reflex: OmniLight3D
var _map_scroll: Scroll
var _reward_scroll: Scroll
var _reward_fill: OmniLight3D
var _reward_body: Node3D
var _reward_face: MeshInstance3D
var _reward_contact: Decal
var _cards: Array[MeshInstance3D] = []
var _homes: Array[Transform3D] = []
var _run: RunState
var _elapsed := 0.0
var _open_duration := 0.0
var _hovered := -2
var _claimed := false
var _map_mode := false
var _walking := false
var _walk_clock := 0.0
var _walk_duration := 1.0
var _walk_points := PackedVector3Array()
var _walk_distances := PackedFloat32Array()
var _walk_length := 0.0
var _next_step := 0.05
var _closing_cued := false
var _stack_cued := false
var _clip_materials: Array[ShaderMaterial] = []
var _pilgrim_materials: Array[ShaderMaterial] = []
var _inspected_offer := -1
var _inspect_weight := 0.0
var _inspect_returning := false
var _inspect_from := Transform3D.IDENTITY
var _inspect_to := Transform3D.IDENTITY
var _folio_foe := "warden"
var _folio_landed := false
var _opening_animated := false
var _closing := false
var _picked := -2
var _return_cards: Array[Transform3D] = []
var _scroll_state: Dictionary = {}
var _dealt_count := 0
var _prepared_map := false


func setup(camera: Camera3D) -> void:
	_camera = camera
	_viewport = SubViewport.new()
	_viewport.name = "RouteInkBuffer"
	_viewport.disable_3d = true
	_viewport.size = RoutePaper.SIZE
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_paper = RoutePaper.new()
	_viewport.add_child(_paper)
	add_child(_viewport)
	_body = Node3D.new()
	_body.name = "RouteParchment"
	_body.transform = Transform3D(Basis(Vector3.RIGHT, SHEET_PITCH), SHEET_POSITION)
	add_child(_body)
	_face = MeshInstance3D.new()
	_face.name = "HandDrawnRoute"
	_face.mesh = _sheet_mesh()
	_body.add_child(_face)
	_map_scroll = Scroll.new()
	_body.add_child(_map_scroll)
	_map_scroll.setup(SHEET_SIZE, false, MAP_LAYER)
	_diorama = RouteDiorama.new()
	_diorama.name = "ChapelMiniature"
	_body.add_child(_diorama)
	_pilgrim = RoutePilgrim.new()
	_pilgrim.name = "BonePilgrim"
	_body.add_child(_pilgrim)
	_pilgrim.setup(PILGRIM_LAYER)
	_pilgrim_materials = _clip_models(_pilgrim)
	_setup_map_lights()
	_setup_reward()
	hide()


func _setup_reward() -> void:
	_reward_body = Node3D.new()
	_reward_body.name = "DarkRewardScroll"
	add_child(_reward_body)
	_reward_scroll = Scroll.new()
	_reward_body.add_child(_reward_scroll)
	_reward_scroll.setup(REWARD_SIZE, true, REWARD_LAYER)
	_reward_face = MeshInstance3D.new()
	_reward_face.name = "TooledVelvet"
	_reward_face.mesh = _sheet_mesh(REWARD_SIZE)
	_reward_face.position.z = 0.001
	_reward_face.layers = REWARD_LAYER
	_reward_body.add_child(_reward_face)
	_reward_contact = Decal.new()
	_reward_contact.name = "FolioContact"
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var point := Vector2(x + 0.5, y + 0.5) / 32.0 - Vector2.ONE
			var alpha := 1.0 - smoothstep(0.72, 1.0, maxf(absf(point.x), absf(point.y)))
			image.set_pixel(x, y, Color(0, 0, 0, alpha))
	_reward_contact.texture_albedo = ImageTexture.create_from_image(image)
	_reward_contact.cull_mask = 1
	_reward_contact.upper_fade = 0.0
	_reward_contact.lower_fade = 0.0
	_reward_contact.size = Vector3(REWARD_SIZE.x + 0.08, 0.06, REWARD_SIZE.y + 0.08)
	add_child(_reward_contact)
	_reward_fill = OmniLight3D.new()
	_reward_fill.name = "RitualChoiceKey"
	_reward_fill.position = Vector3(-0.25, 0.15, 0.65)
	_reward_fill.light_color = Color("#ffe4c2")
	_reward_fill.light_energy = 1.0
	_reward_fill.omni_range = 1.6
	_reward_fill.omni_attenuation = 1.0
	_reward_fill.light_cull_mask = REWARD_LAYER
	_reward_fill.shadow_caster_mask = REWARD_LAYER
	_reward_fill.light_volumetric_fog_energy = 0.0
	_reward_fill.shadow_enabled = true
	_reward_fill.shadow_bias = 0.008
	_reward_fill.shadow_normal_bias = 0.08
	_reward_fill.light_size = 0.035
	_reward_body.add_child(_reward_fill)
	_reward_body.hide()
	_reward_contact.hide()


func prepare_map(run: RunState) -> void:
	if run.stage != RunState.Stage.MAP or visible:
		return
	# The real ink buffer draws once while the hidden scroll is behind black.
	_prepare_paper(run)
	_diorama.prepare(_paper, SHEET_SIZE)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_prepared_map = true


func present(run: RunState, _quick: bool = false, animate: bool = true) -> void:
	_run = run
	_elapsed = 0.0
	_hovered = -2
	_claimed = false
	_inspected_offer = -1
	_inspect_weight = 0.0
	_inspect_returning = false
	_walking = false
	_walk_clock = 0.0
	_map_mode = run.stage == RunState.Stage.MAP
	_closing_cued = false
	_stack_cued = false
	_folio_foe = run.foe()
	_folio_landed = false
	_opening_animated = animate
	_closing = false
	_picked = -2
	_dealt_count = 0
	_return_cards.clear()
	# The existing positional quick argument no longer speeds up chapter delivery.
	_open_duration = Folio.duration(_folio_foe, _map_mode)
	if not animate:
		_elapsed = _open_duration
	_body.transform = Transform3D(Basis(Vector3.RIGHT, SHEET_PITCH), SHEET_POSITION)
	_diorama.scale = Vector3.ONE
	_pilgrim.scale = Vector3.ONE
	_map_key.light_energy = MAP_KEY_ENERGY
	_map_fill.light_energy = MAP_FILL_ENERGY
	_pilgrim_reflex.light_energy = PILGRIM_REFLEX_ENERGY
	for card in _cards:
		_reward_body.remove_child(card)
		card.queue_free()
	_cards.clear()
	_homes.clear()
	var prepared := _prepared_map and _map_mode and _paper.chapter == run.chapter \
			and _paper.nodes == run.nodes and _paper.path == run.path
	_prepared_map = false
	if not prepared:
		_prepare_paper(run)
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_body.visible = _map_mode
	_reward_body.visible = not _map_mode
	_reward_contact.visible = not _map_mode
	_clip_materials.clear()
	_face.layers = MAP_LAYER
	_diorama.visible = _map_mode
	_pilgrim.visible = _map_mode
	_map_key.visible = _map_mode
	_map_fill.visible = _map_mode
	_pilgrim_reflex.visible = _map_mode
	if _map_mode:
		_present_map()
	_reward_fill.visible = run.stage == RunState.Stage.REWARD
	if run.stage == RunState.Stage.REWARD:
		_present_reward()
	show()
	_pose()


func _prepare_paper(run: RunState) -> void:
	_paper.present(run)
	_viewport.size = _paper.canvas_size()


func _present_map() -> void:
	_face.material_override = _sheet_material(false)
	_diorama.rebuild(_paper, SHEET_SIZE)
	_set_layers(_diorama, PILGRIM_LAYER)
	_clip_materials.assign(_pilgrim_materials)
	_clip_materials.append(_face.material_override as ShaderMaterial)
	_clip_materials.append_array(_clip_models(_diorama))
	_pilgrim.reset_pose()
	_pilgrim.position = _paper_local(_paper.pawn_point)


func _present_reward() -> void:
	_reward_face.material_override = _sheet_material(true)
	_clip_materials.append(_reward_face.material_override as ShaderMaterial)
	for index in _paper.offers.size():
		_add_card(_paper.offers[index], index)


func reward_camera_weight() -> float:
	return float(_scroll_state.get("camera", 1.0))


func dismiss() -> void:
	_prepared_map = false
	_opening_animated = false
	_closing = false
	folio_pose.emit({})
	_reward_fill.hide()
	_reward_body.hide()
	_reward_contact.hide()
	_map_key.hide()
	_map_fill.hide()
	_pilgrim_reflex.hide()
	_walking = false
	hide()
	_run = null
	_hovered = -2
	_claimed = true
	_inspected_offer = -1
	_inspect_weight = 0.0


func update(delta: float, interactive: bool = true) -> void:
	if get_tree().paused or not visible or _run == null or _closing:
		return
	if _elapsed < _open_duration:
		_elapsed = minf(_open_duration, _elapsed + maxf(delta, 0.0))
		_pose()
	if _elapsed < _open_duration:
		return
	if _walking:
		_advance_walk(delta)
		return
	var screen := _camera.get_viewport().get_mouse_position()
	var next := _target_at(screen) if interactive and not busy() and not _claimed \
			and not reward_inspecting() else -2
	if next != _hovered:
		_hovered = next
		if next >= 0:
			cue.emit("map_hover" if _map_mode else "reward_hover", choice_point(next))
		elif next == -1 and not _map_mode:
			cue.emit("skip_hover", choice_point(-1))
		if _paper.hover_at(next):
			_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	if _paper.animate_reward(maxf(delta, 0.0)):
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		for index in _cards.size():
			if index == _inspected_offer:
				continue
			var home := _homes[index]
			var weight := _paper.offer_weight(index)
			home.origin.z += 0.028 * weight
			home.basis = home.basis * Basis(Vector3.RIGHT, -0.045 * weight)
			_cards[index].transform = home
			var material := _cards[index].material_override as ShaderMaterial
			material.set_shader_parameter("attention", 0.65 * weight)
	_animate_inspection(maxf(delta, 0.0))


func preview(screen: Vector2) -> int:
	# Non-mutating original target: pressing/holding must not reserve an offer.
	if not visible or _run == null or _claimed or busy() or reward_inspecting():
		return -2
	return _target_at(screen)


func inspect_offer(index: int) -> void:
	if _map_mode or _claimed or busy() or reward_inspecting() or index < 0 or index >= _cards.size():
		return
	_inspected_offer = index
	_inspect_weight = 0.0
	_inspect_returning = false
	_inspect_from = _cards[index].global_transform
	var half_height := tan(deg_to_rad(_camera.fov) * 0.5)
	var area := _camera.get_viewport().get_visible_rect().size
	var distance := maxf(0.18, maxf(_card_size().y / (2.0 * half_height * 0.64),
			_card_size().x / (2.0 * half_height * (area.x / area.y) * 0.72)))
	_inspect_to = Transform3D(_camera.global_basis,
			_camera.global_position - _camera.global_basis.z * distance - _camera.global_basis.y * 0.008)
	(_cards[index].material_override as ShaderMaterial).set_shader_parameter("attention", 0.0)


func return_offer() -> void:
	if reward_inspecting() and not _inspect_returning:
		_inspect_from = _cards[_inspected_offer].global_transform
		_inspect_to = _reward_body.global_transform * _homes[_inspected_offer]
		_inspect_weight = 0.0
		_inspect_returning = true


func reward_inspecting() -> bool:
	return _inspected_offer >= 0


func inspection_open() -> bool:
	return reward_inspecting() and not _inspect_returning


func _animate_inspection(delta: float) -> void:
	if not reward_inspecting():
		return
	_inspect_weight = minf(1.0, _inspect_weight + delta / 0.44)
	var normal := _reward_body.global_basis.z
	var pose: Transform3D
	if _inspect_returning:
		var approach := _inspect_to
		approach.origin += normal * 0.10
		pose = _inspect_from.interpolate_with(approach, smoothstep(0.0, 0.78, _inspect_weight))
		pose.origin -= normal * (0.10 * smoothstep(0.78, 1.0, _inspect_weight))
	else:
		var phase := smoothstep(0.22, 1.0, _inspect_weight)
		pose = _inspect_from.interpolate_with(_inspect_to, phase)
		pose.origin += normal * (0.10 * sin(PI * smoothstep(0.0, 1.0, _inspect_weight)))
	_cards[_inspected_offer].global_transform = pose
	if _inspect_returning and _inspect_weight >= 1.0:
		_cards[_inspected_offer].transform = _homes[_inspected_offer]
		_inspected_offer = -1


func pick(screen: Vector2) -> int:
	var target := preview(screen)
	if target != -2:
		# A second click cannot consume the same offer during a scene transition.
		_claimed = true
		_picked = target
	return target


func is_map() -> bool:
	return _map_mode


func busy() -> bool:
	return _closing or _walking or _elapsed < _open_duration


func moving() -> bool:
	return _walking


func choice_point(index: int) -> Vector3:
	if _map_mode:
		return _body.to_global(_paper_local(_paper.points[index]))
	if index >= 0:
		return _cards[index].global_position
	var pixel := RoutePaper.REFUSAL.get_center() / Vector2(RoutePaper.REWARD_SIZE)
	return _reward_body.to_global(Vector3((pixel.x - 0.5) * REWARD_SIZE.x,
			(0.5 - pixel.y) * REWARD_SIZE.y, 0.003))


func inspect_cue(zoomed: bool) -> void:
	cue.emit("map_zoom" if zoomed else "map_back", _pilgrim.global_position)


func retract(weight: float) -> void:
	weight = clampf(weight, 0, 1)
	if not _closing:
		_closing = true
		_claimed = true
		_return_cards.clear()
		for card in _cards:
			_return_cards.append(card.global_transform)
	_pose_scroll(Folio.state(weight * retract_duration(), _folio_foe, _map_mode, true, _paper.offers.size()))
	if weight >= 1.0:
		folio_pose.emit({})
		_reward_contact.hide()
		hide()


func retract_duration() -> float:
	return Folio.retract_duration(_folio_foe, _map_mode)


func begin_walk(index: int) -> void:
	# _paper is deliberately not rebuilt after RunState.choose changes the run.
	# Its cached road belongs to the scroll the player actually clicked.
	var road := _paper.road_to(index)
	_walk_points.clear()
	_walk_distances.clear()
	_walk_length = 0.0
	for pixel in road:
		var point := _paper_local(pixel)
		if not _walk_points.is_empty():
			_walk_length += point.distance_to(_walk_points[-1])
		_walk_points.append(point)
		_walk_distances.append(_walk_length)
	_walk_clock = 0.0
	_next_step = 0.05
	_walk_duration = clampf(_walk_length / 0.27 + 0.2, 1.0, 2.7)
	_walking = true
	_claimed = true
	_hovered = -2
	cue.emit("choose", _pilgrim.global_position)
	if _paper.hover_at(-2):
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _advance_walk(delta: float) -> void:
	_walk_clock = minf(_walk_duration, _walk_clock + delta)
	var t := smoothstep(0.0, 1.0, _walk_clock / _walk_duration)
	var distance := t * _walk_length
	for i in range(1, _walk_points.size()):
		if distance <= _walk_distances[i]:
			var length := _walk_distances[i] - _walk_distances[i - 1]
			var weight := (distance - _walk_distances[i - 1]) / maxf(length, 0.00001)
			_pilgrim.position = _walk_points[i - 1].lerp(_walk_points[i], weight)
			var direction := _walk_points[i] - _walk_points[i - 1]
			_pilgrim.step(delta, distance, Vector2(direction.x, direction.y), true)
			break
	while distance + 0.000001 >= _next_step:
		cue.emit("step", _pilgrim.global_position)
		_next_step += 0.05
	if _walk_clock >= _walk_duration:
		_walking = false
		if not _walk_points.is_empty():
			_pilgrim.position = _walk_points[-1]
		_pilgrim.step(delta, distance, Vector2.ZERO, false)
		walk_finished.emit()


func _paper_local(pixel: Vector2) -> Vector3:
	return Vector3((pixel.x / RoutePaper.SIZE.x - 0.5) * SHEET_SIZE.x,
			(0.5 - pixel.y / RoutePaper.SIZE.y) * SHEET_SIZE.y, 0.001)


func _target_at(screen: Vector2) -> int:
	# Offers keep their original, fixed targets while the physical cards move.
	for index in _cards.size():
		var point := _plane_hit(_reward_body.global_transform * _homes[index], screen)
		if point != Vector2.INF and absf(point.x) <= _card_size().x * 0.5 \
				and absf(point.y) <= _card_size().y * 0.5:
			return index
	var root := _body if _map_mode else _reward_body
	var size := SHEET_SIZE if _map_mode else REWARD_SIZE
	var point := _plane_hit(root.global_transform, screen)
	if point == Vector2.INF:
		return -2
	var uv := Vector2(point.x / size.x + 0.5, 0.5 - point.y / size.y)
	if uv.x < 0.0 or uv.x > 1.0 or uv.y < 0.0 or uv.y > 1.0:
		return -2
	return _paper.pick(uv * Vector2(_paper.canvas_size()))


func _plane_hit(pose: Transform3D, screen: Vector2) -> Vector2:
	var inverse := pose.affine_inverse()
	var origin := inverse * _camera.project_ray_origin(screen)
	var direction := inverse.basis * _camera.project_ray_normal(screen)
	if absf(direction.z) < 0.00001:
		return Vector2.INF
	var distance := -origin.z / direction.z
	if distance < 0.0:
		return Vector2.INF
	var point := origin + direction * distance
	return Vector2(point.x, point.y)


func _pose() -> void:
	_pose_scroll(Folio.state(_elapsed, _folio_foe, _map_mode, false, _paper.offers.size()))
	if _elapsed >= _open_duration:
		_opening_animated = false
		folio_pose.emit({})


func _pose_scroll(state: Dictionary) -> void:
	_scroll_state = state
	var body := _body if _map_mode else _reward_body
	var scroll := _map_scroll if _map_mode else _reward_scroll
	body.global_transform = state.pose
	scroll.pose(state)
	var clip_origin := body.global_position
	var clip_axis := body.global_basis.y.normalized()
	var clip_normal := body.global_basis.z.normalized()
	for material in _clip_materials:
		material.set_shader_parameter("clip_origin", clip_origin)
		material.set_shader_parameter("clip_axis", clip_axis)
		material.set_shader_parameter("clip_normal", clip_normal)
		material.set_shader_parameter("roll_front", state.near_y)
		material.set_shader_parameter("roll_radius", state.near_radius)
		material.set_shader_parameter("roll_open", state.roll)
	if not _map_mode:
		_pose_reward(state)
	var contact := float(state.contact)
	if _closing and not _closing_cued and float(state.far_spin) > 0.0:
		_closing_cued = true
		cue.emit("map_close", body.global_position)
	if _opening_animated or _closing:
		folio_pose.emit(state)
		if _opening_animated and not _folio_landed and contact >= 1.0:
			_folio_landed = true
			cue.emit("map_open" if _map_mode else "reward_open", body.global_position)


func _pose_reward(state: Dictionary) -> void:
	for index in _cards.size():
		var home := _return_cards[index] if _closing else _reward_body.global_transform * _homes[index]
		_cards[index].global_transform = Folio.card_pose(state, index, home, _picked)
		# Stored cards enter/leave below the host's edge, never fade in mid-air.
		_cards[index].visible = (float(state.time) < 0.64 if _closing else float(state.time) >= 1.66)
		if _closing and index == _picked:
			_cards[index].visible = float(state.time) < index * 0.018 + 0.28
		if _closing and not _stack_cued and index != _picked and float(state.time) > index * 0.018:
			_stack_cued = true
			cue.emit("card_stack", _cards[index].global_position)
		if _opening_animated and index >= _dealt_count and float(state.time) >= Folio.card_start(index, _paper.offers.size()):
			_dealt_count = index + 1
			cue.emit("card_lift", _cards[index].global_position)
	var far := REWARD_SIZE.y * 0.5
	var near := clampf(float(state.near_y), -far, far)
	var center := _reward_body.transform * Vector3(0, (near + far) * 0.5, 0)
	_reward_contact.position = Vector3(center.x, 0.79, center.z)
	_reward_contact.size = Vector3(REWARD_SIZE.x + 0.08, 0.06, far - near + 0.08)
	_reward_contact.modulate = Color(1, 1, 1, 0.46 * float(state.contact))


func _setup_map_lights() -> void:
	_map_key = SpotLight3D.new()
	_map_key.name = "DioramaWarmKey"
	_body.add_child(_map_key)
	_map_key.transform = Transform3D(Basis.IDENTITY, Vector3(-0.52, -0.30, 0.58)).looking_at(
			Vector3(0, -0.08, 0), Vector3.UP)
	_map_key.light_color = Color("#ffdbab")
	_map_key.light_energy = MAP_KEY_ENERGY
	_map_key.light_specular = 0.35
	_map_key.spot_range = 1.65
	_map_key.spot_angle = 56.0
	_map_key.spot_attenuation = 0.8
	_map_key.spot_angle_attenuation = 2.0
	_map_key.light_cull_mask = MAP_LAYER | PILGRIM_LAYER
	_map_key.shadow_caster_mask = MAP_LAYER | PILGRIM_LAYER
	_map_key.light_volumetric_fog_energy = 0.0
	_map_key.shadow_enabled = true
	_map_key.shadow_bias = 0.018
	_map_key.shadow_normal_bias = 0.12
	_map_key.light_size = 0.026
	_map_key.hide()
	_map_fill = OmniLight3D.new()
	_map_fill.name = "DioramaStoneReflection"
	# Cool rear fill keeps volume; only the warm key casts miniature shadows.
	_map_fill.position = Vector3(0.66, 0.54, 0.60)
	_map_fill.light_color = Color("#9daabd")
	_map_fill.light_energy = MAP_FILL_ENERGY
	_map_fill.omni_range = 1.60
	_map_fill.omni_attenuation = 1.0
	_map_fill.light_specular = 0.12
	_map_fill.light_cull_mask = MAP_LAYER | PILGRIM_LAYER
	_map_fill.shadow_caster_mask = PILGRIM_LAYER
	_map_fill.shadow_enabled = false
	_map_fill.shadow_bias = 0.012
	_map_fill.shadow_normal_bias = 0.08
	_map_fill.light_size = 0.035
	_map_fill.light_volumetric_fog_energy = 0.0
	_body.add_child(_map_fill)
	_map_fill.hide()
	_pilgrim_reflex = OmniLight3D.new()
	_pilgrim_reflex.name = "CarvingSideReflection"
	_pilgrim_reflex.position = Vector3(-0.25, -0.60, 0.32)
	_pilgrim_reflex.light_color = Color("#c0c6ce")
	_pilgrim_reflex.light_energy = PILGRIM_REFLEX_ENERGY
	_pilgrim_reflex.omni_range = 1.40
	_pilgrim_reflex.omni_attenuation = 1.0
	_pilgrim_reflex.light_specular = 0.10
	_pilgrim_reflex.light_cull_mask = PILGRIM_LAYER
	_pilgrim_reflex.light_volumetric_fog_energy = 0.0
	_body.add_child(_pilgrim_reflex)
	_pilgrim_reflex.hide()


func _set_layers(node: Node, layer: int) -> void:
	if node is GeometryInstance3D:
		node.layers = layer
	for child in node.get_children():
		_set_layers(child, layer)


func _clip_models(root: Node3D) -> Array[ShaderMaterial]:
	var result: Array[ShaderMaterial] = []
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for surface in mesh.mesh.get_surface_count():
			var source := mesh.get_active_material(surface) as StandardMaterial3D
			var material := ShaderMaterial.new()
			material.shader = MAP_SHADER
			material.set_shader_parameter("relief_piece", true)
			material.set_shader_parameter("clip_sheet", root == _diorama)
			material.set_shader_parameter("sheet_size", SHEET_SIZE)
			material.set_shader_parameter("relief_tint", source.albedo_color)
			material.set_shader_parameter("relief_vertex_color", source.vertex_color_use_as_albedo)
			material.set_shader_parameter("relief_metallic", source.metallic)
			material.set_shader_parameter("relief_roughness", source.roughness)
			material.set_shader_parameter("relief_specular", source.metallic_specular)
			mesh.set_surface_override_material(surface, material)
			result.append(material)
	return result


func _sheet_material(reward: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = MAP_SHADER
	material.set_shader_parameter("ink_texture", _viewport.get_texture())
	if reward:
		material.set_shader_parameter("ritual_reward", true)
	return material


func _sheet_mesh(size: Vector2 = SHEET_SIZE) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns := 32
	var rows := 40
	for y in rows:
		for x in columns:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1),
					Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var uv := Vector2(float(x + corner.x) / columns, float(y + corner.y) / rows)
				var edge := pow(absf(uv.x * 2.0 - 1.0), 12.0)
				var curl := edge * (0.002 + 0.002 * sin(uv.y * 23.0))
				surface.set_uv(uv)
				surface.set_normal(Vector3.BACK)
				surface.add_vertex(Vector3((uv.x - 0.5) * size.x,
						(0.5 - uv.y) * size.y, curl))
	return surface.commit()


func _card_size() -> Vector2:
	return RewardArt.card_rect(0, _paper.offers.size()).size / Vector2(RoutePaper.REWARD_SIZE) * REWARD_SIZE


func _add_card(id: String, index: int) -> void:
	var card := MeshInstance3D.new()
	card.name = "Reward_%d_%s" % [index, id]
	card.layers = REWARD_LAYER
	var mesh := QuadMesh.new()
	mesh.size = _card_size()
	card.mesh = mesh
	var material := ShaderMaterial.new()
	material.shader = PARCHMENT
	material.set_shader_parameter("chapter", _paper.chapter)
	material.set_shader_parameter("card_back", false)
	material.set_shader_parameter("illustration", load("res://assets/cards/%s.svg" % id))
	material.set_shader_parameter("attention", 0.0)
	material.set_shader_parameter("mark_color", Color("#b9793a"))
	card.material_override = material
	var rect := RewardArt.card_rect(index, _paper.offers.size())
	var center := rect.get_center() / Vector2(RoutePaper.REWARD_SIZE)
	card.position = Vector3((center.x - 0.5) * REWARD_SIZE.x,
			(0.5 - center.y) * REWARD_SIZE.y, 0.007)
	_reward_body.add_child(card)
	var edge := MeshInstance3D.new()
	var thickness := BoxMesh.new()
	thickness.size = Vector3(mesh.size.x, mesh.size.y, 0.0025)
	edge.mesh = thickness
	edge.layers = REWARD_LAYER
	edge.position.z = -0.0016
	var edges := StandardMaterial3D.new()
	edges.albedo_color = Color("#a68a58")
	edges.roughness = 0.96
	edge.material_override = edges
	card.add_child(edge)
	_cards.append(card)
	_homes.append(card.transform)
