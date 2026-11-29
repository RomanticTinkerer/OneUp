extends Control
## Title screen: pick a canvas, make one, rename, delete, settings.

const AGE_SCENE := "res://ui/age.tscn"
const SETTINGS_SCENE := "res://ui/settings.tscn"
const MAIN_SCENE := "res://main.tscn"
const Maths := preload("res://math.gd")
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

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
	var bg := ColorRect.new()
	bg.color = Color("08080b")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 72)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 48)
	add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 24)
	margin.add_child(col)

	var title := Label.new()
	title.text = "One Up"
	title.add_theme_font_size_override("font_size", 80)
	col.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)

	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_list)

	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 20)
	_status.add_theme_color_override("font_color", Color(0.6, 0.6, 0.66))
	col.add_child(_status)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	col.add_child(bar)
	bar.add_child(_button("New", _on_new))
	_load_btn = _button("Load", _on_load)
	bar.add_child(_load_btn)
	_rename_btn = _button("Rename", _on_rename)
	bar.add_child(_rename_btn)
	_delete_btn = _button("Delete", _on_delete)
	bar.add_child(_delete_btn)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(gap)
	bar.add_child(_button("Settings", _on_settings))
	bar.add_child(_button("Quit", _on_quit))

func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(150, 64)
	b.pressed.connect(action)
	return b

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
		empty.add_theme_color_override("font_color", Color(0.6, 0.6, 0.66))
		_list.add_child(empty)
	for s in saves:
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = _group
		b.custom_minimum_size = Vector2(0, 76)
		b.pressed.connect(_on_row.bind(str(s["id"])))
		b.gui_input.connect(_on_row_input.bind(str(s["id"])))
		_list.add_child(b)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 24
		row.offset_right = -24
		row.add_theme_constant_override("separation", 24)
		b.add_child(row)
		var name_cell := _cell(str(s["name"]), 30, true)
		name_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_cell.clip_text = true
		row.add_child(name_cell)
		row.add_child(_cell(_group_name(s["age"]), 24, false))
		row.add_child(_cell(_date(s["updated"]), 24, false))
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
