extends Control

signal resumed
signal menu_requested
signal quit_requested

const GOLD := Color("#d6bc85")

var resume_button: EngravedButton
var menu_button: EngravedButton
var quit_button: EngravedButton
var _shade: MenuShade
var _column: VBoxContainer
var _title: Label
var _engraving: Engraving
var _is_title := false  # chapel._ready() first opens the title via set_open(true, true).


class EngravedButton extends Button:
	var attention := 0.0:
		set(value):
			attention = value
			queue_redraw()
	var highlight: Tween

	func _ready() -> void:
		flat = true
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(0.0, 58.0)
		_set_text_colors(false)
		focus_entered.connect(_update_highlight)
		focus_exited.connect(_update_highlight)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion and event.relative != Vector2.ZERO and not has_focus():
			grab_focus()

	func _set_text_colors(selected: bool) -> void:
		var color := Color("#f0dbad") if selected else Color("#bfa983")
		for state in ["font_color", "font_hover_color", "font_focus_color"]:
			add_theme_color_override(state, color)
		var pressed_color := Color.WHITE if selected else color
		for state in ["font_pressed_color", "font_hover_pressed_color"]:
			add_theme_color_override(state, pressed_color)

	func _update_highlight() -> void:
		if highlight:
			highlight.kill()
			highlight = null
		attention = 0.0
		var selected := has_focus()
		_set_text_colors(selected)
		if not selected:
			return
		highlight = create_tween()
		highlight.tween_property(self, "attention", 1.0, 0.14)

	func _draw() -> void:
		if not has_focus():
			return
		var center := size * 0.5
		var color := Color(0.83, 0.69, 0.42, 0.12 + attention * 0.62)
		var half_width := size.x * (0.25 + attention * 0.12)
		draw_line(Vector2(center.x - half_width, size.y - 5.0),
				Vector2(center.x + half_width, size.y - 5.0), color, 1.0, true)
		for side in [-1.0, 1.0]:
			var point := Vector2(center.x + side * (size.x * 0.5 - 24.0), center.y)
			var diamond := PackedVector2Array([
				point + Vector2(0, -4), point + Vector2(3, 0),
				point + Vector2(0, 4), point + Vector2(-3, 0), point + Vector2(0, -4)
			])
			draw_polyline(diamond, Color(color, attention * 0.85), 1.0, true)
			draw_line(point + Vector2(side * 10, 0), point + Vector2(side * 22, 0),
					Color(color, attention * 0.65), 1.0, true)


class Engraving extends Control:
	var title_mode := false

	func _init() -> void:
		custom_minimum_size = Vector2(0.0, 56.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var reach := size.x * 0.5 - 24.0
		var center := Vector2(size.x * 0.5, 20.0)
		var ink := Color("#85704c")
		var diamond := PackedVector2Array([
			center + Vector2(0, -7), center + Vector2(5, 0),
			center + Vector2(0, 7), center + Vector2(-5, 0), center + Vector2(0, -7)
		])
		draw_polyline(diamond, ink, 1.0, true)
		draw_line(center + Vector2(0, 12), center + Vector2(0, 21), Color(ink, 0.6), 1.0, true)
		if title_mode:
			for side in [-1.0, 1.0]:
				var lid := PackedVector2Array()
				for i in 25:
					lid.append((center + Vector2(-22, 0)).bezier_interpolate(
							center + Vector2(-10, side * 12),
							center + Vector2(9, side * 10),
							center + Vector2(22, 0), i / 24.0))
				draw_polyline(lid, Color(GOLD, 0.72), 1.0, true)
			draw_circle(center, 1.4, GOLD, true, -1.0, true)
		for side in [-1.0, 1.0]:
			for line in 2:
				var start := center + Vector2(side * (30.0 if title_mode else 14.0), line * 5)
				var finish := center + Vector2(side * reach, 8 + line * 3)
				var points := PackedVector2Array()
				for i in 33:
					points.append(start.bezier_interpolate(
							center + Vector2(side * reach * 0.34, -8 + line * 6),
							center + Vector2(side * reach * 0.63, 10 + line * 5),
							finish, i / 32.0))
				draw_polyline(points, Color(ink, 0.8 - line * 0.35), 1.0, true)
			draw_circle(center + Vector2(side * (reach + 8.0), 9.0), 1.6, ink, true, -1.0, true)


class MenuShade extends Control:
	var title_mode := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		if not title_mode:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.007, 0.009, 0.013, 0.84))
			return
		# Vertex-colour interpolation keeps the left scrim smooth, with no
		# enclosing panel or tint over the Warden at 70–74% of the viewport.
		for i in 32:
			var x0 := i / 32.0 * 0.60
			var x1 := (i + 1) / 32.0 * 0.60
			var left := Color(0.008, 0.007, 0.006, 0.92 * (1.0 - smoothstep(0.18, 0.60, x0)))
			var right := Color(0.008, 0.007, 0.006, 0.92 * (1.0 - smoothstep(0.18, 0.60, x1)))
			draw_polygon(PackedVector2Array([
				Vector2(size.x * x0, 0), Vector2(size.x * x1, 0),
				Vector2(size.x * x1, size.y), Vector2(size.x * x0, size.y)
			]), PackedColorArray([left, right, right, left]))


