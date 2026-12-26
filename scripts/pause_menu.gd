extends Control

signal resumed
signal new_run_requested
signal menu_requested
signal quit_requested
signal quit_confirmation_started
signal quit_cancelled
signal settings_changed(sensitivity: float, ambience: float, effects: float)
signal settings_closed
signal cue(action: String)

const GOLD := Color("#d6bc85")

var resume_button: EngravedButton
var menu_button: EngravedButton
var settings_button: EngravedButton
var quit_button: EngravedButton
var _new_run_button: EngravedButton
var _cancel_new_button: EngravedButton
var _confirm_new_button: EngravedButton
var _confirmation_note: Label
var _can_continue := false
var _confirming_new := false
var _confirming_quit := false
var _quit_return: Dictionary = {}
var _quit_after_frame := 0
var _shade: MenuShade
var _column: VBoxContainer
var _title: Label
var _engraving: Engraving
var _is_title := false  # chapel._ready() first opens the title via set_open(true, true).
var _result := 0
var _settings_open := false
var _settings_column: VBoxContainer
var _controls_tab: EngravedButton
var _sound_tab: EngravedButton
var _controls_page: VBoxContainer
var _sound_page: VBoxContainer
var _reference_grid: GridContainer
var _back_button: BackButton
var _sensitivity_slider: EngravedSlider
var _ambience_slider: EngravedSlider
var _effects_slider: EngravedSlider
var _quiet_focus := false
var _focus_input_frame := -1
var _active_settings_tab := -1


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
		if toggle_mode:
			toggled.connect(_update_highlight.unbind(1))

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
		var selected := has_focus() or button_pressed
		_set_text_colors(selected)
		if not selected:
			return
		highlight = create_tween()
		highlight.tween_property(self, "attention", 1.0, 0.14)

	func _draw() -> void:
		if not has_focus() and not button_pressed:
			return
		var center := size * 0.5
		var color := Color(0.83, 0.69, 0.42, 0.12 + attention * 0.62)
		var half_width := size.x * (0.25 + attention * 0.12)
		if not toggle_mode or button_pressed:
			draw_line(Vector2(center.x - half_width, size.y - 5.0),
					Vector2(center.x + half_width, size.y - 5.0), color, 1.0, true)
		if not has_focus():
			return
		for side in [-1.0, 1.0]:
			var point := Vector2(center.x + side * (size.x * 0.5 - 24.0), center.y)
			var diamond := PackedVector2Array([
				point + Vector2(0, -4), point + Vector2(3, 0),
				point + Vector2(0, 4), point + Vector2(-3, 0), point + Vector2(0, -4)
			])
			draw_polyline(diamond, Color(color, attention * 0.85), 1.0, true)
			draw_line(point + Vector2(side * 10, 0), point + Vector2(side * 22, 0),
					Color(color, attention * 0.65), 1.0, true)


class BackButton extends EngravedButton:
	func _ready() -> void:
		super._ready()
		custom_minimum_size = Vector2(44.0, 44.0)
		accessibility_name = "Назад"
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var selected := has_focus() or is_hovered()
		var ink := Color("#f0dbad") if selected else GOLD
		if button_pressed:
			ink = Color.WHITE
		var width := 1.5 + attention * 0.5 if selected else 1.25
		var center := size * 0.5
		draw_line(center + Vector2(11, 0), center + Vector2(-10, 0), ink, width, true)
		draw_polyline(PackedVector2Array([
			center + Vector2(-2, -8), center + Vector2(-10, 0), center + Vector2(-2, 8)
		]), ink, width, true)


