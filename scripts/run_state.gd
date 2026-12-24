extends RefCounted

const CardTable := preload("res://scripts/card_table.gd")
const ChapterCards := preload("res://scripts/chapter_cards.gd")
const CHAPTERS: Array[String] = [
	"Гниющий лес", "Подземный склеп", "Осквернённый алтарь",
]
const NAMES := {"cantor": "Лесничий", "sexton": "Пономарь", "warden": "Смотритель"}
const FOES: Array[String] = ["cantor", "sexton", "warden"]
const START_DECK: Array[String] = [
	"possessed", "acolyte", "bell_ringer", "blind_monk", "grave_worm",
	"bone_hound", "thorn_martyr", "mourner", "executioner",
]
const REWARDS := ChapterCards.POOLS
const SAVE_VERSION := 2
const SAVE_PATH := "user://run.save"

enum Stage { MAP, BATTLE, REWARD, WON, LOST }

var stage := Stage.MAP
var chapter: int = 1
var lives: int = 2
var deck: Array[String] = []
var offers: Array[String] = []
var earned: Array[String] = []
var _legacy_deck := false
var nodes: Array[Dictionary] = []
var path: Array[int] = []
# Tests override this path before any I/O; settings.cfg is never accessed.
var save_path: String = SAVE_PATH
var last_save_error: Error = OK


func begin() -> void:
	chapter = 1
	lives = 2
	stage = Stage.MAP
	deck.assign(ChapterCards.STARTERS[0])
	earned.clear()
	_legacy_deck = false
	offers.clear()
	_make_map()


func _make_map() -> void:
	nodes.clear()
	path.clear()
	for row in 5:
		var order: Array[String] = FOES.duplicate()
		order.shuffle()
		for id in order:
			nodes.append({"row": row, "foe": id, "boss": false, "next": []})
	nodes.append({"row": 5, "foe": FOES[chapter - 1], "boss": true, "next": []})
	for index in 15:
		nodes[index].next.assign(_next_nodes(nodes, index))


static func _next_nodes(graph: Array, index: int) -> Array[int]:
	var choices: Array[int] = []
	var row: int = graph[index].row
	if row < 5:
		for target in range((row + 1) * 3, mini((row + 2) * 3, 16)):
			if row == 4 or graph[index].foe != graph[target].foe:
				choices.append(target)
	return choices


func available() -> Array[int]:
	var choices: Array[int] = []
	if stage != Stage.MAP:
		return choices
	if path.is_empty():
		choices.assign([0, 1, 2])
	elif not nodes[path.back()].boss:
		choices.assign(nodes[path.back()].next)
	return choices


func foe() -> String:
	return FOES[chapter - 1]


func choose(index: int, table: CardTable) -> bool:
	if index not in available():
		return false
	path.append(index)
	stage = Stage.BATTLE
	_start_battle(table)
	return true


func _start_battle(table: CardTable) -> void:
	table.start_battle(deck, String(nodes[path.back()].foe), chapter, bool(nodes[path.back()].boss),
		int(nodes[path.back()].row), earned, _legacy_deck)


func inheritance() -> bool:
	return stage == Stage.REWARD and not path.is_empty() and bool(nodes[path.back()].boss)


func _offer_local() -> void:
	var pool: Array = REWARDS[chapter - 1].duplicate()
	pool.shuffle()
	offers.clear()
	for id: String in pool:
		offers.append(id)
		if offers.size() == 3:
			break


func _offer_inheritance() -> void:
	offers.clear()
	for id in earned:
		if id not in offers:
			offers.append(id)
	if offers.is_empty():
		_offer_local()


func finish_battle(table: CardTable) -> void:
	if stage != Stage.BATTLE or table.result == 0 or table.resolving:
		return
	if table.result < 0:
		lives -= 1
		offers.clear()
		if lives == 0:
			stage = Stage.LOST
		else:
			_start_battle(table)
		return
	var boss: bool = nodes[path.back()].boss
	if boss:
		lives = mini(2, lives + 1)
	if boss and chapter == CHAPTERS.size():
		stage = Stage.WON
		offers.clear()
		return
	stage = Stage.REWARD
	if boss:
		_offer_inheritance()
	else:
		_offer_local()


func take(index: int) -> bool:
	if stage != Stage.REWARD or index < -1 or index >= offers.size():
		return false
	var selected := "" if index < 0 else offers[index]
	var carry := inheritance()
	if not carry and not selected.is_empty():
		deck.append(selected)
		earned.append(selected)
	offers.clear()
	if carry:
		chapter += 1
		deck.assign(ChapterCards.STARTERS[chapter - 1])
		earned.clear()
		_legacy_deck = false
		if not selected.is_empty():
			deck.append(selected)
			earned.append(selected)
		_make_map()
	stage = Stage.MAP
	return true


func save_run(table: CardTable) -> void:
	last_save_error = OK
	if stage in [Stage.WON, Stage.LOST]:
		# Terminal decisions cannot resurrect a previous reward or candle.
		for file in [save_path, save_path + ".tmp"]:
			if FileAccess.file_exists(file):
				var error := DirAccess.remove_absolute(file)
				if error != OK:
					last_save_error = error
		return
	var data := {
		"version": SAVE_VERSION, "chapter": chapter, "stage": int(stage), "lives": lives,
		"deck": deck.duplicate(), "offers": offers.duplicate(),
		"earned": earned.duplicate(), "legacy_deck": _legacy_deck,
		"nodes": nodes.duplicate(true), "path": path.duplicate(),
		"battle": table.snapshot() if stage == Stage.BATTLE else {},
	}
	var file := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	if file == null:
		last_save_error = FileAccess.get_open_error()
		push_warning("Не удалось записать забег: %s" % error_string(last_save_error))
		return
	var stored := file.store_var(data, false)
	file.flush()
	last_save_error = file.get_error() if stored else ERR_FILE_CANT_WRITE
	file.close()
	if last_save_error == OK:
		# Same-directory replacement keeps the old save intact until commit.
		last_save_error = DirAccess.rename_absolute(save_path + ".tmp", save_path)
	if last_save_error != OK:
		push_warning("Не удалось сохранить забег: %s" % error_string(last_save_error))


