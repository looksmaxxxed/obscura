extends Node3D

const Models := preload("res://scripts/opponents_models.gd")
const WardenDetails := preload("res://scripts/opponents_warden.gd")
const Materials := preload("res://scripts/opponents_materials.gd")
const Arms := preload("res://scripts/opponents_arms.gd")
const REACTION_LENGTH := 3.8
signal vocalize(foe: String, action: String, point: Vector3)

var _warden: Node3D
var _warden_rest := Transform3D.IDENTITY
var _models: Dictionary = {}
var _foe := "warden"
var _clock := 0.0
var _reaction_age := REACTION_LENGTH
var _look := Vector3.ZERO
var _look_from := Vector3.ZERO
var _look_target := Vector3.ZERO
var _warden_face: MeshInstance3D
var _warden_body: Node3D
var _warden_hand: MeshInstance3D
var _portrait_lights: Array[SpotLight3D] = []
var _arms: Dictionary = {}
var _shoulder_anchors: Dictionary = {}
var _shoulder_homes: Dictionary = {}
var _warden_head_gesture: Node3D
var _warden_body_gesture: Node3D
var _folio: Dictionary = {}
var _idle_allowed := false
var _blocked := true
var _wait := 17.0
var _gesture := ""
var _gesture_age := 0.0
var _gesture_length := 4.0
var _gesture_weight := 0.0
var _gesture_cancel := false
var _event_point := Vector3.ZERO
var _bag: Array[String] = []
var _last_gesture := ""
var _random := RandomNumberGenerator.new()
var _body_base := Vector3.ZERO
var _head_base := Vector3.ZERO
var _pending_gesture := ""
var _pending_length := 0.0
var _reaction_priority := 0
var _pending_priority := 0
var _pending_action := ""
var _departure_look := 0.0


func setup(warden: Node3D) -> void:
	_warden = warden
	_warden_rest = warden.transform
	_models["cantor"] = Models.build(self, true)
	_models["sexton"] = Models.build(self, false)
	WardenDetails.add_to(warden)
	_warden_face = warden.find_child("Warden02_WitheredFace", true, false) as MeshInstance3D
	_warden_body = warden.find_child("LivingBody", true, false) as Node3D
	_warden_hand = warden.find_child("Warden02_DifferentHands", true, false) as MeshInstance3D
	_warden_head_gesture = _gesture_pivot(warden.find_child("LivingHead", true, false) as Node3D,
			"HostHeadGesture")
	_warden_body_gesture = _gesture_pivot(_warden_body, "HostBodyGesture")
	_setup_arms()
	_random.randomize()
	for instance: MeshInstance3D in warden.find_children("*", "MeshInstance3D", true, false):
		instance.layers |= Materials.HOST_LAYER
	_build_portrait_lights()
	select("warden")


func select(foe: String) -> void:
	_foe = foe if foe in ["cantor", "sexton"] else "warden"
	_warden.transform = _warden_rest
	_warden.visible = _foe == "warden"
	for id: String in _models:
		var root: Node3D = _models[id]["root"]
		root.visible = id == _foe
	_clock = 0.0
	_reaction_age = REACTION_LENGTH
	_look = Vector3.ZERO
	_folio = {}
	_gesture = ""
	_gesture_weight = 0.0
	_pending_gesture = ""
	_reaction_priority = 0
	_pending_priority = 0
	_pending_action = ""
	_departure_look = 0.0
	_bag.clear()
	_wait = _random.randf_range(14.0, 25.0)
	_warden_head_gesture.transform = Transform3D.IDENTITY
	_warden_body_gesture.transform = Transform3D.IDENTITY
	for rig_id: String in _arms:
		var arms: Arms = _arms[rig_id]
		arms.skeleton.reset_bone_poses()
	update(0.0, 0.0)


func look_at_card(point: Vector3) -> void:
	note_activity()
	if _foe == "warden":
		return # Existing WardenMotion remains owned by chapel.
	var head: Node3D = _models[_foe]["head"]
	var offset := to_local(point) - to_local(head.global_position)
	_look_from = _look
	_look_target = Vector3(
			clampf(atan2(-offset.y, Vector2(offset.x, offset.z).length()) * 0.22, 0, 0.14),
			clampf(atan2(offset.x, offset.z) * 0.32, -0.18, 0.18), 0)
	_reaction_age = 0.0


