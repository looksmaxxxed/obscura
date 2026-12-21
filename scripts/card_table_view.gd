extends Node3D

const CardTable := preload("res://scripts/card_table.gd")
const PARCHMENT := preload("res://shaders/parchment.gdshader")
const CardMotion := preload("res://scripts/card_motion.gd")
const CardDeath := preload("res://scripts/card_death.gd")
const BURROW_SHADER := preload("res://shaders/worm_burrow.gdshader")
const SIZE := Vector2(CardMotion.HALF_WIDTH * 2.0, CardMotion.HALF_LENGTH * 2.0)
const GOLD := Color("#d6b568")
const BLOOD := Color("#b44942")
const LEGAL := Color("#87a99a")
const LAYER_HEIGHT := 0.003
const HAND_STEP := 0.0032
const CARD_THICKNESS := CardMotion.THICKNESS
const RIM_RESPONSE := 16.0

# A rotated card spans at most .23591 along the common fan X axis.
const FAN_GAP := 0.242
const FAN_OPEN := 0.45
const FAN_FRONT := 0.90
const FAN_RATE := 20.0
const FAN_PARKED := 0.713
const HEALTH_PLATES := [
	preload("res://assets/cards/lost_soul.svg"),
	preload("res://assets/cards/executioner.svg"),
	preload("res://assets/cards/acolyte.svg"),
	preload("res://assets/cards/faceless.svg"),
	preload("res://assets/cards/dead_choir.svg"),
	preload("res://assets/cards/stone_guardian.svg"),
]
const ATTACK_PLATES := [
	preload("res://assets/cards/lost_soul.svg"),
	preload("res://assets/cards/acolyte.svg"),
	preload("res://assets/cards/possessed.svg"),
	preload("res://assets/cards/executioner.svg"),
	preload("res://assets/cards/faceless.svg"),
]

enum Target { NONE, HAND, LANE, DECK, BELL, ENEMY, INTENT, BOOK }

class Flight:
	var start: Transform3D
	var time := 0.0
	var height := 0.20
	var duration := 0.48
	var clearance := 0.0

var table: CardTable
var hand_cards: Array[MeshInstance3D] = []
var hand_homes: Array[Transform3D] = []
var hand_targets: Array[Area3D] = []
var hand_rest: Array[Transform3D] = []
var hand_focus: Array[Vector2] = []
var hand_returns: Array[MeshInstance3D] = []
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


func reset(model: CardTable) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	table = model
	hand_cards.clear()
	hand_homes.clear()
	hand_targets.clear()
	hand_rest.clear()
	hand_focus.clear()
	hand_returns.clear()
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
	buried.assign([false, false])
	shadows.clear()
	burrows.clear()
	shadow_texture = _make_shadow_texture()
	choir_ghost = null
	hit_poses.clear()
	face_mesh = PlaneMesh.new()
	face_mesh.size = SIZE
	burrow_mesh = PlaneMesh.new()
	burrow_mesh.size = SIZE
	burrow_mesh.subdivide_width = 24
	burrow_mesh.subdivide_depth = 32
	edge_mesh = BoxMesh.new()
	edge_mesh.size = Vector3(SIZE.x, 0.0025, SIZE.y)
	edge_material = StandardMaterial3D.new()
	edge_material.albedo_color = Color("#a58a58")
	edge_material.roughness = 0.94
	for lane in CardTable.LANES:
		var home := Transform3D(Basis.IDENTITY, Vector3((lane - 1.5) * 0.26, 0.779, 0.18))
		lane_homes.append(home)
		_target("CardTarget_Lane_%d" % lane, home, Target.LANE, lane)
		lane_frames.append(_frame(Vector3(home.origin.x, 0.777, home.origin.z)))
		var enemy_home := Transform3D(Basis.IDENTITY, Vector3(home.origin.x, 0.781, -0.18))
		var intent_home := Transform3D(Basis(Vector3.RIGHT, 0.22).scaled(Vector3.ONE * 0.84),
				Vector3(home.origin.x, 0.82, -0.49))
		enemy_homes.append(enemy_home)
		intent_homes.append(intent_home)
		enemy_targets.append(_target("CardTarget_Enemy_%d" % lane, enemy_home, Target.ENEMY, lane))
		intent_targets.append(_target("CardTarget_Intent_%d" % lane, intent_home, Target.INTENT, lane))
	for deck in [CardTable.MAIN, CardTable.SOULS]:
		var stack := Node3D.new()
		stack.name = "DeckEdges_%d" % deck
		add_child(stack)
		deck_edges.append(stack)
		var card := _face("Deck_%d" % deck, _back(deck))
		(card.material_override as ShaderMaterial).set_shader_parameter("readiness", 0.0)
		deck_cards.append(card)
		deck_targets.append(_target("CardTarget_Deck_%d" % deck,
				Transform3D(Basis.IDENTITY, _deck_position(deck)), Target.DECK, deck))
	_refresh_decks()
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
	sync_opposition()


