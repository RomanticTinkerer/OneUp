extends SceneTree
## The whole menu flow, headless. Run:
##   godot --headless --path . --script res://tests/check_flow.gd
## Buttons are clicked with real mouse events at their on-screen spot, so a button
## hidden under another layer fails here too. Only touches test_flow saves, and
## puts settings.cfg back the way it was.

const NAME := "test_flow canvas"
const ID := "test_flow_canvas"
const NEW_NAME := "test_flow renamed"
const CFG := "user://settings.cfg"

var _save: Node
var _settings: Node
var _fails := 0
var _had_cfg := false
var _old_cfg := PackedByteArray()

func _initialize() -> void:
	_run()

func _run() -> void:
	create_timer(60.0).timeout.connect(func():
		_check(false, "timeout (see script errors above)")
		_finish())
	await process_frame
	root.size = Vector2i(1280, 720)  # headless starts at 64x64, which scales mouse positions
	_had_cfg = FileAccess.file_exists(CFG)
	if _had_cfg:
		_old_cfg = FileAccess.get_file_as_bytes(CFG)
	_settings = _autoload("Settings", "res://settings.gd")
	_settings.set("_cfg", ConfigFile.new())  # start from defaults
	_save = _autoload("Save", "res://save.gd")
	_cleanup_saves()

	change_scene_to_file("res://ui/title.tscn")
	await _frames(5)

	print("1. new canvas: preset picker, then name")
	_check(_button("Load").disabled and _button("Delete").disabled, "Load and Delete wait for a selection")
	await _click(_button("New"))
	_check(_overlay("preset") != null, "New opens the preset picker")
	_check(root.gui_get_focus_owner() == _button("Counting", _overlay("preset")), "Counting has the focus")
	await _click(_button("Back", _overlay("preset")))
	_check(_overlay("preset") == null, "Back closes it")
	await _click(_button("New"))
	await _key(KEY_ESCAPE)
	_check(_overlay("preset") == null, "Esc closes it too")
	await _click(_button("New"))
	await _click(_button("Times", _overlay("preset")))
	var dlg := _dialog("Name")
	_check(dlg != null, "picking a preset asks for a name")
	await _key(KEY_F11)
	_check(_settings.get_value("fullscreen") == true and _dialog("Name") == dlg, "F11 works over a dialog")
	await _key(KEY_F11)
	await _type_name(dlg, NAME)
	await _click(dlg.get_ok_button())
	await _frames(5)
	_check(_scene() == "res://main.tscn", "OK enters the canvas")
	_check(_save.current_id == ID, "current save is %s: '%s'" % [ID, _save.current_id])
	_check(_save.current.get("preset") == "times", "times is in the save")
	var main := current_scene
	var hud := main.get_node("HUD")
	_check(_glyphs() == ["1 @ 0,0"], "starts with the lone 1: %s" % [_glyphs()])
	_check(not main.available_ops.has("÷") and main.available_ops.has("×"), "wheel has the Times operators: %s" % [main.available_ops])

	print("2. make something, then pause")
	_mouse_move(Vector2(900, 500))
	await _frames(2)
	for ch in "12":
		await _key(KEY_0 + int(ch), ch.unicode_at(0))
	await _key(KEY_ENTER)
	_check(_glyphs().size() == 2, "typing 12 + Enter spawns a glyph: %s" % [_glyphs()])
	var camera: Camera2D = main.get_node("Camera2D")
	camera.position = Vector2(120, -45)
	camera.zoom = Vector2(1.5, 1.5)
	await _frames(2)
	var made := _glyphs()
	await _key(KEY_3, "3".unicode_at(0))
	await _key(KEY_ENTER, 0, true)
	_check(_settings.get_value("fullscreen") == true and _glyphs() == made, "Alt+Enter on the canvas doesn't also spawn")
	await _key(KEY_F11)
	await _key(KEY_ESCAPE)  # drops the typed 3
	await _key(KEY_ESCAPE)
	_check(hud.is_pause_menu_open(), "Esc opens the pause menu")
	_check(_file().get("glyphs", []).size() == 2, "pausing saves")
	await _key(KEY_ESCAPE)
	_check(not hud.is_pause_menu_open(), "Esc again resumes")
	await _key(KEY_ESCAPE)
	await _click(_button("Resume", hud))
	_check(not hud.is_pause_menu_open(), "Resume button resumes")
	await _key(KEY_ESCAPE)

	print("3. settings over the pause menu")
	var resume_spot: Vector2 = _button("Resume", hud).get_global_rect().get_center()
	await _click(_button("Settings", hud))
	var panel := _overlay("settings")
	_check(panel != null, "Settings opens the overlay")
	_check(panel is CanvasLayer and panel.layer > hud.layer, "overlay is above the HUD, not moved by the camera")
	await _click_at(resume_spot)
	_check(hud.is_pause_menu_open(), "clicks don't fall through to the pause menu")
	await _key(KEY_SPACE, 32)
	await _frames(2)
	_check(_overlays("settings").size() <= 1, "Space doesn't stack a second overlay")
	if _overlay("settings") == null:  # Space pressed the focused Close button
		await _click(_button("Settings", hud))
	panel = _overlay("settings")

	await _click(_button("Sound", panel))
	_check(_settings.get_value("sound") == false, "Sound switches off")
	var cfg := ConfigFile.new()
	cfg.load(CFG)
	_check(cfg.get_value("settings", "sound", true) == false, "and lands in settings.cfg")
	await _click(_button("Reduce motion", panel))
	_check(_settings.get_value("reduce_motion") == true, "Reduce motion switches on")

	_check(_button("=", panel).disabled, "= can't be switched off")
	_check(_has_label(panel, "Preset: Times"), "settings name the preset")
	await _click(_button("÷", panel))
	_check(_has_label(panel, "Preset: Custom"), "a hand-edited ops list shows Custom")
	await _click(_button("÷", panel))
	_check(_has_label(panel, "Preset: Times"), "putting it back shows Times again")
	await _click(_button("÷", panel))
	_check(_save.current["ops"].has("÷") and main.available_ops.has("÷"), "ticking ÷ adds it to the save and the wheel")
	await _click(_button("+", panel))
	_check(not _save.current["ops"].has("+") and not main.available_ops.has("+"), "unticking + removes it")
	_check(_save.current["preset"] == "times", "ticking by hand keeps the stored preset")

	print("4. change preset")
	await _click(_button("Change", panel))
	await _key(KEY_ESCAPE)
	_check(_overlay("preset") == null and _overlay("settings") != null, "Esc closes only the preset picker")
	await _click(_button("Change", panel))
	await _click(_button("Powers", _overlay("preset")))
	dlg = _dialog("Change preset")
	_check(dlg != null, "changing preset asks first")
	await _click(dlg.get_cancel_button())
	_check(_save.current["preset"] == "times" and _save.current["ops"].has("÷"), "Cancel keeps preset and toggles")
	await _click(_button("Change", panel))
	await _click(_button("Powers", _overlay("preset")))
	dlg = _dialog("Change preset")
	await _click(dlg.get_ok_button())
	_check(_save.current["preset"] == "powers" and _has_label(panel, "Preset: Powers"), "preset is now powers")
	_check(_save.current["ops"].has("+") and _save.current["ops"].has("^"), "toggles reset to that preset: %s" % [_save.current["ops"]])
	_check(_sorted(_save.current["ops"]) == _sorted(load("res://math.gd").preset("powers").ops), "exactly its ops")
	_check(_button("^", panel).button_pressed and not _button("sin", panel).button_pressed, "switches show the new set")
	_check(main.available_ops.has("^"), "wheel follows")
	await _click(_button("%", panel))
	var ops := _sorted(_save.current["ops"])
	_check(not ops.has("%"), "% unticked")
	await _key(KEY_ESCAPE)
	_check(_overlay("settings") == null and hud.is_pause_menu_open(), "Esc closes settings, still paused")
	await _click(_button("Settings", hud))
	_check(not _button("%", _overlay("settings")).button_pressed, "reopened settings remember the toggles")
	await _click(_button("Close", _overlay("settings")))
	_check(_overlay("settings") == null, "Close button closes it")

	print("5. quit to title")
	await _click(_button("Quit to Title", hud))
	await _frames(5)
	_check(_scene() == "res://ui/title.tscn", "back on the title screen")
	var data := _file()
	_check(data.get("preset") == "powers" and not data.has("age"), "preset saved, no age")
	_check(_sorted(data.get("ops", [])) == ops, "ops saved: %s" % [data.get("ops")])
	_check(data.get("glyphs", []).size() == 2, "glyphs saved")
	_check(data.get("camera", {}) == {"x": 120.0, "y": -45.0, "zoom": 1.5}, "camera saved: %s" % [data.get("camera")])
	var row := _row(NAME)
	_check(row != null, "the save is listed")
	_check(_has_label(row, "Custom"), "listed as Custom, since % is unticked")

	print("6. load it back")
	await _click(row)
	await _click(_button("Load"))
	await _frames(5)
	_check(_scene() == "res://main.tscn", "Load enters the canvas")
	main = current_scene
	hud = main.get_node("HUD")
	camera = main.get_node("Camera2D")
	_check(_glyphs() == made, "same glyphs: %s" % [_glyphs()])
	_check(camera.position.is_equal_approx(Vector2(120, -45)) and camera.zoom.is_equal_approx(Vector2(1.5, 1.5)), "same camera")
	_check(_sorted(main.available_ops) == ops, "same operators: %s" % [main.available_ops])
	await _key(KEY_ESCAPE)
	await _click(_button("Quit to Title", hud))
	await _frames(5)

	print("7. rename")
	await _click(_row(NAME))
	await _click(_button("Rename"))
	dlg = _dialog("Name")
	await _type_name(dlg, "test_flow nope")
	await _click(dlg.get_cancel_button())
	_check(_row(NAME) != null, "Cancel keeps the old name")
	await _click(_button("Rename"))
	dlg = _dialog("Name")
	await _type_name(dlg, "   ")
	await _click(dlg.get_ok_button())
	_check(_row(NAME) != null, "a blank name keeps the old one")
	await _click(_button("Rename"))
	dlg = _dialog("Name")
	await _type_name(dlg, NEW_NAME)
	await _key(KEY_ENTER)
	await _frames(2)
	_check(_row(NEW_NAME) != null and _row(NAME) == null, "Enter renames it in the list")
	_check(_file().get("name") == NEW_NAME, "and in the file")
	_check(_dialogs().is_empty(), "no dialogs left behind")

	await _click(_row(NEW_NAME))
	await _click(_button("Load"))
	await _frames(5)
	await _key(KEY_ESCAPE)
	await _click(_button("Settings", current_scene))
	panel = _overlay("settings")
	await _click(_button("%", panel))
	await _click(_button("Close", panel))
	await _click(_button("Quit to Title", current_scene))
	await _frames(5)
	_check(_has_label(_row(NEW_NAME), "Powers"), "with all its ops back, the list says Powers")

	print("8. delete")
	await _click(_row(NEW_NAME))
	await _click(_button("Delete"))
	dlg = _dialog("Delete")
	_check(dlg != null, "Delete asks first")
	_check(dlg.gui_get_focus_owner() == dlg.get_cancel_button(), "Cancel has the focus")
	await _click(dlg.get_cancel_button())
	_check(_row(NEW_NAME) != null and not _file().is_empty(), "Cancel keeps the save")
	await _click(_button("Delete"))
	dlg = _dialog("Delete")
	await _click(dlg.get_ok_button())
	_check(_row(NEW_NAME) == null and _file().is_empty(), "confirming deletes it")
	_check(_button("Load").disabled, "nothing stays selected")
	_check(_dialogs().is_empty(), "no dialogs left behind")

	print("9. settings from the title")
	await _click(_button("Settings"))
	panel = _overlay("settings")
	_check(panel != null and _button("Sound", panel) != null, "global settings open")
	_check(_button("Change", panel) == null and _button("+", panel) == null, "no canvas section without a canvas")
	_check(not _button("Sound", panel).button_pressed, "Sound is still off")
	var full := _button("Fullscreen", panel)
	_check(_settings.get_value("fullscreen") == false, "Fullscreen is off by default")
	await _click(full)
	_check(_settings.get_value("fullscreen") == true and full.button_pressed, "Fullscreen switches on")
	await _key(KEY_F11)
	_check(_settings.get_value("fullscreen") == false and not full.button_pressed, "F11 turns it off and the switch follows")
	await _key(KEY_ENTER, 0, true)
	_check(_settings.get_value("fullscreen") == true and full.button_pressed, "Alt+Enter turns it on")
	await _key(KEY_F11)
	await _click(_button("Close", panel))
	_check(_overlay("settings") == null, "Close works")

	_finish()

