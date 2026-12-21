extends Node3D

const BELL_POSITION := Vector3(-0.765, 0.78, 0.190)
const SCALE_POSITION := Vector3(-0.765, 0.78, -0.165)
const SCALE_SIZE := 1.38
const SCALE_YAW := 0.551
# One coordinate table only: each corridor ends at MASK_SEATS[slot].
# Postures are deterministic yaw, pitch and roll, not 48 repeated bases.
const MASK_SEATS: Array[Vector3] = [
	Vector3(-0.01800, -0.16967680, -0.04200),
	Vector3(0.01800, -0.16987251, -0.04200),
	Vector3(0.00000, -0.15140721, -0.02100),
	Vector3(-0.04200, -0.16924947, -0.01400),
	Vector3(-0.00700, -0.16985986, 0.00700),
	Vector3(0.02100, -0.16970314, 0.00000),
	Vector3(0.01400, -0.16914657, 0.03150),
	Vector3(-0.03500, -0.16945026, 0.01750),
	Vector3(-0.01400, -0.16993078, 0.03850),
	Vector3(0.04200, -0.16946782, -0.02100),
	Vector3(0.04550, -0.16914606, 0.01050),
	Vector3(0.02800, -0.14555350, 0.02100),
	Vector3(-0.03850, -0.14735734, -0.03150),
	Vector3(-0.02450, -0.14598710, 0.00350),
	Vector3(-0.02800, -0.14463098, 0.03850),
	Vector3(0.03500, -0.14504977, -0.03500),
	Vector3(0.00000, -0.14641551, 0.03150),
	Vector3(0.04900, -0.14314736, 0.00350),
	Vector3(-0.01400, -0.14091799, -0.03850),
	Vector3(-0.04900, -0.13667493, 0.00000),
	Vector3(0.02100, -0.13763828, -0.00350),
	Vector3(-0.00350, -0.12344526, 0.00700),
	Vector3(0.01050, -0.12445506, -0.02800),
	Vector3(0.01750, -0.12476061, 0.04550),
	Vector3(0.04550, -0.12233403, -0.01400),
	Vector3(-0.02800, -0.12359194, -0.01050),
	Vector3(-0.01050, -0.12071403, 0.04900),
	Vector3(-0.03500, -0.11988692, -0.03500),
	Vector3(0.03150, -0.11753982, -0.03850),
	Vector3(0.02100, -0.11076878, 0.00350),
	Vector3(-0.04900, -0.10368061, -0.01050),
	Vector3(-0.01050, -0.10294955, -0.01050),
	Vector3(0.00700, -0.10346675, 0.03500),
	Vector3(-0.02450, -0.09911960, 0.04200),
	Vector3(0.04900, -0.09521723, -0.00700),
	Vector3(-0.02450, -0.09607885, -0.04200),
	Vector3(0.01400, -0.09464208, -0.01750),
	Vector3(0.03150, -0.08971009, -0.03850),
	Vector3(-0.01050, -0.08655948, 0.02100),
	Vector3(-0.03150, -0.07974264, -0.01050),
	Vector3(0.02450, -0.07761113, 0.04200),
	Vector3(-0.00350, -0.07164373, -0.00350),
	Vector3(0.04900, -0.06858956, 0.01050),
	Vector3(-0.02800, -0.07022803, 0.04200),
	Vector3(-0.01750, -0.07113742, -0.04550),
	Vector3(0.02450, -0.06666498, -0.01750),
	Vector3(0.00000, -0.06475559, 0.04550),
	Vector3(0.02100, -0.06510279, -0.04550),
]
# Intermediate corridor points only, in metres.
const MASK_ROUTES := [
	[Vector3(0.000000, -0.13492838, 0.096000), Vector3(-0.012000, -0.13569388, 0.066000)],
	[Vector3(0.000000, -0.13514354, 0.096000), Vector3(0.018000, -0.13572048, 0.066000)],
	[Vector3(0.090000, -0.13453765, 0.000000), Vector3(0.066000, -0.13453765, 0.000000), Vector3(0.012000, -0.15065721, -0.012000)],
	[Vector3(-0.084000, -0.13203637, -0.048000), Vector3(-0.048000, -0.13293519, -0.036000), Vector3(-0.036000, -0.14394807, -0.030000)],
	[Vector3(0.000000, -0.13510986, 0.096000), Vector3(-0.012000, -0.13510986, 0.072000), Vector3(-0.012000, -0.13592420, 0.066000)],
	[Vector3(0.084000, -0.13497596, -0.048000), Vector3(0.054000, -0.13528214, -0.030000), Vector3(0.048000, -0.13782255, -0.030000)],
	[Vector3(-0.048000, -0.13442964, 0.084000), Vector3(-0.036000, -0.13442964, 0.060000), Vector3(-0.036000, -0.13517203, 0.054000), Vector3(0.012000, -0.16839657, 0.036000)],
	[Vector3(0.048000, -0.13423095, 0.084000), Vector3(0.030000, -0.13466554, 0.060000), Vector3(-0.024000, -0.15195368, 0.048000)],
	[Vector3(0.000000, -0.13468928, 0.096000), Vector3(-0.012000, -0.13552268, 0.066000), Vector3(-0.006000, -0.14956023, 0.048000), Vector3(-0.012000, -0.16260483, 0.048000)],
	[Vector3(0.048000, -0.13485835, -0.084000), Vector3(0.042000, -0.13485835, -0.021000)],
	[Vector3(0.084000, -0.13293827, -0.048000), Vector3(0.054000, -0.13323692, -0.030000), Vector3(0.054000, -0.14382451, 0.006000), Vector3(0.048000, -0.16641018, 0.012000)],
	[Vector3(0.048000, -0.13495401, 0.084000), Vector3(0.030000, -0.13495401, 0.066000), Vector3(0.024000, -0.14191972, 0.030000)],
	[Vector3(-0.090000, -0.13513133, 0.000000), Vector3(-0.060000, -0.13587519, -0.018000), Vector3(-0.042000, -0.14009686, -0.036000)],
	[Vector3(-0.090000, -0.13202741, 0.000000), Vector3(-0.036000, -0.13892748, 0.006000)],
	[Vector3(-0.048000, -0.13452510, 0.084000), Vector3(-0.030000, -0.13505377, 0.060000)],
	[Vector3(0.084000, -0.13513466, -0.048000), Vector3(0.054000, -0.13546023, -0.030000), Vector3(0.048000, -0.13796658, -0.030000)],
	[Vector3(-0.084000, -0.12019044, -0.048000), Vector3(-0.042000, -0.12019044, -0.030000), Vector3(-0.006000, -0.12177116, 0.006000), Vector3(0.000000, -0.12796450, 0.006000), Vector3(0.006000, -0.13602300, 0.012000), Vector3(0.000000, -0.14291221, 0.018000)],
	[Vector3(0.090000, -0.13440777, 0.000000), Vector3(0.066000, -0.13454026, 0.000000), Vector3(0.060000, -0.13703743, 0.006000)],
	[Vector3(-0.084000, -0.12000290, -0.048000), Vector3(-0.036000, -0.12000290, -0.036000), Vector3(-0.024000, -0.12314175, -0.030000), Vector3(-0.018000, -0.13118745, -0.036000)],
	[Vector3(-0.090000, -0.13570234, 0.000000), Vector3(-0.066000, -0.13570234, 0.000000)],
	[Vector3(0.084000, -0.12103495, -0.048000), Vector3(0.036000, -0.12185332, -0.006000), Vector3(0.030000, -0.12475086, -0.006000), Vector3(0.024000, -0.13167005, 0.000000)],
	[Vector3(0.000000, -0.11918347, 0.096000), Vector3(-0.006000, -0.11956685, 0.030000)],
	[Vector3(0.048000, -0.12239013, -0.084000)],
	[Vector3(0.048000, -0.12451061, 0.084000)],
	[Vector3(0.084000, -0.12198215, -0.048000), Vector3(0.048000, -0.12198215, -0.012000)],
	[Vector3(-0.084000, -0.12007890, -0.048000), Vector3(-0.036000, -0.12007890, -0.018000)],
	[Vector3(0.000000, -0.12046403, 0.096000), Vector3(-0.012000, -0.12046403, 0.054000)],
	[Vector3(-0.084000, -0.11963692, -0.048000)],
	[Vector3(0.048000, -0.11728982, -0.084000)],
	[Vector3(0.084000, -0.09318905, 0.000000), Vector3(0.036000, -0.09379259, -0.012000), Vector3(0.024000, -0.10039934, -0.006000), Vector3(0.024000, -0.10478704, 0.000000)],
	[Vector3(-0.084000, -0.10343061, 0.000000)],
	[Vector3(-0.084000, -0.09240004, -0.048000), Vector3(-0.042000, -0.09240004, -0.036000), Vector3(-0.024000, -0.09382517, -0.024000)],
	[Vector3(0.000000, -0.09744977, 0.096000), Vector3(0.012000, -0.09744977, 0.060000), Vector3(0.012000, -0.09847044, 0.042000), Vector3(0.006000, -0.10228104, 0.036000)],
	[Vector3(-0.048000, -0.09886960, 0.084000), Vector3(-0.030000, -0.09886960, 0.048000)],
	[Vector3(0.084000, -0.09496723, 0.000000)],
	[Vector3(-0.048000, -0.09582885, -0.084000)],
	[Vector3(0.084000, -0.08864998, -0.048000), Vector3(0.030000, -0.08864998, -0.030000), Vector3(0.024000, -0.08930343, -0.018000)],
	[Vector3(0.048000, -0.08946009, -0.084000)],
	[Vector3(0.000000, -0.07573389, 0.096000), Vector3(-0.006000, -0.07573389, 0.048000), Vector3(-0.006000, -0.08068775, 0.030000)],
	[Vector3(-0.084000, -0.07845867, -0.048000), Vector3(-0.042000, -0.07845867, -0.018000)],
	[Vector3(0.048000, -0.07736113, 0.084000)],
	[Vector3(0.000000, -0.05964373, 0.096000), Vector3(0.000000, -0.05964373, 0.006000)],
	[Vector3(0.084000, -0.06833956, 0.000000)],
	[Vector3(-0.048000, -0.06997803, 0.084000)],
	[Vector3(-0.048000, -0.07088742, -0.084000)],
	[Vector3(0.084000, -0.06432349, -0.048000), Vector3(0.036000, -0.06432349, -0.018000), Vector3(0.030000, -0.06519220, -0.018000)],
	[Vector3(0.000000, -0.05475559, 0.096000), Vector3(0.000000, -0.05475559, 0.045500)],
	[Vector3(0.048000, -0.06485279, -0.084000)],
]
const RING_DURATION := 0.94
const SCORE_DURATION := 0.96
const DROP_DURATION := 0.32
const DROP_SPREAD := 0.20
const BELL_STRIKE := 0.075
const BUTTON_REST := 0.155
const BUTTON_TRAVEL := 0.028
const SPRING_HEIGHT := 0.048
const PAN_FLOOR := -0.183
const ARM_SPAN := 0.140
const PIVOT_HEIGHT := 0.355
const PAN_CAPACITY := 48
const SAMPLE_RATE := 22050
# Kenney Vleugels (Kenney.nl), CC0 1.0:
# https://kenney.nl/assets/casino-audio (1.1): die-throw-1/2/3/4.
# https://kenney.nl/assets/rpg-audio: metalClick.
# License: https://creativecommons.org/publicdomain/zero/1.0/
# Edits: cropped single hard-die contacts, quiet short metal contact layer,
# gentle HP/LP, fades/level matching, three unequal recorded-grain rebounds.
# Each 0.34 s PCM file is ONE landing voice; _clink still runs once per head.
const BONE_FOLEY := [
	preload("res://assets/audio/foley/skull_land_1.wav"),
	preload("res://assets/audio/foley/skull_land_2.wav"),
	preload("res://assets/audio/foley/skull_land_3.wav"),
	preload("res://assets/audio/foley/skull_land_4.wav"),
]
const BRASS_COLOR := Color("#a0804d")
const WARM_COLOR := Color("#e1bd7c")
const HIDDEN_COIN := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)

