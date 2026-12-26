extends Node3D

signal changed
signal finished
signal cue(action: String, point: Vector3)

const RunState := preload("res://scripts/run_state.gd")
const CardTable := preload("res://scripts/card_table.gd")
const CardFace := preload("res://scripts/card_face.gd")
const InspectAction := preload("res://scripts/inspect_action.gd")
const Style := preload("res://scripts/chapter_style.gd")
const Props := preload("res://scripts/event_props.gd")
const Motion := preload("res://scripts/event_motion.gd")
const TableTravel := preload("res://scripts/card_table_view.gd")
const CARD := preload("res://shaders/event_card.gdshader")
const PAGE_SIZE := 5
const CARD_SIZE := Vector2(0.15, 0.2175)
const LEAVE_SIZE := Vector2(0.33, 0.33 / InspectAction.ASPECT_RATIO)
const INSPECTION_ACTION_SIZE := Vector2(0.275, 0.275 / InspectAction.ASPECT_RATIO)

var _camera: Camera3D
var _board_pose := Transform3D.IDENTITY
var _board_fov := 0.0
var _run: RunState
var _assembly: Node3D
var _props: Props
var _deck_root: Node3D
var _result_root: Node3D
var _cards: Array[MeshInstance3D] = []
var _result_cards: Array[MeshInstance3D] = []
var _card_paper := Color.WHITE
var _background_weight := -1.0
var _targets: Array[Dictionary] = []
var _labels: Dictionary = {}
var _actions: Dictionary = {}
var _choices: Array[int] = []
var _collection: Array[String] = []
var _preview: Dictionary = {}
var _kind := ""
var _chapter := 1
var _option := 0
var _page := 0
var _phase := ""
var _age := 0.0
var _present_frame := 0
var _opening_pending := false
var _accepted := false
var _hover := ""
var _press := ""
var _press_at := Vector2.ZERO
var _input_allowed := false
var _font := SystemFont.new()
var _inspected: MeshInstance3D
var _inspect_from := Transform3D.IDENTITY
var _inspect_to := Transform3D.IDENTITY
var _inspect_clock := 0.0
var _inspect_return := false
var _inspect_close_pending := false
var _inspection: Node3D
var inspection_action: InspectAction
var _inspection_variants: Array[MeshInstance3D] = []
var _inspection_seals: Array[Node3D] = []
var _variant_clock := 0.0
var _note := ""
var _inspect_landing: MeshInstance3D
var _inspect_index := -1
var _inspect_clearance := 0.035
var _inspect_selection := 0.0
var _inspect_outcome := 0.0
var _inspect_dimming := 0.0
var _pending_step := false
var _pending_finish := false
var _draft_choices: Array[int] = []
var _draft_option := 0
var _draft_preview: Dictionary = {}
var _draft_valid := false
var _draft_role := ""
var _finish_card_homes: Array[Transform3D] = []
var _packet: Node3D
var _packet_home := Transform3D.IDENTITY
var _packet_lift := 0.0
var _instruments: Array[Dictionary] = []
var _travel_cards: Array[MeshInstance3D] = []
var _travel_homes: Array[Transform3D] = []
var _travel_stacks: Array[Transform3D] = []
var _travel_chests: Array[bool] = []
var _carry_ceiling := 1.18
var _collecting := false
var _cards_start := 0.0
var _cards_end := 0.0
var _hinge_start := 0.0
var _props_start := 0.0
var _opening_duration := 0.0
var _closing_duration := 0.0
var _pending_page := 0
var _selection_moves: Array[Dictionary] = []
var _selection_clock := 1.0
var _prepare_stage := 3
var _prepare_cards: Array[String] = []
var _prepare_textures: Array[Texture2D] = []
var _prepare_bases: Array[String] = []
var _prepare_seals: Array[String] = []
var _prepare_base_cursor := 0
var _prepare_seal_cursor := 0
var _prepare_cursor := 0
var _prepare_nodes: Array[Dictionary] = []
var _prepare_node_cursor := 0
var _surface_warmup: Node3D


func setup(camera: Camera3D, board_pose: Transform3D, board_fov: float) -> void:
	_camera = camera
	_board_pose = board_pose
	_board_fov = board_fov
	_font.font_names = PackedStringArray(["Georgia", "Times New Roman", "Times"])
	_font.font_italic = true
	hide()
	_warm_surfaces()


func _warm_surfaces() -> void:
	_surface_warmup = Node3D.new()
	_surface_warmup.name = "EventSurfaceWarmup"
	_surface_warmup.hide()
	add_child(_surface_warmup)
	var props := Props.new()
	_surface_warmup.add_child(props)
	props.setup("altar", 1)
	var quad := QuadMesh.new()
	quad.size = CARD_SIZE
	var material := ShaderMaterial.new()
	material.shader = CARD
	var face := CardFace.texture("moss_wolf")
	material.set_shader_parameter("illustration", face)
	material.set_shader_parameter("outcome", face)
	props.part(_surface_warmup, quad, Vector3.ZERO, material)
	props.part(_surface_warmup, quad, Vector3.ZERO, material).transparency = 0.5
	var edge := BoxMesh.new()
	edge.size = Vector3(CARD_SIZE.x, CARD_SIZE.y, 0.002)
	var edge_material := StandardMaterial3D.new()
	edge_material.albedo_color = Style.palette(1).paper.darkened(0.2)
	edge_material.roughness = 0.94
	props.part(_surface_warmup, edge, Vector3.ZERO, edge_material)
	var action := InspectAction.new()
	_surface_warmup.add_child(action)
	action.setup("Уйти без сделки", LEAVE_SIZE, Props.LAYER)


func present(run: RunState, animate: bool) -> void:
	if _phase == "preparing" and _run == run:
		while _prepare_stage < 3:
			_advance_preparation(true)
		_phase = "opening" if animate else "ready"
		_age = 0.0
		_present_frame = Engine.get_process_frames()
		_opening_pending = animate
		show()
		_apply_pose()
		return
	_construct(run, "opening" if animate else "ready")


func prepare(run: RunState) -> void:
	if _phase == "preparing" and _run == run:
		return
	reset()
	_run = run
	_phase = "preparing"
	_prepare_cards.assign(run.event_cards())
	for id: String in run.event_preview().after:
		if id not in _prepare_cards:
			_prepare_cards.append(id)
	for id in _prepare_cards:
		if not CardTable.modified(id):
			continue
		var base := CardTable.base_id(id)
		if base not in _prepare_bases:
			_prepare_bases.append(base)
		var seals := CardTable.seals(id)
		if seals != CardTable.seals(base):
			for seal in seals:
				var source: String = CardFace.SEAL_CARDS.get(seal, seal)
				if source not in _prepare_bases:
					_prepare_bases.append(source)
				if seal not in _prepare_seals:
					_prepare_seals.append(seal)
	_prepare_stage = 0


func _process(_delta: float) -> void:
	if _phase == "preparing" and _prepare_stage < 3 and not get_tree().paused:
		_advance_preparation(false)


