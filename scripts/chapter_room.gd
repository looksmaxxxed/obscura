extends Node3D

const Sculpt := preload("res://scripts/opponents_sculpt.gd")
const Detail := preload("res://scripts/chapter_decor_mesh.gd")
const SURFACE := preload("res://shaders/chapter_room_surface.gdshader")
const DECOR_LAYER := 1 << 8
enum { STONE, METAL, MOSS, VELVET, WOOD, BONE, SOIL, FIRE, LICHEN, FUNGUS, GLOW }
const PALETTES := [
	["#333a2b", "#77603b", "#425238", "#39372e", "#655033", "#c1a473",
		"#1c3328", "#bc7628", "#62623a", "#b8813e", "#e5b848"],
	["#35464b", "#75898c", "#313b34", "#34352d", "#151e22", "#9d9175", "#091115", "#bc8d4a", "#565d50"],
	["#353a30", "#bd913d", "#303629", "#5b1d25", "#24261d", "#d0b77d", "#252c25", "#f0ac48", "#4b5041"],
]
const ANIMATED_KINDS := [[GLOW], [], [VELVET, FIRE]]

var _chapter := 0
var _clock := 0.0
var _rooms: Dictionary = {}
var _materials: Dictionary = {}


func _init() -> void:
	# Chapel's root is ALWAYS. This separate decorative branch must not inherit it.
	process_mode = Node.PROCESS_MODE_PAUSABLE


func set_chapter(chapter: int) -> void:
	var next := clampi(chapter, 1, 3)
	if _chapter == next:
		return
	for room: Node3D in _rooms.values():
		room.hide()
	if not _rooms.has(next):
		var room := Node3D.new()
		room.name = ["RottingForestRoom", "OssuaryRoom", "CrimsonAltarRoom"][next - 1]
		add_child(room)
		var materials: Array[Material] = []
		for kind in PALETTES[next - 1].size():
			var material := ShaderMaterial.new()
			material.shader = SURFACE
			material.set_shader_parameter("pigment", Color(PALETTES[next - 1][kind]))
			material.set_shader_parameter("kind", kind)
			material.set_shader_parameter("chapter", next)
			material.set_shader_parameter("clock", _clock)
			materials.append(material)
		_materials[next] = materials
		var s := Sculpt.new(materials, Vector3.ZERO)
		_back_wall(s, room, materials, next)
		match next:
			1: _forest(s)
			2: _ossuary(s)
			3: _altar(s, room, materials)
		s.finish(room, "BatchedRoomArchitectureAndObjects")
		for mesh: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
			mesh.layers = 1 | DECOR_LAYER
		_grazing_lights(room, next)
		_rooms[next] = room
	var current: Node3D = _rooms[next]
	current.show()
	_chapter = next


func _process(delta: float) -> void:
	if get_tree().paused or not is_visible_in_tree() or _chapter == 0:
		return
	_clock += delta
	for kind: int in ANIMATED_KINDS[_chapter - 1]:
		var material: ShaderMaterial = _materials[_chapter][kind]
		material.set_shader_parameter("clock", _clock)


func _grazing_lights(parent: Node3D, chapter: int) -> void:
	# Only the new scenery receives this return; the approved table/host light
	# and the chapel's original stone, candles and fog remain unchanged.
	for side: float in [-1, 1]:
		var light := SpotLight3D.new()
		light.name = "DecorOnlyReturn"
		parent.add_child(light)
		light.position = Vector3(side * 1.65, 2.15, -0.75)
		light.look_at(to_global(Vector3(side * 0.72, 1.95, -3.30)), Vector3.UP)
		light.light_color = [Color("#d2ad71"), Color("#b1bfbe"), Color("#c6a378")][chapter - 1]
		light.light_energy = [0.62, 0.60, 0.63][chapter - 1]
		light.light_cull_mask = DECOR_LAYER
		light.light_indirect_energy = 0.0
		light.light_volumetric_fog_energy = 0.0
		light.spot_range = 5.0
		light.spot_angle = 70.0
		light.spot_attenuation = 1.2


