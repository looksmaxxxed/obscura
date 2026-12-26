extends Node3D

signal walk_finished
signal cue(action: String, point: Vector3)
signal folio_pose(state: Dictionary)

const RunState := preload("res://scripts/run_state.gd")
const CardFace := preload("res://scripts/card_face.gd")
const RoutePaper := preload("res://scripts/route_paper.gd")
const RouteDiorama := preload("res://scripts/route_diorama.gd")
const RoutePilgrim := preload("res://scripts/route_pilgrim.gd")
const RewardArt := preload("res://scripts/ritual_reward.gd")
const Folio := preload("res://scripts/opponents_folio.gd")
const Scroll := preload("res://scripts/route_scroll.gd")
const InspectAction := preload("res://scripts/inspect_action.gd")
const TableTravel := preload("res://scripts/card_table_view.gd")
const CardTravel := preload("res://scripts/table_card_travel.gd")
const PARCHMENT := preload("res://shaders/parchment.gdshader")
const MAP_SHADER := preload("res://shaders/route_sheet.gdshader")
const REWARD_LAYER := 1 << 4
const MAP_LAYER := 1 << 5
# Carved relief shares the pilgrim's side reflection, never the paper's layer.
const PILGRIM_LAYER := 1 << 6
const MAP_KEY_ENERGY := 0.92
const MAP_FILL_ENERGY := 0.13
const PILGRIM_REFLEX_ENERGY := 0.17
# Common hidden/default setup; chapter profiles apply only to the route.
const MAP_LIGHT_BASE := {
	"source": Vector3(-0.52, -0.30, 0.58), "focus": Vector3(0, -0.08, 0),
	"key_color": Color("#ffdbab"), "key_energy": MAP_KEY_ENERGY,
	"range": 1.65, "angle": 56.0, "attenuation": 0.8, "angle_attenuation": 2.0,
	"shadow_bias": 0.018, "normal_bias": 0.12, "light_size": 0.026,
	"caster_mask": MAP_LAYER | PILGRIM_LAYER, "shadow_opacity": 1.0,
	"fill_source": Vector3(0.66, 0.54, 0.60), "fill_color": Color("#9daabd"),
	"fill_energy": MAP_FILL_ENERGY, "fill_range": 1.60,
	"reflex_color": Color("#c0c6ce"), "reflex_energy": PILGRIM_REFLEX_ENERGY,
	"paper_tint": Color.WHITE, "paper_edge_tint": Color.WHITE,
	"paper_focus": Vector4(0.5, 0.65, 1.7, 1.05), "paper_margin": Vector2(0.24, 0.88),
	"paper_gain": Vector2(0.82, 0.38), "paper_far": Vector3(0.08, 0.42, 0.27),
	"paper_fill_gain": 0.0,
}
const MAP_LIGHT_PROFILES: Array[Dictionary] = [
	{ # I: olive paper and the right candle, with readable shadowed clearings.
		"source": Vector3(0.50, -0.04, 0.40), "focus": Vector3(0.02, -0.20, 0),
		"key_color": Color("#e5e2b7"), "key_energy": 0.98,
		"range": 1.75, "angle": 62.0, "attenuation": 1.15, "angle_attenuation": 2.1,
		"shadow_bias": 0.008, "normal_bias": 0.05, "light_size": 0.018,
		"caster_mask": PILGRIM_LAYER, "shadow_opacity": 0.66,
		"fill_source": Vector3(-0.32, 0.22, 0.48), "fill_color": Color("#adb38b"),
		"fill_energy": 0.08, "fill_range": 1.45,
		"paper_tint": Color("#cbd7b0"), "paper_edge_tint": Color("#cbd7b0"),
		"paper_focus": Vector4(0.52, 0.66, 1.75, 1.10), "paper_margin": Vector2(0.18, 0.84),
		"paper_gain": Vector2(0.88, 0.44), "paper_far": Vector3(0.04, 0.48, 0.32),
		"paper_fill_gain": 0.12,
	},
	{ # II: lateral stone light, cool recesses and a warm readable paper centre.
		"source": Vector3(-0.48, 0.04, 0.42), "focus": Vector3(0.01, -0.16, 0),
		"key_color": Color("#cbd8e6"), "key_energy": 0.95,
		"range": 1.80, "angle": 64.0, "attenuation": 1.05, "angle_attenuation": 1.8,
		"shadow_bias": 0.009, "normal_bias": 0.055, "light_size": 0.022,
		"caster_mask": PILGRIM_LAYER, "shadow_opacity": 0.64,
		"fill_source": Vector3(0.48, 0.36, 0.56), "fill_color": Color("#8fa6c3"),
		"fill_energy": 0.11, "reflex_color": Color("#d4c7a6"), "reflex_energy": 0.18,
		"paper_tint": Color("#f8e4c6"), "paper_edge_tint": Color("#bdc9cb"),
		"paper_focus": Vector4(0.50, 0.64, 1.60, 1.12), "paper_margin": Vector2(0.22, 0.88),
		"paper_gain": Vector2(0.90, 0.48), "paper_far": Vector3(0.07, 0.46, 0.24),
		"paper_fill_gain": 0.10,
	},
	{ # III: raking gold key and restrained crimson reflected light.
		"source": Vector3(0.52, 0.10, 0.40), "focus": Vector3(0.02, -0.18, 0),
		"key_color": Color("#ffd9a8"), "key_energy": 1.02,
		"range": 1.85, "angle": 62.0, "attenuation": 1.10,
		"shadow_bias": 0.010, "normal_bias": 0.055, "light_size": 0.020,
		"caster_mask": PILGRIM_LAYER, "shadow_opacity": 0.66,
		"fill_source": Vector3(-0.42, 0.42, 0.50), "fill_color": Color("#9f6975"),
		"fill_energy": 0.11, "reflex_color": Color("#e1ba91"),
		"paper_tint": Color("#f5d6b1"), "paper_edge_tint": Color("#d2a4b0"),
		"paper_focus": Vector4(0.50, 0.63, 1.65, 1.08), "paper_margin": Vector2(0.22, 0.88),
		"paper_gain": Vector2(0.90, 0.50), "paper_far": Vector3(0.06, 0.46, 0.26),
		"paper_fill_gain": 0.12,
	},
]
const SHEET_SIZE := Folio.MAP_SIZE
const SHEET_POSITION := Folio.MAP_POSITION
const SHEET_PITCH := Folio.MAP_PITCH
const REWARD_SIZE := RewardArt.WORLD_SIZE
const REWARD_CAMERA_TIME := 0.40
const REWARD_STACK := Vector3(-0.72, 0.7805, -0.12)
const INSPECT_DURATION := 0.44
const INSPECT_HEIGHT := 0.53
const INSPECT_CENTER_X := 0.50
const INSPECT_CENTER_Y := 0.41
const ACTION_CENTER_Y := 0.75
const ACTION_SCREEN_WIDTH := 0.28
const REFUSAL_SIZE := Vector2(0.52, 0.52 / InspectAction.ASPECT_RATIO)
# Clear the card sockets; the face's underside remains above the tabletop.
const REFUSAL_POSITION := Vector3(0, -0.426, InspectAction.FACE_DEPTH * 0.5 + 0.001)

