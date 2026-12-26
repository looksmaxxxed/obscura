extends RefCounted

const ChapterCards := preload("res://scripts/chapter_cards.gd")
const LANES := 4
const MAIN := 0
const SOULS := 1
const LIMIT := 6
const STATS: Dictionary[String, Vector3i] = {
	"lost_soul": Vector3i(0, 0, 1),
	"possessed": Vector3i(1, 2, 1),
	"bell_ringer": Vector3i(2, 2, 3),
	"acolyte": Vector3i(1, 1, 3),
	"grave_worm": Vector3i(1, 1, 2),
	"mourner": Vector3i(1, 0, 3),
	"blind_monk": Vector3i(1, 1, 2),
	"executioner": Vector3i(2, 3, 2),
	"stone_guardian": Vector3i(2, 1, 6),
	"confessor": Vector3i(2, 2, 3),
	"faceless": Vector3i(3, 4, 4),
	"dead_choir": Vector3i(3, 2, 5),
	"fallen_saint": Vector3i(3, 3, 4),
	"ash_moth": Vector3i(1, 1, 1),
	"carrion_crow": Vector3i(2, 2, 2),
	"bone_hound": Vector3i(1, 2, 2),
	"thorn_martyr": Vector3i(1, 1, 3),
	"crypt_larva": Vector3i(1, 0, 2),
	"crypt_imago": Vector3i(0, 3, 2),
	"thicket_rat": Vector3i(1, 2, 1),
	"bark_owl": Vector3i(1, 1, 2),
	"moss_wolf": Vector3i(1, 2, 2),
	"antler_stag": Vector3i(2, 2, 3),
	"bramble_boar": Vector3i(2, 2, 4),
	"hollow_bear": Vector3i(3, 3, 5),
	"sporeling": Vector3i(1, 1, 2),
	"cap_widow": Vector3i(1, 0, 3),
	"root_eel": Vector3i(1, 1, 2),
	"lantern_moth": Vector3i(1, 1, 1),
	"shelf_keeper": Vector3i(2, 2, 3),
	"mycelial_crown": Vector3i(3, 2, 5),
	"grave_digger": Vector3i(1, 2, 1),
	"shroud_widow": Vector3i(1, 0, 3),
	"tomb_moth": Vector3i(1, 1, 1),
	"pit_leech": Vector3i(1, 1, 2),
	"ossuary_crow": Vector3i(2, 2, 2),
	"bell_keeper": Vector3i(2, 2, 3),
	"bone_page": Vector3i(1, 1, 3),
	"skull_watch": Vector3i(1, 1, 2),
	"marrow_hound": Vector3i(1, 2, 2),
	"rib_sentinel": Vector3i(2, 1, 4),
	"crypt_headsman": Vector3i(2, 3, 2),
	"ossuary_marshal": Vector3i(3, 2, 5),
	"wax_penitent": Vector3i(1, 2, 1),
	"thorn_novice": Vector3i(1, 1, 3),
	"scourged": Vector3i(1, 1, 3),
	"ash_pilgrim": Vector3i(1, 1, 1),
	"scar_confessor": Vector3i(2, 2, 3),
	"rack_judge": Vector3i(2, 3, 2),
	"veil_lector": Vector3i(1, 1, 3),
	"candle_watch": Vector3i(1, 1, 2),
	"hollow_cantor": Vector3i(2, 2, 3),
	"black_deacon": Vector3i(2, 0, 4),
	"choir_vessel": Vector3i(3, 2, 5),
	"altar_seraph": Vector3i(3, 3, 4),
	"moss_sprout": Vector3i(0, 0, 1),
	"bone_shard": Vector3i(0, 0, 1),
	"wax_effigy": Vector3i(0, 0, 1),
}
# Each const sum needs two typed operands; chained sums lose their element type.
const LEGACY_FOREST_POOL: Array[String] = ChapterCards.LEGACY_POOL + ChapterCards.POOLS[0]
const CRYPT_ALTAR_POOL: Array[String] = ChapterCards.POOLS[1] + ChapterCards.POOLS[2]
const MAIN_POOL: Array[String] = LEGACY_FOREST_POOL + CRYPT_ALTAR_POOL
const ENEMY_PLAN: Array[String] = [
	"acolyte", "ash_moth", "possessed", "carrion_crow", "bone_hound", "crypt_larva",
	"thorn_martyr", "confessor", "dead_choir", "stone_guardian", "grave_worm",
	"mourner", "fallen_saint", "bell_ringer", "blind_monk",
]
const ENEMY_LANES := [1, 2, 0, 2, 0, 1, 3, 0, 2, 3, 0, 1, 2, 0, 3]
# Only the opening acolyte is exempt; the plan never creates a second one.
const ENEMY_CORE: Array[String] = ["acolyte", "possessed", "executioner", "faceless"]
const FOE_PLANS := {
	"cantor": ["acolyte", "", "blind_monk", "", "bell_ringer", "mourner", "", "confessor", "", "dead_choir"],
	"sexton": ["crypt_larva", "", "grave_worm", "bone_hound", "", "thorn_martyr", "", "carrion_crow", "", "executioner"],
	"warden": ["acolyte", "", "stone_guardian", "", "possessed", "blind_monk", "", "executioner", "", "fallen_saint"],
}
const BOSS_PLANS := {
	# The mourner stalls one lane; killing the acolyte can free the bell's bonus.
	"cantor": ["acolyte", "bell_ringer", "", "", "blind_monk", "dead_choir", "", "confessor", "", "possessed"],
	# Larva growth and buried attacks precede martyr deaths feeding the crow.
	"sexton": ["bone_hound", "", "thorn_martyr", "grave_worm", "", "carrion_crow", "", "executioner", "", "possessed"],
	# Establish a guarded front before execution and the late flying threat.
	"warden": ["blind_monk", "", "possessed", "", "", "executioner", "", "fallen_saint", "", "faceless"],
}
const FOE_LANES := {
	"cantor": [1, 0, 2, 0, 3, 1, 2, 1, 0, 3],
	"sexton": [0, 1, 2, 1, 3, 3, 0, 2, 1, 3],
	"warden": [1, 3, 2, 0, 3, 2, 1, 3, 0, 2],
}