class EngravedSlider extends HSlider:
	var value_label: Label
	var display_percent := true

	func _ready() -> void:
		custom_minimum_size = Vector2(0.0, 40.0)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var empty := StyleBoxEmpty.new()
		for state in ["slider", "grabber_area", "grabber_area_highlight"]:
			add_theme_stylebox_override(state, empty)
		var image := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
		image.fill(Color.TRANSPARENT)
		var invisible := ImageTexture.create_from_image(image)
		for state in ["grabber", "grabber_highlight", "grabber_disabled"]:
			add_theme_icon_override(state, invisible)
		add_theme_constant_override("center_grabber", 1)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		value_changed.connect(_refresh_value)
		resized.connect(queue_redraw)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion and event.relative != Vector2.ZERO and not has_focus():
			grab_focus()

	func refresh() -> void:
		value_label.text = "%d%%" % roundi(value * 100.0) if display_percent else str(roundi(value))
		queue_redraw()

	func _refresh_value(_value: float) -> void:
		refresh()

	func _draw() -> void:
		var selected := has_focus()
		var ink := Color("#f0dbad") if selected else GOLD
		var y := size.y * 0.5
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(GOLD, 0.35), 1.0, true)
		var center := Vector2(size.x * ratio, y)
		draw_line(Vector2(0, y), center, Color(ink, 0.8), 1.0, true)
		for x in [0.0, size.x]:
			draw_line(Vector2(x, y - 3), Vector2(x, y + 3), Color(GOLD, 0.6), 1.0, true)
		var diamond := PackedVector2Array([
			center + Vector2(0, -7), center + Vector2(5, 0),
			center + Vector2(0, 7), center + Vector2(-5, 0), center + Vector2(0, -7)
		])
		draw_colored_polygon(diamond, Color("#18130f"))
		draw_polyline(diamond, ink, 1.0, true)
		if selected:
			draw_circle(center, 1.5, ink, true, -1.0, true)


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
	process_mode = Node.PROCESS_MODE_ALWAYS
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
	_confirmation_note = _settings_label("Текущий забег будет заменён.\nВернуть его уже не получится.", 24)
	_confirmation_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirmation_note.custom_minimum_size.y = 90.0
	_column.add_child(_confirmation_note)
	resume_button = _add_button(_column, "Resume", "Продолжить", resumed.emit)
	_new_run_button = _add_button(_column, "NewRun", "Новый забег", _ask_new_run)
	settings_button = _add_button(_column, "Settings", "Настройки", _open_settings)
	menu_button = _add_button(_column, "MenuRequested", "В меню", menu_requested.emit)
	quit_button = _add_button(_column, "Quit", "Выйти", request_quit)
	_cancel_new_button = _add_button(_column, "KeepRun", "Вернуться к выбору", _cancel_new_run)
	_confirm_new_button = _add_button(_column, "ReplaceRun", "Начать заново", _confirm_new_run)
	_confirmation_note.hide()
	_new_run_button.hide()
	_cancel_new_button.hide()
	_confirm_new_button.hide()
	_build_settings(title_font)
	_column.minimum_size_changed.connect(_position_column)
	resized.connect(_position_column)


func _add_button(parent: Control, node_name: String, label: String, action: Callable,
		is_tab: bool = false) -> EngravedButton:
	var button := EngravedButton.new()
	button.name = node_name
	button.text = label
	button.toggle_mode = is_tab
	if is_tab:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(_activate_button.bind(button, action, is_tab))
	parent.add_child(button)
	_wire_focus(button)
	return button


func _activate_button(button: EngravedButton, action: Callable, is_tab: bool) -> void:
	# Tabs and cancellation own their cues, so active tabs and Esc never double up.
	if not is_tab and button != _cancel_new_button:
		cue.emit("back" if button == menu_button else "confirm")
	action.call()


func _wire_focus(control: Control) -> void:
	control.focus_entered.connect(_focus_cue.bind(control))


func _focus_cue(control: Control) -> void:
	if not _quiet_focus and control.is_visible_in_tree() \
			and _focus_input_frame == Engine.get_process_frames():
		cue.emit("focus")


func _focus_silently(control: Control) -> void:
	_quiet_focus = true
	control.grab_focus()
	_quiet_focus = false