func _advance_preparation(unlimited: bool) -> void:
	if _prepare_stage == 0:
		# Image readback/resizing, seal extraction and final texture upload each
		# get a separate frame instead of one cold modified-face stall.
		while _prepare_base_cursor < _prepare_bases.size():
			var base := _prepare_bases[_prepare_base_cursor]
			_prepare_base_cursor += 1
			if not CardFace._base_images.has(base):
				CardFace._base_image(base)
				return
		while _prepare_seal_cursor < _prepare_seals.size():
			var seal := _prepare_seals[_prepare_seal_cursor]
			_prepare_seal_cursor += 1
			if not CardFace._seals.has(seal):
				CardFace._seal(seal)
				return
		if _prepare_cursor < _prepare_cards.size():
			_prepare_textures.append(CardFace.texture(_prepare_cards[_prepare_cursor]))
			_prepare_cursor += 1
		else:
			_prepare_stage = 1
	elif _prepare_stage == 1:
		var run := _run
		var textures: Array[Texture2D] = _prepare_textures.duplicate()
		_construct(run, "preparing")
		_prepare_textures = textures
	elif _prepare_stage == 2:
		var start := Time.get_ticks_usec()
		var count := 0
		while _prepare_node_cursor < _prepare_nodes.size() and (
				unlimited or (count < 12 and Time.get_ticks_usec() - start < 3000)):
			var item := _prepare_nodes[_prepare_node_cursor]
			item.parent.add_child(item.node)
			_prepare_node_cursor += 1
			count += 1
		if _prepare_node_cursor == _prepare_nodes.size():
			_prepare_nodes.clear()
			_prepare_node_cursor = 0
			_prepare_stage = 3
			if is_instance_valid(_surface_warmup):
				_surface_warmup.queue_free()
				_surface_warmup = null