var _camera: Camera3D
var _board_pose := Transform3D.IDENTITY
var _board_fov := 55.0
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
var _reward_fill: OmniLight3D
var _reward_body: Node3D
var _reward_captions: MeshInstance3D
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
var _clip_materials: Array[ShaderMaterial] = []
var _pilgrim_materials: Array[ShaderMaterial] = []
var _inspected_offer := -1
var _inspect_weight := 0.0
var _inspect_returning := false
var _inspect_from := Transform3D.IDENTITY
var _inspect_to := Transform3D.IDENTITY
var _inspect_ceiling := 0.0
var inspection_action: InspectAction
var refusal_action: InspectAction
var _inspection_action_size := Vector2.ONE
var _inspection_released := false
var _inspection_input_blocked := false
var _action_after_frame := 0
var _action_enabled := false
var _reward_focus := false
var _reward_focus_weight := 0.0
var _reward_focus_offer := -1
var _reward_focus_applied_offer := -1
var _folio_foe := "warden"
var _folio_landed := false
var _opening_animated := false
var _closing := false
var _picked := -2
var _return_cards: Array[Transform3D] = []
var _scroll_state: Dictionary = {}
var _prepared_map := false
var _map_thread: Thread
var _map_builder: RouteDiorama
var _map_snapshot: RoutePaper
var _map_job_key := ""
var _map_pending := false
var _reward_clock := -1.0
var _reward_lift := 0.0
var _reward_ceiling := 1.18
var _collect_order: Array[int] = []
var _claim_camera_from := Transform3D.IDENTITY
var _claim_camera_fov := 0.0
var _claim_local := Transform3D.IDENTITY
var _forest_sheet_material: Material
var _forest_sheet_next_pass: Material
var _forest_material: ShaderMaterial
var _forest_shadow_opacity := 1.0


func setup(camera: Camera3D, board_pose: Transform3D, board_fov: float) -> void:
	_camera = camera
	_board_pose = board_pose
	_board_fov = board_fov
	_viewport = SubViewport.new()
	_viewport.name = "RouteInkBuffer"
	_viewport.disable_3d = true
	_viewport.transparent_bg = true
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
	_map_scroll.setup(SHEET_SIZE, MAP_LAYER)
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
	_reward_body.name = "TableRewards"
	_reward_body.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), RewardArt.REST)
	add_child(_reward_body)
	_reward_captions = MeshInstance3D.new()
	_reward_captions.name = "RewardLettering"
	var mesh := QuadMesh.new()
	mesh.size = REWARD_SIZE
	_reward_captions.mesh = mesh
	_reward_captions.position.z = 0.001
	_reward_captions.layers = REWARD_LAYER
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = _viewport.get_texture()
	_reward_captions.material_override = material
	_reward_captions.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_reward_body.add_child(_reward_captions)
	refusal_action = InspectAction.new()
	refusal_action.name = "RewardRefusal"
	_reward_body.add_child(refusal_action)
	refusal_action.setup("Уйти без награды", REFUSAL_SIZE, REWARD_LAYER)
	refusal_action.position = REFUSAL_POSITION
	refusal_action.set_enabled(false)
	refusal_action.hide()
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


