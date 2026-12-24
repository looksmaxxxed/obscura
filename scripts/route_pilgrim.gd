extends Node3D

const Sculpt := preload("res://scripts/opponents_sculpt.gd")
enum { BONE, CUT, BRASS, PATINA }

var _effigy: Node3D
var _facing := 0.0
var _stride := 0.0


func setup(layer: int) -> void:
	var materials: Array[StandardMaterial3D] = []
	for color: String in ["#b8a47a", "#29251d", "#8a6939", "#454835"]:
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(color)
		material.roughness = 0.87
		materials.append(material)
	materials[BRASS].metallic = 0.67
	materials[BRASS].roughness = 0.60
	materials[PATINA].metallic = 0.35
	var model := Node3D.new()
	model.name = "CarvedBonePilgrim"
	# Sculpture uses Y-up, +Z-face; the sheet uses Z-up and -Y toward the viewer.
	model.rotation.x = PI * 0.5
	add_child(model)
	var base := Sculpt.new(materials, Vector3.ZERO)
	_lathe(base, [
		Vector2(0.037, 0.001), Vector2(0.039, 0.003), Vector2(0.039, 0.005),
		Vector2(0.034, 0.007), Vector2(0.033, 0.010), Vector2(0.030, 0.012),
	], BRASS, 48)
	for j in 28:
		var a := TAU * j / 28.0
		var p := Vector3(0.0365 * cos(a), 0.0065, 0.0365 * sin(a))
		base.tube([p, p + Vector3(0, -0.003, 0)], [0.0007, 0.0007], PATINA, 5)
	_lathe(base, [Vector2(0.029, 0.012), Vector2(0.029, 0.013)], PATINA, 40)
	base.finish(model, "TurnedBrassPlinth")
	_effigy = Node3D.new()
	_effigy.name = "Effigy"
	model.add_child(_effigy)
	var figure := Sculpt.new(materials, Vector3.ZERO)
	_cloak(figure)
	_hood(figure)
	_details(figure)
	figure.finish(_effigy, "BoneCarving")
	for mesh in find_children("*", "MeshInstance3D", true, false):
		mesh.layers = layer


func reset_pose() -> void:
	_facing = 0.0
	_stride = 0.0
	rotation.z = 0.0
	_effigy.position = Vector3.ZERO
	_effigy.rotation = Vector3.ZERO


func step(delta: float, distance: float, direction: Vector2, moving: bool) -> void:
	_stride = distance * 100.0
	if moving and direction.length_squared() > 0.000001:
		_facing = atan2(direction.y, direction.x) + PI * 0.5
	rotation.z = lerp_angle(rotation.z, _facing, 1.0 - exp(-delta * 9.0))
	# The brass plinth always stays on the paper. Only the carved figure has a
	# millimetre of living movement; no flying base or independently timed Tween.
	var gain := minf(1.0, distance * 18.0) if moving else 0.0
	_effigy.position.y = absf(sin(_stride)) * 0.0008 * gain
	_effigy.rotation.z = sin(_stride * 0.5) * 0.012 * gain


func _lathe(s: Sculpt, sections: Array[Vector2], material: int, sides: int) -> void:
	for row in sections.size() - 1:
		for j in sides:
			var a := TAU * j / sides
			var b := TAU * (j + 1) / sides
			var lo := sections[row]
			var hi := sections[row + 1]
			s.quad(Vector3(lo.x * cos(a), lo.y, lo.x * sin(a)),
					Vector3(hi.x * cos(a), hi.y, hi.x * sin(a)),
					Vector3(hi.x * cos(b), hi.y, hi.x * sin(b)),
					Vector3(lo.x * cos(b), lo.y, lo.x * sin(b)), material)
	var top := sections[-1]
	for j in sides:
		var a := TAU * j / sides
		var b := TAU * (j + 1) / sides
		s.triangle(Vector3(0, top.y, 0), Vector3(top.x * cos(b), top.y, top.x * sin(b)),
				Vector3(top.x * cos(a), top.y, top.x * sin(a)), material)


