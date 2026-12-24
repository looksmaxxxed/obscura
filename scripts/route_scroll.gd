extends Node3D

const Folio := preload("res://scripts/opponents_folio.gd")
var _size := Vector2.ZERO
var _shafts: Array[Node3D] = []


func setup(size: Vector2, reward: bool, layer: int) -> void:
	_size = size
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.85
	material.metallic = 0.12 if reward else 0.0
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(material)
	var half := (size.x + 0.012) * 0.5
	var cloth := Color("#27251f") if reward else Color("#bca174")
	for segment in 32:
		var a := TAU * segment / 32.0
		var b := TAU * (segment + 1) / 32.0
		var p := Vector3(-half, cos(a), sin(a))
		var q := Vector3(half, cos(a), sin(a))
		var r := Vector3(half, cos(b), sin(b))
		var s := Vector3(-half, cos(b), sin(b))
		var pigment := cloth * (0.78 + 0.22 * sin(a * 3.0 + 0.8))
		_tri(tool, p, r, q, pigment)
		_tri(tool, p, s, r, pigment)
		for side: float in [-1, 1]:
			for ring in 5:
				var inner := ring / 5.0
				var outer := (ring + 1) / 5.0
				var x := side * half
				var v := Vector3(x, cos(a) * inner, sin(a) * inner)
				var w := Vector3(x, cos(a) * outer, sin(a) * outer)
				var y := Vector3(x, cos(b) * outer, sin(b) * outer)
				var z := Vector3(x, cos(b) * inner, sin(b) * inner)
				var stripe := Color("#9b7944") if reward else Color("#80613a")
				var tone := stripe if sin(a + ring * TAU / 5.0) > 0.50 else cloth
				if side > 0:
					_tri(tool, v, w, y, tone)
					_tri(tool, v, y, z, tone)
				else:
					_tri(tool, v, y, w, tone)
					_tri(tool, v, z, y, tone)
	tool.index()
	var mesh := tool.commit()
	for index in 2:
		var shaft := Node3D.new()
		shaft.name = "FarHeldShaft" if index == 0 else "TravellingShaft"
		add_child(shaft)
		var surface := MeshInstance3D.new()
		surface.mesh = mesh
		surface.layers = layer
		shaft.add_child(surface)
		_shafts.append(shaft)


func pose(state: Dictionary) -> void:
	_shafts[0].position = Vector3(0, _size.y * 0.5 + Folio.CORE, Folio.CORE)
	_shafts[0].rotation.x = state.far_spin
	_shafts[0].scale = Vector3(1, Folio.CORE, Folio.CORE)
	_shafts[1].position = Vector3(0, state.near_y, state.near_radius)
	_shafts[1].rotation.x = state.near_spin
	_shafts[1].scale = Vector3(1, state.near_radius, state.near_radius)


static func _tri(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 1e-15:
		return
	tool.set_normal(normal.normalized())
	tool.set_color(color)
	for point in [a, c, b]:
		tool.add_vertex(point)
