extends Node3D

signal cue(action: String, point: Vector3)

const CardTable := preload("res://scripts/card_table.gd")
const PARCHMENT := preload("res://shaders/parchment.gdshader")
const CardMotion := preload("res://scripts/card_motion.gd")
const CardDeath := preload("res://scripts/card_death.gd")
const CardFace := preload("res://scripts/card_face.gd")
const BattleSigns := preload("res://scripts/battle_signs.gd")
const BURROW_SHADER := preload("res://shaders/worm_burrow.gdshader")
const SIZE := Vector2(CardMotion.HALF_WIDTH * 2.0, CardMotion.HALF_LENGTH * 2.0)
const GOLD := Color("#d6b568")
const BLOOD := Color("#b44942")
const LEGAL := Color("#87a99a")
const CHAPTER_EDGES: Array[Color] = [Color("#a58a58"), Color("#858375"), Color("#55412b")]
const LAYER_HEIGHT := 0.003
const HAND_STEP := 0.0032
const CARD_THICKNESS := CardMotion.THICKNESS
const CARRY_DURATION := 0.30
const CARRY_STAGGER := 0.19875
const DEAL_DURATION := 0.37
const DEAL_STAGGER := 0.2446875
const DRAW_DURATION := 0.53
const PLAY_DURATION := 0.505
const REPLACE_PLAY_DURATION := 0.4225
const DECK_DURATION := 0.4475
const DECK_RETRACT_DURATION := 0.515
const DECK_STAGGER := 0.115
const DECK_COLLECT_DELAY := 0.04625
const DEAL_START := 0.6125
const RIM_RESPONSE := 16.0

# A rotated card spans at most .23591 along the common fan X axis.
const FAN_GAP := 0.242
const FAN_OPEN := 0.45
const FAN_FRONT := 0.90
const FAN_RATE := 20.0
const FAN_PARKED := 0.713
enum Target { NONE, HAND, LANE, DECK, BELL, ENEMY, INTENT, BOOK, PARDON, THREAT }

class Flight:
	var start: Transform3D
	var time := 0.0
	var height := 0.20
	var duration := PLAY_DURATION
	var clearance := 0.0

class InspectionTransit:
	var card: MeshInstance3D
	var kind := Target.NONE
	var index := -1
	var progress := Vector2.ZERO
	var view: Transform3D
	var ceiling := -INF
	var returning := false

var table: CardTable
var chapter: int = 1
var _placement_homes: Dictionary[Node3D, Transform3D] = {}
var _placement_cards: Array[Node3D] = []
var _placement_stacks: Array[Transform3D] = []
var _placement_piles: Array[int] = []
var _placement_lifts: Array[float] = [3.0, 3.0]
var _placement_ceiling := 1.18
var _placement_clock := -1.0
var _collecting := false
var hand_cards: Array[MeshInstance3D] = []
var hand_homes: Array[Transform3D] = []
var hand_targets: Array[Area3D] = []
var hand_rest: Array[Transform3D] = []
var hand_focus: Array[Vector2] = []
var _hand_openings: Array[float] = []
var _hand_right_gaps: Array[float] = []
var _inspection: InspectionTransit
var lane_cards: Array[MeshInstance3D] = []
var lane_homes: Array[Transform3D] = []
var lane_frames: Array[Node3D] = []
var lane_frame_materials: Array[StandardMaterial3D] = []
var enemy_cards: Array[MeshInstance3D] = []
var intent_cards: Array[MeshInstance3D] = []
var enemy_homes: Array[Transform3D] = []
var intent_homes: Array[Transform3D] = []
var enemy_targets: Array[Area3D] = []
var intent_targets: Array[Area3D] = []
var deck_cards: Array[MeshInstance3D] = []
var deck_edges: Array[Node3D] = []
var deck_targets: Array[Area3D] = []
var retiring: Dictionary[MeshInstance3D, CardDeath] = {}
var flights: Dictionary[MeshInstance3D, Flight] = {}
var face_mesh: PlaneMesh
var edge_mesh: BoxMesh
var edge_material: StandardMaterial3D
var deck_refusal: Array[float] = [0.0, 0.0]
var strike: CardTable.Step
var strike_elapsed := 0.0
var striker: MeshInstance3D
var struck: MeshInstance3D
var clock := 0.0
var buried: Array[bool] = [false, false]
var shadows: Dictionary[MeshInstance3D, Decal] = {}
var shadow_texture: ImageTexture
var burrows: Dictionary[MeshInstance3D, MeshInstance3D] = {}
var burrow_mesh: PlaneMesh
var choir_ghost: MeshInstance3D
var hit_poses: Array[Transform3D] = []
var battle_signs: BattleSigns
var _threat_card: MeshInstance3D
var _threat_target: Area3D
var _threat_home := Transform3D.IDENTITY


func reset(model: CardTable) -> void:
	_reset_state(model)
	face_mesh = PlaneMesh.new()
	face_mesh.size = SIZE
	burrow_mesh = PlaneMesh.new()
	burrow_mesh.size = SIZE
	burrow_mesh.subdivide_width = 24
	burrow_mesh.subdivide_depth = 32
	edge_mesh = BoxMesh.new()
	edge_mesh.size = Vector3(SIZE.x, 0.0025, SIZE.y)
	edge_material = StandardMaterial3D.new()
	edge_material.albedo_color = CHAPTER_EDGES[clampi(chapter, 1, 3) - 1]
	edge_material.roughness = 0.94
	_prepare_lanes()
	_prepare_decks()
	for card_id in table.hand:
		_add_hand_card(card_id)
	_reflow_hand()
	for i in hand_cards.size():
		hand_cards[i].transform = hand_homes[i]
	choir_ghost = MeshInstance3D.new()
	choir_ghost.name = "ChoirInk"
	choir_ghost.mesh = face_mesh
	choir_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ghost_material := ShaderMaterial.new()
	ghost_material.shader = CardMotion.ghost_shader()
	choir_ghost.material_override = ghost_material
	choir_ghost.visible = false
	add_child(choir_ghost)
	battle_signs = BattleSigns.new()
	battle_signs.name = "BossThreatSigns"
	add_child(battle_signs)
	battle_signs.setup(Target.PARDON, table)
	battle_signs.present(table, false, 0.0)
	_sync_threat_card()
	sync_opposition()


func _reset_state(model: CardTable) -> void:
	finish_placement()
	_placement_clock = -1.0
	for child in get_children():
		remove_child(child)
		child.queue_free()
	table = model
	hand_cards.clear()
	hand_homes.clear()
	hand_targets.clear()
	hand_rest.clear()
	hand_focus.clear()
	_inspection = null
	lane_cards.clear()
	lane_cards.resize(CardTable.LANES)
	lane_homes.clear()
	lane_frames.clear()
	lane_frame_materials.clear()
	enemy_cards.clear()
	enemy_cards.resize(CardTable.LANES)
	intent_cards.clear()
	intent_cards.resize(CardTable.LANES)
	enemy_homes.clear()
	intent_homes.clear()
	enemy_targets.clear()
	intent_targets.clear()
	deck_cards.clear()
	deck_edges.clear()
	deck_targets.clear()
	retiring.clear()
	flights.clear()
	deck_refusal.assign([0.0, 0.0])
	strike = null
	striker = null
	struck = null
	strike_elapsed = 0.0
	clock = 0.0
	buried.assign([table.is_buried(false), table.is_buried(true)])
	shadows.clear()
	burrows.clear()
	if shadow_texture == null:
		shadow_texture = _make_shadow_texture()
	choir_ghost = null
	_threat_card = null
	_threat_target = null
	hit_poses.clear()