func _back_wall(s: Sculpt, parent: Node3D, materials: Array[Material], chapter: int) -> void:
	# A wall in the clear central bay, not another decoration beside the host.
	# The original piers, suspended chains, effigies and votive racks stay outside.
	if chapter != 1:
		Detail.box(s, Vector3(0, 0.13, -3.50), Vector3(2.64, 0.22, 0.30), STONE, 0.025)
		Detail.box(s, Vector3(0, 1.76, -3.55), Vector3(2.54, 3.04, 0.12), STONE, 0.020)
		for side: float in [-1, 1]:
			Detail.box(s, Vector3(side * 1.23, 1.78, -3.40),
				Vector3(0.10, 3.10, 0.17), STONE, 0.012)
	if chapter == 1:
		# Open the whole apse behind the original stone arches, not a framed poster.
		s.quad(Vector3(-3.0, 0.02, -5.34), Vector3(3.0, 0.02, -5.34),
			Vector3(3.0, 7.80, -5.34), Vector3(-3.0, 7.80, -5.34), FIRE, false)
		# Slender inner crowns rise beside the skull; the centre stays sunlit.
		for layer in 4:
			var z: float = [-5.20, -4.66, -4.10, -3.48][layer]
			var positions: Array[float] = []
			var heights: Array[float] = []
			if layer == 0:
				positions.assign([-2.55, -2.05, -1.62, -1.28, -1.10, 0.98, 1.39, 1.63, 2.10, 2.55])
				heights.assign([2.62, 2.15, 1.48, 2.24, 1.82, 1.96, 1.35, 1.50, 2.20, 2.48])
			elif layer == 1:
				positions.assign([-2.35, -1.73, -1.14, 1.02, 1.79, 2.30])
				heights.assign([2.90, 2.10, 2.16, 2.02, 2.22, 2.72])
			elif layer == 2:
				positions.assign([-2.18, -1.58, -1.05, 0.90, 1.54, 2.12])
				heights.assign([3.00, 2.04, 2.06, 2.06, 2.10, 2.90])
			else:
				positions.assign([-2.05, -1.43, 1.39, 2.08, -0.98, 1.13])
				heights.assign([3.22, 2.13, 2.03, 3.04, 2.18, 2.06])
			for index in positions.size():
				var spread := 0.18 + layer * 0.012
				if (layer < 3 and positions[index] > -1.4 and positions[index] < 1.4) or (layer == 3 and index >= 4):
					spread *= 0.54 if layer == 3 else 0.64
				_fir(s, Vector3(positions[index], 0.14 - layer * 0.04, z), heights[index],
					spread, float(index + layer * 13))
			for patch in 12:
				var x := -3.0 + patch * 0.50
				var a := 0.62 + 0.10 * sin(patch * 1.7 + layer)
				var b := 0.62 + 0.10 * sin((patch + 1) * 1.7 + layer)
				s.quad(Vector3(x, 0.02, z + 0.025), Vector3(x + 0.50, 0.02, z + 0.025),
					Vector3(x + 0.50, b, z + 0.025), Vector3(x, a, z + 0.025), SOIL, false)
	elif chapter == 2:
		# Two large six-sided coffin lids in deep iron bays, not six small plaques
		# hidden behind a full-width fence.
		Detail.box(s, Vector3(0, 3.17, -3.20), Vector3(2.57, 0.15, 0.31), STONE, 0.018)
		for side: float in [-1, 1]:
			var at := Vector3(side * 0.61, 1.92, -3.24)
			var coffin: Array[Vector2] = [Vector2(-0.23, 1.08), Vector2(0.23, 1.08),
				Vector2(0.43, 0.70), Vector2(0.30, -1.08),
				Vector2(-0.30, -1.08), Vector2(-0.43, 0.70)]
			Detail.profile_prism(s, at, coffin, 0.16, WOOD)
			var rim: Array[Vector3] = []
			for corner in coffin:
				rim.append(at + Vector3(corner.x, corner.y, 0.103))
				s.ellipsoid(at + Vector3(corner.x * 0.90, corner.y * 0.94, 0.118),
					Vector3(0.019, 0.019, 0.012), METAL, 6, 3)
			rim.append(rim[0])
			s.tube(rim, Detail.widths(rim.size(), 0.024), STONE, 6)
			Detail.box(s, at + Vector3(0, 0.39, 0.12), Vector3(0.19, 0.59, 0.035), BONE, 0.004)
			Detail.box(s, at + Vector3(0, 0.40, 0.144), Vector3(0.020, 0.31, 0.012), WOOD, 0.002)
			Detail.box(s, at + Vector3(0, 0.45, 0.147), Vector3(0.12, 0.020, 0.013), WOOD, 0.002)
			Detail.box(s, Vector3(side * 0.62, 1.86, -3.07), Vector3(1.02, 0.049, 0.073), STONE, 0.007)
			for y in [0.73, 3.16]:
				s.ellipsoid(Vector3(side * 1.12, y, -3.01),
					Vector3(0.024, 0.024, 0.013), METAL, 6, 3)
		Detail.box(s, Vector3(0, 1.89, -3.07), Vector3(0.13, 2.69, 0.20), STONE, 0.012)
		Detail.box(s, Vector3(0, 2.08, -2.95), Vector3(0.20, 0.22, 0.045), METAL, 0.010)
		s.hoop(Vector3(0, 2.04, -2.91), Vector3.BACK, 0.055, 0.072, 0.009, METAL, 16)
	else:
		_banner(parent, Vector3(0, 3.232, -3.18), 2.32, 2.83, materials[VELVET], 0.8)
		s.tube([Vector3(-1.22, 3.24, -3.18), Vector3(1.22, 3.24, -3.18)],
			[0.022, 0.022], METAL, 6)
		var center := Vector3(-0.145, 2.02, -3.08)
		Detail.arc(s, center, Vector2(0.62, 0.62), deg_to_rad(61), deg_to_rad(210), 0.025, METAL, 22)
		Detail.arc(s, center, Vector2(0.62, 0.62), deg_to_rad(226), deg_to_rad(394), 0.025, METAL, 24)
		Detail.arc(s, center, Vector2(0.71, 0.71), deg_to_rad(64), deg_to_rad(200), 0.009, METAL, 22)
		Detail.arc(s, center, Vector2(0.71, 0.71), deg_to_rad(214), deg_to_rad(382), 0.009, METAL, 24)