enum Phase {
	DIVE_ENEMIES, PLAYER_HITS, RISE_ENEMIES, PLAYER_HOUNDS, ARRIVALS,
	DIVE_PLAYER, ENEMY_HITS, RISE_PLAYER, ENEMY_HOUNDS, GROWTH, DONE,
}

class Step:
	var kind: String = ""
	var enemy: bool = false
	var lane: int = -1
	var amount: int = 0
	var direct: bool = false
	var killed: bool = false
	var card_id: String = ""
	var target_lane: int = -1
	var retaliation: int = 0
	var attacker_killed: bool = false

class Traits:
	var bell := 0
	var feast := 0
	var age := 0
	var full_cycle := false
	var guarded := false
	var ran := false
	var returned := false

var hand: Array[String] = []
var lanes: Array[String] = ["", "", "", ""]
var enemies: Array[String] = ["", "", "", ""]
var intents: Array[String] = ["", "", "", ""]
var health: Array[int] = [0, 0, 0, 0]
var enemy_health: Array[int] = [0, 0, 0, 0]
var turn: int = 1
var balance: int = 0
var player_damage: int = 0
var result: int = 0
var resolving: bool = false
var needs_draw: bool = false
var _main: Array[String] = []
var _souls: Array[String] = []
var _player_traits: Array[Traits] = [null, null, null, null]
var _enemy_traits: Array[Traits] = [null, null, null, null]
var _buried: Array[bool] = [false, false]
var _phase := Phase.DIVE_ENEMIES
var _cursor := 0
var _leg := 0
var _pending_source := -1
var _pending_target := -1
var _foe: String = ""
var _chapter: int = 1
var _boss: bool = false
var _encounter: int = 0
var _opening_hand: Array[String] = []
var _local_cards := false
var boss_phase: int = 1
var threat: Dictionary = {}
var _phase_pending := false
var _special_pending := false
var _dead: Array[String] = []
var _returns := 0
var _elite := false


# The string carries the copy's identity and edits; no mutable global registry.
static func base_id(id: String) -> String:
	return id.get_slice("~", 0)


static func instance(id: String, token: String) -> String:
	return "%s~%s~0~0~0~0~0~" % [base_id(id), token]


static func _edits(id: String) -> Array:
	if not id.contains("~"):
		return [0, 0, 0, 0, 0, ""]
	var parts := id.split("~", true)
	return [int(parts[2]), int(parts[3]), int(parts[4]), int(parts[5]), int(parts[6]), parts[7]]


static func edit(id: String, attack: int = 0, life: int = 0, discount: int = 0,
		altar: bool = false, strip: bool = false, extra: String = "") -> String:
	var parts := id.split("~", true)
	if parts.size() != 8:
		return ""
	var changes := _edits(id)
	changes[0] += attack
	changes[1] += life
	changes[2] += discount
	changes[3] = maxi(changes[3], int(altar))
	if strip:
		changes[4] = 1
		changes[5] = ""
	if not extra.is_empty():
		changes[5] = extra if String(changes[5]).is_empty() else String(changes[5]) + "+" + extra
	return "%s~%s~%d~%d~%d~%d~%d~%s" % [
		parts[0], parts[1], changes[0], changes[1], changes[2],
		changes[3], changes[4], changes[5]]


static func modified(id: String) -> bool:
	return _edits(id) != [0, 0, 0, 0, 0, ""]


static func seals(id: String) -> Array[String]:
	var result: Array[String] = []
	if id.is_empty():
		return result
	var changes := _edits(id)
	if changes[4] == 0:
		var native := _native_seal(id)
		if not _seal_ability(native).is_empty() or native == "lost_soul":
			result.append(native)
	for seal in String(changes[5]).split("+", false):
		result.append(seal)
	return result


static func _native_seal(id: String) -> String:
	var base := base_id(id)
	return String(ChapterCards.ENTRIES[base].seal) if ChapterCards.ENTRIES.has(base) else base


static func flies(id: String) -> bool:
	for seal in seals(id):
		if seal in ["ash_moth", "carrion_crow", "fallen_saint", "crypt_imago"]:
			return true
	return false


static func mechanic(id: String) -> String:
	var all := seals(id)
	if not all.is_empty():
		return all[0]
	return _native_seal(id) if _edits(id)[4] == 0 else ""


static func has_seal(id: String, seal: String) -> bool:
	return seal in seals(id) or (_edits(id)[4] == 0 and seal == _native_seal(id))


static func is_sacrifice(id: String) -> bool:
	return has_seal(id, "lost_soul")


static func family(id: String) -> String:
	id = base_id(id)
	if ChapterCards.ENTRIES.has(id):
		return String(ChapterCards.ENTRIES[id].family)
	match id:
		"possessed", "executioner", "faceless", "thorn_martyr":
			return "Грешники"
		"acolyte", "bell_ringer", "blind_monk", "confessor":
			return "Духовенство"
		"lost_soul", "mourner", "dead_choir":
			return "Неупокоенные"
		"grave_worm", "ash_moth", "carrion_crow", "bone_hound", "crypt_larva", "crypt_imago":
			return "Порождения склепа"
		"stone_guardian", "fallen_saint":
			return "Осквернённые"
	return ""


static func ability(id: String) -> String:
	var text: Array[String] = []
	for seal in seals(id):
		var description := _seal_ability(seal)
		if not description.is_empty():
			text.append(description)
	return "\n".join(text)


static func _seal_ability(seal: String) -> String:
	match seal:
		"colony":
			return "Грибная нить — +1 к силе, пока рядом есть своя карта Грибницы; бонус не складывается."
		"armor":
			return "Панцирь — Каждый обычный удар наносит на 1 урон меньше, минимум 0; не спасает от Приговора."
		"penance":
			return "Покаяние — Пока существо ранено, его сила выше на 1."
		"bell_ringer":
			return "Перезвон — При звонке без соседей получает +2 к силе до конца хода."
		"grave_worm":
			return "Тлен — На время атак другой стороны зарывается и не блокирует удары."
		"mourner":
			return "Скорбь — Снижает силу существа напротив на 1, минимум до 0."
		"blind_monk":
			return "Прозрение — Перехватывает летунов на своей линии."
		"executioner":
			return "Приговор — При попадании убивает уже раненую цель."
		"stone_guardian":
			return "Дозор — Раз за фазу закрывает пустую линию наземного удара."
		"confessor":
			return "Искупление — Каждая своя жертва лечит его на 1, до исходного здоровья."
		"dead_choir":
			return "Хор — Атакует по двум диагоналям, на краю по одной."
		"fallen_saint":
			return "Кара — Полёт: бьёт напрямую, если на линии нет существа с Прозрением."
		"ash_moth", "crypt_imago":
			return "Полёт — Бьёт напрямую, если на линии нет существа с Прозрением."
		"carrion_crow":
			return "Пир падали — Полёт; +1 к силе за смерть другого существа, до +2."
		"bone_hound":
			return "Гон — В конце своей фазы переходит на свободную соседнюю линию, предпочитая правую."
		"thorn_martyr":
			return "Тернии — Получив удар, наносит нападавшему 1 даже при своей гибели, без цепных ответов."
		"crypt_larva":
			return "Окукливание — После двух пережитых полных ходов становится Крылатой скверной 3/2."
	return ""