func _detach_preparation(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		_prepare_nodes.append({"parent": node, "node": child})
		_detach_preparation(child)


func _construct(run: RunState, phase: String) -> void:
	reset()
	_run = run
	_kind = run.kind()
	_chapter = run.chapter
	_card_paper = Style.palette(_chapter).paper.darkened(0.2)
	_collection.assign(run.event_cards())
	if phase != "preparing":
		for id in _collection:
			_prepare_textures.append(CardFace.texture(id))
	_choices.assign(run.event_choices)
	_option = run.event_option
	# Page numbers never replace the model's full-collection indices.
	if not _choices.is_empty():
		_page = _choices.back() / PAGE_SIZE
	_phase = phase
	_age = 0.0
	_present_frame = Engine.get_process_frames()
	_opening_pending = phase == "opening"
	_assembly = Node3D.new()
	_assembly.name = "EventObjects"
	_assembly.position.y = Motion.TABLE_Y
	if phase != "preparing":
		add_child(_assembly)
	_props = Props.new()
	_props.name = "Physical_%s" % _kind
	_assembly.add_child(_props)
	_props.setup(_kind, _chapter)
	_deck_root = Node3D.new()
	_deck_root.name = "CollectionOfRealCopies"
	_assembly.add_child(_deck_root)
	_result_root = Node3D.new()
	_result_root.name = "BeforeAndAfter"
	_assembly.add_child(_result_root)
	_build_packet()
	_build_inscriptions()
	_refresh()
	_plan_placement()
	visible = phase != "preparing"
	_apply_pose()
	if phase == "preparing":
		_detach_preparation(_assembly)
		add_child(_assembly)
		_prepare_stage = 2


func reset() -> void:
	hide()
	_input_allowed = false
	_press = ""
	_hover = ""
	for index in range(_prepare_node_cursor, _prepare_nodes.size()):
		(_prepare_nodes[index].node as Node).queue_free()
	_prepare_nodes.clear()
	_prepare_node_cursor = 0
	_prepare_cards.clear()
	_prepare_textures.clear()
	_prepare_bases.clear()
	_prepare_seals.clear()
	_prepare_base_cursor = 0
	_prepare_seal_cursor = 0
	_prepare_cursor = 0
	_prepare_stage = 3
	if is_instance_valid(_inspected):
		_inspected.hide()
		_inspected.queue_free()
	_inspected = null
	_inspect_landing = null
	inspection_action = null
	_inspection_variants.clear()
	_variant_clock = 0.0
	for mark in _inspection_seals:
		if is_instance_valid(mark):
			mark.queue_free()
	_inspection_seals.clear()
	_note = ""
	_draft_choices.clear()
	_draft_preview = {}
	_draft_role = ""
	_pending_step = false
	_pending_finish = false
	_inspect_return = false
	_inspect_close_pending = false
	_inspect_clock = 0.0
	_inspect_dimming = 0.0
	if is_instance_valid(_inspection):
		_inspection.hide()
		_inspection.queue_free()
	_inspection = null
	if is_instance_valid(_assembly):
		_assembly.hide()
		_assembly.queue_free()
	_assembly = null
	_props = null
	_cards.clear()
	_result_cards.clear()
	_background_weight = -1.0
	_targets.clear()
	_labels.clear()
	_actions.clear()
	_finish_card_homes.clear()
	_packet = null
	_instruments.clear()
	_travel_cards.clear()
	_travel_homes.clear()
	_travel_stacks.clear()
	_travel_chests.clear()
	_selection_moves.clear()
	_selection_clock = 1.0
	_collecting = false
	_choices.clear()
	_collection.clear()
	_preview = {}
	_phase = ""
	_age = 0.0
	_opening_pending = false
	_page = 0
	_accepted = false
	_run = null


func cancel_press() -> void:
	_press = ""


func update(delta: float, allow_input: bool) -> void:
	if not visible or _assembly == null or _phase == "preparing":
		return
	var dt := maxf(delta, 0.0)
	if _opening_pending:
		_opening_pending = false
		if Engine.get_process_frames() == _present_frame:
			dt = 0.0
	_age += dt
	var pose_phase := _phase
	var selecting := _selection_clock < 1.0
	_apply_pose()
	_animate_selection(dt)
	_emit_timed_cues(_age - dt, _age)
	if _phase == "opening" and _age >= _opening_duration:
		_phase = "ready"
		_age = 0.0
	elif _phase == "effect" and _age >= Motion.EFFECT_DURATION:
		_begin_closing()
	elif _phase == "closing" and _age >= _closing_duration:
		hide()
		finished.emit()
		return
	elif _phase == "page_collect" and _age >= _cards_end:
		_page = _pending_page
		_refresh_deck()
		_plan_cards(false, true)
		_phase = "page_deal"
		_age = 0.0
	elif _phase == "page_deal" and _age >= _cards_end + Motion.CAMERA_DURATION:
		_phase = "ready"
		_age = 0.0
	# Cues and closing plans need the old phase's final pose first; controls
	# also need a refresh on the frame that selection finishes.
	if _phase != pose_phase or (selecting and _selection_clock >= 1.0):
		_apply_pose()
	elif selecting and _phase == "effect":
		# The return can finish before selection; keep its cues' moving poses,
		# then restore the effect's captured homes as the second pose used to.
		_effect_cards()
	_input_allowed = allow_input and _phase == "ready" and _selection_clock >= 1.0
	if not _input_allowed:
		cancel_press()
	if _inspected != null:
		_update_inspection(dt)
		_hover = ""
	elif _input_allowed:
		_hover = _target_at(get_viewport().get_mouse_position())
	else:
		_hover = ""
	if _inspected != null and not _inspect_return and _inspection != null:
		var pointer := get_viewport().get_mouse_position()
		inspection_action.set_hovered(_inspection_ready() and inspection_action.hit(_camera, pointer))
	_attention()


func _emit_timed_cues(previous: float, current: float) -> void:
	if _phase in ["opening", "closing"]:
		for item in _instruments:
			var start: float = item.start if _phase == "opening" else _props_start + item.start
			var edge: float = start + item.duration if _phase == "opening" else start
			if previous <= edge and current > edge:
				cue.emit(String(item.node.get_meta("contact")) + ("_land" if _phase == "opening" else "_lift"),
					item.node.global_position)
		var packet_edge := TableTravel.DECK_DURATION if _phase == "opening" else _cards_end + 0.05
		if previous <= packet_edge and current > packet_edge:
			cue.emit("deck_land" if _phase == "opening" else "deck_lift", _packet.global_position)
		if _kind == "confession":
			var hinge_edge := _hinge_start + Motion.HINGE_DURATION
			if previous <= hinge_edge and current > hinge_edge:
				cue.emit("book_open" if _phase == "opening" else "book_close", _props.global_position)
	if _phase in ["opening", "closing", "page_collect", "page_deal"]:
		for index in _travel_cards.size():
			var start := _cards_start + index * _card_stagger()
			if previous <= start and current > start:
				cue.emit("card_lift", _travel_cards[index].global_position)
			var end := start + _card_duration()
			if previous <= end and current > end:
				cue.emit("card_stack" if _collecting else "card_land", _travel_cards[index].global_position)
	if _kind == "altar" and _phase == "effect" and previous < 0.98 and current >= 0.98:
		cue.emit("bell_land", _props.stamp.global_position)
	elif _kind == "sacrifice" and _phase == "effect" and previous < 0.37 and current >= 0.37:
		cue.emit("bowl_ignite", _props.flame_light.global_position)


func input_event(event: InputEvent) -> void:
	if not visible or not _input_allowed:
		return
	if event is InputEventMouseMotion:
		if not _press.is_empty() and event.position.distance_to(_press_at) > 16.0:
			_press = ""
		return
	if not event is InputEventMouseButton:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		_press = ""
		if _inspected != null:
			_return_inspection()
		elif not _choices.is_empty():
			_undo_step()
		get_viewport().set_input_as_handled()
		return
	if _inspected != null:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_inspection_input(event)
		get_viewport().set_input_as_handled()
		return
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if event.pressed:
			_turn_page(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		get_viewport().set_input_as_handled()
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		var target := _target_at(event.position)
		var card := _target_card(target)
		if card != null:
			cancel_press()
			_inspect(card)
			get_viewport().set_input_as_handled()
			return
		_press = target
		_press_at = event.position
	else:
		var key := _press
		_press = ""
		if not key.is_empty() and key == _target_at(event.position):
			_activate(key)
	get_viewport().set_input_as_handled()


func camera_weight() -> float:
	if not visible:
		return 0.0
	if _phase == "opening":
		return Motion.blend(_cards_end, _opening_duration, _age)
	if _phase in ["closing", "page_collect"]:
		return 1.0 - Motion.blend(0.0, Motion.CAMERA_DURATION, _age)
	if _phase == "page_deal":
		return Motion.blend(_cards_end, _cards_end + Motion.CAMERA_DURATION, _age)
	return 0.0 if _phase == "preparing" else 1.0


func _inspection_ready() -> bool:
	return _inspected != null and not _inspect_return and _inspect_clock >= 1.0 and (
		_inspection_variants.size() < 2 or _variant_clock >= 1.0)


func inspection_note() -> String:
	if not _inspection_ready():
		return ""
	return _note


func can_open_book(screen: Vector2) -> bool:
	return visible and _input_allowed and _inspected == null and _target_at(screen).is_empty()


func _build_inscriptions() -> void:
	_button("previous", "‹", Vector3(-0.483, 0.0004, 0.23), Vector2(0.044, 0.054))
	_button("next", "›", Vector3(0.483, 0.0004, 0.23), Vector2(0.044, 0.054))
	_button("leave", "Уйти без сделки", Vector3(0, 0.0004, 0.420), LEAVE_SIZE)
	if _kind == "confession":
		for option in (2 if _chapter == 1 else 1):
			var page := _props.condition_pages[option]
			var label := _page_ink(page)
			var key := "option:%d" % option
			_labels[key] = label
			_register(key, page, Props.CONDITION_SIZE)


func _refresh() -> void:
	_preview = _run.event_preview()
	_refresh_options()
	_refresh_deck()
	_refresh_result()


func _refresh_options() -> void:
	var captions: Array[String] = []
	if _kind == "confession":
		if _chapter == 1:
			captions.assign(["+2 силы\nза −2 здоровья", "+1 здоровья\nдвум картам"])
		elif _chapter == 2:
			captions.assign(["Одна свеча\nза сожжённую карту"])
		else:
			captions.assign(["−1 цены\nза все печати"])
	for index in captions.size():
		var label: Label3D = _labels["option:%d" % index]
		label.text = captions[index]
		label.modulate = Color("#5e211b") if index == _option else Color("#30271d")
		label.set_meta("idle_color", label.modulate)
		_props.set_vow_state(index, index == _option, false)


func _refresh_deck() -> void:
	_background_weight = -1.0
	for child in _deck_root.get_children():
		_deck_root.remove_child(child)
		child.queue_free()
	_cards.clear()
	_targets = _targets.filter(func(target: Dictionary) -> bool:
		return not String(target.key).begins_with("card:"))
	var first := _page * PAGE_SIZE
	var count := mini(PAGE_SIZE, _collection.size() - first)
	for slot in count:
		var index := first + slot
		var x := (slot - (count - 1) * 0.5) * 0.18
		if _kind == "treasury":
			continue
		var card := _card(_deck_root, _collection[index], Vector3(x, 0.0033, 0.23), CARD_SIZE)
		card.name = "EventCopy_%d" % index
		card.set_meta("index", index)
		card.set_meta("after", false)
		card.set_meta("key", "card:%d" % index)
		card.visible = index not in _choices
		_cards.append(card)
		_register("card:%d" % index, card, CARD_SIZE, card)
	var pages := maxi(1, ceili(float(_collection.size()) / PAGE_SIZE))
	_button_state("previous", pages > 1, _page > 0)
	_button_state("next", pages > 1, _page + 1 < pages)


func _refresh_result() -> void:
	if _kind == "treasury" and not _result_cards.is_empty():
		return
	_background_weight = -1.0
	for child in _result_root.get_children():
		_result_root.remove_child(child)
		child.queue_free()
	_result_cards.clear()
	_targets = _targets.filter(func(target: Dictionary) -> bool:
		return not String(target.key).begins_with("result:") and not String(target.key).begins_with("offer:"))
	if _kind == "treasury":
		_treasury_offers()
		return
	if _choices.is_empty():
		return
	var after: Array = _preview.after
	match _kind:
		"altar":
			_result(_collection[_choices[0]], 0, _choices[0],
				after[0] if not after.is_empty() and _preview.valid else "")
		"sacrifice", "ritual":
			_result(_collection[_choices[0]], 0, _choices[0])
			if _kind == "ritual" and _choices.size() > 1:
				var transferred: bool = not after.is_empty() and _preview.valid
				_result(_collection[_choices[1]], 1, _choices[1],
					after[0] if transferred else "")
		"confession":
			if _choices.size() == 2:
				for index in 2:
					_result(_collection[_choices[index]],
						index,
						_choices[index], after[index] if _preview.valid else "")
			else:
				var pair_first := _chapter == 1 and _option == 1
				_result(_collection[_choices[0]],
					0 if pair_first else 1,
					_choices[0], after[0] if not after.is_empty() and _preview.valid else "")


func _treasury_offers() -> void:
	for index in mini(3, _collection.size()):
		var card := _card(_result_root, _collection[index],
			Vector3((index - 1) * 0.18, 0.0033, 0.23), CARD_SIZE)
		var key := "offer:%d" % index
		card.set_meta("index", index)
		card.set_meta("after", false)
		card.set_meta("key", key)
		_result_cards.append(card)
		_register(key, card, CARD_SIZE, card)


func _result(id: String, slot: int, index: int, after_id: String = "") -> void:
	var card := _card(_result_root, id, Vector3.ZERO, CARD_SIZE)
	card.transform = _props.selection_pose(slot)
	var key := "result:%d" % _result_cards.size()
	card.set_meta("key", key)
	card.set_meta("index", index)
	card.set_meta("after", not after_id.is_empty())
	card.set_meta("after_id", after_id)
	_result_cards.append(card)
	_register(key, card, CARD_SIZE, card)
	if after_id.is_empty() or _kind not in ["altar", "ritual"]:
		return
	var seal := ""
	var rect := CardFace.ALTAR_MARK_RECT
	if _kind == "ritual":
		var after := CardTable.seals(after_id)
		seal = after.back()
		rect = CardFace.seal_rect(after.size() - 1, after.size())
	var imprint := CardFace.imprint_texture(seal)
	if imprint != null:
		var material := card.material_override as ShaderMaterial
		material.set_shader_parameter("imprint_mask", imprint)
		var imprint_rect := Vector4(
			rect.position.x / 640.0, rect.position.y / 928.0,
			rect.size.x / 640.0, rect.size.y / 928.0)
		card.set_meta("imprint_rect", imprint_rect)


func _select(choices: Array[int], option: int, explicit_seal: bool = false) -> void:
	if _phase != "ready" or _selection_clock < 1.0:
		return
	if _kind == "ritual":
		var old_donor := -1 if _choices.is_empty() else _choices[0]
		var new_donor := -1 if choices.is_empty() else choices[0]
		if (old_donor != new_donor and not explicit_seal) or choices.is_empty():
			option = 0
	var selection_changed: bool = choices != _choices or option != _option
	if not selection_changed:
		return
	var sources: Dictionary = {}
	for card in _cards + _result_cards:
		if card.visible:
			sources[int(card.get_meta("index"))] = {"pose": card.transform, "id": card.get_meta("id")}
	if not _run.event_select(choices, option):
		return
	_choices.assign(choices)
	_option = option
	changed.emit()
	_refresh()
	_selection_moves.clear()
	var arrivals: Array[Dictionary] = []
	var remaining: Array[int] = []
	for card in _cards + _result_cards:
		var index: int = card.get_meta("index")
		if not card.visible:
			continue
		remaining.append(index)
		if sources.has(index) and not card.transform.is_equal_approx(sources[index].pose):
			var move := {"card": card, "from": sources[index].pose, "to": card.transform, "temporary": false}
			if card in _result_cards:
				arrivals.append(move)
			else:
				_selection_moves.append(move)
			card.transform = sources[index].pose
	for index: int in sources:
		if index in remaining:
			continue
		var card := _card(_deck_root, sources[index].id, Vector3.ZERO, CARD_SIZE)
		card.transform = sources[index].pose
		var stack := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5),
			_packet_home.origin + Vector3(0, 0.0224 + TableTravel.HAND_STEP, 0))
		_selection_moves.append({"card": card, "from": card.transform, "to": stack, "temporary": true})
	# Vacate old slots before a retained card moves into one of them, including
	# a deselected copy that must return to the packet from another page.
	_selection_moves.append_array(arrivals)
	_selection_clock = 0.0 if not _selection_moves.is_empty() else 1.0
	if _selection_clock < 1.0:
		_input_allowed = false
	cue.emit("select", _assembly.global_position)