class MetalBatch:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

var _built := false
var _limit := 6
var _bell: Node3D
var _dome: MeshInstance3D
var _button: Node3D
var _bell_target: Area3D
var _beam: Node3D
var _hangers: Array[Node3D] = []
var _piles: Array[MultiMeshInstance3D] = []
var _falling: MultiMeshInstance3D
var _pan_counts: Array[int] = [0, 0]
var _coin_cursor: Array[int] = [0, 0]
var _brass: StandardMaterial3D
var _edge: StandardMaterial3D
var _iron: StandardMaterial3D
var _engraving: StandardMaterial3D
var _bell_trim: StandardMaterial3D
var _patina: StandardMaterial3D
var _spring: MeshInstance3D
var _bell_audio: AudioStreamPlayer3D
var _coin_audio: Array[AudioStreamPlayer3D] = []
var _voice := 0
var _attention := 0.0
var _ring_clock := RING_DURATION
var _score_clock := SCORE_DURATION
var _angle := 0.0
var _angle_from := 0.0
var _angle_to := 0.0
var _drop_count := 0
var _landed := 0
var _drop_side := 0
var _drop_slot := 0


func setup(bell_kind: int, limit: int) -> void:
	_limit = maxi(limit, 1)
	if not _built:
		_brass = _metal(Color("#987343"), 0.52, 0.65)
		_edge = _metal(Color("#ceab6c"), 0.39, 0.69)
		_iron = _metal(Color("#39352f"), 0.63, 0.64)
		_engraving = _metal(Color("#252a21"), 0.88, 0.25)
		_patina = _metal(Color("#405447"), 0.83, 0.36)
		_bell_trim = _metal(BRASS_COLOR, 0.48, 0.68)
		_bell_trim.emission_enabled = true
		_bell_trim.emission = WARM_COLOR
		_build_bell()
		_build_scale()
		_build_audio()
		_built = true
	_bell_target.set_meta("target_kind", bell_kind)
	_bell_target.set_meta("target_index", 0)
	reset()


func reset() -> void:
	if not _built:
		return
	_bell_audio.stop()
	for voice in _coin_audio:
		voice.stop()
		voice.volume_db = -5.0
		voice.pitch_scale = 1.0
	_voice = 0
	_attention = 0.0
	_ring_clock = RING_DURATION
	_score_clock = SCORE_DURATION
	_angle = 0.0
	_angle_from = 0.0
	_angle_to = 0.0
	_drop_count = 0
	_landed = 0
	_drop_side = 0
	_drop_slot = 0
	_falling.multimesh.instance_count = 0
	for side in 2:
		_pan_counts[side] = 0
		_coin_cursor[side] = 0
		_piles[side].multimesh.visible_instance_count = 0
		_hangers[side].rotation = Vector3.ZERO
	_beam.rotation = Vector3.ZERO
	_dome.rotation = Vector3.ZERO
	_pose_bell()
	_bell_trim.albedo_color = BRASS_COLOR
	_bell_trim.emission_energy_multiplier = 0.0


func ring() -> void:
	if not _built:
		return
	_ring_clock = 0.0
	# Immediate travel survives the caller's camera change on this same frame.
	_pose_bell()
	_bell_audio.play()


func sounding() -> bool:
	if not _built:
		return false
	if _bell_audio.playing or _ring_clock < RING_DURATION or _landed < _drop_count:
		return true
	for voice in _coin_audio:
		if voice.playing:
			return true
	return false