func reset() -> void:
	_clear_battle()
	_souls.fill(ChapterCards.SACRIFICES[0])
	hand.assign([ChapterCards.SACRIFICES[0], "possessed", "acolyte", "bell_ringer"])
	_opening_hand.assign(hand)
	_reserve()
	_queue_intent()


func _clear_battle() -> void:
	_clear_boss()
	_foe = ""
	_chapter = 1
	_boss = false
	_encounter = 0
	_local_cards = false
	hand.clear()
	_opening_hand.clear()
	_main.clear()
	for row in [lanes, enemies, intents]:
		row.resize(LANES)
		row.fill("")
	for values in [health, enemy_health]:
		values.resize(LANES)
		values.fill(0)
	for states in [_player_traits, _enemy_traits]:
		states.resize(LANES)
		states.fill(null)
	_buried.fill(false)
	turn = 1
	balance = 0
	player_damage = 0
	result = 0
	resolving = false
	needs_draw = false
	_reset_phase()
	_souls.resize(5)


func _clear_boss(phase: int = 1) -> void:
	boss_phase = phase
	threat.clear()
	_phase_pending = false
	_special_pending = false
	_dead.clear()
	_returns = 0
	_elite = false


func _reset_phase() -> void:
	_phase = Phase.DIVE_ENEMIES
	_cursor = 0
	_leg = 0
	_clear_pending_hit()


func _clear_pending_hit() -> void:
	_pending_source = -1
	_pending_target = -1


func start_battle(deck: Array[String], foe: String, chapter: int, boss: bool,
		encounter: int = 0, rewards: Array[String] = [], legacy_deck: bool = false) -> void:
	var previous: Array[String] = []
	if result < 0:
		previous.assign(_opening_hand)
	_clear_battle()
	_foe = foe
	_chapter = clampi(chapter, 1, 3)
	_boss = boss
	_encounter = clampi(encounter, 0, 7)
	_local_cards = not legacy_deck
	_main.assign(deck)
	_main.shuffle()
	var sacrifice: String = ChapterCards.SACRIFICES[_chapter - 1]
	_souls.fill(sacrifice)
	hand.assign([sacrifice])
	# Reserve a real reward copy before dealing the starter core, including duplicates.
	var reward: String = "" if rewards.is_empty() else String(rewards.pick_random())
	if reward in _main:
		_main.erase(reward)
	else:
		reward = ""
	var opening_size := 4 + int(not reward.is_empty())
	# One affordable attacker is guaranteed; the rest is a real shuffled deal.
	var attacker := ""
	for id in _main:
		if cost(id) == 1 and base_attack(id) > 0:
			attacker = id
			break
	if attacker.is_empty() and not reward.is_empty() and cost(reward) == 1 and base_attack(reward) > 0:
		attacker = reward
		reward = ""
	if not attacker.is_empty():
		hand.append(attacker)
		_main.erase(attacker)
	while hand.size() < 4 and not _main.is_empty():
		hand.append(_main.pop_back())
	if not reward.is_empty():
		hand.append(reward)
	while hand.size() < opening_size and not _main.is_empty():
		hand.append(_main.pop_back())
	if hand == previous and not _main.is_empty():
		# Retry changes an actual dealt copy, without fabricating a card.
		var alternate := ""
		for id in _main:
			if id != hand[2]:
				alternate = id
				break
		if not alternate.is_empty():
			_main.erase(alternate)
			_main.append(hand[2])
			hand[2] = alternate
			_main.shuffle()
	_opening_hand.assign(hand)
	# Keep the early answer to flight available despite later reward dilution.
	for id in _main:
		if has_seal(id, "blind_monk") and cost(id) <= 1:
			_main.erase(id)
			_main.append(id)
			break
	if _boss:
		var front: String = {"cantor": "mourner", "sexton": "crypt_larva",
			"warden": "stone_guardian"}[_foe]
		if _local_cards:
			front = ChapterCards.BOSS_FRONTS[_chapter - 1][_foe]
		_place(true, (_intent_lane(1) + 2) % LANES, front)
	_queue_intent()


func set_elite() -> void:
	_elite = true
	intents.fill("")
	_queue_intent()
	# A visible second intention, not a hidden stat multiplier.
	var id: String = ChapterCards.ELITE_FRONTS[_chapter - 1]
	for lane in LANES:
		if intents[lane].is_empty():
			intents[lane] = id
			break


func _reserve() -> void:
	# The standalone prototype keeps its existing creature reserve.
	var pool: Array[String] = ChapterCards.LEGACY_POOL.duplicate()
	pool.erase("blind_monk")
	_main.clear()
	for index in 4:
		var weighted: Array[String] = []
		for id in pool:
			for weight in (3 if cost(id) == 1 else 1):
				weighted.append(id)
		var id: String = weighted.pick_random()
		_main.append(id)
		pool.erase(id)
	# pop_back(): the first main draw always answers the first flying intent.
	_main.append("blind_monk")


func remaining(deck: int) -> int:
	match deck:
		MAIN:
			return _main.size()
		SOULS:
			return _souls.size()
	return 0


func is_buried(enemy: bool) -> bool:
	return _buried[int(enemy)]


func draw(deck: int) -> String:
	if result != 0 or resolving or not needs_draw or remaining(deck) == 0:
		return ""
	var card_id: String = _main.pop_back() if deck == MAIN else _souls.pop_back()
	hand.append(card_id)
	needs_draw = false
	return card_id


func cost(card_id: String) -> int:
	return card_stats(card_id).x


