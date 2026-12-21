extends RefCounted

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
}
const MAIN_POOL: Array[String] = [
	"possessed", "bell_ringer", "acolyte", "grave_worm", "mourner", "blind_monk",
	"executioner", "stone_guardian", "confessor", "faceless", "dead_choir",
	"fallen_saint", "ash_moth", "carrion_crow", "bone_hound", "thorn_martyr", "crypt_larva",
]
const ENEMY_PLAN: Array[String] = [
	"acolyte", "ash_moth", "possessed", "carrion_crow", "bone_hound", "crypt_larva",
	"thorn_martyr", "confessor", "dead_choir", "stone_guardian", "grave_worm",
	"mourner", "fallen_saint", "bell_ringer", "blind_monk",
]
const ENEMY_LANES := [1, 2, 0, 2, 0, 1, 3, 0, 2, 3, 0, 1, 2, 0, 3]
# Only the opening acolyte is exempt; the plan never creates a second one.
const ENEMY_CORE: Array[String] = ["acolyte", "possessed", "executioner", "faceless"]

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

var hand: Array[String] = []
var lanes: Array[String] = ["", "", "", ""]
var enemies: Array[String] = ["", "", "", ""]
var intents: Array[String] = ["", "", "", ""]
var health: Array[int] = [0, 0, 0, 0]
var enemy_health: Array[int] = [0, 0, 0, 0]
var turn: int = 1
var balance: int = 0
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


static func flies(id: String) -> bool:
	return id in ["ash_moth", "carrion_crow", "fallen_saint", "crypt_imago"]


static func family(id: String) -> String:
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
	match id:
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
			return "Кара — Полёт: бьёт напрямую, если на пути нет Слепого монаха."
		"ash_moth", "crypt_imago":
			return "Полёт — Бьёт напрямую, если на пути нет Слепого монаха."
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
	hand.assign(["lost_soul", "possessed", "acolyte", "bell_ringer"])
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
	result = 0
	resolving = false
	needs_draw = false
	_phase = Phase.DIVE_ENEMIES
	_cursor = 0
	_leg = 0
	_pending_source = -1
	_pending_target = -1
	_reserve()
	_souls.resize(5)
	_souls.fill("lost_soul")
	_queue_intent()


func _reserve() -> void:
	var pool: Array[String] = MAIN_POOL.duplicate()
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


func draw(deck: int) -> String:
	if result != 0 or resolving or not needs_draw or remaining(deck) == 0:
		return ""
	var card_id: String = _main.pop_back() if deck == MAIN else _souls.pop_back()
	hand.append(card_id)
	needs_draw = false
	return card_id


func cost(card_id: String) -> int:
	return _stats(card_id).x


func base_attack(card_id: String) -> int:
	return _stats(card_id).y


func base_health(card_id: String) -> int:
	return _stats(card_id).z


func attack_at(enemy: bool, lane: int) -> int:
	if lane < 0 or lane >= LANES:
		return 0
	var row := _row(enemy)
	if row[lane].is_empty():
		return 0
	var state := _trait(enemy, lane)
	var attack := base_attack(row[lane]) + state.bell + state.feast
	if _row(not enemy)[lane] == "mourner":
		attack -= 1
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
	_phase = Phase.DIVE_ENEMIES
	_cursor = 0
	_leg = 0
	_pending_source = -1
	_pending_target = -1
	for enemy in [false, true]:
		var row := _row(enemy)
		for lane in LANES:
			if row[lane].is_empty():
				continue
			var state := _trait(enemy, lane)
			state.bell = _bell_bonus(row, lane)
			state.full_cycle = row[lane] == "crypt_larva"
			state.guarded = false
			state.ran = false
	return true


