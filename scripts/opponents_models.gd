extends RefCounted

const Sculpt := preload("res://scripts/opponents_sculpt.gd")
const Anatomy := preload("res://scripts/opponents_anatomy.gd")
const Headwear := preload("res://scripts/opponents_headwear.gd")
const M := preload("res://scripts/opponents_materials.gd")


static func build(parent: Node3D, cantor: bool) -> Dictionary:
	var materials := M.make(cantor)
	var model := Node3D.new()
	model.name = "Forester" if cantor else "Sexton"
	parent.add_child(model)
	var waist := Vector3(0, 1.03, -1.38)
	var body := _pivot(model, "Torso", waist)
	var head_home := Vector3(-0.025, 1.64, -1.12) if cantor else Vector3(0.105, 1.45, -1.07)
	var head := _pivot(body, "Head", head_home - waist)
	var jaw_home := head_home + Vector3(0, -0.07, 0.075)
	var jaw := _pivot(head, "Jaw", jaw_home - head_home)
	var left_home := Vector3(-0.33, 1.35, -1.34) if cantor else Vector3(-0.48, 1.31, -1.37)
	var right_home := Vector3(0.34, 1.35, -1.33) if cantor else Vector3(0.48, 1.29, -1.35)
	# Hands keep their table contact during the torso's extinguishing lean.
	var left := _pivot(model, "LeftArm", left_home)
	var right := _pivot(model, "RightArm", right_home)
	var token_home := Vector3(0.055, 1.26, -1.085) if cantor else Vector3(-0.155, 1.225, -1.035)
	var token := _pivot(body, "Tokens", token_home - waist)
	if cantor:
		_cantor_body(body, materials, waist)
	else:
		_sexton_body(body, materials, waist)
	Anatomy.head(head, jaw, materials, head_home, jaw_home, cantor)
	Headwear.build(head, materials, head_home, cantor)
	_arms(left, right, materials, left_home, right_home, cantor)
	var keys := _tokens(token, materials, token_home, cantor)
	for instance in model.find_children("*", "MeshInstance3D", true, false):
		instance.layers = 1 | M.HOST_LAYER
	return {"root": model, "body": body, "head": head, "jaw": jaw,
			"left": left, "right": right, "tokens": token, "keys": keys}