func base_attack(card_id: String) -> int:
	return card_stats(card_id).y


func base_health(card_id: String) -> int:
	return card_stats(card_id).z


func attack_at(enemy: bool, lane: int) -> int:
	if lane < 0 or lane >= LANES:
		return 0
	var row := _row(enemy)
	if row[lane].is_empty():
		return 0
	var state := _trait(enemy, lane)
	var attack := base_attack(row[lane]) + state.bell + state.feast
	if has_seal(_row(not enemy)[lane], "mourner"):
		attack -= 1
	if has_seal(row[lane], "colony"):
		for next in [lane - 1, lane + 1]:
			if next >= 0 and next < LANES and family(row[next]) == "Грибница":
				attack += 1
				break
	if has_seal(row[lane], "penance") and _life(enemy)[lane] < base_health(row[lane]):
		attack += 1
	return maxi(0, attack)


func can_play(hand_index: int, lane: int, offerings: Array[int]) -> bool:
	if result != 0 or resolving or needs_draw:
		return false
	if hand_index < 0 or hand_index >= hand.size() or lane < 0 or lane >= LANES:
		return false
	var price := cost(hand[hand_index])
	if price < 0 or offerings.size() != price:
		return false
	var seen: Array[int] = []
	for offering in offerings:
		if offering < 0 or offering >= LANES:
			return false
		if lanes[offering].is_empty() or seen.has(offering):
			return false
		seen.append(offering)
	return lanes[lane].is_empty() or seen.has(lane)


func play(hand_index: int, lane: int, offerings: Array[int]) -> bool:
	if not can_play(hand_index, lane, offerings):
		return false
	var card_id: String = hand[hand_index]
	_sacrifice(false, offerings)
	_place(false, lane, card_id)
	hand.remove_at(hand_index)
	return true


func can_ring() -> bool:
	return result == 0 and not resolving and not needs_draw


func begin_turn_end() -> bool:
	if not can_ring():
		return false
	resolving = true
	_special_pending = boss_phase == 2 and not threat.is_empty()
	_reset_phase()
	for enemy in [false, true]:
		var row := _row(enemy)
		for lane in LANES:
			if row[lane].is_empty():
				continue
			var state := _trait(enemy, lane)
			state.bell = _bell_bonus(row, lane)
			state.full_cycle = has_seal(row[lane], "crypt_larva")
			state.guarded = false
			state.ran = false
	return true


func next_step() -> Step:
	if not resolving:
		return null
	if _phase_pending:
		_phase_pending = false
		boss_phase = 2
		_phase = Phase.DONE
		_clear_pending_hit()
		_announce_threat()
		var changed := Step.new()
		changed.kind = "phase"
		return changed
	if _special_pending:
		var special := _boss_action()
		if special != null:
			return special
		_special_pending = false
		threat.clear()
	if result != 0:
		return _finish_turn()
	while _phase < Phase.DONE:
		var step: Step = null
		match _phase:
			Phase.DIVE_ENEMIES:
				step = _burrow(true, true)
			Phase.PLAYER_HITS:
				step = _attack_step(false)
			Phase.RISE_ENEMIES:
				step = _burrow(true, false)
			Phase.PLAYER_HOUNDS:
				step = _run_hounds(false)
			Phase.ARRIVALS:
				step = _arrive()
			Phase.DIVE_PLAYER:
				step = _burrow(false, true)
			Phase.ENEMY_HITS:
				step = _attack_step(true)
			Phase.RISE_PLAYER:
				step = _burrow(false, false)
			Phase.ENEMY_HOUNDS:
				step = _run_hounds(true)
			Phase.GROWTH:
				step = _grow()
		if step != null:
			return step
		_phase += 1
		_cursor = 0
		_leg = 0
	return _finish_turn()


func _attack_step(enemy: bool) -> Step:
	var row := _row(enemy)
	if _pending_source >= 0:
		var source := _pending_source
		var target := _pending_target
		_clear_pending_hit()
		if not row[source].is_empty() and attack_at(enemy, source) > 0:
			return _hit(enemy, source, target)
	while _cursor < LANES:
		var source := _cursor
		if row[source].is_empty() or attack_at(enemy, source) == 0:
			_cursor += 1
			_leg = 0
			continue
		var targets: Array[int] = [source]
		if has_seal(row[source], "dead_choir"):
			targets.assign([source - 1, source + 1])
		if _leg >= targets.size():
			_cursor += 1
			_leg = 0
			continue
		var target := targets[_leg]
		_leg += 1
		if target < 0 or target >= LANES:
			continue
		# Only a genuinely empty slot can receive a guardian, never a buried worm.
		if not flies(row[source]) and _row(not enemy)[target].is_empty():
			var guard := _guardian(not enemy, target)
			if guard >= 0:
				_trait(not enemy, guard).guarded = true
				_pending_source = source
				_pending_target = target
				return _move_unit(not enemy, guard, target)
		return _hit(enemy, source, target)
	return null


func _hit(enemy: bool, lane: int, target: int) -> Step:
	var step := Step.new()
	step.kind = "hit"
	step.enemy = enemy
	step.lane = lane
	step.target_lane = target
	step.amount = attack_at(enemy, lane)
	step.card_id = _row(enemy)[lane]
	var victim: String = _row(not enemy)[target]
	var buried := has_seal(victim, "grave_worm") and _buried[int(not enemy)]
	step.direct = victim.is_empty() or buried or (flies(step.card_id) and not has_seal(victim, "blind_monk"))
	if step.direct:
		balance += -step.amount if enemy else step.amount
		if not enemy:
			player_damage += step.amount
		if balance >= LIMIT:
			if _boss and boss_phase == 1:
				balance = 0
				player_damage = 0
				_phase_pending = true
			else:
				result = 1
		elif balance <= -LIMIT:
			result = -1
	else:
		step.killed = _damage(not enemy, target, step.amount, has_seal(step.card_id, "executioner"))
		if has_seal(victim, "thorn_martyr"):
			step.retaliation = 1
			step.attacker_killed = _damage(enemy, lane, 1, false, false)
	return step