func prepare_map(run: RunState) -> void:
	if run.stage != RunState.Stage.MAP or visible:
		return
	# The real ink buffer draws once while the hidden scroll is behind black.
	_prepare_paper(run)
	_ensure_map_ready()
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_prepared_map = true


func present(run: RunState, _quick: bool = false, animate: bool = true) -> void:
	_clear_inspection_action()
	_run = run
	_elapsed = 0.0
	_hovered = -2
	_claimed = false
	_inspected_offer = -1
	_inspect_weight = 0.0
	_inspect_returning = false
	_reward_focus = false
	_reward_focus_weight = 0.0
	_reward_focus_offer = -1
	_reward_focus_applied_offer = -1
	_reward_fill.light_energy = 1.0
	_walking = false
	_walk_clock = 0.0
	_map_mode = run.stage == RunState.Stage.MAP
	_map_pending = false
	_closing_cued = false
	_folio_foe = run.foe()
	_folio_landed = false
	_opening_animated = animate
	_closing = false
	_picked = -2
	_reward_clock = -1.0
	_collect_order.clear()
	_return_cards.clear()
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
	_open_duration = Folio.duration(_folio_foe) if _map_mode else _reward_duration(false)
	if not animate:
		_elapsed = _open_duration
	show()
	_pose()


func _prepare_paper(run: RunState) -> void:
	_paper.present(run)
	_viewport.size = _paper.canvas_size()


func _present_map() -> void:
	_set_map_lighting()
	_face.material_override = _sheet_material()
	if not _ensure_map_ready():
		_map_pending = true
		_diorama.hide()
		_pilgrim.hide()
		_clip_materials.assign([_face.material_override as ShaderMaterial])
		_pose_scroll(Folio.state(0.0, _folio_foe))
		return
	_map_pending = false
	_diorama.show()
	_pilgrim.show()
	_diorama.rebuild(_paper, SHEET_SIZE)
	_paper.set_contacts(_diorama._placements, SHEET_SIZE)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_set_layers(_diorama, PILGRIM_LAYER)
	_clip_materials.assign(_pilgrim_materials)
	_clip_materials.append(_face.material_override as ShaderMaterial)
	_clip_materials.append_array(_clip_models(_diorama))
	_pilgrim.reset_pose()
	_pilgrim.position = _paper_local(_paper.pawn_point)


func _ensure_map_ready() -> bool:
	var key := RouteDiorama.key_for(_paper, SHEET_SIZE)
	if _diorama._catalog_key == key:
		return true
	if _map_thread != null:
		if _map_thread.is_alive():
			return false
		_map_thread.wait_to_finish()
		_map_thread = null
		_map_snapshot.free()
		_map_snapshot = null
		if _map_job_key == key:
			_body.remove_child(_diorama)
			_diorama.queue_free()
			_diorama = _map_builder
			_diorama.name = "ChapelMiniature"
			_body.add_child(_diorama)
			_map_builder = null
			return true
		_map_builder.free()
		_map_builder = null
	# The worker owns detached nodes and resources only. No live scene tree,
	# gameplay state, global RNG or render mesh is accessed from that thread.
	_prepare_map_snapshot()
	_map_builder = RouteDiorama.new()
	_map_job_key = key
	_map_thread = Thread.new()
	var error := _map_thread.start(Callable(_map_builder, "prepare").bind(_map_snapshot, SHEET_SIZE))
	if error != OK:
		push_warning("Route preparation thread unavailable; preparing synchronously: %s" % error_string(error))
		_map_thread = null
		_map_snapshot.free()
		_map_snapshot = null
		_map_builder.free()
		_map_builder = null
		_map_job_key = ""
		_diorama.prepare(_paper, SHEET_SIZE)
		return _diorama._catalog_key == key
	return false


func _prepare_map_snapshot() -> void:
	_map_snapshot = RoutePaper.new()
	_map_snapshot.chapter = _paper.chapter
	_map_snapshot.nodes.assign(_paper.nodes.duplicate(true))
	_map_snapshot.path.assign(_paper.path)
	_map_snapshot.available.assign(_paper.available)
	_map_snapshot.window_offset = _paper.window_offset
	_map_snapshot.world_points.assign(_paper.world_points)
	_map_snapshot.world_roads.assign(_paper.world_roads)
	_map_snapshot.world_composition = _paper.world_composition.duplicate(true)
	_map_snapshot.pawn_point = _paper.pawn_point


