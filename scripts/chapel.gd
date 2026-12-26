extends Node3D

const RouteView := preload("res://scripts/route_view.gd")
const CARD_NAMES := preload("res://scripts/chapter_cards.gd").CARD_NAMES
const CANDLE_LIGHT_FOCUS := Vector3(0.0, 1.50, 1.48)
const BOARD_POSITION := Vector3(0.0, 1.76, 1.08)
const BOARD_PITCH := -0.72
const MAP_POSITION := Vector3(0.06, 1.66, 1.12)
const MAP_ROTATION := RouteView.RouteDiorama.MAP_ROTATION
const MAP_FOV := RouteView.RouteDiorama.MAP_FOV
const MAP_INSPECT_FOV := 38.0
const REWARD_CAMERA_POSITION := Vector3(0, 2.04, 0.25)
const REWARD_CAMERA_ROTATION := Vector3(-1.33, 0, 0)
const REWARD_FOV := 48.0
const CHAPTER_REFLECTION: Array[Color] = [
	Color("#b2bac4"), Color("#a5c3de"), Color("#a8b7c9"),
]
const CHAPTER_REFLECTION_ENERGY: Array[float] = [0.07, 0.28, 0.16]
const LAST_LIFE_REFLECTION_ENERGY: Array[float] = [0.21, 0.29, 0.26]
const MASK_REFLECTION_ENERGY: Array[float] = [0.28, 0.32, 0.12]
const LOOK_SENSITIVITY := 0.00144
const SETTINGS_PATH := "user://settings.cfg"
const INSPECT_HOLD_USEC := 350000
const LOOK_UP_PITCH := -0.24
const LOOK_DOWN_PITCH := -61.0 * PI / 180.0
const LOOK_SIDE_LIFT := 12.5 * PI / 180.0
const LOOK_SOFT_ZONE := 6.0 * PI / 180.0
const GAME_FOV := 55.0
const TITLE_POSITION := Vector3(-0.20, 1.55, 1.25)
const TITLE_ROTATION := Vector3(-0.11, 0.27, 0.0)
const TITLE_FOV := 50.0
const START_DURATION := 1.10
const SET_SCALE_START := 0.42
const SET_SCALE_END := 0.9725
const SET_BELL_START := 0.8125
const SET_BELL_END := 1.34
const SET_DECK_START := 1.205
const SET_INPUT_DELAY := 0.055
const CLEAR_BELL_START := 0.26625
const CLEAR_BELL_END := 0.79375
const CLEAR_SCALE_START := 0.66
const CLEAR_SCALE_END := 1.2125
const CLEAR_FINISH_DELAY := 0.05
const JOURNEY_STEP := 0.80
const JOURNEY_BLOW := 1.25
const JOURNEY_DESK := 1.94
const JOURNEY_BLACK := 2.00
const JOURNEY_WAKE := 2.28
const JOURNEY_HOST := 6.90
const CardTable := preload("res://scripts/card_table.gd")
const CardTableView := preload("res://scripts/card_table_view.gd")
const CardMotion := preload("res://scripts/card_motion.gd")
const RitualProps := preload("res://scripts/ritual_props.gd")
const CombatAudio := preload("res://scripts/combat_audio.gd")
const KeeperBook := preload("res://scripts/keeper_book.gd")
const PauseMenu := preload("res://scripts/pause_menu.gd")
const AimDot := preload("res://scripts/aim_dot.gd")
const WardenMotion := preload("res://scripts/warden_motion.gd")
const RunState := preload("res://scripts/run_state.gd")
const ChapterEntrance := preload("res://scripts/chapter_entrance.gd")
const ChapterMusic := preload("res://scripts/chapter_music.gd")
const EventView := preload("res://scripts/event_view.gd")
const Opponents := preload("res://scripts/opponents.gd")
const LifeCandles := preload("res://scripts/opponents_candles.gd")
const ChapterTable := preload("res://scripts/chapter_table.gd")
const CHAPEL_SCENE := preload("res://assets/chapel.glb")
const WARDEN_SCENE := preload("res://assets/warden.glb")
const MOUSE_CURSOR: Texture2D = preload("res://assets/ui/cursor.svg")
const MOUSE_CURSOR_ACTIVE: Texture2D = preload("res://assets/ui/cursor_active.svg")
const AMBIENCE_FADE_IN := 0.45
const AMBIENCE_DUCK_DB := -4.5
const AMBIENCE_DUCK_IN := 0.10
const AMBIENCE_DUCK_OUT := 0.65
const BELL_LOOK_HOLD := 0.20
const BELL_COMBAT_DELAY := 0.65
# Card actions: Kenney Casino Audio, CC0 1.0 — https://kenney.nl/assets/casino-audio (edit 02).
const CARD_LIFT_SOUND := preload("res://assets/audio/card_lift.wav")
const CARD_PLACE_SOUND := preload("res://assets/audio/card_place.wav")
const CARD_INSPECT_SOUND := preload("res://assets/audio/card_inspect.wav")
const CARD_LOWER_SOUND := preload("res://assets/audio/card_lower.wav")

enum ViewState { TITLE, STARTING, PLAYING, QUITTING, RESULT, ROUTE, EXTINGUISH,
	TRAVELLING, SETTING, CLEARING, CHANGING, RETURNING, OFFERING, JOURNEY, EVENT }

var view_state := ViewState.TITLE
var start_elapsed := 0.0
var start_from := Transform3D.IDENTITY
var start_fov := TITLE_FOV
var start_destination := ViewState.PLAYING
var start_to := Transform3D.IDENTITY
var start_to_fov := GAME_FOV
var run := RunState.new()
var route_view: RouteView
var event_view: EventView
var opponents: Opponents
var life_candles: LifeCandles
var chapter_table: ChapterTable
var shown_chapter := 0
var stage_clock := 0.0
var stage_from := Transform3D.IDENTITY
var stage_fov := GAME_FOV
var clear_result := 0
var return_destination := ViewState.ROUTE
var scroll_return_duration := 0.0
var chapter_veil: ColorRect
var chapter_entrance: ChapterEntrance
var journey_swapped := false
var forest_entry_waiting := false
var forest_entry_clock := 0.0
var route_inspecting := false
var route_zoom := 0.0
var can_continue := false
var extinguish_clock := 0.0
var extinguish_from := Transform3D.IDENTITY
var extinguish_focus := Transform3D.IDENTITY
var extinguish_fov := GAME_FOV
var extinguish_lean := 0.0
var input_ready_frame := 0
var camera: Camera3D
var warden_motion: WardenMotion
var table := CardTable.new()
var table_view: CardTableView
var ritual_props: RitualProps
var book: KeeperBook
var combat_active := false
var combat_step: CardTable.Step
var combat_clock := 0.0
var combat_impacted := false
var combat_impact_clock := 0.0
var combat_defender_id := ""
var bell_look_remaining := 0.0
var table_kick := 0.0
var presented_balance := 0
var flames: Array[MeshInstance3D] = []
var candle_lights: Array[OmniLight3D] = []
var light_energies: Array[float] = []
var flame_materials: Array[ShaderMaterial] = []
var selected_card := -1
var offerings: Array[int] = []
var pardoning := false
var hovered_kind := CardTableView.Target.NONE
var hovered_index := -1
var inspected_kind := CardTableView.Target.NONE
var inspected_index := -1
var inspecting := false
var _hold_kind := CardTableView.Target.NONE
var _hold_index := -1
var _hold_started_usec := 0
var _hold_inspects := false
var look_target := Vector2.ZERO
var look_smoothed := Vector2.ZERO
var hand_motion := false
var elapsed := 0.0
var retro_material: ShaderMaterial
var pause_panel: PauseMenu
var aim_dot: AimDot
var audio: ChapterMusic
var card_sound: AudioStreamPlayer
var combat_audio: CombatAudio
var ambience_intro := 0.0
var ambience_duck := 0.0
var journey_ambience_gain := 1.0
var sensitivity_scale := 1.0
var ambience_volume := 1.0
var effects_volume := 1.0
var _saved_settings: Array[float] = [1.0, 1.0, 1.0]
var inspection_light: OmniLight3D
var hand_bounce: OmniLight3D
var last_life_bounce: OmniLight3D
var chapter_bounce: OmniLight3D
var mask_reflex: SpotLight3D
var inspection_note: RichTextLabel
var inspection_shade: TextureRect
var _inspection_font: Font
var _note_source := ""
var _note_area := Vector2.ZERO
var _frame_limit_override := 0
var _quit_was_paused := false
var _quit_mouse_mode := Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	get_window().min_size = Vector2i(960, 600)
	get_window().size_changed.connect(_resize_rendering)
	get_window().focus_exited.connect(_on_focus_exited)
	_setup_frame_limit()
	_resize_rendering()
	_setup_input()
	_setup_cursor()
	_setup_world()
	_setup_camera()
	var chapel := CHAPEL_SCENE.instantiate() as Node3D
	add_child(chapel)
	chapter_table = ChapterTable.new()
	chapter_table.name = "ChapterTable"
	add_child(chapter_table)
	chapter_table.setup(chapel)
	var warden := WARDEN_SCENE.instantiate() as Node3D
	add_child(warden)
	_setup_warden(warden)
	opponents = Opponents.new()
	opponents.name = "Opponents"
	add_child(opponents)
	opponents.setup(warden)
	life_candles = LifeCandles.new()
	life_candles.name = "LifeCandles"
	add_child(life_candles)
	_add_candles(chapel)
	life_candles.finish_setup()
	_setup_lights()
	_setup_cards()
	route_view = RouteView.new()
	route_view.name = "RouteView"
	add_child(route_view)
	route_view.setup(camera, _board_camera_pose(), GAME_FOV)
	route_view.walk_finished.connect(_on_route_arrived)
	route_view.folio_pose.connect(opponents.present_folio)
	chapter_entrance = ChapterEntrance.new()
	chapter_entrance.name = "ChapterEntrance"
	add_child(chapter_entrance)
	event_view = EventView.new()
	event_view.name = "EventView"
	add_child(event_view)
	event_view.setup(camera, _board_camera_pose(), GAME_FOV)
	event_view.changed.connect(_on_event_changed)
	event_view.finished.connect(_on_event_finished)
	_setup_ash()
	_setup_post_process()
	_setup_pause()
	_setup_audio()
	_setup_settings()
	_show_title()


func _setup_frame_limit() -> void:
	# Engine-consumed options need not remain in OS.get_cmdline_args().
	# Capture the applied CLI/project ceiling before title/focus caps change it.
	_frame_limit_override = Engine.max_fps
	get_window().focus_entered.connect(_update_frame_limit)
	get_window().focus_exited.connect(_update_frame_limit)
	_update_frame_limit()