func _cloak(s: Sculpt) -> void:
	var rings: Array[PackedVector3Array] = []
	var heights: Array[float] = [0.021, 0.038, 0.069, 0.094, 0.105]
	var widths: Array[float] = [0.028, 0.026, 0.022, 0.025, 0.014]
	for row in heights.size():
		var ring := PackedVector3Array()
		for j in 36:
			var a := TAU * j / 36.0
			var fold := 0.0018 * sin(a * 9.0 + row * 0.28)
			var hem := 0.0017 * sin(a * 7.0) if row == 0 else 0.0
			ring.append(Vector3((widths[row] + fold) * cos(a), heights[row] + hem,
					-0.002 + (widths[row] * 0.62 + fold) * sin(a)))
		rings.append(ring)
	for row in rings.size() - 1:
		for j in 36:
			var k := (j + 1) % 36
			s.quad(rings[row][j], rings[row + 1][j],
					rings[row + 1][k], rings[row][k], BONE)
	for side: float in [-1.0, 1.0]:
		s.ellipsoid(Vector3(side * 0.010, 0.018, 0.008), Vector3(0.007, 0.005, 0.012), BONE, 14)
		s.tube([Vector3(side * 0.020, 0.095, 0), Vector3(side * 0.030, 0.074, 0.004),
				Vector3(side * 0.026, 0.062, 0.019)], [0.009, 0.008, 0.005], BONE, 12)
		# A carved stole, a central cord and engraved cracks keep the back legible
		# when the miniature turns away and follows a road.
		s.tube([Vector3(side * 0.013, 0.099, 0.012), Vector3(side * 0.012, 0.073, 0.015),
				Vector3(side * 0.014, 0.030, 0.019)], [0.003, 0.003, 0.002], BRASS, 6, 0.3)
	for j in 7:
		var x := (j - 3) * 0.006
		s.tube([Vector3(x, 0.092, -0.018), Vector3(x * 1.25, 0.060, -0.020),
				Vector3(x * 1.4, 0.025, -0.018)], [0.0007, 0.0008, 0.0004], CUT, 5)
	s.tube([Vector3(-0.020, 0.089, 0.013), Vector3(0, 0.064, 0.018),
			Vector3(0.017, 0.046, 0.016)], [0.0012, 0.0012, 0.0010], PATINA, 6)


func _hood(s: Sculpt) -> void:
	var outline: Array[Vector2] = [
		Vector2(-0.019, -0.017), Vector2(-0.024, 0), Vector2(-0.021, 0.020),
		Vector2(-0.010, 0.032), Vector2(0.003, 0.036), Vector2(0.018, 0.026),
		Vector2(0.024, 0.007), Vector2(0.018, -0.015),
		Vector2(0.005, -0.026), Vector2(-0.010, -0.023),
	]
	var loops: Array[PackedVector3Array] = []
	for section: Vector2 in [Vector2(1.0, 0.018), Vector2(1.16, 0.010), Vector2(0.82, -0.014)]:
		var ring := PackedVector3Array()
		for p in outline:
			ring.append(Vector3(p.x * section.x, 0.118 + p.y * section.x, section.y))
		loops.append(ring)
	for row in 2:
		for j in outline.size():
			var k := (j + 1) % outline.size()
			s.quad(loops[row][j], loops[row][k], loops[row + 1][k], loops[row + 1][j], BONE)
	for j in outline.size():
		s.triangle(Vector3(0, 0.124, -0.024), loops[-1][j],
				loops[-1][(j + 1) % outline.size()], BONE)
	s.ellipsoid(Vector3(0, 0.124, 0.004), Vector3(0.020, 0.027, 0.012), CUT, 20)
	s.ellipsoid(Vector3(0, 0.124, 0.012), Vector3(0.013, 0.019, 0.012), BONE, 20)
	for side: float in [-1.0, 1.0]:
		s.ellipsoid(Vector3(side * 0.0058, 0.129, 0.023),
				Vector3(0.0042, 0.0046, 0.0017), CUT, 12)
		s.tube([Vector3(side * 0.011, 0.122, 0.023),
				Vector3(side * 0.007, 0.111, 0.023)], [0.0018, 0.0014], BONE, 8)
	s.triangle(Vector3(0, 0.124, 0.025), Vector3(-0.0025, 0.118, 0.025),
			Vector3(0.0025, 0.118, 0.025), CUT, false)
	for j in 5:
		var x := (j - 2) * 0.0026
		s.tube([Vector3(x, 0.114, 0.025), Vector3(x, 0.109, 0.024)],
				[0.0008, 0.0007], BONE, 5)


func _details(s: Sculpt) -> void:
	# Staff with a broken, forked bone finial, not a copied religious icon.
	s.tube([Vector3(0.035, 0.015, 0.015), Vector3(0.033, 0.070, 0.018),
			Vector3(0.034, 0.141, 0.017)], [0.0018, 0.0020, 0.0017], BRASS, 10)
	s.tube([Vector3(0.034, 0.134, 0.017), Vector3(0.027, 0.145, 0.017),
			Vector3(0.029, 0.151, 0.016)], [0.002, 0.002, 0.0012], BONE, 8)
	s.tube([Vector3(0.034, 0.134, 0.017), Vector3(0.040, 0.143, 0.018)],
			[0.002, 0.0012], BONE, 8)
	for j in 8:
		var a := PI * j / 7.0
		s.ellipsoid(Vector3(-0.026 - 0.004 * sin(a), 0.058 - j * 0.0024, 0.023),
				Vector3(0.0015, 0.0015, 0.0015), PATINA, 8)
	s.ellipsoid(Vector3(-0.030, 0.039, 0.023), Vector3(0.003, 0.0045, 0.002), BRASS, 10)
	# Uneven carved ribs on the breast and a knot below them.
	for j in 4:
		var y := 0.093 - j * 0.005
		s.tube([Vector3(-0.007, y, 0.017), Vector3(0, y - 0.002, 0.020),
				Vector3(0.007, y, 0.017)], [0.001, 0.001, 0.001], CUT, 5)
