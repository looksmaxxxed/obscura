extends Control

const GOLD := Color("#d6bc85")
const EDGE := Color("#100e0b")

var _targeted := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func set_targeted(value: bool) -> void:
	if _targeted == value:
		return
	_targeted = value
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	if _targeted:
		draw_arc(center, 4.5, 0.0, TAU, 48, EDGE, 2.4, true)
		draw_arc(center, 4.5, 0.0, TAU, 48, GOLD, 1.0, true)
	draw_circle(center, 1.6 if _targeted else 2.8, EDGE, true, -1.0, true)
	draw_circle(center, 1.1 if _targeted else 2.1, Color("#e7e0ce"), true, -1.0, true)