func drawn(deck: int) -> void:
	var card := _add_hand_card(table.hand.back())
	card.transform = Transform3D(Basis(Vector3.RIGHT, PI),
			_deck_position(deck) + Vector3(0.0, LAYER_HEIGHT * (table.remaining(deck) + 1) + 0.01, 0.0))
	_fly(card, 0.24)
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
	hand_returns.erase(placed)
	var old_target := hand_targets[hand_index]
	hand_targets.remove_at(hand_index)
	remove_child(old_target)
	old_target.queue_free()
	lane_cards[lane] = placed
	_ensure_shadow(placed)
	if lane in offerings:
		_fly(placed, 0.16, 0.37)
		flights[placed].time = -0.20 / flights[placed].duration
	else:
		_fly(placed, 0.16)
	_reflow_hand()
	refresh_stats()


func animate(delta: float, selected: int, offerings: Array[int], hover_kind: int,
		hover_index: int, inspect_kind: int, inspect_index: int, camera: Camera3D) -> void:
	var inspection := _inspection_home(camera)
	clock += delta
	_update_hit_poses()
	var rim_weight := 1.0 - exp(-delta * RIM_RESPONSE)
	var focus := hover_index if hover_kind == Target.HAND else selected
	var strength := 1.0 if hover_kind == Target.HAND else FAN_PARKED
	if inspect_kind != Target.NONE:
		focus = -1
	_animate_hand(delta, focus, strength, inspect_kind, inspect_index, inspection)
	for i in hand_cards.size():
		hand_cards[i].visible = inspect_kind == Target.NONE or (inspect_kind == Target.HAND and inspect_index == i)
		var attention := 0.0
		if inspect_kind == Target.NONE:
			if selected == i:
				attention = 1.0
			elif hover_kind == Target.HAND and hover_index == i:
				attention = 0.15
		_mark(hand_cards[i], attention, GOLD, rim_weight)
		_animate_engraving(hand_cards[i], delta)
	for lane in CardTable.LANES:
		var legal := selected >= 0 and table.can_play(selected, lane, offerings)
		var card := lane_cards[lane]
		var hovered := hover_kind == Target.LANE and hover_index == lane and (legal or card != null)
		var offered := lane in offerings
		var preview := hovered and card != null and not offered \
				and selected >= 0 and offerings.size() < table.cost(table.hand[selected])
		var color := BLOOD if offered or preview else (GOLD if hovered else LEGAL)
		var frame_attention := 1.0 if offered or legal else 0.0
		if hovered and not offered:
			frame_attention = 0.55 if preview else 0.8
		_mark_frame(lane, frame_attention, color, rim_weight)
		if card == null:
			continue
		var home := lane_homes[lane]
		if inspect_kind == Target.LANE and inspect_index == lane:
			home = inspection
		_animate_board(card, home, delta, false, inspect_kind == Target.LANE and inspect_index == lane)
		_mark(card, frame_attention, color, rim_weight)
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
		material.set_shader_parameter("readiness", lerpf(current, 1.0 if available else 0.0, rim_weight))
	for lane in CardTable.LANES:
		for kind in [Target.ENEMY, Target.INTENT]:
			var card: MeshInstance3D = enemy_cards[lane] if kind == Target.ENEMY else intent_cards[lane]
			if card == null:
				continue
			var home: Transform3D = enemy_homes[lane] if kind == Target.ENEMY else intent_homes[lane]
			if inspect_kind == kind and inspect_index == lane:
				home = inspection
			_animate_board(card, home, delta, true, inspect_kind == kind and inspect_index == lane,
					kind == Target.INTENT)
			var hovered: bool = hover_kind == kind and hover_index == lane
			_mark(card, 0.8 if hovered else (0.12 if kind == Target.INTENT else 0.0),
					GOLD if hovered else LEGAL, rim_weight)
	if not retiring.is_empty():
		for key in retiring.keys():
			var card: MeshInstance3D = key
			if retiring[card].animate(delta):
				_dispose_card(card)
	_animate_shadows(delta)
	_animate_choir()


