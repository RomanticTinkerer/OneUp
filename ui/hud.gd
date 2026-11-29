extends CanvasLayer
## HUD overlay for the number entry, merge preview, hints, control cues and pause menu.
## It shows the operator only next to the system cursor. Otherwise the drawn cursor is the sign.

signal resume_requested
signal settings_requested
signal quit_requested

@onready var wheel_indicator: Control = $WheelIndicator
@onready var op_label: Label = $WheelIndicator/OpLabel
@onready var typing_label: Label = $WheelIndicator/TypingLabel
@onready var merge_preview: Label = $MergePreview
@onready var hint_label: Label = $HintLabel
@onready var cue_label: Label = $CueLabel
@onready var pause_menu: PanelContainer = $PauseMenu

@onready var resume_btn: Button = $PauseMenu/VBox/ResumeBtn
@onready var settings_btn: Button = $PauseMenu/VBox/SettingsBtn
@onready var quit_btn: Button = $PauseMenu/VBox/QuitBtn

var _hint_tween: Tween
var _cue_tween: Tween
var _cue: String = ""
var _entry_open: bool = false
var _entry_text: String = ""
var _entry_rest_x: float

func _ready() -> void:
	if is_inside_tree():
		var settings_node: Node = get_node_or_null("/root/Settings")
		if settings_node != null and settings_node.has_method("ui_theme"):
			pause_menu.theme = settings_node.ui_theme()

	resume_btn.pressed.connect(func(): resume_requested.emit())
	settings_btn.pressed.connect(func(): settings_requested.emit())
	quit_btn.pressed.connect(func(): quit_requested.emit())

	merge_preview.text = ""
	hint_label.text = ""
	hint_label.modulate.a = 0.0
	typing_label.text = ""
	_entry_rest_x = typing_label.position.x
	pause_menu.visible = false

func _process(_delta: float) -> void:
	var mpos := get_viewport().get_mouse_position()
	wheel_indicator.position = mpos + Vector2(18, -24)
	wheel_indicator.visible = not pause_menu.visible
	op_label.visible = _uses_system_cursor()
	cue_label.visible = not pause_menu.visible
	if _entry_open:
		# Blinking caret. A space keeps the width about the same while it's off.
		var caret_on := Time.get_ticks_msec() % 1000 < 600 or _reduce_motion()
		typing_label.text = _entry_text + ("_" if caret_on else " ")
	if pause_menu.visible:
		# The drawn cursor sits under the menus. Set every frame because cursor.gd
		# hides the pointer again whenever a cursor setting changes.
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func set_current_op(op_text: String) -> void:
	op_label.text = op_text

func set_entry(open: bool, text: String = "") -> void:
	_entry_open = open
	_entry_text = text
	typing_label.text = text + "_" if open else ""

func shake_entry() -> void:
	var tw: Tween = create_tween()
	for dx in [-8.0, 8.0, -8.0, 8.0, 0.0]:
		tw.tween_property(typing_label, "position:x", _entry_rest_x + dx, 0.04)

## The dim line of control hints. Fades out, swaps, fades back in.
func set_cue(text: String) -> void:
	if text == _cue:
		return
	_cue = text
	if _cue_tween and _cue_tween.is_valid():
		_cue_tween.kill()
	_cue_tween = create_tween()
	_cue_tween.tween_property(cue_label, "modulate:a", 0.0, 0.12)
	_cue_tween.tween_callback(func(): cue_label.text = _cue)
	_cue_tween.tween_property(cue_label, "modulate:a", 1.0, 0.25)

func show_merge_preview(text: String) -> void:
	merge_preview.text = text

func clear_merge_preview() -> void:
	merge_preview.text = ""

func show_hint(text: String, is_error: bool = false) -> void:
	hint_label.text = text
	if is_error:
		hint_label.set("theme_override_colors/font_color", Color(1.0, 0.45, 0.45, 1.0))
	else:
		hint_label.set("theme_override_colors/font_color", Color(0.85, 0.95, 1.0, 1.0))
	
	if _hint_tween and _hint_tween.is_valid():
		_hint_tween.kill()
	
	hint_label.modulate.a = 1.0
	_hint_tween = create_tween()
	_hint_tween.tween_interval(1.8)
	_hint_tween.tween_property(hint_label, "modulate:a", 0.0, 0.7)

func set_pause_menu_visible(is_vis: bool) -> void:
	pause_menu.visible = is_vis
	if is_vis:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		resume_btn.grab_focus()
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _uses_system_cursor() else Input.MOUSE_MODE_HIDDEN

func _uses_system_cursor() -> bool:
	var settings_node: Node = get_node_or_null("/root/Settings")
	return settings_node != null and bool(settings_node.get_value("system_cursor"))

func _reduce_motion() -> bool:
	var settings_node: Node = get_node_or_null("/root/Settings")
	return settings_node != null and bool(settings_node.get_value("reduce_motion"))

func is_pause_menu_open() -> bool:
	return pause_menu.visible