func _exit_tree() -> void:
	if _map_thread != null:
		_map_thread.wait_to_finish()
	if is_instance_valid(_map_snapshot):
		_map_snapshot.free()
	if is_instance_valid(_map_builder):
		_map_builder.free()


func _present_reward() -> void:
	for index in _paper.offers.size():
		_add_card(_paper.offers[index], index)
	var bounds := AABB()
	_reward_ceiling = 1.18
	for index in _cards.size():
		var stack := _reward_stack_pose(index, false)
		var part := stack * TableTravel.visual_bounds(_cards[index])
		bounds = part if index == 0 else bounds.merge(part)
		_reward_ceiling = maxf(_reward_ceiling, part.end.y + 0.08)
	var camera_pose := _camera.get_parent_node_3d().global_transform * _board_pose
	_reward_lift = TableTravel.overhead_lift(bounds, camera_pose, _board_fov)


func reward_camera_weight() -> float:
	if _map_mode:
		return float(_scroll_state.get("camera", 1.0))
	if _closing:
		return 1.0 - TableTravel.weighted(_reward_clock / REWARD_CAMERA_TIME)
	return TableTravel.weighted((_elapsed - _reward_cards_end(false)) / REWARD_CAMERA_TIME)


func dismiss() -> void:
	_clear_inspection_action()
	_prepared_map = false
	_map_pending = false
	_opening_animated = false
	_closing = false
	folio_pose.emit({})
	_reward_fill.hide()
	_reward_body.hide()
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
	if _map_pending:
		if not _ensure_map_ready():
			return
		_present_map()
		_elapsed = 0.0 if _opening_animated else _open_duration
		_pose()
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
		if _paper.hover_at(next) and _map_mode:
			_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	if _map_mode:
		# Hidden reward controls still clear their visibility and input state.
		_update_reward_controls(interactive)
		return
	if _paper.animate_reward(maxf(delta, 0.0)):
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
	_update_reward_focus(maxf(delta, 0.0))
	_update_inspection_action(interactive)
	_update_reward_controls(interactive)


func preview(screen: Vector2) -> int:
	# Hit testing alone neither opens inspection nor claims an offer.
	if not visible or _run == null or _claimed or busy() or reward_inspecting():
		return -2
	return _target_at(screen)


func inspect_offer(index: int) -> void:
	if _map_mode or _claimed or busy() or reward_inspecting() or index < 0 or index >= _cards.size():
		return
	_inspected_offer = index
	_inspect_weight = 0.0
	_inspect_returning = false
	_inspection_released = false
	_inspection_input_blocked = false
	_action_after_frame = Engine.get_process_frames() + 2
	_inspect_from = _cards[index].global_transform
	_reward_focus = true
	_reward_focus_offer = index
	_update_reward_controls()
	_inspect_to = _inspection_view()
	_inspect_ceiling = _inspection_clearance(_inspect_from, _inspect_to)
	inspection_action = InspectAction.new()
	add_child(inspection_action)
	_inspection_action_size = _inspection_button_size()
	inspection_action.setup("Забрать", _inspection_action_size, REWARD_LAYER)
	inspection_action.set_enabled(false)
	inspection_action.hide()
	_action_enabled = false
	(_cards[index].material_override as ShaderMaterial).set_shader_parameter("attention", 0.0)


func _inspection_view() -> Transform3D:
	var half_height := tan(deg_to_rad(_camera.fov) * 0.5)
	var area := _camera.get_viewport().get_visible_rect().size
	var distance := maxf(0.18, maxf(_card_size().y / (2.0 * half_height * INSPECT_HEIGHT),
			_card_size().x / (2.0 * half_height * (area.x / area.y) * 0.72)))
	return Transform3D(_camera.global_basis, _camera.global_position
			- _camera.global_basis.z * distance
			+ _camera.global_basis.x * (2.0 * half_height * distance * (area.x / area.y) * (INSPECT_CENTER_X - 0.5))
			+ _camera.global_basis.y * (half_height * distance * (1.0 - 2.0 * INSPECT_CENTER_Y)))


func _inspection_clearance(source: Transform3D, destination: Transform3D) -> float:
	var radius := _card_size().length() * 0.5 + 0.003
	var ceiling := maxf(source.origin.y, destination.origin.y)
	for index in _cards.size():
		if index != _inspected_offer:
			ceiling = maxf(ceiling, _cards[index].global_position.y + radius * 2.0 + 0.015)
	return ceiling


func _inspection_button_size() -> Vector2:
	var area := _camera.get_viewport().get_visible_rect().size
	var distance := (_camera.global_position - _inspect_to.origin).dot(_camera.global_basis.z)
	var height := 2.0 * tan(deg_to_rad(_camera.fov) * 0.5) * distance
	var width := height * (area.x / area.y) * ACTION_SCREEN_WIDTH
	return Vector2(width, width / InspectAction.ASPECT_RATIO)


