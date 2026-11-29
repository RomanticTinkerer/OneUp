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
}

signal changed(key: String)

var _cfg := ConfigFile.new()
var _ui_theme: Theme

func _ready() -> void:
	_cfg.load(PATH)  # no file yet just means defaults

func get_value(key: String, default = null):
	if _cfg.has_section_key("settings", key):
		return _cfg.get_value("settings", key)
	return default if default != null else DEFAULTS.get(key)

func set_value(key: String, value) -> void:
	_cfg.set_value("settings", key, value)
	_cfg.save(PATH)
	changed.emit(key)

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
	for cls in ["CheckButton", "CheckBox"]:
		for state in fills:
			t.set_stylebox(state, cls, StyleBoxEmpty.new())
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("101015")
	panel.set_corner_radius_all(20)
	panel.set_content_margin_all(20)
	t.set_stylebox("panel", "PanelContainer", panel)
	_ui_theme = t
	return t