func score(balance: int, amount: int, enemy: bool) -> void:
	if not _built:
		return
	# A replacement hit settles the previous batch, never leaves an event queue.
	_finish_coins()
	_angle_from = _angle
	_angle_to = -clampf(float(balance) / float(_limit), -1.15, 1.15) * 0.24
	_score_clock = 0.0
	_drop_side = 1 if enemy else 0
	_drop_count = maxi(amount, 0)
	_landed = 0
	_drop_slot = _coin_cursor[_drop_side]
	# One instance per point in THIS hit, not one node per point in the battle.
	_falling.multimesh.instance_count = _drop_count
	_falling.multimesh.visible_instance_count = -1
	_falling.multimesh.custom_aabb = _fall_bounds(_drop_count)
	for i in _drop_count:
		_falling.multimesh.set_instance_transform(i, HIDDEN_COIN)


func animate(delta: float, available: bool, hovered: bool) -> void:
	if not _built:
		return
	var step := maxf(delta, 0.0)
	var attention := (1.0 if hovered else 0.24) if available else 0.0
	_attention = lerpf(_attention, attention, 1.0 - exp(-step * 15.0))
	_bell_trim.albedo_color = BRASS_COLOR.lerp(WARM_COLOR, _attention)
	_bell_trim.emission_energy_multiplier = 0.16 * _attention
	_ring_clock = minf(_ring_clock + step, RING_DURATION)
	_pose_bell()
	_score_clock = minf(_score_clock + step, SCORE_DURATION)
	# The beam takes the load at the first impact, not while souls are in the air.
	var progress := clampf((_score_clock - DROP_DURATION) / (SCORE_DURATION - DROP_DURATION), 0.0, 1.0)
	var travel := smoothstep(0.0, 1.0, minf(progress / 0.75, 1.0))
	var impulse := sin(progress * TAU * 1.5) * exp(-progress * 5.0) * (1.0 - progress)
	var direction := -1.0 if _drop_side == 0 else 1.0
	_angle = lerpf(_angle_from, _angle_to, travel) + direction * impulse * 0.040
	_beam.rotation.z = _angle
	for side in 2:
		var sway := impulse * (0.075 if side == _drop_side else -0.030)
		# Counter-rotation keeps the suspended pans level under the moving beam.
		_hangers[side].rotation.z = -_angle + sway
	_animate_coins()


func _pose_bell() -> void:
	var press := 0.0
	if _ring_clock < BELL_STRIKE:
		press = lerpf(0.32, 1.0, smoothstep(0.0, BELL_STRIKE, _ring_clock))
	elif _ring_clock < 0.12:
		press = 1.0
	elif _ring_clock < 0.32:
		var release := (_ring_clock - 0.12) / 0.20
		press = pow(1.0 - release, 2.0) * (1.0 + 0.18 * sin(release * TAU))
	_button.position.y = BUTTON_REST + 0.002 * _attention - BUTTON_TRAVEL * press
	_button.rotation.z = press * 0.035
	_spring.scale.y = (SPRING_HEIGHT + 0.002 * _attention - BUTTON_TRAVEL * press) / SPRING_HEIGHT
	var struck := maxf(_ring_clock - BELL_STRIKE, 0.0)
	var vibration := sin(struck * TAU * 8.0) * exp(-struck * 19.0)
	_dome.rotation.z = vibration * 0.018 if struck < 0.30 else 0.0
	_dome.position.y = -0.0025 * maxf(sin(struck * PI / 0.14), 0.0) if struck < 0.14 else 0.0


func _build_bell() -> void:
	_bell = _node(self, "RitualBell", BELL_POSITION)
	_lathe(_bell, [
		Vector2(0.0, 0.0), Vector2(0.108, 0.0), Vector2(0.116, 0.006),
		Vector2(0.116, 0.014), Vector2(0.110, 0.019), Vector2(0.108, 0.028),
		Vector2(0.097, 0.034), Vector2(0.0, 0.034)
	], Vector3.ZERO, _iron)
	_lathe(_bell, [
		Vector2(0.101, 0.014), Vector2(0.115, 0.014), Vector2(0.115, 0.020),
		Vector2(0.109, 0.023), Vector2(0.109, 0.030), Vector2(0.100, 0.033)
	], Vector3.ZERO, _bell_trim)
	_lathe(_bell, [
		Vector2(0.103, 0.026), Vector2(0.107, 0.027),
		Vector2(0.107, 0.031), Vector2(0.101, 0.034)
	], Vector3.ZERO, _patina)
	var dome_profile: Array[Vector2] = [
		Vector2(0.0, 0.035), Vector2(0.096, 0.035), Vector2(0.103, 0.041),
		Vector2(0.100, 0.057), Vector2(0.091, 0.075), Vector2(0.076, 0.093),
		Vector2(0.055, 0.107), Vector2(0.029, 0.116), Vector2(0.012, 0.119),
		Vector2(0.0, 0.119)
	]
	_dome = _lathe(_bell, dome_profile, Vector3.ZERO, _brass, 64)
	_lathe(_dome, [
		Vector2(0.097, 0.035), Vector2(0.105, 0.037), Vector2(0.105, 0.044),
		Vector2(0.101, 0.047), Vector2(0.098, 0.047)
	], Vector3.ZERO, _edge)
	var chase_heights: Array[float] = []
	for j in 17:
		chase_heights.append(lerpf(0.049, 0.108, float(j) / 16.0))
	for point in dome_profile:
		if point.y > 0.049 and point.y < 0.108:
			chase_heights.append(point.y)
	chase_heights.sort()
	for i in 12:
		var angle := TAU * float(i) / 12.0
		var chase := PackedVector3Array()
		var leaf := PackedVector3Array()
		for height in chase_heights:
			var t := inverse_lerp(0.049, 0.108, height)
			var theta := angle + sin(t * PI) * 0.12
			# The dark bed keys into the shell; the gold crest stands above its lip.
			chase.append(_dome_point(dome_profile, height, theta, -0.0008))
			leaf.append(_dome_point(dome_profile, height, theta, 0.0014))
		_tube(_dome, chase, 0.0022, _patina)
		_tube(_dome, leaf, 0.0009, _edge)
		_rod(_bell, Vector3(cos(angle) * 0.109, 0.021, sin(angle) * 0.109),
				Vector3(cos(angle + 0.11) * 0.109, 0.026, sin(angle + 0.11) * 0.109),
				0.0015, _engraving)
	_profile_seal(_dome, dome_profile, 0.078, PI * 0.5 - 0.30, 0.032, 0.004, 0.0085)
	_button = _node(_bell, "PressButton", Vector3(0.0, BUTTON_REST, 0.0))
	_rod(_button, Vector3(0.0, -0.071, 0.0), Vector3(0.0, -0.003, 0.0), 0.005, _iron)
	_lathe(_button, [
		Vector2(0.0, -0.002), Vector2(0.023, -0.002), Vector2(0.030, 0.003),
		Vector2(0.030, 0.011), Vector2(0.026, 0.017), Vector2(0.014, 0.020),
		Vector2(0.0, 0.020)
	], Vector3.ZERO, _bell_trim, 32)
	for i in 12:
		var angle := TAU * float(i) / 12.0
		_rod(_button, Vector3(cos(angle) * 0.025, 0.011, sin(angle) * 0.025),
				Vector3(cos(angle) * 0.029, 0.009, sin(angle) * 0.029), 0.001, _iron)
		var point := Vector3(cos(angle) * 0.109, 0.029, sin(angle) * 0.109)
		_lathe(_bell, [
			Vector2(0.0, 0.0), Vector2(0.0032, 0.0),
			Vector2(0.0030, 0.002), Vector2(0.0, 0.004)
		], point, _edge, 8)
	var helix := PackedVector3Array()
	for i in 91:
		var t := float(i) / 90.0
		helix.append(Vector3(cos(t * TAU * 4.5) * 0.0105,
				t * SPRING_HEIGHT, sin(t * TAU * 4.5) * 0.0105))
	_spring = _tube(_bell, helix, 0.0017, _edge, false, Vector3.ZERO, 8)
	_spring.position.y = 0.105
	_bake(_dome)
	_bake(_button)
	_bake(_bell, [_dome, _spring])
	_bell_target = Area3D.new()
	_bell_target.name = "BellTarget"
	_bell_target.position = BELL_POSITION + Vector3(0.0, 0.098, 0.0)
	_bell_target.collision_layer = 2
	_bell_target.collision_mask = 0
	_bell_target.monitoring = false
	var collision := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.120
	shape.height = 0.202
	collision.shape = shape
	_bell_target.add_child(collision)
	add_child(_bell_target)