func _forest(s: Sculpt) -> void:
	# All growth stays behind the hand/folio bay, including the raised buttress roots.
	for side: float in [-1, 1]:
		var crown: Array[Vector3] = []
		for tree in 2:
			var path: Array[Vector3] = []
			if side < 0:
				path.assign([Vector3(-1.28, 0.04, -2.86), Vector3(-1.50, 0.62, -2.93),
					Vector3(-1.23, 1.17, -3.01), Vector3(-2.12, 1.90, -3.12),
					Vector3(-2.08, 2.46, -3.22), Vector3(-1.42, 3.08, -3.19),
					Vector3(-0.64, 3.52, -3.28)])
			else:
				path.assign([Vector3(1.43, 0.04, -3.06), Vector3(1.24, 0.63, -2.99),
					Vector3(1.51, 1.22, -3.05), Vector3(2.04, 1.95, -3.21),
					Vector3(2.22, 2.53, -3.26), Vector3(1.55, 3.18, -3.34),
					Vector3(0.82, 3.59, -3.37)])
			var radii: Array[float] = [0.32, 0.27, 0.25, 0.23, 0.19, 0.12, 0.018]
			if tree == 1:
				for index in radii.size():
					radii[index] *= 0.70
					path[index] += Vector3(side * 0.62, 0.11 * sin(index * 0.8), -0.62)
			var phase := side * 0.3 + tree
			Detail.twisted_trunk(s, path, radii, WOOD, phase)
			for ridge in 2:
				var bark: Array[Vector3] = []
				for level in path.size():
					var angle := phase + 0.78 + ridge * 0.76 + level * 0.31
					bark.append(path[level] + Vector3(cos(angle), 0, sin(angle) * 0.72) * radii[level])
				s.tube(bark, [0.023, 0.025, 0.021, 0.019, 0.014, 0.009, 0.001], WOOD, 5)
			for root in (3 if tree == 0 else 2):
				var start := path[1].lerp(path[2], 0.22 + root * 0.26)
				var weave: Array[Vector3] = [start,
					Vector3(side * (0.98 + root * 0.23 + tree * 0.45),
						0.96 + 0.12 * sin(root * 2.1 + side), -2.72 - root * 0.09 - tree * 0.40),
					Vector3(side * (1.34 + root * 0.18 + tree * 0.45),
						0.52 - root * 0.08, -2.64 - root * 0.11 - tree * 0.40),
					Vector3(side * (1.88 + root * 0.17 + tree * 0.35),
						0.045, -3.03 - root * 0.16 - tree * 0.40)]
				s.curve(weave, [0.105, 0.075, 0.041, 0.002], WOOD, 6, 3)
			for shelf in (4 if tree == 0 else 2):
				var level := shelf + 1
				var face := roundi((PI * 0.5 - phase - level * 0.31) / (TAU / 8.0))
				var a := TAU * float(face) / 8.0 + phase + level * 0.31
				var root := path[level] + Vector3(cos(a), 0, sin(a) * 0.72) * radii[level]
				_bracket(s, root - Vector3(0, 0, 0.014),
					0.22 - shelf * 0.022 - tree * 0.045 + side * 0.012)
				_forest_moss(s, root + Vector3(side * 0.045, -0.012, 0.025),
					0.20 + 0.07 * (shelf % 3), side + shelf * 1.7)
			if tree == 0:
				crown.assign(path)
				for charm in 2:
					var anchor := path[3].lerp(path[4], 0.16 + charm * 0.48) + Vector3(-side * 0.10, 0, 0.11)
					var perch := Vector3(side * (1.30 + charm * 0.29),
						2.08 + charm * 0.32 + side * 0.11, -2.81 - charm * 0.09)
					s.tube([anchor, anchor.lerp(perch, 0.52) + Vector3(0, 0.045, -0.02), perch],
						[0.045, 0.034, 0.010], WOOD, 5)
					var knot := perch + Vector3(-side * 0.025, -0.24 - charm * 0.12, 0.025)
					s.tube([perch, perch.lerp(knot, 0.50) + Vector3(side * 0.018, 0, 0.01), knot],
						[0.006, 0.005, 0.006], WOOD, 4)
					s.tube([knot + Vector3(-0.075, 0.018, 0),
						knot + Vector3(0, -0.016, 0.015), knot + Vector3(0.075, 0.027, 0)],
						[0.009, 0.016, 0.007], BONE, 5)
					s.tube([knot, knot + Vector3(side * 0.025, -0.095, 0.020),
						knot + Vector3(side * 0.012, -0.19 - charm * 0.035, 0.030)],
						[0.018, 0.025, 0.001], BONE, 5)
		for bough in 2:
			var start := crown[5].lerp(crown[6], 0.10 + bough * 0.30)
			var branch: Array[Vector3] = [start, start + Vector3(-side * 0.20, 0.05, 0.035),
				start + Vector3(-side * 0.39, 0.11, 0.025), start + Vector3(-side * 0.55, 0.08, 0.015)]
			s.tube(branch, [0.060, 0.041, 0.023, 0.002], WOOD, 6)
			for spray in 3:
				var at := branch[spray].lerp(branch[spray + 1], 0.42)
				_forest_spray(s, at, at + Vector3(-side * 0.16, -0.15, 0.045),
					0.21 - spray * 0.018, side + spray + bough * 3)
				if spray == 0:
					_forest_moss(s, at, 0.25 + bough * 0.08, side + bough)
		_forest_spray(s, crown[4], crown[4] + Vector3(side * 0.33, -0.24, 0.06), 0.25, side * 4)
		for clump in 4:
			var at := Vector3(side * (1.02 + clump * 0.25), 0.07, -2.81 - clump * 0.14)
			s.ellipsoid(at, Vector3(0.24, 0.075, 0.18), MOSS, 8, 3)
		for group in 3:
			var count := 3 + (group * 3 + (1 if side > 0 else 0)) % 5
			for fly in count:
				var seed := group * 7.3 + fly * 2.17 + side
				var at := Vector3(side * (0.96 + group * 0.34) + sin(seed) * 0.14,
					1.02 + group * 0.49 + cos(seed * 1.3) * 0.14,
					-2.72 - group * 0.16 + sin(seed * 0.7) * 0.08)
				s.ellipsoid(at, Vector3.ONE * (0.009 + fly % 3 * 0.003), GLOW, 4, 2)


