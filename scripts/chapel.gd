extends Node3D

const CARD_NAMES := [
	"bell", "moth", "eye", "vessel", "keys", "gate", "lost_soul", "possessed", "bell_ringer",
	"acolyte", "grave_worm", "mourner", "blind_monk", "executioner", "stone_guardian",
	"confessor", "faceless", "dead_choir", "fallen_saint",
	"ash_moth", "carrion_crow", "bone_hound", "thorn_martyr", "crypt_larva", "crypt_imago",
]
const CANDLE_LIGHT_FOCUS := Vector3(0.0, 1.50, 1.48)
const BOARD_POSITION := Vector3(0.0, 1.76, 1.08)
const BOARD_PITCH := -0.72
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
const CardTable := preload("res://scripts/card_table.gd")
const CardTableView := preload("res://scripts/card_table_view.gd")
const CardMotion := preload("res://scripts/card_motion.gd")
const RitualProps := preload("res://scripts/ritual_props.gd")
const CombatAudio := preload("res://scripts/combat_audio.gd")
const KeeperBook := preload("res://scripts/keeper_book.gd")
const PauseMenu := preload("res://scripts/pause_menu.gd")
const AimDot := preload("res://scripts/aim_dot.gd")
const WardenMotion := preload("res://scripts/warden_motion.gd")
const CHAPEL_SCENE := preload("res://assets/chapel.glb")
const WARDEN_SCENE := preload("res://assets/warden.glb")
const MOUSE_CURSOR: Texture2D = preload("res://assets/ui/cursor.svg")
const MOUSE_CURSOR_ACTIVE: Texture2D = preload("res://assets/ui/cursor_active.svg")
# Ambience 06: Benjamin Burnes/Abstraction, Novice Cello (Nov 2021), CC0.
# Reworked C2/G2 recordings: https://abstractionmusic.com/.
const CHAPEL_AMBIENCE_SOUND := preload("res://assets/audio/chapel.wav")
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

enum ViewState { TITLE, STARTING, PLAYING, QUITTING, RESULT }

var view_state := ViewState.TITLE
var start_elapsed := 0.0
var start_from := Transform3D.IDENTITY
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
var flames: Array[MeshInstance3D] = []
var candle_lights: Array[OmniLight3D] = []
var light_energies: Array[float] = []
var flame_materials: Array[ShaderMaterial] = []
var selected_card := -1
var offerings: Array[int] = []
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
var audio: AudioStreamPlayer
var card_sound: AudioStreamPlayer
var combat_audio: CombatAudio
var ambience_intro := 0.0
var ambience_duck := 0.0
var sensitivity_scale := 1.0
var ambience_volume := 1.0
var effects_volume := 1.0
var _saved_settings: Array[float] = [1.0, 1.0, 1.0]
var inspection_light: OmniLight3D
var hand_bounce: OmniLight3D
var inspection_note: RichTextLabel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().min_size = Vector2i(960, 600)
	get_window().size_changed.connect(_resize_rendering)
	get_window().focus_exited.connect(_cancel_inspect_hold)
	_resize_rendering()
	_setup_input()
	_setup_cursor()
	_setup_world()
	_setup_camera()
	var chapel := CHAPEL_SCENE.instantiate() as Node3D
	add_child(chapel)
	var warden := WARDEN_SCENE.instantiate() as Node3D
	add_child(warden)
	_setup_warden(warden)
	_add_candles(chapel)
	_setup_lights()
	_setup_cards()
	_setup_ash()
	_setup_post_process()
	_setup_pause()
	_setup_audio()
	_setup_settings()
	_show_title()


func _resize_rendering() -> void:
	# Only 3D is scaled; canvas_items and the pause layer remain native HiDPI.
	var pixels := Vector2(get_window().size)
	var render_scale := minf(1.0, minf(1920.0 / pixels.x, 1080.0 / pixels.y))
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	get_viewport().scaling_3d_scale = render_scale
	get_viewport().fsr_sharpness = 0.65
	get_viewport().msaa_3d = Viewport.MSAA_4X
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
	inspection_light.light_cull_mask = 2
	inspection_light.light_volumetric_fog_energy = 0.0
	inspection_light.visible = false
	camera.add_child(inspection_light)


