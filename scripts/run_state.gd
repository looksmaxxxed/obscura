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
const SAVE_VERSION := 3
const SAVE_PATH := "user://run.save"

enum Stage { MAP, BATTLE, REWARD, WON, LOST, EVENT }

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
var event_choices: Array[int] = []
var event_option: int = 0
var _event_offers: Array[String] = []
var _serial := 0


func begin() -> void:
	chapter = 1
	lives = 2
	stage = Stage.MAP
	_serial = 0
	_start_deck()
	earned.clear()
	_legacy_deck = false
	offers.clear()
	_clear_event()
	_make_map()


func _copy(id: String) -> String:
	_serial += 1
	return CardTable.instance(id, "c%d_n%d" % [chapter, _serial])


func _start_deck() -> void:
	deck.clear()
	for id: String in ChapterCards.STARTERS[chapter - 1]:
		deck.append(_copy(id))


func _make_map() -> void:
	nodes.clear()
	path.clear()
	var events: Array[String] = ["sacrifice", "confession", "treasury"]
	events.shuffle()
	var middle := 3 + randi_range(0, 1)
	var kinds: Array = []
	for row in 7:
		kinds.append(["battle", "battle", "battle"])
	kinds[1] = ["altar", events[0], events[1]]
	kinds[middle] = ["ritual", events[2], events[randi_range(0, 1)]]
	kinds[7 - middle] = ["battle", "elite", "battle"]
	events.assign(["altar", "sacrifice", "ritual", "confession", "treasury"])
	events.shuffle()
	kinds[5] = ["battle", events[0], events[1]]
	for row in 7:
		kinds[row].shuffle()
		var order: Array[String] = FOES.duplicate()
		order.shuffle()
		for column in 3:
			nodes.append({"row": row, "foe": order[column], "kind": kinds[row][column],
				"boss": false, "next": []})
	nodes.append({"row": 7, "foe": FOES[chapter - 1], "kind": "boss", "boss": true, "next": []})
	for index in 21:
		if nodes[index].row == 6:
			nodes[index].next.assign([21])
			continue
		var start: int = (nodes[index].row + 1) * 3
		var targets: Array[int] = [start + index % 3]
		# Every starting road can reach the early altar; ritual and elite also
		# remain genuine choices from every node in their preceding row.
		for target in range(start, start + 3):
			var required: bool = nodes[target].kind == "elite" \
				or (nodes[target].kind == "altar" and nodes[target].row == 1) \
				or (nodes[target].kind == "ritual" and nodes[target].row == middle)
			if required and target not in targets:
				targets.append(target)
		var others: Array[int] = []
		for target in range(start, start + 3):
			if target not in targets:
				others.append(target)
		others.shuffle()
		if targets.size() < 2:
			targets.append(others.pop_back())
		if not others.is_empty() and randi_range(0, 2) == 0:
			targets.append(others.pop_back())
		targets.sort()
		nodes[index].next.assign(targets)


static func _next_nodes(graph: Array, index: int) -> Array[int]:
	var choices: Array[int] = []
	var row: int = graph[index].row
	# Only legacy maps derive their edges from the tactics. New roads are saved.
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
	_clear_event()
	if kind() in ["battle", "elite", "boss"]:
		stage = Stage.BATTLE
		_start_battle(table)
	else:
		stage = Stage.EVENT
		if kind() == "treasury":
			for id: String in ChapterCards.RARES[chapter - 1]:
				_event_offers.append(_copy(id))
	return true


func _start_battle(table: CardTable) -> void:
	table.start_battle(deck, String(nodes[path.back()].foe), chapter, bool(nodes[path.back()].boss),
		int(nodes[path.back()].row), earned, _legacy_deck)
	if kind() == "elite":
		table.set_elite()


func kind() -> String:
	if path.is_empty():
		return ""
	var node := nodes[path.back()]
	return node.get("kind", "boss" if node.boss else "battle")


