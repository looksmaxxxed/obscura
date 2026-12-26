extends Node2D

const RunState := preload("res://scripts/run_state.gd")
const RouteInk := preload("res://scripts/route_ink.gd")
const RewardArt := preload("res://scripts/ritual_reward.gd")
const SIZE := Vector2i(1280, 1440)
const INK := Color("#211811")
const FADED := Color("#6f593f")
const RUBRIC := Color("#7d241f")
const REWARD_SIZE := RewardArt.SIZE
const TARGET_RADIUS := 114.0
const STAMP_SCALE := 2.0 / 3.0

var reward := false
var inheritance := false
var elite_reward := false
var chapter := 1
var nodes: Array[Dictionary] = []
var path: Array[int] = []
var available: Array[int] = []
var offers: Array[String] = []
var points: Array[Vector2] = []
var pawn_point := Vector2.INF
var roads: Array[PackedVector2Array] = []
var world_composition: Dictionary = {}
var world_points: Array[Vector2] = []
var world_roads: Array[PackedVector2Array] = []
var window_offset := Vector2.ZERO
var _links: Array[Vector2i] = []
var _visible_nodes: Array[int] = []
var _routes: Dictionary[int, PackedVector2Array] = {}
var _seed := 0
var hovered := -2
var heading := SystemFont.new()
var _offer_weights: Array[float] = [0.0, 0.0, 0.0]
var _ink_marks: Array[Vector3] = []
var _ink_roads: Array[PackedVector2Array] = []
var _contact_marks: Array[Dictionary] = []
var _ground: Node2D
var _contacts: Node2D


func _init() -> void:
	heading.font_names = PackedStringArray(["Georgia", "Times New Roman", "Times"])
	heading.font_weight = 700


func _ready() -> void:
	# Detached layout snapshots never create draw layers or touch the live canvas.
	_ground = Node2D.new()
	_ground.show_behind_parent = true
	_ground.visible = not reward
	_ground.draw.connect(func():
		if not reward and not world_composition.is_empty():
			RouteInk.paper(_ground, chapter)
			RouteInk.landscape(_ground, chapter, window_offset, _ink_marks, _ink_roads))
	add_child(_ground)
	_contacts = Node2D.new()
	_contacts.show_behind_parent = true
	_contacts.visible = not reward
	_contacts.draw.connect(func():
		if not reward:
			RouteInk.contacts(_contacts, _contact_marks))
	add_child(_contacts)


func present(run: RunState) -> void:
	reward = run.stage == RunState.Stage.REWARD
	inheritance = run.inheritance()
	elite_reward = reward and not run.path.is_empty() \
			and run.nodes[run.path.back()].get("kind", "") == "elite"
	chapter = run.chapter
	nodes = run.nodes.duplicate(true)
	path = run.path.duplicate()
	available = run.available()
	offers = run.offers.duplicate()
	hovered = -2
	modulate = Color.WHITE
	_offer_weights.resize(offers.size())
	_offer_weights.fill(0.0)
	points.clear()
	roads.clear()
	_links.clear()
	_visible_nodes.clear()
	_routes.clear()
	world_points.clear()
	world_roads.clear()
	_ink_marks.clear()
	_ink_roads.clear()
	_contact_marks.clear()
	pawn_point = Vector2.INF
	if not reward:
		_layout_fragment()
	else:
		available.clear()
	if is_instance_valid(_ground):
		_ground.visible = not reward
		_contacts.visible = not reward
		_ground.queue_redraw()
		_contacts.queue_redraw()
	queue_redraw()


func _layout_fragment() -> void:
	_seed = chapter * 107
	var current: int = -1 if path.is_empty() else path.back()
	var row: int = -1 if current < 0 else int(nodes[current].row)
	window_offset = Vector2(0, maxf(0.0, (row + 1) * row_step() - 40.0))
	world_composition = RouteInk.composition(chapter)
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
			_add_road(_chapter_road(-1, index), -1, index)
		for child: int in nodes[index].next:
			_add_road(_chapter_road(index, child), index, child)
	for index in _visible_nodes:
		var point := points[index]
		var radius := 101.0 if bool(nodes[index].boss) else (86.0 if nodes[index].get("kind", "") == "elite" else 75.0)
		_ink_marks.append(Vector3(point.x, point.y, radius))
	_ink_roads.assign(roads)


