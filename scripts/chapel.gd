extends Node3D

const CARD_NAMES := ["bell", "moth", "eye", "vessel", "keys", "gate"]
const REST_POSITION := Vector3(0.0, 1.50, 1.48)
const REST_PITCH := -0.250
const BOARD_POSITION := Vector3(0.0, 1.40, 1.14)
const BOARD_PITCH := -0.55
const GAME_FOV := 55.0
const TITLE_POSITION := Vector3(-0.20, 1.55, 1.25)
const TITLE_ROTATION := Vector3(-0.11, 0.27, 0.0)
const TITLE_FOV := 50.0
const START_DURATION := 1.10
const CARD_SIZE := Vector2(0.20, 0.29)
const PauseMenu := preload("res://scripts/pause_menu.gd")
const AimDot := preload("res://scripts/aim_dot.gd")
const WardenMotion := preload("res://scripts/warden_motion.gd")
const CHAPEL_SCENE := preload("res://assets/chapel.glb")
const WARDEN_SCENE := preload("res://assets/warden.glb")
# Ambience 06: Benjamin Burnes/Abstraction, Novice Cello (Nov 2021), CC0.
# Reworked C2/G2 recordings: https://abstractionmusic.com/.
const CHAPEL_AMBIENCE_SOUND := preload("res://assets/audio/chapel.wav")
const AMBIENCE_FADE_IN := 0.45
const AMBIENCE_DUCK_DB := -4.5
const AMBIENCE_DUCK_IN := 0.10
const AMBIENCE_DUCK_OUT := 0.65
# Card actions: Kenney Casino Audio, CC0 1.0 — https://kenney.nl/assets/casino-audio (edit 02).
const CARD_LIFT_SOUND := preload("res://assets/audio/card_lift.wav")
const CARD_PLACE_SOUND := preload("res://assets/audio/card_place.wav")
const CARD_INSPECT_SOUND := preload("res://assets/audio/card_inspect.wav")
const CARD_LOWER_SOUND := preload("res://assets/audio/card_lower.wav")

enum ViewState { TITLE, STARTING, PLAYING, QUITTING }

var view_state := ViewState.TITLE
var start_elapsed := 0.0
var start_from := Transform3D.IDENTITY
var input_ready_frame := 0
var camera: Camera3D
var warden_motion: WardenMotion
var cards: Array[MeshInstance3D] = []
var card_homes: Array[Transform3D] = []
var card_materials: Array[ShaderMaterial] = []
var flames: Array[MeshInstance3D] = []
var candle_lights: Array[OmniLight3D] = []
var light_energies: Array[float] = []
var flame_materials: Array[ShaderMaterial] = []
var selected_card := -1
var hovered_card := -1
var inspecting := false
var look_target := Vector2.ZERO
var look_smoothed := Vector2.ZERO
var board_view := false
var view_blend := 0.0
var elapsed := 0.0
var retro_material: ShaderMaterial
var pause_panel: PauseMenu
var aim_dot: AimDot
var audio: AudioStreamPlayer
var card_sound: AudioStreamPlayer
var ambience_intro := 0.0
var ambience_duck := 0.0
var inspection_light: OmniLight3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().min_size = Vector2i(960, 600)
	get_window().size_changed.connect(_resize_rendering)
	_resize_rendering()
	_setup_input()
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


func _setup_input() -> void:
	for binding in [["toggle_board", KEY_W], ["pause", KEY_ESCAPE]]:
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
	inspection_light.visible = false
	camera.add_child(inspection_light)


func _setup_lights() -> void:
	# No facial key light; cold spill only describes the vaults and shoulders.
	_add_omni("VaultSpill", Vector3(-2.2, 3.2, -3.1), Color("#7192bd"), 0.14, 4.0)
	_add_omni("RearSpill", Vector3(1.7, 2.3, -5.0), Color("#4c6b94"), 0.07, 3.0)
	_add_omni("ShoulderRim", Vector3(-0.7, 2.15, -1.8), Color("#7d9ec4"), 0.13, 2.0)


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
		var toward_player := Vector3(REST_POSITION.x - point.x, 0.0,
				REST_POSITION.z - point.z).normalized()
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
						Vector3(point.x, 0.92, point.z - 0.31), Color("#ffb85b"), 0.025, 0.48)
				rear_bounce.omni_attenuation = 1.0