func inheritance() -> bool:
	return stage == Stage.REWARD and not path.is_empty() and bool(nodes[path.back()].boss)


func _offer_local(elite: bool = false, inheritance_fallback: bool = false) -> void:
	var pool: Array = REWARDS[chapter - 1].duplicate()
	if not inheritance_fallback:
		for id: String in ChapterCards.RARES[chapter - 1]:
			pool.erase(id)
	pool.shuffle()
	if elite or (not inheritance_fallback and randi_range(0, 3) == 0):
		var rare: String = ChapterCards.RARES[chapter - 1].pick_random()
		pool.erase(rare)
		pool.push_front(rare)
	offers.clear()
	for id: String in pool:
		var copy := _copy(id)
		offers.append(CardTable.edit(copy, 1) if elite else copy)
		if offers.size() == 3:
			break
	offers.shuffle()


func _offer_inheritance() -> void:
	offers.assign(_inheritance_cards(deck, earned))
	if offers.is_empty():
		_offer_local(false, true)


func _inheritance_cards(cards: Array, rewards: Array) -> Array[String]:
	var eligible: Array[String] = []
	for id: String in rewards:
		if id in cards and id not in eligible:
			eligible.append(id)
	for id: String in cards:
		if CardTable.modified(id) and id not in eligible:
			eligible.append(id)
	return eligible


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
		_offer_local(kind() == "elite")


func take(index: int) -> bool:
	if stage != Stage.REWARD or index < -1 or index >= offers.size():
		return false
	var selected := "" if index < 0 else offers[index]
	var carry := inheritance()
	if not carry and not selected.is_empty():
		if not _fresh_copies([selected], deck):
			return false
		deck.append(selected)
		earned.append(selected)
	offers.clear()
	if carry:
		chapter += 1
		_start_deck()
		earned.clear()
		_legacy_deck = false
		if not selected.is_empty():
			if not selected.contains("~"):
				selected = _copy(selected)
			deck.append(selected)
			earned.append(selected)
		_make_map()
	stage = Stage.MAP
	return true


func _clear_event() -> void:
	event_choices.clear()
	event_option = 0
	_event_offers.clear()


func event_cards() -> Array[String]:
	var cards: Array[String] = []
	if stage == Stage.EVENT:
		cards.assign(_event_offers if kind() == "treasury" else deck)
	return cards


func event_select(choices: Array[int], option: int) -> bool:
	if not _valid_event_selection(choices, option, event_cards().size()):
		return false
	event_choices.assign(choices)
	event_option = option
	return true


func _valid_event_selection(choices: Array[int], option: int, card_count: int) -> bool:
	if stage != Stage.EVENT or choices.size() > 2 or option < 0 or option > 1:
		return false
	var seen: Array[int] = []
	for index in choices:
		if index < 0 or index >= card_count or index in seen:
			return false
		seen.append(index)
	return true


func _event_id(index: int) -> String:
	var id := deck[index]
	return id if id.contains("~") else CardTable.instance(id, "c%d_l%d" % [chapter, index])


func _viable(cards: Array[String]) -> bool:
	var attacker := false
	var answer := false
	for id in cards:
		if attacker and answer:
			break
		var stats := CardTable.card_stats(id)
		attacker = attacker or (stats.x == 1 and stats.y > 0)
		answer = answer or (CardTable.has_seal(id, "blind_monk") and stats.x <= 1)
	return cards.size() >= 4 and attacker and answer


func event_preview() -> Dictionary:
	return preview_selection(event_choices, event_option)


