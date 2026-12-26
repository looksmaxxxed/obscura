extends Node3D

const CardTable := preload("res://scripts/card_table.gd")
const CardMotion := preload("res://scripts/card_motion.gd")
const HostVoice := preload("res://scripts/host_voice.gd")
const SAMPLE_RATE := 22050
const VARIATIONS := 3
# Seconds, body Hz, downward sweep, body/grain/air levels, decay, pulse Hz, attack.
# Original noise/modal synthesis for the unchanged combat cues.
const TEXTURES := {
	"swish": [0.26, 90.0, 30.0, 0.04, 0.24, 0.65, 5.0, 0.0, 0.035],
	"wing": [0.34, 74.0, 14.0, 0.06, 0.35, 0.40, 4.0, 28.0, 0.025],
	"heave": [0.38, 66.0, 28.0, 0.24, 0.50, 0.22, 5.0, 0.0, 0.045],
	"whisper": [0.42, 138.0, 23.0, 0.16, 0.12, 0.37, 3.8, 7.0, 0.055],
	"impact": [0.17, 154.0, 100.0, 0.55, 0.40, 0.18, 30.0, 0.0, 0.002],
	"heavy": [0.38, 76.0, 42.0, 0.66, 0.50, 0.12, 17.0, 0.0, 0.003],
	"wound": [0.29, 112.0, 32.0, 0.15, 0.65, 0.34, 12.0, 43.0, 0.003],
	"tear": [0.36, 185.0, 35.0, 0.03, 0.55, 0.72, 7.0, 67.0, 0.003],
	"ash": [0.88, 98.0, 20.0, 0.06, 0.24, 0.42, 4.5, 11.0, 0.075],
	"offering": [0.66, 102.0, -55.0, 0.25, 0.40, 0.28, 4.0, 13.0, 0.025],
	"thorn": [0.23, 320.0, 220.0, 0.15, 0.50, 0.65, 22.0, 84.0, 0.002],
	"scrape": [0.72, 63.0, 8.0, 0.20, 0.80, 0.20, 2.0, 37.0, 0.035],
	"scuttle": [0.46, 136.0, 27.0, 0.18, 0.55, 0.30, 3.0, 18.0, 0.020],
	"earth": [0.46, 60.0, 22.0, 0.18, 0.75, 0.25, 5.0, 23.0, 0.025],
	"unfold": [0.65, 142.0, -70.0, 0.15, 0.50, 0.45, 3.0, 32.0, 0.035],
	"intercept": [0.29, 224.0, 110.0, 0.25, 0.45, 0.38, 16.0, 0.0, 0.003],
	"arrival": [0.23, 130.0, 60.0, 0.30, 0.45, 0.30, 19.0, 0.0, 0.003],
	"resonate": [0.48, 116.0, 9.0, 0.35, 0.22, 0.15, 8.0, 15.0, 0.006],
	"burn": [0.18, 0.0, 0.0, 0.0, 0.34, 0.13, 16.0, 0.0, 0.004],
	"dust": [0.34, 0.0, 0.0, 0.0, 0.22, 0.11, 9.0, 0.0, 0.060],
}