func _clear_inspection_action() -> void:
	if inspection_action != null:
		remove_child(inspection_action)
		inspection_action.queue_free()
		inspection_action = null
	_action_enabled = false


func cancel_press() -> void:
	_inspection_input_blocked = true
	_inspection_released = false
	_action_after_frame = Engine.get_process_frames() + 2
	if inspection_action != null:
		inspection_action.set_enabled(false)
		inspection_action.set_hovered(false)
	_action_enabled = false
	refusal_action.set_enabled(false)
	refusal_action.set_hovered(false)


func _update_inspection_action(interactive: bool) -> void:
	if inspection_action == null:
		return
	interactive = interactive and get_window().has_focus()
	if _inspection_input_blocked and interactive and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_inspection_input_blocked = false
		_inspection_released = true
		_action_after_frame = Engine.get_process_frames() + 1
	var distance := (_camera.global_position - _inspect_to.origin).dot(_camera.global_basis.z)
	var half_height := tan(deg_to_rad(_camera.fov) * 0.5) * distance
	var button_size := _inspection_button_size()
	var button_scale := Vector3(button_size.x / _inspection_action_size.x,
			button_size.y / _inspection_action_size.y, 1)
	inspection_action.global_transform = Transform3D(_camera.global_basis.scaled(button_scale),
			_camera.global_position - _camera.global_basis.z * distance
			+ _camera.global_basis.x * ((button_size.x / ACTION_SCREEN_WIDTH) * (INSPECT_CENTER_X - 0.5))
			+ _camera.global_basis.y * (half_height * (1.0 - 2.0 * ACTION_CENTER_Y)))
	inspection_action.visible = _inspect_weight >= 1.0 and not _inspect_returning
	var enabled := interactive and inspection_action.visible and _inspection_released \
			and not _inspection_input_blocked and Engine.get_process_frames() >= _action_after_frame
	if enabled != _action_enabled:
		_action_enabled = enabled
		inspection_action.set_enabled(enabled)
	inspection_action.set_hovered(enabled and inspection_action.hit(
			_camera, _camera.get_viewport().get_mouse_position()))


func _update_reward_controls(interactive: bool = false) -> void:
	var shown := not _map_mode and not _closing and not _claimed \
			and not reward_inspecting() and _elapsed >= _reward_cards_end(false)
	_reward_captions.visible = shown
	refusal_action.visible = shown
	refusal_action.set_enabled(shown and interactive and not busy() and get_window().has_focus())
	refusal_action.set_hovered(_hovered == -1)


func _update_reward_focus(delta: float) -> void:
	if _map_mode:
		return
	var before := _reward_focus_weight
	_reward_focus_weight = move_toward(before, 1.0 if _reward_focus else 0.0, delta / 0.20)
	var exempt := _reward_focus_offer if _reward_focus_weight > 0.0 else -1
	if before == _reward_focus_weight and exempt == _reward_focus_applied_offer:
		return
	var focus := smoothstep(0.0, 1.0, _reward_focus_weight)
	for index in _cards.size():
		(_cards[index].material_override as ShaderMaterial).set_shader_parameter("readiness",
				1.0 if index == exempt else 1.0 - focus * 0.32)
	_reward_focus_applied_offer = exempt
	_reward_fill.light_energy = lerpf(1.0, 0.72, focus)


func reward_input(event: InputEvent) -> int:
	if _map_mode or not visible or _run == null or _claimed or busy() \
			or get_tree().paused or not get_window().has_focus():
		return -2
	if event.is_action_pressed("inspect_card"):
		if inspection_open():
			return_offer()
		return -2
	var mouse := event as InputEventMouseButton
	if mouse == null or mouse.button_index != MOUSE_BUTTON_LEFT:
		return -2
	if not mouse.pressed:
		_inspection_released = true
		_action_after_frame = Engine.get_process_frames() + 1
		return -2
	if reward_inspecting():
		var confirm := not mouse.double_click and inspection_open() and _action_enabled and inspection_action != null \
				and Engine.get_process_frames() >= _action_after_frame \
				and not _inspection_input_blocked and inspection_action.hit(_camera, mouse.position)
		_inspection_released = false
		if confirm:
			_claimed = true
			_picked = _inspected_offer
			_clear_inspection_action()
			return _picked
		if inspection_action != null:
			inspection_action.set_enabled(false)
		_action_enabled = false
		return -2
	var target := preview(mouse.position)
	if target >= 0:
		inspect_offer(target)
		return -2
	return pick(mouse.position) if target == -1 else -2


func return_offer() -> void:
	if reward_inspecting() and not _inspect_returning:
		_inspect_from = _cards[_inspected_offer].global_transform
		_inspect_to = _reward_body.global_transform * _homes[_inspected_offer]
		_inspect_weight = 0.0
		_inspect_returning = true
		_inspect_ceiling = _inspection_clearance(_inspect_from, _inspect_to)
		_clear_inspection_action()