func preview_selection(choices: Array[int], option: int) -> Dictionary:
	var after: Array[String] = []
	var preview := {"valid": false, "text": "Выбери карту и условие сделки.", "after": after}
	if stage != Stage.EVENT:
		preview.text = "Сейчас нет события."
		return preview
	var cards := event_cards()
	if not _valid_event_selection(choices, option, cards.size()):
		return preview
	var event_kind := kind()
	var count := 2 if event_kind == "ritual" or (event_kind == "confession" and chapter == 1 and option == 1) else 1
	if choices.size() != count:
		preview.text = "Выбери две разные карты: сначала донора, затем получателя." if event_kind == "ritual" \
			else ("Выбери две разные карты для +1 здоровья каждой." if count == 2 else "Выбери одну карту.")
		return preview
	var index := choices[0]
	var trial: Array[String] = deck.duplicate()
	var id := _event_id(index) if event_kind != "treasury" else cards[index]
	match event_kind:
		"altar":
			if CardTable._edits(id)[3] != 0:
				preview.text = "На этой копии уже есть клеймо алтаря."
				return preview
			after.append(CardTable.edit(id, int(option == 0), 2 * int(option == 1), 0, true))
			trial[index] = after[0]
			preview.text = "Клеймо только на выбранной копии: +1 силы." if option == 0 else "Клеймо только на выбранной копии: +2 здоровья."
		"sacrifice":
			trial.remove_at(index)
			preview.text = "Выбранная копия навсегда сгорит; жертвенная стопка не изменится."
		"ritual":
			if not _preview_ritual(preview, trial, choices, option, id):
				return preview
		"confession":
			if not _preview_confession(preview, trial, choices, option, id):
				return preview
		"treasury":
			if not _fresh_copies([id], deck):
				preview.text = "Эта копия уже принадлежит колоде."
				return preview
			after.append(id)
			trial.append(id)
			preview.text = "Редкая местная карта добавится в колоду и станет доступна для наследования."
		_:
			return preview
	if not _viable(trial):
		preview.text = "Нельзя лишиться последнего доступного атакующего за 1, раннего Прозрения или сократить колоду меньше четырёх карт."
		return preview
	if not CardTable.valid_cards(after):
		preview.text = "Эта копия достигла предела изменений."
		return preview
	preview.valid = true
	return preview


func _preview_ritual(preview: Dictionary, trial: Array[String], choices: Array[int],
		option: int, id: String) -> bool:
	var recipient := choices[1]
	var donor_seals := CardTable.seals(id)
	if option >= donor_seals.size() or CardTable._seal_ability(donor_seals[option]).is_empty():
		preview.text = "У донора нет выбранной переносимой печати."
		return false
	var target := _event_id(recipient)
	var target_seals := CardTable.seals(target)
	if target_seals.size() >= 2:
		preview.text = "На получателе уже две печати."
		return false
	for seal in target_seals:
		if not CardTable.compatible(seal, donor_seals[option]):
			preview.text = "Эти печати повторяются или конфликтуют."
			return false
	preview.after.append(CardTable.edit(target, 0, 0, 0, false, false, donor_seals[option]))
	trial[recipient] = preview.after[0]
	trial.remove_at(choices[0])
	preview.text = "Донор сгорит. Получатель получит выбранную печать." if target_seals.is_empty() \
		else "Донор сгорит. Получатель сохранит свою печать и получит выбранную вторую."
	return true


func _preview_confession(preview: Dictionary, trial: Array[String], choices: Array[int],
		option: int, id: String) -> bool:
	var index := choices[0]
	match chapter:
		1:
			if option == 0:
				if CardTable.card_stats(id).z <= 2:
					preview.text = "Сделка требует больше двух здоровья."
					return false
				preview.after.append(CardTable.edit(id, 2, -2))
				trial[index] = preview.after[0]
				preview.text = "Выбранная копия: +2 силы за −2 здоровья."
			else:
				for selected in choices:
					preview.after.append(CardTable.edit(_event_id(selected), 0, 1))
					trial[selected] = preview.after.back()
				preview.text = "Две выбранные копии получат по +1 здоровья."
		2:
			if option != 0 or lives >= 2:
				preview.text = "Свеча не нужна или выбрано условие ухода."
				return false
			trial.remove_at(index)
			preview.text = "Выбранная копия сгорит; восстановится одна свеча, максимум две."
		3:
			if option != 0 or CardTable.card_stats(id).x < 2 or CardTable.ability(id).is_empty():
				preview.text = "Нужна дорогая карта со способностями: −1 цены в обмен на все печати."
				return false
			preview.after.append(CardTable.edit(id, 0, 0, 1, false, true))
			trial[index] = preview.after[0]
			preview.text = "Цена выбранной копии снизится на 1, %s" % (
				"обе способности исчезнут." if CardTable.seals(id).size() == 2 else "способность исчезнет.")
	return true