func _configure_menu() -> void:
	var confirming := _confirming_new or _confirming_quit
	_shade.title_mode = not _settings_open and (_is_title or _result != 0)
	_shade.queue_redraw()
	_engraving.title_mode = _is_title
	_title.text = ("Победа" if _result > 0 else "Поражение") if _result != 0 else "Obscura"
	if _confirming_quit:
		_title.text = "Выйти из игры?"
	elif _confirming_new:
		_title.text = "Новый забег?"
	resume_button.text = "Снова" if _result != 0 else (
			"Старт" if _is_title and not _can_continue else "Продолжить")
	resume_button.visible = not confirming
	_new_run_button.visible = _is_title and _can_continue and not confirming
	menu_button.visible = not _is_title and not confirming
	settings_button.visible = _result == 0 and not confirming
	quit_button.visible = not confirming
	_confirmation_note.visible = _confirming_new and not _confirming_quit
	_cancel_new_button.visible = confirming
	_confirm_new_button.visible = confirming
	_cancel_new_button.text = "Отмена" if _confirming_quit else "Вернуться к выбору"
	_confirm_new_button.text = "Выйти" if _confirming_quit else "Начать заново"
	# canvas_items + expand already scales the 1280×720 logical canvas.
	_title.add_theme_font_size_override("font_size", 112 if _is_title and not confirming else 64)
	_column.custom_minimum_size.x = 480.0 if _is_title else 440.0
	_column.add_theme_constant_override("separation", 16 if _is_title else 12)
	_engraving.custom_minimum_size.y = 70.0 if _is_title else 56.0
	_engraving.queue_redraw()
	var active: Array[EngravedButton] = []
	for button: EngravedButton in [resume_button, _new_run_button, settings_button, menu_button,
			quit_button, _cancel_new_button, _confirm_new_button]:
		if button.visible:
			active.append(button)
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
	if _settings_open:
		_settings_column.reset_size()
		# The hidden controls page retains its layout, so both tabs share this anchor.
		var reference_center := _controls_page.position + _reference_grid.position + _reference_grid.size * 0.5
		_settings_column.position = size * 0.5 - reference_center
		return
	_column.reset_size()
	var center_x := size.x * (0.26 if _is_title or _result != 0 else 0.50)
	_column.position = Vector2(center_x - _column.size.x * 0.5,
			size.y * 0.5 - _column.size.y * 0.5)


func set_open(value: bool, is_title: bool = false, result: int = 0, can_continue: bool = false) -> void:
	get_viewport().gui_release_focus()
	_settings_open = false
	_confirming_new = false
	_confirming_quit = false
	_quit_return.clear()
	_settings_column.hide()
	_column.show()
	if not value:
		hide()
		return
	_is_title = is_title
	_result = result
	_can_continue = can_continue
	_configure_menu()
	show()
	_position_column()
	_focus_silently(resume_button)


func _ask_new_run() -> void:
	_confirming_new = true
	_configure_menu()
	_position_column()
	_focus_silently(_cancel_new_button)


func _cancel_new_run() -> void:
	if _confirming_quit:
		_cancel_quit()
		return
	cue.emit("cancel")
	_confirming_new = false
	_configure_menu()
	_position_column()
	_focus_silently(_new_run_button)


func _confirm_new_run() -> void:
	if _confirming_quit:
		if Engine.get_process_frames() < _quit_after_frame:
			return
		if _quit_return.settings:
			settings_closed.emit()
		_confirming_quit = false
		_quit_return.clear()
		quit_requested.emit()
		return
	if not _confirming_new:
		return
	_confirming_new = false
	new_run_requested.emit()


func request_quit() -> void:
	if _confirming_quit:
		return
	_quit_return = {"visible": visible, "settings": _settings_open,
		"title": _is_title, "result": _result, "focus": get_viewport().gui_get_focus_owner()}
	_confirming_quit = true
	_quit_after_frame = Engine.get_process_frames() + 2
	_settings_open = false
	_settings_column.hide()
	_column.show()
	if not visible:
		_is_title = false
		_result = 0
	quit_confirmation_started.emit()
	_configure_menu()
	show()
	_position_column()
	_focus_silently(_cancel_new_button)


func _cancel_quit() -> void:
	cue.emit("cancel")
	var was_visible: bool = _quit_return.visible
	var focus: Control = _quit_return.focus
	_settings_open = _quit_return.settings
	_is_title = _quit_return.title
	_result = _quit_return.result
	_confirming_quit = false
	_quit_return.clear()
	get_viewport().gui_release_focus()
	_configure_menu()
	_settings_column.visible = _settings_open
	_column.visible = not _settings_open
	visible = was_visible
	_position_column()
	if was_visible and is_instance_valid(focus) and focus.is_visible_in_tree():
		_focus_silently(focus)
	quit_cancelled.emit()


