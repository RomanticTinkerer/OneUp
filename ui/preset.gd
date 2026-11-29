extends Control
## Preset picker: one big button per preset, with the signs it switches on.
## Used by the title screen and by settings; both free it once picked.

signal picked(id: String)

const Maths := preload("res://math.gd")

func _ready() -> void:
	theme = Settings.ui_theme()

	var bg := ColorRect.new()
	bg.color = Color("08080b")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 28)
	center.add_child(box)

	var title := Label.new()
	title.text = "Pick your math"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 56)
	box.add_child(title)

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 14)
	box.add_child(rows)
	for p in Maths.PRESETS:
		rows.add_child(_choice(p))

	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(240, 72)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.add_theme_font_size_override("font_size", 32)
	back.pressed.connect(queue_free)
	box.add_child(back)

	# Counting is first. This also takes the focus off whatever is hidden behind us.
	(rows.get_child(0) as Button).grab_focus()

## Name on the left, its signs on the right. "=" is in every preset, so it's left out.
func _choice(p: Dictionary) -> Button:
	var b := Button.new()
	b.text = p["name"]
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(1000, 80)
	b.add_theme_font_size_override("font_size", 42)
	b.pressed.connect(func() -> void: picked.emit(p["id"]))
	for state in ["normal", "hover", "pressed"]:  # the name sits as far in as the signs
		var sb: StyleBox = theme.get_stylebox(state, "Button").duplicate()
		sb.content_margin_left = 28
		b.add_theme_stylebox_override(state, sb)

	var labels: Array = []
	for op in Maths.OPERATORS:
		if op["id"] != "=" and p["ops"].has(op["id"]):
			labels.append(op["label"])
	var signs := Label.new()
	signs.text = "  ".join(labels)
	signs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	signs.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	signs.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	signs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	signs.offset_right = -28
	signs.add_theme_font_size_override("font_size", 26)
	signs.add_theme_color_override("font_color", Color(0.72, 0.76, 0.86))
	b.add_child(signs)
	return b

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()