# Preserve the original seed identity after retiring four synthetic recipes.
const SYNTH_IDS := {
	"swish": 0, "wing": 1, "heave": 2, "whisper": 3,
	"impact": 4, "heavy": 5, "wound": 6, "tear": 7,
	"ash": 8, "offering": 9, "thorn": 10, "scrape": 11,
	"scuttle": 12, "earth": 13, "unfold": 14, "intercept": 15,
	"arrival": 16, "resonate": 17, "burn": 19, "dust": 20,
}
# Independent seed space: adding ritual/UI textures never renumbers combat noise.
# Seed, seconds, modal Hz, sweep, body/grain/air, decay, pulse Hz, attack.
const RITUAL_TEXTURES := {
	"bone_step": [1, 0.115, 1240.0, 330.0, 0.26, 0.22, 0.08, 48.0, 0.0, 0.0015],
	"brass_sole": [2, 0.19, 960.0, -170.0, 0.10, 0.28, 0.08, 21.0, 35.0, 0.009],
	"roller": [3, 0.39, 136.0, 25.0, 0.13, 0.56, 0.17, 7.0, 31.0, 0.022],
	"seal_tick": [4, 0.095, 820.0, 200.0, 0.29, 0.31, 0.13, 53.0, 0.0, 0.0015],
	"iron_seat": [5, 0.49, 480.0, 15.0, 0.45, 0.12, 0.04, 10.0, 0.0, 0.002],
	"cloth_fold": [6, 0.48, 0.0, 0.0, 0.0, 0.58, 0.22, 5.8, 17.0, 0.045],
	"candle_out": [7, 0.32, 0.0, 0.0, 0.0, 0.59, 0.38, 13.0, 38.0, 0.008],
	"candle_in": [8, 0.36, 380.0, 0.0, 0.02, 0.47, 0.20, 7.0, 23.0, 0.009],
	"ritual_win": [9, 0.78, 620.0, -90.0, 0.26, 0.045, 0.025, 5.0, 0.0, 0.025],
	"ritual_lose": [10, 0.83, 185.0, 110.0, 0.36, 0.25, 0.075, 5.0, 0.0, 0.013],
	"ui_focus": [11, 0.06, 1250.0, 80.0, 0.13, 0.21, 0.07, 80.0, 0.0, 0.0015],
	"ui_confirm": [12, 0.14, 740.0, 160.0, 0.24, 0.28, 0.09, 34.0, 0.0, 0.002],
	"ui_back": [13, 0.16, 420.0, 240.0, 0.18, 0.29, 0.07, 28.0, 0.0, 0.002],
	"ui_slider": [14, 0.055, 1850.0, 0.0, 0.075, 0.24, 0.045, 85.0, 0.0, 0.0015],
	"metal_carry": [15, 0.42, 560.0, -85.0, 0.18, 0.43, 0.065, 6.5, 23.0, 0.024],
	"chain_carry": [16, 0.55, 1730.0, 230.0, 0.13, 0.55, 0.06, 7.0, 39.0, 0.007],
	"rear_step": [17, 0.30, 82.0, 35.0, 0.38, 0.65, 0.025, 15.0, 0.0, 0.006],
	"rear_blow": [18, 0.24, 58.0, 36.0, 0.65, 0.48, 0.02, 22.0, 0.0, 0.003],
	"desk_knock": [19, 0.35, 185.0, 46.0, 0.48, 0.35, 0.025, 16.0, 0.0, 0.004],
}
# Kenney Vleugels (Kenney.nl), CC0 1.0:
# https://kenney.nl/assets/casino-audio (1.1): card-slide-1/3/6, card-fan-1/2.
# https://kenney.nl/assets/rpg-audio: bookFlip1/2/3 (no creak or bookOpen).
# Existing skull_land excerpts: die-throw-1/2/3/4 + metalClick, reused unchanged.
# Open/close: recorded paper only, 0.72/0.58 s; no bass/metal/tonal layers.
# License: https://creativecommons.org/publicdomain/zero/1.0/
# Edits: selected non-clipped excerpts, mono/44.1 kHz PCM, gentle HP/LP,
# fades, paper transient control, matched levels and layered original foley.
# The book keeps these unlayered, paper-only recordings and its original gains.
const FOLEY := {
	"browse": [
		preload("res://assets/audio/foley/card_browse_1.wav"),
		preload("res://assets/audio/foley/card_browse_2.wav"),
		preload("res://assets/audio/foley/card_browse_3.wav"),
	],
	"book_open": [
		preload("res://assets/audio/foley/book_open_1.wav"),
	],
	"book_close": [
		preload("res://assets/audio/foley/book_close_1.wav"),
	],
	"book_turn": [
		preload("res://assets/audio/foley/book_turn_1.wav"),
		preload("res://assets/audio/foley/book_turn_2.wav"),
		preload("res://assets/audio/foley/book_turn_3.wav"),
	],
	"pilgrim_land": [
		preload("res://assets/audio/foley/skull_land_1.wav"),
		preload("res://assets/audio/foley/skull_land_2.wav"),
		preload("res://assets/audio/foley/skull_land_3.wav"),
		preload("res://assets/audio/foley/skull_land_4.wav"),
	],
}

