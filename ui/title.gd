extends Control
## Title screen: pick a canvas, make one, rename, delete, settings.

const AGE_SCENE := "res://ui/age.tscn"
const SETTINGS_SCENE := "res://ui/settings.tscn"
const MAIN_SCENE := "res://main.tscn"
const Maths := preload("res://math.gd")
const FONT := preload("res://fonts/LiberationSerif-Regular.ttf")
const DOTS := preload("res://dots.gdshader")  # the canvas background
const ZOOM := 1.3  # a bit closer than the canvas
const DRIFT := Vector2(18, -7)  # world units per second
# Centre of the arc the buttons sit on, measured from the middle of the screen.
const ARC_CENTRE := Vector2(64, 6)
const ORBIT := 292.0
const ORBIT_GAP := 24.0  # from the orbit line to a button's left edge
const ACCENT := Color(0.42, 0.88, 0.92)
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

var _dots := ShaderMaterial.new()
var _cruise := 0.0  # seconds of drift so far
var _list: VBoxContainer
var _load_btn: Button
var _rename_btn: Button
var _delete_btn: Button
var _status: Label
var _group := ButtonGroup.new()
var _buttons := {}
var _selected := ""
var _pending_age := 0

func _ready() -> void:
	# The canvas hides the system pointer for its own cursor. Menus need it back.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	theme = Settings.ui_theme()
	_build()
	_refresh()

func _build() -> void:
	_build_background()

	var margin := MarginContainer.new()
	margin.anchor_bottom = 1.0
	margin.offset_right = 540
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 66)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 56)
	add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 28)
	margin.add_child(col)

	var title := Label.new()
	title.text = "One Up"
	title.add_theme_font_size_override("font_size", 96)
	var title_box := MarginContainer.new()
	title_box.add_theme_constant_override("margin_left", 6)  # lines up with the rows
	title_box.add_child(title)
	col.add_child(title_box)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var inset := StyleBoxEmpty.new()  # room for the focus outline
	inset.set_content_margin_all(6)
	scroll.add_theme_stylebox_override("panel", inset)
	col.add_child(scroll)

	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 12)
	scroll.add_child(_list)

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 20)
	_status.add_theme_color_override("font_color", Color(0.6, 0.6, 0.66))
	col.add_child(_status)

	_build_buttons()  # after the list, so tabbing goes rows first