func _animate_hand(delta: float, focus: int, strength: float, inspect_kind: int,
		inspect_index: int, inspection: Transform3D) -> void:
	var count := hand_cards.size()
	var tilt := Basis(Vector3.RIGHT, 0.47)
	var decay := exp(-FAN_RATE * delta)
	var rest_weight := 1.0 - exp(-13.0 * delta)
	var opens: Array[float] = []
	var right_gaps: Array[float] = []
	var total_open := 0.0
	var total_right := 0.0
	for i in count:
		hand_rest[i] = hand_rest[i].interpolate_with(hand_homes[i], rest_weight)
		var target := strength if i == focus else 0.0
		var state := hand_focus[i]
		# Exact two-pole response: both pose and its velocity survive reversals.
		var response := state.x - target
		hand_focus[i] = Vector2(target + response * decay,
				target + (state.y - target + response * FAN_RATE * delta) * decay)
		var opening := smoothstep(0.0, FAN_OPEN, hand_focus[i].y)
		opens.append(opening)
		total_open += opening
	for i in count:
		var gap := 0.0
		if i + 1 < count:
			var spacing := (tilt.transposed() * (hand_rest[i + 1].origin - hand_rest[i].origin)).x
			gap = maxf(0.0, FAN_GAP - spacing)
		right_gaps.append(gap)
		total_right += gap * opens[i]
	var prefix_open := 0.0
	var prefix_right := 0.0
	for i in count:
		var progress := clampf(hand_focus[i].y, 0.0, 1.0)
		var lift := smoothstep(FAN_OPEN, FAN_FRONT, progress)
		var shift := prefix_right - 0.018 * (total_open - prefix_open - opens[i]) - total_right * 0.2
		var home := hand_rest[i]
		# Depth only changes after the right gap is wider than both rotated cards.
		# The same curve restores the layer before its gap is allowed to close.
		home.origin += tilt * Vector3(shift, 0.12 * lift,
				0.014 * lift + 0.006 * sin(PI * progress))
		var card := hand_cards[i]
		if inspect_kind == Target.HAND and inspect_index == i:
			if not hand_returns.has(card):
				hand_returns.append(card)
			_animate_card(card, inspection, delta)
		elif flights.has(card) or hand_returns.has(card):
			_animate_card(card, home, delta)
			if not flights.has(card) and card.transform.is_equal_approx(home):
				hand_returns.erase(card)
		else:
			# Do not lerp this pose again: gaps and depth share one geometric phase.
			card.transform = home
		prefix_open += opens[i]
		prefix_right += right_gaps[i] * opens[i]