static func _pivot(parent: Node3D, node_name: String, point: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = point
	parent.add_child(node)
	return node


static func _cantor_body(body: Node3D, materials: Array[Material], origin: Vector3) -> void:
	var s := Sculpt.new(materials, origin)
	_cantor_robe(s)
	s.facet_chain([Vector3(-0.025, 1.38, -1.24), Vector3(-0.025, 1.52, -1.18),
			Vector3(-0.025, 1.61, -1.15)], [0.053, 0.037, 0.038], M.SKIN, 8)
	for side: float in [-1, 1]:
		# Upper leaves cover the darker roots below; the hanging hem rises toward each elbow.
		for tier in 3:
			for blade in 5:
				var spread := float(blade) / 4.0
				var stagger := 0.012 if tier == 1 else 0.0
				var central_drop := (0.055 - side * 0.010) * pow(1.0 - spread, 2) if tier == 2 else 0.0
				var root := Vector3(side * (0.040 + blade * 0.066 + stagger - tier * 0.008),
						1.450 - tier * 0.110 - spread * (0.050 + tier * 0.015),
						-1.095 - tier * 0.035 - spread * 0.065)
				var tip := Vector3(root.x + side * (0.035 + spread * 0.195 - tier * 0.018),
						1.080 - tier * 0.100 + spread * (0.075 + tier * 0.025) - central_drop,
						-1.155 - tier * 0.018 - spread * 0.090)
				s.leaf_plate(root, tip, 0.180 + spread * 0.020,
						M.LEAF if tier == 0 or (tier == 1 and blade % 3 == 1) else M.LEAF_SHADE)
		for blade in 3:
			var root := Vector3(side * (0.13 + blade * 0.077), 1.385 - blade * 0.024, -1.40)
			s.leaf_plate(root, root + Vector3(side * 0.13, -0.29 - blade * 0.025, -0.16),
					0.20, M.LEAF_SHADE, Vector3.FORWARD)
		for root in 3:
			var x := side * (0.10 + root * 0.080)
			s.facet_chain([Vector3(x, 1.05, -1.185), Vector3(x * 0.90, 0.79, -1.205),
					Vector3(x * 1.12, 0.42, -1.24)], [0.006, 0.005, 0.001], M.BARK, 5)
	s.finish(body, "ForesterBarkMantleRootsAndHangingMoss")


static func _cantor_robe(s: Sculpt) -> void:
	# Width grows below the sloping shoulders, not toward the scroll corridor.
	var sections: Array[Vector4] = [
		Vector4(0.01, 0.10, -1.43, 0.46), Vector4(0.015, 0.52, -1.40, 0.43),
		Vector4(0.005, 0.86, -1.38, 0.405), Vector4(0.005, 1.03, -1.37, 0.405),
		Vector4(-0.01, 1.20, -1.37, 0.385), Vector4(-0.015, 1.31, -1.39, 0.34),
		Vector4(-0.02, 1.39, -1.39, 0.245), Vector4(-0.025, 1.43, -1.38, 0.125)]
	var depths: Array[float] = [0.21, 0.21, 0.17, 0.16, 0.15, 0.16, 0.13, 0.12]
	var rings: Array[PackedVector3Array] = []
	for row in sections.size():
		var section := sections[row]
		var ring := PackedVector3Array()
		var relief := lerpf(0.022, 0.004, clampf((section.y - 0.90) / 0.53, 0.0, 1.0))
		for step in 40:
			var angle := TAU * float(step) / 40.0
			var fold := relief * (0.5 + 0.5 * cos(angle * 8.0 + section.y * 0.35))
			ring.append(Vector3(section.x + sin(angle) * (section.w - fold * 0.25),
					section.y, section.z + cos(angle) * (depths[row] - fold)))
		rings.append(ring)
	var bottom := sections[0]
	var top := sections[-1]
	s.loft_rings(rings, Vector3(bottom.x, bottom.y, bottom.z),
			Vector3(top.x, top.y, top.z), M.CLOTH, true)


static func _sexton_body(body: Node3D, materials: Array[Material], origin: Vector3) -> void:
	var s := Sculpt.new(materials, origin)
	# One continuous burdened back and shoulder wedge, with the head below it.
	s.faceted_loft([Vector4(-0.035, 0.09, -1.48, 0.40), Vector4(-0.04, 0.64, -1.46, 0.43),
			Vector4(-0.045, 1.06, -1.44, 0.49), Vector4(-0.07, 1.31, -1.44, 0.60),
			Vector4(-0.12, 1.48, -1.50, 0.55), Vector4(-0.21, 1.63, -1.56, 0.35),
			Vector4(-0.24, 1.66, -1.57, 0.18)],
			[0.25, 0.28, 0.29, 0.28, 0.27, 0.22, 0.13], M.CLOTH, 16)
	s.facet_chain([Vector3(0.105, 1.26, -1.22), Vector3(0.105, 1.37, -1.16),
			Vector3(0.105, 1.45, -1.13)], [0.072, 0.062, 0.059], M.SKIN, 8)
	s.ribbon([Vector3(0.015, 1.24, -1.126), Vector3(0.01, 1.05, -1.126),
			Vector3(-0.015, 0.79, -1.115), Vector3(-0.01, 0.46, -1.18)],
			[0.60, 0.65, 0.72, 0.68], M.LEATHER, 0.020, 0.018)
	for side: float in [-1, 1]:
		s.curve([Vector3(side * 0.31, 1.38, -1.29), Vector3(side * 0.24, 1.26, -1.12),
				Vector3(side * 0.27, 1.04, -1.08)], [0.027, 0.030, 0.025], M.LEATHER, 12, 4, 0.45)
		s.hoop(Vector3(side * 0.252, 1.17, -1.074), Vector3.BACK, 0.024, 0.032, 0.004, M.IRON)
		# Folded apron pocket and hammered fasteners sit on its curved surface.
		s.ribbon([Vector3(side * 0.19, 1.03, -1.092), Vector3(side * 0.20, 0.84, -1.073)],
				[0.19, 0.17], M.LEATHER, 0.004, 0.009)
		for stitch in 13:
			var y := 1.02 - stitch * 0.014
			var p := Vector3(side * 0.286, y, -1.072)
			s.tube([p, p + Vector3(-side * 0.006, -0.004, 0)], [0.0014, 0.0014], M.PAPER, 5)
		for pin in 3:
			s.ellipsoid(Vector3(side * (0.13 + pin * 0.082), 1.20, -1.094),
					Vector3(0.005, 0.005, 0.003), M.IRON, 12, 8)
	# The diagonal burden strap compresses the high shoulder.
	s.curve([Vector3(-0.45, 1.54, -1.50), Vector3(-0.42, 1.38, -1.21),
			Vector3(-0.25, 1.18, -1.069), Vector3(0.21, 0.89, -1.067)],
			[0.040, 0.041, 0.039, 0.036], M.IRON, 12, 5, 0.32)
	for stitch in 10:
		var t := float(stitch) / 9.0
		var p := Vector3(-0.41, 1.39, -1.185).lerp(Vector3(-0.26, 1.19, -1.047), t)
		s.tube([p + Vector3(-0.012, 0, 0), p + Vector3(0.012, -0.009, 0)],
				[0.0018, 0.0018], M.BONE, 5)
	_sexton_belt(s)
	s.quad(Vector3(0.255, 0.965, -1.084), Vector3(0.255, 0.916, -1.084),
			Vector3(0.313, 0.916, -1.084), Vector3(0.313, 0.965, -1.084), M.IRON, false)
	s.finish(body, "CryptDiggerCoatStrapsAndLeatherApron")


static func _sexton_belt(s: Sculpt) -> void:
	var outline: Array[Vector3] = [
		Vector3(-0.515, 0.942, -1.52), Vector3(-0.535, 0.942, -1.35),
		Vector3(-0.475, 0.942, -1.20), Vector3(-0.375, 0.942, -1.097),
		Vector3(-0.225, 0.942, -1.097), Vector3(-0.045, 0.942, -1.097),
		Vector3(0.135, 0.942, -1.097), Vector3(0.285, 0.942, -1.097),
		Vector3(0.385, 0.942, -1.20), Vector3(0.445, 0.942, -1.35),
		Vector3(0.425, 0.942, -1.52), Vector3(0.285, 0.942, -1.68),
		Vector3(-0.045, 0.942, -1.74), Vector3(-0.375, 0.942, -1.68)]
	var half_height := Vector3(0, 0.023, 0)
	for step in outline.size():
		var next := (step + 1) % outline.size()
		s.quad(outline[step] + half_height, outline[step] - half_height,
				outline[next] - half_height, outline[next] + half_height, M.LEATHER)


static func _arms(left: Node3D, right: Node3D, materials: Array[Material],
		left_home: Vector3, right_home: Vector3, cantor: bool) -> void:
	for side: float in [-1, 1]:
		var home := left_home if side < 0 else right_home
		var s := Sculpt.new(materials, home)
		var shoulder := home + Vector3(-side * 0.070, 0.015, -0.025)
		var elbow := Vector3(side * (0.49 if cantor else 0.66), 1.10 if cantor else 1.07, -1.25)
		var cuff := Vector3(side * (0.40 if cantor else 0.60), 0.885, -0.83)
		var palm := Vector3(side * (0.40 if cantor else 0.59), 0.838, -0.73)
		var cap := 0.115 if cantor else 0.17
		var buried_shoulder := shoulder + (Vector3(0, -0.035, -0.035) if cantor else Vector3(0, 0.075, -0.060))
		var sleeve: Array[Vector3] = [buried_shoulder, home + Vector3(side * 0.025, -0.055, 0),
				elbow, elbow.lerp(cuff, 0.48) + Vector3(0, -0.013, -0.015), cuff]
		var sleeve_radii: Array[float]
		if cantor:
			sleeve_radii = [cap * 0.70, cap * 1.15, cap * 1.20, cap * 0.90, 0.052]
		else:
			sleeve_radii = [cap, cap * 1.08, cap * 0.88, cap * 0.65, 0.080]
		s.facet_chain(sleeve, sleeve_radii, M.CLOTH, 12 if cantor else 10, 0.90)
		var axis := (palm - cuff).normalized()
		s.curve([cuff, cuff.lerp(palm, 0.7), palm], [0.029 if cantor else 0.043, 0.026 if cantor else 0.035,
				0.023 if cantor else 0.032], M.SKIN, 20, 4)
		var cuff_radius := 0.054 if cantor else 0.079
		s.hoop(cuff, axis, cuff_radius, cuff_radius * 0.94, 0.008, M.LEATHER)
		s.hoop(cuff + axis * 0.016, axis, cuff_radius * 0.97, cuff_radius * 0.91, 0.004, M.PAPER)
		for pin in 5:
			var angle := (float(pin) / 4.0 - 0.5) * 1.6
			var p := cuff + Vector3(sin(angle) * cuff_radius * 0.8, cos(angle) * cuff_radius * 0.8, 0.018)
			s.ellipsoid(p, Vector3(0.003, 0.003, 0.002), M.IRON, 10, 6)
		Anatomy.hand(s, palm, side, not cantor)
		if cantor:
			_cantor_sleeve_folds(s, sleeve, sleeve_radii)
		else:
			_sleeve_repair(s, sleeve, sleeve_radii)
		s.finish(left if side < 0 else right, "ForesterBonyHandAndMossCuff" if cantor else "GravediggersHandAndCuff")


static func _cantor_sleeve_folds(s: Sculpt, sleeve: Array[Vector3], radii: Array[float]) -> void:
	var frames := s._sweep_frames(sleeve)
	for fold in 2:
		var span := 2 + fold
		var t := 0.32 if fold == 0 else 0.18
		var center := sleeve[span].lerp(sleeve[span + 1], t)
		var across := frames[span].x.lerp(frames[span + 1].x, t).normalized()
		var front := frames[span].y.lerp(frames[span + 1].y, t).normalized()
		if front.z < 0:
			front = -front
		var radius := lerpf(radii[span], radii[span + 1], t)
		var crease: Array[Vector3] = []
		for step in 5:
			var angle := (float(step) / 4.0 - 0.5) * 2.4
			var sink := 0.009 * pow(absf(angle) / 1.2, 2)
			crease.append(center + across * sin(angle) * (radius - sink)
					+ front * cos(angle) * (radius * 0.90 - sink))
		s.curve(crease, [0.0015, 0.008, 0.011, 0.008, 0.0015], M.CLOTH, 8, 3, 0.65)


static func _sleeve_repair(s: Sculpt, sleeve: Array[Vector3], radii: Array[float]) -> void:
	var seam: Array[Vector3] = []
	var tangents: Array[Vector3] = []
	var fronts: Array[Vector3] = []
	var frames := s._sweep_frames(sleeve)
	for span in range(2, 4):
		var a := sleeve[span] + frames[span].y * (radii[span] * 0.856 + 0.003)
		var b := sleeve[span + 1] + frames[span + 1].y * (radii[span + 1] * 0.856 + 0.003)
		for step in 7:
			var t := float(step) / 7.0
			seam.append(a.lerp(b, t))
			tangents.append((b - a).normalized())
			fronts.append(frames[span].y.lerp(frames[span + 1].y, t).normalized())
	s.tube(seam, _widths(seam.size(), 0.003), M.HOOD, 6)
	for stitch in range(1, seam.size() - 1):
		var p := seam[stitch]
		var tangent := tangents[stitch]
		var front := fronts[stitch]
		var across := tangent.cross(front).normalized()
		var a := p - across * 0.014 - tangent * 0.006
		var b := p + across * 0.014 + tangent * 0.006
		s.facet_chain([a, p + front * 0.004, b], [0.0018, 0.0023, 0.0018], M.BONE, 5)


static func _widths(count: int, radius: float) -> Array[float]:
	var result: Array[float] = []
	result.resize(count)
	result.fill(radius)
	return result


static func _tokens(parent: Node3D, materials: Array[Material], home: Vector3, cantor: bool) -> Array[Node3D]:
	var s := Sculpt.new(materials, home)
	var keys: Array[Node3D] = []
	if cantor:
		s.curve([home + Vector3(-0.09, 0.12, -0.05), home + Vector3(-0.025, 0.025, 0.012),
				home + Vector3(0.065, 0.11, -0.05)], [0.0035, 0.0035, 0.0035], M.BARK, 8)
		for charm in 5:
			var p := home + Vector3((charm - 2.0) * 0.039, -0.025 - (charm % 3) * 0.027, 0.04)
			s.curve([home + Vector3((charm - 2.0) * 0.028, 0.055, 0), p,
					p + Vector3(0.007, -0.07, 0.006)], [0.002, 0.002, 0.0015], M.BARK, 6)
			s.curve([p, p + Vector3(0.004, -0.055, 0.009), p + Vector3(-0.007, -0.10, 0.013)],
					[0.010, 0.006, 0.0015], M.BONE, 12, 4)
			s.hoop(p + Vector3(0, -0.012, 0.003), Vector3.UP, 0.012, 0.011, 0.002, M.LEATHER, 16)
		var amber := home + Vector3(-0.025, -0.025, 0.068)
		s.ellipsoid(amber, Vector3(0.022, 0.033, 0.013), M.AMBER, 18, 12)
		s.curve([amber + Vector3(-0.018, 0.018, 0.007), amber + Vector3(0.017, -0.020, 0.012)],
				[0.0018, 0.0018], M.BARK, 6)
	else:
		s.facet_chain([Vector3(-0.24, 1.27, -1.10), home + Vector3(-0.015, 0.035, 0),
				home + Vector3(0, -0.015, 0.025)], [0.009, 0.008, 0.007], M.LEATHER, 6, 0.45)
		s.hoop(home + Vector3(0, -0.035, 0.025), Vector3.BACK, 0.050, 0.061, 0.006, M.IRON)
		for key in 4:
			var p := home + Vector3((key - 1.5) * 0.027, -0.090, 0.035 + key * 0.009)
			var pivot := _pivot(parent, "BurialKey%d" % key, p - home)
			var shape := Sculpt.new(materials, p)
			shape.hoop(p, Vector3.BACK, 0.012, 0.016, 0.003, M.BRASS, 20)
			var end := p + Vector3((key - 1.0) * 0.007, -0.13 - key * 0.018, 0.002)
			shape.tube([p - Vector3(0, 0.015, 0), end], [0.004, 0.004], M.BRASS, 8)
			for tooth in 2:
				var at := end + Vector3(0, tooth * 0.017, 0)
				shape.tube([at, at + Vector3(0.022, 0, 0)], [0.0035, 0.0035], M.BRASS, 6)
			shape.finish(pivot, "WornIronKey")
			keys.append(pivot)
		for bell in 3:
			var p := home + Vector3(0.12 + bell * 0.040, -0.07 - bell * 0.025, 0.04)
			s.curve([home + Vector3(0.10 + bell * 0.015, 0.04, -0.025), p],
					[0.002, 0.002], M.LEATHER, 6)
			s.ellipsoid(p, Vector3(0.014, 0.019, 0.013), M.BRASS, 16, 10)
			s.tube([p + Vector3(-0.011, -0.008, 0.009), p + Vector3(0.011, -0.008, 0.009)],
					[0.0015, 0.0015], M.DARK, 5)
			s.ellipsoid(p + Vector3(0, -0.020, 0), Vector3.ONE * 0.004, M.IRON, 10, 6)
		var bone := home + Vector3(0.25, -0.08, 0.012)
		s.curve([home + Vector3(0.10, 0.04, -0.020), bone + Vector3(0, 0.025, -0.006), bone],
				[0.002, 0.002, 0.002], M.LEATHER, 6)
		s.curve([bone, bone + Vector3(-0.008, -0.075, 0.006), bone + Vector3(0.015, -0.17, 0.003)],
				[0.012, 0.008, 0.012], M.BONE, 14)
		for end in [bone, bone + Vector3(0.015, -0.17, 0.003)]:
			for side: float in [-1, 1]:
				s.ellipsoid(end + Vector3(side * 0.008, 0, 0), Vector3(0.012, 0.012, 0.011), M.BONE, 12, 8)
	s.finish(parent, "ForesterTeethAndBoundAmberTalismans" if cantor else "KeysClappersAndBurialBone")
	return keys