# Only the 37 technically accepted files; suffixes retain their source identity.
const WAV_GROUPS := {
	"combat/swish": [2],
	"ritual/ui_focus": [1, 2, 3],
	"ritual/ui_confirm": [1, 2, 3],
	"new/handling/ch01_wood_heavy_metal_place": [1],
	"new/handling/ch01_wood_heavy_metal_remove": [1, 2],
	"new/handling/ch01_wood_small_metal_place": [1, 2, 3],
	"new/handling/ch01_wood_small_metal_remove": [1, 2, 3],
	"new/handling/ch02_stone_paper_bundle_place": [2, 3],
	"new/handling/ch02_stone_paper_bundle_remove": [1, 2, 3],
	"new/handling/ch02_stone_small_metal_place": [1, 2, 3],
	"new/handling/ch02_stone_small_metal_remove": [2, 3],
	"new/handling/ch02_stone_heavy_metal_place": [1],
	"new/handling/ch02_stone_heavy_metal_remove": [1, 3],
	"new/events/bowl_ignite": [1, 2],
	"new/events/elite_reveal": [1, 2, 3],
	"new/events/phase_zero": [2],
	"new/events/resurrect_draw": [1, 2],
}
const HANDLING_CUES := {
	"scale_lift": ["heavy_metal", "remove", -21.0],
	"scale_land": ["heavy_metal", "place", -21.0],
	"bell_lift": ["small_metal", "remove", -24.0],
	"bell_land": ["small_metal", "place", -24.0],
	"deck_lift": ["paper_bundle", "remove", -22.0],
	"deck_land": ["paper_bundle", "place", -22.0],
}
# phase_zero's source is -12 dBFS; other event peaks are -6..-3.
const EVENT_GAINS := {
	"bowl_ignite": -10.0, "elite_reveal": -9.0,
	"phase_zero": -3.0, "resurrect_draw": -6.0,
}
# Measured at the game Mix output, relative to the unchanged card/bell players.
# Keep sustained voices readable above the room without making impacts louder
# by the same amount; the existing Mix limiter remains the final safety net.
const GROUP_GAIN_DB := {
	"voice": 10.0, "cry": 8.0, "breath": 10.0,
	"motion": 6.0, "combat": 4.0, "paper": 12.0, "browse": 10.0,
	"ui": 14.0, "handling": 8.0, "small_metal": 10.0, "ritual": 8.0,
}

var mix_bus: StringName
var effects_bus: StringName
var _sounds: Dictionary = {}
var _voices: Array[AudioStreamPlayer3D] = []
var _menu_voices: Array[AudioStreamPlayer] = []
var _rng := RandomNumberGenerator.new()
var _last_variant: Dictionary = {}
var _ritual_times: Dictionary = {}
var _menu_times: Dictionary = {}
var _host_cooldown := 0.0
var _host_recent := 1.0
var _chapter := 0


func _ready() -> void:
	_rng.randomize()
	var index := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(index, "Obscura_%d_Mix" % get_instance_id())
	mix_bus = AudioServer.get_bus_name(index)
	AudioServer.set_bus_send(index, &"Master")
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.5
	limiter.release = 0.12
	AudioServer.add_bus_effect(index, limiter)
	index = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(index, "Obscura_%d_Effects" % get_instance_id())
	effects_bus = AudioServer.get_bus_name(index)
	AudioServer.set_bus_send(index, mix_bus)
	for texture: String in FOLEY:
		_sounds[texture] = FOLEY[texture]
	_load_wavs()
	for texture: String in TEXTURES:
		if _sounds.has(texture):
			continue
		var variants: Array[AudioStreamWAV] = []
		for variant in VARIATIONS:
			variants.append(_synthesize(texture, variant))
		_sounds[texture] = variants
	for foe: String in HostVoice.KINDS:
		for kind: String in HostVoice.KINDS[foe]:
			_build_vocal(foe, kind)
	_build_vocal("cantor", "breath")
	for texture: String in RITUAL_TEXTURES:
		if _sounds.has(texture):
			continue
		var variants: Array[AudioStreamWAV] = []
		for variant in VARIATIONS:
			variants.append(_synthesize_ritual(texture, variant))
		_sounds[texture] = variants