func set_context(idle_allowed: bool, blocked: bool) -> void:
	# Reading/inspection, dealing, resolving and menu transitions suppress idle
	# gestures, but do not reset their clocks or the authored Idle animation.
	_idle_allowed = idle_allowed
	if blocked and not _blocked:
		cancel_reactions()
	_blocked = blocked


func note_activity() -> void:
	# Deliberate card actions may defer an idle gesture briefly, never erase an
	# event reaction. Ordinary mouse motion does not call this method.
	_wait = maxf(_wait, 2.0)
	if _reaction_priority == 0:
		_gesture_cancel = true


func cancel_reactions() -> void:
	_gesture_cancel = true
	_pending_gesture = ""
	_pending_priority = 0
	_pending_action = ""
	_departure_look = 0.0


func departure_look(weight: float) -> void:
	# A held look past the player's shoulder, independent of idle queues.
	_departure_look = clampf(weight, 0.0, 1.0)


func voice_point() -> Vector3:
	return _warden_face.global_position if _foe == "warden" else \
			(_models[_foe]["head"] as Node3D).global_position


func react(action: String, point: Vector3 = Vector3.ZERO) -> void:
	if not _folio.is_empty() or _blocked:
		return
	# Event poses take precedence over a rare idle gesture, without a queue of
	# delayed reactions spilling into the player's next turn.
	var next := ""
	var priority := 1
	match action:
		"sacrifice":
			next = "reach" if _foe == "cantor" else "notice"
			priority = 3 if _foe == "cantor" else 1
		"bell":
			next = "clamp" if _foe == "sexton" else "listen"
			priority = 2
		"heavy_attack":
			next = "edge" if _foe == "warden" else "notice"
			priority = 2 if _foe == "warden" else 1
		"balance":
			next = "weigh" if _foe == "sexton" else "notice"
			priority = 2 if _foe == "sexton" else 1
		"host_lost":
			next = "avert" if _foe == "warden" else "notice"
			priority = 3
		"host_won":
			next = "settle"
			priority = 3
	if not next.is_empty():
		if priority < maxi(_reaction_priority, _pending_priority) \
				or (_gesture == next and _reaction_priority > 0):
			return
		_event_point = point
		if point != Vector3.ZERO:
			look_at_card(point)
		var length := 2.8 if action == "heavy_attack" else (3.2 if action == "bell" else 3.8)
		if _gesture_weight > 0.01:
			_pending_gesture = next
			_pending_length = length
			_pending_priority = priority
			_pending_action = action
			_gesture_cancel = true
		else:
			_start_gesture(next, length, priority, action)


func present_folio(state: Dictionary) -> void:
	# RouteView owns both scroll clocks and sends world-space palm targets.
	# Empty means the cleared tabletop rest, never a remembered roller target.
	_folio = state
	if not state.is_empty():
		_gesture = ""
		_gesture_weight = 0.0
		_reaction_priority = 0
		_pending_gesture = ""
		_pending_priority = 0
		_pending_action = ""
	_pose_gesture()
	_pose_arms()


func _start_gesture(kind: String, length: float, priority: int = 0, action: String = "gesture") -> void:
	_pending_gesture = ""
	_pending_priority = 0
	_pending_action = ""
	_gesture = kind
	_gesture_age = 0.0
	_gesture_length = length
	_gesture_cancel = false
	_reaction_priority = priority
	_last_gesture = kind
	_wait = _random.randf_range(15.0, 29.0)
	vocalize.emit(_foe, action, voice_point())