func _damage(enemy: bool, lane: int, amount: int, execute: bool = false,
		armored_hit: bool = true) -> bool:
	var row := _row(enemy)
	if row[lane].is_empty():
		return false
	var life := _life(enemy)
	var wounded := life[lane] < base_health(row[lane])
	if armored_hit and has_seal(row[lane], "armor"):
		amount = maxi(0, amount - 1)
	life[lane] = 0 if execute and wounded else maxi(0, life[lane] - amount)
	if life[lane] > 0:
		return false
	if enemy and _boss and _chapter == 2 and _returns < 2 and _dead.size() < 2 \
			and not _trait(enemy, lane).returned:
		_dead.append(row[lane])
	_erase(enemy, lane)
	_feast(1)
	return true


func _burrow(enemy: bool, dive: bool) -> Step:
	if _buried[int(enemy)] == dive:
		return null
	if dive:
		var found := false
		for id in _row(enemy):
			found = found or has_seal(id, "grave_worm")
		if not found:
			return null
	_buried[int(enemy)] = dive
	var step := Step.new()
	step.kind = "dive" if dive else "rise"
	step.enemy = enemy
	return step


func _arrive() -> Step:
	while _cursor < LANES:
		var lane := _cursor
		_cursor += 1
		if not intents[lane].is_empty() and enemies[lane].is_empty():
			var step := Step.new()
			step.kind = "arrive"
			step.enemy = true
			step.lane = lane
			step.card_id = intents[lane]
			_place(true, lane, step.card_id)
			intents[lane] = ""
			return step
	return null


func _run_hounds(enemy: bool) -> Step:
	var row := _row(enemy)
	while _cursor < LANES:
		var lane := _cursor
		_cursor += 1
		if not has_seal(row[lane], "bone_hound"):
			continue
		var state := _trait(enemy, lane)
		if state.ran:
			continue
		state.ran = true
		for target in [lane + 1, lane - 1]:
			if target >= 0 and target < LANES and row[target].is_empty():
				return _move_unit(enemy, lane, target)
	return null


func _grow() -> Step:
	while _cursor < LANES * 2:
		var enemy := _cursor >= LANES
		var lane := _cursor % LANES
		_cursor += 1
		if not has_seal(_row(enemy)[lane], "crypt_larva"):
			continue
		var state := _trait(enemy, lane)
		if not state.full_cycle:
			continue
		state.full_cycle = false
		state.age += 1
		if state.age >= 2:
			# Replacement, not a death: fresh 3/2 form without feeding crows.
			var evolved := "crypt_imago"
			var original: String = _row(enemy)[lane]
			if original.contains("~"):
				evolved = instance("crypt_imago", original.get_slice("~", 1))
				for seal in seals(original):
					if seal != "crypt_larva" and not _seal_ability(seal).is_empty():
						evolved = edit(evolved, 0, 0, 0, false, false, seal)
			_place(enemy, lane, evolved)
			_trait(enemy, lane).returned = state.returned
			var step := Step.new()
			step.kind = "evolve"
			step.enemy = enemy
			step.lane = lane
			step.card_id = evolved
			return step
	return null


func _guardian(enemy: bool, target: int) -> int:
	var best := -1
	for lane in LANES:
		if has_seal(_row(enemy)[lane], "stone_guardian") and not _trait(enemy, lane).guarded:
			if best < 0 or absi(lane - target) < absi(best - target):
				best = lane
	return best


func _move_unit(enemy: bool, lane: int, target: int) -> Step:
	var row := _row(enemy)
	var life := _life(enemy)
	var states := _states(enemy)
	var state := _trait(enemy, lane)
	row[target] = row[lane]
	life[target] = life[lane]
	states[target] = state
	row[lane] = ""
	life[lane] = 0
	states[lane] = null
	if not enemy and threat.get("kind") == "sentence" and lane in threat.lanes:
		threat.clear()
	var step := Step.new()
	step.kind = "move"
	step.enemy = enemy
	step.lane = lane
	step.target_lane = target
	step.card_id = row[target]
	return step


func _sacrifice(enemy: bool, offerings: Array[int]) -> void:
	for lane in offerings:
		_erase(enemy, lane)
	# Clear the whole payment before notifying survivors; a dying crow never feeds.
	_feast(offerings.size())
	var row := _row(enemy)
	var life := _life(enemy)
	for lane in LANES:
		if has_seal(row[lane], "confessor"):
			life[lane] = mini(base_health(row[lane]), life[lane] + offerings.size())
	if not enemy:
		_clear_healed_sentence()


func _clear_healed_sentence() -> void:
	if threat.get("kind") != "sentence":
		return
	var target: int = threat.lanes[0]
	if lanes[target] != threat.card or health[target] >= base_health(lanes[target]):
		threat.clear()


func _feast(deaths: int) -> void:
	if deaths == 0:
		return
	for enemy in [false, true]:
		for lane in LANES:
			if has_seal(_row(enemy)[lane], "carrion_crow"):
				var state := _trait(enemy, lane)
				state.feast = mini(2, state.feast + deaths)


func _place(enemy: bool, lane: int, id: String) -> void:
	_row(enemy)[lane] = id
	_life(enemy)[lane] = base_health(id)
	_states(enemy)[lane] = Traits.new()


func _erase(enemy: bool, lane: int) -> void:
	if not enemy and threat.get("kind") == "sentence" and lane in threat.lanes:
		threat.clear()
	_row(enemy)[lane] = ""
	_life(enemy)[lane] = 0
	_states(enemy)[lane] = null


func _finish_turn() -> Step:
	for enemy in [false, true]:
		for state in _states(enemy):
			if state != null:
				state.bell = 0
				state.full_cycle = false
	_buried.fill(false)
	_clear_pending_hit()
	resolving = false
	needs_draw = false
	if result == 0:
		turn += 1
		_queue_intent()
		needs_draw = remaining(MAIN) + remaining(SOULS) > 0
		if boss_phase == 2 and threat.is_empty():
			_announce_threat()
	var step := Step.new()
	step.kind = "done"
	return step