func inspected_id(kind: int, index: int) -> String:
	if kind == Target.HAND:
		return table.hand[index]
	if kind == Target.LANE:
		return table.lanes[index]
	if kind == Target.ENEMY:
		return table.enemies[index]
	if kind == Target.INTENT:
		return table.intents[index]
	return ""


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
		if step.card_id == "dead_choir":
			choir_ghost.visible = true
			(choir_ghost.material_override as ShaderMaterial).set_shader_parameter("illustration",
					(striker.material_override as ShaderMaterial).get_shader_parameter("illustration"))
	elif step.kind == "arrive":
		var card := intent_cards[step.lane]
		intent_cards[step.lane] = null
		enemy_cards[step.lane] = card
		intent_targets[step.lane].collision_layer = 0
		enemy_targets[step.lane].collision_layer = 2
		(card.material_override as ShaderMaterial).set_shader_parameter("readiness", 1.0)
		_fly(card, 0.06, CardMotion.ARRIVAL_FLIGHT)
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
		_fly(card, 0.006 if step.card_id == "stone_guardian" else 0.055,
				CardMotion.duration(step), maxf(CardMotion.TABLE_Y,
				_move_clearance(step) if step.card_id == "stone_guardian" else 0.0))
	elif step.kind in ["dive", "rise"]:
		buried[1 if step.enemy else 0] = step.kind == "dive"
	elif step.kind == "evolve":
		striker = enemy_cards[step.lane] if step.enemy else lane_cards[step.lane]
	elif step.kind == "done":
		buried.assign([false, false])


func impact_step(step: CardTable.Step) -> void:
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
	var changed := health != table.base_health(id) and health >= 1 and health <= HEALTH_PLATES.size()
	material.set_shader_parameter("replace_health", changed)
	if changed:
		material.set_shader_parameter("health_plate", HEALTH_PLATES[health - 1])
	material.set_shader_parameter("wounded", 1.0 if health < table.base_health(id) else 0.0)
	material.set_shader_parameter("attack_shift", float(attack - table.base_attack(id)))
	var changed_attack := attack != table.base_attack(id) and attack >= 0 and attack < ATTACK_PLATES.size()
	material.set_shader_parameter("replace_attack", changed_attack)
	if changed_attack:
		material.set_shader_parameter("attack_plate", ATTACK_PLATES[attack])
	if previous.y >= 0 and health > previous.y:
		material.set_shader_parameter("healing", 1.0)
	if id == "carrion_crow" and previous.x >= 0 and attack > previous.x:
		material.set_shader_parameter("feeding", 1.0)
	card.set_meta("chalice_target", float(health) / maxf(1.0, table.base_health(id)))
	material.set_shader_parameter("ritual", 1.0 if id == "bell_ringer" and attack > table.base_attack(id) else 0.0)


func _set_identity(card: MeshInstance3D, id: String) -> void:
	card.set_meta("card_id", id)
	card.set_meta("shown_stats", Vector2i(-1, -1))
	var material := card.material_override as ShaderMaterial
	material.set_shader_parameter("illustration", load("res://assets/cards/%s.svg" % id))
	material.set_shader_parameter("life_kind", CardMotion.kind(id))
	material.set_shader_parameter("life_phase", float(card.get_instance_id() % 97) * 0.157)
	for parameter in ["life_clock", "action", "healing", "feeding", "ritual", "cocoon", "attack_shift"]:
		material.set_shader_parameter(parameter, 0.0)
	material.set_shader_parameter("chalice", 1.0)
	card.set_meta("chalice_target", 1.0)