func _update_frame_limit() -> void:
	var window := get_window()
	var limit := 60
	if not window.has_focus() or window.mode == Window.MODE_MINIMIZED:
		limit = 15
	elif get_tree().paused or view_state in [ViewState.TITLE, ViewState.RESULT]:
		limit = 30
	if _frame_limit_override > 0:
		limit = mini(limit, _frame_limit_override)
	if Engine.max_fps != limit:
		Engine.max_fps = limit


func _resize_rendering() -> void:
	# Only 3D is scaled; canvas_items and the pause layer remain native HiDPI.
	var pixels := Vector2(get_window().size)
	var render_scale := minf(1.0, minf(1600.0 / pixels.x, 900.0 / pixels.y))
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	get_viewport().scaling_3d_scale = render_scale
	get_viewport().fsr_sharpness = 0.65
	get_viewport().msaa_3d = Viewport.MSAA_2X
	# Cancel the sharpening bias from downscaling, keeping distant stone stable.
	get_viewport().texture_mipmap_bias = -log(render_scale) / log(2.0)


func _setup_warden(warden: Node3D) -> void:
	warden.process_mode = Node.PROCESS_MODE_PAUSABLE
	var players := warden.find_children("*", "AnimationPlayer", true, false)
	if players.size() != 1:
		push_error("assets/warden.glb requires one AnimationPlayer with Idle")
		return
	var player := players[0] as AnimationPlayer
	if not player.has_animation("Idle"):
		push_error("assets/warden.glb is missing the required Idle animation")
		return
	warden_motion = WardenMotion.new()
	if not warden_motion.setup(warden):
		warden_motion = null
	player.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
	player.play("Idle")


func _setup_cursor() -> void:
	var hotspot := Vector2(2.0, 2.0)
	Input.set_custom_mouse_cursor(MOUSE_CURSOR, Input.CURSOR_ARROW, hotspot)
	Input.set_custom_mouse_cursor(MOUSE_CURSOR_ACTIVE, Input.CURSOR_POINTING_HAND, hotspot)


func _setup_input() -> void:
	for binding in [["center_view", KEY_W], ["pause", KEY_ESCAPE]]:
		var event := InputEventKey.new()
		event.physical_keycode = binding[1]
		_bind_action(binding[0], event)
	for binding in [["select_card", MOUSE_BUTTON_LEFT], ["inspect_card", MOUSE_BUTTON_RIGHT]]:
		var event := InputEventMouseButton.new()
		event.button_index = binding[1]
		_bind_action(binding[0], event)


func _bind_action(action: StringName, event: InputEvent) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	InputMap.action_add_event(action, event)


func _setup_world() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#030507")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#516581")
	environment.ambient_light_energy = 0.055
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 0.95
	environment.ssao_enabled = true
	environment.ssao_radius = 0.25
	environment.ssao_intensity = 1.0
	environment.ssao_light_affect = 0.15
	environment.glow_enabled = true
	environment.glow_intensity = 0.35
	environment.glow_strength = 0.65
	environment.glow_hdr_threshold = 1.4
	environment.fog_enabled = true
	environment.fog_light_color = Color("#0c1420")
	environment.fog_density = 0.018
	environment.volumetric_fog_enabled = true
	environment.volumetric_fog_density = 0.025
	environment.volumetric_fog_albedo = Color("#3c4b60")
	environment.volumetric_fog_length = 14.0
	environment.volumetric_fog_ambient_inject = 0.15
	world.environment = environment
	add_child(world)


func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.name = "PlayerCamera"
	camera.position = TITLE_POSITION
	camera.rotation = TITLE_ROTATION
	camera.fov = TITLE_FOV
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.near = 0.035
	camera.far = 32.0
	camera.current = true
	add_child(camera)
	inspection_light = OmniLight3D.new()
	inspection_light.name = "CardBounce"
	inspection_light.light_color = Color("#ffe4b2")
	inspection_light.light_energy = 0.65
	inspection_light.omni_range = 0.8
	inspection_light.light_cull_mask = 2 | RouteView.REWARD_LAYER
	inspection_light.light_volumetric_fog_energy = 0.0
	inspection_light.visible = false
	camera.add_child(inspection_light)


func _setup_lights() -> void:
	_add_omni("VaultSpill", Vector3(-2.2, 3.2, -3.1), Color("#7192bd"), 0.14, 4.0)
	_add_omni("RearSpill", Vector3(1.7, 2.3, -5.0), Color("#4c6b94"), 0.07, 3.0)
	_add_omni("ShoulderRim", Vector3(-0.7, 2.15, -1.8), Color("#7d9ec4"), 0.13, 2.0)
	hand_bounce = _add_omni("HandPaperBounce", Vector3(0.0, 1.25, 0.98),
			Color("#ffe4b2"), 0.22, 0.95)
	hand_bounce.light_cull_mask = 2
	hand_bounce.light_volumetric_fog_energy = 0.0
	# Broad, cool stone reflection separates bone/iron from the warm flames.
	# Both reflections are independent of candle ownership and never relight a wick.
	chapter_bounce = _add_omni("ChapterStoneReflection", Vector3(-0.95, 1.45, 0.52),
			CHAPTER_REFLECTION[0], 0.07, 2.0)
	chapter_bounce.omni_attenuation = 1.0
	chapter_bounce.light_size = 0.42
	chapter_bounce.light_specular = 0.30
	chapter_bounce.light_cull_mask = 1
	chapter_bounce.light_volumetric_fog_energy = 0.0
	last_life_bounce = _add_omni("LastLifeStoneBounce", Vector3(-0.80, 1.40, 0.56),
			CHAPTER_REFLECTION[0], 0.0, 1.85)
	last_life_bounce.omni_attenuation = 1.0
	last_life_bounce.light_size = 0.38
	last_life_bounce.light_specular = 0.22
	last_life_bounce.light_cull_mask = 3
	last_life_bounce.light_volumetric_fog_energy = 0.0
	# A grazing side return catches mask ridges, not a frontal facial key.
	mask_reflex = SpotLight3D.new()
	mask_reflex.name = "MaskSideReflection"
	add_child(mask_reflex)
	mask_reflex.transform = Transform3D(Basis.IDENTITY, Vector3(0.64, 1.85, -0.37)).looking_at(
			Vector3(0.0, 1.53, -1.04), Vector3.UP)
	mask_reflex.light_color = Color("#a6b5c8")
	mask_reflex.light_energy = MASK_REFLECTION_ENERGY[0]
	mask_reflex.light_specular = 0.18
	mask_reflex.light_size = 0.20
	mask_reflex.spot_range = 1.75
	mask_reflex.spot_angle = 33.0
	mask_reflex.spot_attenuation = 1.2
	mask_reflex.spot_angle_attenuation = 1.6
	mask_reflex.light_cull_mask = 1
	mask_reflex.light_volumetric_fog_energy = 0.0
	mask_reflex.shadow_enabled = true
	mask_reflex.shadow_bias = 0.03
	mask_reflex.shadow_normal_bias = 0.30


func _add_omni(node_name: String, point: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = node_name
	light.position = point
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 2.0
	# The diorama has its own shaped light; room/candle spill must not flatten it.
	light.light_cull_mask = 0xFFFFFFFF & ~(RouteView.MAP_LAYER | RouteView.PILGRIM_LAYER)
	add_child(light)
	return light


func _add_candles(model: Node) -> void:
	var contact_material := ShaderMaterial.new()
	contact_material.shader = preload("res://shaders/candle_contact.gdshader")
	for marker in model.find_children("Flame_*", "Node3D", true, false):
		var flame := MeshInstance3D.new()
		flame.name = "LivingFlame"
		var quad := QuadMesh.new()
		quad.size = Vector2(0.075, 0.13)
		flame.mesh = quad
		flame.position.y = 0.053
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := ShaderMaterial.new()
		material.shader = preload("res://shaders/flame.gdshader")
		material.set_shader_parameter("phase", float(flames.size()) * 2.71)
		flame.material_override = material
		marker.add_child(flame)
		flames.append(flame)
		flame_materials.append(material)
		# Nearby individual candles get shadows; distant clusters share soft light.
		var point: Vector3 = marker.global_position
		var toward_player := Vector3(CANDLE_LIGHT_FOCUS.x - point.x, 0.0,
				CANDLE_LIGHT_FOCUS.z - point.z).normalized()
		if absf(absf(point.x) - 2.0) < 0.2 and absf(point.z + 1.8) < 0.01:
			# Rack tops are y=0.79; wick markers are 3 mm right of the wax base.
			var contact := MeshInstance3D.new()
			contact.name = "VotiveContact_%02d" % flames.size()
			var footprint := PlaneMesh.new()
			footprint.size = Vector2(0.11, 0.11)
			contact.mesh = footprint
			contact.material_override = contact_material
			contact.position = Vector3(point.x - 0.003, 0.7905, point.z)
			contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(contact)
		var near_table := absf(point.x) < 1.6 and point.z > -1.5
		var life_lights: Array[OmniLight3D] = []
		if near_table or candle_lights.size() < 3 or flames.size() % 3 == 0:
			var energy := 0.28 if near_table else 0.10
			# A small outward light sample avoids the wax blocking its own local spill.
			var light := _add_omni("CandleLight_%02d" % flames.size(),
					point + Vector3(0.0, 0.08, 0.0) + toward_player * 0.075, Color("#ffb85b"), energy, 1.75)
			light.omni_attenuation = 1.0
			light.shadow_enabled = near_table and candle_lights.size() < 4
			light.light_size = 0.025
			if light.shadow_enabled:
				# Keep thin metal grounded without opaque detached patches or a wider PCSS source.
				light.shadow_bias = 0.04
				light.shadow_normal_bias = 0.5
				light.shadow_opacity = 0.8
			candle_lights.append(light)
			light_energies.append(energy)
			if near_table:
				life_lights.append(light)
		if near_table:
			# Local reflected spill reveals the base without removing the flame's shadows.
			var bounce := _add_omni("CandleBaseBounce_%02d" % flames.size(),
					Vector3(point.x, 0.96, point.z) + toward_player * 0.19, Color("#ffb85b"), 0.04, 0.60)
			bounce.omni_attenuation = 1.2
			life_lights.append(bounce)
			if point.x < 0.0:
				var rear_bounce := _add_omni("CandleRearBounce_01",
						Vector3(-0.63, 1.35, 0.32), Color("#ffb85b"), 0.18, 1.05)
				rear_bounce.omni_attenuation = 1.2
				rear_bounce.light_cull_mask = 1
				rear_bounce.light_volumetric_fog_energy = 0.0
				life_lights.append(rear_bounce)
			life_candles.register(flame, life_lights)


func _setup_cards() -> void:
	table_view = CardTableView.new()
	table_view.name = "CardTable"
	add_child(table_view)
	ritual_props = RitualProps.new()
	ritual_props.name = "RitualProps"
	ritual_props.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(ritual_props)
	ritual_props.setup(CardTableView.Target.BELL, CardTable.LIMIT)
	book = KeeperBook.new()
	book.name = "KeeperBook"
	book.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(book)
	book.setup(CardTableView.Target.BOOK, camera)
	book.sound_requested.connect(_on_book_sound)


func _setup_ash() -> void:
	var ash := CPUParticles3D.new()
	ash.name = "DriftingAsh"
	ash.process_mode = Node.PROCESS_MODE_PAUSABLE
	ash.position = Vector3(0.0, 1.8, -1.0)
	ash.amount = 28
	ash.lifetime = 21.0
	ash.preprocess = 14.0
	ash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ash.emission_box_extents = Vector3(2.1, 1.1, 2.0)
	ash.direction = Vector3(0.3, 0.2, 0.1)
	ash.spread = 90.0
	ash.initial_velocity_min = 0.009
	ash.initial_velocity_max = 0.025
	ash.gravity = Vector3(0.001, -0.001, 0.0)
	ash.scale_amount_min = 0.5
	ash.scale_amount_max = 1.0
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.007, 0.007)
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.48, 0.39, 0.27, 0.35)
	mesh.material = material
	ash.mesh = mesh
	add_child(ash)