func reward_inspecting() -> bool:
	return _inspected_offer >= 0


func inspection_open() -> bool:
	return reward_inspecting() and not _inspect_returning


func _animate_inspection(delta: float) -> void:
	if not reward_inspecting():
		return
	_inspect_weight = minf(1.0, _inspect_weight + delta / INSPECT_DURATION)
	if not _inspect_returning:
		_inspect_to = _inspection_view()
	var pose := CardTravel.carry_pose(_inspect_from, _inspect_to, _inspect_weight, _inspect_ceiling, _card_size())
	_cards[_inspected_offer].global_transform = pose
	if _inspect_returning and _inspect_weight >= 1.0:
		_cards[_inspected_offer].transform = _homes[_inspected_offer]
		_inspected_offer = -1
		_reward_focus = false


func pick(screen: Vector2) -> int:
	var target := preview(screen)
	if not _map_mode and target >= 0:
		return -2
	if target != -2:
		# A second click cannot consume the same offer during a scene transition.
		_claimed = true
		_picked = target
	return target


func is_map() -> bool:
	return _map_mode


func busy() -> bool:
	return _map_pending or _closing or _walking or _elapsed < _open_duration


func moving() -> bool:
	return _walking


func choice_point(index: int) -> Vector3:
	if _map_mode:
		return _body.to_global(_paper_local(_paper.points[index]))
	if index >= 0:
		return _cards[index].global_position
	return refusal_action.global_position


func inspect_cue(zoomed: bool) -> void:
	cue.emit("map_zoom" if zoomed else "map_back", _pilgrim.global_position)


func begin_forest_reveal(material: ShaderMaterial) -> float:
	_forest_sheet_material = _face.material_override
	_forest_sheet_next_pass = _forest_sheet_material.next_pass
	_forest_material = material
	# Keep the real paper, displacement, normals and grading untouched underneath.
	# This one temporary translucent pass disappears completely before removal.
	_forest_material.render_priority = -1
	_forest_material.next_pass = _forest_sheet_next_pass
	_forest_sheet_material.next_pass = _forest_material
	_forest_shadow_opacity = _map_key.shadow_opacity
	_map_key.shadow_opacity = 0.0
	for clip_material in _clip_materials:
		clip_material.set_shader_parameter("relief_visibility", 0.0)
	return _open_duration


func update_forest_reveal(dissolve: float) -> void:
	_forest_material.set_shader_parameter("roll_front", _scroll_state.near_y)
	_forest_material.set_shader_parameter("clip_origin", _body.global_position)
	_forest_material.set_shader_parameter("clip_axis", _body.global_basis.y.normalized())
	_map_key.shadow_opacity = _forest_shadow_opacity * dissolve
	# Reveal at the authored height, never compress X/Y or sink +Z into the
	# wavy paper. Brass feet, stamps, road clearances and all transforms stay put.
	for clip_material in _clip_materials:
		clip_material.set_shader_parameter("relief_visibility", dissolve)


func restore_forest_reveal() -> void:
	_forest_sheet_material.next_pass = _forest_sheet_next_pass
	_map_key.shadow_opacity = _forest_shadow_opacity
	for clip_material in _clip_materials:
		clip_material.set_shader_parameter("relief_visibility", 1.0)
	_forest_sheet_material = null
	_forest_sheet_next_pass = null
	_forest_material = null


func retract(weight: float) -> void:
	weight = clampf(weight, 0, 1)
	if not _closing:
		_clear_inspection_action()
		_closing = true
		_claimed = true
		_return_cards.clear()
		for card in _cards:
			_return_cards.append(card.global_transform)
		_collect_order.clear()
		for index in _cards.size():
			if index != _picked:
				_collect_order.append(index)
		_collect_order.sort_custom(func(a: int, b: int) -> bool:
			var a_height := _return_cards[a].origin.y
			var b_height := _return_cards[b].origin.y
			return a < b if is_equal_approx(a_height, b_height) else a_height > b_height)
		_reward_ceiling = 1.18
		for index in _collect_order:
			var home := _return_cards[index]
			_reward_ceiling = maxf(_reward_ceiling, home.origin.y + _card_size().length() * 0.5 + 0.08)
		if not _map_mode:
			_reward_clock = 0.0
			_reward_focus = false
			if _picked >= 0:
				_claim_camera_from = _camera.global_transform
				_claim_camera_fov = _camera.fov
				_claim_local = _claim_camera_from.affine_inverse() * _return_cards[_picked]
	if _map_mode:
		_pose_scroll(Folio.state(weight * retract_duration(), _folio_foe, true))
	else:
		_pose_reward(weight * retract_duration(), true)
	if weight >= 1.0:
		if _map_mode:
			folio_pose.emit({})
		hide()