func _chapter_point(index: int) -> Vector2:
	var row: int = nodes[index].row
	if bool(nodes[index].boss):
		return Vector2(640, 1400 - (row + 1) * row_step())
	var slot := 0
	for before in index:
		if int(nodes[before].row) == row:
			slot += 1
	var x: float
	var y := 1400.0 - (row + 1) * row_step()
	if chapter == 1:
		x = 260.0 + slot * 380.0
		x += sin(row * 1.4) * 70.0 if slot == 0 else \
			(sin(row * 1.1 + 1.5) * 75.0 if slot == 1 else cos(row * 0.93) * 65.0)
		y += cos(row * 1.3 + slot * 1.9) * 55.0
	elif chapter == 2:
		x = 260.0 + slot * 380.0 + sin(row * 0.83 + slot * 0.67) * 55.0
		y += sin(row * 0.92 + slot * 1.7) * 50.0
	else:
		x = 250.0 + slot * 390.0 + sin(row * 0.7 + slot * 1.1) * 35.0
		y += slot * 12.0 - 12.0 + sin(row * 0.9) * 18.0
	return Vector2(x, y)


func row_step() -> float:
	return [520.0, 560.0, 600.0][chapter - 1]


func _chapter_road(source: int, target: int) -> PackedVector2Array:
	var start: Vector2 = world_composition.pawn if source < 0 else world_points[source]
	var finish := world_points[target]
	var choices: Array[int] = []
	if source < 0:
		for index in nodes.size():
			if int(nodes[index].row) == 0:
				choices.append(index)
	else:
		choices.assign(nodes[source].next)
	choices.sort_custom(func(a: int, b: int) -> bool: return world_points[a].x < world_points[b].x)
	var port := (choices.find(target) - (choices.size() - 1) * 0.5) * 56.0
	var delta := finish.x - start.x
	var drop := start.y - finish.y
	var curve := PackedVector2Array()
	if chapter == 1 and (source < 0 or bool(nodes[target].boss)):
		for step in 49:
			curve.append(start.lerp(finish, step / 48.0))
	elif absf(delta) < 120.0:
		var sway := sin((start.y + finish.y) * 0.003) * 30.0 if chapter == 2 else 0.0
		for step in 49:
			curve.append(start.bezier_interpolate(start + Vector2(port * 1.6 + sway, -drop * 0.28),
				finish + Vector2(sway, drop * 0.28), finish, step / 48.0))
	else:
		# Alternative edges share a narrow transverse clearing, not one
		# centreline. Farther branches turn earlier, keeping the visible fan
		# planar even when an old map has no edge to its own column.
		var band_finish := 1400.0 - (int(nodes[target].row) + 1) * row_step()
		var middle := start.y - (start.y - band_finish) * clampf(0.62 - absf(delta) * 0.00035, 0.30, 0.58)
		var stem := start.x + port
		var direction := signf(finish.x - stem)
		var corner: float = [112.0, 176.0, 32.0][chapter - 1]
		var radius := minf(corner, absf(finish.x - stem) * (0.32 if chapter < 3 else 0.20))
		var slope := 0.22 + sin(int(nodes[target].row) * 0.83 + 0.4) * 0.05 if chapter < 3 else 0.0
		var tangent := Vector2(1, slope)
		var first := Vector2(stem + direction * radius, middle)
		var last := Vector2(finish.x - direction * radius, middle)
		first.y += (first.x - 640.0) * slope
		last.y += (last.x - 640.0) * slope
		var wave := sin((start.y + finish.y) * 0.002 + source * 0.27) * (40.0 if chapter == 2 else 26.0)
		if chapter == 3:
			wave = 0.0
		var midway := first.lerp(last, 0.5) + Vector2(0, wave)
		var spans: Array[PackedVector2Array] = [
			PackedVector2Array([start, start + Vector2(port * 1.6, -95),
				first - tangent * direction * radius, first]),
			PackedVector2Array([first, first + tangent * (midway.x - first.x) * 0.5,
				midway - tangent * (midway.x - first.x) * 0.5, midway]),
			PackedVector2Array([midway, midway + tangent * (last.x - midway.x) * 0.5,
				last - tangent * (last.x - midway.x) * 0.5, last]),
			PackedVector2Array([last, last + tangent * direction * radius,
				finish + Vector2(0, 95), finish]),
		]
		for span in spans.size():
			for step in range(0 if span == 0 else 1, 17):
				var segment := spans[span]
				curve.append(segment[0].bezier_interpolate(segment[1], segment[2], segment[3], step / 16.0))
	curve[0] = start
	curve[curve.size() - 1] = finish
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
	return changed


