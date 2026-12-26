extends Node3D

const ASPECT_RATIO := 5.75
const FACE_DEPTH := 0.009
const FONT_NAMES := ["Georgia", "Times New Roman", "Times"]

var _size := Vector2.ZERO
var _enabled := true
var _hovered := false
var _caption := ""
var _face: StandardMaterial3D
var _trim: StandardMaterial3D
var _label: Label3D


func setup(caption: String, size: Vector2, layer: int) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_size = size
	_caption = caption
	_face = StandardMaterial3D.new()
	_face.roughness = 0.79
	_face.metallic = 0.18
	_trim = StandardMaterial3D.new()
	_trim.roughness = 0.49
	_trim.metallic = 0.71
	_trim.emission_enabled = true
	_trim.emission = Color("#d3af72")
	_box(Vector3.ZERO, Vector3(size.x, size.y, FACE_DEPTH), _face, layer)
	for side: int in [-1, 1]:
		_box(Vector3(side * (size.x * 0.5 - 0.003), 0, 0.005),
			Vector3(0.002, size.y - 0.004, 0.002), _trim, layer)
		_box(Vector3(0, side * (size.y * 0.5 - 0.003), 0.005),
			Vector3(size.x - 0.004, 0.002, 0.002), _trim, layer)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(FONT_NAMES)
	font.font_weight = 700
	_label = Label3D.new()
	_label.font = font
	_label.pixel_size = size.y * 0.40 / 64.0
	_fit_label()
	_label.position.z = 0.007
	_label.outline_modulate = Color("#201b15")
	_label.outline_size = 1
	_label.layers = layer
	add_child(_label)
	_refresh()


func set_enabled(value: bool) -> void:
	if _enabled == value:
		return
	_enabled = value
	_refresh()


func set_hovered(value: bool) -> void:
	if _hovered == value:
		return
	_hovered = value
	_refresh()


func _fit_label() -> void:
	_label.text = _caption
	_label.font_size = 64
	while _label.font_size > 32 and _label.font.get_string_size(
			_label.text, HORIZONTAL_ALIGNMENT_CENTER, -1, _label.font_size).x * _label.pixel_size > _size.x * 0.87:
		_label.font_size -= 1


func hit(camera: Camera3D, screen: Vector2) -> bool:
	if not _enabled or not is_visible_in_tree():
		return false
	var origin := to_local(camera.project_ray_origin(screen))
	var direction := global_basis.inverse() * camera.project_ray_normal(screen)
	if direction.z >= -0.00001:
		return false
	var distance := -origin.z / direction.z
	if distance <= 0.0:
		return false
	var point := origin + direction * distance
	return absf(point.x) <= _size.x * 0.5 and absf(point.y) <= _size.y * 0.5


func _refresh() -> void:
	if _label == null:
		return
	var focus := _enabled and _hovered
	_face.albedo_color = Color("#39372a") if focus else (
		Color("#24251e") if _enabled else Color("#1c1d19"))
	_trim.albedo_color = Color("#d6b77c") if _enabled else Color("#71664f")
	_trim.emission_energy_multiplier = 0.13 if focus else 0.0
	_label.modulate = Color("#fff0c8") if focus else (
		Color("#e3cda4") if _enabled else Color("#8b806d"))


func _box(at: Vector3, size: Vector3, material: Material, layer: int) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.layers = layer
	add_child(instance)