func _replace(index: int, id: String) -> void:
	var previous := deck[index]
	deck[index] = id
	var position := earned.find(previous)
	if position >= 0:
		earned[position] = id


func _remove(index: int) -> void:
	var previous := deck[index]
	deck.remove_at(index)
	earned.erase(previous)


func finish_event(accept: bool) -> bool:
	if stage != Stage.EVENT:
		return false
	if accept:
		var preview := event_preview()
		if not preview.valid:
			return false
		match kind():
			"altar":
				_replace(event_choices[0], preview.after[0])
			"sacrifice":
				_remove(event_choices[0])
			"ritual":
				_replace(event_choices[1], preview.after[0])
				_remove(event_choices[0])
			"confession":
				if chapter == 2:
					_remove(event_choices[0])
					lives = mini(2, lives + 1)
				else:
					for i in event_choices.size():
						_replace(event_choices[i], preview.after[i])
			"treasury":
				deck.append(preview.after[0])
				earned.append(preview.after[0])
	stage = Stage.MAP
	_clear_event()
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
		"event_choices": event_choices.duplicate(), "event_option": event_option,
		"event_offers": _event_offers.duplicate(), "serial": _serial,
	}
	if not _valid_run(data):
		last_save_error = ERR_INVALID_DATA
		return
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
	if not data is Dictionary:
		return false
	if data.get("version") in [1, 2]:
		for key in ["serial", "event_choices", "event_option", "event_offers"]:
			data.erase(key)
		if data.get("battle") is Dictionary:
			for key in ["boss_phase", "threat", "phase_pending", "special_pending", "dead", "returns", "elite"]:
				data.battle.erase(key)
	if not _valid_run(data):
		return false
	# _valid_run has already validated the complete snapshot without mutations.
	if data.stage == Stage.BATTLE:
		table._apply_snapshot(data.battle)
	chapter = data.chapter
	stage = data.stage
	lives = data.lives
	deck.assign(data.deck)
	offers.assign(data.offers)
	nodes.assign(data.nodes)
	path.assign(data.path)
	_legacy_deck = true if data.version == 1 else data.legacy_deck
	earned.assign(data.deck.slice(START_DECK.size()) if data.version == 1 else data.earned)
	_serial = 0
	_clear_event()
	if data.version == SAVE_VERSION:
		_serial = data.serial
		event_choices.assign(data.event_choices)
		event_option = data.event_option
		_event_offers.assign(data.event_offers)
	# Old roads stay exactly where the player left them, only annotate their type.
	for node in nodes:
		if not node.has("kind"):
			node["kind"] = "boss" if node.boss else "battle"
	# Keep v1's live battle/deck intact; the next chapter adopts a local base.
	if data.version == 1 and inheritance():
		_offer_inheritance()
	return true


func _valid_run(data: Dictionary) -> bool:
	if not CardTable.valid_int(data.get("version"), 1, SAVE_VERSION):
		return false
	if data.get("version") == SAVE_VERSION:
		return _valid_current(data)
	if data.get("version") not in [1, 2]:
		return false
	for key in ["chapter", "stage", "lives"]:
		var limits: Array = {"chapter": [1, 3], "stage": [Stage.MAP, Stage.REWARD], "lives": [1, 2]}[key]
		if not CardTable.valid_int(data.get(key), limits[0], limits[1]):
			return false
	if not _valid_deck(data) or not _valid_nodes(data.get("nodes"), data.chapter):
		return false
	if not _valid_path(data.get("path"), data.nodes, data.stage) or not _valid_rewards(data):
		return false
	return _valid_battle(data)