func _setup_post_process() -> void:
	var layer := CanvasLayer.new()
	layer.name = "SceneFinish"
	layer.layer = 5
	add_child(layer)
	var effect := ColorRect.new()
	effect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	effect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	retro_material = ShaderMaterial.new()
	retro_material.shader = preload("res://shaders/retro.gdshader")
	effect.material = retro_material
	layer.add_child(effect)
	chapter_veil = ColorRect.new()
	chapter_veil.name = "ChapterVeil"
	chapter_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	chapter_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chapter_veil.color = Color(0, 0, 0, 0)
	layer.add_child(chapter_veil)


func _setup_pause() -> void:
	var layer := CanvasLayer.new()
	layer.name = "NativeUI"
	layer.layer = 10
	add_child(layer)
	aim_dot = AimDot.new()
	aim_dot.name = "AimDot"
	aim_dot.visible = false
	layer.add_child(aim_dot)
	_setup_inspection_note(layer)
	pause_panel = PauseMenu.new()
	layer.add_child(pause_panel)
	pause_panel.resumed.connect(_on_resumed)
	pause_panel.new_run_requested.connect(_on_new_run_requested)
	pause_panel.menu_requested.connect(_show_title)
	pause_panel.quit_requested.connect(_quit_game)
	pause_panel.quit_confirmation_started.connect(_on_quit_confirmation_started)
	pause_panel.quit_cancelled.connect(_on_quit_cancelled)