func _forest_spray(s: Sculpt, root: Vector3, tip: Vector3, width: float, salt: float) -> void:
	var stem: Array[Vector3] = [root, root.lerp(tip, 0.40) + Vector3(0, 0.035, 0.01),
		root.lerp(tip, 0.75) + Vector3(0, 0.016, 0.018), tip]
	s.tube(stem, [0.018, 0.012, 0.007, 0.001], WOOD, 5)
	for row in 5:
		var along := 0.10 + row * 0.16
		var span := mini(int(along * 3.0), 2)
		var at := stem[span].lerp(stem[span + 1], along * 3.0 - span)
		for side: float in [-1, 1]:
			var reach := width * (0.72 - row * 0.09) * (1.0 + 0.12 * sin(salt + row + side))
			s.folded_leaf(at, at + Vector3(side * reach, -0.17 + row * 0.014, 0.035),
				0.045 - row * 0.004, MOSS)


func _forest_moss(s: Sculpt, at: Vector3, drop: float, salt: float) -> void:
	var trail: Array[Vector3] = [at, at + Vector3(sin(salt) * 0.032, -drop * 0.33, 0.018),
		at + Vector3(-sin(salt + 1.1) * 0.024, -drop * 0.70, 0.026),
		at + Vector3(sin(salt + 0.7) * 0.018, -drop, 0.020)]
	for span in 3:
		var width := 0.020 - span * 0.005
		var a := trail[span]
		var b := trail[span + 1]
		if span == 2:
			s.triangle(a - Vector3(width, 0, 0), b, a + Vector3(width, 0, 0), MOSS, false)
		else:
			s.quad(a - Vector3(width, 0, 0), b - Vector3(width - 0.005, 0, 0),
				b + Vector3(width - 0.005, 0, 0), a + Vector3(width, 0, 0), MOSS, false)