func _announce_threat() -> void:
	if not _boss or boss_phase != 2 or not threat.is_empty():
		return
	var targets: Array[int] = []
	match _chapter:
		1:
			var sources: Array[int] = []
			for lane in LANES:
				if not enemies[lane].is_empty():
					sources.append(lane)
				elif lanes[lane].is_empty() and targets.size() < 2:
					targets.append(lane)
			if not targets.is_empty() and not sources.is_empty():
				targets.resize(mini(targets.size(), sources.size()))
				sources.resize(targets.size())
				threat = {"kind": "hunt", "lanes": targets, "sources": sources,
					"text": "Загон: перед ударами следующего звонка звери займут отмеченные свободные места. Перекрой их своими картами."}
		2:
			if _returns >= 2 or _dead.is_empty():
				return
			for lane in LANES:
				if enemies[lane].is_empty():
					targets.append(lane)
					break
			if not targets.is_empty():
				threat = {"kind": "return", "lanes": targets, "card": _dead[0],
					"text": "Последний звон: перед ударами вернётся показанный павший с 1 здоровьем. Не больше двух возвратов, вернувшиеся не воскресают снова."}
		3:
			for lane in LANES:
				if not lanes[lane].is_empty() and health[lane] < base_health(lanes[lane]):
					targets.append(lane)
					threat = {"kind": "sentence", "lanes": targets, "card": lanes[lane],
						"text": "Приговор: перед ударами погибнет отмеченная раненая карта. Вылечи её, отдай в жертву или помилуй ценой другого своего существа."}
					break


func pardon(lane: int) -> bool:
	if not can_ring() or threat.get("kind") != "sentence" or lane < 0 or lane >= LANES \
			or lane in threat.lanes or lanes[lane].is_empty():
		return false
	var target: int = threat.lanes[0]
	if lanes[target] != threat.card or health[target] >= base_health(lanes[target]):
		return false
	var payment: Array[int] = [lane]
	_sacrifice(false, payment)
	threat.clear()
	return true


func _boss_action() -> Step:
	if threat.is_empty():
		return null
	var targets: Array = threat.lanes
	match threat.kind:
		"hunt":
			while not targets.is_empty():
				var target: int = targets.pop_front()
				var source: int = threat.sources.pop_front()
				if lanes[target].is_empty() and enemies[target].is_empty() and not enemies[source].is_empty():
					if targets.is_empty():
						threat.clear()
					return _move_unit(true, source, target)
		"return":
			var target: int = targets[0]
			var card: String = threat.card
			threat.clear()
			if _returns < 2 and enemies[target].is_empty() and card in _dead:
				_dead.erase(card)
				_returns += 1
				_place(true, target, card)
				enemy_health[target] = 1
				_trait(true, target).returned = true
				var arrival := Step.new()
				arrival.kind = "arrive"
				arrival.enemy = true
				arrival.lane = target
				arrival.card_id = card
				return arrival
		"sentence":
			var target: int = targets[0]
			var card: String = threat.card
			threat.clear()
			if lanes[target] == card and health[target] < base_health(card):
				var sentence := Step.new()
				sentence.kind = "sentence"
				sentence.lane = target
				sentence.card_id = card
				sentence.killed = true
				_erase(false, target)
				_feast(1)
				return sentence
	return null


func _queue_intent() -> void:
	var id := "faceless"
	var preferred := (turn - 1) % LANES
	if not _foe.is_empty() and _local_cards:
		var plan: Array = (ChapterCards.BOSS_PLANS if _boss else ChapterCards.PLANS)[_chapter - 1][_foe]
		if _elite:
			plan = ChapterCards.ELITE_PLANS[_chapter - 1]
		id = String(plan[turn - 1]) if turn <= plan.size() else _pressure()
		# Bosses retain the same readable gaps, with a second midgame push.
		if _boss and turn == 7:
			id = String(ChapterCards.PRESSURE[_chapter - 1][0])
		if id.is_empty():
			return
		preferred = _intent_lane(turn)
	elif not _foe.is_empty():
		var plan: Array = BOSS_PLANS[_foe] if _boss else FOE_PLANS[_foe]
		if turn <= plan.size():
			id = plan[turn - 1]
			if turn == 1 and not _boss:
				var openings: Dictionary = {
					"cantor": ["acolyte", "blind_monk", "confessor"],
					"sexton": ["crypt_larva", "bone_hound", "thorn_martyr"],
					"warden": ["acolyte", "possessed", "stone_guardian"],
				}
				id = openings[_foe][_chapter - 1]
			# Preserve the opening breathing room in every chapter.
			if turn == 7 and _chapter >= 2:
				id = "possessed"
			elif turn == 9 and _chapter == 3:
				id = "executioner"
		elif turn < 17 - (_chapter - 1) * 2:
			id = "" if _chapter == 1 and turn % 2 == 0 else "executioner"
		if id.is_empty():
			return
		preferred = _intent_lane(turn)
	elif turn <= ENEMY_PLAN.size():
		id = ENEMY_PLAN[turn - 1]
		preferred = ENEMY_LANES[turn - 1]
	# The prototype keeps its original cap. Run encounters allow ground ability
	# combinations, but never stack airborne/buried threats into score loops.
	if _foe.is_empty() and id not in ENEMY_CORE:
		for row in [enemies, intents]:
			for other in row:
				if not other.is_empty() and other not in ENEMY_CORE:
					id = "possessed" if turn <= 3 else ("executioner" if turn <= 7 else "faceless")
	elif not _foe.is_empty():
		# One guardian/chorister is a tactic; duplicated tanks stall small decks.
		if mechanic(id) not in ENEMY_CORE and (id in enemies or id in intents):
			id = String(ChapterCards.PRESSURE[_chapter - 1][0 if turn <= 8 else 1]) \
					if _local_cards else ("possessed" if turn <= 8 else "executioner")
		var aerial: Array[String] = ["ash_moth", "carrion_crow", "fallen_saint",
			"crypt_larva", "crypt_imago"]
		if mechanic(id) in aerial or has_seal(id, "grave_worm"):
			var evasive: Array = ["grave_worm"] if has_seal(id, "grave_worm") else aerial
			for row in [enemies, intents]:
				for other in row:
					if mechanic(other) in evasive:
						id = String(ChapterCards.PRESSURE[_chapter - 1][0]) if _local_cards \
								else ("possessed" if turn <= 8 else "executioner")
	# Honour the scheduled lane, even behind its occupied front. Spill only if
	# that reserve is already occupied; this also leaves room for early growth.
	if intents[preferred].is_empty():
		intents[preferred] = id
		return
	for waiting in [false, true]:
		for offset in LANES:
			var lane := (preferred + offset) % LANES
			if intents[lane].is_empty() and (waiting or enemies[lane].is_empty()):
				intents[lane] = id
				return