func retract_duration() -> float:
	return Folio.retract_duration(_folio_foe) if _map_mode else _reward_duration(true)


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
	if not _map_mode:
		for index in _cards.size():
			var point := _plane_hit(_reward_body.global_transform * _homes[index], screen)
			if point != Vector2.INF and absf(point.x) <= _card_size().x * 0.5 \
					and absf(point.y) <= _card_size().y * 0.5:
				return index
		return -1 if refusal_action.hit(_camera, screen) else -2
	var point := _plane_hit(_body.global_transform, screen)
	if point == Vector2.INF:
		return -2
	var uv := Vector2(point.x / SHEET_SIZE.x + 0.5, 0.5 - point.y / SHEET_SIZE.y)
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
	if _map_pending:
		return
	if _map_mode:
		_pose_scroll(Folio.state(_elapsed, _folio_foe))
	else:
		_pose_reward(_elapsed, false)
	if _elapsed >= _open_duration:
		_opening_animated = false
		if _map_mode:
			folio_pose.emit({})


func _pose_scroll(state: Dictionary) -> void:
	_scroll_state = state
	var body := _body
	body.global_transform = state.pose
	_map_scroll.pose(state)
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
	var contact := float(state.contact)
	if _closing and not _closing_cued and float(state.far_spin) > 0.0:
		_closing_cued = true
		cue.emit("map_close", body.global_position)
	if _opening_animated or _closing:
		folio_pose.emit(state)
		if _opening_animated and not _folio_landed and contact >= 1.0:
			_folio_landed = true
			cue.emit("map_open", body.global_position)


func _reward_card_start(rank: int, collecting: bool) -> float:
	# Large reward faces take turns using the shared lift corridor.
	return REWARD_CAMERA_TIME + rank * TableTravel.CARRY_DURATION if collecting else \
			TableTravel.DEAL_START + rank * TableTravel.DEAL_DURATION


func _reward_cards_end(collecting: bool) -> float:
	var count := _paper.offers.size() - (1 if collecting and _picked >= 0 else 0)
	if count == 0:
		return REWARD_CAMERA_TIME
	return _reward_card_start(count - 1, collecting) \
			+ (TableTravel.CARRY_DURATION if collecting else TableTravel.DEAL_DURATION)


func _reward_duration(collecting: bool) -> float:
	if collecting and _paper.offers.size() == 1 and _picked >= 0:
		return REWARD_CAMERA_TIME
	return _reward_cards_end(collecting) + (TableTravel.DECK_COLLECT_DELAY
			+ TableTravel.DECK_RETRACT_DURATION if collecting else REWARD_CAMERA_TIME)


func _reward_stack_pose(level: int, collecting: bool) -> Transform3D:
	var rank := level + 1 if collecting else _cards.size() - level
	return Transform3D(Basis(Vector3.RIGHT, -PI * 0.5),
			REWARD_STACK + Vector3.UP * (rank * TableTravel.HAND_STEP))


func _pose_reward(time: float, collecting: bool) -> void:
	if collecting:
		_update_reward_focus(maxf(0.0, time - _reward_clock))
	var lift_start := _reward_cards_end(true) + TableTravel.DECK_COLLECT_DELAY
	var offset := _reward_lift * (TableTravel.weighted(
			(time - lift_start) / TableTravel.DECK_RETRACT_DURATION) if collecting else \
			TableTravel.weighted(1.0 - time / TableTravel.DECK_DURATION))
	_update_reward_controls()
	var packet_point := REWARD_STACK + Vector3.UP * offset
	if _opening_animated and _reward_clock < TableTravel.DECK_DURATION \
			and time >= TableTravel.DECK_DURATION:
		cue.emit("deck_land", packet_point)
	if collecting and not _collect_order.is_empty() and _reward_clock <= lift_start and time > lift_start:
		cue.emit("deck_lift", packet_point)
	for index in _cards.size():
		if collecting and index == _picked:
			_pose_claimed_reward(time)
			continue
		var rank := _collect_order.find(index) if collecting else index
		var home := _return_cards[index] if collecting else _reward_body.global_transform * _homes[index]
		var stack := _reward_stack_pose(rank, collecting)
		stack.origin.y += offset
		var start := _reward_card_start(rank, collecting)
		var duration := TableTravel.CARRY_DURATION if collecting else TableTravel.DEAL_DURATION
		var phase := clampf((time - start) / duration, 0.0, 1.0)
		_cards[index].global_transform = CardTravel.carry_pose(home if collecting else stack,
				stack if collecting else home, phase, _reward_ceiling, _card_size())
		if (_opening_animated or collecting) and _reward_clock <= start and time > start:
			cue.emit("card_lift", _cards[index].global_position)
		if (_opening_animated or collecting) and _reward_clock < start + duration \
				and time >= start + duration:
			cue.emit("card_stack" if collecting else "card_land", _cards[index].global_position)
	_reward_clock = time