func _prepare_lanes() -> void:
	for lane in CardTable.LANES:
		var home := Transform3D(Basis.IDENTITY, Vector3((lane - 1.5) * 0.26, 0.779, 0.18))
		lane_homes.append(home)
		_target("CardTarget_Lane_%d" % lane, home, Target.LANE, lane)
		lane_frames.append(_frame(Vector3(home.origin.x, 0.777, home.origin.z)))
		if not table.lanes[lane].is_empty():
			var placed := _card(table.lanes[lane])
			lane_cards[lane] = placed
			placed.transform = home
			_ensure_shadow(placed)
		var enemy_home := Transform3D(Basis.IDENTITY, Vector3(home.origin.x, 0.781, -0.18))
		var intent_home := Transform3D(Basis(Vector3.RIGHT, 0.22).scaled(Vector3.ONE * 0.84),
				Vector3(home.origin.x, 0.82, -0.49))
		enemy_homes.append(enemy_home)
		intent_homes.append(intent_home)
		enemy_targets.append(_target("CardTarget_Enemy_%d" % lane, enemy_home, Target.ENEMY, lane))
		intent_targets.append(_target("CardTarget_Intent_%d" % lane, intent_home, Target.INTENT, lane))


func _prepare_decks() -> void:
	for deck in [CardTable.MAIN, CardTable.SOULS]:
		var stack := Node3D.new()
		stack.name = "DeckEdges_%d" % deck
		add_child(stack)
		deck_edges.append(stack)
		var card := _face("Deck_%d" % deck, _back(deck), true)
		(card.material_override as ShaderMaterial).set_shader_parameter("readiness", 0.0)
		deck_cards.append(card)
		deck_targets.append(_target("CardTarget_Deck_%d" % deck,
				Transform3D(Basis.IDENTITY, _deck_position(deck)), Target.DECK, deck))
	_refresh_decks()


func begin_placement(camera: Camera3D, collecting: bool = false,
		destination_camera: Transform3D = Transform3D.IDENTITY, destination_fov: float = 55.0) -> void:
	finish_placement()
	_placement_clock = -1.0
	_collecting = collecting
	for group: Array in [deck_cards, deck_edges]:
		for node: Node3D in group:
			_placement_homes[node] = node.transform
	for group: Array in [hand_cards, lane_cards, enemy_cards, intent_cards, [_threat_card]]:
		for node: Node3D in group:
			if is_instance_valid(node):
				_placement_cards.append(node)
				_placement_homes[node] = node.transform
	if collecting:
		# Peel the highest fan planes first, including a card left raised by hover.
		var normal := Basis(Vector3.RIGHT, 0.47).y
		_placement_cards.sort_custom(func(a: Node3D, b: Node3D) -> bool:
			return a.position.dot(normal) > b.position.dot(normal))
	var counts: Array[int] = [0, 0]
	for node in _placement_cards:
		var pile := CardTable.SOULS if CardTable.is_sacrifice(String(node.get_meta("card_id", ""))) else CardTable.MAIN
		_placement_piles.append(pile)
		counts[pile] += 1
	var levels: Array[int] = [0, 0]
	# Clear the actual card packets, not the balance's crown in a different lane.
	_placement_ceiling = 1.18
	for i in _placement_cards.size():
		var node := _placement_cards[i] as MeshInstance3D
		var pile := _placement_piles[i]
		var level := levels[pile] + 1 if collecting else counts[pile] - levels[pile]
		levels[pile] += 1
		var top := _placement_homes[deck_cards[pile]].origin
		var basis := Basis.IDENTITY.scaled(node.basis.get_scale())
		_placement_stacks.append(Transform3D(basis, top + Vector3.UP * (0.004 + level * HAND_STEP)))
		var home := _placement_homes[node]
		_placement_ceiling = maxf(_placement_ceiling,
				maxf(home.origin.y + CardMotion.support(home, Vector3.UP),
				top.y + counts[pile] * HAND_STEP) + 0.08)
	for pile in 2:
		var bounds := _placement_homes[deck_edges[pile]] * visual_bounds(deck_edges[pile])
		bounds = bounds.merge(_placement_homes[deck_cards[pile]] * deck_cards[pile].get_aabb())
		for i in _placement_cards.size():
			if _placement_piles[i] == pile:
				bounds = bounds.merge(_placement_stacks[i] * (_placement_cards[i] as MeshInstance3D).get_aabb())
		_placement_lifts[pile] = overhead_lift(global_transform * bounds, camera.global_transform, camera.fov)
		if destination_camera != Transform3D.IDENTITY:
			_placement_lifts[pile] = maxf(_placement_lifts[pile],
					overhead_lift(global_transform * bounds, destination_camera, destination_fov))


func cards_duration() -> float:
	return 0.0 if _placement_cards.is_empty() else _carry_duration() \
			+ _carry_stagger() * (_placement_cards.size() - 1)


func _carry_duration() -> float:
	return CARRY_DURATION if _collecting else DEAL_DURATION


func _carry_stagger() -> float:
	return CARRY_STAGGER if _collecting else DEAL_STAGGER


func animate_placement(time: float) -> void:
	# All targets remain at their authored positions. Only the physical packet moves.
	var offsets: Array[Vector3] = []
	for pile in 2:
		var start := cards_duration() + DECK_COLLECT_DELAY + pile * DECK_STAGGER \
				if _collecting else (1 - pile) * DECK_STAGGER
		var duration := DECK_RETRACT_DURATION if _collecting else DECK_DURATION
		var phase := clampf((time - start) / duration, 0.0, 1.0)
		var away := weighted(phase if _collecting else 1.0 - phase)
		var offset := Vector3(0, _placement_lifts[pile] * away,
				(-0.035 if pile == 0 else 0.035) * sin(PI * away))
		offsets.append(offset)
		for node: Node3D in [deck_cards[pile], deck_edges[pile]]:
			var home := _placement_homes[node]
			home.origin += offset
			node.transform = home
		var packet_visible := deck_cards[pile].visible or deck_edges[pile].get_child_count() > 0 \
				or _placement_piles.has(pile)
		if packet_visible and _placement_clock <= start and time > start and _collecting:
			cue.emit("deck_lift", deck_cards[pile].global_position)
		if packet_visible and _placement_clock < start + DECK_DURATION \
				and time >= start + DECK_DURATION and not _collecting:
			cue.emit("deck_land", deck_cards[pile].global_position)
	for i in _placement_cards.size():
		var node := _placement_cards[i] as MeshInstance3D
		var home := _placement_homes[node]
		var stack := _placement_stacks[i]
		stack.origin += offsets[_placement_piles[i]]
		var start := i * _carry_stagger() + (0.0 if _collecting else DEAL_START)
		var duration := _carry_duration()
		var phase := clampf((time - start) / duration, 0.0, 1.0)
		node.transform = carry_pose(home if _collecting else stack,
				stack if _collecting else home, phase, _placement_ceiling)
		if _placement_clock <= start and time > start:
			cue.emit("card_lift", node.global_position)
		if _placement_clock < start + duration and time >= start + duration:
			cue.emit("card_stack" if _collecting else "card_land", node.global_position)
		if burrows.has(node):
			# Carry the existing raised ink/rift with its owner; never cut it off in place.
			var rift: MeshInstance3D = burrows[node]
			rift.transform = node.transform
			rift.position += node.basis.y * 0.004
	_animate_shadows(1.0)
	for card: MeshInstance3D in shadows:
		var shadow: Decal = shadows[card]
		var color := shadow.modulate
		color.a *= 1.0 - smoothstep(0.10, 0.60, card.position.y - CardMotion.TABLE_Y)
		shadow.modulate = color
	_placement_clock = time


func finish_placement() -> void:
	_placement_homes.clear()
	_placement_cards.clear()
	_placement_stacks.clear()
	_placement_piles.clear()