func _animate_engraving(card: MeshInstance3D, delta: float) -> void:
	var material := card.material_override as ShaderMaterial
	material.set_shader_parameter("life_clock", clock)
	var fill: float = material.get_shader_parameter("chalice")
	var target: float = card.get_meta("chalice_target", 1.0)
	material.set_shader_parameter("chalice", lerpf(fill, target, 1.0 - exp(-delta * 5.0)))
	for parameter in ["healing", "feeding"]:
		var amount: float = material.get_shader_parameter(parameter)
		material.set_shader_parameter(parameter, amount * exp(-delta * 4.0))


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
	return CardMotion.idle(home, id, sample_clock, phase, id == "grave_worm" and buried[1 if enemy else 0])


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
		enemy: bool, inspected: bool, intent: bool = false) -> void:
	var id: String = card.get_meta("card_id")
	var material := card.material_override as ShaderMaterial
	var phase: float = material.get_shader_parameter("life_phase")
	var submerged := not intent and id == "grave_worm" and buried[1 if enemy else 0]
	card.set_meta("buried", submerged)
	var pose := home if inspected or intent else CardMotion.idle(home, id, clock, phase, submerged)
	if inspected and flights.has(card) and flights[card].time < 0.0:
		flights.erase(card)
	material.set_shader_parameter("hurt", 0.0)
	material.set_shader_parameter("cocoon", 0.0)
	material.set_shader_parameter("action", 0.0)
	if not inspected and strike != null and strike.kind == "hit" and card == striker:
		card.transform = hit_poses[0]
		material.set_shader_parameter("action", CardMotion.envelope(strike, strike_elapsed))
		if strike.retaliation > 0 and strike_elapsed >= CardMotion.impact_at(strike):
			material.set_shader_parameter("hurt",
					sin(PI * clampf((strike_elapsed - CardMotion.impact_at(strike)) / 0.28, 0.0, 1.0)))
	elif not inspected and strike != null and strike.kind == "hit" and card == struck:
		card.transform = hit_poses[1]
		if strike_elapsed >= CardMotion.impact_at(strike):
			material.set_shader_parameter("hurt",
					sin(PI * clampf((strike_elapsed - CardMotion.impact_at(strike)) / 0.28, 0.0, 1.0)))
	elif not inspected and strike != null and strike.kind == "evolve" and card == striker:
		_animate_card(card, CardMotion.evolve(pose, strike_elapsed), delta)
		material.set_shader_parameter("cocoon", sin(PI * clampf(strike_elapsed / 0.92, 0.0, 1.0)))
	else:
		_animate_card(card, pose, delta)
		if strike != null and strike.kind == "move" and card == striker:
			material.set_shader_parameter("action", sin(PI * clampf(strike_elapsed / CardMotion.duration(strike), 0.0, 1.0)))
	var waiting := flights.has(card) and flights[card].time < 0.0
	if not inspected and not intent and not waiting:
		card.transform = CardMotion.above_board(card.transform)
	if id == "grave_worm" and not intent:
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
			color.a = lerpf(color.a, amount, 1.0 - exp(-delta * 16.0))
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


func _face(node_name: String, illustration: String) -> MeshInstance3D:
	var card := MeshInstance3D.new()
	card.name = node_name
	card.mesh = face_mesh
	card.layers = 2
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = PARCHMENT
	material.set_shader_parameter("illustration", load("res://assets/cards/%s.svg" % illustration))
	material.set_shader_parameter("attention", 0.0)
	material.set_shader_parameter("mark_color", GOLD)
	card.material_override = material
	add_child(card)
	return card


func _card(card_id: String) -> MeshInstance3D:
	var card := _face("Card_" + card_id, card_id)
	if card_id == "grave_worm":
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
	var back := _face("CardBack", _back(CardTable.SOULS if card_id == "lost_soul" else CardTable.MAIN))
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


func _fly(card: MeshInstance3D, height: float, duration: float = 0.48, clearance: float = 0.0) -> void:
	var flight := Flight.new()
	flight.start = card.transform
	flight.height = height
	flight.duration = duration
	flight.clearance = clearance
	flights[card] = flight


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
	else:
		card.transform = card.transform.interpolate_with(home, 1.0 - exp(-delta * 13.0))


func _mark(card: MeshInstance3D, attention: float, color: Color, weight: float) -> void:
	var material := card.material_override as ShaderMaterial
	var current: float = material.get_shader_parameter("attention")
	var tint: Color = material.get_shader_parameter("mark_color")
	var mark := _blend_mark(Color(tint, current), attention, color, weight)
	material.set_shader_parameter("mark_color", Color(mark, 1.0))
	material.set_shader_parameter("attention", mark.a)


func _mark_frame(lane: int, attention: float, color: Color, weight: float) -> void:
	var material := lane_frame_materials[lane]
	var mark := _blend_mark(material.albedo_color, attention, color, weight)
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
