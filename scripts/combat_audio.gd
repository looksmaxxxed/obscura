extends Node3D

const CardTable := preload("res://scripts/card_table.gd")
const CardMotion := preload("res://scripts/card_motion.gd")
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
# Kenney Vleugels (Kenney.nl), CC0 1.0:
# https://kenney.nl/assets/casino-audio (1.1): card-slide-1/3/6, card-fan-1/2.
# https://kenney.nl/assets/rpg-audio: bookFlip1/2/3 (no creak or bookOpen).
# Open/close: recorded paper only, 0.72/0.58 s; no bass/metal/tonal layers.
# License: https://creativecommons.org/publicdomain/zero/1.0/
# Edits: selected non-clipped excerpts, mono/44.1 kHz PCM, gentle HP/LP,
# fades, paper transient control, matched levels and layered original foley.
# No change to other cues, combat seeds, voice allocation, events or limiter.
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
}

var mix_bus: StringName
var effects_bus: StringName
var _sounds: Dictionary = {}
var _voices: Array[AudioStreamPlayer3D] = []
var _rng := RandomNumberGenerator.new()
var _last_variant: Dictionary = {}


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
	for texture: String in TEXTURES:
		var variants: Array[AudioStreamWAV] = []
		for variant in VARIATIONS:
			variants.append(_synthesize(texture, variant))
		_sounds[texture] = variants


func route_props(props: Node) -> void:
	for player in props.find_children("*", "AudioStreamPlayer3D", true, false):
		player.bus = effects_bus
	for player in props.find_children("*", "AudioStreamPlayer", true, false):
		player.bus = effects_bus


func set_effects_volume(volume: float) -> void:
	var index := AudioServer.get_bus_index(effects_bus)
	AudioServer.set_bus_volume_linear(index, volume)
	AudioServer.set_bus_mute(index, volume == 0.0)


func begin_step(step: CardTable.Step, defender_id: String) -> void:
	var point := _point(step.enemy, step.lane)
	match step.kind:
		"hit":
			var texture := "swish"
			if step.card_id in ["executioner", "stone_guardian"]:
				texture = "heave"
			elif CardTable.flies(step.card_id):
				texture = "wing"
			elif step.card_id in ["faceless", "dead_choir", "lost_soul", "mourner"]:
				texture = "whisper"
			# The movement's duration follows impact_at even for heavy/airborne attacks.
			var duration: float = TEXTURES[texture][0]
			var rate := duration / (CardMotion.impact_at(step) + 0.06)
			_play(texture, point, -14.0, rate)
			if not step.direct and defender_id == "blind_monk" and CardTable.flies(step.card_id):
				_play("whisper", _point(not step.enemy, step.target_lane), -20.0, 1.3)
		"move":
			var texture := "scrape" if step.card_id == "stone_guardian" else "scuttle"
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
	var target := _point(not step.enemy, step.target_lane)
	var heavy := step.card_id in ["executioner", "stone_guardian"]
	_play("heavy" if heavy else "impact", target, -10.0 if heavy else -12.0,
			CardMotion.pitch(step.card_id))
	if step.card_id in ["bell_ringer", "dead_choir", "fallen_saint"]:
		_play("resonate", source, -21.0, CardMotion.pitch(step.card_id))
	if step.direct:
		return
	if defender_id == "blind_monk" and CardTable.flies(step.card_id):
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
	match action:
		"open":
			_play("book_open", point, -18.0)
		"turn":
			_play("book_turn", point, -21.0)
		"close":
			_play("book_close", point, -19.0)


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


func _play(texture: String, point: Vector3, gain: float, pitch: float = 1.0) -> void:
	var player: AudioStreamPlayer3D
	for voice in _voices:
		if not voice.playing:
			player = voice
			break
	# Never steal a voice: even a simultaneous double death keeps every existing tail.
	if player == null:
		player = _new_voice()
	var count: int = _sounds[texture].size()
	var variant := 0
	if count > 1:
		var previous: int = _last_variant.get(texture, -1)
		variant = _rng.randi_range(0, count - 1 if previous < 0 else count - 2)
		if variant >= previous and previous >= 0:
			variant += 1
		_last_variant[texture] = variant
	player.position = point
	player.bus = effects_bus
	player.stream = _sounds[texture][variant]
	player.volume_db = gain + _rng.randf_range(-0.7, 0.7)
	player.pitch_scale = pitch * _rng.randf_range(0.97, 1.03)
	player.play()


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
	var data := PackedByteArray()
	data.resize(count * 2)
	var scale := minf(1.0, 0.8 / peak)
	for i in count:
		data.encode_s16(i * 2, int(samples[i] * scale * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = data
	return stream


func _exit_tree() -> void:
	reset()
	AudioServer.remove_bus(AudioServer.get_bus_index(effects_bus))
	AudioServer.remove_bus(AudioServer.get_bus_index(mix_bus))