func _valid_battle(data: Dictionary) -> bool:
	if not data.get("battle") is Dictionary:
		return false
	var current_version: bool = data.version == SAVE_VERSION
	if data.stage != Stage.BATTLE:
		# v1/v2 ignored the battle dictionary outside a live fight.
		return not current_version or data.battle.is_empty()
	var battle: Dictionary = data.battle
	var current: Dictionary = data.nodes[data.path.back()]
	var extra_card: bool = not data.earned.is_empty() if current_version \
		else data.deck.size() > START_DECK.size()
	if not battle.get("opening_hand") is Array or battle.opening_hand.size() != 4 + int(extra_card):
		return false
	if battle.get("foe") != current.foe or battle.get("chapter") != data.chapter \
			or battle.get("boss") != current.boss or battle.get("encounter") != current.row:
		return false
	if current_version:
		if battle.get("elite", false) != (current.get("kind", "") == "elite"):
			return false
		if not battle.has("boss_phase") or not battle.has("threat"):
			return false
	if not CardTable.valid_snapshot(battle) or not _battle_cards_match(battle, data.deck):
		return false
	if not current_version:
		for key in ["hand", "lanes", "enemies", "intents", "main", "souls", "opening_hand"]:
			for id: String in battle[key]:
				if id.contains("~"):
					return false
	return true


func _valid_deck(data: Dictionary) -> bool:
	if not CardTable.valid_cards(data.get("deck")) or data.deck.size() < START_DECK.size() \
			or data.deck.size() > 26:
		return false
	if data.version == 2:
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
		if node.has("kind") and node.kind != ("boss" if node.boss else "battle"):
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
	var row_count: int = graph.back().row + 1
	if not route is Array or route.size() > row_count:
		return false
	for step in route.size():
		var index: Variant = route[step]
		if not CardTable.valid_int(index, 0, graph.size() - 1) or graph[index].row != step:
			return false
		if step > 0 and index not in graph[route[step - 1]].next:
			return false
	if at_stage != Stage.MAP and route.is_empty():
		return false
	if at_stage == Stage.MAP and route.size() == row_count:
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
		if data.version == 2 and boss:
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


func _valid_current(data: Dictionary) -> bool:
	if not CardTable.valid_int(data.get("chapter"), 1, 3) \
			or not CardTable.valid_int(data.get("lives"), 1, 2) \
			or data.get("stage") not in [Stage.MAP, Stage.BATTLE, Stage.REWARD, Stage.EVENT] \
			or not data.get("stage") is int or not data.get("legacy_deck") is bool \
			or not CardTable.valid_int(data.get("serial"), 0, 100000):
		return false
	if not _valid_current_deck(data):
		return false
	if not data.get("nodes") is Array or data.nodes.size() not in [16, 22]:
		return false
	var graph: Array = data.nodes
	for collection: Array in [data.deck, data.offers, data.event_offers]:
		for id: String in collection:
			if graph.size() == 22 and not id.contains("~"):
				return false
			var token := id.get_slice("~", 1)
			if token.contains("_n") and int(token.get_slice("_n", 1)) > data.serial:
				return false
	if graph.size() == 16:
		if not _valid_nodes(graph, data.chapter):
			return false
	elif not _valid_map(graph, data.chapter):
		return false
	if not _valid_path(data.get("path"), graph, data.stage):
		return false
	var current: Dictionary = {} if data.path.is_empty() else graph[data.path.back()]
	var current_kind: String = current.get("kind", "boss" if current.get("boss", false) else "battle")
	var is_event := current_kind not in ["battle", "elite", "boss"]
	if data.stage in [Stage.BATTLE, Stage.REWARD] and is_event:
		return false
	if not _valid_battle(data):
		return false
	if not _valid_current_rewards(data, current, current_kind):
		return false
	return _valid_saved_event(data, current_kind, is_event)