## The canvas's own dot grid, with a shade on the left so the title and list stay readable.
func _build_background() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dots.shader = DOTS
	bg.material = _dots
	add_child(bg)
	_process(0.0)

	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	fade.colors = PackedColorArray([Color(0, 0, 0, 0.55), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = fade
	var shade := TextureRect.new()
	shade.texture = tex
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.anchor_right = 0.6
	shade.anchor_bottom = 1.0
	add_child(shade)

## Cruises across the grid: a steady glide plus a slow zoom swell.
func _process(delta: float) -> void:
	if not Settings.get_value("reduce_motion", false):
		_cruise += delta
	_dots.set_shader_parameter("cam_pos", DRIFT * _cruise)
	_dots.set_shader_parameter("cam_zoom", ZOOM + 0.12 * sin(_cruise * TAU / 24.0))
	_dots.set_shader_parameter("screen_size", get_viewport_rect().size)

## A column of console keys on a gentle arc, with a thin orbit line beside them.
func _build_buttons() -> void:
	var orbit := Control.new()
	orbit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	orbit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(orbit)

	var spaced := FontVariation.new()
	spaced.base_font = FONT
	spaced.spacing_glyph = 4
	var new_btn := _place("New", _on_new, -190, Vector2(260, 84), 40, spaced)
	_load_btn = _place("Load", _on_load, -82, Vector2(220, 56), 28, spaced)
	_rename_btn = _place("Rename", _on_rename, -12, Vector2(220, 56), 28, spaced)
	_delete_btn = _place("Delete", _on_delete, 58, Vector2(220, 56), 28, spaced)
	var settings := _place("Settings", _on_settings, 154, Vector2(190, 46), 22, spaced)
	var quit := _place("Quit", _on_quit, 216, Vector2(190, 46), 22, spaced)
	var keys: Array[Button] = [new_btn, _load_btn, _rename_btn, _delete_btn, settings, quit]

	orbit.draw.connect(func() -> void:
		var centre := orbit.size / 2 + ARC_CENTRE
		orbit.draw_arc(centre, ORBIT, -0.86, 0.86, 96, Color(1, 1, 1, 0.16), 1.0, true)
		for b in keys:  # a node on the line next to each button
			var y := b.position.y + b.size.y / 2 - centre.y
			orbit.draw_circle(centre + Vector2(_orbit_x(y), y), 3.0, Color(0.85, 0.89, 1.0, 0.75), true, -1.0, true)
	)

## x of the orbit line, relative to the arc centre, at height y.
func _orbit_x(y: float) -> float:
	return sqrt(ORBIT * ORBIT - y * y)

## `y` is the button's middle, measured from the arc centre.
func _place(text: String, action: Callable, y: float, min_size: Vector2, font_size: int, font: Font) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", font_size)
	_style(b, 22 if min_size.y > 60 else 14, 0.78 if text == "New" else 0.4)
	b.pressed.connect(action)
	b.set_anchors_preset(Control.PRESET_CENTER)
	var corner := ARC_CENTRE + Vector2(_orbit_x(y) + ORBIT_GAP, y - min_size.y / 2)
	b.offset_left = corner.x
	b.offset_top = corner.y
	b.offset_right = corner.x + min_size.x
	b.offset_bottom = corner.y + min_size.y
	# Hover or keyboard focus runs an accent line back to the orbit.
	b.draw.connect(func() -> void:
		if _lit(b):
			b.draw_line(Vector2(-ORBIT_GAP, b.size.y / 2), Vector2(0, b.size.y / 2), ACCENT, 2.0)
			b.draw_rect(Rect2(8, 10, 3, b.size.y - 20), ACCENT)
	)
	add_child(b)
	return b

func _lit(b: Button) -> bool:
	return not b.disabled and (b.is_hovered() or b.has_focus(true))

## Console key: thin outline, two cut corners, almost no fill. Only used on this screen.
func _style(b: Button, cut: int, edge: float) -> void:
	var looks := {  # state: [outline, fill]
		"normal": [Color(0.82, 0.86, 1.0, edge), Color(0.02, 0.02, 0.035, 0.55)],
		"hover": [Color(1, 1, 1, 0.92), Color(0.10, 0.13, 0.18, 0.65)],
		"pressed": [ACCENT, Color(0.07, 0.19, 0.22, 0.75)],
		"hover_pressed": [ACCENT, Color(0.09, 0.23, 0.26, 0.8)],
		"disabled": [Color(0.82, 0.86, 1.0, 0.15), Color(0.02, 0.02, 0.035, 0.4)],
		"focus": [ACCENT, Color.TRANSPARENT],
	}
	for state in looks:
		var sb := StyleBoxFlat.new()
		sb.border_color = looks[state][0]
		sb.bg_color = looks[state][1]
		sb.set_border_width_all(1)
		sb.corner_radius_top_left = cut
		sb.corner_radius_bottom_right = cut
		sb.corner_detail = 1  # one segment per corner: a straight cut, not a curve
		sb.content_margin_left = 24
		sb.content_margin_right = 20
		if state == "focus":  # a second outline just outside, easy to spot from the keyboard
			sb.draw_center = false
			sb.set_border_width_all(2)
			sb.set_expand_margin_all(5)
			sb.corner_radius_top_left = cut + 3
			sb.corner_radius_bottom_right = cut + 3
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_color_override("font_disabled_color", Color(0.82, 0.86, 1.0, 0.32))
	b.add_theme_color_override("font_pressed_color", Color.WHITE)

func _cell(text: String, size: int, bright: bool) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	if not bright:
		l.add_theme_color_override("font_color", Color(0.62, 0.64, 0.72))
	return l

func _refresh() -> void:
	var keep := _selected
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_buttons.clear()
	var saves := Save.list()
	if saves.is_empty():
		var empty := Label.new()
		empty.text = "Nothing here yet. Press New to start."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_color_override("font_color", Color(0.6, 0.6, 0.66))
		_list.add_child(empty)
	for s in saves:
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = _group
		b.custom_minimum_size = Vector2(0, 84)
		_style(b, 16, 0.2)
		b.draw.connect(func() -> void:
			if b.button_pressed or _lit(b):
				b.draw_rect(Rect2(8, 12, 3, b.size.y - 24), ACCENT)
		)
		b.pressed.connect(_on_row.bind(str(s["id"])))
		b.gui_input.connect(_on_row_input.bind(str(s["id"])))
		_list.add_child(b)
		var lines := VBoxContainer.new()
		lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lines.alignment = BoxContainer.ALIGNMENT_CENTER
		lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lines.offset_left = 24
		lines.offset_right = -20
		lines.add_theme_constant_override("separation", 2)
		b.add_child(lines)
		var name_cell := _cell(str(s["name"]), 30, true)
		name_cell.clip_text = true
		name_cell.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lines.add_child(name_cell)
		var details := HBoxContainer.new()
		details.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lines.add_child(details)
		var age_cell := _cell(_group_name(s["age"]), 19, false)
		age_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		details.add_child(age_cell)
		details.add_child(_cell(_date(s["updated"]), 19, false))
		_buttons[str(s["id"])] = b
	_selected = keep if _buttons.has(keep) else ""
	if _selected != "":
		_buttons[_selected].button_pressed = true
	_update_buttons()

func _update_buttons() -> void:
	var picked := _selected != ""
	_load_btn.disabled = not picked
	_rename_btn.disabled = not picked
	_delete_btn.disabled = not picked

func _on_row(id: String) -> void:
	_selected = id
	_update_buttons()

func _on_row_input(event: InputEvent, id: String) -> void:
	if event is InputEventMouseButton and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
		_selected = id
		_on_load()

func _on_load() -> void:
	if _selected == "":
		return
	Save.current_id = _selected
	Save.current = Save.load_save(_selected)
	_enter()

func _on_new() -> void:
	var picker: Node = load(AGE_SCENE).instantiate()
	picker.picked.connect(_on_age_picked.bind(picker))
	add_child(picker)

func _on_age_picked(age: int, picker: Node) -> void:
	picker.queue_free()
	_pending_age = age
	_ask_name("Canvas %d" % (Save.list().size() + 1), _create)

func _create(new_name: String) -> void:
	var id := Save.new_save(new_name, _pending_age)
	Save.current_id = id
	Save.current = Save.load_save(id)
	_enter()

func _enter() -> void:
	if ResourceLoader.exists(MAIN_SCENE):
		get_tree().change_scene_to_file(MAIN_SCENE)
	else:
		_status.text = "main.tscn isn't here yet."

func _on_rename() -> void:
	var id := _selected
	if id == "":
		return
	_ask_name(_name_of(id), func(new_name: String) -> void:
		Save.rename(id, new_name)
		_refresh()
	)

func _on_delete() -> void:
	var id := _selected
	if id == "":
		return
	var dlg := ConfirmationDialog.new()
	dlg.title = "Delete"
	dlg.dialog_text = "Delete \"%s\"? This can't be undone." % _name_of(id)
	dlg.ok_button_text = "Delete"
	dlg.confirmed.connect(func() -> void:
		Save.delete(id)
		_refresh()
	)
	Settings.popup_dialog(self, dlg)
	dlg.get_cancel_button().grab_focus()  # a stray Enter must not delete

func _on_settings() -> void:
	var overlay: Node = load(SETTINGS_SCENE).instantiate()
	overlay.open()
	add_child(overlay)

func _on_quit() -> void:
	get_tree().quit()

func _ask_name(value: String, on_ok: Callable) -> void:
	var dlg := ConfirmationDialog.new()
	dlg.title = "Name"
	dlg.min_size = Vector2i(560, 0)
	var edit := LineEdit.new()
	edit.text = value
	edit.max_length = 40
	edit.add_theme_font_size_override("font_size", 34)
	dlg.add_child(edit)
	dlg.register_text_enter(edit)
	dlg.confirmed.connect(func() -> void:
		var typed := edit.text.strip_edges()
		on_ok.call(typed if typed != "" else value)  # no blank names in the list
	)
	Settings.popup_dialog(self, dlg)
	edit.grab_focus()
	edit.select_all()

func _name_of(id: String) -> String:
	return str(Save.load_save(id).get("name", id))

func _group_name(age: int) -> String:
	return str(Maths.group_for_age(age).get("name", ""))

func _date(unix: int) -> String:
	if unix <= 0:
		return "never"
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var t := Time.get_datetime_dict_from_unix_time(unix + bias)
	return "%d %s %d, %02d:%02d" % [t.day, MONTHS[t.month - 1], t.year, t.hour, t.minute]