func _setup_inspection_note(layer: CanvasLayer) -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.20, (0.84 - 0.74) / (1.0 - 0.74), 1.0])
	gradient.colors = PackedColorArray([
			Color(0.012, 0.010, 0.009, 0), Color(0.012, 0.010, 0.009, 0.65),
			Color(0.012, 0.010, 0.009, 0.985), Color(0.012, 0.010, 0.009, 0.995)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 8
	texture.height = 256
	texture.fill_from = Vector2.ZERO
	texture.fill_to = Vector2.DOWN
	inspection_shade = TextureRect.new()
	inspection_shade.name = "InspectionTextShade"
	inspection_shade.texture = texture
	inspection_shade.anchor_right = 1.0
	inspection_shade.anchor_top = 0.74
	inspection_shade.anchor_bottom = 1.0
	inspection_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inspection_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	inspection_shade.modulate.a = 0.0
	layer.add_child(inspection_shade)
	inspection_note = RichTextLabel.new()
	inspection_note.name = "InspectionNote"
	inspection_note.anchor_left = 0.04
	inspection_note.anchor_right = 0.96
	inspection_note.anchor_top = 0.84
	inspection_note.anchor_bottom = 1.0
	inspection_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inspection_note.focus_mode = Control.FOCUS_NONE
	inspection_note.scroll_active = false
	inspection_note.bbcode_enabled = true
	inspection_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Georgia", "Times New Roman", "Times"])
	font.allow_system_fallback = true
	_inspection_font = font
	inspection_note.add_theme_font_override("normal_font", font)
	inspection_note.add_theme_font_size_override("normal_font_size", 24)
	inspection_note.add_theme_color_override("default_color", Color("#e4ca94"))
	inspection_note.add_theme_color_override("font_outline_color", Color("#100d0b"))
	inspection_note.add_theme_constant_override("outline_size", 6)
	inspection_note.text = ""
	inspection_note.visible = false
	layer.add_child(inspection_note)


func _setup_audio() -> void:
	combat_audio = CombatAudio.new()
	combat_audio.name = "CombatAudio"
	add_child(combat_audio)
	combat_audio.set_chapter(shown_chapter)
	combat_audio.route_props(ritual_props)
	route_view.cue.connect(combat_audio.ritual)
	table_view.cue.connect(combat_audio.ritual)
	ritual_props.cue.connect(_on_prop_cue)
	opponents.vocalize.connect(combat_audio.host_reaction)
	pause_panel.cue.connect(combat_audio.menu)
	event_view.cue.connect(_on_event_cue)
	audio = ChapterMusic.new()
	audio.name = "ChapterMusic"
	add_child(audio)
	audio.setup(combat_audio.mix_bus)
	card_sound = AudioStreamPlayer.new()
	card_sound.name = "CardSound"
	card_sound.process_mode = Node.PROCESS_MODE_PAUSABLE
	card_sound.volume_db = -1.0
	card_sound.max_polyphony = 1
	card_sound.bus = combat_audio.effects_bus
	add_child(card_sound)


func _on_prop_cue(action: String, point: Vector3) -> void:
	combat_audio.ritual(action, point)
	if action in ["scale_lift", "bell_lift"]:
		combat_audio.host_reaction(opponents._foe, "effort", opponents.voice_point())


func _on_event_cue(action: String, point: Vector3) -> void:
	if get_tree().paused:
		return
	match action:
		"scale_lift", "scale_land", "bell_lift", "bell_land", "deck_lift", "deck_land", \
				"card_lift", "card_land", "card_stack":
			combat_audio.ritual(action, point)
		"inspect":
			_play_card_sound(CARD_INSPECT_SOUND)
		"lower":
			_play_card_sound(CARD_LOWER_SOUND)
		_:
			combat_audio.event_cue(action, point)


func _setup_settings() -> void:
	var config := ConfigFile.new()
	var error := config.load(SETTINGS_PATH)
	if error == OK:
		sensitivity_scale = _setting_value(config.get_value("controls", "sensitivity", 1.0), 0.25, 2.0)
		ambience_volume = _setting_value(config.get_value("audio", "ambience", 1.0), 0.0, 1.0)
		effects_volume = _setting_value(config.get_value("audio", "effects", 1.0), 0.0, 1.0)
	elif error != ERR_FILE_NOT_FOUND:
		push_warning("Could not load settings (%s); using defaults" % error_string(error))
	_on_settings_changed(sensitivity_scale, ambience_volume, effects_volume)
	pause_panel.set_settings(sensitivity_scale, ambience_volume, effects_volume)
	_saved_settings = [sensitivity_scale, ambience_volume, effects_volume]
	pause_panel.settings_changed.connect(_on_settings_changed)
	pause_panel.settings_closed.connect(_save_settings)


func _setting_value(value: Variant, minimum: float, maximum: float) -> float:
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		return 1.0
	var number := float(value)
	return clampf(number, minimum, maximum) if is_finite(number) else 1.0


func _on_settings_changed(sensitivity: float, ambience: float, effects: float) -> void:
	sensitivity_scale = sensitivity
	ambience_volume = snappedf(ambience, 0.01)
	effects_volume = snappedf(effects, 0.01)
	combat_audio.set_effects_volume(effects_volume)
	if effects_volume == 0.0:
		ambience_duck = 0.0
	_apply_ambience_volume()


func _save_settings() -> void:
	var values: Array[float] = [sensitivity_scale, ambience_volume, effects_volume]
	if values == _saved_settings:
		return
	var config := ConfigFile.new()
	config.set_value("controls", "sensitivity", sensitivity_scale)
	config.set_value("audio", "ambience", ambience_volume)
	config.set_value("audio", "effects", effects_volume)
	var error := config.save(SETTINGS_PATH)
	if error != OK:
		push_warning("Could not save settings (%s)" % error_string(error))
		return
	_saved_settings = values


func _unhandled_input(event: InputEvent) -> void:
	if _handle_pause_input(event):
		get_viewport().set_input_as_handled()
		return
	if _block_flying_input() and not (event is InputEventMouseMotion):
		get_viewport().set_input_as_handled()
		return
	if not _can_interact() or combat_active:
		_cancel_inspect_hold()
		get_viewport().set_input_as_handled()
		return
	if book.active():
		_handle_book_input(event)
	elif view_state == ViewState.EVENT:
		_handle_event_input(event)
	elif view_state == ViewState.ROUTE:
		_handle_route_input(event)
	elif not _handle_inspection_input(event) and not _handle_table_input(event):
		return
	get_viewport().set_input_as_handled()


func _handle_pause_input(event: InputEvent) -> bool:
	var pause_requested := event.is_action_pressed("pause")
	if view_state == ViewState.RESULT:
		if pause_requested:
			_show_title()
			if event is InputEventKey:
				combat_audio.menu("back")
		return true
	# Esc must remain available even while the camera is travelling or a life
	# is being lost; the gameplay readiness gate only blocks gameplay events.
	if pause_requested and view_state in [ViewState.PLAYING, ViewState.ROUTE,
			ViewState.STARTING, ViewState.EXTINGUISH, ViewState.TRAVELLING,
			ViewState.SETTING, ViewState.CLEARING, ViewState.CHANGING, ViewState.RETURNING,
			ViewState.OFFERING, ViewState.JOURNEY, ViewState.EVENT]:
		_set_paused(not get_tree().paused)
		if event is InputEventKey:
			combat_audio.menu("pause" if get_tree().paused else "resume")
		return true
	return false


func _handle_book_input(event: InputEvent) -> void:
	_cancel_inspect_hold()
	if event.is_action_pressed("inspect_card"):
		book.close()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			book.turn(1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			book.turn(-1)
		elif event.is_action_pressed("select_card"):
			book.click_page(event.position)


func _handle_route_input(event: InputEvent) -> void:
	if not route_view.is_map():
		_cancel_inspect_hold()
		var was_open := route_view.inspection_open()
		var choice := route_view.reward_input(event)
		if not was_open and route_view.inspection_open():
			_play_card_sound(CARD_INSPECT_SOUND)
		elif was_open and not route_view.inspection_open() and choice == -2:
			_play_card_sound(CARD_LOWER_SOUND)
		if choice != -2:
			_apply_route_choice(choice)
		elif not route_view.reward_inspecting() and event is InputEventMouseButton \
				and event.is_action_pressed("select_card"):
			_try_open_table_book(event.position)
		return
	if event.is_action_pressed("inspect_card"):
		route_inspecting = not route_inspecting
		route_view.inspect_cue(route_inspecting)
	elif event.is_action_pressed("select_card") and event is InputEventMouseButton:
		_cancel_inspect_hold()
		_click_route(event.position)


func _handle_event_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_action_pressed("select_card") \
			and event_view.can_open_book(event.position) and _try_open_table_book(event.position):
		return
	event_view.input_event(event)


func _handle_inspection_input(event: InputEvent) -> bool:
	var inspect_pressed := event.is_action_pressed("inspect_card")
	if inspecting:
		if inspect_pressed:
			table_view.return_inspection()
			inspecting = false
			inspected_kind = CardTableView.Target.NONE
			inspected_index = -1
			_clear_hover()
			_play_card_sound(CARD_LOWER_SOUND)
		return true
	if inspect_pressed:
		_cancel_inspect_hold()
		pardoning = false
		return true
	return false


func _handle_table_input(event: InputEvent) -> bool:
	if event is InputEventMouseMotion:
		if warden_motion and event.screen_relative.length_squared() > 0.0:
			warden_motion.note_activity()
	elif event.is_pressed():
		if warden_motion:
			warden_motion.note_activity()
		opponents.note_activity()
	var select_pressed := event.is_action_pressed("select_card")
	if event.is_action_released("select_card"):
		_update_inspect_hold(true)
		return true
	if event.is_action_pressed("center_view"):
		_cancel_inspect_hold()
		look_target = Vector2.ZERO
		hand_motion = false
		combat_audio.ritual("center", BOARD_POSITION)
	if event is InputEventMouseMotion:
		hand_motion = event.screen_relative.length_squared() > 0.0
		var sensitivity := LOOK_SENSITIVITY * sensitivity_scale
		look_target.x = clampf(look_target.x - event.screen_relative.x * sensitivity, -0.85, 0.85)
		_turn_pitch(-event.screen_relative.y * sensitivity)
	if select_pressed:
		var can_inspect := _can_hold_inspect()
		if can_inspect or (hovered_kind == CardTableView.Target.HAND and not table.needs_draw):
			_hold_kind = hovered_kind
			_hold_index = hovered_index
			_hold_started_usec = Time.get_ticks_usec()
			_hold_inspects = can_inspect
		else:
			_click_table()
		return true
	return false


func _click_table() -> void:
	# Also used directly by the external probes, outside the input dispatcher.
	if _block_flying_input():
		return
	hand_motion = false
	match hovered_kind:
		CardTableView.Target.BOOK:
			_click_table_book()
		CardTableView.Target.BELL:
			_click_table_bell()
		CardTableView.Target.DECK:
			_click_table_deck()
		CardTableView.Target.HAND:
			_click_table_hand()
		CardTableView.Target.LANE:
			_click_table_lane()
		CardTableView.Target.PARDON:
			_click_table_pardon()


func _click_table_book() -> void:
	pardoning = false
	book.set_collection(run, table)
	book.open()
	look_target = look_smoothed
	_clear_hover()
	_switch_mouse_mode(false)


func _click_table_bell() -> void:
	if not table.begin_turn_end():
		return
	run.save_run(table)
	combat_active = true
	combat_step = null
	_reset_combat_step_clock()
	selected_card = -1
	pardoning = false
	offerings.clear()
	_clear_hover()
	bell_look_remaining = BELL_LOOK_HOLD
	look_target = look_smoothed
	ritual_props.ring()
	if table.threat.get("kind") == "return":
		var lane: int = table.threat.lanes[0]
		combat_audio.event_cue("resurrect_draw",
			table_view.to_global(table_view.enemy_homes[lane].origin))
	opponents.react("bell", RitualProps.SCALE_POSITION + Vector3(0, 0.24, 0))
	table_view.refresh_stats()


func _click_table_deck() -> void:
	if not table.draw(hovered_index).is_empty():
		run.save_run(table)
		table_view.drawn(hovered_index)
		_play_card_sound(CARD_LIFT_SOUND)
		_clear_hover()
	else:
		table_view.refuse_draw(hovered_index)
		combat_audio.ritual("refuse", table_view.deck_targets[hovered_index].global_position)


func _click_table_hand() -> void:
	if table.needs_draw:
		combat_audio.ritual("refuse", BOARD_POSITION)
		return
	selected_card = -1 if selected_card == hovered_index else hovered_index
	pardoning = false
	offerings.clear()
	_play_card_sound(CARD_PLACE_SOUND if selected_card < 0 else CARD_LIFT_SOUND)
	if selected_card >= 0:
		var point := table_view.to_global(table_view.hand_homes[selected_card].origin)
		if warden_motion and run.foe() == "warden":
			warden_motion.look_at_card(point)
		opponents.look_at_card(point)


func _click_table_lane() -> void:
	if pardoning:
		if table.pardon(hovered_index):
			run.save_run(table)
			table_view.pardoned(hovered_index)
			pardoning = false
			_clear_hover()
		return
	if selected_card < 0 or table.needs_draw:
		return
	if table.play(selected_card, hovered_index, offerings):
		run.save_run(table)
		table_view.played(selected_card, hovered_index, offerings)
		combat_audio.sacrificed(offerings)
		if not offerings.is_empty():
			var point := Vector3.ZERO
			for victim in offerings:
				point += table_view.to_global(table_view.lane_homes[victim].origin)
			opponents.react("sacrifice", point / offerings.size())
		selected_card = -1
		offerings.clear()
		_clear_hover()
		_play_card_sound(CARD_PLACE_SOUND)
	elif hovered_index in offerings:
		offerings.erase(hovered_index)
		_play_card_sound(CARD_LOWER_SOUND)
	elif not table.lanes[hovered_index].is_empty() \
			and offerings.size() < table.cost(table.hand[selected_card]):
		offerings.append(hovered_index)
		_play_card_sound(CARD_LIFT_SOUND)
	else:
		combat_audio.ritual("refuse", BOARD_POSITION)


func _click_table_pardon() -> void:
	pardoning = not pardoning
	selected_card = -1
	offerings.clear()
	_cancel_inspect_hold()


func _click_route(screen: Vector2) -> void:
	if route_view.busy() or route_view.reward_inspecting():
		return
	var choice := route_view.pick(screen)
	if choice == -2:
		_try_open_table_book(screen)
	else:
		_apply_route_choice(choice)


func _apply_route_choice(index: int) -> void:
	var accepted := false
	if index == -2:
		return
	var was_map := run.stage == RunState.Stage.MAP
	var previous_chapter := run.chapter
	if run.stage == RunState.Stage.MAP:
		accepted = run.choose(index, table)
	elif run.stage == RunState.Stage.REWARD:
		accepted = run.take(index)
	if not accepted:
		return
	var choice_point := route_view.choice_point(index)
	run.save_run(table)
	if was_map:
		view_state = ViewState.TRAVELLING
		route_inspecting = false
		_clear_hover()
		route_view.begin_walk(index)
		if run.stage == RunState.Stage.EVENT:
			event_view.prepare(run)
		_switch_mouse_mode(false)
		return
	if previous_chapter in [1, 2] and run.chapter == previous_chapter + 1:
		_begin_scroll_return(ViewState.JOURNEY)
	else:
		_begin_scroll_return(ViewState.ROUTE)
	combat_audio.ritual("skip" if index == -1 else "take", choice_point)


func _try_open_table_book(screen: Vector2) -> bool:
	if book.active() or (view_state == ViewState.ROUTE \
			and (route_view.busy() or route_view.reward_inspecting())):
		return false
	# Only a missed route/reward or an eligible event target reaches the book.
	var origin := camera.project_ray_origin(screen)
	var end := origin + camera.project_ray_normal(screen) * 4.0
	var ray := PhysicsRayQueryParameters3D.create(origin, end, 2)
	ray.collide_with_areas = true
	ray.collide_with_bodies = false
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty() and int(hit.collider.get_meta("target_kind")) == CardTableView.Target.BOOK:
		if view_state == ViewState.EVENT:
			event_view.cancel_press()
		else:
			route_view.cancel_press()
		book.set_collection(run, table)
		book.open()
		_clear_hover()
		_switch_mouse_mode(false)
		return true
	return false


func _can_hold_inspect() -> bool:
	return not pardoning and selected_card < 0 and offerings.is_empty() and not table.needs_draw \
			and hovered_kind in [CardTableView.Target.HAND, CardTableView.Target.LANE,
			CardTableView.Target.ENEMY, CardTableView.Target.INTENT, CardTableView.Target.THREAT] \
			and not table_view.inspected_id(hovered_kind, hovered_index).is_empty()


func _cancel_inspect_hold() -> void:
	_hold_kind = CardTableView.Target.NONE
	_hold_index = -1
	_hold_started_usec = 0
	_hold_inspects = false


func _on_focus_exited() -> void:
	_cancel_inspect_hold()
	if route_view != null:
		route_view.cancel_press()
	if event_view != null:
		event_view.cancel_press()


func _update_inspect_hold(released: bool = false) -> void:
	if _hold_kind == CardTableView.Target.NONE:
		return
	if hovered_kind != _hold_kind or hovered_index != _hold_index:
		_cancel_inspect_hold()
	elif Time.get_ticks_usec() - _hold_started_usec >= INSPECT_HOLD_USEC:
		if not _hold_inspects:
			_cancel_inspect_hold()
			return
		inspected_kind = _hold_kind
		inspected_index = _hold_index
		_cancel_inspect_hold()
		inspecting = true
		hand_motion = false
		look_target = look_smoothed
		_clear_hover()
		_play_card_sound(CARD_INSPECT_SOUND)
	elif released:
		_cancel_inspect_hold()
		_click_table()


func _update_inspection_note() -> void:
	var text: String = table_view.inspection_description(inspected_kind, inspected_index)
	var rule: String = table_view.inspection_rule(inspected_kind, inspected_index)
	if not rule.is_empty():
		text += ("\n" if not text.is_empty() else "") + rule
	_set_inspection_note(text)


func _set_inspection_note(text: String) -> void:
	text = text.strip_edges()
	var area := inspection_note.size
	if text == _note_source and area == _note_area:
		return
	_note_source = text
	_note_area = area
	var size := 24
	# Fit only on changed content/viewport; vertical alignment centers the
	# resulting lines in the opaque strip without per-frame text measurement.
	while size > 20 and _inspection_font.get_multiline_string_size(
			text, HORIZONTAL_ALIGNMENT_CENTER, maxf(1, area.x - 12), size).y > area.y - 8:
		size -= 1
	inspection_note.add_theme_font_size_override("normal_font_size", size)
	inspection_note.text = "[center]%s[/center]" % text if not text.is_empty() else ""


func _clear_hover() -> void:
	hovered_kind = CardTableView.Target.NONE
	hovered_index = -1
	hand_motion = false


func _look_down_limit(yaw: float) -> float:
	var side := absf(yaw)
	# Lift before the cuff enters the frame, with a flatter join across the outer hand targets.
	var lift := smoothstep(0.05, 0.55, side) * 0.56 + smoothstep(0.55, 0.85, side) * 0.44
	return LOOK_DOWN_PITCH + LOOK_SIDE_LIFT * lift


func _turn_pitch(movement: float) -> void:
	if is_zero_approx(movement):
		return
	var lower := _look_down_limit(look_target.x)
	var pitch := BOARD_PITCH + look_target.y
	# Keep downward intent during a horizontal pan, but upward input never unwinds hidden travel.
	if movement < 0.0 and pitch <= lower:
		return
	pitch = maxf(pitch, lower)
	var soft_start := lower + LOOK_SOFT_ZONE
	if movement < 0.0:
		# Spend the linear part first, then approach the lower boundary without wind-up.
		var linear := minf(-movement, maxf(0.0, pitch - soft_start))
		pitch -= linear
		movement += linear
		if movement < 0.0:
			pitch = lower + (pitch - lower) * exp(movement / LOOK_SOFT_ZONE)
	else:
		pitch += movement
	look_target.y = clampf(pitch, LOOK_DOWN_PITCH, LOOK_UP_PITCH) - BOARD_PITCH


func _process(delta: float) -> void:
	_update_frame_limit()
	if not get_tree().paused and view_state != ViewState.QUITTING:
		elapsed += delta
		_update_audio(delta)
		combat_audio.advance_voices(delta)
		if warden_motion and shown_chapter == 3:
			warden_motion.update(delta, view_state == ViewState.PLAYING and selected_card < 0
					and not inspecting and not combat_active)
		_update_camera(delta)
		_advance_phase(delta)
		_advance_gameplay(delta)
		_animate_tabletop(delta)
		_update_fire()
		retro_material.set_shader_parameter("clock", elapsed)
	var can_interact := _can_interact()
	aim_dot.visible = can_interact and view_state == ViewState.PLAYING \
			and not inspecting and not combat_active and not book.active()
	aim_dot.set_targeted(aim_dot.visible and hovered_kind != CardTableView.Target.NONE)
	if can_interact and inspecting:
		_update_inspection_note()
		inspection_note.visible = not inspection_note.text.is_empty()
	elif can_interact and view_state == ViewState.EVENT and not book.active():
		var text: String = event_view.inspection_note()
		_set_inspection_note(text)
		inspection_note.visible = not inspection_note.text.is_empty()
	else:
		_set_inspection_note("")
		inspection_note.visible = false
	_update_inspection_shade(delta)


func _update_inspection_shade(delta: float) -> void:
	if get_tree().paused or not inspection_note.visible or inspection_note.text.is_empty():
		if inspection_shade.modulate.a != 0.0:
			inspection_shade.modulate.a = 0.0
		return
	var combat := view_state == ViewState.PLAYING
	var top := 0.74 if combat else 0.798
	if not is_equal_approx(inspection_shade.anchor_top, top):
		inspection_shade.anchor_top = top
		var gradient := (inspection_shade.texture as GradientTexture2D).gradient
		gradient.offsets = PackedFloat32Array([
			0.0, 0.20 if combat else 0.105, (0.84 - top) / (1.0 - top), 1.0,
		])
	var opacity := move_toward(inspection_shade.modulate.a, 1.0, delta / 0.12)
	if opacity != inspection_shade.modulate.a:
		inspection_shade.modulate.a = opacity


func _advance_phase(delta: float) -> void:
	match view_state:
		ViewState.EXTINGUISH:
			_update_extinguish(delta)
		ViewState.SETTING:
			_advance_setting(delta)
		ViewState.CLEARING:
			_advance_clearing(delta)
		ViewState.CHANGING:
			_advance_chapter_change(delta)
		ViewState.JOURNEY:
			_advance_journey(delta)
		ViewState.RETURNING:
			_advance_scroll_return(delta)
		ViewState.OFFERING:
			_advance_offering(delta)


func _advance_gameplay(delta: float) -> void:
	if view_state == ViewState.EVENT or (view_state == ViewState.STARTING \
			and start_destination == ViewState.EVENT):
		event_view.update(delta, view_state == ViewState.EVENT and _can_interact() and not book.active())
		if view_state == ViewState.EVENT and not book.active():
			_update_event_camera(delta)
	var host_blocked := book.active() or inspecting or route_view.reward_inspecting() \
			or view_state not in [ViewState.PLAYING, ViewState.CLEARING, ViewState.EXTINGUISH]
	opponents.set_context(view_state == ViewState.PLAYING and selected_card < 0
			and offerings.is_empty() and not combat_active and not host_blocked, host_blocked)
	opponents.update(delta, extinguish_lean)
	life_candles.update(delta, camera)
	if view_state == ViewState.PLAYING:
		if table.result != 0 and not combat_active:
			_finish_battle()
		else:
			_advance_combat(delta)
	if not book.active() and (view_state in [ViewState.ROUTE, ViewState.TRAVELLING]
			or (view_state == ViewState.STARTING and start_destination == ViewState.ROUTE)):
		route_view.update(delta, view_state == ViewState.ROUTE and (
				route_view.is_map() or (not book.active() and _can_interact())))


func _animate_tabletop(delta: float) -> void:
	table_view.strike_elapsed = combat_clock if combat_active else 0.0
	inspection_light.visible = inspecting or route_view.reward_inspecting()
	hand_bounce.visible = not inspecting
	# finish_battle may already have redealt the model while the old visual
	# hand is deliberately held for the candle scene.
	if view_state not in [ViewState.EXTINGUISH, ViewState.SETTING, ViewState.CLEARING] \
			and table_view.visible:
		table_view.animate(delta, selected_card, offerings, hovered_kind, hovered_index,
				inspected_kind, inspected_index, camera, pardoning)
	ritual_props.animate(delta, view_state == ViewState.PLAYING and table.can_ring() and not combat_active,
			hovered_kind == CardTableView.Target.BELL)
	var was_reading := book.active()
	book.animate(delta, view_state in [ViewState.PLAYING, ViewState.ROUTE] and not inspecting
			and not combat_active and hovered_kind == CardTableView.Target.BOOK)
	if was_reading and not book.active():
		_clear_hover()
		_switch_mouse_mode(_capture_game_mouse())


func _physics_process(_delta: float) -> void:
	if _block_flying_input():
		return
	if not _can_interact() or view_state != ViewState.PLAYING \
			or inspecting or combat_active or book.active():
		if view_state != ViewState.ROUTE or not _can_interact() or book.active():
			_cancel_inspect_hold()
		_clear_hover()
		return
	var previous_hand: MeshInstance3D = table_view.hand_cards[hovered_index] \
			if hovered_kind == CardTableView.Target.HAND else null
	var moved := hand_motion
	var origin := camera.global_position
	var end := origin - camera.global_basis.z * 4.0
	var ray := PhysicsRayQueryParameters3D.create(origin, end, 2)
	ray.collide_with_areas = true
	ray.collide_with_bodies = false
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	_clear_hover()
	if not hit.is_empty():
		hovered_kind = int(hit.collider.get_meta("target_kind"))
		hovered_index = int(hit.collider.get_meta("target_index"))
		if hovered_kind == CardTableView.Target.LANE and not pardoning and table.lanes[hovered_index].is_empty() \
				and not table.can_play(selected_card, hovered_index, offerings):
			_clear_hover()
		elif hovered_kind == CardTableView.Target.BELL and not table.can_ring():
			_clear_hover()
	if moved and is_instance_valid(previous_hand) and hovered_kind == CardTableView.Target.HAND:
		var next_hand := table_view.hand_cards[hovered_index]
		if next_hand != previous_hand:
			combat_audio.browse(next_hand.global_position)
	# Finish the same mouse-driven camera movement, but never react to idle breathing.
	var reachable_look := Vector2(look_target.x,
			maxf(look_target.y, _look_down_limit(look_target.x) - BOARD_PITCH))
	hand_motion = moved and look_smoothed.distance_to(reachable_look) > 0.0005
	_update_inspect_hold()


func _block_flying_input() -> bool:
	if view_state != ViewState.PLAYING or not table_view.busy():
		return false
	_cancel_inspect_hold()
	_clear_hover()
	return true


func _advance_combat(delta: float) -> void:
	if not combat_active:
		return
	combat_clock += delta
	if combat_step == null:
		if combat_clock >= BELL_COMBAT_DELAY:
			_next_combat_step()
		return
	if combat_step.kind == "done":
		# The final mask gets a longer tail before the result; ordinary turns only breathe.
		var settle_time := 1.10 if table.result != 0 else 0.20
		if combat_clock >= settle_time:
			combat_active = false
			combat_step = null
			table_view.finish_step()
			table_view.sync_opposition(true)
			if table.result != 0:
				_finish_battle()
		return
	if not combat_impacted and combat_clock >= CardMotion.impact_at(combat_step):
		combat_impacted = true
		combat_impact_clock = combat_clock
		table_view.impact_step(combat_step)
		combat_audio.impact_step(combat_step, combat_defender_id)
		if combat_step.kind == "hit":
			var heavy := CardTable.mechanic(combat_step.card_id) in ["executioner", "stone_guardian"]
			if heavy:
				table_kick = 0.003
			if heavy or combat_step.amount >= 3:
				opponents.react("heavy_attack")
			if combat_step.direct:
				presented_balance += -combat_step.amount if combat_step.enemy else combat_step.amount
				ritual_props.score(presented_balance, combat_step.amount, combat_step.enemy)
				opponents.react("balance", RitualProps.SCALE_POSITION + Vector3(0, 0.24, 0))
		elif combat_step.kind == "phase":
			presented_balance = 0
			ritual_props.reset_balance(camera)
			opponents.react("bell", Vector3(0, 0.82, -0.18))
		elif combat_step.kind == "sentence":
			opponents.react("sacrifice", table_view.lane_homes[combat_step.lane].origin)
	var duration := CardMotion.duration(combat_step)
	if combat_step.kind == "hit" and combat_step.direct and combat_impacted:
		duration = maxf(duration, combat_impact_clock + RitualProps.SCORE_DURATION)
	elif combat_step.kind == "phase" and combat_impacted:
		duration = maxf(duration, combat_impact_clock + ritual_props.balance_reset_duration())
	if combat_clock >= duration:
		if combat_step.kind == "phase":
			table_view.phase_reset()
		table_view.finish_step()
		_next_combat_step()


func _reset_combat_step_clock() -> void:
	combat_clock = 0.0
	combat_impacted = false
	combat_impact_clock = 0.0


func _next_combat_step() -> void:
	combat_step = table.next_step()
	_reset_combat_step_clock()
	combat_defender_id = ""
	if combat_step != null:
		if combat_step.kind == "done":
			run.save_run(table)
		table_view.begin_step(combat_step)
		# The model has already removed casualties, but the view still owns their identity.
		if combat_step.kind == "hit" and is_instance_valid(table_view.struck):
			combat_defender_id = table_view.struck.get_meta("card_id")
		combat_audio.begin_step(combat_step, combat_defender_id)


func _show_result(result: int) -> void:
	view_state = ViewState.RESULT
	start_elapsed = 0.0
	start_from = camera.transform
	start_fov = camera.fov
	_clear_hover()
	inspecting = false
	inspected_kind = CardTableView.Target.NONE
	inspected_index = -1
	inspection_note.visible = false
	_switch_mouse_mode(false)
	pause_panel.set_open(true, false, result)


func _finish_battle() -> void:
	var before := run.lives
	run.finish_battle(table)
	run.save_run(table)
	if run.lives < before:
		_reset_transients()
		opponents.react("host_won")
		combat_audio.ritual("lose", Vector3(0, 0.87, 0))
		view_state = ViewState.EXTINGUISH
		extinguish_clock = 0.0
		extinguish_from = camera.transform
		extinguish_fov = camera.fov
		var wick := life_candles.begin_loss(run.lives)
		# The left candle sits outside the centred board view. Turn the camera
		# toward its real wick, not toward a hardcoded centre-screen approximation.
		var eye := BOARD_POSITION + Vector3(wick.x * 0.14, -0.035, -0.025)
		extinguish_focus = Transform3D(Basis.IDENTITY, eye).looking_at(
				wick + Vector3(0, 0.045, 0), Vector3.UP)
		_switch_mouse_mode(false)
		return
	var won := run.stage == RunState.Stage.WON
	if won:
		life_candles.sync(run.lives)
	_begin_clearing(1 if won else 0)
	opponents.react("host_lost")
	combat_audio.ritual("win", Vector3(0, 0.87, 0))
	if won and run.lives > before:
		combat_audio.ritual("relight", life_candles.relight_point())


func _update_extinguish(delta: float) -> void:
	var before := extinguish_clock
	extinguish_clock += delta
	var t := extinguish_clock
	var approach := smoothstep(0.0, 1.05, t)
	var withdraw := smoothstep(2.65, 4.0, t)
	var board := _board_camera_pose()
	camera.transform = extinguish_from.interpolate_with(extinguish_focus, approach).interpolate_with(
			board, withdraw)
	camera.fov = lerpf(lerpf(extinguish_fov, 49.0, approach), GAME_FOV, withdraw)
	extinguish_lean = smoothstep(0.6, 1.45, t) * (1.0 - smoothstep(2.05, 3.35, t))
	life_candles.fade_loss(smoothstep(1.48, 1.83, t))
	if before < 1.48 and t >= 1.48:
		combat_audio.ritual("extinguish", life_candles.extinguish_point(run.lives))
	if t >= 4.1:
		extinguish_lean = 0.0
		if run.stage == RunState.Stage.LOST:
			_begin_clearing(-1)
		else:
			_begin_clearing(0)


func _reset_transients(stop_audio: bool = true) -> void:
	if route_view != null:
		route_view.cancel_press()
	opponents.cancel_reactions()
	card_sound.stop()
	card_sound.stream = null
	if stop_audio:
		combat_audio.reset()
	book.reset()
	combat_active = false
	combat_step = null
	_reset_combat_step_clock()
	combat_defender_id = ""
	bell_look_remaining = 0.0
	table_kick = 0.0
	selected_card = -1
	pardoning = false
	offerings.clear()
	_clear_hover()
	_cancel_inspect_hold()
	inspecting = false
	inspected_kind = CardTableView.Target.NONE
	inspected_index = -1
	inspection_light.visible = false
	inspection_note.visible = false
	inspection_shade.modulate.a = 0.0
	look_target = Vector2.ZERO
	look_smoothed = Vector2.ZERO
	extinguish_lean = 0.0
	chapter_veil.color.a = 0.0
	chapter_entrance.reset()
	journey_swapped = false
	forest_entry_waiting = false
	forest_entry_clock = 0.0
	route_inspecting = false
	route_zoom = 0.0
	if warden_motion:
		warden_motion.reset_reactions()


func _present_stage(travel: bool = false, keep_sound: bool = false,
		animate_scroll: bool = false) -> void:
	var from := camera.transform
	var from_fov := camera.fov
	var relit := life_candles.last_life_gain() > 0.0 and run.lives == 2
	_apply_chapter(run.chapter)
	_reset_transients(not keep_sound)
	route_view.dismiss()
	opponents.select(run.foe())
	life_candles.sync(run.lives)
	if relit:
		combat_audio.ritual("relight", life_candles.relight_point())
	if run.stage == RunState.Stage.BATTLE:
		table_view.reset(table)
		table_view.show()
		ritual_props.reset(table.balance, table.player_damage)
		presented_balance = table.balance
		ritual_props.place(1.0, 1.0)
		ritual_props.show()
		# The snapshot at the start of the bell is authoritative until done.
		# Leaving mid-animation never overwrites it with a half-applied step.
		combat_active = table.resolving
		view_state = ViewState.PLAYING
	elif run.stage == RunState.Stage.EVENT:
		table_view.hide()
		ritual_props.hide()
		event_view.present(run, false)
		view_state = ViewState.EVENT
		travel = true
	else:
		table_view.hide()
		ritual_props.reset()
		ritual_props.place(0.0, 0.0)
		ritual_props.hide()
		# Continuation presents the already committed state, never another opening.
		if animate_scroll:
			_start_scroll_offering(0.0)
			return
		route_view.present(run, false, false)
		view_state = ViewState.ROUTE
		travel = true
	var destination := _route_camera_pose() if view_state == ViewState.ROUTE else (
			_event_camera_pose() if view_state == ViewState.EVENT else _board_camera_pose())
	var destination_fov := _route_fov() if view_state == ViewState.ROUTE else (
			REWARD_FOV if view_state == ViewState.EVENT else GAME_FOV)
	if travel:
		start_destination = view_state
		view_state = ViewState.STARTING
		start_elapsed = 0.0
		start_from = from
		start_fov = from_fov
		start_to = destination
		start_to_fov = destination_fov
	else:
		camera.transform = destination
		camera.fov = destination_fov
	_switch_mouse_mode(_capture_game_mouse())
	_update_fire()


func _apply_chapter(chapter: int) -> void:
	chapter = clampi(chapter, 1, 3)
	if shown_chapter != chapter:
		chapter_table.set_chapter(chapter)
		ritual_props.set_chapter(chapter)
		shown_chapter = chapter
	if combat_audio != null:
		combat_audio.set_chapter(shown_chapter)
	if audio != null:
		audio.select_chapter(chapter)
	if book:
		book.set_chapter(chapter)
		book.set_collection(run, table)
	table_view.chapter = chapter
	chapter_bounce.light_color = CHAPTER_REFLECTION[chapter - 1]
	chapter_bounce.light_energy = CHAPTER_REFLECTION_ENERGY[chapter - 1]
	chapter_bounce.light_specular = 0.22 if chapter == 3 else 0.30
	last_life_bounce.light_color = CHAPTER_REFLECTION[chapter - 1]
	mask_reflex.light_energy = MASK_REFLECTION_ENERGY[chapter - 1]


func _on_route_arrived() -> void:
	if view_state != ViewState.TRAVELLING:
		return
	combat_audio.ritual("land", route_view._pilgrim.global_position)
	_begin_scroll_return(ViewState.EVENT if run.stage == RunState.Stage.EVENT else ViewState.SETTING)


func _on_event_changed() -> void:
	run.save_run(table)
	life_candles.sync(run.lives)


func _on_event_finished() -> void:
	_present_stage(false, true, true)


func _begin_event() -> void:
	_reset_transients(false)
	table_view.hide()
	ritual_props.hide()
	book.set_collection(run, table)
	view_state = ViewState.EVENT
	event_view.present(run, true)
	_switch_mouse_mode(false)


func _event_camera_pose() -> Transform3D:
	return Transform3D(Basis.from_euler(REWARD_CAMERA_ROTATION), REWARD_CAMERA_POSITION)


func _update_event_camera(_delta: float) -> void:
	var weight: float = clampf(event_view.camera_weight(), 0.0, 1.0)
	camera.transform = _board_camera_pose().interpolate_with(_event_camera_pose(), weight)
	camera.fov = lerpf(GAME_FOV, REWARD_FOV, weight)


func _capture_stage_start() -> void:
	stage_clock = 0.0
	stage_from = camera.transform
	stage_fov = camera.fov


func _begin_setting() -> void:
	_reset_transients(false)
	view_state = ViewState.SETTING
	_capture_stage_start()
	_apply_chapter(run.chapter)
	if run.kind() == "elite":
		combat_audio.event_cue("elite_reveal", Vector3(0, 0.87, -0.18))
	table_view.reset(table)
	table_view.begin_placement(camera, false, _board_camera_pose(), GAME_FOV)
	table_view.animate_placement(-SET_DECK_START)
	table_view.show()
	ritual_props.reset(table.balance, table.player_damage)
	presented_balance = table.balance
	ritual_props.prepare_placement(camera, false, _board_camera_pose(), GAME_FOV)
	ritual_props.place(0.0, 0.0)
	ritual_props.show()
	_switch_mouse_mode(false)


func _advance_setting(delta: float) -> void:
	stage_clock += delta
	var t := stage_clock
	ritual_props.place(inverse_lerp(SET_SCALE_START, SET_SCALE_END, t),
			inverse_lerp(SET_BELL_START, SET_BELL_END, t))
	table_view.animate_placement(t - SET_DECK_START)
	var ready := maxf(SET_BELL_END, maxf(SET_SCALE_END,
			SET_DECK_START + CardTableView.DEAL_START + table_view.cards_duration()))
	if t >= ready + SET_INPUT_DELAY:
		table_view.finish_placement()
		ritual_props.finish_placement()
		view_state = ViewState.PLAYING
		_switch_mouse_mode(true)


func _begin_clearing(result: int) -> void:
	_reset_transients()
	view_state = ViewState.CLEARING
	clear_result = result
	_capture_stage_start()
	table_view.begin_placement(camera, true)
	ritual_props.prepare_placement(camera, true)
	_switch_mouse_mode(false)


func _advance_clearing(delta: float) -> void:
	stage_clock += delta
	var t := stage_clock
	table_view.animate_placement(t)
	var gathered := table_view.cards_duration()
	ritual_props.place(1.0 - inverse_lerp(gathered + CLEAR_SCALE_START, gathered + CLEAR_SCALE_END, t),
			1.0 - inverse_lerp(gathered + CLEAR_BELL_START, gathered + CLEAR_BELL_END, t))
	var cleared := maxf(CLEAR_SCALE_END, maxf(CLEAR_BELL_END, CardTableView.DECK_COLLECT_DELAY \
			+ CardTableView.DECK_STAGGER + CardTableView.DECK_RETRACT_DURATION))
	if t >= gathered + cleared + CLEAR_FINISH_DELAY:
		table_view.hide()
		ritual_props.hide()
		ritual_props.finish_placement()
		if clear_result != 0:
			_show_result(clear_result)
		elif run.stage == RunState.Stage.BATTLE:
			_begin_setting()
		else:
			_present_stage(true, true, true)


func _advance_offering(delta: float) -> void:
	stage_clock += delta
	route_view.update(delta, false)
	if forest_entry_waiting:
		if not route_view._map_pending:
			# update() has now adopted the final material/miniatures. Attach
			# before this first moving scroll pose can be rendered.
			forest_entry_waiting = false
			forest_entry_clock = route_view._elapsed
			chapter_entrance.begin_forest(route_view)
	elif chapter_entrance.forest_active:
		forest_entry_clock += delta
	_update_scroll_camera(delta)
	chapter_veil.color.a = move_toward(chapter_veil.color.a, 0.0, delta / 0.65)
	var entry_ready := not forest_entry_waiting and chapter_entrance.update_forest(forest_entry_clock)
	if not route_view.busy() and entry_ready:
		view_state = ViewState.ROUTE
		input_ready_frame = Engine.get_process_frames() + 2
		Input.flush_buffered_events()
		_switch_mouse_mode(false)


func _begin_chapter_change() -> void:
	# run.take() is already saved, but the outgoing host still owns its scroll.
	if route_view.visible:
		_begin_scroll_return(ViewState.CHANGING)
		return
	_reset_transients()
	combat_audio.ritual("chapter", Vector3(0, 0.87, 0))
	view_state = ViewState.CHANGING
	_capture_stage_start()
	_switch_mouse_mode(false)


func _begin_scroll_return(destination: int) -> void:
	_reset_transients(false)
	view_state = ViewState.RETURNING
	_capture_stage_start()
	return_destination = destination
	scroll_return_duration = route_view.retract_duration()
	route_view.retract(0.0)
	_switch_mouse_mode(false)


func _advance_scroll_return(delta: float) -> void:
	stage_clock += delta
	route_view.retract(clampf(stage_clock / scroll_return_duration, 0.0, 1.0))
	if return_destination == ViewState.EVENT:
		var focus := smoothstep(0.18, 1.0, stage_clock / scroll_return_duration)
		camera.transform = stage_from.interpolate_with(_board_camera_pose(), focus)
		camera.fov = lerpf(stage_fov, GAME_FOV, focus)
	else:
		_update_scroll_camera(delta)
	if stage_clock < scroll_return_duration:
		return
	route_view.dismiss()
	match return_destination:
		ViewState.EVENT:
			_begin_event()
		ViewState.SETTING:
			_begin_setting()
		ViewState.CHANGING:
			_begin_chapter_change()
		ViewState.JOURNEY:
			_begin_journey()
		ViewState.ROUTE:
			_present_stage(false, true, true)


func _update_scroll_camera(delta: float) -> void:
	if not route_view.is_map():
		_update_reward_camera()
		return
	var hands := Transform3D(Basis.IDENTITY, BOARD_POSITION).looking_at(
			Vector3(0, 1.10, -0.70), Vector3.UP)
	var choice := route_view.reward_camera_weight()
	var destination := hands.interpolate_with(_route_camera_pose(), choice)
	var fov := lerpf(GAME_FOV, _route_fov(), choice)
	var follow := 1.0 - exp(-delta * 9.0)
	camera.transform = camera.transform.interpolate_with(destination, follow)
	camera.fov = lerpf(camera.fov, fov, follow)


func _update_reward_camera() -> void:
	var weight := route_view.reward_camera_weight()
	camera.transform = _board_camera_pose().interpolate_with(_route_camera_pose(), weight)
	camera.fov = lerpf(GAME_FOV, _route_fov(), weight)


func _advance_chapter_change(delta: float) -> void:
	# Even a long first frame must render the opaque swap before revealing it.
	var was_black := chapter_veil.color.a >= 1.0
	stage_clock = minf(stage_clock + delta, 0.36)
	var t := stage_clock
	chapter_veil.color.a = smoothstep(0.0, 0.34, t)
	if t >= 0.36 and was_black:
		_swap_chapter_scene()
		_start_scroll_offering(1.0)
		# Only _start_game(fresh) reaches CHANGING; continuation bypasses it.
		forest_entry_waiting = true


func _swap_chapter_scene() -> void:
	# Both chapter-entry paths call this once, behind a rendered black frame.
	table_view.hide()
	ritual_props.hide()
	route_view.dismiss()
	table.reset()
	_apply_chapter(run.chapter)
	table_view.reset(table)
	book.reset()
	ritual_props.reset()
	ritual_props.place(0.0, 0.0)
	opponents.select(run.foe())
	life_candles.sync(run.lives)


func _start_scroll_offering(veil_alpha: float) -> void:
	# Do not reset/reselect the host already revealed during the entrance.
	route_view.present(run, false, true)
	view_state = ViewState.OFFERING
	stage_clock = 0.0
	chapter_veil.color.a = veil_alpha
	_switch_mouse_mode(false)
	_update_fire()


func _begin_journey() -> void:
	# Only the accepted, already saved inheritance branch reaches this state.
	# The outgoing scroll has finished and is dismissed before this clock starts.
	_reset_transients()
	view_state = ViewState.JOURNEY
	_capture_stage_start()
	table_view.hide()
	ritual_props.hide()
	if run.chapter == 2:
		chapter_entrance.begin_stone()
	else:
		chapter_entrance.begin_cloth()
		_capture_entrance_lighting()
	_switch_mouse_mode(false)


func _journey_desk_pose() -> Transform3D:
	# A low waking eye above the actual wood, facing the carved stone on it.
	return Transform3D(Basis.IDENTITY, Vector3(0.04, 0.91, 0.98)).looking_at(
			ChapterEntrance.STONE_POSITION, Vector3.UP)


func _advance_journey(delta: float) -> void:
	if run.chapter == 3:
		_advance_night_entrance(delta)
		return
	var before := stage_clock
	var was_black := chapter_veil.color.a >= 1.0
	stage_clock = minf(stage_clock + delta, ChapterEntrance.STONE_END)
	# Keep one fully opaque rendered frame before selecting the new room/host.
	if not journey_swapped and stage_clock >= JOURNEY_BLACK:
		if not was_black:
			stage_clock = JOURNEY_BLACK
		else:
			_swap_chapter_scene()
			journey_swapped = true
	var t := stage_clock
	# Build the hidden miniature after the stone is readable, not inside the
	# dark seam: synchronous generation must not prolong an empty blackout.
	if journey_swapped and t >= 2.60 and not route_view._prepared_map:
		route_view.prepare_map(run)
	for mark: Array in [[JOURNEY_STEP, "step"], [JOURNEY_BLOW, "blow"],
			[JOURNEY_DESK, "desk"], [JOURNEY_WAKE, "wake"]]:
		if before < float(mark[0]) and t >= float(mark[0]):
			var point := camera.global_position + Vector3(0.36, -0.65, 1.15)
			if mark[1] == "desk":
				point = Vector3(0.08, 0.78, 0.42)
			elif mark[1] == "wake":
				point = _journey_desk_pose().origin
			combat_audio.journey(mark[1], point)
	if before < JOURNEY_HOST and t >= JOURNEY_HOST:
		combat_audio.host_reaction(opponents._foe, "wake", opponents.voice_point())
	var host_view := Transform3D(Basis.IDENTITY, BOARD_POSITION).looking_at(Vector3(0, 1.40, -1.2), Vector3.UP)
	var desk := _journey_desk_pose()
	var seated := stage_from.interpolate_with(host_view, smoothstep(0.0, 0.65, t))
	var fallen := Transform3D(Basis.from_euler(Vector3(-1.12, -0.035, 0.045)),
			Vector3(0.08, 0.89, 0.48))
	camera.transform = seated.interpolate_with(fallen, smoothstep(JOURNEY_BLOW, JOURNEY_BLACK, t)) \
			if not journey_swapped else desk.interpolate_with(host_view, smoothstep(6.25, 8.60, t))
	camera.fov = lerpf(stage_fov, GAME_FOV, smoothstep(0.0, 0.65, t))
	chapter_veil.color.a = smoothstep(1.82, JOURNEY_BLACK, t) \
			* (1.0 - smoothstep(2.12, 2.46, t))
	chapter_entrance.update_stone(t, journey_swapped)
	if t >= ChapterEntrance.STONE_END:
		chapter_entrance.finish_journey()
		_start_scroll_offering(0.0)


func _capture_entrance_lighting() -> void:
	var dynamic: Array[Light3D] = []
	dynamic.assign(candle_lights)
	for candle: Dictionary in life_candles._candles:
		for light: Light3D in candle.lights:
			if light not in dynamic:
				dynamic.append(light)
	dynamic.append(last_life_bounce)
	chapter_entrance.capture_lighting(self, dynamic, life_candles._candles, flames)


func _advance_night_entrance(delta: float) -> void:
	var was_black := chapter_veil.color.a >= 1.0
	stage_clock = minf(stage_clock + delta, ChapterEntrance.NIGHT_END)
	if not journey_swapped and stage_clock >= ChapterEntrance.NIGHT_SWAP:
		if not was_black:
			stage_clock = ChapterEntrance.NIGHT_SWAP
		else:
			# Restore old baselines before applying the new chapter's reflections.
			chapter_entrance.restore_lighting()
			_swap_chapter_scene()
			_capture_entrance_lighting()
			journey_swapped = true
	var t := stage_clock
	if journey_swapped and t >= 5.10 and not route_view._prepared_map:
		route_view.prepare_map(run)
	if not journey_swapped:
		opponents.departure_look(smoothstep(0.0, 1.0, t))
	var host_view := Transform3D(Basis.IDENTITY, BOARD_POSITION).looking_at(
			Vector3(0, 1.95, -1.30), Vector3.UP)
	camera.transform = stage_from.interpolate_with(host_view, smoothstep(0.0, 1.1, t))
	camera.fov = lerpf(stage_fov, GAME_FOV, smoothstep(0.0, 1.1, t))
	# Darkness is only a brief, rendered seam; the title is real cloth behind him.
	chapter_veil.color.a = smoothstep(3.43, ChapterEntrance.NIGHT_SWAP, t) \
			* (1.0 - smoothstep(3.72, 3.92, t))
	if t >= ChapterEntrance.NIGHT_END:
		chapter_entrance.finish_journey()
		_start_scroll_offering(0.0)


func _board_camera_pose() -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(BOARD_PITCH, 0, 0)), BOARD_POSITION)


func _route_camera_pose() -> Transform3D:
	return Transform3D(Basis.from_euler(MAP_ROTATION), MAP_POSITION) \
			if route_view.is_map() else _event_camera_pose()


func _route_fov() -> float:
	return _map_fov() if route_view.is_map() else REWARD_FOV


func _map_fov(inspected: bool = false) -> float:
	if inspected:
		return MAP_INSPECT_FOV
	var area := get_viewport().get_visible_rect().size
	var aspect := area.x / maxf(1.0, area.y)
	# Keep the normal shot's horizontal reach on 16:10, including the real book.
	var width_correction := clampf((16.0 / 9.0) / aspect, 1.0, 10.0 / 9.0)
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(MAP_FOV) * 0.5) * width_correction))