func _setup_lights() -> void:
	# No facial key light; cold spill only describes the vaults and shoulders.
	_add_omni("VaultSpill", Vector3(-2.2, 3.2, -3.1), Color("#7192bd"), 0.14, 4.0)
	_add_omni("RearSpill", Vector3(1.7, 2.3, -5.0), Color("#4c6b94"), 0.07, 3.0)
	_add_omni("ShoulderRim", Vector3(-0.7, 2.15, -1.8), Color("#7d9ec4"), 0.13, 2.0)
	hand_bounce = _add_omni("HandPaperBounce", Vector3(0.0, 1.25, 0.98),
			Color("#ffe4b2"), 0.22, 0.95)
	hand_bounce.light_cull_mask = 2
	hand_bounce.light_volumetric_fog_energy = 0.0


func _add_omni(node_name: String, point: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = node_name
	light.position = point
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 2.0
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
			# Local reflected spill reveals the base without removing the flame's shadows.
			var bounce := _add_omni("CandleBaseBounce_%02d" % flames.size(),
					Vector3(point.x, 0.96, point.z) + toward_player * 0.19, Color("#ffb85b"), 0.04, 0.60)
			bounce.omni_attenuation = 1.2
			if point.x < 0.0:
				var rear_bounce := _add_omni("CandleRearBounce_01",
						Vector3(-0.63, 1.35, 0.32), Color("#ffb85b"), 0.18, 1.05)
				rear_bounce.omni_attenuation = 1.2
				rear_bounce.light_cull_mask = 1
				rear_bounce.light_volumetric_fog_energy = 0.0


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
	pause_panel.menu_requested.connect(_show_title)
	pause_panel.quit_requested.connect(_quit_game)


func _setup_inspection_note(layer: CanvasLayer) -> void:
	inspection_note = RichTextLabel.new()
	inspection_note.name = "InspectionNote"
	inspection_note.anchor_left = 0.08
	inspection_note.anchor_right = 0.92
	inspection_note.anchor_top = 0.84
	inspection_note.anchor_bottom = 0.99
	inspection_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inspection_note.focus_mode = Control.FOCUS_NONE
	inspection_note.scroll_active = false
	inspection_note.bbcode_enabled = true
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Georgia", "Times New Roman", "Times"])
	font.allow_system_fallback = true
	inspection_note.add_theme_font_override("normal_font", font)
	inspection_note.add_theme_font_size_override("normal_font_size", 20)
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
	combat_audio.route_props(ritual_props)
	audio = AudioStreamPlayer.new()
	audio.name = "ChapelAir"
	audio.process_mode = Node.PROCESS_MODE_PAUSABLE
	audio.stream = CHAPEL_AMBIENCE_SOUND
	audio.volume_linear = 0.0
	audio.bus = combat_audio.mix_bus
	add_child(audio)
	audio.play()
	card_sound = AudioStreamPlayer.new()
	card_sound.name = "CardSound"
	card_sound.process_mode = Node.PROCESS_MODE_PAUSABLE
	card_sound.volume_db = -1.0
	card_sound.max_polyphony = 1
	card_sound.bus = combat_audio.effects_bus
	add_child(card_sound)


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
	var pause_requested := event.is_action_pressed("pause")
	if view_state == ViewState.RESULT:
		if pause_requested:
			_show_title()
		get_viewport().set_input_as_handled()
		return
	if not _can_interact(pause_requested):
		_cancel_inspect_hold()
		get_viewport().set_input_as_handled()
		return
	if pause_requested:
		_set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()
		return
	if combat_active:
		_cancel_inspect_hold()
		get_viewport().set_input_as_handled()
		return
	if book.active():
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
		get_viewport().set_input_as_handled()
		return
	var inspect_pressed := event.is_action_pressed("inspect_card")
	if inspecting:
		if inspect_pressed:
			inspecting = false
			inspected_kind = CardTableView.Target.NONE
			inspected_index = -1
			_clear_hover()
			_play_card_sound(CARD_LOWER_SOUND)
		get_viewport().set_input_as_handled()
		return
	if inspect_pressed:
		_cancel_inspect_hold()
		get_viewport().set_input_as_handled()
		return
	if warden_motion:
		if event is InputEventMouseMotion:
			if event.screen_relative.length_squared() > 0.0:
				warden_motion.note_activity()
		elif event.is_pressed():
			warden_motion.note_activity()
	var select_pressed := event.is_action_pressed("select_card")
	if event.is_action_released("select_card"):
		_update_inspect_hold(true)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("center_view"):
		_cancel_inspect_hold()
		look_target = Vector2.ZERO
		hand_motion = false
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
		get_viewport().set_input_as_handled()


func _click_table() -> void:
	hand_motion = false
	match hovered_kind:
		CardTableView.Target.BOOK:
			book.open()
			look_target = look_smoothed
			_clear_hover()
			_switch_mouse_mode(false)
		CardTableView.Target.BELL:
			if table.begin_turn_end():
				combat_active = true
				combat_step = null
				combat_clock = 0.0
				combat_impacted = false
				combat_impact_clock = 0.0
				selected_card = -1
				offerings.clear()
				_clear_hover()
				bell_look_remaining = BELL_LOOK_HOLD
				look_target = look_smoothed
				ritual_props.ring()
				table_view.refresh_stats()
		CardTableView.Target.DECK:
			if not table.draw(hovered_index).is_empty():
				table_view.drawn(hovered_index)
				_play_card_sound(CARD_LIFT_SOUND)
				_clear_hover()
			else:
				table_view.refuse_draw(hovered_index)
		CardTableView.Target.HAND:
			if table.needs_draw:
				return
			selected_card = -1 if selected_card == hovered_index else hovered_index
			offerings.clear()
			_play_card_sound(CARD_PLACE_SOUND if selected_card < 0 else CARD_LIFT_SOUND)
			if warden_motion and selected_card >= 0:
				warden_motion.look_at_card(table_view.to_global(table_view.hand_homes[selected_card].origin))
		CardTableView.Target.LANE:
			if selected_card < 0 or table.needs_draw:
				return
			if table.play(selected_card, hovered_index, offerings):
				table_view.played(selected_card, hovered_index, offerings)
				combat_audio.sacrificed(offerings)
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


func _can_hold_inspect() -> bool:
	return selected_card < 0 and offerings.is_empty() and not table.needs_draw \
			and hovered_kind in [CardTableView.Target.HAND, CardTableView.Target.LANE,
			CardTableView.Target.ENEMY, CardTableView.Target.INTENT] \
			and not table_view.inspected_id(hovered_kind, hovered_index).is_empty()


func _cancel_inspect_hold() -> void:
	_hold_kind = CardTableView.Target.NONE
	_hold_index = -1
	_hold_started_usec = 0
	_hold_inspects = false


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
		_update_inspection_note()
		_clear_hover()
		_play_card_sound(CARD_INSPECT_SOUND)
	elif released:
		_cancel_inspect_hold()
		_click_table()


func _update_inspection_note() -> void:
	var id := table_view.inspected_id(inspected_kind, inspected_index)
	var family := CardTable.family(id)
	var ability := CardTable.ability(id)
	var text := "[center][font_size=21][color=#d6bc85]%s[/color][/font_size]" % family
	if not ability.is_empty():
		text += "\n[font_size=18]%s[/font_size]" % ability
	inspection_note.text = text + "[/center]"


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
	if not get_tree().paused and view_state != ViewState.QUITTING:
		elapsed += delta
		_update_audio(delta)
		if warden_motion:
			warden_motion.update(delta, view_state == ViewState.PLAYING and selected_card < 0
					and not inspecting and not combat_active)
		_update_camera(delta)
		if view_state == ViewState.PLAYING:
			_advance_combat(delta)
		table_view.strike_elapsed = combat_clock if combat_active else 0.0
		inspection_light.visible = inspecting
		hand_bounce.visible = not inspecting
		table_view.animate(delta, selected_card, offerings, hovered_kind, hovered_index,
				inspected_kind, inspected_index, camera)
		ritual_props.animate(delta, view_state == ViewState.PLAYING and table.can_ring() and not combat_active,
				hovered_kind == CardTableView.Target.BELL)
		var was_reading := book.active()
		book.animate(delta, view_state == ViewState.PLAYING and not inspecting
				and not combat_active and hovered_kind == CardTableView.Target.BOOK)
		if was_reading and not book.active():
			_clear_hover()
			_switch_mouse_mode(view_state == ViewState.PLAYING)
		_update_fire()
		retro_material.set_shader_parameter("clock", elapsed)
	var can_interact := _can_interact()
	aim_dot.visible = can_interact and not inspecting and not combat_active and not book.active()
	aim_dot.set_targeted(aim_dot.visible and hovered_kind != CardTableView.Target.NONE)
	inspection_note.visible = can_interact and inspecting \
			and not table_view.inspected_id(inspected_kind, inspected_index).is_empty()


func _physics_process(_delta: float) -> void:
	if not _can_interact() or inspecting or combat_active or book.active():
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
		if hovered_kind == CardTableView.Target.LANE and table.lanes[hovered_index].is_empty() \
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
				_show_result()
		return
	if not combat_impacted and combat_clock >= CardMotion.impact_at(combat_step):
		combat_impacted = true
		combat_impact_clock = combat_clock
		table_view.impact_step(combat_step)
		combat_audio.impact_step(combat_step, combat_defender_id)
		if combat_step.kind == "hit":
			if combat_step.card_id in ["executioner", "stone_guardian"]:
				table_kick = 0.003
			if combat_step.direct:
				ritual_props.score(table.balance, combat_step.amount, combat_step.enemy)
	var duration := CardMotion.duration(combat_step)
	if combat_step.kind == "hit" and combat_step.direct and combat_impacted:
		duration = maxf(duration, combat_impact_clock + RitualProps.SCORE_DURATION)
	if combat_clock >= duration:
		table_view.finish_step()
		_next_combat_step()


func _next_combat_step() -> void:
	combat_step = table.next_step()
	combat_clock = 0.0
	combat_impacted = false
	combat_impact_clock = 0.0
	combat_defender_id = ""
	if combat_step != null:
		table_view.begin_step(combat_step)
		# The model has already removed casualties, but the view still owns their identity.
		if combat_step.kind == "hit" and is_instance_valid(table_view.struck):
			combat_defender_id = table_view.struck.get_meta("card_id")
		combat_audio.begin_step(combat_step, combat_defender_id)


func _show_result() -> void:
	view_state = ViewState.RESULT
	start_elapsed = 0.0
	start_from = camera.transform
	_clear_hover()
	inspecting = false
	inspected_kind = CardTableView.Target.NONE
	inspected_index = -1
	inspection_note.visible = false
	_switch_mouse_mode(false)
	pause_panel.set_open(true, false, table.result)


func _update_camera(delta: float) -> void:
	if book.active():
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
		var destination := Transform3D(
				Basis.from_euler(TITLE_ROTATION if returning else Vector3(BOARD_PITCH, 0.0, 0.0)),
				(TITLE_POSITION if returning else BOARD_POSITION) + breath)
		camera.transform = start_from.interpolate_with(destination, weight)
		camera.fov = lerpf(GAME_FOV if returning else TITLE_FOV,
				TITLE_FOV if returning else GAME_FOV, weight)
		if not returning and start_elapsed >= START_DURATION:
			view_state = ViewState.PLAYING
			input_ready_frame = Engine.get_process_frames() + 2
			Input.flush_buffered_events()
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


func _can_interact(allow_paused: bool = false) -> bool:
	return view_state == ViewState.PLAYING and (allow_paused or not get_tree().paused) \
			and Engine.get_process_frames() >= input_ready_frame


func _update_fire() -> void:
	for i in flames.size():
		var flicker := 1.0 + sin(elapsed * 3.7 + i * 2.71) * 0.025 + sin(elapsed * 6.1 + i) * 0.012
		flames[i].scale = Vector3(1.0 / sqrt(flicker), flicker, 1.0)
		flames[i].look_at(camera.global_position, Vector3.UP, true)
		flame_materials[i].set_shader_parameter("clock", elapsed)
	for i in candle_lights.size():
		candle_lights[i].light_energy = light_energies[i] * (
				1.0 + sin(elapsed * 0.91 + i * 2.71) * 0.016 + sin(elapsed * 1.73 + i) * 0.008)


func _update_audio(delta: float) -> void:
	ambience_intro = minf(ambience_intro + delta / AMBIENCE_FADE_IN, 1.0)
	var ducking := effects_volume > 0.0 and (
			card_sound.playing or combat_audio.sounding() or ritual_props.sounding())
	var duration := AMBIENCE_DUCK_IN if ducking else AMBIENCE_DUCK_OUT
	ambience_duck = move_toward(ambience_duck, 1.0 if ducking else 0.0, delta / duration)
	_apply_ambience_volume()


func _apply_ambience_volume() -> void:
	var duck_db := AMBIENCE_DUCK_DB * smoothstep(0.0, 1.0, ambience_duck)
	audio.volume_linear = ambience_volume * smoothstep(0.0, 1.0, ambience_intro) * db_to_linear(duck_db)


func _play_card_sound(stream: AudioStream, pitch: float = 1.0) -> void:
	card_sound.stop()
	card_sound.pitch_scale = pitch
	card_sound.stream = stream
	card_sound.play()


func _on_book_sound(action: String) -> void:
	if view_state == ViewState.PLAYING and not get_tree().paused:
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
		_show_title()
		_start_game()
	elif view_state == ViewState.PLAYING and get_tree().paused:
		_set_paused(false)


func _start_game() -> void:
	view_state = ViewState.STARTING
	start_elapsed = 0.0
	start_from = camera.transform
	pause_panel.set_open(false)
	_switch_mouse_mode(true)


func _show_title() -> void:
	if view_state == ViewState.QUITTING:
		return
	view_state = ViewState.TITLE
	# Keep buffered mouse events off the menu until the cursor mode is settled.
	pause_panel.hide()
	card_sound.stop()
	card_sound.stream = null
	combat_audio.reset()
	book.reset()
	get_tree().paused = false
	combat_active = false
	combat_step = null
	combat_clock = 0.0
	combat_impacted = false
	combat_impact_clock = 0.0
	combat_defender_id = ""
	bell_look_remaining = 0.0
	table_kick = 0.0
	table.reset()
	table_view.reset(table)
	ritual_props.reset()
	selected_card = -1
	offerings.clear()
	_clear_hover()
	inspecting = false
	inspected_kind = CardTableView.Target.NONE
	inspected_index = -1
	look_target = Vector2.ZERO
	look_smoothed = Vector2.ZERO
	inspection_light.visible = false
	inspection_note.visible = false
	if warden_motion:
		warden_motion.reset_reactions()
	_switch_mouse_mode(false)
	_update_camera(0.0)
	_update_fire()
	pause_panel.set_open(true, true)


func _set_paused(value: bool) -> void:
	get_tree().paused = value
	pause_panel.set_open(value)
	_clear_hover()
	_switch_mouse_mode(not value and not book.active())


func _quit_game() -> void:
	if view_state == ViewState.QUITTING:
		return
	view_state = ViewState.QUITTING
	pause_panel.set_open(false)
	_switch_mouse_mode(false)
	audio.stop()
	card_sound.stop()
	combat_audio.reset()
	book.reset()
	ritual_props.reset()
	# AudioServer releases stopped playbacks on its next mixing step.
	await get_tree().create_timer(maxf(0.05, AudioServer.get_time_to_next_mix() + 0.02)).timeout
	get_tree().quit()