func _activate(key: String) -> void:
	if key.begins_with("card:") or key.begins_with("offer:") or key.begins_with("result:"):
		_inspect(_target_card(key))
	elif key.begins_with("option:"):
		if not _button_enabled(key):
			return
		var option := int(key.get_slice(":", 1))
		var choices: Array[int] = _choices.duplicate()
		if _kind == "confession" and option == 0 and choices.size() > 1:
			choices.resize(1)
		_select(choices, option)
	elif key == "leave":
		_complete(false)
	elif key == "previous":
		_turn_page(-1)
	elif key == "next":
		_turn_page(1)


func _turn_page(direction: int) -> void:
	if _phase != "ready" or _selection_clock < 1.0 or _inspected != null:
		return
	var last := maxi(0, ceili(float(_collection.size()) / PAGE_SIZE) - 1)
	var next := clampi(_page + direction, 0, last)
	if next != _page:
		_pending_page = next
		_plan_cards(true, true)
		_cards_start = Motion.COLLECT_START
		_cards_end += _cards_start
		_phase = "page_collect"
		_age = 0.0
		_input_allowed = false
		cancel_press()
		cue.emit("book_turn" if _kind == "confession" else "select", _props.global_position)


func _complete(accept: bool) -> void:
	if _phase != "ready" or not _run.finish_event(accept):
		return
	# Notify the scene before any presentation-only effect. Persistence and its
	# possible errors belong to the scene, not to the visual confirmation.
	_accepted = accept
	_phase = "effect" if accept else "closing"
	_age = 0.0
	_input_allowed = false
	_press = ""
	_hover = ""
	_finish_card_homes.clear()
	for card in _result_cards:
		_finish_card_homes.append(card.transform)
	changed.emit()
	_table_controls(false)
	if not accept:
		_begin_closing()


func _table_controls(shown: bool) -> void:
	shown = shown and _selection_clock >= 1.0
	for target in _targets:
		if target.card == null:
			_button_state(target.key, shown, shown)
	if shown:
		var pages := maxi(1, ceili(float(_collection.size()) / PAGE_SIZE))
		_button_state("previous", pages > 1, _page > 0)
		_button_state("next", pages > 1, _page + 1 < pages)