func _valid_current_deck(data: Dictionary) -> bool:
	for key in ["deck", "earned", "offers", "event_offers"]:
		if not CardTable.valid_cards(data.get(key)):
			return false
	if data.deck.size() > 40 or not _viable(data.deck):
		return false
	var identities := {}
	for id: String in data.deck:
		if CardTable.base_id(id) not in CardTable.MAIN_POOL:
			return false
		if id.contains("~"):
			var token := id.get_slice("~", 1)
			if identities.has(token):
				return false
			identities[token] = true
	var remaining: Array = data.deck.duplicate()
	for id: String in data.earned:
		if id not in remaining:
			return false
		remaining.erase(id)
	return true


func _valid_current_rewards(data: Dictionary, current: Dictionary, current_kind: String) -> bool:
	if data.stage == Stage.REWARD:
		if current.boss and data.chapter == 3:
			return false
		var expected: Array[String] = []
		if current.boss:
			expected = _inheritance_cards(data.deck, data.earned)
		if not expected.is_empty():
			if data.offers != expected:
				return false
		else:
			if not _valid_local_offers(data.offers, data.chapter, current_kind == "elite",
					current.boss or data.nodes.size() == 16) \
					or not _fresh_copies(data.offers, data.deck):
				return false
	elif not data.offers.is_empty():
		return false
	return true


func _valid_saved_event(data: Dictionary, current_kind: String, is_event: bool) -> bool:
	if not data.get("event_choices") is Array or data.event_choices.size() > 2 \
			or not CardTable.valid_int(data.get("event_option"), 0, 1):
		return false
	if data.stage == Stage.EVENT:
		if not is_event:
			return false
		var choices: Array = data.event_offers if current_kind == "treasury" else data.deck
		var seen: Array = []
		for index in data.event_choices:
			if not CardTable.valid_int(index, 0, choices.size() - 1) or index in seen:
				return false
			seen.append(index)
		if current_kind == "treasury":
			if data.event_offers.size() != 3 or not _fresh_copies(data.event_offers, data.deck):
				return false
			for i in 3:
				if CardTable.base_id(data.event_offers[i]) != ChapterCards.RARES[data.chapter - 1][i] \
						or CardTable.modified(data.event_offers[i]):
					return false
		elif not data.event_offers.is_empty():
			return false
	elif not data.event_choices.is_empty() or data.event_option != 0 or not data.event_offers.is_empty():
		return false
	return true


func _valid_local_offers(cards: Array, at_chapter: int, elite: bool,
		inheritance_fallback: bool = false) -> bool:
	if cards.size() != 3:
		return false
	var seen: Array[String] = []
	var rares := 0
	for id: String in cards:
		var base := CardTable.base_id(id)
		if base not in REWARDS[at_chapter - 1] or base in seen:
			return false
		seen.append(base)
		rares += int(base in ChapterCards.RARES[at_chapter - 1])
		if elite:
			if CardTable._edits(id) != [1, 0, 0, 0, 0, ""]:
				return false
		elif CardTable.modified(id):
			return false
	return rares >= 1 if elite else (inheritance_fallback or rares <= 1)


func _fresh_copies(cards: Array, existing: Array) -> bool:
	var seen := {}
	for id: String in existing:
		if id.contains("~"):
			seen[id.get_slice("~", 1)] = true
	for id: String in cards:
		if not id.contains("~"):
			continue
		var token := id.get_slice("~", 1)
		if seen.has(token):
			return false
		seen[token] = true
	return true