func _fir(s: Sculpt, foot: Vector3, height: float, spread: float, salt: float) -> void:
	# All distance trees reuse SOIL's surface; their shader derives haze from Z.
	var lean := sin(salt * 1.7 + 0.4) * height * 0.045
	# Five overlapping tiers share a filled axis; 25 vertices give 46 triangles.
	var contour := PackedVector2Array([
		Vector2(0, 1), Vector2(0.06, 0.94), Vector2(0.25, 0.82), Vector2(0.17, 0.855), Vector2(0.09, 0.87),
		Vector2(0.28, 0.76), Vector2(0.44, 0.65), Vector2(0.34, 0.69), Vector2(0.18, 0.72),
		Vector2(0.47, 0.58), Vector2(0.65, 0.46), Vector2(0.53, 0.50), Vector2(0.28, 0.55),
		Vector2(0.65, 0.40), Vector2(0.89, 0.27), Vector2(0.75, 0.31), Vector2(0.39, 0.38),
		Vector2(0.85, 0.21), Vector2(1.13, 0.055), Vector2(0.96, 0.095), Vector2(0.78, 0.15),
		Vector2(0.87, 0.075), Vector2(0.52, 0.14), Vector2(0.67, 0), Vector2(0, 0)])
	for side: float in [-1, 1]:
		var outline := PackedVector2Array()
		for point: Vector2 in contour:
			var width := 1.0 + 0.07 * sin(salt + side * 2.1)
			width *= 1.0 + 0.035 * sin(salt * 1.3 + point.y * 13.0 + side)
			outline.append(Vector2(lean * point.y + side * height * spread * point.x * width,
				height * point.y))
		var faces := Geometry2D.triangulate_polygon(outline)
		for face in range(0, faces.size(), 3):
			var a := outline[faces[face]]
			var b := outline[faces[face + 1]]
			var c := outline[faces[face + 2]]
			s.triangle(foot + Vector3(a.x, a.y, 0), foot + Vector3(b.x, b.y, 0),
				foot + Vector3(c.x, c.y, 0), SOIL, false)