func _load_wavs() -> void:
	for prefix: String in WAV_GROUPS:
		var variants: Array[AudioStreamWAV] = []
		for number: int in WAV_GROUPS[prefix]:
			var path := "res://assets/audio/%s_%02d.wav" % [prefix, number]
			# Missing import/remap must retain the existing sound, including in PCK.
			if ResourceLoader.exists(path):
				var stream := load(path) as AudioStreamWAV
				if stream != null:
					variants.append(stream)
		if not variants.is_empty():
			_sounds[prefix.get_file()] = variants


func set_chapter(chapter: int) -> void:
	_chapter = chapter


func route_props(props: Node) -> void:
	for player in props.find_children("*", "AudioStreamPlayer3D", true, false):
		player.bus = effects_bus
	for player in props.find_children("*", "AudioStreamPlayer", true, false):
		player.bus = effects_bus


func set_effects_volume(volume: float) -> void:
	var index := AudioServer.get_bus_index(effects_bus)
	AudioServer.set_bus_volume_linear(index, volume)
	AudioServer.set_bus_mute(index, volume == 0.0)


func _build_vocal(foe: String, kind: String) -> void:
	var variants: Array[AudioStreamWAV] = []
	for variant in VARIATIONS:
		var samples := HostVoice.samples(foe, kind, variant)
		var peak := 0.001
		for value in samples:
			peak = maxf(peak, absf(value))
		# Match quiet vocal peaks independently of the unnormalised tract gain.
		for index in samples.size():
			samples[index] *= 0.66 / peak
		variants.append(_pack_pcm(samples, 0.66, 0.66))
	_sounds["voice_%s_%s" % [foe, kind]] = variants


func advance_voices(delta: float) -> void:
	# Called only by chapel's unpaused clock; wall time cannot expire a pause.
	_host_cooldown = maxf(0.0, _host_cooldown - delta)
	_host_recent += delta


func host_reaction(foe: String, action: String, point: Vector3) -> void:
	if not HostVoice.KINDS.has(foe) or get_tree().paused:
		return
	var defeat := action == "host_lost"
	if (_host_cooldown > 0.0 and not defeat) or _host_recent < 0.95:
		return
	if action == "gesture" and _rng.randf() > 0.55:
		return
	if action == "balance" and _rng.randf() > 0.28:
		return
	var kind: String = HostVoice.KINDS[foe][0]
	if foe == "cantor" and action in ["sacrifice", "bell"]:
		kind = "inhale"
	elif foe == "sexton" and action in ["heavy_attack", "host_lost", "effort"]:
		kind = "rasp"
	elif foe == "warden" and ((defeat and _rng.randf() < 0.35) \
			or (action == "heavy_attack" and _rng.randf() < 0.10)):
		kind = "cry"
	var gain := -17.0 if action == "wake" else (-13.5 if kind == "cry" else -15.0)
	_play("voice_%s_%s" % [foe, kind], to_local(point), gain)
	_host_recent = 0.0
	_host_cooldown = _rng.randf_range(3.8, 6.2)


func journey(action: String, point: Vector3) -> void:
	match action:
		"step":
			_play("rear_step", to_local(point), -20.0)
		"blow":
			_play("rear_blow", to_local(point), -18.0)
		"desk":
			_play("desk_knock", to_local(point), -20.0)
		"wake":
			_play("voice_cantor_breath", to_local(point), -23.0, 1.06)