static func weighted(value: float) -> float:
	var t := clampf(value, 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


static func overhead_lift(bounds: AABB, camera_pose: Transform3D, fov: float) -> float:
	# Every corner must clear the top frustum plane, not just the object's origin.
	var normal := camera_pose.basis.y + camera_pose.basis.z * tan(deg_to_rad(fov) * 0.5)
	var lift := 0.0
	for i in 8:
		lift = maxf(lift, (0.12 - normal.dot(bounds.get_endpoint(i) - camera_pose.origin)) / normal.y)
	return maxf(0.85, lift)


static func visual_bounds(root: Node3D) -> AABB:
	var bounds := AABB()
	if root is MeshInstance3D or root is MultiMeshInstance3D:
		bounds = (root as VisualInstance3D).get_aabb()
	for child in root.get_children():
		if child is Node3D and child.visible:
			var part: AABB = child.transform * visual_bounds(child)
			if part.size != Vector3.ZERO:
				bounds = part if bounds.size == Vector3.ZERO else bounds.merge(part)
	return bounds


static func carry_pose(source: Transform3D, destination: Transform3D, phase: float,
		ceiling: float) -> Transform3D:
	var rise := weighted(phase / 0.30)
	var across := weighted((phase - 0.32) / 0.36)
	var turn := weighted((phase - 0.30) / 0.48)
	var settle := weighted((phase - 0.80) / 0.20)
	var pose := source.interpolate_with(destination, turn)
	pose.origin = source.origin.lerp(destination.origin, across)
	var cruise := maxf(ceiling, maxf(source.origin.y, destination.origin.y) + 0.08)
	pose.origin.y = lerpf(lerpf(source.origin.y, cruise, rise)
			+ sin(PI * across) * 0.025, destination.origin.y, settle)
	var airborne := minf(rise, 1.0 - settle)
	var safe_from := _carry_waypoint(source.origin)
	var safe_to := _carry_waypoint(destination.origin)
	var clearance := safe_from.lerp(safe_to, across)
	var lift_inset := weighted(airborne / 0.35)
	pose.origin.x = lerpf(pose.origin.x, clearance.x, lift_inset)
	pose.origin.z = lerpf(pose.origin.z, clearance.z, lift_inset)
	# Interpolate fixed raised waypoints, rather than clipping a moving pose:
	# the horizontal gesture keeps its continuous acceleration at the frame edge.
	var from_limit := lerpf(0.57, 0.35, smoothstep(0.35, 0.65, safe_from.z))
	var to_limit := lerpf(0.57, 0.35, smoothstep(0.35, 0.65, safe_to.z))
	var inside := lerpf(clampf(safe_from.x, -from_limit, from_limit),
			clampf(safe_to.x, -to_limit, to_limit), across)
	pose.origin.x = lerpf(pose.origin.x, inside, weighted((airborne - 0.45) / 0.55))
	return CardMotion.above_board(pose)


static func _carry_waypoint(point: Vector3) -> Vector3:
	# Pull a raised hand card inside the bottom edge; leave its resting target.
	point.z -= 0.045 * smoothstep(0.50, 0.75, point.z)
	if point.z < 0.35:
		# The altar pan's outer lip reaches x=-0.482; lift inside that lip.
		point.x = maxf(point.x, -0.36)
	return point


func drawn(deck: int) -> void:
	var card := _add_hand_card(table.hand.back())
	card.transform = Transform3D(Basis(Vector3.RIGHT, PI),
			_deck_position(deck) + Vector3(0.0, LAYER_HEIGHT * (table.remaining(deck) + 1) + 0.01, 0.0))
	_fly(card, 0.24, DRAW_DURATION)
	_reflow_hand()
	_refresh_decks()


func played(hand_index: int, lane: int, offerings: Array[int]) -> void:
	for victim in offerings:
		var card := lane_cards[victim]
		_retire(card, true)
		lane_cards[victim] = null
	var placed := hand_cards[hand_index]
	hand_cards.remove_at(hand_index)
	hand_rest.remove_at(hand_index)
	hand_focus.remove_at(hand_index)
	var old_target := hand_targets[hand_index]
	hand_targets.remove_at(hand_index)
	remove_child(old_target)
	old_target.queue_free()
	lane_cards[lane] = placed
	_ensure_shadow(placed)
	if lane in offerings:
		_fly(placed, 0.16, REPLACE_PLAY_DURATION)
		flights[placed].time = -0.20 / flights[placed].duration
	else:
		_fly(placed, 0.16)
	_reflow_hand()
	refresh_stats()


func pardoned(lane: int) -> void:
	var card := lane_cards[lane]
	lane_cards[lane] = null
	if card != null:
		_retire(card, true)
	refresh_stats()


func inspection_rule(kind: int, index: int) -> String:
	var targets: Array = table.threat.get("lanes", [])
	var sources: Array = table.threat.get("sources", [])
	var related := false
	match table.threat.get("kind", ""):
		"sentence":
			related = kind == Target.LANE and index in targets and table.lanes[index] == table.threat.get("card", "")
		"return":
			related = kind == Target.THREAT and index in targets
		"hunt":
			related = (kind == Target.ENEMY and index in sources) or (kind == Target.LANE and index in targets)
	return String(table.threat.get("text", "")) if related else ""


func phase_reset() -> void:
	battle_signs.phase_reset()


func inspection_description(kind: int, index: int) -> String:
	var id := inspected_id(kind, index)
	return CardTable.ability(id) if not id.is_empty() else ""


func animate(delta: float, selected: int, offerings: Array[int], hover_kind: int,
		hover_index: int, inspect_kind: int, inspect_index: int, camera: Camera3D,
		pardoning: bool = false) -> void:
	battle_signs.present(table, pardoning, delta)
	_sync_threat_card()
	var inspected := _inspection_mesh(inspect_kind, inspect_index)
	if inspected != null and (_inspection == null or _inspection.card != inspected):
		_inspection = InspectionTransit.new()
		_inspection.card = inspected
		_inspection.kind = inspect_kind
		_inspection.index = inspect_index
	elif inspected == null and _inspection != null and not _inspection.returning:
		return_inspection()
	if _inspection != null and not _inspection.returning:
		_inspection.view = _inspection_home(camera)
	clock += delta
	_update_hit_poses()
	var rim_weight := 1.0 - exp(-delta * RIM_RESPONSE)
	var focus := hover_index if hover_kind == Target.HAND else selected
	var strength := 1.0 if hover_kind == Target.HAND else FAN_PARKED
	if _inspection != null and _inspection.kind == Target.HAND:
		focus = _inspection.index
		strength = 1.0
	_animate_hand(delta, focus, strength)
	for i in hand_cards.size():
		var attention := 0.0
		if inspect_kind == Target.NONE:
			if selected == i:
				attention = 1.0
			elif hover_kind == Target.HAND and hover_index == i:
				attention = 0.15
		_mark(hand_cards[i], attention, GOLD, rim_weight)
		_animate_engraving(hand_cards[i], delta)
	_animate_player_lanes(delta, selected, offerings, hover_kind, hover_index, rim_weight, pardoning)
	_animate_decks(delta, hover_kind, hover_index, rim_weight)
	_animate_opposition(delta, hover_kind, hover_index, rim_weight)
	if _threat_card != null:
		_animate_board(_threat_card, _threat_home, delta, true, true)
		_mark(_threat_card, 0.65 if hover_kind == Target.THREAT else 0.2, GOLD, rim_weight)
	if not retiring.is_empty():
		for key in retiring.keys():
			var card: MeshInstance3D = key
			if retiring[card].animate(delta):
				_dispose_card(card)
	_animate_shadows(delta)
	_animate_choir()


func _animate_player_lanes(delta: float, selected: int, offerings: Array[int],
		hover_kind: int, hover_index: int, rim_weight: float, pardoning: bool) -> void:
	for lane in CardTable.LANES:
		var legal := selected >= 0 and table.can_play(selected, lane, offerings)
		var card := lane_cards[lane]
		var hovered := hover_kind == Target.LANE and hover_index == lane and (legal or card != null)
		var offered := lane in offerings
		var preview := hovered and card != null and not offered \
				and selected >= 0 and offerings.size() < table.cost(table.hand[selected])
		var color := BLOOD if offered or preview else (GOLD if hovered else LEGAL)
		var frame_attention := 1.0 if offered or legal else 0.0
		if lane in table.threat.get("lanes", []) and table.threat.get("kind") in ["hunt", "sentence"]:
			color = BLOOD if table.threat.kind == "sentence" else LEGAL
			frame_attention = maxf(frame_attention, 0.55)
		elif pardoning and card != null:
			color = GOLD
			frame_attention = 0.85 if hovered else 0.4
		if hovered and not offered:
			frame_attention = 0.55 if preview else 0.8
		_mark_frame(lane, frame_attention, color, rim_weight)
		if card == null:
			continue
		var home := lane_homes[lane]
		_animate_board(card, home, delta, false, false)
		_mark(card, frame_attention, color, rim_weight)


func _animate_decks(delta: float, hover_kind: int, hover_index: int, rim_weight: float) -> void:
	for deck in deck_cards.size():
		var available := table.needs_draw and not table.resolving and strike == null and table.result == 0 \
				and table.remaining(deck) > 0
		var hovered := hover_kind == Target.DECK and hover_index == deck
		deck_refusal[deck] = maxf(0.0, deck_refusal[deck] - delta)
		var attention := (0.9 if hovered else 0.45) if available else (0.2 if hovered else 0.0)
		if deck_refusal[deck] > 0.0:
			attention = 0.7
		_mark(deck_cards[deck], attention, GOLD if available else BLOOD, rim_weight)
		var material := deck_cards[deck].material_override as ShaderMaterial
		var current: float = material.get_shader_parameter("readiness")
		var readiness := lerpf(current, 1.0 if available else 0.0, rim_weight)
		if readiness != current:
			material.set_shader_parameter("readiness", readiness)


func _animate_opposition(delta: float, hover_kind: int, hover_index: int, rim_weight: float) -> void:
	for lane in CardTable.LANES:
		for kind in [Target.ENEMY, Target.INTENT]:
			var card: MeshInstance3D = enemy_cards[lane] if kind == Target.ENEMY else intent_cards[lane]
			if card == null:
				continue
			var home: Transform3D = enemy_homes[lane] if kind == Target.ENEMY else intent_homes[lane]
			_animate_board(card, home, delta, true, kind == Target.INTENT)
			var hovered: bool = hover_kind == kind and hover_index == lane
			var threatened: bool = kind == Target.ENEMY and table.threat.get("kind") in ["hunt", "return"] \
					and (lane in table.threat.get("lanes", []) or lane in table.threat.get("sources", []))
			_mark(card, 0.8 if hovered else (0.55 if threatened else (0.12 if kind == Target.INTENT else 0.0)),
					GOLD if hovered else LEGAL, rim_weight)


func _animate_hand(delta: float, focus: int, strength: float) -> void:
	var count := hand_cards.size()
	var tilt := Basis(Vector3.RIGHT, 0.47)
	var rest_weight := 1.0 - exp(-13.0 * delta)
	var total_open := 0.0
	var total_right := 0.0
	for i in count:
		hand_rest[i] = hand_rest[i].interpolate_with(hand_homes[i], rest_weight)
		var target := strength if i == focus else 0.0
		hand_focus[i] = _two_pole(hand_focus[i], target, delta)
		var opening := smoothstep(0.0, FAN_OPEN, hand_focus[i].y)
		_hand_openings[i] = opening
		total_open += opening
	for i in count:
		var gap := 0.0
		if i + 1 < count:
			var spacing := (tilt.transposed() * (hand_rest[i + 1].origin - hand_rest[i].origin)).x
			gap = maxf(0.0, FAN_GAP - spacing)
		_hand_right_gaps[i] = gap
		total_right += gap * _hand_openings[i]
	var prefix_open := 0.0
	var prefix_right := 0.0
	for i in count:
		var progress := clampf(hand_focus[i].y, 0.0, 1.0)
		var lift := smoothstep(FAN_OPEN, FAN_FRONT, progress)
		var opening := _hand_openings[i]
		var shift := prefix_right - 0.018 * (total_open - prefix_open - opening) - total_right * 0.2
		var home := hand_rest[i]
		# Depth only changes after the right gap is wider than both rotated cards.
		# The same curve restores the layer before its gap is allowed to close.
		home.origin += tilt * Vector3(shift, 0.12 * lift,
				0.014 * lift + 0.006 * sin(PI * progress))
		var card := hand_cards[i]
		if _inspection != null and _inspection.card == card:
			var ready := progress >= FAN_OPEN
			_animate_inspection(card, home, tilt.y, delta, ready)
		elif flights.has(card):
			_animate_card(card, home, delta)
		else:
			# Do not lerp this pose again: gaps and depth share one geometric phase.
			card.transform = home
		prefix_open += opening
		prefix_right += _hand_right_gaps[i] * opening


func _inspection_mesh(kind: int, index: int) -> MeshInstance3D:
	if kind == Target.THREAT:
		return _threat_card
	var cards: Array[MeshInstance3D]
	match kind:
		Target.HAND:
			cards = hand_cards
		Target.LANE:
			cards = lane_cards
		Target.ENEMY:
			cards = enemy_cards
		Target.INTENT:
			cards = intent_cards
		_:
			return null
	return cards[index] if index >= 0 and index < cards.size() else null


func inspected_id(kind: int, index: int) -> String:
	var card := _inspection_mesh(kind, index)
	if card == null or flights.has(card):
		return ""
	return String(card.get_meta("card_id"))


func return_inspection() -> void:
	# Called synchronously by right-click, before another input event can arrive.
	if _inspection != null:
		_inspection.returning = true


func busy() -> bool:
	return not flights.is_empty() or (_inspection != null and _inspection.returning)


func refuse_draw(deck: int) -> void:
	deck_refusal[deck] = 0.22


func sync_opposition(animate_entries: bool = false) -> void:
	for lane in CardTable.LANES:
		for kind in [Target.ENEMY, Target.INTENT]:
			var cards := enemy_cards if kind == Target.ENEMY else intent_cards
			var ids: Array[String] = table.enemies if kind == Target.ENEMY else table.intents
			var homes := enemy_homes if kind == Target.ENEMY else intent_homes
			var targets := enemy_targets if kind == Target.ENEMY else intent_targets
			var card: MeshInstance3D = cards[lane]
			if ids[lane].is_empty():
				if card != null:
					flights.erase(card)
					_dispose_card(card)
					cards[lane] = null
			elif card == null:
				card = _card(ids[lane])
				cards[lane] = card
				_ensure_shadow(card)
				card.transform = homes[lane]
				if kind == Target.INTENT:
					(card.material_override as ShaderMaterial).set_shader_parameter("readiness", 0.72)
				if animate_entries:
					card.position.z -= 0.16
					_fly(card, 0.04)
			elif String(card.get_meta("card_id")) != ids[lane]:
				_set_identity(card, ids[lane])
			targets[lane].collision_layer = 0 if ids[lane].is_empty() else 2
	refresh_stats()


func refresh_stats() -> void:
	for lane in CardTable.LANES:
		if lane_cards[lane] != null and not table.lanes[lane].is_empty():
			_set_stats(lane_cards[lane], table.lanes[lane], table.health[lane], table.attack_at(false, lane))
		if enemy_cards[lane] != null and not table.enemies[lane].is_empty():
			_set_stats(enemy_cards[lane], table.enemies[lane], table.enemy_health[lane], table.attack_at(true, lane))


func begin_step(step: CardTable.Step) -> void:
	strike = step
	strike_elapsed = 0.0
	if step.kind == "hit":
		striker = enemy_cards[step.lane] if step.enemy else lane_cards[step.lane]
		struck = null if step.direct else (lane_cards[step.target_lane] if step.enemy else enemy_cards[step.target_lane])
		if CardTable.has_seal(step.card_id, "dead_choir"):
			choir_ghost.visible = true
			(choir_ghost.material_override as ShaderMaterial).set_shader_parameter("illustration",
					(striker.material_override as ShaderMaterial).get_shader_parameter("illustration"))
	elif step.kind == "arrive":
		var card := intent_cards[step.lane]
		var from_intent := card != null and table.intents[step.lane].is_empty()
		if not from_intent:
			# The Last Bell returns a casualty directly, without stealing the
			# normal next-turn intent or inventing a second model-side arrival.
			if _threat_card != null:
				card = _threat_card
				_threat_card = null
				remove_child(_threat_target)
				_threat_target.queue_free()
				_threat_target = null
			else:
				card = _card(step.card_id)
				card.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.48),
						Vector3((step.lane - 1.5) * 0.26, 0.786, -0.705))
			_ensure_shadow(card)
		else:
			intent_cards[step.lane] = null
		enemy_cards[step.lane] = card
		intent_targets[step.lane].collision_layer = 2 if intent_cards[step.lane] != null else 0
		enemy_targets[step.lane].collision_layer = 2
		(card.material_override as ShaderMaterial).set_shader_parameter("readiness", 1.0)
		_fly(card, 0.06, CardMotion.ARRIVAL_FLIGHT, 0.87 if not from_intent else 0.0)
		refresh_stats()
	elif step.kind == "move":
		var row := enemy_cards if step.enemy else lane_cards
		var card: MeshInstance3D = row[step.lane]
		striker = card
		row[step.lane] = null
		row[step.target_lane] = card
		if step.enemy:
			enemy_targets[step.lane].collision_layer = 0
			enemy_targets[step.target_lane].collision_layer = 2
		_fly(card, 0.006 if CardTable.has_seal(step.card_id, "stone_guardian") else 0.055,
				CardMotion.duration(step), maxf(CardMotion.TABLE_Y,
				_move_clearance(step)))
	elif step.kind in ["dive", "rise"]:
		buried[1 if step.enemy else 0] = step.kind == "dive"
	elif step.kind == "evolve":
		striker = enemy_cards[step.lane] if step.enemy else lane_cards[step.lane]
	elif step.kind == "sentence":
		struck = lane_cards[step.lane]
	elif step.kind == "done":
		buried.assign([false, false])


