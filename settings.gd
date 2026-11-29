extends Node
## Global settings, shared by every save. Autoloaded as Settings.
## Lives in user://settings.cfg.

const PATH := "user://settings.cfg"

const DEFAULTS := {
	"glyph_size": 1.0,
	"show_decimals": false,
	"sound": true,
	"reduce_motion": false,
	"system_cursor": false,
	"fullscreen": false,
}

signal changed(key: String)

var _cfg := ConfigFile.new()
var _ui_theme: Theme

func _ready() -> void:
	_cfg.load(PATH)  # no file yet just means defaults
	if get_value("fullscreen"):  # off: leave the window as it was started
		_apply_fullscreen()

## F11 or Alt+Enter flips fullscreen on every screen. popup_dialog sends F11 from
## dialogs here too, because their keys don't reach the main window.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	if key.keycode == KEY_F11 or (key.alt_pressed and key.keycode == KEY_ENTER):
		get_viewport().set_input_as_handled()  # or Alt+Enter would also press Enter
		if not key.echo:
			set_value("fullscreen", not get_value("fullscreen"))

# ponytail: leaving fullscreen through the window manager isn't synced back, so the
# next F11 only catches the setting up. Watch the window mode if that bites.
func _apply_fullscreen() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if get_value("fullscreen") else DisplayServer.WINDOW_MODE_WINDOWED)

func get_value(key: String, default = null):
	if _cfg.has_section_key("settings", key):
		return _cfg.get_value("settings", key)
	return default if default != null else DEFAULTS.get(key)

func set_value(key: String, value) -> void:
	_cfg.set_value("settings", key, value)
	_cfg.save(PATH)
	if key == "fullscreen":
		_apply_fullscreen()
	changed.emit(key)

## Shows a ConfirmationDialog in the menu style, with big buttons. It frees itself.
func popup_dialog(parent: Node, dlg: ConfirmationDialog) -> void:
	dlg.theme = ui_theme()
	dlg.confirmed.connect(dlg.queue_free)
	dlg.canceled.connect(dlg.queue_free)
	dlg.window_input.connect(func(e: InputEvent) -> void:
		if e is InputEventKey and e.keycode == KEY_F11:  # Alt+Enter would also confirm the dialog
			_input(e))
	parent.add_child(dlg)
	dlg.popup_centered()

## One dark theme for every menu, so the three ui scenes look the same.
func ui_theme() -> Theme:
	if _ui_theme != null:
		return _ui_theme
	var t := Theme.new()
	t.default_font_size = 26
	t.set_color("font_color", "Label", Color.WHITE)
	var fills := {
		"normal": Color("1b1b23"),
		"hover": Color("2b2b37"),
		"pressed": Color("3a3a4a"),
		"focus": Color("232330"),
		"disabled": Color("15151a"),
	}
	for state in fills:
		var sb := StyleBoxFlat.new()
		sb.bg_color = fills[state]
		sb.set_corner_radius_all(16)
		sb.set_content_margin_all(14)
		t.set_stylebox(state, "Button", sb)
	t.set_color("font_color", "Button", Color.WHITE)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color(0.72, 0.76, 0.86))
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.45, 0.5))
	# Keyboard focus is a bright ring, drawn on top of the button.
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = Color("8f9bd0")
	ring.set_border_width_all(3)
	ring.set_corner_radius_all(16)
	t.set_stylebox("focus", "Button", ring)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var empty := StyleBoxEmpty.new()
		empty.content_margin_top = 8
		empty.content_margin_bottom = 8
		t.set_stylebox(state, "CheckButton", empty)
	var wide_ring: StyleBoxFlat = ring.duplicate()
	wide_ring.expand_margin_left = 10  # keeps the ring off the text
	wide_ring.expand_margin_right = 10
	t.set_stylebox("focus", "CheckButton", wide_ring)
	for color in ["font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(color, "CheckButton", Color.WHITE)
	# The stock switches are tiny and nearly invisible on black.
	for on in [true, false]:
		var icon := "checked" if on else "unchecked"
		t.set_icon(icon, "CheckButton", _switch(on, 1.0))
		t.set_icon(icon + "_disabled", "CheckButton", _switch(on, 0.5))

	# Dialogs (name, delete, change preset).
	var window := StyleBoxFlat.new()
	window.bg_color = Color("16161d")
	window.border_color = Color("3a3a4a")
	window.set_border_width_all(2)
	window.set_corner_radius_all(16)
	window.set_expand_margin_all(8)
	window.expand_margin_top = 56
	t.set_stylebox("embedded_border", "Window", window)
	t.set_stylebox("embedded_unfocused_border", "Window", window)
	t.set_constant("title_height", "Window", 48)
	t.set_font_size("title_font_size", "Window", 28)
	t.set_color("title_color", "Window", Color.WHITE)
	var body := StyleBoxFlat.new()
	body.bg_color = window.bg_color
	body.set_content_margin_all(16)
	t.set_stylebox("panel", "AcceptDialog", body)
	t.set_constant("buttons_min_width", "AcceptDialog", 180)
	t.set_constant("buttons_min_height", "AcceptDialog", 64)
	var field := StyleBoxFlat.new()
	field.bg_color = Color("08080b")
	field.set_corner_radius_all(12)
	field.set_content_margin_all(12)
	t.set_stylebox("normal", "LineEdit", field)
	t.set_stylebox("focus", "LineEdit", ring)
	t.set_color("font_color", "LineEdit", Color.WHITE)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("101015")
	panel.set_corner_radius_all(20)
	panel.set_content_margin_all(20)
	t.set_stylebox("panel", "PanelContainer", panel)
	_ui_theme = t
	return t

func _switch(on: bool, alpha: float) -> Texture2D:
	var img := Image.new()
	img.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="68" height="36"><g opacity="%s"><rect width="68" height="36" rx="18" fill="%s"/><circle cx="%d" cy="18" r="13" fill="#ffffff"/></g></svg>' % [alpha, "#4f9d69" if on else "#4a4a58", 50 if on else 18])
	return ImageTexture.create_from_image(img)