func begin_step(step: CardTable.Step, defender_id: String) -> void:
	var point := _point(step.enemy, step.lane)
	var mechanic := CardTable.mechanic(step.card_id)
	var defender := CardTable.mechanic(defender_id)
	match step.kind:
		"hit":
			var texture := "swish"
			if mechanic in ["executioner", "stone_guardian"]:
				texture = "heave"
			elif CardTable.flies(step.card_id):
				texture = "wing"
			elif mechanic in ["faceless", "dead_choir", "lost_soul", "mourner"]:
				texture = "whisper"
			# The movement's duration follows impact_at even for heavy/airborne attacks.
			var duration: float = TEXTURES[texture][0]
			var rate := duration / (CardMotion.impact_at(step) + 0.06)
			_play(texture, point, -14.0, rate)
			if not step.direct and defender == "blind_monk" and CardTable.flies(step.card_id):
				_play("whisper", _point(not step.enemy, step.target_lane), -20.0, 1.3)
		"move":
			var texture := "scrape" if mechanic == "stone_guardian" else "scuttle"
			var duration: float = TEXTURES[texture][0]
			_play(texture, point.lerp(_point(step.enemy, step.target_lane), 0.5),
					-12.0, duration / CardMotion.duration(step))
		"dive", "rise":
			_play("earth", _point(step.enemy, 1).lerp(_point(step.enemy, 2), 0.5),
					-15.0, 0.85 if step.kind == "dive" else 1.05)
		"evolve":
			_play("unfold", point, -14.0)
		"arrive":
			_play("swish", point, -19.0, 0.85)


func impact_step(step: CardTable.Step, defender_id: String) -> void:
	var source := _point(step.enemy, step.lane)
	if step.kind == "arrive":
		_play("arrival", source, -14.0, CardMotion.pitch(step.card_id))
		return
	if step.kind == "evolve":
		_play("tear", source, -18.0, 0.8)
		_play("wing", source, -17.0, 0.85)
		return
	if step.kind != "hit":
		return
	var mechanic := CardTable.mechanic(step.card_id)
	var defender := CardTable.mechanic(defender_id)
	var target := _point(not step.enemy, step.target_lane)
	var heavy := mechanic in ["executioner", "stone_guardian"]
	_play("heavy" if heavy else "impact", target, -10.0 if heavy else -12.0,
			CardMotion.pitch(step.card_id))
	if mechanic in ["bell_ringer", "dead_choir", "fallen_saint"]:
		_play("resonate", source, -21.0, CardMotion.pitch(step.card_id))
	if step.direct:
		return
	if defender == "blind_monk" and CardTable.flies(step.card_id):
		_play("intercept", target + Vector3.UP * 0.15, -16.0)
	_play("wound", target, -15.0)
	if step.killed:
		_death(target)
	if step.retaliation > 0:
		_play("thorn", target.lerp(source, 0.5), -14.0)
		_play("wound", source, -17.0, 0.86)
	if step.attacker_killed:
		_death(source)


func sacrificed(lanes: Array[int]) -> void:
	for lane in lanes:
		var point := _point(false, lane)
		_play("offering", point, -16.0)
		_play("tear", point, -16.0)
		_play("ash", point, -23.0)


func _death(point: Vector3) -> void:
	_play("burn", point, -15.0)
	_play("dust", point, -20.0)


func browse(point: Vector3) -> void:
	_play("browse", point, -20.0)


func book_sound(action: String, point: Vector3) -> void:
	point = to_local(point)
	match action:
		"open":
			_play("book_open", point, -18.0)
		"turn":
			_play("book_turn", point, -21.0)
		"close":
			_play("book_close", point, -19.0)