func _dome_point(profile: Array[Vector2], height: float, theta: float, outset: float) -> Vector3:
	var ring := 1
	while ring < profile.size() - 3 and height > profile[ring + 1].y:
		ring += 1
	var a := profile[ring]
	var b := profile[ring + 1]
	var radius := lerpf(a.x, b.x, inverse_lerp(a.y, b.y, height))
	var normal := Vector2(b.y - a.y, a.x - b.x).normalized()
	radius += normal.x * outset
	return Vector3(cos(theta) * radius, height + normal.y * outset, sin(theta) * radius)


func _build_scale() -> void:
	var stand := _node(self, "WitnessBalance", SCALE_POSITION)
	stand.scale = Vector3.ONE * SCALE_SIZE
	stand.rotation.y = SCALE_YAW
	_lathe(stand, [
		Vector2(0.0, 0.0), Vector2(0.084, 0.0), Vector2(0.093, 0.007),
		Vector2(0.093, 0.016), Vector2(0.086, 0.023), Vector2(0.086, 0.033),
		Vector2(0.068, 0.040), Vector2(0.0, 0.040)
	], Vector3.ZERO, _iron)
	var stand_profile: Array[Vector2] = [
		Vector2(0.0, 0.033), Vector2(0.071, 0.033), Vector2(0.073, 0.042),
		Vector2(0.057, 0.052), Vector2(0.035, 0.064), Vector2(0.024, 0.089),
		Vector2(0.019, 0.288), Vector2(0.033, 0.303), Vector2(0.034, 0.320),
		Vector2(0.023, 0.335), Vector2(0.0, 0.341)
	]
	_lathe(stand, stand_profile, Vector3.ZERO, _brass)
	for i in 8:
		var theta := TAU * float(i) / 8.0
		_rod(stand, Vector3(cos(theta) * 0.025, 0.085, sin(theta) * 0.025),
				Vector3(cos(theta) * 0.021, 0.287, sin(theta) * 0.021), 0.0022, _edge)
	_profile_seal(stand, stand_profile, 0.055, PI * 0.5, 0.025, 0.005, 0.006)
	for x: float in [-0.012, 0.012]:
		_rod(stand, Vector3(x, 0.241, 0.010), Vector3(x, 0.241, 0.038), 0.0028, _iron)
	_seal(stand, Vector3(0.0, 0.241, 0.038), 0.055)
	_rod(stand, Vector3(0.0, PIVOT_HEIGHT, -0.023),
			Vector3(0.0, PIVOT_HEIGHT, 0.026), 0.015, _edge)
	_beam = _node(stand, "KnifeEdgeBeam", Vector3(0.0, PIVOT_HEIGHT, 0.0))
	for side: float in [-1.0, 1.0]:
		var shoulder := PackedVector3Array()
		var scroll := PackedVector3Array()
		for i in 25:
			var t := float(i) / 24.0
			shoulder.append(Vector3(side * t * ARM_SPAN,
					sin(t * PI) * 0.024 + sin(t * TAU) * 0.009, 0.0))
		_tube(_beam, shoulder, 0.0065, _brass, false, Vector3.BACK, 10)
		for i in 25:
			var t := float(i) / 24.0
			var theta := t * TAU * 0.85
			var r := lerpf(0.023, 0.005, t)
			scroll.append(Vector3(side * (0.082 + cos(theta) * r), 0.020 + sin(theta) * r, 0.0))
		_tube(_beam, scroll, 0.0021, _edge, false, Vector3.BACK)
		_rod(_beam, Vector3(side * 0.016, 0.0, 0.0),
				Vector3(side * 0.123, 0.002, 0.0), 0.0025, _iron)
	# A rotating arbor overlaps the fixed axle and the pointer's front hub.
	_rod(_beam, Vector3(0.0, 0.0, 0.020), Vector3(0.0, 0.0, 0.063), 0.0075, _iron)
	_seal(_beam, Vector3(0.0, 0.004, 0.063), 0.020)
	_lathe(stand, [
		Vector2(0.0, 0.361), Vector2(0.009, 0.361), Vector2(0.009, 0.374),
		Vector2(0.014, 0.378), Vector2(0.019, 0.390),
		Vector2(0.013, 0.405), Vector2(0.006, 0.418), Vector2(0.0, 0.425)
	], Vector3.ZERO, _edge, 24)
	_panel(_beam, [Vector2(-0.003, 0.0), Vector2(0.003, 0.0),
			Vector2(0.006, -0.110), Vector2(0.0, -0.142), Vector2(-0.006, -0.110)],
			Vector3(0.0, 0.0, 0.059), 0.003, _edge)
	# Only a lower crescent sits in front of the eye, with two rear mounting studs.
	for i in 24:
		var a := lerpf(-0.31, 0.31, float(i) / 24.0)
		var b := lerpf(-0.31, 0.31, float(i + 1) / 24.0)
		_panel(stand, [
			Vector2(sin(a) * 0.137, -cos(a) * 0.137),
			Vector2(sin(a) * 0.161, -cos(a) * 0.161),
			Vector2(sin(b) * 0.161, -cos(b) * 0.161),
			Vector2(sin(b) * 0.137, -cos(b) * 0.137)
		], Vector3(0.0, PIVOT_HEIGHT, 0.052), 0.004, _engraving)
	for angle: float in [-0.26, 0.26]:
		var mount := Vector3(sin(angle) * 0.148, PIVOT_HEIGHT - cos(angle) * 0.148, 0.038)
		_rod(stand, mount, mount + Vector3(0.0, 0.0, 0.014), 0.0026, _iron)
	for mark in range(-_limit, _limit + 1):
		var angle := float(mark) / float(_limit) * 0.24
		var radius := 0.142
		var point := Vector3(sin(angle) * radius, PIVOT_HEIGHT - cos(angle) * radius, 0.0548)
		var size := 0.015 if absi(mark) == _limit or mark == 0 else 0.009
		_rod(stand, point, point + Vector3(sin(angle), -cos(angle), 0.0) * size,
				0.0014, _edge)
	var coin_mesh := _coin_mesh()
	for side in 2:
		var x := ARM_SPAN if side == 0 else -ARM_SPAN
		var hanger := _node(_beam, "PlayerPan" if side == 0 else "WardenPan", Vector3(x, 0.0, 0.0))
		_hangers.append(hanger)
		_lathe(hanger, [
			Vector2(0.0, -0.193), Vector2(0.033, -0.192), Vector2(0.058, -0.183),
			Vector2(0.070, -0.164), Vector2(0.074, -0.157), Vector2(0.072, -0.153),
			Vector2(0.067, -0.154), Vector2(0.061, -0.178),
			Vector2(0.057, -0.1845), Vector2(0.0, -0.1845)
		], Vector3.ZERO, _brass)
		_lathe(hanger, [
			Vector2(0.067, -0.159), Vector2(0.075, -0.157),
			Vector2(0.075, -0.153), Vector2(0.069, -0.150)
		], Vector3.ZERO, _edge)
		_lathe(hanger, [
			Vector2(0.062, -0.178), Vector2(0.070, -0.167),
			Vector2(0.071, -0.163), Vector2(0.066, -0.166)
		], Vector3.ZERO, _patina)
		# Three separate fixed end eyes weld into one small cast clevis.
		_lathe(hanger, [
			Vector2(0.0, -0.014), Vector2(0.012, -0.014),
			Vector2(0.011, -0.003), Vector2(0.0, 0.0)
		], Vector3.ZERO, _edge, 16)
		for thread in 3:
			var angle := TAU * float(thread) / 3.0 + PI / 6.0
			var end := Vector3(cos(angle) * 0.066, -0.155, sin(angle) * 0.066)
			var start := Vector3(cos(angle) * 0.008, -0.010, sin(angle) * 0.008)
			_chain(hanger, start, end)
			_lathe(hanger, [
				Vector2(0.0, -0.004), Vector2(0.0035, -0.003),
				Vector2(0.0035, 0.0), Vector2(0.0, 0.002)
			], end, _edge, 8)
		for mark in 12:
			var theta := TAU * float(mark) / 12.0
			_rod(hanger, Vector3(cos(theta) * 0.072, -0.162, sin(theta) * 0.072),
					Vector3(cos(theta + 0.09) * 0.073, -0.155, sin(theta + 0.09) * 0.073),
					0.0011, _engraving)
		var pile := _instances(hanger, coin_mesh, PAN_CAPACITY, "CarvedSoulMasks")
		pile.multimesh.custom_aabb = AABB(Vector3(-0.075, -0.20, -0.075), Vector3(0.15, 0.18, 0.15))
		_piles.append(pile)
		_bake(hanger)
	_bake(_beam)
	_bake(stand)
	_falling = _instances(self, coin_mesh, 0, "FallingSouls")
	_falling.multimesh.custom_aabb = _fall_bounds(0)