func _sync_threat_card() -> void:
	var id: String = table.threat.get("card", "") if table.threat.get("kind", "") == "return" else ""
	if _threat_card != null and String(_threat_card.get_meta("card_id")) == id:
		return
	if _threat_card != null:
		_dispose_card(_threat_card)
		_threat_card = null
		remove_child(_threat_target)
		_threat_target.queue_free()
		_threat_target = null
	if id.is_empty():
		return
	var lane: int = table.threat.lanes[0]
	# Keep the promised casualty beside the queue: a normal intent can stand
	# on its announced lane without covering the card or intercepting its ray.
	_threat_home = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.48),
			Vector3(0.65, 0.786, -0.49))
	_threat_card = _card(id)
	_threat_card.name = "LastBellPromisedCasualty"
	_threat_card.transform = _threat_home
	_set_stats(_threat_card, id, 1, table.base_attack(id))
	_threat_target = _target("CardTarget_LastBell", _threat_home, Target.THREAT, lane)


func impact_step(step: CardTable.Step) -> void:
	if step.kind == "sentence":
		lane_cards[step.lane] = null
		if is_instance_valid(struck):
			_retire(struck)
		refresh_stats()
		return
	if step.kind == "evolve":
		_set_identity(striker, step.card_id)
		refresh_stats()
		return
	if step.kind == "move":
		refresh_stats()
		return
	if step.kind != "hit":
		return
	# impact_step precedes animate(delta); sample this frame, including an airborne monk.
	var frame_delta := get_process_delta_time()
	strike_elapsed = maxf(CardMotion.impact_at(step), strike_elapsed + frame_delta)
	_update_hit_poses(frame_delta)
	if is_instance_valid(striker):
		striker.transform = hit_poses[0]
		(striker.material_override as ShaderMaterial).set_shader_parameter("life_clock", clock + frame_delta)
	if is_instance_valid(struck):
		struck.transform = hit_poses[1]
		(struck.material_override as ShaderMaterial).set_shader_parameter("life_clock", clock + frame_delta)
	if step.killed:
		if step.enemy:
			lane_cards[step.target_lane] = null
		else:
			enemy_cards[step.target_lane] = null
			enemy_targets[step.target_lane].collision_layer = 0
		_retire(struck)
	if step.attacker_killed:
		if step.enemy:
			enemy_cards[step.lane] = null
			enemy_targets[step.lane].collision_layer = 0
		else:
			lane_cards[step.lane] = null
		_retire(striker)
	refresh_stats()