func _finish() -> void:
	_cleanup_saves()
	if _had_cfg:
		var f := FileAccess.open(CFG, FileAccess.WRITE)
		f.store_buffer(_old_cfg)
		f.close()
	else:
		DirAccess.remove_absolute(CFG)
	if _fails == 0:
		print("check_flow: all good")
		quit(0)
	else:
		print("check_flow: %d failed" % _fails)
		quit(1)

func _check(ok: bool, msg: String) -> void:
	if ok:
		print("  ok   ", msg)
	else:
		_fails += 1
		print("  FAIL ", msg)

func _autoload(node_name: String, path: String) -> Node:
	var node := root.get_node_or_null(node_name)
	if node == null:
		node = load(path).new()
		node.name = node_name
		root.add_child(node)
	return node

func _cleanup_saves() -> void:
	for e in _save.list():
		if str(e["id"]).begins_with("test_flow"):
			_save.delete(e["id"])

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _scene() -> String:
	return current_scene.scene_file_path if current_scene != null else ""

## The first visible button with this text under `from` (default: the whole tree).
func _button(text: String, from: Node = null) -> Button:
	if from == null:
		from = root
	for b in from.find_children("*", "Button", true, false):
		if b.text == text and (b as Button).is_visible_in_tree():
			return b
	return null