func _pose_claimed_reward(time: float) -> void:
	var phase := clampf(time / REWARD_CAMERA_TIME, 0.0, 1.0)
	var weight := TableTravel.weighted(phase)
	var board_pose := _camera.get_parent_node_3d().global_transform * _board_pose
	# Match this frame's chapel camera, which advances after retract().
	var camera_pose := _claim_camera_from.interpolate_with(board_pose, weight)
	var fov := lerpf(_claim_camera_fov, _board_fov, weight)
	var distance := lerpf(-_claim_local.origin.z, minf(-_claim_local.origin.z, 0.36), weight)
	var local := _claim_local
	local.origin.z = -distance
	var lower_edge := -tan(deg_to_rad(fov) * 0.5) * distance - _card_size().y * 0.5 - 0.04
	local.origin.y = lerpf(_claim_local.origin.y, lower_edge, weight)
	_cards[_picked].global_transform = camera_pose * local
	# The entire face is below the lower frustum before it stops being drawn.
	_cards[_picked].visible = phase < 1.0
	if _reward_clock <= 0.0 and time > 0.0:
		cue.emit("card_lift", _cards[_picked].global_position)


func _map_profile() -> Dictionary:
	var profile := MAP_LIGHT_BASE.duplicate()
	if _map_mode:
		profile.merge(MAP_LIGHT_PROFILES[_paper.chapter - 1], true)
	return profile


func _set_map_lighting() -> void:
	var profile := _map_profile()
	_map_key.transform = Transform3D(Basis.IDENTITY, profile.source).looking_at(profile.focus, Vector3.UP)
	_map_key.light_color = profile.key_color
	_map_key.light_energy = profile.key_energy
	_map_key.spot_range = profile.range
	_map_key.spot_angle = profile.angle
	_map_key.spot_attenuation = profile.attenuation
	_map_key.spot_angle_attenuation = profile.angle_attenuation
	_map_key.shadow_bias = profile.shadow_bias
	_map_key.shadow_normal_bias = profile.normal_bias
	_map_key.light_size = profile.light_size
	_map_key.shadow_caster_mask = profile.caster_mask
	# Forest reveal captures this baseline and restores it afterward.
	_map_key.shadow_opacity = profile.shadow_opacity
	_map_fill.position = profile.fill_source
	_map_fill.light_color = profile.fill_color
	_map_fill.light_energy = profile.fill_energy
	_map_fill.omni_range = profile.fill_range
	_pilgrim_reflex.light_color = profile.reflex_color
	_pilgrim_reflex.light_energy = profile.reflex_energy


func _setup_map_lights() -> void:
	_map_key = SpotLight3D.new()
	_map_key.name = "DioramaWarmKey"
	_body.add_child(_map_key)
	_map_key.light_specular = 0.35
	_map_key.light_cull_mask = MAP_LAYER | PILGRIM_LAYER
	_map_key.light_volumetric_fog_energy = 0.0
	_map_key.shadow_enabled = true
	_map_key.hide()
	_map_fill = OmniLight3D.new()
	_map_fill.name = "DioramaStoneReflection"
	# Only the key casts miniature shadows; the fill profile follows the chapter.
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
	_pilgrim_reflex.omni_range = 1.40
	_pilgrim_reflex.omni_attenuation = 1.0
	_pilgrim_reflex.light_specular = 0.10
	_pilgrim_reflex.light_cull_mask = PILGRIM_LAYER
	_pilgrim_reflex.light_volumetric_fog_energy = 0.0
	_body.add_child(_pilgrim_reflex)
	_pilgrim_reflex.hide()
	_set_map_lighting()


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
			var existing := mesh.get_surface_override_material(surface) as ShaderMaterial
			if existing != null and existing.shader == MAP_SHADER:
				result.append(existing)
				continue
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


func _sheet_material() -> ShaderMaterial:
	var material := _face.material_override as ShaderMaterial
	if material == null:
		material = ShaderMaterial.new()
		material.shader = MAP_SHADER
	material.set_shader_parameter("ink_texture", _viewport.get_texture())
	var profile := _map_profile()
	for parameter: String in ["paper_tint", "paper_edge_tint", "paper_focus",
			"paper_margin", "paper_gain", "paper_far", "paper_fill_gain"]:
		material.set_shader_parameter(parameter, profile[parameter])
	return material


func _sheet_mesh() -> ArrayMesh:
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
				surface.add_vertex(Vector3((uv.x - 0.5) * SHEET_SIZE.x,
						(0.5 - uv.y) * SHEET_SIZE.y, curl))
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
	material.set_shader_parameter("illustration", CardFace.texture(id))
	material.set_shader_parameter("attention", 0.0)
	material.set_shader_parameter("mark_color", Color("#b9793a"))
	card.material_override = material
	var rect := RewardArt.card_rect(index, _paper.offers.size())
	var center := rect.get_center() / Vector2(RoutePaper.REWARD_SIZE)
	card.position = Vector3((center.x - 0.5) * REWARD_SIZE.x,
			(0.5 - center.y) * REWARD_SIZE.y, 0.0)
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
