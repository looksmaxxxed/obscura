extends Node3D

const Motion := preload("res://scripts/card_motion.gd")
const INK_AT := 0.105
const ERODE_AT := 0.18
const CLEAR_AT := 0.40
const OFFERING_INK_AT := 0.08
const OFFERING_ERODE_AT := 0.12
const OFFERING_CLEAR_AT := 0.195
const DURATION := 0.48

class Fleck:
	var mesh: MeshInstance3D
	var origin: Transform3D
	var velocity: Vector3
	var spin: Vector3
	var size: Vector2
	var release: float
	var lifetime: float

var source: MeshInstance3D
var age := 0.0
var sacrifice := false
var start: Transform3D
var seed := 0.0
var flecks: Array[Fleck] = []
var fresh := true
var backs: Array[ShaderMaterial] = []
var edges: Array[StandardMaterial3D] = []


func setup(card: MeshInstance3D, offering: bool, direction: Vector3) -> void:
	source = card
	start = card.transform
	sacrifice = offering
	# Sacrifice and the pending replacement consume the same first visual delta.
	fresh = not sacrifice
	var material := card.material_override as ShaderMaterial
	seed = fposmod(float(material.get_shader_parameter("life_phase")), 19.0)
	material.set_shader_parameter("attention", 0.0)
	material.set_shader_parameter("hurt", 0.0)
	material.set_shader_parameter("offering", sacrifice)
	material.set_shader_parameter("death_seed", seed)
	for child in card.get_children():
		if child is MeshInstance3D:
			if child.material_override is ShaderMaterial:
				backs.append(child.material_override as ShaderMaterial)
			elif child.material_override is StandardMaterial3D:
				var edge := child.material_override.duplicate() as StandardMaterial3D
				child.material_override = edge
				edges.append(edge)
	_make_ash(direction)


func erosion() -> float:
	return smoothstep(OFFERING_ERODE_AT if sacrifice else ERODE_AT,
			OFFERING_CLEAR_AT if sacrifice else CLEAR_AT, age)


func shadow_weight() -> float:
	return pow(1.0 - erosion(), 1.6) if source.visible else 0.0


func animate(delta: float) -> bool:
	if fresh:
		fresh = false
	else:
		age += delta
	var material := source.material_override as ShaderMaterial
	var dark := smoothstep(0.015, OFFERING_INK_AT if sacrifice else INK_AT, age)
	var flow := smoothstep(0.0, 0.09, age)
	var eroded := erosion()
	material.set_shader_parameter("death_flow", flow)
	material.set_shader_parameter("death_ink", dark)
	material.set_shader_parameter("death_cut", smoothstep(0.01, 0.095, age) if sacrifice else 0.0)
	material.set_shader_parameter("death_erosion", eroded)
	for back in backs:
		back.set_shader_parameter("death_ink", dark)
	for edge in edges:
		edge.albedo_color = Color("#a58a58").lerp(Color("#070504"), dark)
	# The original two-sided face remains full-size; solid back/edge must not fill its holes.
	var eroding := age >= (OFFERING_ERODE_AT if sacrifice else ERODE_AT)
	for child in source.get_children():
		if child is MeshInstance3D:
			child.visible = not eroding
	var pose := start
	var tremor := sin(age * 173.0) * (1.0 - smoothstep(0.0, ERODE_AT, age))
	pose.origin += Vector3(tremor * 0.0015, sin(age * 71.0) * (1.0 - eroded) * 0.0007, 0)
	pose.basis = pose.basis * Basis(Vector3.UP, tremor * 0.018)
	source.transform = Motion.above_board(pose)
	source.visible = age < (OFFERING_CLEAR_AT if sacrifice else CLEAR_AT)
	for fleck in flecks:
		_drift(fleck)
	return age >= DURATION


static func _hash(point: Vector2) -> float:
	return fposmod(sin(point.dot(Vector2(91.7, 217.1))) * 43758.5453, 1.0)


static func _noise(point: Vector2) -> float:
	var cell := point.floor()
	var blend := point - cell
	blend = blend * blend * (Vector2.ONE * 3.0 - blend * 2.0)
	return lerpf(lerpf(_hash(cell), _hash(cell + Vector2.RIGHT), blend.x),
			lerpf(_hash(cell + Vector2.DOWN), _hash(cell + Vector2.ONE), blend.x), blend.y)