## The title screen row showing this canvas name.
func _row(canvas_name: String) -> Button:
	for l in current_scene.find_children("*", "Label", true, false):
		if l.text == canvas_name and l.get_parent().get_parent() is Button:
			return l.get_parent().get_parent()
	return null

func _has_label(from: Node, text: String) -> bool:
	return from != null and from.find_children("*", "Label", true, false).any(func(l): return l.text == text)

func _overlays(script_name: String) -> Array:
	return root.find_children("*", "Node", true, false).filter(func(n):
		var s: Script = n.get_script()
		return s != null and s.resource_path == "res://ui/%s.gd" % script_name and not n.is_queued_for_deletion())

func _overlay(script_name: String) -> Node:
	var found := _overlays(script_name)
	return found.back() if not found.is_empty() else null

func _dialogs() -> Array:
	return root.find_children("*", "ConfirmationDialog", true, false).filter(func(d): return not d.is_queued_for_deletion())

func _dialog(title: String) -> ConfirmationDialog:
	for d in _dialogs():
		if d.title == title and d.visible:
			return d
	return null

func _type_name(dlg: ConfirmationDialog, text: String) -> void:
	var edit: LineEdit = dlg.find_children("*", "LineEdit", true, false)[0]
	edit.grab_focus()
	edit.select_all()
	for ch in text:  # typing replaces the selection
		await _key(KEY_NONE, ch.unicode_at(0))
	_check(edit.text == text, "typed '%s' into the name box" % text)

