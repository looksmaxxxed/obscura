extends Node3D

const SMOKE := preload("res://shaders/opponents_smoke.gdshader")

var _candles: Array[Dictionary] = []
var _light_levels: Dictionary = {}
var _flame_levels: Dictionary = {}
var _loss := -1
var _smoke_age := -1.0
var _smoke: MeshInstance3D
var _smoke_material: ShaderMaterial


func register(flame: MeshInstance3D, lights: Array[OmniLight3D]) -> void:
	var energies: Array[float] = []
	for light in lights:
		energies.append(light.light_energy)
		_light_levels[light] = 1.0
	_candles.append({"flame": flame, "lights": lights, "energies": energies})
	_flame_levels[flame] = 1.0


func finish_setup() -> void:
	_candles.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.flame.global_position.x < b.flame.global_position.x)
	if _candles.size() != 2:
		push_error("The run requires exactly two near-table candles")
	_smoke = MeshInstance3D.new()
	_smoke.name = "ExtinguishedWickSmoke"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.18, 0.42)
	_smoke.mesh = quad
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_smoke_material = ShaderMaterial.new()
	_smoke_material.shader = SMOKE
	_smoke.material_override = _smoke_material
	add_child(_smoke)
	_smoke.hide()


func sync(lives: int) -> void:
	_loss = -1
	_smoke_age = -1.0
	_smoke.hide()
	for i in _candles.size():
		_set_level(i, 0.0 if i < 2 - lives else 1.0)


func begin_loss(lives: int) -> Vector3:
	_loss = clampi(1 - lives, 0, 1)
	var flame: MeshInstance3D = _candles[_loss].flame
	return flame.global_position - Vector3(0, 0.053, 0)


func relight_point() -> Vector3:
	var flame: MeshInstance3D = _candles[0].flame
	return flame.global_position


func extinguish_point(lives: int) -> Vector3:
	var flame: MeshInstance3D = _candles[clampi(1 - lives, 0, 1)].flame
	return flame.global_position


func fade_loss(weight: float) -> void:
	if _loss < 0:
		return
	_set_level(_loss, 1.0 - clampf(weight, 0, 1))
	if weight >= 1.0 and _smoke_age < 0.0:
		var flame: MeshInstance3D = _candles[_loss].flame
		_smoke.position = to_local(flame.global_position + Vector3(0, 0.14, 0))
		_smoke_age = 0.0
		_smoke.show()


func update(delta: float, camera: Camera3D) -> void:
	if _smoke_age >= 0.0:
		_smoke_age += delta
		_smoke_material.set_shader_parameter("age", _smoke_age)
		_smoke.look_at(camera.global_position, Vector3.UP, true)
		if _smoke_age >= 2.6:
			_smoke.hide()


func flame_level(flame: MeshInstance3D) -> float:
	return _flame_levels.get(flame, 1.0)


func owns_light(light: OmniLight3D) -> bool:
	return _light_levels.has(light)


func last_life_gain() -> float:
	var left: float = _flame_levels[_candles[0].flame]
	var right: float = _flame_levels[_candles[1].flame]
	# Fade in with the first extinction and out with the second. At two lives
	# the independent reflection is exactly zero, including after a boss heal.
	return (1.0 - left) * right


static func light_flicker(clock: float, index: int, group_variation: bool = false) -> float:
	if index < 0:
		return 1.0
	var slow := sin(clock * 0.91 + index * 2.71) * 0.016
	var fast := sin(clock * 1.73 + index) * 0.008
	# Life-owned lights historically add the combined variation to the base.
	return 1.0 + (slow + fast) if group_variation else 1.0 + slow + fast


func apply_lights(clock: float, main_lights: Array[OmniLight3D]) -> void:
	# All three contributions of the left candle belong to that one life,
	# including the otherwise easily forgotten rear bounce.
	for candle in _candles:
		var lights: Array[OmniLight3D] = candle.lights
		for i in lights.size():
			var index := main_lights.find(lights[i])
			var flicker := light_flicker(clock, index, true)
			lights[i].light_energy = candle.energies[i] * _light_levels[lights[i]] * flicker


func _set_level(index: int, level: float) -> void:
	var candle := _candles[index]
	_flame_levels[candle.flame] = level
	for light: OmniLight3D in candle.lights:
		_light_levels[light] = level