func _build_settings(title_font: Font) -> void:
	_settings_column = VBoxContainer.new()
	_settings_column.name = "SettingsMenu"
	_settings_column.custom_minimum_size.x = 760.0
	_settings_column.add_theme_constant_override("separation", 6)
	add_child(_settings_column)
	var heading := _settings_label("Настройки", 40)
	heading.add_theme_font_override("font", title_font)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var header := Control.new()
	header.name = "SettingsHeader"
	header.custom_minimum_size.y = maxf(44.0, heading.get_combined_minimum_size().y)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_settings_column.add_child(header)
	header.add_child(heading)
	heading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_back_button = BackButton.new()
	_back_button.name = "Back"
	_back_button.pressed.connect(_close_settings)
	header.add_child(_back_button)
	_wire_focus(_back_button)
	_back_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	var engraving := Engraving.new()
	engraving.custom_minimum_size.y = 44.0
	_settings_column.add_child(engraving)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 32)
	_settings_column.add_child(tabs)
	_controls_tab = _add_button(tabs, "Controls", "Управление", _show_settings_tab.bind(0), true)
	_sound_tab = _add_button(tabs, "Sound", "Звук", _show_settings_tab.bind(1), true)
	_controls_tab.custom_minimum_size.y = 44.0
	_sound_tab.custom_minimum_size.y = 44.0
	# The spacer and extra 6 px container separation add 24 px after the tabs.
	var content_gap := Control.new()
	content_gap.name = "ContentGap"
	content_gap.custom_minimum_size.y = 18.0
	content_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_settings_column.add_child(content_gap)
	_controls_page = VBoxContainer.new()
	_controls_page.name = "ControlsPage"
	_controls_page.custom_minimum_size = Vector2(632.0, 384.0)
	_controls_page.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_controls_page.alignment = BoxContainer.ALIGNMENT_CENTER
	_controls_page.add_theme_constant_override("separation", 24)
	_settings_column.add_child(_controls_page)
	_reference_grid = GridContainer.new()
	_reference_grid.name = "Reference"
	_reference_grid.columns = 2
	_reference_grid.add_theme_constant_override("h_separation", 32)
	_reference_grid.add_theme_constant_override("v_separation", 2)
	_controls_page.add_child(_reference_grid)
	for binding in [
		["Осмотреться", "Мышь"],
		["Вернуть взгляд к столу", "W"],
		["Выбрать карту, путь или действие", "ЛКМ"],
		["Добрать карту", "ЛКМ по колоде"],
		["Завершить ход", "ЛКМ по звонку"],
		["Осмотр карты в бою", "Зажать ЛКМ на 0,35 с"],
		["Осмотр карты вне боя", "ЛКМ по карте"],
		["Открыть книгу / листать", "ЛКМ / колесо мыши"],
		["Закрыть осмотр или книгу", "ПКМ"],
		["Пауза", "Esc"],
	]:
		var action := _settings_label(binding[0], 22)
		action.custom_minimum_size = Vector2(360.0, 27.0)
		action.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		action.add_theme_color_override("font_color", Color("#e4d7bd"))
		_reference_grid.add_child(action)
		var gesture := _settings_label(binding[1], 22)
		gesture.custom_minimum_size = Vector2(240.0, 27.0)
		gesture.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_reference_grid.add_child(gesture)
	_sensitivity_slider = _add_setting(_controls_page, "Sensitivity", "Чувствительность мыши", 0.0, 100.0, 1.0, false)
	_sound_page = VBoxContainer.new()
	_sound_page.name = "SoundPage"
	_sound_page.custom_minimum_size.y = 384.0
	_sound_page.alignment = BoxContainer.ALIGNMENT_CENTER
	_sound_page.add_theme_constant_override("separation", 32)
	_settings_column.add_child(_sound_page)
	_ambience_slider = _add_setting(_sound_page, "Ambience", "Фоновая музыка", 0.0, 1.0, 0.01)
	_effects_slider = _add_setting(_sound_page, "Effects", "Эффекты", 0.0, 1.0, 0.01)
	var page_height := maxf(_controls_page.get_combined_minimum_size().y, _sound_page.get_combined_minimum_size().y)
	_controls_page.custom_minimum_size.y = page_height
	_sound_page.custom_minimum_size.y = page_height
	_settings_column.minimum_size_changed.connect(_position_column)
	_settings_column.sort_children.connect(_position_column, CONNECT_DEFERRED)
	_controls_page.sort_children.connect(_position_column, CONNECT_DEFERRED)
	set_settings(1.0, 1.0, 1.0)
	_show_settings_tab(0, false)
	_settings_column.hide()


func _settings_label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", GOLD)
	return label


func _add_setting(parent: Control, node_name: String, text: String, minimum: float,
		maximum: float, increment: float, display_percent: bool = true) -> EngravedSlider:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	parent.add_child(row)
	var header := HBoxContainer.new()
	row.add_child(header)
	var label := _settings_label(text, 24)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(label)
	var value_label := _settings_label("", 24)
	value_label.custom_minimum_size.x = 80.0
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(value_label)
	var slider := EngravedSlider.new()
	slider.name = node_name
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = increment
	slider.value_label = value_label
	slider.display_percent = display_percent
	row.add_child(slider)
	slider.value_changed.connect(_on_settings_changed)
	_wire_focus(slider)
	return slider