func _click(b: Button) -> void:
	if b == null:
		_check(false, "a button to click is missing")
		return
	var p := b.get_parent()
	while p != null:
		if p is ScrollContainer:
			p.ensure_control_visible(b)
		p = p.get_parent()
	await _frames(2)
	var spot := b.get_global_rect().get_center()
	if b.get_window() != root:  # dialogs are embedded windows with their own origin
		spot += Vector2(b.get_window().position)
	var hit := [false]
	var label := b.text
	b.pressed.connect(func(): hit[0] = true, CONNECT_ONE_SHOT)
	await _click_at(spot)
	if not hit[0]:
		_check(false, "clicking '%s' at %s reached it" % [label, spot])

func _mouse_move(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	root.push_input(motion, true)

func _click_at(pos: Vector2) -> void:
	_mouse_move(pos)
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		ev.pressed = down
		ev.position = pos
		ev.global_position = pos
		root.push_input(ev, true)
		await process_frame
	await _frames(2)

func _key(code: int, unicode: int = 0, alt := false) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.unicode = unicode if down else 0
		ev.alt_pressed = alt
		ev.pressed = down
		root.push_input(ev, true)
	await _frames(2)

func _glyphs() -> Array:
	var out: Array = []
	for g in current_scene.get_node("Glyphs").get_children():
		if not g.is_queued_for_deletion():
			out.append("%s @ %d,%d" % [g.text, roundi(g.global_position.x), roundi(g.global_position.y)])
	out.sort()
	return out

func _file() -> Dictionary:
	return _save.load_save(ID)

func _sorted(a: Array) -> Array:
	var out: Array = []
	for v in a:
		out.append(str(v))
	out.sort()
	return out