func _bracket(s: Sculpt, at: Vector3, radius: float) -> void:
	for step in 8:
		var a := PI * float(step) / 8.0
		var b := PI * float(step + 1) / 8.0
		var edge_a := at + Vector3(cos(a), 0, sin(a) * 0.72) * radius * (1.0 + 0.035 * sin(step * 2.7 + at.x))
		var edge_b := at + Vector3(cos(b), 0, sin(b) * 0.72) * radius * (1.0 + 0.035 * sin((step + 1) * 2.7 + at.x))
		s.triangle(at + Vector3(0, 0.04 + radius * 0.08, 0),
			edge_b + Vector3(0, 0.006, 0), edge_a + Vector3(0, 0.006, 0), FUNGUS, false)
		s.triangle(at - Vector3(0, 0.012, 0),
			edge_a - Vector3(0, 0.018, 0), edge_b - Vector3(0, 0.018, 0), BONE, false)
		s.quad(edge_a + Vector3(0, 0.006, 0), edge_b + Vector3(0, 0.006, 0),
			edge_b - Vector3(0, 0.010, 0), edge_a - Vector3(0, 0.010, 0), FUNGUS, false)
		s.quad(edge_a - Vector3(0, 0.010, 0), edge_b - Vector3(0, 0.010, 0),
			edge_b - Vector3(0, 0.018, 0), edge_a - Vector3(0, 0.018, 0), BONE, false)


func _ossuary(s: Sculpt) -> void:
	for side: float in [-1, 1]:
		var x := side * 1.18
		# Keep the established right-hand folio clearance and the original piers.
		var dz := -0.50 if side > 0 else 0.0
		Detail.box(s, Vector3(x, 0.17, -2.06 + dz), Vector3(0.60, 0.32, 0.43), STONE, 0.025)
		Detail.box(s, Vector3(x, 1.36, -2.35 + dz), Vector3(0.66, 2.10, 0.075), WOOD, 0.010)
		for edge: float in [-1, 1]:
			Detail.box(s, Vector3(x + edge * 0.31, 1.35, -2.10 + dz),
				Vector3(0.080, 2.10, 0.47), STONE, 0.015)
			for y in [0.39, 1.43, 2.35]:
				s.ellipsoid(Vector3(x + edge * 0.31, y, -1.85 + dz),
					Vector3(0.020, 0.020, 0.010), METAL, 6, 3)
		Detail.box(s, Vector3(x, 2.43, -2.10 + dz), Vector3(0.76, 0.15, 0.49), STONE, 0.020)
		for corner: float in [-1, 1]:
			s.tube([Vector3(x + corner * 0.23, 2.51, -2.09 + dz),
				Vector3(x + corner * 0.20, 2.74, -2.12 + dz)], [0.040, 0.0015], STONE, 5)
		for shelf in 3:
			var y := 0.58 + shelf * 0.69
			Detail.box(s, Vector3(x, y, -2.11 + dz), Vector3(0.64, 0.066, 0.43), STONE, 0.012)
		if side < 0:
			for offset: float in [-0.16, 0.16]:
				Detail.skull(s, Vector3(x + offset, 1.993, -2.02), 1.32, BONE, WOOD,
					Vector3(0.035, offset * 0.55, offset * 0.30))
			Detail.skull(s, Vector3(x - 0.15, 0.613, -2.02), 1.25, BONE, WOOD,
				Vector3(-0.045, 0.13, -0.055))
			_bones_on_shelf(s, Vector3(x, 1.303, -2.11), 0.021)
			Detail.ossuary_bone(s, Vector3(x - 0.015, 0.634, -1.96),
				Vector3(x + 0.24, 0.634, -2.02), 0.018, BONE)
		else:
			var hinge := Vector3(x + 0.28, 0, -1.84 + dz)
			var opening := Basis(Vector3.UP, 0.28)
			# The batched gate is genuinely ajar: its free edge is forward of the
			# shelf fronts, not another coplanar grid over a painted door.
			for bar in 7:
				var u := -0.57 + bar * 0.095
				var a := hinge + opening * Vector3(u, 0.36, 0)
				var b := hinge + opening * Vector3(u, 2.33, 0)
				s.tube([a, b], [0.013, 0.013], METAL, 6)
			for y in [0.40, 1.98, 2.33]:
				s.tube([hinge + opening * Vector3(-0.60, y, 0),
					hinge + opening * Vector3(0.025, y, 0)], [0.023, 0.023], STONE, 6)
			for rivet in 4:
				var at := hinge + opening * Vector3(-0.52 + rivet * 0.15, 1.98, 0.022)
				s.ellipsoid(at, Vector3.ONE * 0.018, METAL, 6, 3)
			for row in 2:
				_bones_on_shelf(s, Vector3(x, 0.613 + row * 0.69, -2.11 + dz), 0.020)
			var chain_top := hinge + Vector3(0, 2.02, 0.060)
			s.hoop(chain_top, Vector3.BACK, 0.044, 0.058, 0.009, METAL, 12)
			for link in 8:
				var at := chain_top + Vector3(-0.012 * sin(link * 0.5), -0.10 - link * 0.091, 0.020)
				s.hoop(at, Vector3.BACK if link % 2 == 0 else Vector3.RIGHT,
					0.032, 0.052, 0.007, METAL, 12)