func _update_camera(delta: float) -> void:
	if book.active() or view_state in [ViewState.EXTINGUISH, ViewState.OFFERING, ViewState.RETURNING,
			ViewState.JOURNEY, ViewState.EVENT]:
		return
	table_kick *= exp(-delta * 18.0)
	var breath := Vector3(sin(elapsed * 0.43) * 0.002, sin(elapsed * 0.71) * 0.003, 0.0)
	if view_state == ViewState.TITLE:
		camera.position = TITLE_POSITION + breath
		camera.rotation = TITLE_ROTATION
		camera.fov = TITLE_FOV
		return
	if view_state in [ViewState.STARTING, ViewState.RESULT]:
		var returning := view_state == ViewState.RESULT
		start_elapsed = minf(start_elapsed + delta, START_DURATION)
		var t := start_elapsed / START_DURATION
		var weight := t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
		var destination := Transform3D(Basis.from_euler(TITLE_ROTATION), TITLE_POSITION + breath) \
				if returning else start_to
		camera.transform = start_from.interpolate_with(destination, weight)
		camera.fov = lerpf(start_fov,
				TITLE_FOV if returning else start_to_fov, weight)
		if not returning and start_elapsed >= START_DURATION:
			view_state = start_destination
			input_ready_frame = Engine.get_process_frames() + 2
			Input.flush_buffered_events()
		return
	if view_state in [ViewState.ROUTE, ViewState.TRAVELLING]:
		var follow := 1.0 - exp(-delta * 9.0)
		camera.transform = camera.transform.interpolate_with(_route_camera_pose(), follow)
		route_zoom = move_toward(route_zoom, 1.0 if route_inspecting else 0.0, delta / 0.35)
		var destination_fov := lerpf(_map_fov(), _map_fov(true), smoothstep(0.0, 1.0, route_zoom)) \
				if route_view.is_map() else REWARD_FOV
		camera.fov = lerpf(camera.fov, destination_fov, follow)
		return
	if view_state in [ViewState.CLEARING, ViewState.CHANGING]:
		camera.transform = stage_from
		camera.fov = stage_fov
		return
	if view_state == ViewState.SETTING:
		var weight := smoothstep(0.10, 0.85, stage_clock)
		camera.transform = stage_from.interpolate_with(_board_camera_pose(), weight)
		camera.fov = lerpf(stage_fov, GAME_FOV, weight)
		return
	var follow_delta := delta
	if bell_look_remaining > 0.0:
		var held := minf(bell_look_remaining, delta)
		bell_look_remaining -= held
		follow_delta -= held
		if bell_look_remaining <= 0.0:
			look_target = Vector2.ZERO
	var follow := 1.0 - exp(-follow_delta * 9.0)
	look_smoothed = look_smoothed.lerp(look_target, follow)
	# Constrain the rendered intermediate yaw, not just the mouse destination.
	look_smoothed.y = maxf(look_smoothed.y, _look_down_limit(look_smoothed.x) - BOARD_PITCH)
	camera.position = BOARD_POSITION + breath + Vector3(0, table_kick, 0)
	camera.rotation = Vector3(BOARD_PITCH + look_smoothed.y + table_kick * 0.6, look_smoothed.x, 0.0)
	camera.fov = GAME_FOV