func _advance_gesture(delta: float) -> void:
	if _gesture.is_empty():
		if not _idle_allowed or _blocked or not _folio.is_empty():
			return
		_wait -= delta
		if _wait > 0.0:
			return
		if _bag.is_empty() or (_bag.size() == 1 and _bag[0] == _last_gesture):
			_bag.assign(["listen", "scent", "settle"] if _foe == "cantor" else
					(["keys", "weigh", "settle"] if _foe == "sexton" else ["sleeve", "edge", "settle"]))
			_bag.erase(_last_gesture)
		var index := _random.randi_range(0, _bag.size() - 1)
		if _bag[index] == _last_gesture:
			index = (index + 1) % _bag.size()
		var kind := _bag[index]
		_bag.remove_at(index)
		_start_gesture(kind, _random.randf_range(3.6, 5.2))
	_gesture_age += delta
	var desired := _gesture_envelope(0.0, 0.75, _gesture_age) \
			* (1.0 - _gesture_envelope(_gesture_length - 1.15, _gesture_length, _gesture_age))
	_gesture_weight = move_toward(_gesture_weight, 0.0, delta / 0.42) \
			if _gesture_cancel else desired
	if _gesture_age >= _gesture_length or (_gesture_cancel and _gesture_weight <= 0.0):
		_gesture = ""
		_gesture_weight = 0.0
		_reaction_priority = 0
		if not _pending_gesture.is_empty():
			_start_gesture(_pending_gesture, _pending_length, _pending_priority, _pending_action)
			_pending_gesture = ""
			_pending_priority = 0
			_pending_action = ""


