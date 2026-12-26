extends Node3D

const CardTable := preload("res://scripts/card_table.gd")

var _marks: Array[Node3D] = []
var _wax: StandardMaterial3D
var _bone: StandardMaterial3D
var _root: StandardMaterial3D
var _dark: StandardMaterial3D
var _seal_ink: StandardMaterial3D
var _pardon: Node3D
var _pardon_target: Area3D
var _phase: Node3D
var _boss := false
var _clock := 0.0
var _kind := ""
var _lanes: Array[int] = []
var _sources: Array[int] = []
var _pardon_costs: Array[Node3D] = []


func setup(target_kind: int, table: CardTable) -> void:
	_boss = table._boss
	if not _boss:
		hide()
		return
	_root = _material(Color("#8d7048"), 0.18)
	_bone = _material(Color("#b8ac84"), 0.12)
	_wax = _material(Color("#9b4134"), 0.22)
	_wax.roughness = 0.43
	_dark = _material(Color("#211b15"), 0.0)
	_seal_ink = _material(Color("#d0a967"), 0.05)
	for lane in CardTable.LANES:
		var mark := Node3D.new()
		mark.position = Vector3((lane - 1.5) * 0.26, 0.786, 0)
		add_child(mark)
		_marks.append(mark)
		var cost := Node3D.new()
		cost.name = "PardonPrice_%d" % lane
		cost.position = Vector3(mark.position.x, 0.786, 0.36)
		cost.scale = Vector3.ONE * 0.55
		add_child(cost)
		_bone_sign(cost)
		cost.hide()
		_pardon_costs.append(cost)
	_pardon = Node3D.new()
	_pardon.name = "PardonSeal"
	_pardon.position = Vector3(0.57, 0.786, 0.35)
	add_child(_pardon)
	var seal := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.039
	disc.bottom_radius = 0.041
	disc.height = 0.006
	disc.radial_segments = 24
	seal.mesh = disc
	seal.material_override = _wax
	_pardon.add_child(seal)
	for side: float in [-1.0, 1.0]:
		_rod(_pardon, Vector3(side * 0.021, 0.004, -0.014),
				Vector3(side * 0.009, 0.004, 0.019), 0.002, _bone)
	_rod(_pardon, Vector3(-0.009, 0.004, 0.019),
			Vector3(0.009, 0.004, 0.019), 0.002, _bone)
	_pardon_target = Area3D.new()
	_pardon_target.collision_layer = 0
	_pardon_target.collision_mask = 0
	_pardon_target.set_meta("target_kind", target_kind)
	_pardon_target.set_meta("target_index", 0)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.092, 0.015, 0.092)
	collision.shape = shape
	_pardon_target.add_child(collision)
	_pardon.add_child(_pardon_target)
	_phase = Node3D.new()
	_phase.name = "SecondPhaseMarks"
	_phase.position = Vector3(0, 0.791, -0.818)
	_phase.visible = table.boss_phase == 2
	add_child(_phase)
	for side: float in [-1.0, 1.0]:
		_rod(_phase, Vector3(side * 0.008, 0.002, -0.019),
				Vector3(side * 0.008, 0.002, 0.019), 0.0018, _bone)


func present(table: CardTable, pardoning: bool, delta: float) -> void:
	if not _boss:
		return
	var kind: String = table.threat.get("kind", "")
	var lanes: Array = table.threat.get("lanes", [])
	var sources: Array = table.threat.get("sources", [])
	if kind != _kind or lanes != _lanes or sources != _sources:
		_kind = kind
		_lanes.assign(lanes)
		_sources.assign(sources)
		_rebuild()
	var pardon_visible := not table.resolving and table.result == 0 \
			and _kind == "sentence" and not _lanes.is_empty()
	if _pardon.visible != pardon_visible:
		_pardon.visible = pardon_visible
	var layer := 2 if pardon_visible and table.can_ring() else 0
	if _pardon_target.collision_layer != layer:
		_pardon_target.collision_layer = layer
	for lane in _pardon_costs.size():
		_pardon_costs[lane].visible = pardon_visible and pardoning \
				and lane not in _lanes and not table.lanes[lane].is_empty()
	if _kind.is_empty():
		return
	_clock += delta
	_wax.emission_energy_multiplier = 0.12 + (0.13 if pardoning else 0.04) \
			* (0.5 + 0.5 * sin(_clock * 2.8))


func phase_reset() -> void:
	if _boss:
		_phase.show()


func _rebuild() -> void:
	for mark in _marks:
		for child in mark.get_children():
			mark.remove_child(child)
			child.queue_free()
	for lane in _lanes:
		var mark := _marks[lane]
		match _kind:
			"hunt":
				_roots(mark)
				_lane_brackets(mark, -0.18, _root)
				var source := _sources[_lanes.find(lane)]
				var x := (source - lane) * 0.26
				var tip := Vector3(signf(x) * 0.025, 0.002, -0.028)
				_rod(mark, Vector3(x, 0.002, -0.028), tip, 0.0016, _root)
				for side in [-1.0, 1.0]:
					_rod(mark, tip, tip + Vector3(signf(x) * 0.014, 0, side * 0.005), 0.0016, _root)
			"return":
				_bone_sign(mark)
				_lane_brackets(mark, -0.18, _bone)
			"sentence":
				_wax_sign(mark)
				_lane_brackets(mark, 0.18, _wax)