func _pressure() -> String:
	var tier := 0 if turn <= 8 else (1 if turn < 17 - (_chapter - 1) * 2 else 2)
	if turn > 10 and turn < 17 - (_chapter - 1) * 2 and turn % 2 == 0:
		return ""
	return String(ChapterCards.PRESSURE[_chapter - 1][tier])


func _intent_lane(at_turn: int) -> int:
	var priorities: Array = FOE_LANES[_foe]
	var lane := (int(priorities[(at_turn - 1) % priorities.size()]) + _encounter) % LANES
	return LANES - 1 - lane if _encounter >= 4 else lane


func _bell_bonus(row: Array[String], lane: int) -> int:
	if not has_seal(row[lane], "bell_ringer"):
		return 0
	if lane > 0 and not row[lane - 1].is_empty():
		return 0
	if lane + 1 < LANES and not row[lane + 1].is_empty():
		return 0
	return 2


func _row(enemy: bool) -> Array[String]:
	return enemies if enemy else lanes


func _life(enemy: bool) -> Array[int]:
	return enemy_health if enemy else health


func _states(enemy: bool) -> Array[Traits]:
	return _enemy_traits if enemy else _player_traits


func _trait(enemy: bool, lane: int) -> Traits:
	var states := _states(enemy)
	if states[lane] == null:
		states[lane] = Traits.new()
	return states[lane]


# Components: cost, base attack, base health.
static func card_stats(card_id: String) -> Vector3i:
	var stats: Vector3i = STATS.get(base_id(card_id), Vector3i(-1, 0, 0))
	var changes := _edits(card_id)
	return Vector3i(stats.x - changes[2], stats.y + changes[0], stats.z + changes[1])


func snapshot() -> Dictionary:
	var data := {
		"hand": hand.duplicate(), "lanes": lanes.duplicate(), "enemies": enemies.duplicate(),
		"intents": intents.duplicate(), "health": health.duplicate(),
		"enemy_health": enemy_health.duplicate(), "main": _main.duplicate(),
		"souls": _souls.duplicate(), "turn": turn, "balance": balance,
		"player_damage": player_damage, "result": result, "resolving": resolving,
		"needs_draw": needs_draw, "phase": int(_phase), "cursor": _cursor, "leg": _leg,
		"pending_source": _pending_source, "pending_target": _pending_target,
		"buried": _buried.duplicate(), "foe": _foe, "chapter": _chapter, "boss": _boss,
		"encounter": _encounter,
		"opening_hand": _opening_hand.duplicate(),
		"local_cards": _local_cards,
		"boss_phase": boss_phase, "threat": threat.duplicate(true),
		"phase_pending": _phase_pending, "special_pending": _special_pending,
		"dead": _dead.duplicate(), "returns": _returns, "elite": _elite,
	}
	for side in [false, true]:
		var packed: Array = []
		for state in _states(side):
			packed.append(null if state == null else [
				state.bell, state.feast, state.age, state.full_cycle,
				state.guarded, state.ran, state.returned,
			])
		data["enemy_traits" if side else "player_traits"] = packed
	return data


# Validate the entire snapshot before changing the live model.
func restore_snapshot(data: Dictionary) -> bool:
	if not valid_snapshot(data):
		return false
	_apply_snapshot(data)
	return true


static func valid_snapshot(data: Dictionary) -> bool:
	for key in ["hand", "lanes", "enemies", "intents", "main", "souls", "opening_hand"]:
		if not valid_cards(data.get(key), key in ["lanes", "enemies", "intents"]):
			return false
	if data.opening_hand.size() < 4 or data.opening_hand.size() > 5:
		return false
	for key in ["lanes", "enemies", "intents", "health", "enemy_health",
			"player_traits", "enemy_traits"]:
		if not data.get(key) is Array or data[key].size() != LANES:
			return false
	for key in ["resolving", "needs_draw", "boss"]:
		if not data.get(key) is bool:
			return false
	if not data.get("buried") is Array or data.buried.size() != 2:
		return false
	for value in data.buried:
		if not value is bool:
			return false
	var ranges := {
		"turn": [1, 100000], "balance": [-64, 64], "player_damage": [0, 1000000],
		"result": [-1, 1], "phase": [0, Phase.DONE], "cursor": [0, LANES * 2],
		"leg": [0, 2], "pending_source": [-1, LANES - 1],
		"pending_target": [-1, LANES - 1], "chapter": [1, 3],
		"encounter": [0, 7],
	}
	for key in ranges:
		if not valid_int(data.get(key), ranges[key][0], ranges[key][1]):
			return false
	if not data.get("foe") is String or (data.foe != "" and not FOE_PLANS.has(data.foe)):
		return false
	if data.has("local_cards") and not data.local_cards is bool:
		return false
	if data.has("boss_phase"):
		if not valid_int(data.boss_phase, 1, 2) or not valid_int(data.get("returns"), 0, 2) \
				or not valid_cards(data.get("dead")) or not data.get("threat") is Dictionary:
			return false
		if data.dead.size() > 2:
			return false
		for key in ["phase_pending", "special_pending", "elite"]:
			if not data.get(key) is bool:
				return false
		if (data.boss_phase == 2 or data.phase_pending) and not data.boss:
			return false
		if data.phase_pending and (data.boss_phase != 1 or not data.resolving \
				or data.balance != 0 or data.player_damage != 0):
			return false
		if data.boss and data.result == 1 and data.boss_phase != 2:
			return false
		if not _valid_threat(data.threat, data.chapter):
			return false
		if not data.threat.is_empty() and (not data.boss or data.boss_phase != 2):
			return false
		if data.special_pending and (not data.resolving or data.boss_phase != 2):
			return false
		if not data.boss and (not data.dead.is_empty() or data.returns != 0):
			return false
		if data.chapter != 2 and (not data.dead.is_empty() or data.returns != 0):
			return false
		for id: String in data.dead:
			if id.contains("~") or is_sacrifice(id):
				return false
		if not data.threat.is_empty():
			match data.threat.kind:
				"sentence":
					if data.lanes[data.threat.lanes[0]] != data.threat.card:
						return false
				"return":
					if data.threat.card not in data.dead or data.returns >= 2:
						return false
	if data.player_damage - data.balance < 0 or (data.resolving and data.needs_draw):
		return false
	if data.result == 0 and absi(data.balance) >= LIMIT:
		return false
	if (data.result == 1 and data.balance < LIMIT) or (data.result == -1 and data.balance > -LIMIT):
		return false
	if (data.pending_source < 0) != (data.pending_target < 0):
		return false
	for id in data.souls:
		if id != "lost_soul" and id != ChapterCards.SACRIFICES[data.chapter - 1]:
			return false
	for side in [false, true]:
		var row: Array = data.enemies if side else data.lanes
		var life: Array = data.enemy_health if side else data.health
		var states: Array = data.enemy_traits if side else data.player_traits
		if not _valid_snapshot_row(row, life, states):
			return false
	return true