func _ready() -> void:
	name = "PauseMenu"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var body_font := SystemFont.new()
	body_font.font_names = PackedStringArray(["Georgia", "Times New Roman", "Times"])
	body_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	body_font.allow_system_fallback = true
	var title_font := SystemFont.new()
	title_font.font_names = PackedStringArray(["Baskerville", "Georgia", "Times"])
	title_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	var menu_theme := Theme.new()
	menu_theme.default_font = body_font
	menu_theme.set_font_size("font_size", "Button", 28)
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		menu_theme.set_stylebox(state, "Button", empty)
	theme = menu_theme
	_shade = MenuShade.new()
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)
	_column = VBoxContainer.new()
	_column.name = "Menu"
	add_child(_column)
	_title = Label.new()
	_title.text = "Obscura"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_theme_color_override("font_color", GOLD)
	_title.add_theme_font_override("font", title_font)
	_column.add_child(_title)
	_engraving = Engraving.new()
	_column.add_child(_engraving)
	resume_button = _add_button("Resume", "Продолжить", resumed.emit)
	menu_button = _add_button("MenuRequested", "В меню", menu_requested.emit)
	quit_button = _add_button("Quit", "Выйти", quit_requested.emit)
	_column.minimum_size_changed.connect(_position_column)
	resized.connect(_position_column)


func _add_button(node_name: String, label: String, action: Callable) -> EngravedButton:
	var button := EngravedButton.new()
	button.name = node_name
	button.text = label
	button.pressed.connect(action)
	_column.add_child(button)
	return button


func _configure_menu() -> void:
	_shade.title_mode = _is_title
	_shade.queue_redraw()
	_engraving.title_mode = _is_title
	resume_button.text = "Старт" if _is_title else "Продолжить"
	menu_button.visible = not _is_title
	# canvas_items + expand already scales the 1280×720 logical canvas.
	_title.add_theme_font_size_override("font_size", 112 if _is_title else 64)
	_column.custom_minimum_size.x = 480.0 if _is_title else 440.0
	_column.add_theme_constant_override("separation", 16 if _is_title else 12)
	_engraving.custom_minimum_size.y = 70.0 if _is_title else 56.0
	_engraving.queue_redraw()
	var active: Array[EngravedButton] = [resume_button, quit_button]
	if not _is_title:
		active.insert(1, menu_button)
	for i in active.size():
		var previous := active[i].get_path_to(active[(i - 1 + active.size()) % active.size()])
		var next := active[i].get_path_to(active[(i + 1) % active.size()])
		active[i].focus_neighbor_top = previous
		active[i].focus_neighbor_bottom = next
		active[i].focus_neighbor_left = previous
		active[i].focus_neighbor_right = next
		active[i].focus_previous = previous
		active[i].focus_next = next


func _position_column() -> void:
	if not visible:
		return
	_column.reset_size()
	var center_x := size.x * (0.26 if _is_title else 0.50)
	_column.position = Vector2(center_x - _column.size.x * 0.5,
			size.y * 0.5 - _column.size.y * 0.5)


func set_open(value: bool, is_title: bool = false) -> void:
	get_viewport().gui_release_focus()
	if not value:
		hide()
		return
	if _is_title != is_title:
		_is_title = is_title
		_configure_menu()
	show()
	_position_column()
	resume_button.grab_focus()