func _lane_brackets(parent: Node3D, z: float, material: Material) -> void:
	# Outside the actual .20 × .29 m card footprint, never a floating badge.
	for side in [-1.0, 1.0]:
		for end in [-1.0, 1.0]:
			var corner := Vector3(side * 0.112, 0.001, z + end * 0.158)
			_rod(parent, corner, corner - Vector3(side * 0.016, 0, 0), 0.0018, material)
			_rod(parent, corner, corner - Vector3(0, 0, end * 0.016), 0.0018, material)


func _roots(parent: Node3D) -> void:
	# All silhouettes stay inside z=±.030, leaving five millimetres
	# before the nearest resting card in either row.
	for side: float in [-1.0, 1.0]:
		var trunk := PackedVector3Array()
		for segment in 7:
			var t := segment / 6.0
			trunk.append(Vector3(side * t * 0.087, 0.003 + sin(t * PI) * 0.003,
					sin(t * 5.2 + side) * 0.006))
		_path(parent, trunk, 0.0034, _root)
		for branch in 3:
			var x := side * (0.024 + branch * 0.022)
			var direction := -1.0 if branch % 2 == 0 else 1.0
			var foot := Vector3(x, 0.004, sin((branch + 1) * 1.4) * 0.004)
			var middle := foot + Vector3(side * 0.009, 0.003, direction * 0.010)
			var tip := Vector3(x + side * 0.019, 0.002, direction * 0.025)
			_path(parent, PackedVector3Array([foot, middle, tip]), 0.0021, _root)
			_path(parent, PackedVector3Array([middle,
					middle + Vector3(-side * 0.005, -0.001, direction * 0.007),
					Vector3(x - side * 0.006, 0.001, direction * 0.024)]), 0.0013, _root)
			_ellipsoid(parent, foot, Vector3(0.0045, 0.003, 0.0035), _root)


func _bone_sign(parent: Node3D) -> void:
	for side: float in [-1.0, 1.0]:
		var a := Vector3(-0.055, 0.002, side * 0.020)
		var b := Vector3(0.055, 0.002, -side * 0.020)
		_rod(parent, a, b, 0.0024, _bone)
		for end in [a, b]:
			for offset in [-1.0, 1.0]:
				_ellipsoid(parent, end + Vector3(0, 0, offset * 0.0025),
						Vector3(0.0033, 0.003, 0.003), _bone)
	# Ivory cranium, recessed eye sockets, nose and separate mandible.
	_ellipsoid(parent, Vector3(0, 0.010, -0.003), Vector3(0.023, 0.014, 0.017), _bone)
	_ellipsoid(parent, Vector3(0, 0.004, 0.012), Vector3(0.014, 0.004, 0.010), _bone)
	for side: float in [-1.0, 1.0]:
		_ellipsoid(parent, Vector3(side * 0.0085, 0.014, 0.011),
				Vector3(0.006, 0.005, 0.0045), _dark)
	_ellipsoid(parent, Vector3(0, 0.008, 0.017), Vector3(0.003, 0.004, 0.002), _dark)
	for tooth in [-1.0, 0.0, 1.0]:
		_rod(parent, Vector3(tooth * 0.005, 0.003, 0.020),
				Vector3(tooth * 0.005, 0.009, 0.020), 0.0016, _bone)


func _wax_sign(parent: Node3D) -> void:
	# Flattened, uneven puddle and its impressed witness seal, not a wire cross.
	for lobe in 7:
		var angle := lobe * TAU / 7.0
		var center := Vector3(cos(angle) * 0.015, 0.002, sin(angle) * 0.013)
		_ellipsoid(parent, center, Vector3(0.013, 0.003, 0.010), _wax)
	_ellipsoid(parent, Vector3(-0.038, 0.001, 0.009),
			Vector3(0.023, 0.002, 0.008), _wax)
	_ellipsoid(parent, Vector3(0.035, 0.001, -0.009),
			Vector3(0.019, 0.002, 0.007), _wax)
	for segment in 24:
		var a := segment * TAU / 24.0
		var b := (segment + 1) * TAU / 24.0
		_rod(parent, Vector3(cos(a) * 0.018, 0.006, sin(a) * 0.018),
				Vector3(cos(b) * 0.018, 0.006, sin(b) * 0.018), 0.0011, _seal_ink)
	var diamond := PackedVector3Array([Vector3(0, 0.006, -0.012),
			Vector3(0.009, 0.006, 0), Vector3(0, 0.006, 0.012),
			Vector3(-0.009, 0.006, 0), Vector3(0, 0.006, -0.012)])
	_path(parent, diamond, 0.0012, _seal_ink)
	_rod(parent, Vector3(0, 0.006, -0.006), Vector3(0, 0.006, 0.006), 0.0013, _dark)


func _path(parent: Node3D, points: PackedVector3Array, radius: float, material: Material) -> void:
	for segment in points.size() - 1:
		var taper := 1.0 - 0.7 * segment / maxf(1, points.size() - 1)
		_rod(parent, points[segment], points[segment + 1], radius * taper, material)


func _ellipsoid(parent: Node3D, point: Vector3, radii: Vector3, material: Material) -> void:
	var part := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	part.mesh = mesh
	part.material_override = material
	part.position = point
	part.scale = radii
	parent.add_child(part)


func _material(color: Color, glow: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.76
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = glow
	return material


func _rod(parent: Node3D, a: Vector3, b: Vector3, radius: float, material: Material) -> void:
	var part := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * 0.7
	mesh.bottom_radius = radius
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 6
	part.mesh = mesh
	part.material_override = material
	part.position = (a + b) * 0.5
	part.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	parent.add_child(part)