func _inspection_background(weight: float) -> void:
	if weight == _background_weight:
		return
	_background_weight = weight
	var color := _card_paper.darkened(weight * 0.5)
	for card in _cards + _result_cards:
		(card.material_override as ShaderMaterial).set_shader_parameter("dimming", weight)
		var edge: StandardMaterial3D = card.get_meta("edge_material")
		edge.albedo_color = color


func _build_packet() -> void:
	_packet = Node3D.new()
	_packet.name = "EventDeck"
	_packet.position = Vector3(0.61, 0, 0.04)
	_assembly.add_child(_packet)
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Style.palette(_chapter).paper.darkened(0.25)
	paper.roughness = 0.94
	_props.box(_packet, Vector3(0, 0.0096, 0),
		Vector3(CARD_SIZE.x, 0.0192, CARD_SIZE.y), paper)
	var top := _card(_packet, "main_back", Vector3(0, 0.0224, 0), CARD_SIZE, true)
	top.name = "DeckTop"
	_packet_home = _packet.transform


func _assembly_world() -> Transform3D:
	return global_transform * _assembly.transform


func _plan_placement() -> void:
	_instruments.clear()
	_carry_ceiling = Motion.TABLE_Y + 0.40
	var camera_pose := _camera.get_parent_node_3d().global_transform * _board_pose
	_props.opening(0.0)
	var bounds: Array[AABB] = []
	for node in _props.instruments:
		bounds.append(TableTravel.visual_bounds(node))
	_props.opening(1.0)
	var landed := 0.0
	for index in _props.instruments.size():
		var node := _props.instruments[index]
		var envelope := bounds[index].merge(TableTravel.visual_bounds(node))
		var world_bounds := _assembly_world() * (node.transform * envelope)
		var duration := Motion.PROP_DURATION
		if node.get_meta("contact") == "bell":
			duration = TableTravel.DECK_DURATION
		elif node.get_meta("contact") == "deck":
			duration = TableTravel.DECK_RETRACT_DURATION
		var start := index * Motion.PROP_STAGGER
		_instruments.append({"node": node, "home": node.transform, "start": start, "duration": duration,
			"lift": TableTravel.overhead_lift(world_bounds, camera_pose, _board_fov)})
		_carry_ceiling = maxf(_carry_ceiling, world_bounds.end.y + 0.10)
		landed = maxf(landed, start + duration)
	_hinge_start = landed
	var open_hinge := Motion.HINGE_DURATION if _kind in ["confession", "treasury"] else 0.0
	_plan_cards(false)
	_cards_start = maxf(TableTravel.DEAL_START, landed + open_hinge + 0.04)
	_cards_end += _cards_start
	_opening_duration = _cards_end + Motion.CAMERA_DURATION
	var packet_bounds := _packet_home * TableTravel.visual_bounds(_packet)
	for index in _travel_cards.size():
		if not _travel_chests[index]:
			packet_bounds = packet_bounds.merge(_travel_stacks[index] * TableTravel.visual_bounds(_travel_cards[index]))
	_packet_lift = TableTravel.overhead_lift(_assembly_world() * packet_bounds, camera_pose, _board_fov)


func _plan_cards(collecting: bool, page_only: bool = false) -> void:
	_collecting = collecting
	_travel_cards.clear()
	_travel_homes.clear()
	_travel_stacks.clear()
	_travel_chests.clear()
	for card in _cards + ([] if page_only else _result_cards):
		if card.visible:
			_travel_cards.append(card)
	if collecting:
		_travel_cards.sort_custom(func(a: MeshInstance3D, b: MeshInstance3D) -> bool:
			return a.position.y > b.position.y)
	var levels := [0, 0]
	for index in _travel_cards.size():
		var card := _travel_cards[index]
		var chest := _kind == "treasury" and (not collecting or (
			not _accepted or int(card.get_meta("index")) not in _choices))
		var pile := 1 if chest else 0
		levels[pile] += 1
		var level: int = levels[pile] if collecting else _travel_cards.size() - index
		var stack := _props.transform * _props.chest_stack_pose(level) if chest else Transform3D(
			Basis(Vector3.RIGHT, -PI * 0.5),
			_packet_home.origin + Vector3(0, 0.0224 + level * TableTravel.HAND_STEP, 0))
		_travel_homes.append(card.transform)
		_travel_stacks.append(stack)
		_travel_chests.append(chest)
	_cards_start = 0.0
	_cards_end = 0.0 if _travel_cards.is_empty() else _card_duration() + (
		_travel_cards.size() - 1) * _card_stagger()


func _card_duration() -> float:
	return TableTravel.CARRY_DURATION if _collecting else TableTravel.DEAL_DURATION


func _card_stagger() -> float:
	return TableTravel.CARRY_STAGGER if _collecting else TableTravel.DEAL_STAGGER


func _carry(from: Transform3D, to: Transform3D, phase: float) -> Transform3D:
	var world := _assembly_world()
	return world.affine_inverse() * Motion.carry_pose(world * from, world * to, phase, _carry_ceiling, CARD_SIZE)


func _animate_cards(packet_away: float) -> void:
	for index in _travel_cards.size():
		var stack := _travel_stacks[index]
		if _travel_chests[index]:
			var instrument := _instruments[0]
			var instrument_home: Transform3D = instrument.home
			stack.origin.y += instrument.node.position.y - instrument_home.origin.y
		else:
			stack.origin.y += _packet_lift * packet_away
		var home := _travel_homes[index]
		var progress := clampf((_age - _cards_start - index * _card_stagger()) / _card_duration(), 0.0, 1.0)
		_travel_cards[index].transform = _carry(home if _collecting else stack,
			stack if _collecting else home, progress)


func _begin_closing() -> void:
	_phase = "closing"
	_age = 0.0
	_plan_cards(true)
	_cards_start = Motion.COLLECT_START
	_cards_end += _cards_start
	_hinge_start = _cards_end + 0.03
	_props_start = _hinge_start + (Motion.HINGE_DURATION if _kind in ["confession", "treasury"] else 0.0) + 0.04
	_closing_duration = _cards_end + 0.05 + TableTravel.DECK_RETRACT_DURATION
	for item in _instruments:
		_closing_duration = maxf(_closing_duration, _props_start + item.start + item.duration)


func _animate_selection(delta: float) -> void:
	if _selection_clock >= 1.0:
		return
	var count := _selection_moves.size()
	var previous := _selection_clock * count
	_selection_clock = minf(1.0, _selection_clock + delta / (TableTravel.PLAY_DURATION * count))
	var clock := _selection_clock * count
	for index in count:
		if clock <= index or previous >= index + 1:
			continue
		var move := _selection_moves[index]
		move.card.transform = _carry(move.from, move.to, clampf(clock - index, 0.0, 1.0))
		if previous <= index:
			cue.emit("card_lift", move.card.global_position)
		if clock >= index + 1:
			cue.emit("card_stack" if move.temporary else "card_land", move.card.global_position)
			if move.temporary:
				move.card.hide()
				move.card.queue_free()
	if _selection_clock >= 1.0:
		_selection_moves.clear()