func ritual(action: String, point: Vector3 = Vector3(0, 0.87, 0)) -> void:
	# The route supplies world coordinates; combat's existing local API is unchanged.
	if get_tree().paused:
		return
	if action == "phase_zero":
		event_cue(action, point)
		return
	point = to_local(point)
	if _handling_ritual(action, point):
		return
	if action in ["map_hover", "reward_hover", "skip_hover"]:
		if _allow(_ritual_times, "hover", 85):
			_play("ui_focus", point, -28.0, 0.88 if action == "skip_hover" else 1.0)
		return
	if action == "step" and not _allow(_ritual_times, "step", 90):
		return
	match action:
		"map_open":
			_play("book_open", point, -20.0, 0.94)
			_play("roller", point, -27.0, 0.92)
		"map_close":
			_play("book_close", point, -20.0, 1.05)
			_play("roller", point, -26.0, 1.14)
		"map_zoom":
			_play("cloth_fold", point, -27.0, 1.45)
		"map_back":
			_play("browse", point, -26.0, 0.88)
		"choose":
			_play("seal_tick", point, -18.0, 0.92)
		"step":
			_play("bone_step", point, -15.5)
			_play("brass_sole", point, -22.5)
		"land":
			_play("pilgrim_land", point, -19.0)
			_play("brass_sole", point, -24.0, 0.84)
		"reward_open":
			_play("book_turn", point, -21.0, 0.90)
			_play("cloth_fold", point, -27.0, 1.1)
		"take":
			_play("browse", point, -18.0, 0.94)
			_play("seal_tick", point, -26.0, 1.15)
		"skip":
			_play("book_turn", point, -24.0, 1.16)
			_play("cloth_fold", point, -28.0, 1.25)
		"scale_lift":
			_play("metal_carry", point, -23.0, 0.50)
			_play("chain_carry", point, -25.0, 0.64)
		"scale_land":
			_play("iron_seat", point, -22.0, 0.71)
			_play("chain_carry", point, -27.0, 0.95)
		"bell_lift":
			_play("metal_carry", point, -25.0, 0.51)
		"bell_land":
			_play("iron_seat", point, -24.0, 1.16)
			_play("brass_sole", point, -31.0, 1.3)
		"deck_lift":
			_play("book_turn", point, -22.0, 0.83)
			_play("cloth_fold", point, -28.0, 1.18)
		"deck_land":
			_play("browse", point, -18.0, 0.76)
			_play("seal_tick", point, -29.0, 0.72)
		"card_lift":
			_play("browse", point, -22.0, 1.25)
		"card_land":
			_play("browse", point, -25.0, 0.94)
			_play("seal_tick", point, -33.0, 0.86)
		"card_stack":
			_play("browse", point, -23.0, 0.78)
		"refuse":
			_play("seal_tick", point, -25.0, 0.64)
		"extinguish":
			_play("candle_out", point, -19.0)
		"relight":
			_play("candle_in", point, -20.0)
		"win":
			_play("ritual_win", point, -21.0)
		"lose":
			_play("ritual_lose", point, -22.0)
		"chapter":
			_play("book_open", point, -23.0, 0.90)
			_play("cloth_fold", point, -26.0, 0.82)
			_play("iron_seat", point, -29.0, 0.59)
		"center":
			_play("cloth_fold", point, -29.0, 1.7)


func _handling_ritual(action: String, point: Vector3) -> bool:
	var spec: Array = HANDLING_CUES.get(action, [])
	if spec.is_empty() or _chapter not in [1, 2]:
		return false
	var material := "ch01_wood" if _chapter == 1 else "ch02_stone"
	var key := "%s_%s_%s" % [material, spec[0], spec[1]]
	if not _sounds.has(key):
		return false
	# Each sender owns its contact edge; two real objects may land in one frame.
	_play(key, point, spec[2], 1.0, false)
	match action:
		"scale_lift":
			_play("chain_carry", point, -25.0, 0.64)
		"scale_land":
			_play("chain_carry", point, -27.0, 0.95)
		"deck_lift":
			_play("book_turn", point, -22.0, 0.83)
		"deck_land":
			_play("browse", point, -18.0, 0.76)
	return true


func event_cue(action: String, point: Vector3) -> void:
	if get_tree().paused:
		return
	match action:
		"book_open", "book_close", "book_turn":
			if _allow(_ritual_times, action, 85):
				book_sound(action.trim_prefix("book_"), point)
		"select":
			if _allow(_ritual_times, "event_select", 85):
				_play("browse", to_local(point), -23.0)
		_:
			if EVENT_GAINS.has(action) and _sounds.has(action):
				_play(action, to_local(point), EVENT_GAINS[action], 1.0, false)


func menu(action: String) -> void:
	# A separate non-positional ALWAYS pool survives pause and transient resets.
	match action:
		"focus":
			if _allow(_menu_times, "focus", 65):
				_play_menu("ui_focus", -27.0)
		"slider":
			if _allow(_menu_times, "slider", 85):
				_play_menu("ui_slider", -27.0)
		"confirm":
			_play_menu("ui_confirm", -22.0)
		"tab":
			_play_menu("browse", -21.5, 1.35)
			_play_menu("ui_confirm", -23.0, 1.45)
		"back", "cancel":
			_play_menu("ui_back", -24.0)
		"pause":
			_play_menu("cloth_fold", -26.0, 1.35)
		"resume":
			_play_menu("ui_back", -26.0, 1.15)