func _setup_cards() -> void:
	var mesh := PlaneMesh.new()
	mesh.size = CARD_SIZE
	var shape := BoxShape3D.new()
	shape.size = Vector3(CARD_SIZE.x, 0.012, CARD_SIZE.y)
	for i in CARD_NAMES.size():
		var card := MeshInstance3D.new()
		card.name = "Card_" + CARD_NAMES[i]
		card.position = Vector3((i % 3 - 1) * 0.29, 0.793, -0.20 if i < 3 else 0.20)
		card.rotation.y = [-0.025, 0.014, -0.01, 0.018, -0.02, 0.027][i]
		card.layers = 2
		card.mesh = mesh
		var material := ShaderMaterial.new()
		material.shader = preload("res://shaders/parchment.gdshader")
		material.set_shader_parameter("illustration", load("res://assets/cards/%s.svg" % CARD_NAMES[i]))
		card.material_override = material
		add_child(card)
		var area := Area3D.new()
		area.name = "CardTarget_" + CARD_NAMES[i]
		area.transform = card.transform
		area.collision_layer = 2
		area.collision_mask = 0
		area.set_meta("card_index", i)
		var collision := CollisionShape3D.new()
		collision.shape = shape
		area.add_child(collision)
		add_child(area)
		cards.append(card)
		card_homes.append(card.transform)
		card_materials.append(material)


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
	pause_panel = PauseMenu.new()
	layer.add_child(pause_panel)
	pause_panel.resumed.connect(_on_resumed)
	pause_panel.menu_requested.connect(_show_title)
	pause_panel.quit_requested.connect(_quit_game)


func _setup_audio() -> void:
	audio = AudioStreamPlayer.new()
	audio.name = "ChapelAir"
	audio.process_mode = Node.PROCESS_MODE_PAUSABLE
	audio.stream = CHAPEL_AMBIENCE_SOUND
	audio.volume_linear = 0.0
	add_child(audio)
	audio.play()
	card_sound = AudioStreamPlayer.new()
	card_sound.name = "CardSound"
	card_sound.process_mode = Node.PROCESS_MODE_PAUSABLE
	card_sound.volume_db = -1.0
	card_sound.max_polyphony = 1
	add_child(card_sound)


func _unhandled_input(event: InputEvent) -> void:
	var pause_requested := event.is_action_pressed("pause")
	if not _can_interact(pause_requested):
		get_viewport().set_input_as_handled()
		return
	if pause_requested:
		_set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()
		return
	if warden_motion:
		if event is InputEventMouseMotion:
			if event.screen_relative.length_squared() > 0.0:
				warden_motion.note_activity()
		elif event.is_pressed():
			warden_motion.note_activity()
	var previous_card := selected_card
	if event.is_action_pressed("toggle_board"):
		board_view = not board_view
		look_target = Vector2.ZERO
	if event is InputEventMouseMotion:
		var down_limit := -0.20 if board_view else -0.30
		look_target.x = clampf(look_target.x - event.screen_relative.x * 0.0018, -0.30, 0.30)
		look_target.y = clampf(look_target.y - event.screen_relative.y * 0.0018, down_limit, 0.16)
	if event.is_action_pressed("select_card") and not inspecting:
		if hovered_card >= 0:
			selected_card = -1 if selected_card == hovered_card else hovered_card
			_play_card_sound(CARD_PLACE_SOUND if selected_card < 0 else CARD_LIFT_SOUND)
	if event.is_action_pressed("inspect_card"):
		if inspecting:
			inspecting = false
			_play_card_sound(CARD_LOWER_SOUND)
		elif selected_card >= 0 or hovered_card >= 0:
			if hovered_card >= 0:
				selected_card = hovered_card
			inspecting = true
			_play_card_sound(CARD_INSPECT_SOUND)
	if warden_motion and selected_card >= 0 and selected_card != previous_card:
		warden_motion.look_at_card(to_global(card_homes[selected_card].origin))


func _process(delta: float) -> void:
	if not get_tree().paused and view_state != ViewState.QUITTING:
		elapsed += delta
		_update_audio(delta)
		if warden_motion:
			warden_motion.update(delta, view_state == ViewState.PLAYING and selected_card < 0)
		_update_camera(delta)
		_update_cards(delta)
		_update_fire()
		retro_material.set_shader_parameter("clock", elapsed)
	aim_dot.visible = _can_interact() and not inspecting
	aim_dot.set_targeted(aim_dot.visible and hovered_card >= 0)


func _physics_process(_delta: float) -> void:
	if not _can_interact() or inspecting:
		hovered_card = -1
		return
	var origin := camera.global_position
	var end := origin - camera.global_basis.z * 4.0
	var ray := PhysicsRayQueryParameters3D.create(origin, end, 2)
	ray.collide_with_areas = true
	ray.collide_with_bodies = false
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	hovered_card = int(hit.collider.get_meta("card_index")) if not hit.is_empty() else -1