func _bones_on_shelf(s: Sculpt, shelf: Vector3, radius: float) -> void:
	var rest := shelf + Vector3(0, radius * 1.15, 0)
	Detail.ossuary_bone(s, rest + Vector3(-0.235, 0, 0.080),
		rest + Vector3(0.22, 0.005, -0.015), radius, BONE)
	Detail.ossuary_bone(s, rest + Vector3(-0.22, 0, -0.12),
		rest + Vector3(0.21, 0, -0.07), radius, BONE)
	Detail.ossuary_bone(s, rest + Vector3(-0.20, 0.028, -0.095),
		rest + Vector3(0.19, 0.026, 0.005), radius, BONE)


func _altar(s: Sculpt, parent: Node3D, materials: Array[Material]) -> void:
	for side: float in [-1, 1]:
		var x := 1.02 if side > 0 else -1.18
		var dz := -0.80 if side > 0 else -0.15
		var z := -1.72 + dz
		_banner(parent, Vector3(x, 2.685, -1.95 + dz), 0.72, 1.92, materials[VELVET], side * 2.3)
		for edge: float in [-1, 1]:
			# Keep the outer foot 15 mm in front of the original chapel pier base.
			var foot_forward := 0.12 if side < 0 and edge < 0 else 0.0
			var foot := Vector3(x + edge * 0.42, 0.015, -1.95 + dz + foot_forward)
			Detail.box(s, foot + Vector3(0, 0.07, 0), Vector3(0.16, 0.14, 0.19), STONE, 0.025)
			s.tube([foot, foot + Vector3(0, 2.67, -foot_forward)], [0.023, 0.017], METAL, 6)
		s.tube([Vector3(x - 0.44, 2.69, -1.95 + dz), Vector3(x + 0.44, 2.69, -1.95 + dz)],
			[0.020, 0.020], METAL, 6)
		for tier in 2:
			var y := 1.12 + tier * 0.79
			Detail.box(s, Vector3(x, y, z), Vector3(0.67, 0.060, 0.30), WOOD, 0.012)
			Detail.box(s, Vector3(x, y + 0.029, z + 0.15), Vector3(0.69, 0.020, 0.024), METAL, 0.003)
			var count := 3 if (side < 0) == (tier == 1) else 2
			for candle in count:
				var at := Vector3(x + (candle - float(count - 1) * 0.5) * 0.19, y + 0.030,
					z + (0.020 if candle % 2 == 0 else -0.035))
				var height := 0.10 + 0.17 * (0.5 + 0.5 * sin(candle * 2.4 + tier * 1.7 + side))
				_altar_candle(s, at, height, candle + tier * 3)
			# One pooled spill with two substantial overhanging wax runs per shelf.
			var spill := Vector3(x + side * (0.10 if tier == 0 else -0.06), y + 0.038, z + 0.105)
			s.ellipsoid(spill, Vector3(0.11, 0.018, 0.070), BONE, 8, 3)
			for drip in 2:
				var at := spill + Vector3((drip - 0.5) * 0.065, 0, 0.050)
				var drop := 0.11 + 0.10 * (0.5 + 0.5 * sin(tier * 2.1 + drip + side))
				s.curve([at - Vector3(0, 0, 0.04), at,
					at + Vector3(0.008, -drop * 0.5, 0.008), at + Vector3(-0.005, -drop, 0.006)],
					[0.025, 0.022, 0.014, 0.002], BONE, 6, 2)
		for root in 2:
			var a := Vector3(x + (root - 0.5) * 0.51, 0.10, z + 0.045)
			var path: Array[Vector3] = [a, a + Vector3(side * 0.08, 0.76, 0),
				a + Vector3(-side * 0.065, 1.59, 0), a + Vector3(side * 0.07, 2.20, -0.05)]
			s.tube(path, [0.036, 0.027, 0.020, 0.0015], WOOD, 6)
			for thorn in 6:
				var span := thorn / 2
				var at := path[span].lerp(path[span + 1], 0.27 if thorn % 2 == 0 else 0.68)
				var tip := at + Vector3(side * (0.10 if thorn % 2 == 0 else -0.085), 0.080, 0.018)
				s.tube([at, at.lerp(tip, 0.45) + Vector3(0, 0.012, 0), tip],
					[0.014, 0.009, 0.0006], WOOD, 5)