func finish_step() -> void:
	if is_instance_valid(struck):
		(struck.material_override as ShaderMaterial).set_shader_parameter("hurt", 0.0)
	if is_instance_valid(striker) and not retiring.has(striker):
		(striker.material_override as ShaderMaterial).set_shader_parameter("hurt", 0.0)
	strike = null
	striker = null
	struck = null
	hit_poses.clear()
	choir_ghost.visible = false
	refresh_stats()


func _set_stats(card: MeshInstance3D, id: String, health: int, attack: int) -> void:
	var stats := Vector2i(attack, health)
	var previous: Vector2i = card.get_meta("shown_stats", Vector2i(-1, -1))
	if previous == stats:
		return
	card.set_meta("shown_stats", stats)
	var material := card.material_override as ShaderMaterial
	var base_health := table.base_health(id)
	var base_attack := table.base_attack(id)
	var changed_health := health != base_health
	var changed_attack := attack != base_attack
	material.set_shader_parameter("use_health_digit", changed_health)
	material.set_shader_parameter("use_attack_digit", changed_attack)
	if changed_health and previous.y != health:
		material.set_shader_parameter("health_digit", CardFace.stat_plate(health))
	if changed_attack and previous.x != attack:
		material.set_shader_parameter("attack_digit", CardFace.stat_plate(attack))
	material.set_shader_parameter("wounded", 1.0 if health < base_health else 0.0)
	material.set_shader_parameter("attack_shift", float(attack - base_attack))
	if previous.y >= 0 and health > previous.y:
		material.set_shader_parameter("healing", 1.0)
	if CardTable.has_seal(id, "carrion_crow") and previous.x >= 0 and attack > previous.x:
		material.set_shader_parameter("feeding", 1.0)
	card.set_meta("chalice_target", float(health) / maxf(1.0, base_health))
	material.set_shader_parameter("ritual", 1.0 if CardTable.has_seal(id, "bell_ringer") and attack > base_attack else 0.0)


func _set_identity(card: MeshInstance3D, id: String) -> void:
	card.set_meta("card_id", id)
	card.set_meta("shown_stats", Vector2i(-1, -1))
	var material := card.material_override as ShaderMaterial
	material.set_shader_parameter("illustration", CardFace.texture(id))
	material.set_shader_parameter("life_kind", CardMotion.kind(id))
	material.set_shader_parameter("life_phase", float(card.get_instance_id() % 97) * 0.157)
	for parameter in ["life_clock", "action", "healing", "feeding", "ritual", "cocoon", "attack_shift"]:
		material.set_shader_parameter(parameter, 0.0)
	material.set_shader_parameter("chalice", 1.0)
	card.set_meta("chalice_target", 1.0)
	_set_stats(card, id, table.base_health(id), table.base_attack(id))