func _coin_transform(slot: int) -> Transform3D:
	slot %= PAN_CAPACITY
	var yaw := 0.32 * sin(float(slot) * 2.39996)
	var pitch := -PI * 0.5 + 0.10 * sin(float(slot) * 1.713 + 0.4)
	var roll := 0.09 * sin(float(slot) * 2.137 + 0.7)
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)
	return Transform3D(basis, MASK_SEATS[slot])


func _mask_covered(slot: int, count: int) -> bool:
	var seat := MASK_SEATS[slot]
	for other in count:
		var above := MASK_SEATS[other]
		if above.y > seat.y + 0.008 \
				and Vector2(above.x - seat.x, above.z - seat.z).length() < 0.037:
			return true
	return false


func _fall_bounds(count: int) -> AABB:
	var extra := float(maxi(count - 1, 0)) * 0.042 * SCALE_SIZE
	return AABB(SCALE_POSITION + Vector3(-0.46 - extra, -0.03, -0.40 - extra),
			Vector3(0.92 + extra * 2.0, 0.96, 0.80 + extra * 2.0))


func _mask_fall_position(slot: int, index: int, _count: int, t: float) -> Vector3:
	var route: Array = MASK_ROUTES[slot]
	if t < 0.62:
		var remaining := 1.0 - pow(t / 0.62, 2.0)
		var start: Vector3 = route[0]
		var spread := Vector3.FORWARD if absf(start.z) < 0.03 else Vector3(start.x, 0, start.z).normalized()
		var offset := spread * float(index) * 0.042 + Vector3.UP * 0.185 / SCALE_SIZE
		# Side entries pass behind the beam/capital until they are below it.
		var behind := 0.075 * (1.0 - smoothstep(0.48, 0.62, t)) if absf(start.z) < 0.03 else 0.0
		return start + offset * remaining + Vector3.FORWARD * behind
	var distance := 0.0
	for segment in route.size():
		var a: Vector3 = route[segment]
		var b: Vector3 = route[segment + 1] if segment + 1 < route.size() else MASK_SEATS[slot]
		distance += a.distance_to(b)
	distance *= 1.0 - pow((1.0 - t) / 0.38, 2.0)
	for segment in route.size():
		var a: Vector3 = route[segment]
		var b: Vector3 = route[segment + 1] if segment + 1 < route.size() else MASK_SEATS[slot]
		var length := a.distance_to(b)
		if distance <= length:
			return a.lerp(b, distance / length)
		distance -= length
	return MASK_SEATS[slot]


func _animate_coins() -> void:
	for i in range(_landed, _drop_count):
		var delay := DROP_SPREAD * float(i) / float(maxi(_drop_count - 1, 1))
		var elapsed := _score_clock - delay
		var slot := (_drop_slot + i) % PAN_CAPACITY
		if elapsed >= DROP_DURATION:
			_store_coin(slot)
			_falling.multimesh.set_instance_transform(i, HIDDEN_COIN)
			_landed = i + 1
			_clink()
			continue
		if elapsed < 0.0:
			continue
		var seat := _coin_transform(slot)
		var t := elapsed / DROP_DURATION
		seat.origin = _mask_fall_position(slot, i, _drop_count, t)
		var pose := global_transform.affine_inverse() * _hangers[_drop_side].global_transform * seat
		var spin := 1.0 - smoothstep(0.25, 0.55, t)
		var tumble := Basis(Vector3.RIGHT, spin * 0.95)
		pose.basis = pose.basis * tumble * Basis(Vector3.UP, spin * 4.1)
		_falling.multimesh.set_instance_transform(i, pose)
	# First contact owns the count and sound; the stored rigid mask rebounds in
	# its own seat, then rests face up. No duplicate falling/piled instances.
	for i in _landed:
		var delay := DROP_SPREAD * float(i) / float(maxi(_drop_count - 1, 1))
		var elapsed := _score_clock - delay - DROP_DURATION
		var slot := (_drop_slot + i) % PAN_CAPACITY
		var pose := _coin_transform(slot)
		var start := 0.0
		for end: float in [0.047, 0.099, 0.160]:
			if elapsed >= start and elapsed < end:
				var amplitude := 0.00035 * pow(0.36, start / 0.05)
				var count := mini(PAN_CAPACITY, maxi(_pan_counts[_drop_side], _drop_slot + _drop_count))
				if not _mask_covered(slot, count):
					pose.origin.y += sin((elapsed - start) / (end - start) * PI) * amplitude
			start = end
		_piles[_drop_side].multimesh.set_instance_transform(slot, pose)
	if _landed == _drop_count:
		_falling.multimesh.visible_instance_count = 0


func _store_coin(slot: int) -> void:
	_piles[_drop_side].multimesh.set_instance_transform(slot, _coin_transform(slot))
	_pan_counts[_drop_side] = mini(_pan_counts[_drop_side] + 1, PAN_CAPACITY)
	_coin_cursor[_drop_side] = (slot + 1) % PAN_CAPACITY
	_piles[_drop_side].multimesh.visible_instance_count = _pan_counts[_drop_side]


func _finish_coins() -> void:
	for i in _landed:
		var slot := (_drop_slot + i) % PAN_CAPACITY
		_piles[_drop_side].multimesh.set_instance_transform(slot, _coin_transform(slot))
	for i in range(_landed, _drop_count):
		_store_coin((_drop_slot + i) % PAN_CAPACITY)
	_landed = _drop_count


func _build_audio() -> void:
	_bell_audio = _audio(_bell, _bell_sound(), -8.0)
	for stream: AudioStreamWAV in BONE_FOLEY:
		_coin_audio.append(_audio(self, stream, -5.0))


