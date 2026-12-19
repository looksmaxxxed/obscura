extends RefCounted

const CARD_DELAY := 0.18
const CARD_IN := 0.80
const CARD_HOLD := 1.15
const CARD_OUT := 1.25
const CARD_LENGTH := CARD_DELAY + CARD_IN + CARD_HOLD + CARD_OUT
const LEAN_IN := 1.40
const LEAN_HOLD := 1.30
const LEAN_OUT := 2.00
const LEAN_LENGTH := LEAN_IN + LEAN_HOLD + LEAN_OUT
const LEAN_CANCEL := 0.90
const LEAN_WAIT := 19.0

var _head: Node3D
var _body: Node3D
var _head_rest: Transform3D
var _clock := 0.0
var _inactive := 0.0
var _idle_wait := LEAN_WAIT
var _card_age := CARD_LENGTH
var _card_from := Vector3.ZERO
var _card_target := Vector3.ZERO
var _card_pose := Vector3.ZERO
var _lean_age := -1.0
# Negative during the timed lean; otherwise the cancellation's initial weight.
var _lean_from := -1.0
var _lean_weight := 0.0


func setup(model: Node3D) -> bool:
	var head := model.find_child("WardenHead", true, false) as Node3D
	var body := model.find_child("WardenBody", true, false) as Node3D
	if not head or not body:
		push_error("Warden motion requires WardenHead and WardenBody")
		return false
	_head_rest = head.global_transform
	_head = _mesh_pivot(head, "LivingHead")
	_body = _mesh_pivot(body, "LivingBody")
	return true


func _mesh_pivot(animated: Node3D, pivot_name: String) -> Node3D:
	var meshes := animated.get_children()
	var pivot := Node3D.new()
	pivot.name = pivot_name
	animated.add_child(pivot)
	for child in meshes:
		if child is MeshInstance3D:
			child.reparent(pivot, false)
	return pivot


func reset_reactions() -> void:
	_idle_wait = LEAN_WAIT
	_card_age = CARD_LENGTH
	_lean_age = -1.0
	_lean_weight = 0.0
	update(0.0, false)


func note_activity() -> void:
	_inactive = 0.0
	if _lean_age >= 0.0 and _lean_from < 0.0:
		_lean_from = _lean_weight
		_lean_age = 0.0


func look_at_card(world_home: Vector3) -> void:
	# These GLB pivots have world-aligned rest axes; the face points along +Z.
	# Use the fixed table position, never the raised/inspected card transform.
	var local := _head_rest.affine_inverse() * world_home
	var yaw := clampf(atan2(local.x, local.z) * 0.42, -0.115, 0.115)
	var pitch := clampf(atan2(-local.y, Vector2(local.x, local.z).length()) * 0.19,
			0.0, 0.105)
	_card_from = _card_pose
	_card_target = Vector3(pitch, yaw, -yaw * 0.10)
	_card_age = 0.0


func update(delta: float, allow_lean: bool) -> void:
	# Called only by chapel's unpaused _process: no wall clocks or live Tweens.
	_clock += delta
	_inactive = _inactive + delta if allow_lean else 0.0
	_update_card(delta)
	_update_lean(delta)
	_apply_pose()


func _update_card(delta: float) -> void:
	_card_age = minf(_card_age + delta, CARD_LENGTH)
	if _card_age >= CARD_LENGTH:
		_card_pose = Vector3.ZERO
		return
	var age := _card_age - CARD_DELAY
	if age < CARD_IN:
		_card_pose = _card_from.lerp(_card_target, _ease(age / CARD_IN))
	else:
		_card_pose = _card_target * _phase_weight(age, CARD_IN, CARD_HOLD, CARD_OUT)


func _update_lean(delta: float) -> void:
	if _lean_age < 0.0:
		if _card_age >= CARD_LENGTH and _inactive >= _idle_wait:
			_lean_age = 0.0
			_lean_from = -1.0
			_inactive = 0.0
			_idle_wait = LEAN_WAIT + 3.5 * sin(_clock * 0.371 + 1.6)
		return
	_lean_age += delta
	var cancelling := _lean_from >= 0.0
	var duration := LEAN_CANCEL if cancelling else LEAN_LENGTH
	if _lean_age >= duration:
		_lean_age = -1.0
		_lean_weight = 0.0
	elif cancelling:
		_lean_weight = _lean_from * (1.0 - _ease(_lean_age / LEAN_CANCEL))
	else:
		_lean_weight = _phase_weight(_lean_age, LEAN_IN, LEAN_HOLD, LEAN_OUT)


func _apply_pose() -> void:
	var gain := _ease(_clock / 1.6)
	var breath := sin(_clock * 1.12)
	var head_position := Vector3(0.0018 * _drift(_clock * 0.43, 1.0),
			0.0042 * breath + 0.0008 * _drift(_clock * 0.61, 2.0),
			0.0020 * _drift(_clock * 0.39, 3.0)) * gain
	var head_rotation := Vector3(0.009 * _drift(_clock * 0.37, 4.0) + 0.0032 * breath,
			0.013 * _drift(_clock * 0.29, 5.0) + 0.0035 * _drift(_clock * 0.71, 6.0),
			0.005 * _drift(_clock * 0.32, 7.0)) * gain
	var body_position := Vector3(0.0, 0.0027 * breath,
			0.0011 * _drift(_clock * 0.31, 8.0)) * gain
	var body_rotation := Vector3(0.0028 * breath,
			0.002 * _drift(_clock * 0.21, 9.0), 0.0015 * _drift(_clock * 0.27, 10.0)) * gain
	var card_weight := clampf(_card_pose.x / 0.105, 0.0, 1.0)
	head_position += Vector3(0.0, -0.001, 0.003) * card_weight
	head_position += Vector3(0.0, -0.016, 0.055) * _lean_weight
	head_rotation += _card_pose + Vector3(0.028, 0.0, 0.0) * _lean_weight
	body_position.z += 0.0015 * card_weight
	body_position += Vector3(0.0, -0.0027, 0.030) * _lean_weight
	body_rotation += Vector3(_card_pose.x * 0.05 + 0.090 * _lean_weight,
			_card_pose.y * 0.05, 0.0)
	# Absolute offsets on new, unanimated pivots: never compound last frame's pose.
	_head.position = head_position
	_head.rotation = head_rotation
	_body.position = body_position
	_body.rotation = body_rotation
	_body.scale = Vector3.ONE + Vector3(0.0025, 0.0018, 0.0030) * breath * gain


func _phase_weight(age: float, rise: float, hold: float, fall: float) -> float:
	if age < rise:
		return _ease(age / rise)
	return 1.0 - _ease((age - rise - hold) / fall)


func _ease(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


func _drift(t: float, salt: float) -> float:
	# Smooth, bounded value noise with independent phases, not a swinging loop.
	var step := floorf(t)
	var a := sin(step * 127.1 + salt * 311.7) * 43758.5453
	var b := sin((step + 1.0) * 127.1 + salt * 311.7) * 43758.5453
	return lerpf(a - floorf(a), b - floorf(b), _ease(t - step)) * 2.0 - 1.0