static func _gesture_envelope(start: float, end: float, value: float) -> float:
	var t := clampf((value - start) / (end - start), 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


func update(delta: float, lean: float) -> void:
	# No Tweens, timers or independent process callbacks: chapel's pause freezes
	# every part, including a half-finished reaction and candle-extinguishing lean.
	if get_tree().paused:
		return
	_clock += delta
	_advance_gesture(delta)
	lean = clampf(lean, 0, 1)
	if _foe == "warden":
		var pivot := _warden_rest * Vector3(0, 0.82, -1.34)
		var turn := Transform3D(Basis(Vector3.RIGHT, lean * 0.13), Vector3(0, lean * 0.075, lean * 0.025))
		_warden.transform = Transform3D(Basis.IDENTITY, pivot) * turn * (
				Transform3D(Basis.IDENTITY, -pivot) * _warden_rest)
		_pose_gesture()
		_pose_arms()
		_aim_portrait_lights()
		return
	_reaction_age = minf(_reaction_age + delta, REACTION_LENGTH)
	if _reaction_age < 0.85:
		_look = _look_from.lerp(_look_target, smoothstep(0.18, 0.85, _reaction_age))
	else:
		_look = _look_target * (1.0 - smoothstep(2.0, REACTION_LENGTH, _reaction_age))
	var rig: Dictionary = _models[_foe]
	var body: Node3D = rig["body"]
	var head: Node3D = rig["head"]
	var jaw: Node3D = rig["jaw"]
	var tokens: Node3D = rig["tokens"]
	var breath := sin(_clock * (0.91 if _foe == "cantor" else 0.82))
	body.rotation = Vector3(lean * 0.17 + breath * 0.007, 0, sin(_clock * 0.31) * 0.004)
	head.rotation = _look + Vector3(0.045 * lean + breath * 0.008,
			sin(_clock * 0.29) * 0.014, -0.035 if _foe == "cantor" else 0.045)
	if _foe == "cantor":
		# The skull settles after each breath; both long hands remain on the table.
		head.rotation += Vector3(sin(_clock * 0.47 + 0.8) * 0.006, 0,
				sin(_clock * 0.23) * 0.009)
		jaw.rotation.x = 0.006 + 0.009 * sin(_clock * 0.91 - 0.6)
		tokens.rotation = Vector3(0.010 * sin(_clock * 0.91 - 0.5), 0,
				sin(_clock * 0.43) * 0.009)
	else:
		# The Sexton clenches his heavy jaw and shifts one shoulder rather than
		# copying the Forester's breathing or the Warden's slow sway.
		jaw.rotation.x = -0.009 + 0.014 * pow(maxf(0, sin(_clock * 0.61)), 4)
		tokens.rotation = Vector3(sin(_clock * 0.93) * 0.025, 0,
				sin(_clock * 0.71 + 0.6) * 0.035)
	_body_base = body.rotation
	_head_base = head.rotation
	_pose_gesture()
	_pose_arms()
	_aim_portrait_lights()


func _setup_arms() -> void:
	for id: String in ["cantor", "sexton", "warden"]:
		var root: Node3D
		var anchor: Node3D
		var meshes: Array[MeshInstance3D] = []
		var shoulder: Array[Vector3]
		var elbow: Array[Vector3]
		var palm: Array[Vector3]
		if id == "warden":
			root = _warden.find_child("WardenArms", true, false) as Node3D
			anchor = _warden_body_gesture
			for mesh in root.find_children("*", "MeshInstance3D", true, false):
				meshes.append(mesh as MeshInstance3D)
			shoulder.assign([Vector3(-0.407, 1.348, -1.305), Vector3(0.389, 1.530, -1.321)])
			elbow.assign([Vector3(-0.716, 1.073, -1.195), Vector3(0.693, 1.173, -1.183)])
			palm.assign([Vector3(-0.580, 0.810, -0.744), Vector3(0.512, 0.830, -0.748)])
		else:
			var model: Dictionary = _models[id]
			root = model["root"]
			anchor = model["body"]
			for part: String in ["left", "right"]:
				var arm: Node3D = model[part]
				for mesh in arm.find_children("*", "MeshInstance3D", true, false):
					meshes.append(mesh as MeshInstance3D)
			var forester := id == "cantor"
			shoulder.assign([Vector3(-0.26, 1.365, -1.365), Vector3(0.27, 1.365, -1.355)] if forester else [
					Vector3(-0.41, 1.325, -1.395), Vector3(0.41, 1.305, -1.375)])
			elbow.assign([Vector3(-0.49, 1.10, -1.25), Vector3(0.49, 1.10, -1.25)] if forester else [
					Vector3(-0.66, 1.07, -1.25), Vector3(0.66, 1.07, -1.25)])
			palm.assign([Vector3(-0.40, 0.838, -0.73), Vector3(0.40, 0.838, -0.73)] if forester else [
					Vector3(-0.59, 0.838, -0.73), Vector3(0.59, 0.838, -0.73)])
		var rig := Arms.new()
		rig.setup(root, meshes, shoulder, elbow, palm, id == "sexton")
		_arms[id] = rig
		_shoulder_anchors[id] = anchor
		var homes: Array[Vector3] = []
		for point in shoulder:
			homes.append(anchor.to_local(rig.skeleton.to_global(point)))
		_shoulder_homes[id] = homes


func _gesture_pivot(parent: Node3D, node_name: String) -> Node3D:
	var children := parent.get_children()
	var pivot := Node3D.new()
	pivot.name = node_name
	parent.add_child(pivot)
	for child in children:
		if child is Node3D:
			child.reparent(pivot, false)
	return pivot


func _pose_gesture() -> void:
	var weight := _gesture_weight
	var head_offset := Vector3.ZERO
	var head_turn := Vector3.ZERO
	var body_offset := Vector3.ZERO
	var body_turn := Vector3.ZERO
	if not _folio.is_empty():
		var lean: float = _folio["lean"]
		var reach := lean / 0.22
		body_offset = Vector3(0, -0.006, 0.045) * reach
		body_offset.z -= float(_folio.get("body_back", 0.0))
		body_turn.x = lean
		# The head travels with its collar, with a small forward chin clearance.
		# Moving only the face backwards drove it through the torso fabric.
		head_offset = Vector3(0, 0.006, 0.014) * reach
		head_turn.x = -0.12 * lean
	else:
		match _gesture:
			"listen", "scent":
				head_turn = Vector3(-0.045, -0.14 if _gesture == "listen" else 0.11, -0.09) * weight
				if _foe == "warden" and _gesture == "listen":
					# Keep the turning cheek above and in front of the burial collar.
					head_offset = Vector3(0, 0.008, 0.014) * weight
				else:
					head_offset.z = -0.012 * weight
			"reach":
				head_turn = Vector3(0.08, clampf(_event_point.x * 0.13, -0.08, 0.08), 0.03) * weight
				body_turn.x = 0.025 * weight
			"weigh", "clamp":
				head_turn = Vector3(0.10, -0.18, 0.015) * weight
			"keys":
				head_turn = Vector3(0.075, -0.12, 0.025) * weight
			"sleeve":
				head_turn = Vector3(0.10, 0.12, 0.015) * weight
			"avert":
				head_turn = Vector3(-0.025, 0.27, -0.04) * weight
			"edge":
				body_turn.x = 0.025 * weight
			"notice":
				head_turn.x = 0.045 * weight
		head_turn += Vector3(-0.035, -0.32, -0.025) * _departure_look
		head_offset += Vector3(0, 0.006, 0.008) * _departure_look
	if _foe == "warden":
		# LivingHead and LivingBody are independently animated siblings. Apply
		# one waist-space lean AFTER their native Idle/WardenMotion transforms.
		var waist := Vector3(0.025, 1.085, -1.340)
		var local_lean := Transform3D(Basis.from_euler(body_turn),
				waist + body_offset - Basis.from_euler(body_turn) * waist)
		var shared := _warden.global_transform * local_lean * _warden.global_transform.affine_inverse()
		var head_parent := _warden_head_gesture.get_parent() as Node3D
		var body_parent := _warden_body_gesture.get_parent() as Node3D
		_warden_body_gesture.global_transform = shared * body_parent.global_transform
		_warden_head_gesture.global_transform = shared * head_parent.global_transform \
				* Transform3D(Basis.from_euler(head_turn), head_offset)
	else:
		var rig: Dictionary = _models[_foe]
		var head: Node3D = rig["head"]
		var body: Node3D = rig["body"]
		var home := Vector3(-0.025, 1.64, -1.12) if _foe == "cantor" else Vector3(0.105, 1.45, -1.07)
		body.position = Vector3(0, 1.03, -1.38) + body_offset
		body.rotation = _body_base + body_turn
		head.position = home - Vector3(0, 1.03, -1.38) + head_offset
		head.rotation = _head_base + head_turn
		if _foe == "sexton":
			var keys: Array = rig["keys"]
			for index in keys.size():
				var key: Node3D = keys[index]
				var count := _gesture_age * (3.2 + index * 0.11) - index * 0.8
				key.rotation = Vector3(0.09 * sin(count), 0.04 * sin(count * 0.7),
						0.11 * sin(count + 0.4)) * weight if _gesture == "keys" else Vector3.ZERO


func _pose_arms() -> void:
	var rig: Arms = _arms[_foe]
	var anchor: Node3D = _shoulder_anchors[_foe]
	var homes: Array = _shoulder_homes[_foe]
	for side in 2:
		var target := rig.rest_palms[side]
		var turn := Basis.IDENTITY
		var finger := 0.0
		var thumb := 0.0
		var weight := _gesture_weight
		if not _folio.is_empty():
			var follow: float = _folio["left" if side == 0 else "right"]
			var world: Vector3 = _folio["left_target" if side == 0 else "right_target"]
			target = target.lerp(rig.skeleton.to_local(world), follow)
			var grip: float = _folio["grip"] * follow
			# The authored palms stay down. No underside grip, half-turn, added
			# lift arc or second clock may move them away from RouteView's targets.
			turn = Basis(Vector3.RIGHT, -0.08 * grip)
			finger = 0.24 * grip
			thumb = 0.16 * grip
		else:
			if _foe == "cantor" and _gesture in ["reach", "scent"] and side == 1:
				var reach := 1.0 if _gesture == "reach" else 0.35
				target.x = lerpf(target.x, clampf(_event_point.x, -0.15, 0.45), weight * reach * 0.5)
				target += Vector3(0, 0.16, 0.10) * weight * reach
				turn = Basis(Vector3.RIGHT, -0.13 * weight)
			elif _foe == "sexton" and _gesture in ["keys", "clamp"] and side == 0:
				var tokens: Node3D = _models[_foe]["tokens"]
				# Approach the key heads from the front, leaving room for their swing.
				var at := rig.skeleton.to_local(tokens.global_position) \
						+ Vector3(-0.092, -0.010, 0.138 if _gesture == "keys" else 0.130)
				target = target.lerp(at, weight)
				turn = Basis(Vector3.UP, 2.2 * weight)
				finger = 0.32 * weight
				thumb = 0.30 * weight
			elif _foe == "warden" and _gesture == "sleeve":
				var at := Vector3(-0.12, 1.38, -0.43) if side == 0 else Vector3(-0.04, 1.30, -0.45)
				target = target.lerp(at, weight)
				# Keep both cuffs in front of the robe while the left fingers approach the right sleeve.
				target.z += 0.32 * sin(PI * weight)
				turn = Basis(Vector3.UP, (2.2 if side == 0 else -0.3) * weight)
				finger = 0.09 * weight
			elif _foe == "warden" and _gesture == "edge":
				target += Vector3(0, -0.002, 0.035) * weight
			elif _gesture == "settle":
				target.y += 0.014 * weight
			# Hands never drag their lowest nails through the table during a gesture.
			target.y += 0.035 * sin(PI * weight)
		var shoulder := rig.skeleton.to_local(anchor.to_global(homes[side]))
		rig.pose(side, target, turn, shoulder, finger, thumb)


func _build_portrait_lights() -> void:
	var colors: Array[Color] = [Color("#e2c29a"), Color("#9db4b1"), Color("#739c9c"), Color("#c5c6ad")]
	for index in 4:
		var light := SpotLight3D.new()
		light.name = ["PortraitGrazingKey", "PortraitChestReturn", "PortraitShoulderEdge", "WardenLeftHandEdge"][index]
		light.light_color = colors[index]
		light.light_cull_mask = Materials.HOST_LAYER
		light.light_volumetric_fog_energy = 0.0
		light.light_indirect_energy = 0.0
		light.light_specular = 0.35 if index == 0 else 0.24
		light.light_size = 0.18 if index == 0 else 0.26
		light.spot_range = 1.0 if index == 3 else 2.2
		light.spot_angle = 26.0 if index == 3 else (35.0 if index == 0 else 46.0)
		light.spot_attenuation = 1.0
		light.spot_angle_attenuation = 1.4
		light.shadow_enabled = index == 0
		light.shadow_bias = 0.015
		light.shadow_normal_bias = 0.12
		add_child(light)
		_portrait_lights.append(light)


func _aim_portrait_lights() -> void:
	var face: Vector3
	var chest: Vector3
	if _foe == "warden":
		face = to_local(_warden_face.to_global(_warden_face.get_aabb().get_center() + Vector3(0, 0.03, 0)))
		chest = to_local(_warden_body.to_global(Vector3(0, 0.22, 0.35)))
	else:
		var rig: Dictionary = _models[_foe]
		var head: Node3D = rig["head"]
		var body: Node3D = rig["body"]
		face = to_local(head.to_global(Vector3(0, 0.035, 0.025)))
		chest = to_local(body.to_global(Vector3(0, 0.24, 0.25)))
	var positions: Array[Vector3] = [Vector3(-0.72, face.y + 0.32, -0.43),
			Vector3(0.76, 1.50, -0.35), Vector3(-0.63, 1.93, -1.85), Vector3(-0.86, 1.10, -0.34)]
	var targets: Array[Vector3] = [face, chest, chest + Vector3(0, 0.08, -0.10), Vector3(-0.57, 0.82, -0.72)]
	if _foe == "warden":
		positions[0] = Vector3(-0.90, face.y + 0.13, -0.66)
		positions[2] = Vector3(0.62, face.y + 0.38, -1.50)
		targets[0] = face + Vector3(-0.045, -0.025, 0)
		targets[2] = face + Vector3(0, 0.13, -0.10)
		targets[3] = to_local(_warden_hand.to_global(Vector3(-0.57, 0.82, -0.72)))
	for index in _portrait_lights.size():
		var light := _portrait_lights[index]
		light.visible = index != 3 or _foe == "warden"
		light.transform = Transform3D(Basis.IDENTITY, positions[index]).looking_at(targets[index], Vector3.UP)
		light.light_energy = [1.24 if _foe == "warden" else (0.86 if _foe == "cantor" else 0.94),
				0.48, 0.66 if _foe == "warden" else 0.45, 0.78 if _foe == "warden" else 0.0][index]