static func _valid_snapshot_row(row: Array, life: Array, states: Array) -> bool:
	for lane in LANES:
		if not valid_int(life[lane], 0, 24):
			return false
		if row[lane].is_empty():
			if life[lane] != 0 or states[lane] != null:
				return false
			continue
		if life[lane] < 1 or life[lane] > card_stats(row[lane]).z:
			return false
		if not _valid_traits(states[lane]):
			return false
	return true


static func _valid_traits(state: Variant) -> bool:
	if not state is Array or state.size() not in [6, 7]:
		return false
	if not valid_int(state[0], 0, 2) or not valid_int(state[1], 0, 2) \
			or not valid_int(state[2], 0, 1):
		return false
	for index in range(3, state.size()):
		if not state[index] is bool:
			return false
	return true


func _apply_snapshot(data: Dictionary) -> void:
	hand.assign(data.hand)
	_opening_hand.assign(data.opening_hand)
	lanes.assign(data.lanes)
	enemies.assign(data.enemies)
	intents.assign(data.intents)
	health.assign(data.health)
	enemy_health.assign(data.enemy_health)
	_main.assign(data.main)
	_souls.assign(data.souls)
	_buried.assign(data.buried)
	turn = data.turn
	balance = data.balance
	player_damage = data.player_damage
	result = data.result
	resolving = data.resolving
	needs_draw = data.needs_draw
	_phase = data.phase
	_cursor = data.cursor
	_leg = data.leg
	_pending_source = data.pending_source
	_pending_target = data.pending_target
	_foe = data.foe
	_chapter = data.chapter
	_boss = data.boss
	_encounter = data.encounter
	_local_cards = data.get("local_cards", false)
	_clear_boss(2 if _boss and result == 1 else 1)
	if data.has("boss_phase"):
		boss_phase = data.boss_phase
		threat = data.threat.duplicate(true)
		_phase_pending = data.phase_pending
		_special_pending = data.special_pending
		_dead.assign(data.dead)
		_returns = data.returns
		_elite = data.elite
		_clear_healed_sentence()
	for side in [false, true]:
		var packed: Array = data.enemy_traits if side else data.player_traits
		_apply_traits(packed, _states(side))


static func _apply_traits(packed: Array, states: Array[Traits]) -> void:
	for lane in LANES:
		states[lane] = null
		if packed[lane] == null:
			continue
		var state := Traits.new()
		state.bell = packed[lane][0]
		state.feast = packed[lane][1]
		state.age = packed[lane][2]
		state.full_cycle = packed[lane][3]
		state.guarded = packed[lane][4]
		state.ran = packed[lane][5]
		state.returned = packed[lane][6] if packed[lane].size() == 7 else false
		states[lane] = state


static func valid_cards(value: Variant, empty: bool = false) -> bool:
	if not value is Array or value.size() > 512:
		return false
	for id in value:
		if not id is String or (not valid_card(id) and not (empty and id.is_empty())):
			return false
	return true


static func valid_card(id: String) -> bool:
	if STATS.has(id):
		return true
	var parts := id.split("~", true)
	if parts.size() != 8 or not STATS.has(parts[0]) or parts[1].is_empty() or parts[1].length() > 40:
		return false
	if not parts[1].is_valid_identifier():
		return false
	for index in range(2, 7):
		if not parts[index].is_valid_int() or str(int(parts[index])) != parts[index]:
			return false
	var changes := _edits(id)
	if changes[0] < 0 or changes[0] > 9 or changes[1] < -2 or changes[1] > 12 \
			or changes[2] < 0 or changes[2] > 2 or changes[3] not in [0, 1] or changes[4] not in [0, 1]:
		return false
	var stats: Vector3i = STATS[parts[0]]
	if stats.z + changes[1] < 1 or stats.x - changes[2] < (0 if parts[0] == "crypt_imago" else 1):
		return false
	for seal in String(changes[5]).split("+", false):
		if _seal_ability(seal).is_empty():
			return false
	if "+".join(String(changes[5]).split("+", false)) != changes[5]:
		return false
	var all := seals(id)
	if all.size() > 2:
		return false
	if all.size() == 2 and not compatible(all[0], all[1]):
		return false
	return true


static func compatible(first: String, second: String) -> bool:
	if first == second:
		return false
	var flying := ["ash_moth", "crypt_imago", "carrion_crow", "fallen_saint"]
	if first in flying and second in flying:
		return false
	if (first == "crypt_larva" and second in flying) or (second == "crypt_larva" and first in flying):
		return false
	for pair in [["grave_worm", "stone_guardian"], ["grave_worm", "blind_monk"],
			["crypt_larva", "stone_guardian"]]:
		if first in pair and second in pair:
			return false
	return true


static func _valid_threat(value: Dictionary, chapter: int) -> bool:
	if value.is_empty():
		return true
	if value.get("kind") != ["hunt", "return", "sentence"][chapter - 1] \
			or not value.get("text") is String or not value.get("lanes") is Array \
			or value.lanes.is_empty() or value.lanes.size() > 2:
		return false
	var seen: Array[int] = []
	for lane in value.lanes:
		if not valid_int(lane, 0, 3) or lane in seen:
			return false
		seen.append(lane)
	if value.kind == "hunt":
		if not value.get("sources") is Array or value.sources.size() != value.lanes.size():
			return false
		seen.clear()
		for lane in value.sources:
			if not valid_int(lane, 0, 3) or lane in seen or lane in value.lanes:
				return false
			seen.append(lane)
	else:
		if value.lanes.size() != 1 or not value.get("card") is String or not valid_card(value.card):
			return false
	return true


static func valid_int(value: Variant, minimum: int, maximum: int) -> bool:
	return value is int and value >= minimum and value <= maximum