func hover_at(index: int) -> bool:
	if hovered == index:
		return false
	hovered = index
	if not reward:
		queue_redraw()
	return true


func pick(point: Vector2) -> int:
	for index in available:
		var radius := TARGET_RADIUS * (1.24 if bool(nodes[index].boss) else 1.0)
		if points[index].distance_squared_to(point) <= radius * radius:
			return index
	return -2


func _draw() -> void:
	if not reward and world_composition.is_empty():
		return
	if reward:
		RewardArt.draw(self, chapter, heading, inheritance, elite_reward)
	else:
		_map(self)


func set_contacts(placements: Array[Dictionary], sheet_size: Vector2) -> void:
	_contact_marks.clear()
	for placement in placements:
		var bounds: Rect2 = placement.bounds
		var center := bounds.get_center()
		var at := Vector2((center.x / sheet_size.x + 0.5) * SIZE.x,
			(0.5 - center.y / sheet_size.y) * SIZE.y) + window_offset
		var radius := bounds.size / sheet_size * Vector2(SIZE) * Vector2(0.32, 0.26)
		radius = radius.clamp(Vector2(4, 3), Vector2(40, 32))
		if Rect2(Vector2.ZERO, Vector2(SIZE)).grow(50).has_point(at):
			_contact_marks.append({"at": at, "radius": radius,
				"salt": int(center.x * 10000) + int(center.y * 10000) * 31})
	if is_instance_valid(_contacts):
		_contacts.queue_redraw()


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


func _map(canvas: CanvasItem) -> void:
	var preview_targets: Array = nodes[hovered].next if hovered in available else []
	var preview_ink := FADED.lerp(INK, 0.45)
	var distant_ink := FADED.lerp(INK, 0.12)
	for slot in _displayed_roads():
		var link := _links[slot]
		var preview := hovered in available and link.x == hovered
		var focus := link.y == hovered and hovered in available
		var color := RUBRIC if focus else (preview_ink if preview else INK)
		var width := 20.0 if focus else (12.0 if preview else 18.0)
		var start_radius := 50.0 if link.x < 0 else _stamp_radius(link.x)
		var end_radius := _stamp_radius(link.y)
		RouteInk.trail(canvas, roads[slot], color, width,
				_seed + link.x * 97 + link.y * 31, start_radius, end_radius)
	for index in _visible_nodes:
		var size := stamp_scale(index)
		var color := RUBRIC if index == hovered and index in available \
			else (INK if index in available else (preview_ink if index in preview_targets else distant_ink))
		var kind: String = nodes[index].get("kind", "boss" if nodes[index].boss else "battle")
		if kind in ["battle", "elite", "boss"]:
			RouteInk.stamp(canvas, points[index], String(nodes[index].foe),
					bool(nodes[index].boss), size, color, _seed + index, chapter)
			if kind == "elite":
				RouteInk.elite_ring(canvas, points[index], color)
		else:
			RouteInk.event_stamp(canvas, points[index], kind, size, color)


func _stamp_radius(index: int) -> float:
	return (130.0 if bool(nodes[index].boss) else 102.0) * stamp_scale(index)
