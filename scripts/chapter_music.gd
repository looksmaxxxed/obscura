extends Node

const TRACKS: Array[AudioStreamWAV] = [
	preload("res://assets/audio/music/chapter_01_rotting_forest.wav"),
	preload("res://assets/audio/music/chapter_02_underground_crypt.wav"),
	preload("res://assets/audio/music/chapter_03_desecrated_altar.wav"),
]
const CROSSFADE_DURATION := 1.6

var chapter := 0
var volume_linear := 0.0:
	set(value):
		var next := clampf(value, 0.0, 1.0)
		if volume_linear == next:
			return
		volume_linear = next
		_apply_volumes()
var _voices: Array[AudioStreamPlayer] = []
var _weights := PackedFloat32Array([0.0, 0.0, 0.0])
var _from := PackedFloat32Array([0.0, 0.0, 0.0])
var _fade_age := CROSSFADE_DURATION


func setup(target_bus: StringName) -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for index in TRACKS.size():
		var voice := AudioStreamPlayer.new()
		voice.name = "ChapterMusic%02d" % (index + 1)
		voice.process_mode = Node.PROCESS_MODE_PAUSABLE
		voice.stream = TRACKS[index]
		voice.volume_linear = 0.0
		voice.bus = target_bus
		voice.max_polyphony = 1
		add_child(voice)
		_voices.append(voice)


func select_chapter(value: int) -> void:
	var next := clampi(value, 1, TRACKS.size())
	if next == chapter:
		return
	var first := chapter == 0
	chapter = next
	if first:
		_weights[chapter - 1] = 1.0
	else:
		# Retarget from the current mix, not from either end of the old fade.
		# An already audible target keeps its cursor on rapid menu/new-run changes.
		_from = _weights.duplicate()
		_fade_age = 0.0
	_apply_volumes()
	if not _voices[chapter - 1].playing:
		_voices[chapter - 1].play()


func advance(delta: float) -> void:
	if chapter == 0 or _fade_age >= CROSSFADE_DURATION:
		return
	# A synchronous room build must not skip the rest of the fade in one
	# volume step; continue smoothly once rendering resumes.
	_fade_age = minf(_fade_age + minf(delta, 0.10), CROSSFADE_DURATION)
	var weight := smoothstep(0.0, CROSSFADE_DURATION, _fade_age)
	for index in _weights.size():
		_weights[index] = lerpf(_from[index], 1.0 if index == chapter - 1 else 0.0, weight)
		if _fade_age == CROSSFADE_DURATION and index != chapter - 1:
			_voices[index].stop()
	_apply_volumes()


func _apply_volumes() -> void:
	# Convex amplitude weights sum to one even across interrupted fades: no
	# equal-power boost on the crypt's higher peak, no additional loudness trim.
	for index in _voices.size():
		_voices[index].volume_linear = volume_linear * _weights[index]


func stop() -> void:
	for voice in _voices:
		voice.stop()
	chapter = 0
	_weights.fill(0.0)
	_fade_age = CROSSFADE_DURATION
