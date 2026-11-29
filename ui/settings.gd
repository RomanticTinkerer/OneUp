extends CanvasLayer
## Settings overlay. It's a CanvasLayer above the HUD, so it covers the pause menu
## and ignores the canvas camera.
## Always the global settings. Opened with a save dictionary it also shows that
## canvas's age and one toggle per operator (the "advanced" part).

signal closed
signal ops_changed

const AGE_SCENE := "res://ui/age.tscn"
const Maths := preload("res://math.gd")

var _data = null
var _root: Control
var _age_label: Label
var _ops_box: VBoxContainer
var _fullscreen: CheckButton

## Call before or after add_child. No argument means global settings only.
func open(save_data = null) -> void:
	_data = save_data
	if is_node_ready():
		_build()

func _ready() -> void:
	Settings.changed.connect(_on_setting_changed)
	_build()

func _build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()

	_root = Control.new()
	_root.theme = Settings.ui_theme()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var bg := ColorRect.new()
	bg.color = Color("08080b")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 64)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	_root.add_child(margin)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	var inset := StyleBoxEmpty.new()  # room for focus rings and the scrollbar
	inset.content_margin_left = 12
	inset.content_margin_right = 28
	scroll.add_theme_stylebox_override("panel", inset)
	margin.add_child(scroll)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 14)
	scroll.add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.text = "Settings"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 56)
	head.add_child(title)
	var close := Button.new()
	close.text = "Close"
	close.custom_minimum_size = Vector2(180, 64)
	close.pressed.connect(_close)
	head.add_child(close)
	# Take the focus, or Space would press the pause menu button behind us again.
	close.grab_focus()

	_section(col, "This computer")

	var size_row := HBoxContainer.new()
	size_row.add_theme_constant_override("separation", 16)
	var size_label := Label.new()
	size_label.text = "Glyph size"
	size_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_row.add_child(size_label)
	var slider := HSlider.new()
	slider.min_value = 0.5
	slider.max_value = 2.0
	slider.step = 0.1
	slider.value = float(Settings.get_value("glyph_size"))
	slider.custom_minimum_size = Vector2(300, 40)
	size_row.add_child(slider)
	var size_value := Label.new()
	size_value.text = "%.1fx" % slider.value
	size_value.custom_minimum_size = Vector2(70, 0)
	size_row.add_child(size_value)
	col.add_child(size_row)
	slider.value_changed.connect(func(v: float) -> void:
		size_value.text = "%.1fx" % v
		Settings.set_value("glyph_size", v)
	)

	_check(col, "Fractions as decimals", "show_decimals")
	_check(col, "Sound", "sound")
	_check(col, "Reduce motion", "reduce_motion")
	_check(col, "Use system cursor", "system_cursor")
	_fullscreen = _check(col, "Fullscreen", "fullscreen")

	if _data is Dictionary:
		if not (_data.get("ops") is Array):
			_data["ops"] = []
		_section(col, "This canvas")
		var age_row := HBoxContainer.new()
		age_row.add_theme_constant_override("separation", 16)
		_age_label = Label.new()
		_age_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		age_row.add_child(_age_label)
		var change := Button.new()
		change.text = "Change"
		change.custom_minimum_size = Vector2(180, 64)
		change.pressed.connect(_change_age)
		age_row.add_child(change)
		col.add_child(age_row)
		_update_age_label()

		_section(col, "Advanced")
		_ops_box = VBoxContainer.new()
		_ops_box.add_theme_constant_override("separation", 6)
		col.add_child(_ops_box)
		_build_ops()

## F11 can flip fullscreen while this is open, so the switch has to follow.
func _on_setting_changed(key: String) -> void:
	if key == "fullscreen":
		_fullscreen.set_pressed_no_signal(bool(Settings.get_value(key)))

func _close() -> void:
	closed.emit()
	queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()

func _section(col: VBoxContainer, text: String) -> void:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	col.add_child(gap)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 34)
	col.add_child(l)

func _check(col: VBoxContainer, text: String, key: String) -> CheckButton:
	var c := CheckButton.new()
	c.text = text
	c.button_pressed = bool(Settings.get_value(key))
	c.toggled.connect(func(on: bool) -> void: Settings.set_value(key, on))
	col.add_child(c)
	return c

func _update_age_label() -> void:
	var age := int(_data.get("age", 3))
	_age_label.text = "Age %d  ·  %s" % [age, str(Maths.group_for_age(age).get("name", ""))]

func _build_ops() -> void:
	for c in _ops_box.get_children():
		_ops_box.remove_child(c)
		c.queue_free()
	# An operator's "group" may be a group id or a group name; accept both, and
	# still show operators whose group is unknown instead of losing them.
	var groups: Array = Maths.GROUPS.duplicate()
	var known := {}
	for g in groups:
		known[str(g.get("id", ""))] = true
		known[str(g.get("name", ""))] = true
	for op in Maths.OPERATORS:
		var key := str(op.get("group", ""))
		if not known.has(key):
			known[key] = true
			groups.append({"id": key, "name": key})
	for g in groups:
		var ids := [str(g.get("id", "")), str(g.get("name", ""))]
		var in_group: Array = []
		for op in Maths.OPERATORS:
			if str(op.get("group", "")) in ids:
				in_group.append(op)
		if in_group.is_empty():
			continue
		var head := Label.new()
		head.text = str(g.get("name", ""))
		head.add_theme_font_size_override("font_size", 22)
		head.add_theme_color_override("font_color", Color(0.62, 0.64, 0.72))
		_ops_box.add_child(head)
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 90)
		_ops_box.add_child(grid)
		for op in in_group:
			grid.add_child(_op_toggle(op))

func _op_toggle(op: Dictionary) -> CheckButton:
	var id := str(op.get("id", ""))
	var always := id == "=" or str(op.get("label", "")) == "="
	var c := CheckButton.new()
	c.custom_minimum_size = Vector2(190, 52)
	c.add_theme_font_size_override("font_size", 34)
	c.text = str(op.get("label", id))
	c.button_pressed = always or _data["ops"].has(id)
	c.disabled = always
	if always:
		return c  # = is always on and can't be switched off
	c.toggled.connect(func(on: bool) -> void:
		var ops: Array = _data["ops"]  # read now: an autosave may swap the array
		if on:
			if not ops.has(id):
				ops.append(id)
		else:
			ops.erase(id)
		ops_changed.emit()
	)
	return c

func _change_age() -> void:
	var picker: Node = load(AGE_SCENE).instantiate()
	picker.picked.connect(_on_age_picked.bind(picker))
	_root.add_child(picker)

func _on_age_picked(age: int, picker: Node) -> void:
	picker.queue_free()
	var group: Dictionary = Maths.group_for_age(age)
	var dlg := ConfirmationDialog.new()
	dlg.title = "Change age"
	dlg.dialog_text = "Change this canvas to age %d (%s)?\nIts operators go back to that age's defaults." % [age, str(group.get("name", ""))]
	dlg.ok_button_text = "Change"
	dlg.confirmed.connect(func() -> void:
		_data["age"] = age
		_data["ops"] = group["ops"].duplicate()
		_update_age_label()
		_build_ops()
		ops_changed.emit()
	)
	Settings.popup_dialog(_root, dlg)
