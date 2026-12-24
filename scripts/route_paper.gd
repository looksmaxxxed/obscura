extends Node2D

const RunState := preload("res://scripts/run_state.gd")
const RouteInk := preload("res://scripts/route_ink.gd")
const RewardArt := preload("res://scripts/ritual_reward.gd")
const SIZE := Vector2i(1280, 1440)
const INK := Color("#211811")
const FADED := Color("#6f593f")
const RUBRIC := Color("#7d241f")
const REWARD_SIZE := RewardArt.SIZE
const REFUSAL := RewardArt.REFUSAL
const CARD_SIZE := RewardArt.CARD_SIZE
const TARGET_RADIUS := 114.0
const STAMP_SCALE := 2.0 / 3.0
const ROW_STEP := 400.0

var reward := false
var inheritance := false
var chapter := 1
var nodes: Array[Dictionary] = []
var path: Array[int] = []
var available: Array[int] = []
var offers: Array[String] = []
var points: Array[Vector2] = []
var pawn_point := Vector2.INF
var roads: Array[PackedVector2Array] = []
var composition: Dictionary = {}
var world_composition: Dictionary = {}
var world_points: Array[Vector2] = []
var world_roads: Array[PackedVector2Array] = []
var window_offset := Vector2.ZERO
var _links: Array[Vector2i] = []
var _visible_nodes: Array[int] = []
var _routes: Dictionary[int, PackedVector2Array] = {}
var _seed := 0
var hovered := -2
var body := SystemFont.new()
var heading := SystemFont.new()
var _offer_weights: Array[float] = [0.0, 0.0, 0.0]
var _refusal_weight := 0.0


func _init() -> void:
	body.font_names = PackedStringArray(["Georgia", "Times New Roman", "Times"])
	heading.font_names = body.font_names
	heading.font_weight = 700


func present(run: RunState) -> void:
	reward = run.stage == RunState.Stage.REWARD
	inheritance = run.inheritance()
	chapter = run.chapter
	nodes = run.nodes.duplicate(true)
	path = run.path.duplicate()
	available = run.available()
	offers = run.offers.duplicate()
	hovered = -2
	_offer_weights.resize(offers.size())
	_offer_weights.fill(0.0)
	_refusal_weight = 0.0
	points.clear()
	roads.clear()
	_links.clear()
	_visible_nodes.clear()
	_routes.clear()
	world_points.clear()
	world_roads.clear()
	pawn_point = Vector2.INF
	if not reward:
		_layout_fragment()
	else:
		available.clear()
	queue_redraw()


func _layout_fragment() -> void:
	_seed = chapter * 107
	var current: int = -1 if path.is_empty() else path.back()
	var row: int = -1 if current < 0 else int(nodes[current].row)
	window_offset = Vector2(0, maxf(0.0, (row + 1) * ROW_STEP - 40.0))
	world_composition = RouteInk.composition(chapter)
	composition = RouteInk.composition(chapter, window_offset)
	for index in nodes.size():
		var point := _chapter_point(index)
		world_points.append(point)
		points.append(point + window_offset)
		if Rect2(Vector2(-150, -150), Vector2(SIZE) + Vector2(300, 300)).has_point(points[index]):
			_visible_nodes.append(index)
	pawn_point = (world_composition.pawn if current < 0 else world_points[current]) + window_offset
	# The virtual entry connects only to the actual first-row choices. Every
	# other curve is one saved nodes[source].next edge, including inactive ones.
	for index in nodes.size():
		if int(nodes[index].row) == 0:
			_add_road(_make_road(world_composition.pawn, world_points[index], 0), -1, index)
		for child: int in nodes[index].next:
			_add_road(_make_road(world_points[index], world_points[child], int(nodes[index].row) + 1), index, child)


func _chapter_point(index: int) -> Vector2:
	var row: int = nodes[index].row
	if bool(nodes[index].boss):
		return Vector2(640, 1000 - row * ROW_STEP)
	var slot := 0
	for before in index:
		if int(nodes[before].row) == row:
			slot += 1
	var x := 240.0 + slot * 400.0
	var y := 1000.0 - row * ROW_STEP
	if chapter == 1:
		x += sin(row * 1.7 + slot * 0.8) * 48.0
		y += cos(row * 1.3 + slot * 1.9) * 28.0
	elif chapter == 2:
		x += sin(row * 1.1) * 22.0
		y += 24.0 if slot == 1 else -18.0
	else:
		x += sin(row * 0.8 + slot) * 30.0
		y += slot * 8.0 - 8.0
	return Vector2(x, y)