func _can_interact() -> bool:
	return view_state in [ViewState.PLAYING, ViewState.ROUTE, ViewState.EVENT] \
			and not get_tree().paused \
			and (view_state != ViewState.ROUTE or not route_view.busy()) \
			and Engine.get_process_frames() >= input_ready_frame


func _update_fire() -> void:
	for i in flames.size():
		var level := life_candles.flame_level(flames[i]) \
				* chapter_entrance.flame_gain(flames[i].global_position, stage_clock)
		flames[i].visible = level > 0.001
		if level <= 0.001:
			continue
		var flicker := 1.0 + sin(elapsed * 3.7 + i * 2.71) * 0.025 + sin(elapsed * 6.1 + i) * 0.012
		flames[i].scale = Vector3(sqrt(level) / sqrt(flicker), flicker * level, 1.0)
		flames[i].look_at(camera.global_position, Vector3.UP, true)
		flame_materials[i].set_shader_parameter("clock", elapsed)
	for i in candle_lights.size():
		if life_candles.owns_light(candle_lights[i]):
			continue
		candle_lights[i].light_energy = light_energies[i] * LifeCandles.light_flicker(elapsed, i)
	life_candles.apply_lights(elapsed, candle_lights)
	last_life_bounce.light_energy = LAST_LIFE_REFLECTION_ENERGY[maxi(1, shown_chapter) - 1] \
			* life_candles.last_life_gain()
	# Apply after the procedural and life-owned contributions, or they relight
	# an extinguished rack/bounce on the very next frame.
	chapter_entrance.apply_night_lighting(stage_clock)