func _battle_cards_match(battle: Dictionary, cards: Array) -> bool:
	var remaining: Array = cards.duplicate()
	var sacrifices := 0
	for id: String in battle.hand + battle.lanes + battle.main:
		if id.is_empty():
			continue
		if CardTable.is_sacrifice(id):
			if id not in ["lost_soul", ChapterCards.SACRIFICES[battle.chapter - 1]]:
				return false
			sacrifices += 1
			continue
		if id in remaining:
			remaining.erase(id)
		else:
			if CardTable.base_id(id) != "crypt_imago":
				return false
			var source := ""
			for original: String in remaining:
				if CardTable.has_seal(original, "crypt_larva") \
						and original.get_slice("~", 1) == id.get_slice("~", 1):
					source = original
					break
			if source.is_empty():
				return false
			remaining.erase(source)
	if sacrifices + battle.souls.size() > 6:
		return false
	var opening_sacrifices := 0
	for id: String in battle.opening_hand:
		if CardTable.is_sacrifice(id):
			opening_sacrifices += 1
		elif id not in cards:
			return false
	if opening_sacrifices != 1:
		return false
	for id: String in battle.main:
		if CardTable.is_sacrifice(id):
			return false
	for id: String in battle.enemies + battle.intents:
		if id.contains("~"):
			return false
	return true


func _valid_map(graph: Array, at_chapter: int) -> bool:
	var kinds := ["battle", "elite", "boss", "altar", "sacrifice", "ritual", "confession", "treasury"]
	if graph.size() != 22:
		return false
	for i in 22:
		var node: Variant = graph[i]
		var row := mini(i / 3, 7)
		if not node is Dictionary or not CardTable.valid_int(node.get("row"), row, row) \
				or not node.get("foe") is String or not NAMES.has(node.foe) \
				or not node.get("boss") is bool or node.boss != (i == 21) \
				or not node.get("kind") is String or node.kind not in kinds \
				or (node.kind == "boss") != node.boss or not node.get("next") is Array:
			return false
	if graph[21].foe != FOES[at_chapter - 1] or not graph[21].next.is_empty():
		return false
	var reached: Array[bool] = [true, true, true]
	reached.resize(22)
	var present := {}
	for row in 7:
		var events := {}
		var foes := {}
		for i in range(row * 3, row * 3 + 3):
			var node: Dictionary = graph[i]
			if not reached[i] or node.foe in foes:
				return false
			foes[node.foe] = true
			present[node.kind] = true
			if node.kind not in ["battle", "elite"]:
				if node.kind in events:
					return false
				events[node.kind] = true
			if row == 0 and node.kind != "battle":
				return false
			if node.next.size() < (1 if row == 6 else 2) or node.next.size() > 3:
				return false
			var seen := {}
			var avoid_elite := false
			var early_altar := false
			for target in node.next:
				if not CardTable.valid_int(target, (row + 1) * 3, mini((row + 2) * 3 - 1, 21)) \
						or target in seen:
					return false
				seen[target] = true
				reached[target] = true
				avoid_elite = avoid_elite or graph[target].kind != "elite"
				early_altar = early_altar or graph[target].kind == "altar"
			if not avoid_elite or (row == 0 and not early_altar):
				return false
	for kind_name in kinds:
		if kind_name != "boss" and kind_name not in present:
			return false
	# Exact extrema over the DAG prove every path's bounds in O(nodes + edges),
	# instead of expanding hundreds of complete routes on every autosave.
	var bounds: Array = []
	bounds.resize(22)
	for i in range(21, -1, -1):
		var node: Dictionary = graph[i]
		var battle := int(node.kind == "battle")
		var event := int(node.kind not in ["battle", "elite", "boss"])
		var elite := int(node.kind == "elite")
		var counts := [battle, battle, event, event, elite, elite]
		if not node.boss:
			for metric in 6:
				var best: int = 99 if metric % 2 == 0 else -99
				for target in node.next:
					best = mini(best, bounds[target][metric]) if metric % 2 == 0 \
						else maxi(best, bounds[target][metric])
				counts[metric] += best
		bounds[i] = counts
	for root in 3:
		var counts: Array = bounds[root]
		if counts[0] < 3 or counts[1] > 5 or counts[2] < 2 or counts[3] > 4 or counts[5] > 1:
			return false
	return true