static func erosion_limit(uv: Vector2, variation: float) -> float:
	var grain := _noise(uv * Vector2(4, 6) + Vector2(variation, variation))
	var fiber := _noise(uv * Vector2(15, 21) + Vector2(variation, variation))
	var edge := minf(minf(uv.x, 1.0 - uv.x), minf(uv.y, 1.0 - uv.y)) * 2.0
	var limit := 0.025 + edge * 0.78 + grain * 0.15 + fiber * 0.035
	for i in 6:
		var key := Vector2(float(i) * 7.13 + variation, float(i) * 3.71)
		var center := Vector2(0.14 + _hash(key) * 0.72, 0.14 + _hash(key + Vector2(4, 9)) * 0.72)
		var distance := ((uv - center) * Vector2(1.0, 1.45)).length()
		var hole := 0.26 + _hash(key + Vector2(8, 2)) * 0.16 + distance * 2.8 + fiber * 0.045
		limit = minf(limit, hole)
	return clampf(limit, 0.025, 0.98)


func _make_ash(direction: Vector3) -> void:
	# Only tiny untextured ash flakes are geometry; no part of the card is cut or copied.
	var arrays := source.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var corners: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	for i in uvs.size():
		if uvs[i].is_equal_approx(Vector2.ZERO):
			corners[0] = vertices[i]
		elif uvs[i].is_equal_approx(Vector2.RIGHT):
			corners[1] = vertices[i]
		elif uvs[i].is_equal_approx(Vector2.DOWN):
			corners[2] = vertices[i]
	for i in 16:
		var key := Vector2(float(i) * 4.37 + seed, float(i) * 9.17)
		var uv := Vector2(0.14 + _hash(key) * 0.72, 0.14 + _hash(key + Vector2(3, 7)) * 0.72)
		if i < 10:
			var inset := 0.015 + _hash(key + Vector2(8, 1)) * 0.12
			if i % 4 < 2:
				uv.x = inset if i % 4 == 0 else 1.0 - inset
			else:
				uv.y = inset if i % 4 == 2 else 1.0 - inset
		var fleck := Fleck.new()
		fleck.size = Vector2(0.003 + _hash(key + Vector2(5, 6)) * 0.0035,
				0.002 + _hash(key + Vector2(6, 5)) * 0.002)
		var mesh := PlaneMesh.new()
		mesh.size = fleck.size
		fleck.mesh = MeshInstance3D.new()
		fleck.mesh.name = "CardAsh"
		fleck.mesh.mesh = mesh
		fleck.mesh.layers = 2
		fleck.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("#8d8474").lerp(Color("#69665e"), _hash(key + Vector2(2, 4)))
		material.roughness = 1.0
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fleck.mesh.material_override = material
		fleck.mesh.visible = false
		add_child(fleck.mesh)
		fleck.origin = start
		fleck.origin.origin += start.basis * (corners[0] + (corners[1] - corners[0]) * uv.x
				+ (corners[2] - corners[0]) * uv.y + Vector3.UP * 0.001)
		var angle := _hash(key + Vector2(9, 3)) * TAU
		fleck.velocity = Vector3(cos(angle) * 0.035, 0.12 + _hash(key) * 0.10, sin(angle) * 0.035)
		fleck.velocity += direction * 0.018
		fleck.spin = Vector3(1.0 + _hash(key) * 4.0, -2.0 + _hash(key + Vector2(1, 5)) * 4.0, 2.0)
		var ratio := 0.5 - sin(asin(1.0 - 2.0 * erosion_limit(uv, seed)) / 3.0)
		fleck.release = lerpf(OFFERING_ERODE_AT if sacrifice else ERODE_AT,
				OFFERING_CLEAR_AT if sacrifice else CLEAR_AT, ratio)
		fleck.lifetime = minf(0.16 + _hash(key + Vector2(4, 4)) * 0.07, DURATION - fleck.release)
		flecks.append(fleck)


func _drift(fleck: Fleck) -> void:
	var time := age - fleck.release
	fleck.mesh.visible = time >= 0.0 and time < fleck.lifetime
	if not fleck.mesh.visible:
		return
	var pose := fleck.origin
	pose.basis = pose.basis * Basis.from_euler(fleck.spin * time)
	pose.origin += fleck.velocity * time + Vector3(0, -0.12 * time * time, 0)
	var bottom := INF
	for x in [-0.5, 0.5]:
		for z in [-0.5, 0.5]:
			bottom = minf(bottom, (pose * Vector3(x * fleck.size.x, 0, z * fleck.size.y)).y)
	pose.origin.y += maxf(0.0, Motion.TABLE_Y + Motion.FLOOR_GAP - bottom)
	fleck.mesh.transform = pose
	var material := fleck.mesh.material_override as StandardMaterial3D
	var color := material.albedo_color
	color.a = 1.0 - smoothstep(fleck.lifetime * 0.35, fleck.lifetime, time)
	material.albedo_color = color