func _update_audio(delta: float) -> void:
	ambience_intro = minf(ambience_intro + delta / AMBIENCE_FADE_IN, 1.0)
	var ducking := effects_volume > 0.0 and (
			card_sound.playing or combat_audio.sounding() or ritual_props.sounding())
	var duration := AMBIENCE_DUCK_IN if ducking else AMBIENCE_DUCK_OUT
	ambience_duck = move_toward(ambience_duck, 1.0 if ducking else 0.0, delta / duration)
	var unconscious := view_state == ViewState.JOURNEY and run.chapter == 2 \
			and stage_clock >= JOURNEY_DESK and stage_clock < JOURNEY_WAKE
	# Local gain only: menu/continuation releases it smoothly, never changes settings.
	journey_ambience_gain = move_toward(journey_ambience_gain, 0.0 if unconscious else 1.0,
			delta / (0.18 if unconscious else 0.75))
	_apply_ambience_volume()
	audio.advance(delta)


func _apply_ambience_volume() -> void:
	var duck_db := AMBIENCE_DUCK_DB * smoothstep(0.0, 1.0, ambience_duck)
	audio.volume_linear = ambience_volume * smoothstep(0.0, 1.0, ambience_intro) \
			* db_to_linear(duck_db) * journey_ambience_gain