static func _allow(times: Dictionary, key: String, interval_ms: int) -> bool:
	var now := Time.get_ticks_msec()
	var previous: int = times.get(key, -1000000)
	if now - previous < interval_ms:
		return false
	times[key] = now
	return true


func _play_menu(texture: String, gain: float, pitch: float = 1.0) -> void:
	var player: AudioStreamPlayer
	for voice in _menu_voices:
		if not voice.playing:
			player = voice
			break
	if player == null:
		player = AudioStreamPlayer.new()
		player.name = "MenuVoice%02d" % _menu_voices.size()
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_menu_voices.append(player)
	player.bus = effects_bus
	player.stream = _sounds[texture][_variant(texture)]
	player.volume_db = gain + _gain_trim(texture)
	player.pitch_scale = pitch
	player.play()


func _point(enemy: bool, lane: int) -> Vector3:
	return Vector3((float(lane) - 1.5) * 0.26, 0.83, -0.18 if enemy else 0.18)


func _new_voice() -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.name = "CombatVoice%02d" % _voices.size()
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	player.attenuation_filter_cutoff_hz = 20500.0
	player.max_db = 0.0
	player.panning_strength = 1.25
	add_child(player)
	_voices.append(player)
	return player


func _gain_trim(texture: String) -> float:
	if texture == "voice_cantor_breath":
		return GROUP_GAIN_DB.breath
	if texture.begins_with("voice_"):
		return GROUP_GAIN_DB.cry if texture.ends_with("_cry") else GROUP_GAIN_DB.voice
	if texture.begins_with("ui_"):
		return GROUP_GAIN_DB.ui
	if texture in ["book_open", "book_close", "book_turn"]:
		return GROUP_GAIN_DB.paper
	if texture == "browse":
		return GROUP_GAIN_DB.browse
	if texture.begins_with("ch01_") or texture.begins_with("ch02_"):
		return GROUP_GAIN_DB.small_metal if "_small_metal_" in texture else GROUP_GAIN_DB.handling
	if TEXTURES.has(texture):
		return GROUP_GAIN_DB.motion if texture in ["swish", "wing", "heave", "whisper",
			"scrape", "scuttle", "earth", "unfold"] else GROUP_GAIN_DB.combat
	if RITUAL_TEXTURES.has(texture) or texture == "pilgrim_land":
		return GROUP_GAIN_DB.ritual
	return 0.0


func _play(texture: String, point: Vector3, gain: float, pitch: float = 1.0,
		jitter: bool = true) -> void:
	if get_tree().paused:
		return
	var player: AudioStreamPlayer3D
	for voice in _voices:
		if not voice.playing:
			player = voice
			break
	# Never steal a voice: even a simultaneous double death keeps every existing tail.
	if player == null:
		player = _new_voice()
	player.position = point
	player.bus = effects_bus
	player.stream = _sounds[texture][_variant(texture)]
	player.volume_db = gain + _gain_trim(texture) + (_rng.randf_range(-0.7, 0.7) if jitter else 0.0)
	player.pitch_scale = pitch * (_rng.randf_range(0.97, 1.03) if jitter else 1.0)
	player.play()


func _variant(texture: String) -> int:
	var count: int = _sounds[texture].size()
	var variant := 0
	if count > 1:
		var previous: int = _last_variant.get(texture, -1)
		variant = _rng.randi_range(0, count - 1 if previous < 0 else count - 2)
		if variant >= previous and previous >= 0:
			variant += 1
		_last_variant[texture] = variant
	return variant


func sounding() -> bool:
	for voice in _voices:
		if voice.playing and voice.stream not in _sounds["browse"] \
				and voice.stream not in _sounds["book_turn"]:
			return true
	return false


func reset() -> void:
	for voice in _voices:
		voice.stop()
		voice.stream = null
	_ritual_times.clear()
	_host_cooldown = 0.0
	_host_recent = 1.0