func _audio(parent: Node3D, stream: AudioStreamWAV, volume: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	# Chapel runs ALWAYS; audio must still suspend with SceneTree pause.
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.stream = stream
	player.volume_db = volume
	# Positional panning without near-field amplification invalidating headroom.
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	player.max_db = 0.0
	player.max_distance = 8.0
	player.attenuation_filter_cutoff_hz = 12000.0
	parent.add_child(player)
	return player


func _clink() -> void:
	# Keep the new contact forward, make room by lowering only older tails.
	# Worst-case prop sum: .60 * db(-8) + .64 * (db(-5) + 3 * db(-18)) < .842.
	for tail in _coin_audio:
		tail.volume_db = -18.0
	var player := _coin_audio[_voice]
	player.position = to_local(_hangers[_drop_side].to_global(Vector3(0.0, PAN_FLOOR, 0.0)))
	player.volume_db = -5.0
	player.pitch_scale = 0.94 + float(_voice % 4) * 0.03
	player.play()
	_voice = (_voice + 1) % _coin_audio.size()


func _bell_sound() -> AudioStreamWAV:
	var duration := RING_DURATION
	var frequencies := PackedFloat32Array([617.0, 1021.0, 1487.0, 2197.0, 3181.0])
	var data := PackedByteArray()
	var samples := ceili(duration * float(SAMPLE_RATE))
	data.resize(samples * 2)
	var wave := PackedFloat32Array()
	wave.resize(samples)
	var peak := 0.0
	var noise_state: int = 19423
	var previous_noise := 0.0
	for i in samples:
		var t := float(i) / float(SAMPLE_RATE)
		var sample := 0.0
		var event := t - BELL_STRIKE
		noise_state = (noise_state * 1664525 + 1013904223) & 0xffffffff
		var noise := float(noise_state) / 2147483648.0 - 1.0
		var scrape := noise - previous_noise * 0.68
		previous_noise = noise
		for partial in frequencies.size():
			var decay := 5.0 + float(partial) * 3.0
			var frequency := frequencies[partial]
			var amplitude := 0.42 * pow(0.62, float(partial))
			if event >= 0.0:
				var onset := 1.0 - exp(-event * 2400.0)
				sample += sin(TAU * frequency * event) * exp(-event * decay) * amplitude * onset
		# The initial dry latch follows immediate travel; the dome rings at .075.
		sample += scrape * exp(-t * 145.0) * 0.22 * (1.0 - exp(-t * 2400.0))
		if event >= 0.0:
			sample += scrape * exp(-event * 130.0) * 0.12 * (1.0 - exp(-event * 2200.0))
		var release_hit := t - 0.255
		if release_hit >= 0.0:
			sample += sin(release_hit * TAU * 1831.0) * exp(-release_hit * 140.0) * 0.055
		var release := smoothstep(0.0, 0.035, duration - t)
		wave[i] = sample * release
		peak = maxf(peak, absf(wave[i]))
	# Normalize the complete waveform, never flatten impacts with hard clipping.
	var gain := 0.60 / maxf(peak, 0.00001)
	for i in samples:
		data.encode_s16(i * 2, int(wave[i] * gain * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = data
	return stream


func _metal(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	mat.vertex_color_use_as_albedo = true
	return mat


func _node(parent: Node3D, label: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = label
	node.position = at
	parent.add_child(node)
	return node


func _rod(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 10
	mesh.rings = 1
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = mat
	part.position = (a + b) * 0.5
	part.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	parent.add_child(part)
	return part


func _tube(parent: Node3D, points: PackedVector3Array, radius: float, mat: Material,
		closed: bool = false, plane_normal: Vector3 = Vector3.ZERO, sides: int = 6) -> MeshInstance3D:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var count := points.size()
	for i in count:
		var before := points[(i + count - 1) % count] if closed else points[maxi(i - 1, 0)]
		var after := points[(i + 1) % count] if closed else points[mini(i + 1, count - 1)]
		var tangent := (after - before).normalized()
		var normal := plane_normal
		if normal.is_zero_approx():
			var reference := Vector3.RIGHT if absf(tangent.y) > 0.9 else Vector3.UP
			normal = tangent.cross(reference).cross(tangent).normalized()
		var across := tangent.cross(normal).normalized()
		for side in sides:
			var angle := TAU * float(side) / float(sides)
			var radial := across * cos(angle) + normal * sin(angle)
			vertices.append(points[i] + radial * radius)
			normals.append(radial)
	var segments := count if closed else count - 1
	for i in segments:
		for side in sides:
			var a := i * sides + side
			var b := ((i + 1) % count) * sides + side
			var c := i * sides + (side + 1) % sides
			var d := ((i + 1) % count) * sides + (side + 1) % sides
			indices.append_array(PackedInt32Array([a, c, b, c, d, b]))
	var mesh := ArrayMesh.new()
	_surface(mesh, vertices, normals, indices, mat)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	parent.add_child(part)
	return part


func _chain(parent: Node3D, start: Vector3, end: Vector3) -> void:
	var along := (end - start).normalized()
	var across := along.cross(Vector3.BACK).normalized()
	var up := along.cross(across).normalized()
	var twist := PI * (65.0 if start.z < 0.0 else (45.0 if start.x < 0.0 else 38.0)) / 180.0
	var face_axis := across * cos(twist) + up * sin(twist)
	var edge_axis := up * cos(twist) - across * sin(twist)
	var inset := 0.006
	var distance := start.distance_to(end) - inset * 2.0
	var intervals := maxi(2, roundi(distance / 0.0145))
	for link in intervals + 1:
		var centre := start + along * (inset + distance * float(link) / float(intervals))
		# An axial turn of the two perpendicular link planes keeps the
		# thicker wire clear of the unchanged skull corridors; anchor seats stay fixed.
		var short_axis := face_axis if link % 2 == 0 else edge_axis
		var points := PackedVector3Array()
		for i in 16:
			var angle := TAU * float(i) / 16.0
			# Keep the original inner aperture while doubling the wire section.
			points.append(centre + along * cos(angle) * 0.0106 + short_axis * sin(angle) * 0.0056)
		_tube(parent, points, 0.0022, _edge, true, along.cross(short_axis).normalized())


func _profile_seal(parent: Node3D, profile: Array[Vector2], height: float,
		theta: float, radius: float, rise: float, sink: float) -> void:
	var surface := _dome_point(profile, height, theta, 0.0)
	var normal := (_dome_point(profile, height, theta, 1.0) - surface).normalized()
	var across := Vector3(sin(theta), 0.0, -cos(theta))
	var basis := Basis(across, normal.cross(across), normal)
	# Measured host depths: bell >= -6.60 mm, foot >= -3.46 mm.
	# The solid ellipse keys deeper into the host and stays inside the plaque rim.
	var backing := _lathe(parent, [
		Vector2(0.0, -sink), Vector2(radius * 1.015, -sink),
		Vector2(radius * 1.015, rise - 0.0018), Vector2(0.0, rise - 0.0018)
	], Vector3.ZERO, _brass, 48)
	backing.rotation.x = PI * 0.5
	backing.scale = Vector3(1.08, 1.0, 0.78)
	backing.transform = Transform3D(basis, surface) * backing.transform
	_seal(parent, surface + normal * rise, radius, basis)


func _seal(parent: Node3D, at: Vector3, radius: float, basis: Basis = Basis.IDENTITY) -> void:
	# Keep every mesh a DIRECT child: _bake does not descend into helper nodes.
	var first := parent.get_child_count()
	var plate := _lathe(parent, [
		Vector2(0.0, -0.002), Vector2(radius, -0.002), Vector2(radius * 1.04, 0.0),
		Vector2(radius, 0.003), Vector2(radius * 0.88, 0.005), Vector2(0.0, 0.005)
	], Vector3.ZERO, _edge, 32)
	plate.rotation.x = PI * 0.5
	plate.scale = Vector3(1.08, 1.0, 0.78)
	var inset := _lathe(parent, [
		Vector2(0.0, 0.0), Vector2(radius * 0.86, 0.0),
		Vector2(radius * 0.85, 0.0016), Vector2(0.0, 0.0016)
	], Vector3(0.0, 0.0, 0.0046), _patina, 32)
	inset.rotation.x = PI * 0.5
	inset.scale = Vector3(1.08, 1.0, 0.78)
	for half: float in [-1.0, 1.0]:
		var cut := PackedVector3Array()
		for i in 17:
			var x := -1.0 + float(i) / 8.0
			cut.append(Vector3(x * radius * 0.77,
					half * radius * 0.29 * (1.0 - x * x), 0.0075 + radius * 0.045))
		var bead := _tube(parent, cut, radius * 0.042, _engraving, false, Vector3.BACK)
		# Extend the six-sided bead down into the inset, keeping its old crown.
		var crown := 0.0075 + radius * (0.045 + 0.042 * sqrt(3.0) * 0.5)
		bead.scale.z = (crown - 0.0058) / (sqrt(3.0) * radius * 0.042)
		bead.position.z = (crown + 0.0058) * 0.5 - (0.0075 + radius * 0.045) * bead.scale.z
		var lip := PackedVector3Array()
		for point in cut:
			lip.append(point + Vector3(0.0, 0.0, radius * 0.0336))
		_tube(parent, lip, radius * 0.020, _edge, false, Vector3.BACK)
	var iris := _lathe(parent, [
		Vector2(0.0, 0.0058), Vector2(radius * 0.20, 0.0058),
		Vector2(radius * 0.21, 0.0108), Vector2(radius * 0.16, 0.0116),
		Vector2(0.0, 0.0116)
	], Vector3.ZERO, _edge, 24)
	iris.rotation.x = PI * 0.5
	iris.scale = Vector3(0.8, 1.0, 1.0)
	_panel(parent, [Vector2(0.0, -radius * 0.15), Vector2(radius * 0.065, 0.0),
			Vector2(0.0, radius * 0.15), Vector2(-radius * 0.065, 0.0)],
			Vector3(0.0, 0.0, 0.0126), 0.0024, _engraving)
	var pose := Transform3D(basis, at)
	for i in range(first, parent.get_child_count()):
		var part := parent.get_child(i) as MeshInstance3D
		part.transform = pose * part.transform


func _panel(parent: Node3D, outline: Array[Vector2], at: Vector3,
		depth: float, mat: Material) -> MeshInstance3D:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	# All callers supply convex outlines; orient the front clockwise for Godot.
	var signed_area := 0.0
	for i in outline.size():
		signed_area += outline[i].cross(outline[(i + 1) % outline.size()])
	var contour: Array[Vector2] = outline.duplicate()
	if signed_area > 0.0:
		contour.reverse()
	for face in 2:
		var normal := Vector3.BACK if face == 0 else Vector3.FORWARD
		for point in contour:
			vertices.append(Vector3(point.x, point.y, depth * 0.5 * normal.z))
			normals.append(normal)
		var start := face * contour.size()
		for i in range(1, contour.size() - 1):
			if face == 0:
				indices.append_array(PackedInt32Array([start, start + i, start + i + 1]))
			else:
				indices.append_array(PackedInt32Array([start, start + i + 1, start + i]))
	for i in contour.size():
		var a := contour[i]
		var b := contour[(i + 1) % contour.size()]
		var outward := Vector3(a.y - b.y, b.x - a.x, 0.0).normalized()
		var start := vertices.size()
		for point in [Vector3(a.x, a.y, -depth * 0.5), Vector3(b.x, b.y, -depth * 0.5),
				Vector3(b.x, b.y, depth * 0.5), Vector3(a.x, a.y, depth * 0.5)]:
			vertices.append(point)
			normals.append(outward)
		indices.append_array(PackedInt32Array([start, start + 1, start + 2, start, start + 2, start + 3]))
	var mesh := ArrayMesh.new()
	_surface(mesh, vertices, normals, indices, mat)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	parent.add_child(part)
	return part


func _bake(parent: Node3D, exclude: Array[MeshInstance3D] = []) -> void:
	# Chasing, rivets and individual closed chain links become one surface/material
	# per moving assembly. Decorative detail must not become hundreds of draws.
	var parts: Array[MeshInstance3D] = []
	var root_mesh := parent as MeshInstance3D
	if root_mesh != null:
		parts.append(root_mesh)
	for child in parent.get_children():
		if child is MeshInstance3D and child not in exclude:
			parts.append(child)
	var batches: Dictionary[Material, MetalBatch] = {}
	for part in parts:
		var pose := Transform3D.IDENTITY if part == root_mesh else part.transform
		var normal_basis := pose.basis.inverse().transposed()
		for surface in part.mesh.get_surface_count():
			var mat := part.material_override
			if mat == null:
				mat = part.mesh.surface_get_material(surface)
			if not batches.has(mat):
				batches[mat] = MetalBatch.new()
			var batch := batches[mat]
			var arrays := part.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var directions: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var start := batch.vertices.size()
			for i in points.size():
				var point := pose * points[i]
				var normal := (normal_basis * directions[i]).normalized()
				var wear := clampf(0.88 + sin(point.x * 173.0 + point.z * 211.0) * 0.08
						+ cos(point.y * 137.0) * 0.05 + absf(normal.y) * 0.06, 0.72, 1.0)
				batch.vertices.append(point)
				batch.normals.append(normal)
				batch.colors.append(Color(wear, wear, wear, 1.0))
			for index in indices:
				batch.indices.append(start + index)
	var mesh := ArrayMesh.new()
	for mat: Material in batches:
		var batch := batches[mat]
		_surface(mesh, batch.vertices, batch.normals, batch.indices, mat, batch.colors)
	if root_mesh != null:
		root_mesh.mesh = mesh
		root_mesh.material_override = null
	else:
		var joined := MeshInstance3D.new()
		joined.name = "ChasedMetalwork"
		joined.mesh = mesh
		parent.add_child(joined)
	for part in parts:
		if part != root_mesh:
			part.free()


func _lathe(parent: Node3D, profile: Array[Vector2], at: Vector3,
		mat: Material, sides: int = 48) -> MeshInstance3D:
	var mesh := _lathe_mesh(profile, sides, mat)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	parent.add_child(part)
	return part


func _lathe_mesh(profile: Array[Vector2], sides: int, mat: Material) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for ring in profile.size():
		var tangent := profile[mini(ring + 1, profile.size() - 1)] - profile[maxi(ring - 1, 0)]
		var normal := Vector2(tangent.y, -tangent.x).normalized()
		for i in sides:
			var angle := TAU * float(i) / float(sides)
			vertices.append(Vector3(cos(angle) * profile[ring].x, profile[ring].y, sin(angle) * profile[ring].x))
			normals.append(Vector3(cos(angle) * normal.x, normal.y, sin(angle) * normal.x))
	for ring in profile.size() - 1:
		for i in sides:
			var a := ring * sides + i
			var b := (ring + 1) * sides + i
			var c := ring * sides + (i + 1) % sides
			var d := (ring + 1) * sides + (i + 1) % sides
			indices.append_array(PackedInt32Array([a, c, b, c, d, b]))
	var mesh := ArrayMesh.new()
	_surface(mesh, vertices, normals, indices, mat)
	return mesh


func _surface(mesh: ArrayMesh, vertices: PackedVector3Array, normals: PackedVector3Array,
		indices: PackedInt32Array, mat: Material, colors: PackedColorArray = PackedColorArray()) -> void:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var vertex_colors := colors
	if vertex_colors.is_empty():
		vertex_colors = PackedColorArray()
		vertex_colors.resize(vertices.size())
		vertex_colors.fill(Color.WHITE)
	arrays[Mesh.ARRAY_COLOR] = vertex_colors
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, mat)


func _instances(parent: Node3D, mesh: Mesh, count: int, label: String) -> MultiMeshInstance3D:
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.instance_count = count
	instances.visible_instance_count = 0
	instances.mesh = mesh
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = instances
	parent.add_child(node)
	return node


func _coin_mesh() -> ArrayMesh:
	# A solid cranial vault with real subtractive sockets, cheek arches,
	# a separate mandibular outline and ten modeled teeth. No relief sheets.
	var mesh := ArrayMesh.new()
	var size := Vector3i(31, 36, 32)
	var slice := size.x * size.y
	var points := PackedVector3Array()
	var values := PackedFloat32Array()
	points.resize(slice * size.z)
	values.resize(points.size())
	for z in size.z:
		for y in size.y:
			for x in size.x:
				var index := x + size.x * y + slice * z
				var point := Vector3(-0.015, -0.018, -0.016) + Vector3(x, y, z) * 0.001
				points[index] = point
				values[index] = _skull_distance(point)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var edges: Dictionary[Vector2i, int] = {}
	var tetrahedra := [
		[0, 5, 1, 6], [0, 1, 2, 6], [0, 2, 3, 6],
		[0, 3, 7, 6], [0, 7, 4, 6], [0, 4, 5, 6],
	]
	for z in size.z - 1:
		for y in size.y - 1:
			for x in size.x - 1:
				var a := x + size.x * y + slice * z
				var cell := PackedInt32Array([a, a + 1, a + size.x + 1, a + size.x,
						a + slice, a + slice + 1, a + slice + size.x + 1, a + slice + size.x])
				var negative := 0
				for index in cell:
					if values[index] < 0.0:
						negative += 1
				if negative == 0 or negative == 8:
					continue
				for tetra: Array in tetrahedra:
					var inside := PackedInt32Array()
					var outside := PackedInt32Array()
					for corner: int in tetra:
						var index := cell[corner]
						if values[index] < 0.0:
							inside.append(index)
						else:
							outside.append(index)
					if inside.is_empty() or outside.is_empty():
						continue
					if inside.size() == 1 or outside.size() == 1:
						var one := inside[0] if inside.size() == 1 else outside[0]
						var rest := outside if inside.size() == 1 else inside
						var tri := PackedInt32Array()
						for other in rest:
							tri.append(_skull_edge(one, other, points, values, vertices, edges))
						_skull_triangle(tri[0], tri[1], tri[2], points[inside[0]], vertices, indices)
					else:
						var ac := _skull_edge(inside[0], outside[0], points, values, vertices, edges)
						var ad := _skull_edge(inside[0], outside[1], points, values, vertices, edges)
						var bc := _skull_edge(inside[1], outside[0], points, values, vertices, edges)
						var bd := _skull_edge(inside[1], outside[1], points, values, vertices, edges)
						_skull_triangle(ac, ad, bc, points[inside[0]], vertices, indices)
						_skull_triangle(ad, bd, bc, points[inside[0]], vertices, indices)
	for point in vertices:
		var epsilon := 0.00015
		var normal := Vector3(
				_skull_distance(point + Vector3(epsilon, 0, 0)) - _skull_distance(point - Vector3(epsilon, 0, 0)),
				_skull_distance(point + Vector3(0, epsilon, 0)) - _skull_distance(point - Vector3(0, epsilon, 0)),
				_skull_distance(point + Vector3(0, 0, epsilon)) - _skull_distance(point - Vector3(0, 0, epsilon)))
		normals.append(normal.normalized())
		var cavities := _skull_sockets(point)
		var recess := 1.0 - smoothstep(0.00015, 0.0010, minf(absf(cavities.x), absf(cavities.y)))
		recess *= 1.0 - smoothstep(0.008, 0.0117, point.z)
		var shade := lerpf(0.90 + 0.025 * sin(point.x * 1831.0 + point.y * 981.0), 0.035, recess)
		colors.append(Color(shade, shade * 0.985, shade * 0.94))
	_surface(mesh, vertices, normals, indices, _metal(Color("#ead9b5"), 0.84, 0.0), colors)
	return mesh


func _skull_edge(a: int, b: int, points: PackedVector3Array, values: PackedFloat32Array,
		vertices: PackedVector3Array, edges: Dictionary[Vector2i, int]) -> int:
	var key := Vector2i(mini(a, b), maxi(a, b))
	if edges.has(key):
		return edges[key]
	var index := vertices.size()
	vertices.append(points[a].lerp(points[b], values[a] / (values[a] - values[b])))
	edges[key] = index
	return index


func _skull_triangle(a: int, b: int, c: int, inside: Vector3,
		vertices: PackedVector3Array, indices: PackedInt32Array) -> void:
	# Godot's clockwise front faces point inward under the ordinary cross product.
	var normal := (vertices[b] - vertices[a]).cross(vertices[c] - vertices[a])
	indices.append_array(PackedInt32Array([a, b, c] if normal.dot(inside - vertices[a]) > 0.0 else [a, c, b]))


func _skull_ellipsoid(point: Vector3, centre: Vector3, radii: Vector3) -> float:
	var q := (point - centre) / radii
	var k0 := q.length()
	var k1 := (q / radii).length()
	return k0 * (k0 - 1.0) / k1 if k1 > 0.0000000001 else -minf(radii.x, minf(radii.y, radii.z))


func _skull_capsule(point: Vector3, a: Vector3, b: Vector3, radius: float) -> float:
	var direction := b - a
	var t := clampf((point - a).dot(direction) / direction.length_squared(), 0.0, 1.0)
	return (point - a - direction * t).length() - radius


func _skull_blend(a: float, b: float, width: float) -> float:
	var h := maxf(width - absf(a - b), 0.0) / width
	return minf(a, b) - h * h * width * 0.25


func _skull_sockets(point: Vector3) -> Vector2:
	var eyes := INF
	for side: float in [-1.0, 1.0]:
		eyes = minf(eyes, _skull_ellipsoid(point, Vector3(side * 0.0054, 0.0016, 0.0110),
				Vector3(0.0041, 0.0042, 0.0065)))
	var nose := maxf(absf(point.x) * 0.92 + (point.y + 0.0040) * 0.39 - 0.0014,
			maxf(-0.0070 - point.y, maxf(point.y + 0.0018, absf(point.z - 0.0110) - 0.0060)))
	return Vector2(eyes, nose)


func _skull_distance(point: Vector3) -> float:
	var value := _skull_ellipsoid(point, Vector3(0, 0.0040, -0.0012), Vector3(0.0128, 0.0122, 0.0133))
	for side: float in [-1.0, 1.0]:
		var cheek := _skull_ellipsoid(point, Vector3(side * 0.0097, -0.0036, 0.0070),
				Vector3(0.0036, 0.0038, 0.0055))
		value = _skull_blend(value, cheek, 0.0012)
		value = _skull_blend(value, _skull_capsule(point, Vector3(side * 0.0087, -0.0030, 0.0015),
				Vector3(side * 0.0078, -0.0122, 0.0045), 0.0017), 0.0010)
		value = _skull_blend(value, _skull_capsule(point, Vector3(side * 0.0078, -0.0122, 0.0045),
				Vector3(side * 0.0044, -0.0141, 0.0092), 0.00155), 0.0008)
		value = _skull_blend(value, _skull_capsule(point, Vector3(side * 0.0044, -0.0141, 0.0092),
				Vector3(0, -0.0145, 0.0104), 0.00155), 0.0008)
	value = _skull_blend(value, _skull_ellipsoid(point, Vector3(0, -0.0073, 0.0083),
			Vector3(0.0081, 0.0020, 0.0044)), 0.0009)
	var cavities := _skull_sockets(point)
	value = maxf(value, maxf(-cavities.x, -cavities.y))
	for side: float in [-1.0, 1.0]:
		for tooth in 3:
			value = minf(value, _skull_ellipsoid(point,
					Vector3(side * (0.0011 + tooth * 0.0022), -0.0097, 0.0115 - tooth * tooth * 0.00024),
					Vector3(0.00083, 0.00175, 0.00125)))
		for tooth in 2:
			value = minf(value, _skull_ellipsoid(point,
					Vector3(side * (0.00105 + tooth * 0.0021), -0.01235, 0.0110 - tooth * 0.0003),
					Vector3(0.00078, 0.00115, 0.00115)))
	return value