func _animate_engraving(card: MeshInstance3D, delta: float) -> void:
	var material := card.material_override as ShaderMaterial
	material.set_shader_parameter("life_clock", clock)
	var fill: float = material.get_shader_parameter("chalice")
	var target: float = card.get_meta("chalice_target", 1.0)
	if fill != target:
		var chalice := lerpf(fill, target, 1.0 - exp(-delta * 5.0))
		if chalice != fill:
			material.set_shader_parameter("chalice", chalice)
	for parameter in ["healing", "feeding"]:
		var amount: float = material.get_shader_parameter(parameter)
		if amount != 0.0:
			var faded := amount * exp(-delta * 4.0)
			if faded != amount:
				material.set_shader_parameter(parameter, faded)


func _target_home() -> Vector3:
	var point: Vector3 = lane_homes[strike.target_lane].origin if strike.enemy \
			else enemy_homes[strike.target_lane].origin
	if strike.direct:
		point.z += 0.14 if strike.enemy else -0.14
	return point


func _combat_home(card: MeshInstance3D, home: Transform3D, enemy: bool, sample_clock: float) -> Transform3D:
	if not is_instance_valid(card):
		return home
	var id: String = card.get_meta("card_id")
	var material := card.material_override as ShaderMaterial
	var phase: float = material.get_shader_parameter("life_phase")
	return CardMotion.idle(home, id, sample_clock, phase,
			CardTable.has_seal(id, "grave_worm") and buried[1 if enemy else 0])


func _update_hit_poses(frame_delta: float = 0.0) -> void:
	if strike == null or strike.kind != "hit":
		return
	var home: Transform3D = enemy_homes[strike.lane] if strike.enemy else lane_homes[strike.lane]
	var target: Transform3D = lane_homes[strike.target_lane] if strike.enemy else enemy_homes[strike.target_lane]
	home = _combat_home(striker, home, strike.enemy, clock + frame_delta)
	if strike.direct:
		target.origin = _target_home()
	else:
		target = _combat_home(struck, target, not strike.enemy, clock + frame_delta)
	hit_poses = CardMotion.hit_poses(home, target, strike, strike_elapsed)


func _move_clearance(step: CardTable.Step) -> float:
	var cards := enemy_cards if step.enemy else lane_cards
	var homes := enemy_homes if step.enemy else lane_homes
	var ceiling := 0.0
	for lane in range(mini(step.lane, step.target_lane) + 1, maxi(step.lane, step.target_lane)):
		var card: MeshInstance3D = cards[lane]
		if card != null:
			var top := CardMotion.idle_ceiling(homes[lane], card.get_meta("card_id"))
			if burrows.has(card) and burrows[card].visible:
				top = maxf(top, burrows[card].position.y + 0.021)
			ceiling = maxf(ceiling, top)
	return ceiling


func _animate_board(card: MeshInstance3D, home: Transform3D, delta: float,
		enemy: bool, intent: bool) -> void:
	var id: String = card.get_meta("card_id")
	var material := card.material_override as ShaderMaterial
	var phase: float = material.get_shader_parameter("life_phase")
	var submerged := not intent and CardTable.has_seal(id, "grave_worm") and buried[1 if enemy else 0]
	var inspected := _inspection != null and _inspection.card == card
	card.set_meta("buried", submerged)
	var pose := home if intent else CardMotion.idle(home, id, clock, phase, submerged)
	if inspected and flights.has(card) and flights[card].time < 0.0:
		flights.erase(card)
	material.set_shader_parameter("hurt", 0.0)
	material.set_shader_parameter("cocoon", 0.0)
	material.set_shader_parameter("action", 0.0)
	if inspected:
		_animate_inspection(card, pose, Vector3.UP, delta, true)
	elif strike != null and strike.kind == "hit" and card == striker:
		card.transform = hit_poses[0]
		material.set_shader_parameter("action", CardMotion.envelope(strike, strike_elapsed))
		if strike.retaliation > 0 and strike_elapsed >= CardMotion.impact_at(strike):
			material.set_shader_parameter("hurt",
					sin(PI * clampf((strike_elapsed - CardMotion.impact_at(strike)) / 0.28, 0.0, 1.0)))
	elif strike != null and strike.kind == "hit" and card == struck:
		card.transform = hit_poses[1]
		if strike_elapsed >= CardMotion.impact_at(strike):
			material.set_shader_parameter("hurt",
					sin(PI * clampf((strike_elapsed - CardMotion.impact_at(strike)) / 0.28, 0.0, 1.0)))
	elif strike != null and strike.kind == "evolve" and card == striker:
		_animate_card(card, CardMotion.evolve(pose, strike_elapsed), delta)
		material.set_shader_parameter("cocoon", sin(PI * clampf(strike_elapsed / 0.92, 0.0, 1.0)))
	else:
		_animate_card(card, pose, delta)
		if strike != null and strike.kind == "move" and card == striker:
			material.set_shader_parameter("action", sin(PI * clampf(strike_elapsed / CardMotion.duration(strike), 0.0, 1.0)))
	var waiting := flights.has(card) and flights[card].time < 0.0
	if not inspected and not intent and not waiting:
		card.transform = CardMotion.above_board(card.transform)
	if CardTable.has_seal(id, "grave_worm") and not intent:
		var amount := 0.0 if inspected or flights.has(card) else (
				CardMotion.burrow_amount(submerged, strike, strike_elapsed, enemy))
		_animate_burrow(card, home, amount)
	_animate_engraving(card, delta)


func _animate_burrow(card: MeshInstance3D, home: Transform3D, amount: float) -> void:
	var material := card.material_override as ShaderMaterial
	material.set_shader_parameter("burrow", amount)
	for child in card.get_children():
		if child is MeshInstance3D:
			child.visible = amount <= 0.001
	if not burrows.has(card):
		var rift := MeshInstance3D.new()
		rift.name = "WormRift"
		rift.mesh = burrow_mesh
		rift.layers = 2
		rift.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rift.custom_aabb = AABB(Vector3(-0.1, 0, -0.145), Vector3(0.2, 0.04, 0.29))
		var ink := ShaderMaterial.new()
		ink.shader = BURROW_SHADER
		ink.set_shader_parameter("illustration", material.get_shader_parameter("illustration"))
		ink.set_shader_parameter("phase", material.get_shader_parameter("life_phase"))
		rift.material_override = ink
		add_child(rift)
		burrows[card] = rift
	var effect := burrows[card]
	effect.visible = amount > 0.001
	effect.transform = home
	effect.position.y = maxf(home.origin.y, CardMotion.TABLE_Y) + 0.003
	var effect_material := effect.material_override as ShaderMaterial
	effect_material.set_shader_parameter("burrow", amount)
	effect_material.set_shader_parameter("clock", clock)


func _stop_burrow(card: MeshInstance3D) -> void:
	if not burrows.has(card):
		return
	burrows[card].hide()
	(card.material_override as ShaderMaterial).set_shader_parameter("burrow", 0.0)
	for child in card.get_children():
		if child is MeshInstance3D:
			child.show()


func _retire(card: MeshInstance3D, sacrifice: bool = false) -> void:
	_stop_burrow(card)
	flights.erase(card)
	if not retiring.has(card):
		var death := CardDeath.new()
		death.name = "CardRupture"
		add_child(death)
		var push := Vector3.ZERO
		if not sacrifice and strike != null:
			push = Vector3.BACK if strike.enemy else Vector3.FORWARD
			if card == striker:
				push = -push
		death.setup(card, sacrifice, push)
		retiring[card] = death