func set_settings(sensitivity: float, ambience: float, effects: float) -> void:
	_sensitivity_slider.set_value_no_signal(_sensitivity_to_slider(sensitivity))
	_ambience_slider.set_value_no_signal(ambience)
	_effects_slider.set_value_no_signal(effects)
	for slider in [_sensitivity_slider, _ambience_slider, _effects_slider]:
		slider.refresh()


func _on_settings_changed(_value: float) -> void:
	settings_changed.emit(_sensitivity_to_multiplier(_sensitivity_slider.value),
			_ambience_slider.value, _effects_slider.value)
	if visible and _settings_open:
		cue.emit("slider")


func _sensitivity_to_multiplier(value: float) -> float:
	if value <= 50.0:
		return lerpf(0.25, 1.0, value / 50.0)
	return lerpf(1.0, 2.0, (value - 50.0) / 50.0)


func _sensitivity_to_slider(multiplier: float) -> float:
	if multiplier <= 1.0:
		return roundf((multiplier - 0.25) / 0.75 * 50.0)
	return roundf(50.0 + (multiplier - 1.0) * 50.0)


func _show_settings_tab(index: int, audible: bool = true) -> void:
	var changed := index != _active_settings_tab
	_active_settings_tab = index
	_controls_tab.set_pressed_no_signal(index == 0)
	_sound_tab.set_pressed_no_signal(index == 1)
	_controls_tab._update_highlight()
	_sound_tab._update_highlight()
	_controls_page.visible = index == 0
	_sound_page.visible = index == 1
	var active: Array[Control] = [_controls_tab, _sound_tab]
	if index == 0:
		active.append(_sensitivity_slider)
	else:
		active.append(_ambience_slider)
		active.append(_effects_slider)
	active.append(_back_button)
	for i in active.size():
		var previous := active[i].get_path_to(active[posmod(i - 1, active.size())])
		var next := active[i].get_path_to(active[(i + 1) % active.size()])
		active[i].focus_previous = previous
		active[i].focus_next = next
		active[i].focus_neighbor_top = previous
		active[i].focus_neighbor_bottom = next
		if active[i] is HSlider:
			active[i].focus_neighbor_left = NodePath(".")
			active[i].focus_neighbor_right = NodePath(".")
	_controls_tab.focus_neighbor_left = _controls_tab.get_path_to(_sound_tab)
	_controls_tab.focus_neighbor_right = _controls_tab.get_path_to(_sound_tab)
	_sound_tab.focus_neighbor_left = _sound_tab.get_path_to(_controls_tab)
	_sound_tab.focus_neighbor_right = _sound_tab.get_path_to(_controls_tab)
	for tab in [_controls_tab, _sound_tab]:
		tab.focus_neighbor_top = tab.get_path_to(_back_button)
		tab.focus_neighbor_bottom = tab.get_path_to(active[2])
	_position_column()
	if audible and changed and visible and _settings_open:
		cue.emit("tab")


func _open_settings() -> void:
	_settings_open = true
	_column.hide()
	_settings_column.show()
	_configure_menu()
	_show_settings_tab(0, false)
	_focus_silently(_controls_tab)


func _close_settings() -> void:
	cue.emit("back")
	_settings_open = false
	_settings_column.hide()
	_column.show()
	_configure_menu()
	_position_column()
	_focus_silently(settings_button)
	settings_closed.emit()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	# Consume the second press before GUI dispatch can hit the new confirmation.
	if _confirming_quit and event is InputEventMouseButton \
			and event.button_index == MOUSE_BUTTON_LEFT and event.double_click:
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and event.relative != Vector2.ZERO:
		_focus_input_frame = Engine.get_process_frames()
	elif event.is_pressed():
		for navigation in ["ui_up", "ui_down", "ui_left", "ui_right", "ui_focus_next", "ui_focus_prev"]:
			if event.is_action(navigation):
				_focus_input_frame = Engine.get_process_frames()
				break
	if not _settings_open and not _confirming_new and not _confirming_quit:
		return
	if event.is_action("pause") or event.is_action("ui_cancel"):
		get_viewport().set_input_as_handled()
		if event.is_pressed() and not event.is_echo():
			if _confirming_new or _confirming_quit:
				_cancel_new_run()
			else:
				_close_settings()


func _unhandled_input(_event: InputEvent) -> void:
	if visible and (_settings_open or _confirming_new or _confirming_quit):
		get_viewport().set_input_as_handled()