func load_run(table: CardTable) -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null or file.get_length() > 1048576 or file.get_length() < 4:
		return false
	var data: Variant = file.get_var(false)
	file.close()
	if not data is Dictionary or not _valid_run(data):
		return false
	# Snapshot restoration is transactional too; malformed files change neither model.
	if data.stage == Stage.BATTLE and not table.restore_snapshot(data.battle):
		return false
	chapter = data.chapter
	stage = data.stage
	lives = data.lives
	deck.assign(data.deck)
	offers.assign(data.offers)
	nodes.assign(data.nodes)
	path.assign(data.path)
	_legacy_deck = true if data.version == 1 else data.legacy_deck
	earned.assign(data.deck.slice(START_DECK.size()) if data.version == 1 else data.earned)
	# Keep v1's live battle/deck intact; the next chapter adopts a local base.
	if data.version == 1 and inheritance():
		_offer_inheritance()
	return true


func _valid_run(data: Dictionary) -> bool:
	if data.get("version") not in [1, SAVE_VERSION]:
		return false
	for key in ["chapter", "stage", "lives"]:
		var limits: Array = {"chapter": [1, 3], "stage": [Stage.MAP, Stage.REWARD], "lives": [1, 2]}[key]
		if not CardTable.valid_int(data.get(key), limits[0], limits[1]):
			return false
	if not _valid_deck(data) or not _valid_nodes(data.get("nodes"), data.chapter):
		return false
	if not _valid_path(data.get("path"), data.nodes, data.stage) or not _valid_rewards(data):
		return false
	if not data.get("battle") is Dictionary:
		return false
	if data.stage == Stage.BATTLE:
		var battle: Dictionary = data.battle
		var current: Dictionary = data.nodes[data.path.back()]
		var opening_size := 4 + int(data.deck.size() > START_DECK.size())
		if not battle.get("opening_hand") is Array or battle.opening_hand.size() != opening_size:
			return false
		if battle.get("foe") != current.foe or battle.get("chapter") != data.chapter \
				or battle.get("boss") != current.boss or battle.get("encounter") != current.row:
			return false
	return true


func _valid_deck(data: Dictionary) -> bool:
	if not CardTable.valid_cards(data.get("deck")) or data.deck.size() < START_DECK.size() \
			or data.deck.size() > 26:
		return false
	if data.version == SAVE_VERSION:
		if not data.get("legacy_deck") is bool or not CardTable.valid_cards(data.get("earned")):
			return false
		var base: Array = START_DECK if data.legacy_deck else ChapterCards.STARTERS[data.chapter - 1]
		if data.deck.size() != base.size() + data.earned.size():
			return false
		var remaining: Array = data.deck.duplicate()
		for id: String in base:
			if id not in remaining:
				return false
			remaining.erase(id)
		for id: String in data.earned:
			if id not in remaining:
				return false
			remaining.erase(id)
	else:
		for id in START_DECK:
			if id not in data.deck:
				return false
	for id in data.deck:
		if id not in CardTable.MAIN_POOL:
			return false
	return true


func _valid_nodes(graph: Variant, at_chapter: int) -> bool:
	if not graph is Array or graph.size() != 16:
		return false
	for index in 16:
		var node: Variant = graph[index]
		if not node is Dictionary or not node.get("foe") is String or not NAMES.has(node.foe):
			return false
		var row := mini(index / 3, 5)
		if not CardTable.valid_int(node.get("row"), row, row) or not node.get("boss") is bool \
				or node.boss != (row == 5) or not node.get("next") is Array:
			return false
	# All referenced nodes are structurally valid before calculating any edges.
	for index in 16:
		var node: Dictionary = graph[index]
		if index == 15:
			if node.foe != FOES[at_chapter - 1]:
				return false
		elif node.next.is_empty():
			return false
		if node.next != _next_nodes(graph, index):
			return false
	for row in 5:
		var seen: Array = []
		for index in range(row * 3, row * 3 + 3):
			if graph[index].foe in seen:
				return false
			seen.append(graph[index].foe)
	return true


func _valid_path(route: Variant, graph: Array, at_stage: int) -> bool:
	if not route is Array or route.size() > 6:
		return false
	for step in route.size():
		var index: Variant = route[step]
		if not CardTable.valid_int(index, 0, 15) or graph[index].row != step:
			return false
		if step > 0 and index not in graph[route[step - 1]].next:
			return false
	if at_stage != Stage.MAP and route.is_empty():
		return false
	if at_stage == Stage.MAP and route.size() == 6:
		return false
	return true


func _valid_rewards(data: Dictionary) -> bool:
	if not CardTable.valid_cards(data.get("offers")):
		return false
	if data.stage == Stage.REWARD:
		var boss: bool = data.nodes[data.path.back()].boss
		if boss and data.chapter == CHAPTERS.size():
			return false
		var expected: Array = []
		if data.version == SAVE_VERSION and boss:
			for id: String in data.earned:
				if id not in expected:
					expected.append(id)
		if data.offers.is_empty() or (not expected.is_empty() and data.offers != expected) \
				or (expected.is_empty() and data.offers.size() != 3):
			return false
		var seen: Array = []
		for id in data.offers:
			if id not in CardTable.MAIN_POOL or id in seen:
				return false
			seen.append(id)
	elif not data.offers.is_empty():
		return false
	return true