func _dispose_card(card: MeshInstance3D) -> void:
	if _inspection != null and _inspection.card == card:
		_inspection = null
	if striker == card:
		striker = null
	if struck == card:
		struck = null
	if retiring.has(card):
		retiring[card].queue_free()
		retiring.erase(card)
	if shadows.has(card):
		shadows[card].queue_free()
		shadows.erase(card)
	if burrows.has(card):
		burrows[card].queue_free()
		burrows.erase(card)
	card.queue_free()


func _inspection_ceiling(axis: Vector3, owner: MeshInstance3D) -> float:
	var ceiling := -INF
	var tilt := Basis(Vector3.RIGHT, 0.47)
	for i in hand_cards.size():
		if hand_cards[i] == owner:
			continue
		var home := hand_rest[i]
		# Bound any pending hover, not just the preceding rendered frame.
		var top := axis.dot(CardMotion.center(home)) + CardMotion.support(home, axis)
		top += 0.12 * absf(axis.dot(tilt.y)) + 0.020 * absf(axis.dot(tilt.z))
		ceiling = maxf(ceiling, top)
	for group in [lane_cards, enemy_cards, intent_cards, [_threat_card]]:
		for other: MeshInstance3D in group:
			if other == null or other == owner or not other.visible:
				continue
			var top := axis.dot(CardMotion.center(other.transform)) + CardMotion.support(other.transform, axis)
			# Includes the full existing Idle envelope and raised worm paper.
			top += 0.04
			ceiling = maxf(ceiling, top)
	return ceiling


static func _two_pole(state: Vector2, target: float, delta: float) -> Vector2:
	# Exact two-pole response: both pose and its velocity survive reversals.
	var decay := exp(-FAN_RATE * delta)
	var response := state.x - target
	return Vector2(target + response * decay,
			target + (state.y - target + response * FAN_RATE * delta) * decay)


func _animate_inspection(card: MeshInstance3D, home: Transform3D,
		axis: Vector3, delta: float, ready: bool) -> void:
	var state := _inspection
	if state.ceiling == -INF:
		state.ceiling = _inspection_ceiling(axis, card)
		if state.ceiling == -INF:
			state.ceiling = axis.dot(CardMotion.center(home))
	var target := 0.0 if state.returning or not ready else 1.0
	state.progress = _two_pole(state.progress, target, delta)
	card.transform = _inspection_bridge(home, state.view, state.progress.y, axis, state.ceiling)
	if state.returning and state.progress.y < 0.22 \
			and card.position.distance_to(home.origin) <= CardMotion.FLOOR_GAP:
		card.transform = home
		_inspection = null


static func _inspection_bridge(home: Transform3D, view: Transform3D, progress: float,
		axis: Vector3, ceiling: float) -> Transform3D:
	var a := home.basis.get_scale()
	var b := view.basis.get_scale()
	var scale := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
	var radius := (Vector3(CardMotion.HALF_WIDTH, CardMotion.THICKNESS * 0.5,
			CardMotion.HALF_LENGTH) * scale).length()
	var plane := ceiling + radius + CardMotion.CONTACT_GAP
	if axis == Vector3.UP:
		# bridge raises the origin; reserve the complete rotation sphere below its center.
		var clearance := plane + CardMotion.THICKNESS * 0.5 \
				- CardMotion.THICKNESS - CardMotion.CONTACT_GAP - CardMotion.FLOOR_GAP
		return CardMotion.bridge(home, view, progress, clearance)
	var raised_home := home
	var raised_view := view
	raised_home.origin += axis * maxf(0.0, plane - axis.dot(CardMotion.center(home)))
	raised_view.origin += axis * maxf(0.0, plane - axis.dot(CardMotion.center(view)))
	if progress <= 0.22:
		return home.interpolate_with(raised_home, weighted(progress / 0.22))
	if progress < 0.78:
		var weight := weighted((progress - 0.22) / 0.56)
		var pose := raised_home.interpolate_with(raised_view, weight)
		var center := CardMotion.center(raised_home).lerp(CardMotion.center(raised_view), weight)
		pose.origin = center + pose.basis.y * CardMotion.THICKNESS * 0.5
		return pose
	return raised_view.interpolate_with(view, weighted((progress - 0.78) / 0.22))


func _make_shadow_texture() -> ImageTexture:
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var radius := (Vector2(x + 0.5, y + 0.5) / 32.0 - Vector2.ONE).length()
			image.set_pixel(x, y, Color(0, 0, 0, pow(maxf(0.0, 1.0 - radius), 1.6)))
	return ImageTexture.create_from_image(image)


func _ensure_shadow(card: MeshInstance3D) -> void:
	var shadow := Decal.new()
	shadow.name = "CardShadow"
	shadow.texture_albedo = shadow_texture
	shadow.cull_mask = 1
	shadow.upper_fade = 0.0
	shadow.lower_fade = 0.0
	shadow.normal_fade = 0.6
	shadow.modulate = Color(1, 1, 1, 0)
	add_child(shadow)
	shadows[card] = shadow


func _animate_shadows(delta: float) -> void:
	var weight := 1.0 - exp(-delta * 16.0)
	for key in shadows:
		var card: MeshInstance3D = key
		var shadow: Decal = shadows[card]
		shadow.position = Vector3(card.position.x, CardMotion.TABLE_Y - 0.012, card.position.z)
		var height := maxf(0.0, card.position.y - CardMotion.TABLE_Y)
		var burrow: float = (card.material_override as ShaderMaterial).get_shader_parameter("burrow") \
				if burrows.has(card) else 0.0
		var spread := 1.18 + height * 0.65
		shadow.size = Vector3(CardMotion.support(card.transform, Vector3.RIGHT) * 2.0 * spread, 0.08,
				CardMotion.support(card.transform, Vector3.BACK) * 2.0 * spread)
		var color := shadow.modulate
		var amount := lerpf(0.58, 0.10, smoothstep(0.0, 0.65, height)) * (1.0 - burrow)
		if retiring.has(card):
			color.a = amount * retiring[card].shadow_weight()
		else:
			color.a = lerpf(color.a, amount, weight)
		shadow.modulate = color


func _animate_choir() -> void:
	if not choir_ghost.visible or strike == null:
		return
	var home: Transform3D = enemy_homes[strike.lane] if strike.enemy else lane_homes[strike.lane]
	var target_home: Transform3D = lane_homes[strike.target_lane] if strike.enemy else enemy_homes[strike.target_lane]
	var id: String = struck.get_meta("card_id") if is_instance_valid(struck) else ""
	choir_ghost.transform = CardMotion.ghost(home, _target_home(),
			CardMotion.idle_ceiling(target_home, id), strike, strike_elapsed)
	(choir_ghost.material_override as ShaderMaterial).set_shader_parameter("opacity",
			sin(PI * clampf(strike_elapsed / CardMotion.duration(strike), 0.0, 1.0)) * 0.48)


func _add_hand_card(card_id: String) -> MeshInstance3D:
	var index := hand_cards.size()
	var card := _card(card_id)
	hand_cards.append(card)
	hand_focus.append(Vector2.ZERO)
	hand_targets.append(_target("CardTarget_Hand_%d" % index,
			Transform3D.IDENTITY, Target.HAND, index))
	return card


func _reflow_hand() -> void:
	hand_homes.clear()
	var count := hand_cards.size()
	_hand_openings.resize(count)
	_hand_right_gaps.resize(count)
	var spacing := minf(0.135, 0.62 / maxf(1.0, count - 1.0))
	var tilt := Basis(Vector3.RIGHT, 0.47)
	for i in count:
		var offset := i - (count - 1) * 0.5
		var fan := offset / maxf(1.0, (count - 1) * 0.5)
		var basis := tilt * Basis(Vector3.UP, -fan * 0.13)
		# The curve stays in the fan plane; only this step separates parallel sheets.
		var point := tilt * Vector3(offset * spacing, i * HAND_STEP, absf(fan) * 0.035)
		var home := Transform3D(basis, Vector3(0.0, 0.89, 0.62) + point)
		hand_homes.append(home)
		if i >= hand_rest.size():
			var rest := home
			if i > 0:
				var gap := tilt.transposed() * (home.origin - hand_rest[i - 1].origin)
				rest.origin += tilt * Vector3(maxf(0.0, -gap.x), maxf(0.0, HAND_STEP - gap.y), 0.0)
			hand_rest.append(rest)
		# Targets follow the layout, never the animated lift or inspection.
		hand_targets[i].transform = home
		hand_targets[i].name = "CardTarget_Hand_%d" % i
		hand_targets[i].set_meta("target_index", i)