func _apply_pose() -> void:
	var opening := _phase in ["opening", "preparing"]
	var closing := _phase == "closing"
	for item in _instruments:
		var away := 0.0
		if opening:
			away = 1.0 - Motion.blend(item.start, item.start + item.duration, _age)
		elif closing:
			away = Motion.blend(_props_start + item.start,
				_props_start + item.start + item.duration, _age)
		var home: Transform3D = item.home
		home.origin.y += float(item.lift) * away
		item.node.transform = home
	var packet_away := 0.0
	if opening:
		packet_away = 1.0 - Motion.blend(0.0, TableTravel.DECK_DURATION, _age)
	elif closing:
		packet_away = Motion.blend(_cards_end + 0.05, _cards_end + 0.05 + TableTravel.DECK_RETRACT_DURATION, _age)
	_packet.transform = _packet_home
	_packet.position.y += _packet_lift * packet_away
	var hinge := 1.0
	if opening:
		hinge = Motion.blend(_hinge_start, _hinge_start + Motion.HINGE_DURATION, _age)
	elif closing:
		hinge = 1.0 - Motion.blend(_hinge_start, _hinge_start + Motion.HINGE_DURATION, _age)
	_props.opening(hinge)
	_props.effect(_age if _phase == "effect" else -1.0)
	if _phase in ["opening", "preparing", "closing", "page_collect", "page_deal"]:
		_animate_cards(packet_away)
	if _phase == "effect":
		_effect_cards()
	_table_controls(_phase == "ready" and _inspected == null and _selection_clock >= 1.0)


func _effect_cards() -> void:
	for index in _result_cards.size():
		var card := _result_cards[index]
		var home := _finish_card_homes[index]
		card.transform = home
		var material := card.material_override as ShaderMaterial
		var reveal := 1.55 if _kind == "ritual" else 1.0
		var after_id: String = card.get_meta("after_id", "")
		if not after_id.is_empty() and _age >= reveal and not card.get_meta("effect_applied", false):
			material.set_shader_parameter("illustration", CardFace.texture(after_id))
			card.set_meta("id", after_id)
			card.set_meta("effect_applied", true)
		if (_kind == "sacrifice" or _kind == "ritual" or (
				_kind == "confession" and _chapter == 2)) and index == 0:
			var burn := Motion.blend(0.55, 1.85, _age)
			material.set_shader_parameter("burn", burn)
			for child in card.get_children():
				if child is MeshInstance3D:
					child.visible = burn < 0.12
			card.visible = burn < 0.999
		elif bool(card.get_meta("after", false)) or (_kind == "treasury" and index == _choices[0]):
			if card.has_meta("imprint_rect"):
				material.set_shader_parameter("attention", 0.0)
				var appear := 1.6 if _kind == "altar" else reveal
				var settle := Motion.blend(appear + 0.17, 2.1, _age)
				var size := Vector2(0.5, 0.5 * CARD_SIZE.x / CARD_SIZE.y)
				var from := Vector4(0.5 - size.x * 0.5, 0.52 - size.y * 0.5, size.x, size.y)
				var to: Vector4 = card.get_meta("imprint_rect")
				material.set_shader_parameter("imprint_rect", from.lerp(to, settle))
				material.set_shader_parameter("imprint_strength",
					Motion.blend(appear, appear + 0.17, _age) * (1.0 - Motion.blend(2.1, 2.65, _age)))
			else:
				material.set_shader_parameter("attention",
					Motion.blend(0.85, 1.5, _age) * (1.0 - Motion.blend(2.1, 2.65, _age)))


func _button(key: String, caption: String, at: Vector3, size: Vector2) -> void:
	var face := InspectAction.new()
	face.setup(caption, size, Props.LAYER)
	face.position = at
	face.rotation.x = -PI * 0.5
	# Seat the actual shared component, including any later change to its body.
	face.position.y -= (Transform3D(face.basis, Vector3.ZERO) * TableTravel.visual_bounds(face)).position.y
	_assembly.add_child(face)
	_actions[key] = face
	_register(key, face, size)


func _page_ink(parent: Node3D) -> Label3D:
	var label := Label3D.new()
	label.font = _font
	label.font_size = 64
	label.pixel_size = 0.026 / 64.0
	label.width = 0.282 / label.pixel_size
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.outline_size = 0
	label.shaded = true
	label.double_sided = false
	label.position.z = 0.0007
	label.layers = Props.LAYER
	parent.add_child(label)
	return label


func _card(parent: Node3D, id: String, at: Vector3, size: Vector2,
		card_back: bool = false) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = size
	var card := MeshInstance3D.new()
	card.mesh = mesh
	card.position = at
	card.rotation.x = -PI * 0.5
	card.layers = Props.LAYER
	card.set_meta("id", id)
	var material := ShaderMaterial.new()
	if card_back:
		material.shader = TableTravel.PARCHMENT
		material.set_shader_parameter("chapter", _chapter)
		material.set_shader_parameter("card_back", true)
		material.set_shader_parameter("illustration", load("res://assets/cards/%s.svg" % id))
	else:
		material.shader = CARD
		material.set_shader_parameter("illustration", CardFace.texture(id))
		material.set_shader_parameter("outcome", CardFace.texture(id))
		material.set_shader_parameter("selection", 0.0)
		material.set_shader_parameter("accent", Style.palette(_chapter).metal)
	card.material_override = material
	parent.add_child(card)
	var edge := BoxMesh.new()
	edge.size = Vector3(size.x, size.y, 0.0024)
	var edge_material := StandardMaterial3D.new()
	edge_material.albedo_color = _card_paper
	edge_material.roughness = 0.94
	_props.part(card, edge, Vector3(0, 0, -0.0016), edge_material)
	card.set_meta("edge_material", edge_material)
	return card


func _register(key: String, node: Node3D, size: Vector2, card: MeshInstance3D = null) -> void:
	_targets.append({"key": key, "node": node, "size": size, "card": card, "enabled": true})


func _button_state(key: String, shown: bool, enabled: bool) -> void:
	for target in _targets:
		if target.key == key:
			target.enabled = shown and enabled
			target.node.visible = shown or key.begins_with("option:")
			if target.node is InspectAction:
				(target.node as InspectAction).set_enabled(target.enabled)


func _button_enabled(key: String) -> bool:
	for target in _targets:
		if target.key == key:
			return target.enabled
	return false


func _target_at(screen: Vector2) -> String:
	var origin := _camera.project_ray_origin(screen)
	var direction := _camera.project_ray_normal(screen)
	var closest := INF
	var result := ""
	for target in _targets:
		var node: Node3D = target.node
		if not target.enabled or not node.is_visible_in_tree():
			continue
		var local_origin := node.to_local(origin)
		var local_direction := node.global_basis.inverse() * direction
		if local_direction.z >= -0.00001:
			continue
		var distance := -local_origin.z / local_direction.z
		if distance <= 0.0:
			continue
		var point := local_origin + local_direction * distance
		var half: Vector2 = target.size * 0.5
		if absf(point.x) <= half.x and absf(point.y) <= half.y and distance < closest:
			closest = distance
			result = target.key
	return result


