extends Control

const GOLD := Color("#d6bc85")
const EDGE := Color("#100e0b")
const DOT_RADIUS := 2.1
const RING_FADE_TIME := 0.18

var _targeted := false
var _ring_amount := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func set_targeted(value: bool) -> void:
	_targeted = value


func _process(delta: float) -> void:
	var target := 1.0 if _targeted and is_visible_in_tree() else 0.0
	var amount := move_toward(_ring_amount, target, delta / RING_FADE_TIME)
	if amount == _ring_amount:
		return
	_ring_amount = amount
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	var opacity := smoothstep(0.0, 1.0, _ring_amount)
	if opacity > 0.0:
		draw_arc(center, 4.5, 0.0, TAU, 48, Color(EDGE, opacity), 2.4, true)
		draw_arc(center, 4.5, 0.0, TAU, 48, Color(GOLD, opacity), 1.0, true)
	draw_circle(center, 2.8, EDGE, true, -1.0, true)
	draw_circle(center, DOT_RADIUS, Color("#e7e0ce"), true, -1.0, true)