func _refresh_decks() -> void:
	for deck in deck_cards.size():
		var count := table.remaining(deck)
		var stack := deck_edges[deck]
		for child in stack.get_children():
			stack.remove_child(child)
			child.queue_free()
		for i in count:
			var edge := MeshInstance3D.new()
			edge.mesh = edge_mesh
			edge.material_override = edge_material
			edge.position = _deck_position(deck) + Vector3(
					sin(i * 2.4) * 0.0007, (i + 0.5) * LAYER_HEIGHT, cos(i * 1.8) * 0.0007)
			edge.layers = 2
			edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			stack.add_child(edge)
		var top := _deck_position(deck) + Vector3(0.0, count * LAYER_HEIGHT, 0.0)
		deck_cards[deck].position = top
		deck_cards[deck].visible = count > 0
		deck_targets[deck].position = top


func _deck_position(deck: int) -> Vector3:
	return Vector3(0.65 if deck == CardTable.MAIN else 0.89, 0.783, 0.04)


func _back(deck: int) -> String:
	return "main_back" if deck == CardTable.MAIN else "soul_back"


func _face(node_name: String, illustration: String, card_back: bool = false) -> MeshInstance3D:
	var card := MeshInstance3D.new()
	card.name = node_name
	card.mesh = face_mesh
	card.layers = 2
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = PARCHMENT
	material.set_shader_parameter("chapter", chapter)
	material.set_shader_parameter("card_back", card_back)
	if card_back:
		material.set_shader_parameter("soul_back", illustration == _back(CardTable.SOULS))
	material.set_shader_parameter("illustration", load("res://assets/cards/%s.svg" % illustration))
	material.set_shader_parameter("attention", 0.0)
	material.set_shader_parameter("mark_color", GOLD)
	card.material_override = material
	add_child(card)
	return card


func _card(card_id: String) -> MeshInstance3D:
	var card := _face("Card_" + CardTable.base_id(card_id), CardTable.base_id(card_id))
	if CardTable.has_seal(card_id, "grave_worm"):
		card.mesh = burrow_mesh
		card.custom_aabb = AABB(Vector3(-0.1, 0, -0.145), Vector3(0.2, 0.04, 0.29))
	_set_identity(card, card_id)
	var edge := MeshInstance3D.new()
	edge.mesh = edge_mesh
	edge.material_override = edge_material
	edge.position.y = -0.0014
	edge.layers = 2
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.add_child(edge)
	var back := _face("CardBack", _back(CardTable.SOULS if CardTable.is_sacrifice(card_id) else CardTable.MAIN), true)
	back.reparent(card, false)
	back.position.y = -CARD_THICKNESS
	back.rotation.x = PI
	return card


func _target(node_name: String, home: Transform3D, kind: int, index: int) -> Area3D:
	var area := Area3D.new()
	area.name = node_name
	area.transform = home
	area.collision_layer = 2
	area.collision_mask = 0
	area.set_meta("target_kind", kind)
	area.set_meta("target_index", index)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(SIZE.x, CARD_THICKNESS if kind == Target.HAND else 0.012, SIZE.y)
	if kind == Target.HAND:
		collision.position.y = -CARD_THICKNESS * 0.5
	collision.shape = shape
	area.add_child(collision)
	add_child(area)
	return area


func _frame(point: Vector3) -> Node3D:
	var frame := Node3D.new()
	frame.position = point
	frame.visible = false
	add_child(frame)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(LEGAL, 0.0)
	lane_frame_materials.append(material)
	for i in 4:
		var bar := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		var horizontal := i < 2
		mesh.size = Vector3(0.221 if horizontal else 0.002, 0.001, 0.002 if horizontal else 0.31)
		bar.position = Vector3(0.0 if horizontal else (-0.11 if i == 2 else 0.11),
				0.0, (-0.155 if i == 0 else 0.155) if horizontal else 0.0)
		bar.mesh = mesh
		bar.material_override = material
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		frame.add_child(bar)
	return frame


func _fly(card: MeshInstance3D, height: float, duration: float = PLAY_DURATION, clearance: float = 0.0) -> void:
	var flight := Flight.new()
	flight.start = card.transform
	flight.height = height
	flight.duration = duration
	flight.clearance = clearance
	flights[card] = flight
	var hand_index := hand_cards.find(card)
	if hand_index >= 0:
		hand_targets[hand_index].collision_layer = 0


func _animate_card(card: MeshInstance3D, home: Transform3D, delta: float) -> void:
	if flights.has(card):
		var flight: Flight = flights[card]
		flight.time = minf(1.0, flight.time + delta / flight.duration)
		if flight.time < 0.0:
			card.transform = flight.start
			return
		var progress := clampf(flight.time, 0.0, 1.0)
		if flight.clearance > 0.0:
			card.transform = CardMotion.bridge(flight.start, home, progress, flight.clearance, flight.height)
		else:
			card.transform = flight.start.interpolate_with(home, smoothstep(0.0, 1.0, progress))
			card.position.y += sin(progress * PI) * flight.height
		if flight.time >= 1.0:
			flights.erase(card)
			var hand_index := hand_cards.find(card)
			if hand_index >= 0:
				hand_targets[hand_index].collision_layer = 2
	else:
		card.transform = card.transform.interpolate_with(home, 1.0 - exp(-delta * 13.0))


func _mark(card: MeshInstance3D, attention: float, color: Color, weight: float) -> void:
	var material := card.material_override as ShaderMaterial
	var current: float = material.get_shader_parameter("attention")
	var tint: Color = material.get_shader_parameter("mark_color")
	var mark := _blend_mark(Color(tint, current), attention, color, weight)
	var next_tint := Color(mark, 1.0)
	if next_tint != tint:
		material.set_shader_parameter("mark_color", next_tint)
	if mark.a != current:
		material.set_shader_parameter("attention", mark.a)


func _mark_frame(lane: int, attention: float, color: Color, weight: float) -> void:
	var material := lane_frame_materials[lane]
	var current := material.albedo_color
	var mark := _blend_mark(current, attention, color, weight)
	if mark != current:
		material.albedo_color = mark
	lane_frames[lane].visible = mark.a > 0.001


func _blend_mark(current: Color, attention: float, color: Color, weight: float) -> Color:
	# Fade out without changing hue; a new rim starts in its intended hue.
	var tint := current
	if attention > 0.0:
		tint = color if current.a <= 0.001 else current.lerp(color, weight)
	var amount := lerpf(current.a, attention, weight)
	tint.a = attention if absf(amount - attention) < 0.001 else amount
	return tint


func _inspection_home(camera: Camera3D) -> Transform3D:
	var half_height := tan(deg_to_rad(camera.fov) * 0.5)
	var window := camera.get_window().size
	var aspect := float(window.x) / window.y
	var distance := maxf(0.48, maxf(SIZE.y / (2.0 * half_height * 0.64),
			SIZE.x / (2.0 * half_height * aspect * 0.72)))
	return Transform3D(camera.global_basis * Basis(Vector3.RIGHT, PI / 2.0),
			camera.global_position - camera.global_basis.z * distance - camera.global_basis.y * 0.015)