func _target_card(key: String) -> MeshInstance3D:
	for target in _targets:
		if target.key == key:
			return target.card
	return null


func _attention() -> void:
	for card in _cards:
		var index: int = card.get_meta("index")
		var attention := 0.8 if index in _choices else 0.0
		if _hover == card.get_meta("key") and _phase == "ready":
			attention = 1.0
		(card.material_override as ShaderMaterial).set_shader_parameter("attention", attention)
	for card in _result_cards:
		if _phase != "ready":
			break
		var key: String = card.get_meta("key", "")
		var selected := int(card.get_meta("index", -1)) in _choices
		(card.material_override as ShaderMaterial).set_shader_parameter("attention",
			1.0 if _hover == key else (0.8 if selected else 0.0))
	for target in _targets:
		var key: String = target.key
		if _labels.has(key):
			var label: Label3D = _labels[key]
			var hovered: bool = key == _hover and target.enabled
			label.modulate = Color("#8b3024") if hovered \
				else label.get_meta("idle_color")
			var option := int(key.get_slice(":", 1))
			_props.set_vow_state(option, option == _option, hovered)
	for key: String in _actions:
		(_actions[key] as InspectAction).set_hovered(key == _hover and _button_enabled(key))


func _inspect(card: MeshInstance3D) -> void:
	if card == null or _inspected != null:
		return
	_inspect_index = int(card.get_meta("index", -1))
	_inspected = _card(self, String(card.get_meta("id")), Vector3.ZERO, (card.mesh as QuadMesh).size)
	_inspected.global_transform = card.global_transform
	card.hide()
	_inspect_from = card.global_transform
	_inspect_clock = 0.0
	_inspect_return = false
	_inspect_close_pending = false
	_inspect_clearance = 0.035
	_inspect_landing = card
	_pending_step = false
	_pending_finish = false
	_variant_clock = 0.0
	_draft_option = _option
	_draft_choices.assign([_inspect_index])
	_draft_role = "finish"
	if _kind == "ritual" or (_kind == "confession" and _chapter == 1 and _option == 1):
		if _choices.is_empty() or _choices[0] == _inspect_index:
			_draft_role = "donor" if _kind == "ritual" else "first"
			if _kind == "ritual" and _choices.is_empty():
				_draft_option = 0
		else:
			_draft_choices.assign([_choices[0], _inspect_index])
	var area := _camera.get_viewport().get_visible_rect().size
	var alternatives := false
	if _kind == "altar":
		alternatives = _run.preview_selection(_draft_choices, 0).valid or _run.preview_selection(_draft_choices, 1).valid
	var half_fov := tan(deg_to_rad(_camera.fov) * 0.5)
	var distance := maxf(0.44, maxf(0.348 / (2.0 * half_fov * 0.57),
		(0.56 if alternatives else 0.27) / (2.0 * half_fov * (area.x / area.y) * 0.85)))
	var center := _camera.project_position(area * Vector2(0.5, 0.38), distance)
	_inspect_to = Transform3D(_camera.global_basis.scaled(Vector3.ONE * 1.6),
		_camera.project_position(area * Vector2(0.34 if alternatives else 0.5, 0.38), distance))
	_inspection = Node3D.new()
	_inspection.name = "EventInspection"
	add_child(_inspection)
	_inspection.global_transform = Transform3D(_camera.global_basis, center)
	if alternatives:
		_inspection_variants.append(_inspected)
		var second := _card(_inspection, _collection[_inspect_index], Vector3.ZERO, CARD_SIZE)
		second.global_transform = Transform3D(_camera.global_basis.scaled(Vector3.ONE * 1.6),
			_camera.project_position(area * Vector2(0.66, 0.38), distance))
		second.set_meta("inspect_pose", second.global_transform)
		second.hide()
		_inspection_variants.append(second)
	var caption := "Заключить сделку"
	match _kind:
		"altar": caption = "Усилить"
		"sacrifice": caption = "Сжечь"
		"treasury": caption = "Забрать"
		"ritual": caption = "Выбрать донора" if _draft_role == "donor" else "Перенести печать"
	if _draft_role == "first":
		caption = "Выбрать"
	inspection_action = InspectAction.new()
	_inspection.add_child(inspection_action)
	inspection_action.setup(caption, INSPECTION_ACTION_SIZE, Props.LAYER)
	inspection_action.global_position = _camera.project_position(area * Vector2(0.5, 0.755), distance)
	if _draft_role == "donor":
		var seals := CardTable.seals(_collection[_inspect_index])
		for index in mini(2, seals.size()):
			_inspection_seals.append(_seal_frame(index, seals.size()))
	_refresh_draft()
	_table_controls(false)
	_inspection_background(0.0)
	_inspection.hide()
	cue.emit("inspect", card.global_position)


func _seal_frame(index: int, count: int) -> Node3D:
	var frame := Node3D.new()
	_inspected.add_child(frame)
	var center := Vector2(CardFace.seal_rect(index, count).get_center())
	frame.position = Vector3((center.x / 640.0 - 0.5) * CARD_SIZE.x,
		(0.5 - center.y / 928.0) * CARD_SIZE.y, 0.002)
	var size := Vector2(0.015, 0.024) if count > 1 else Vector2(0.031, 0.031)
	frame.set_meta("size", size)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#d9c37d")
	material.emission_enabled = true
	material.emission = Color("#ebd598")
	material.emission_energy_multiplier = 0.4
	for side: int in [-1, 1]:
		_props.box(frame, Vector3(side * size.x * 0.5, 0, 0), Vector3(0.0008, size.y, 0.0005), material)
		_props.box(frame, Vector3(0, side * size.y * 0.5, 0), Vector3(size.x, 0.0008, 0.0005), material)
	return frame


func _inspection_hit(node: Node3D, size: Vector2, screen: Vector2) -> bool:
	var origin := node.to_local(_camera.project_ray_origin(screen))
	var ray := node.global_basis.inverse() * _camera.project_ray_normal(screen)
	if ray.z >= -0.00001:
		return false
	var distance := -origin.z / ray.z
	var at := origin + ray * distance
	return distance > 0.0 and absf(at.x) <= size.x * 0.5 and absf(at.y) <= size.y * 0.5