func next_step() -> Step:
	if not resolving:
		return null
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
		_pending_source = -1
		_pending_target = -1
		if not row[source].is_empty() and attack_at(enemy, source) > 0:
			return _hit(enemy, source, target)
	while _cursor < LANES:
		var source := _cursor
		if row[source].is_empty() or attack_at(enemy, source) == 0:
			_cursor += 1
			_leg = 0
			continue
		var targets: Array[int] = [source]
		if row[source] == "dead_choir":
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
	var buried := victim == "grave_worm" and _buried[int(not enemy)]
	step.direct = victim.is_empty() or buried or (flies(step.card_id) and victim != "blind_monk")
	if step.direct:
		balance += -step.amount if enemy else step.amount
		if balance >= LIMIT:
			result = 1
		elif balance <= -LIMIT:
			result = -1
	else:
		step.killed = _damage(not enemy, target, step.amount, step.card_id == "executioner")
		if victim == "thorn_martyr":
			step.retaliation = 1
			step.attacker_killed = _damage(enemy, lane, 1)
	return step


func _damage(enemy: bool, lane: int, amount: int, execute: bool = false) -> bool:
	var row := _row(enemy)
	if row[lane].is_empty():
		return false
	var life := _life(enemy)
	var wounded := life[lane] < base_health(row[lane])
	life[lane] = 0 if execute and wounded else maxi(0, life[lane] - amount)
	if life[lane] > 0:
		return false
	_erase(enemy, lane)
	_feast(1)
	return true


func _burrow(enemy: bool, dive: bool) -> Step:
	if _buried[int(enemy)] == dive:
		return null
	if dive and not _row(enemy).has("grave_worm"):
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
		if row[lane] != "bone_hound":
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
		if _row(enemy)[lane] != "crypt_larva":
			continue
		var state := _trait(enemy, lane)
		if not state.full_cycle:
			continue
		state.full_cycle = false
		state.age += 1
		if state.age >= 2:
			# Replacement, not a death: fresh 3/2 form without feeding crows.
			_place(enemy, lane, "crypt_imago")
			var step := Step.new()
			step.kind = "evolve"
			step.enemy = enemy
			step.lane = lane
			step.card_id = "crypt_imago"
			return step
	return null


func _guardian(enemy: bool, target: int) -> int:
	var best := -1
	for lane in LANES:
		if _row(enemy)[lane] == "stone_guardian" and not _trait(enemy, lane).guarded:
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
		if row[lane] == "confessor":
			life[lane] = mini(base_health("confessor"), life[lane] + offerings.size())


func _feast(deaths: int) -> void:
	if deaths == 0:
		return
	for enemy in [false, true]:
		for lane in LANES:
			if _row(enemy)[lane] == "carrion_crow":
				var state := _trait(enemy, lane)
				state.feast = mini(2, state.feast + deaths)


func _place(enemy: bool, lane: int, id: String) -> void:
	_row(enemy)[lane] = id
	_life(enemy)[lane] = base_health(id)
	_states(enemy)[lane] = Traits.new()


func _erase(enemy: bool, lane: int) -> void:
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
	_pending_source = -1
	_pending_target = -1
	resolving = false
	needs_draw = false
	if result == 0:
		turn += 1
		_queue_intent()
		needs_draw = remaining(MAIN) + remaining(SOULS) > 0
	var step := Step.new()
	step.kind = "done"
	return step


func _queue_intent() -> void:
	var id := "faceless"
	var preferred := (turn - 1) % LANES
	if turn <= ENEMY_PLAN.size():
		id = ENEMY_PLAN[turn - 1]
		preferred = ENEMY_LANES[turn - 1]
	# A single non-core enemy (including its reserve) prevents air/air score loops
	# and passive fronts. The sole opening acolyte cannot sustain positive damage
	# against it forever; late reinforcements are exclusively ground attackers 4/4.
	if id not in ENEMY_CORE:
		for row in [enemies, intents]:
			for other in row:
				if not other.is_empty() and other not in ENEMY_CORE:
					id = "possessed" if turn <= 3 else ("executioner" if turn <= 7 else "faceless")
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


func _bell_bonus(row: Array[String], lane: int) -> int:
	if row[lane] != "bell_ringer":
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


func _stats(card_id: String) -> Vector3i:
	return STATS.get(card_id, Vector3i(-1, 0, 0))
