extends Control
## "How old are you?" Big number buttons 3 to 16+.
## Used by the title screen and by settings; both free it once picked.

signal picked(age: int)

const AGES := [3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15]  # 16+ is the last button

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
	box.add_theme_constant_override("separation", 40)
	center.add_child(box)

	var title := Label.new()
	title.text = "How old are you?"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 64)
	box.add_child(title)

	var grid := GridContainer.new()
	grid.columns = 7  # two full rows
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	box.add_child(grid)
	for age in AGES:
		grid.add_child(_number(str(age), age))
	grid.add_child(_number("16+", 16))

	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(240, 72)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.add_theme_font_size_override("font_size", 32)
	back.pressed.connect(queue_free)
	box.add_child(back)
	back.grab_focus()  # takes the focus off whatever is hidden behind us

func _number(text: String, age: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(150, 140)
	b.add_theme_font_size_override("font_size", 60)
	b.pressed.connect(func() -> void: picked.emit(age))
	return b

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()