func _refresh_draft() -> void:
	_draft_preview = _run.preview_selection(_draft_choices, _draft_option)
	_draft_valid = _draft_preview.valid
	var before := _collection[_inspect_index]
	var after := ""
	var explanation: String
	if _draft_role == "donor":
		var seals := CardTable.seals(before)
		_draft_valid = _draft_option < seals.size() and not CardTable._seal_ability(seals[_draft_option]).is_empty()
		if not _draft_valid:
			explanation = "У донора нет выбранной переносимой печати."
	elif _draft_role == "first":
		_draft_valid = false
		for index in _collection.size():
			if index == _inspect_index:
				continue
			var pair: Array[int] = [_inspect_index, index]
			var possible := _run.preview_selection(pair, _draft_option)
			if possible.valid:
				_draft_valid = true
				after = possible.after[0]
				break
		if not _draft_valid:
			explanation = "Эта копия достигла предела изменений или нет подходящей пары."
	else:
		explanation = _draft_preview.text
	if _draft_preview.valid and not _draft_preview.after.is_empty():
		var at := 0 if _kind == "ritual" else _draft_choices.find(_inspect_index)
		after = _draft_preview.after[maxi(at, 0)]
	if _draft_valid:
		match _kind:
			"altar", "treasury":
				explanation = ""
			"ritual":
				var donor := _inspect_index if _draft_role == "donor" else _draft_choices[0]
				var seals := CardTable.seals(_collection[donor])
				var seal_name := CardTable._seal_ability(seals[_draft_option]).get_slice("—", 0).strip_edges()
				explanation = "Перенесётся печать «%s». Донор навсегда сгорит." % seal_name
			"confession":
				if _chapter == 1:
					explanation = "Выбранная копия потеряет 2 здоровья." if _draft_option == 0 else (
						"Нужна вторая карта; изменятся обе копии." if _draft_role == "first" else
						"Изменятся обе выбранные копии.")
				elif _chapter == 2:
					explanation = "Выбранная копия навсегда сгорит; восстановится одна свеча, максимум две."
				elif _chapter == 3:
					explanation = "Выбранная копия потеряет все печати."
	_note = explanation
	var face := after if not after.is_empty() else before
	(_inspected.material_override as ShaderMaterial).set_shader_parameter("outcome", CardFace.texture(face))
	if _kind == "altar":
		for index in _inspection_variants.size():
			var preview := _run.preview_selection(_draft_choices, index)
			var result: String = preview.after[0] if preview.valid else before
			var material := _inspection_variants[index].material_override as ShaderMaterial
			material.set_shader_parameter("outcome", CardFace.texture(result))
			material.set_shader_parameter("outcome_weight", 1.0 if index != 0 else Motion.blend(0.75, 1.0, _inspect_clock))
			material.set_shader_parameter("attention", 1.0 if index == _draft_option else 0.0)
			material.set_shader_parameter("selection", 1.0 if index == _draft_option else 0.0)
	for index in _inspection_seals.size():
		_inspection_seals[index].visible = index == _draft_option
	inspection_action.set_enabled(_draft_valid)


func _inspection_input(event: InputEventMouseButton) -> void:
	if event.button_index != MOUSE_BUTTON_LEFT or _inspect_return:
		return
	if not event.pressed:
		if _press == "inspect_action" and inspection_action.hit(_camera, event.position) and _draft_valid:
			_press = ""
			_accept_inspection()
			return
		_press = ""
		return
	if event.double_click or not _inspection_ready():
		_press = ""
		return
	for options in [_inspection_variants, _inspection_seals]:
		for index in options.size():
			var node: Node3D = options[index]
			var size: Vector2 = node.get_meta("size", CARD_SIZE)
			if _inspection_hit(node, size, event.position):
				_draft_option = index
				_refresh_draft()
				cue.emit("select", _inspected.global_position)
				return
	if inspection_action.hit(_camera, event.position) and _draft_valid:
		_press = "inspect_action"
		_press_at = event.position


func _accept_inspection() -> void:
	if _inspection_variants.size() == 2 and _draft_option == 1:
		var chosen := _inspection_variants[1]
		chosen.reparent(self, true)
		_inspected.queue_free()
		_inspected = chosen
	_pending_step = true
	_pending_finish = _draft_role == "finish"
	_select(_draft_choices, _draft_option, true)
	_table_controls(false)
	_inspection_background(0.85)
	_inspect_landing = null
	for card in _result_cards:
		if int(card.get_meta("index", -1)) == _inspect_index:
			_inspect_landing = card
			card.hide()
			break
	assert(_inspect_landing != null)
	_phase = "returning"
	_inspect_clock = 1.0
	_return_inspection()


func _undo_step() -> void:
	var remaining: Array[int] = _choices.duplicate()
	remaining.pop_back()
	_select(remaining, _option)


func _return_inspection() -> void:
	if _inspected == null or _inspect_return:
		return
	if _inspect_clock < 0.30:
		_inspect_close_pending = true
		return
	_inspect_from = _inspected.global_transform
	_inspect_to = _inspect_landing.global_transform
	var material := _inspected.material_override as ShaderMaterial
	_inspect_selection = float(material.get_shader_parameter("selection"))
	_inspect_outcome = float(material.get_shader_parameter("outcome_weight"))
	_inspect_dimming = _background_weight
	_inspect_clearance = 0.12 if _pending_step and _kind in ["altar", "ritual"] else 0.035
	_inspect_return = true
	_inspect_close_pending = false
	_inspect_clock = 0.0
	_inspection.hide()
	for mark in _inspection_seals:
		mark.hide()
	cue.emit("lower", _inspected.global_position)


func _update_inspection(delta: float) -> void:
	_inspect_clock = minf(1.0, _inspect_clock + delta / 0.42)
	_inspected.global_transform = Motion.inspection_pose(
		_inspect_from, _inspect_to, _inspect_clock, _inspect_return, _inspect_clearance)
	var material := _inspected.material_override as ShaderMaterial
	material.set_shader_parameter("outcome_weight",
		_inspect_outcome * (1.0 - Motion.blend(0.0, 0.35, _inspect_clock))
		if _inspect_return else Motion.blend(0.75, 1.0, _inspect_clock))
	if not _inspect_return:
		_inspection_background(0.85 * Motion.blend(0.0, 0.75, _inspect_clock))
		_inspection.visible = _inspect_clock > 0.75
		if _inspection_variants.size() == 2 and _inspect_clock >= 1.0:
			_variant_clock = minf(1.0, _variant_clock + delta / 0.18)
			var second := _inspection_variants[1]
			var home: Transform3D = second.get_meta("inspect_pose")
			second.global_transform = home
			second.global_position += _camera.global_basis.x * (0.025 * (1.0 - _variant_clock))
			second.transparency = 1.0 - _variant_clock
			second.visible = _variant_clock > 0.0
		inspection_action.set_enabled(_draft_valid and _inspection_ready())
		if _inspect_close_pending and _inspect_clock >= 0.30:
			_return_inspection()
		return
	material.set_shader_parameter("selection",
		_inspect_selection * (1.0 - Motion.blend(0.0, 0.35, _inspect_clock)))
	_inspection_background(_inspect_dimming * (1.0 - Motion.blend(0.5, 1.0, _inspect_clock)))
	if _inspect_clock < 1.0:
		return
	_inspect_landing.show()
	_inspected.queue_free()
	_inspected = null
	_inspection.queue_free()
	_inspection = null
	_inspect_return = false
	inspection_action = null
	_inspection_variants.clear()
	_inspection_seals.clear()
	_note = ""
	_inspection_background(0.0)
	if _pending_finish:
		_phase = "ready"
		_complete(true)
	elif _pending_step:
		_phase = "ready"
		_age = 0.0
	if not _pending_finish:
		_table_controls(true)
	_pending_step = false
	_pending_finish = false