func _update_camera(delta: float) -> void:
	var breath := Vector3(sin(elapsed * 0.43) * 0.002, sin(elapsed * 0.71) * 0.003, 0.0)
	if view_state == ViewState.TITLE:
		camera.position = TITLE_POSITION + breath
		camera.rotation = TITLE_ROTATION
		camera.fov = TITLE_FOV
		return
	if view_state == ViewState.STARTING:
		start_elapsed = minf(start_elapsed + delta, START_DURATION)
		var t := start_elapsed / START_DURATION
		var weight := t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
		var destination := Transform3D(Basis.from_euler(Vector3(REST_PITCH, 0.0, 0.0)),
				REST_POSITION + breath)
		camera.transform = start_from.interpolate_with(destination, weight)
		camera.fov = lerpf(TITLE_FOV, GAME_FOV, weight)
		if start_elapsed >= START_DURATION:
			view_state = ViewState.PLAYING
			input_ready_frame = Engine.get_process_frames() + 2
			Input.flush_buffered_events()
		return
	var blend := 1.0 - exp(-delta * 9.0)
	look_smoothed = look_smoothed.lerp(look_target, blend)
	view_blend = lerpf(view_blend, 1.0 if board_view else 0.0, blend)
	camera.position = REST_POSITION.lerp(BOARD_POSITION, view_blend) + breath
	camera.rotation = Vector3(lerpf(REST_PITCH, BOARD_PITCH, view_blend) + look_smoothed.y,
			look_smoothed.x, 0.0)
	camera.fov = GAME_FOV


func _can_interact(allow_paused: bool = false) -> bool:
	return view_state == ViewState.PLAYING and (allow_paused or not get_tree().paused) \
			and Engine.get_process_frames() >= input_ready_frame


func _update_cards(delta: float) -> void:
	var blend := 1.0 - exp(-delta * 11.0)
	inspection_light.visible = inspecting
	var half_height := tan(deg_to_rad(camera.fov) * 0.5)
	var aspect := float(get_window().size.x) / get_window().size.y
	var inspection_distance := maxf(0.48, maxf(CARD_SIZE.y / (2.0 * half_height * 0.64),
			CARD_SIZE.x / (2.0 * half_height * aspect * 0.72)))
	for i in cards.size():
		var target := card_homes[i]
		var attention := 0.0
		if i == selected_card and inspecting:
			target = Transform3D(camera.global_basis * Basis(Vector3.RIGHT, PI / 2.0),
					camera.global_position - camera.global_basis.z * inspection_distance - camera.global_basis.y * 0.015)
			attention = 0.1
		elif i == selected_card:
			target.origin += Vector3(0.0, 0.105, 0.025)
			target.basis = Basis(Vector3.RIGHT, 0.20) * target.basis
			attention = 0.5
		elif i == hovered_card:
			target.origin.y += 0.009
			attention = 0.65
		cards[i].transform = cards[i].transform.interpolate_with(target, blend)
		card_materials[i].set_shader_parameter("attention", attention)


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
	var ducking := card_sound.playing
	var duration := AMBIENCE_DUCK_IN if ducking else AMBIENCE_DUCK_OUT
	ambience_duck = move_toward(ambience_duck, 1.0 if ducking else 0.0, delta / duration)
	var duck_db := AMBIENCE_DUCK_DB * smoothstep(0.0, 1.0, ambience_duck)
	audio.volume_linear = smoothstep(0.0, 1.0, ambience_intro) * db_to_linear(duck_db)


func _play_card_sound(stream: AudioStream) -> void:
	card_sound.stop()
	card_sound.stream = stream
	card_sound.play()


func _switch_mouse_mode(captured: bool) -> void:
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
	get_tree().paused = false
	selected_card = -1
	hovered_card = -1
	inspecting = false
	board_view = false
	view_blend = 0.0
	look_target = Vector2.ZERO
	look_smoothed = Vector2.ZERO
	inspection_light.visible = false
	for i in cards.size():
		cards[i].transform = card_homes[i]
		card_materials[i].set_shader_parameter("attention", 0.0)
	if warden_motion:
		warden_motion.reset_reactions()
	_switch_mouse_mode(false)
	_update_camera(0.0)
	_update_fire()
	pause_panel.set_open(true, true)


func _set_paused(value: bool) -> void:
	get_tree().paused = value
	pause_panel.set_open(value)
	hovered_card = -1
	_switch_mouse_mode(not value)


func _quit_game() -> void:
	if view_state == ViewState.QUITTING:
		return
	view_state = ViewState.QUITTING
	pause_panel.set_open(false)
	_switch_mouse_mode(false)
	audio.stop()
	card_sound.stop()
	# AudioServer releases stopped playbacks on its next mixing step.
	await get_tree().create_timer(maxf(0.05, AudioServer.get_time_to_next_mix() + 0.02)).timeout
	get_tree().quit()