func _synthesize(texture: String, variant: int) -> AudioStreamWAV:
	var recipe: Array = TEXTURES[texture]
	var duration: float = recipe[0]
	var count := int(duration * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var random := RandomNumberGenerator.new()
	random.seed = 7139 + SYNTH_IDS[texture] * 193 + variant * 977
	var low := 0.0
	var mid := 0.0
	var phase := 0.0
	var peak := 0.001
	var tone := 0.94 + float(variant) * 0.06
	var frequency: float = recipe[1]
	var sweep: float = recipe[2]
	var body_gain: float = recipe[3]
	var grain_gain: float = recipe[4]
	var air_gain: float = recipe[5]
	var decay: float = recipe[6]
	var pulse: float = recipe[7]
	var attack: float = recipe[8]
	for i in count:
		var t := float(i) / SAMPLE_RATE
		var u := t / duration
		var white := random.randf_range(-1.0, 1.0)
		low += (white - low) * 0.065
		mid += (white - mid) * 0.48
		var grain := mid - low
		var air := white - mid
		phase += TAU * tone * (frequency + sweep * (1.0 - u)) / SAMPLE_RATE
		var body := sin(phase) * 0.72 + sin(phase * 1.713) * 0.28
		var flutter := 1.0 if pulse == 0.0 else 0.52 + 0.48 * sin(TAU * pulse * tone * t)
		var envelope := minf(1.0, t / attack) * exp(-t * decay)
		envelope *= smoothstep(0.0, 0.025, duration - t)
		var value := (body * body_gain + grain * grain_gain * 2.2
				+ air * air_gain) * flutter * envelope
		samples[i] = value
		peak = maxf(peak, absf(value))
	return _pack_pcm(samples, peak, 0.8)


func _synthesize_ritual(texture: String, variant: int) -> AudioStreamWAV:
	var recipe: Array = RITUAL_TEXTURES[texture]
	var duration: float = recipe[1]
	var count := int(duration * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var random := RandomNumberGenerator.new()
	random.seed = 42017 + int(recipe[0]) * 769 + variant * 1511
	var low := 0.0
	var mid := 0.0
	var phase := 0.0
	var peak := 0.001
	var tone := 0.96 + variant * 0.04
	var frequency: float = recipe[2]
	var sweep: float = recipe[3]
	var body_gain: float = recipe[4]
	var grain_gain: float = recipe[5]
	var air_gain: float = recipe[6]
	var decay: float = recipe[7]
	var pulse: float = recipe[8]
	var attack: float = recipe[9]
	for index in count:
		var t := float(index) / SAMPLE_RATE
		var u := t / duration
		var white := random.randf_range(-1.0, 1.0)
		low += (white - low) * 0.075
		mid += (white - mid) * 0.38
		phase += TAU * tone * (frequency + sweep * (1.0 - u)) / SAMPLE_RATE
		# Unequally damped, inharmonic modes: bone/iron/wood rather than UI bleeps.
		var body := sin(phase) * 0.52 + sin(phase * 1.621) * exp(-t * decay) * 0.31 \
			+ sin(phase * 2.913) * exp(-t * decay * 1.8) * 0.17
		var flutter := 1.0 if pulse == 0.0 else 0.78 + sin(TAU * pulse * tone * t) * 0.22
		var envelope := minf(1.0, t / attack) * exp(-t * decay)
		envelope *= smoothstep(0.0, 0.014, duration - t)
		var value := (body * body_gain + (mid - low) * grain_gain * 2.0
			+ (white - mid) * air_gain) * flutter * envelope
		samples[index] = value
		peak = maxf(peak, absf(value))
	return _pack_pcm(samples, peak, 0.72)


static func _pack_pcm(samples: PackedFloat32Array, peak: float, ceiling: float) -> AudioStreamWAV:
	var count := samples.size()
	var data := PackedByteArray()
	data.resize(count * 2)
	var scale := minf(1.0, ceiling / peak)
	for index in count:
		data.encode_s16(index * 2, int(samples[index] * scale * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = data
	return stream


func _exit_tree() -> void:
	reset()
	AudioServer.remove_bus(AudioServer.get_bus_index(effects_bus))
	AudioServer.remove_bus(AudioServer.get_bus_index(mix_bus))