func _make_road(start: Vector2, finish: Vector2, tier: int) -> PackedVector2Array:
	var curve := PackedVector2Array()
	var drop := start.y - finish.y
	var delta := finish.x - start.x
	var c := start + Vector2(0, -drop / 3.0)
	var d := finish + Vector2(0, drop / 3.0)
	if chapter == 1:
		var bend: float = world_composition.bend
		c.x += delta * 0.28
		d.x += -delta * 0.18 + bend
		if tier == 0:
			c.y = start.y - drop * 0.10
			d.y = finish.y + drop * 0.65
	elif chapter == 2:
		var center := Vector2(640, (start.y + finish.y) * 0.5)
		var start_middle := absf(start.x - center.x) < 190
		var end_middle := absf(finish.x - center.x) < 190
		if start_middle and end_middle and start.y > center.y and finish.y < center.y:
			var side := -1.0 if tier % 2 == 0 else 1.0
			# Leave toward the center before the wide, unchanged outer bend.
			c = Vector2(center.x, start.y - drop * 0.16)
			d = Vector2(center.x + side * 480, finish.y + drop * 0.16)
		elif not (start_middle and end_middle):
			var side := signf(start.x - center.x) if end_middle else signf(finish.x - center.x)
			var corridor := center.x + side * (320.0 if start_middle or end_middle else 400.0)
			c = Vector2(corridor, start.y - drop * 0.20)
			d = Vector2(corridor, finish.y + drop * 0.24)
	for step in 49:
		var t := float(step) / 48.0
		var point := start.bezier_interpolate(c, d, finish, t)
		if chapter == 3:
			# Two broad landings, not the nave's river bends or the crypt's oval.
			var rise := pow(t, 1.6) + sin(t * TAU * 2.0) * 0.4 / (TAU * 2.0)
			point = Vector2(lerpf(start.x, finish.x, smoothstep(0.0, 1.0, t)),
				lerpf(start.y, finish.y, rise))
		curve.append(point)
	curve[0] = start
	curve[48] = finish
	return curve


func _add_road(curve: PackedVector2Array, source: int, target: int) -> void:
	world_roads.append(curve)
	var shifted := PackedVector2Array()
	var bounds := Rect2(curve[0] + window_offset, Vector2.ZERO)
	for point in curve:
		shifted.append(point + window_offset)
		bounds = bounds.expand(point + window_offset)
	var current: int = -1 if path.is_empty() else path.back()
	if source == current and target in available:
		_routes[target] = shifted
	if not bounds.intersects(Rect2(Vector2(-20, -20), Vector2(SIZE) + Vector2(40, 40))):
		return
	roads.append(shifted)
	_links.append(Vector2i(source, target))


func road_to(index: int) -> PackedVector2Array:
	return _routes[index].duplicate() if _routes.has(index) else PackedVector2Array()


func stamp_scale(_index: int) -> float:
	return STAMP_SCALE


static func card_rect(index: int, count: int = 3) -> Rect2:
	return RewardArt.card_rect(index, count)


func canvas_size() -> Vector2i:
	return REWARD_SIZE if reward else SIZE


func offer_weight(index: int) -> float:
	return smoothstep(0, 1, _offer_weights[index])


func animate_reward(delta: float) -> bool:
	if not reward:
		return false
	var changed := false
	for index in _offer_weights.size():
		var before := _offer_weights[index]
		_offer_weights[index] = move_toward(before, 1.0 if hovered == index else 0.0, delta / 0.20)
		changed = changed or before != _offer_weights[index]
	var refusal_before := _refusal_weight
	_refusal_weight = move_toward(_refusal_weight, 1.0 if hovered == -1 else 0.0, delta / 0.18)
	changed = changed or refusal_before != _refusal_weight
	if changed:
		queue_redraw()
	return changed


func hover_at(index: int) -> bool:
	if hovered == index:
		return false
	hovered = index
	queue_redraw()
	return true


func pick(point: Vector2) -> int:
	if reward:
		if REFUSAL.has_point(point):
			return -1
		for index in offers.size():
			if card_rect(index, offers.size()).has_point(point):
				return index
	else:
		for index in available:
			var radius := TARGET_RADIUS * (1.24 if bool(nodes[index].boss) else 1.0)
			if points[index].distance_squared_to(point) <= radius * radius:
				return index
	return -2


func _draw() -> void:
	if not reward and composition.is_empty():
		return
	if reward:
		RewardArt.draw(self, chapter, offers, _refusal_weight, _offer_weights, body, heading, inheritance)
	else:
		RouteInk.paper(self, chapter)
		RouteInk.landscape(self, chapter, composition)
		_map()


func _displayed_roads() -> Array[int]:
	# Presentation only: all saved curves remain in roads/world_roads for
	# deterministic scenery clearance, walking and the next window.
	var current: int = -1 if path.is_empty() else path.back()
	var result: Array[int] = []
	for slot in roads.size():
		var link := _links[slot]
		if (link.x == current and link.y in available) or (hovered in available and link.x == hovered):
			result.append(slot)
	return result


func _map() -> void:
	var preview_targets: Array = nodes[hovered].next if hovered in available else []
	var preview_ink := FADED.lerp(RouteInk.PAPER, 0.20)
	var distant_ink := FADED.lerp(RouteInk.PAPER, 0.65)
	for slot in _displayed_roads():
		var link := _links[slot]
		var preview := hovered in available and link.x == hovered
		var focus := link.y == hovered and hovered in available
		var color := RUBRIC if focus else (preview_ink if preview else INK)
		var width := 15.0 if focus else (7.0 if preview else 12.0)
		var start_radius := 50.0 if link.x < 0 else _stamp_radius(link.x)
		var end_radius := _stamp_radius(link.y)
		RouteInk.trail(self, roads[slot], color, width,
				_seed + link.x * 97 + link.y * 31, start_radius, end_radius)
	for index in _visible_nodes:
		var size := stamp_scale(index)
		var color := RUBRIC if index == hovered and index in available \
			else (INK if index in available else (preview_ink if index in preview_targets else distant_ink))
		RouteInk.stamp(self, points[index], String(nodes[index].foe),
				bool(nodes[index].boss), size, color, _seed + index, chapter)


func _stamp_radius(index: int) -> float:
	return (130.0 if bool(nodes[index].boss) else 102.0) * stamp_scale(index)