func _play_card_sound(stream: AudioStream, pitch: float = 1.0) -> void:
	card_sound.stop()
	card_sound.pitch_scale = pitch
	card_sound.stream = stream
	card_sound.play()


func _on_book_sound(action: String) -> void:
	if view_state in [ViewState.PLAYING, ViewState.ROUTE] and not get_tree().paused:
		combat_audio.book_sound(action, camera.global_position - camera.global_basis.z * 0.65)


func _switch_mouse_mode(captured: bool) -> void:
	_cancel_inspect_hold()
	# Drain menu/capture events while gameplay is still barred for two frames.
	input_ready_frame = Engine.get_process_frames() + 2
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE
	Input.flush_buffered_events()
	get_viewport().set_input_as_handled()


func _on_resumed() -> void:
	if Engine.get_process_frames() < input_ready_frame:
		return
	if view_state == ViewState.TITLE:
		_start_game()
	elif view_state == ViewState.RESULT:
		_start_game(true)
	elif get_tree().paused:
		_set_paused(false)


func _on_new_run_requested() -> void:
	_start_game(true)


func _start_game(new_run: bool = false) -> void:
	get_tree().paused = false
	# _show_title already validated and loaded the complete snapshot.
	var fresh := new_run or not can_continue
	if fresh:
		event_view.reset()
		run.begin()
		run.save_run(table)
	pause_panel.set_open(false)
	if fresh:
		_begin_chapter_change()
	else:
		_present_stage(true)


func _show_title() -> void:
	if view_state == ViewState.QUITTING:
		return
	view_state = ViewState.TITLE
	# Keep buffered mouse events off the menu until the cursor mode is settled.
	pause_panel.hide()
	get_tree().paused = false
	_reset_transients()
	route_view.dismiss()
	event_view.reset()
	# Loading is also validation: the button cannot promise continuation of a
	# corrupt file. Do not write here, especially during an in-flight bell.
	can_continue = run.load_run(table)
	if not can_continue:
		table.reset()
		run.path.clear()
	_apply_chapter(run.chapter if can_continue else 1)
	book.reset()
	table_view.reset(table)
	table_view.visible = not can_continue or run.stage == RunState.Stage.BATTLE
	ritual_props.visible = table_view.visible
	if can_continue and run.stage == RunState.Stage.BATTLE:
		ritual_props.reset(table.balance, table.player_damage)
	else:
		ritual_props.reset()
	if table_view.visible:
		ritual_props.place(1.0, 1.0)
	else:
		ritual_props.place(0.0, 0.0)
	opponents.select(run.foe() if can_continue else RunState.FOES[0])
	life_candles.sync(run.lives if can_continue else 2)
	_switch_mouse_mode(false)
	_update_camera(0.0)
	_update_fire()
	pause_panel.set_open(true, true, 0, can_continue)


func _set_paused(value: bool) -> void:
	_cancel_inspect_hold()
	if value:
		route_view.cancel_press()
		event_view.cancel_press()
	get_tree().paused = value
	pause_panel.set_open(value)
	_clear_hover()
	_switch_mouse_mode(not value and _capture_game_mouse())


func _capture_game_mouse() -> bool:
	return not book.active() and (view_state == ViewState.PLAYING or (
			view_state == ViewState.STARTING and start_destination == ViewState.PLAYING))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and pause_panel != null \
			and view_state != ViewState.QUITTING:
		pause_panel.request_quit()


func _on_quit_confirmation_started() -> void:
	_quit_was_paused = get_tree().paused
	_quit_mouse_mode = Input.mouse_mode
	get_tree().paused = true
	route_view.cancel_press()
	event_view.cancel_press()
	_switch_mouse_mode(false)


func _on_quit_cancelled() -> void:
	get_tree().paused = _quit_was_paused
	_switch_mouse_mode(_quit_mouse_mode == Input.MOUSE_MODE_CAPTURED)


func _quit_game() -> void:
	if view_state == ViewState.QUITTING:
		return
	view_state = ViewState.QUITTING
	pause_panel.set_open(false)
	_switch_mouse_mode(false)
	audio.stop()
	journey_ambience_gain = 1.0 # The source is already silent; no audible restore spike on exit.
	card_sound.stop()
	combat_audio.reset()
	book.reset()
	ritual_props.reset()
	event_view.reset()
	chapter_entrance.reset()
	# AudioServer releases stopped playbacks on its next mixing step.
	await get_tree().create_timer(maxf(0.05, AudioServer.get_time_to_next_mix() + 0.02)).timeout
	get_tree().quit()