func _altar_candle(s: Sculpt, at: Vector3, height: float, salt: int) -> void:
	s.tube([at, at + Vector3(0, height * 0.75, 0), at + Vector3(0, height, 0)],
		[0.027, 0.026, 0.022], BONE, 8)
	var wax := at + Vector3(0.015, height - 0.006, 0.018)
	s.curve([wax, wax + Vector3(0.004, -height * 0.35, 0.002),
		wax + Vector3(0.002, -height * 0.64, 0)], [0.006, 0.009, 0.003], BONE, 5, 2)
	var wick := at + Vector3(0, height, 0)
	s.tube([wick, wick + Vector3(0, 0.013, 0)], [0.002, 0.001], WOOD, 4)
	var flame: Array[Vector3] = [wick + Vector3(0, 0.008, 0),
		wick + Vector3(0, 0.028, 0), wick + Vector3(0.004 * sin(salt), 0.052, 0),
		wick + Vector3(0.008 * sin(salt + 0.4), 0.072, 0)]
	s.tube(flame, [0.003, 0.013, 0.007, 0.0005], FIRE, 5)


func _banner(parent: Node3D, at: Vector3, width: float, drop: float,
		material: Material, salt: float) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	surface.set_smooth_group(-1)
	for row in 10:
		for col in 24:
			for corner in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1),
					Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var uv := Vector2(float(col + corner.x) / 24.0, float(row + corner.y) / 10.0)
				var pleat := absf(fmod(uv.x * 6.0, 1.0) * 2.0 - 1.0)
				var hem := (0.018 * sin(uv.x * 39.0 + salt) + 0.012 * pleat) * pow(uv.y, 7.0)
				var p := at + Vector3((uv.x - 0.5) * width, -uv.y * drop + hem,
					(pleat - 1.0) * 0.17 * smoothstep(0.0, 0.12, uv.y)
					+ sin(uv.y * 4.0 + salt) * uv.y * 0.018)
				surface.set_uv(uv)
				surface.add_vertex(p)
	surface.generate_normals()
	surface.index()
	var banner := MeshInstance3D.new()
	banner.name = "CrimsonVelvetHanging"
	banner.mesh = surface.commit()
	banner.layers = 1
	parent.add_child(banner)
