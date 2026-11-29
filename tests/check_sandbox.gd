extends SceneTree
## Headless interaction test: drives main.tscn with real input events.
## godot --headless --path . --script res://tests/check_sandbox.gd

const Maths := preload("res://math.gd")

var _main: Node2D
var _cursor: Node2D
var _mouse := Vector2.ZERO  # viewport coords
var _held_mask := 0
var _fails := 0

func _initialize() -> void:
	_run()

func _run() -> void:
	Engine.max_fps = 60  # keeps process and physics frames roughly in step
	# A script error stops the coroutine, so never hang forever.
	create_timer(60.0).timeout.connect(func():
		print("FAIL timeout (see script errors above)")
		quit(1))
	await process_frame
	root.size = Vector2i(1280, 720)  # headless starts at 64×64, which scales mouse positions
	await _frames(2)

	var settings := _autoload("Settings", "res://settings.gd")
	settings.set("_cfg", ConfigFile.new())  # defaults, ignore the user's settings (never written)
	var save := _autoload("Save", "res://save.gd")
	save.set("current_id", "")  # empty id = nothing is ever saved
	save.set("current", {})

	_main = load("res://main.tscn").instantiate()
	root.add_child(_main)
	_cursor = _main.get_node("Cursor")
	await _frames(5)

	# Bumping is only wanted in case 10. Elsewhere the test teleports the mouse.
	_cursor.set_physics_process(false)

	print("1. start state")
	_check(_texts() == ["1"], "one glyph '1'", _dump())

	print("2. ctrl+drag copies")
	await _drag(Vector2.ZERO, Vector2(300, 150), false, true)
	_check(_texts() == ["1", "1"] and _at(Vector2.ZERO) == "1" and _at(Vector2(300, 150)) == "1",
		"two '1' glyphs, original stayed", _dump())

	print("3. type 3 + Enter")
	await _type("3", Vector2(-300, -150))
	_check(_texts() == ["1", "1", "3"] and _at(Vector2(-300, -150)) == "3", "'3' spawned at the cursor", _dump())

	print("4. merge with wheel op")
	await _reset()
	await _type("1", Vector2.ZERO)
	await _type("3", Vector2(300, 150))
	await _scroll_to("+")
	await _drag(Vector2(300, 150), Vector2.ZERO)
	_check(_texts() == ["4"], "3 dropped on 1 with + gives one '4'", _dump())

	print("5. split 8 with × and merge back")
	await _reset()
	await _type("8", Vector2.ZERO)
	await _scroll_to("×")
	await _press(Vector2.ZERO, MOUSE_BUTTON_LEFT, true)
	_check(_row() == ["4", "×", "2"], "shift+press gives row 4 × 2", _dump())
	await _move(Vector2(200, 200))
	_check(_at(Vector2(200, 200)) == "2", "the '2' is held and follows the mouse", _dump())
	await _scroll_to("+")  # the row's × must win over the wheel
	var four := _pos_of("4")
	await _move(four)
	await _release(four)
	_check(_texts() == ["8"], "2 dropped back on 4 gives only '8'", _dump())

	print("6. neighbour order under −")
	await _reset()
	await _type("5", Vector2.ZERO)
	await _scroll_to("−")
	await _press(Vector2.ZERO, MOUSE_BUTTON_LEFT, true)
	var held_at := _pos_of("1")
	await _move(held_at)
	await _release(held_at)
	_check(_row() == ["6", "−", "1"], "split gives row 6 − 1", _dump())
	await _scroll_to("+")
	await _drag(_pos_of("6"), _pos_of("1"))
	_check(_texts() == ["5"], "6 dragged onto 1 gives '5' (not -5)", _dump())

	print("7. row eval")
	await _reset()
	await _build_row(["1", "+", "2", "×", "3", "="])
	var eq := _pos_of("=")
	_check(_row() == ["1", "+", "2", "×", "3", "=", "7"], "1 + 2 × 3 = shows 7", _dump())
	var seven := _pos_of("7")
	_check(seven.x > eq.x and absf(seven.y - eq.y) < 5.0, "'7' is right of '='", _dump())

	print("8. divide by zero")
	await _reset()
	await _build_row(["1", "÷", "0", "="])
	await _frames(10)
	_check(_row() == ["1", "÷", "0", "="], "no answer glyph, row intact", _dump())
	await _type("2", Vector2(0, 200))
	_check(_at(Vector2(0, 200)) == "2", "still responds to input", _dump())

	print("9. right click removes")
	await _reset()
	await _type("5", Vector2.ZERO)
	await _type("7", Vector2(300, 0))
	await _move(Vector2.ZERO)
	await _press(Vector2.ZERO, MOUSE_BUTTON_RIGHT)
	await _release(Vector2.ZERO, MOUSE_BUTTON_RIGHT)
	_check(_texts() == ["7"], "right click removed only the '5'", _dump())

	print("10. cursor bumping")
	await _reset()
	await _type("5", Vector2.ZERO)
	var five: Node2D = _glyphs()[0]
	await _park_cursor(Vector2(-200, 0))
	var moved := 0.0
	for x in range(-196, 1, 4):  # 4 px per physics frame, about 240 px/s
		_motion(Vector2(x, 0))
		await physics_frame
		moved = maxf(moved, five.global_position.length())
	for i in 60:
		await physics_frame
		moved = maxf(moved, five.global_position.length())
	_check(moved < 0.5, "slow approach leaves the glyph still", "moved %.2f px" % moved)
	# The squash proves the fast swing really hit, so "did not move" means something.
	await _park_cursor(Vector2(-200, 0))
	_motion(Vector2(200, 0))
	moved = 0.0
	var squashed := 0.0
	for i in 60:
		await physics_frame
		moved = maxf(moved, five.global_position.length())
		squashed = maxf(squashed, five._squash_scale.distance_to(Vector2.ONE))
	_check(squashed > 0.1, "fast swing squashes the glyph", "squash %.2f" % squashed)
	_check(moved < 0.5, "fast swing leaves the glyph still", "moved %.2f px" % moved)

	print("11. Esc mid-drag")
	_cursor.set_physics_process(false)
	await _reset()
	await _type("2", Vector2.ZERO)
	await _type("3", Vector2(300, 0))
	await _press(Vector2(300, 0))
	await _move(Vector2(10, 0))  # right on top of the 2
	await _key(KEY_ESCAPE)
	var held: Node2D = _glyphs().filter(func(g): return g.text == "3")[0]
	_check(_main.dragged_glyph == null and _cursor.grabbed_glyph == null and not held.is_grabbed,
		"pausing lets go of the glyph", _dump())
	_check(_cursor.paused, "cursor is paused with the menu", str(_cursor.paused))
	await _release(Vector2(10, 0))
	await _key(KEY_ESCAPE)
	await _move(Vector2(200, 200))
	_check(_texts() == ["2", "3"] and _at(Vector2(10, 0)) == "3" and not _cursor.paused,
		"after resume it stayed put, no merge", _dump())
	# Still holding the button after resume: letting go must not drop an operator.
	await _press(Vector2.ZERO)
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	await _release(Vector2.ZERO)
	_check(_texts() == ["2", "3"], "late release adds nothing", _dump())

	print("12. wide glyphs don't overlap")
	await _reset()
	await _build_row(["12", "×", "12", "="])
	await _check_spaced(["12", "×", "12", "=", "144"], 3, "144 after = keeps its distance")
	# Dragging a glyph back to the end of the row snaps it clear of its neighbour.
	var answer := _pos_of("144")
	await _drag(answer, Vector2(answer.x, 200))
	await _drag(Vector2(answer.x, 200), answer + Vector2(-20, 10))
	await _check_spaced(["12", "×", "12", "=", "144"], 3, "snapped 144 keeps its distance")
	# Wide enough that fixed 80 px cells would overlap.
	await _reset()
	await _build_row(["100", "×", "100", "="])
	await _check_spaced(["100", "×", "100", "=", "10000"], 3, "10000 after = keeps its distance")
	await _reset()
	await _type("10000", Vector2.ZERO)
	await _scroll_to("×")
	await _press(Vector2.ZERO, MOUSE_BUTTON_LEFT, true)
	await _check_spaced(["5000", "×", "2"], 0, "split row of wide pieces keeps its distance")
	await _release(_pos_of("2"))
	await _drag(_pos_of("2"), _pos_of("5000"))
	_check(_texts() == ["10000"], "and merges back through the row operator", _dump())

	print("13. the cursor shows the current operator")
	var hud_sign: Label = _main.get_node("HUD/WheelIndicator/OpLabel")
	var seen: Array = []
	var wrong: Array = []
	for i in _main.available_ops.size() + 1:
		var down: bool = i < _main.available_ops.size()  # all the way round, then one back up
		var button := MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
		_button(Vector2.ZERO, button, true)
		_button(Vector2.ZERO, button, false)
		await process_frame
		var op: String = _main.get_current_op()
		var want: String = Maths.OPERATORS.filter(func(o): return o.id == op)[0].label
		seen.append(_cursor.sign_label.text)
		if _cursor.sign_label.text != want:
			wrong.append("%s shows '%s'" % [op, _cursor.sign_label.text])
	_check(wrong.is_empty() and seen.has("|x|") and seen.has("+"), "sign follows the wheel", "%s, seen %s" % [wrong, seen])
	_check(_cursor.visible and not hud_sign.visible, "drawn cursor: no second sign in the hud", str(hud_sign.visible))
	settings.get("_cfg").set_value("settings", "system_cursor", true)  # not saved to disk
	settings.emit_signal("changed", "system_cursor")
	await _frames(2)
	_check(not _cursor.visible and hud_sign.is_visible_in_tree() and hud_sign.text == _cursor.sign_label.text,
		"system cursor: hud shows the sign instead", "%s %s" % [_cursor.visible, hud_sign.is_visible_in_tree()])

	print("14. undo and redo")
	settings.get("_cfg").set_value("settings", "system_cursor", false)
	settings.emit_signal("changed", "system_cursor")
	await _reset()
	_main._undo.clear()
	await _type("1", Vector2.ZERO)
	await _type("3", Vector2(300, 150))
	await _scroll_to("+")
	await _drag(Vector2(300, 150), Vector2.ZERO)
	_check(_texts() == ["4"], "merged into '4'", _dump())
	await _undo()
	_check(_texts() == ["1", "3"] and _at(Vector2.ZERO) == "1" and _at(Vector2(300, 150)) == "3",
		"ctrl+Z after a merge restores both numbers", _dump())
	await _undo(true)
	_check(_texts() == ["4"], "ctrl+shift+Z redoes the merge", _dump())
	await _undo()
	await _key(KEY_Y, 0, true)
	_check(_texts() == ["4"], "ctrl+Y redoes too", _dump())
	await _undo()
	await _undo()
	_check(_texts() == ["1"], "ctrl+Z after a spawn removes it", _dump())
	var steps: int = _main._undo.size()
	await _press(Vector2.ZERO)
	await _release(Vector2.ZERO)
	await _drag(Vector2.ZERO, Vector2.ZERO)
	_check(_main._undo.size() == steps and _texts() == ["1"], "a drag that does nothing adds no step",
		"%d steps, was %d, %s" % [_main._undo.size(), steps, _dump()])
	await _drag(Vector2.ZERO, Vector2(200, 100))
	await _undo()
	_check(_at(Vector2.ZERO) == "1", "ctrl+Z undoes a move", _dump())
	await _press(Vector2.ZERO, MOUSE_BUTTON_RIGHT)
	await _release(Vector2.ZERO, MOUSE_BUTTON_RIGHT)
	await _undo()
	_check(_texts() == ["1"], "ctrl+Z brings back a removed glyph", _dump())
	await _drag(Vector2.ZERO, Vector2(300, 150), false, true)
	await _undo()
	_check(_texts() == ["1"], "ctrl+Z removes a copy in one step", _dump())
	await _reset()
	await _type("8", Vector2.ZERO)
	await _scroll_to("×")
	await _drag(Vector2.ZERO, Vector2(200, 200), true)
	await _undo()
	_check(_texts() == ["8"], "ctrl+Z undoes split and drag in one step", _dump())
	await _reset()
	await _build_row(["1", "+", "2"])
	await _scroll_to("=")
	await _press(Vector2(0, 0))
	await _release(Vector2(0, 0))
	_check(_row() == ["1", "+", "2", "=", "3"], "clicked = answers", _dump())
	await _undo()
	_check(_row() == ["1", "+", "2"], "ctrl+Z removes = and its answer together", _dump())
	for i in 110:
		_main._record([])
	_check(_main._undo.size() == 100, "undo stack is capped", str(_main._undo.size()))

	print("15. E opens the number entry")
	var entry: Label = _main.get_node("HUD/WheelIndicator/TypingLabel")
	var cue: Label = _main.get_node("HUD/CueLabel")
	await _reset()
	await _move(Vector2(100, 100))
	await _key(KEY_E, "e".unicode_at(0))
	_check(_main.entry_open and entry.text.strip_edges() in ["", "_"], "E opens an empty entry", "'%s'" % entry.text)
	await _frames(40)
	_check(cue.text == _main.CUE_ENTRY, "cue shows the entry keys", cue.text)
	var cam: Vector2 = _main.camera.position
	Input.action_press("pan_left")
	await _frames(5)
	Input.action_release("pan_left")
	await _key(KEY_E, "e".unicode_at(0))
	_check(_main.camera.position == cam and _main.typing_buffer == "e", "no pan while open, E types e instead of reopening",
		"%s '%s'" % [_main.camera.position, _main.typing_buffer])
	await _key(KEY_BACKSPACE)
	for ch in "13":
		await _key(OS.find_keycode_from_string(ch), ch.unicode_at(0))
	await _key(KEY_BACKSPACE)
	await _key(KEY_2, "2".unicode_at(0))
	_check(entry.text.begins_with("12"), "entry shows what's typed", entry.text)
	await _key(KEY_ENTER)
	await _frames(2)
	_check(_texts() == ["12"] and _at(Vector2(100, 100)) == "12" and not _main.entry_open and entry.text == "",
		"E, 12, Enter spawns '12' at the cursor", _dump())
	await _key(KEY_E, "e".unicode_at(0))
	await _key(KEY_7, "7".unicode_at(0))
	await _key(KEY_ESCAPE)
	await _key(KEY_ENTER)
	_check(_texts() == ["12"] and not _main.entry_open and not _main.hud.is_pause_menu_open(),
		"Esc closes the entry, spawns nothing", _dump())
	await _key(KEY_5, "5".unicode_at(0))
	_check(_main.entry_open and _main.typing_buffer == "5", "a digit opens the same entry", _main.typing_buffer)
	await _key(KEY_ESCAPE)
	save.set("current", {"preset": "counting"})
	await _type("21", Vector2(-200, 0))
	_check(_texts() == ["12"] and _main.entry_open and _main.typing_buffer == "21",
		"too big for Counting: nothing spawns, entry stays", _dump())
	await _key(KEY_BACKSPACE)
	await _key(KEY_BACKSPACE)
	await _key(KEY_2, "2".unicode_at(0))
	await _key(KEY_0, "0".unicode_at(0))
	await _key(KEY_ENTER)
	await _frames(2)
	_check(_texts() == ["12", "20"], "20 is fine in Counting", _dump())
	save.set("current", {})

	print("16. control cues")
	await _move(Vector2(0, 250))
	await _frames(40)
	_check(cue.text == _main.CUE_IDLE, "idle cue", cue.text)
	await _move(Vector2(100, 100))
	await _frames(40)
	_check(cue.text == _main.CUE_HOVER and is_equal_approx(cue.modulate.a, 1.0), "cue changes over a number",
		"%s a=%.2f" % [cue.text, cue.modulate.a])
	await _press(Vector2(100, 100))
	await _frames(40)
	_check(cue.text == _main.CUE_DRAG, "drag cue", cue.text)
	await _release(Vector2(100, 100))
	await _key(KEY_ESCAPE)
	await _frames(2)
	_check(not cue.visible, "cue hidden while paused", str(cue.visible))
	await _key(KEY_ESCAPE)
	await _frames(2)
	_check(cue.visible and cue.mouse_filter == Control.MOUSE_FILTER_IGNORE, "back after resume, never blocks clicks",
		str(cue.visible))

	print("17. there is always a number")
	await _reset()
	_main._undo.clear()
	_main._redo.clear()
	_main.camera.position = Vector2(500, 300)  # so "middle of the view" isn't the origin
	await _frames(2)
	var mid: Vector2 = _main.camera.position
	var away := mid + Vector2(250, 150)
	await _type("5", away)
	await _right_click(away)
	_check(_texts() == ["1"] and _at(mid) == "1", "removing the only number leaves one '1' mid-view", _dump())
	await _undo()
	_check(_texts() == ["5"] and _at(away) == "5", "ctrl+Z brings the '5' back, auto '1' gone", _dump())
	await _undo(true)
	_check(_texts() == ["1"] and _at(mid) == "1", "redo gives the single '1' again", _dump())
	steps = _main._undo.size()
	await _right_click(mid)
	_check(_texts() == ["1"] and _at(mid) == "1" and _main._undo.size() == steps,
		"removing the mid-view '1' respawns it, no empty undo step", "%d steps, %s" % [_main._undo.size(), _dump()])
	await _move(mid)
	await _key(KEY_DELETE)
	await _frames(2)
	_check(_texts() == ["1"], "Delete key too", _dump())
	await _undo()
	await _undo()  # back to the empty canvas _reset left, which was never a real step
	_check(_texts() == ["1"] and _main._undo.is_empty(), "undo to a state with no numbers gives one '1', then ends",
		"%d steps, %s" % [_main._undo.size(), _dump()])
	await _undo()
	_check(_texts() == ["1"], "more ctrl+Z piles up nothing", _dump())
	await _scroll_to("+")
	await _press(away)
	await _release(away)
	_main.camera.position = Vector2(5000, 5000)
	await _frames(2)
	await _press(Vector2(5000, 5000))
	await _release(Vector2(5000, 5000))
	_check(_texts() == ["+", "+", "1"], "off-screen numbers count, no extra '1'", _dump())
	for case in [[], [{"text": "+", "x": 0.0, "y": 0.0}]]:
		_main.free()
		save.set("current", {"camera": {"x": -400.0, "y": 200.0, "zoom": 2.0}, "glyphs": case})
		_main = load("res://main.tscn").instantiate()
		root.add_child(_main)
		await _frames(3)
		_check(_texts().count("1") == 1 and _texts().size() == case.size() + 1 and _at(Vector2(-400, 200)) == "1"
				and _main._undo.is_empty(),
			"loading %s adds one '1' mid-view, no undo step" % ("operators only" if case else "an empty canvas"), _dump())

	print("18. double-click copies a number")
	await _reset()
	_main.camera.position = Vector2.ZERO
	_main.camera.zoom = Vector2.ONE
	await _frames(2)
	await _type("3", Vector2.ZERO)
	await _type("5", Vector2(100, 10))  # close enough that dropping the 3 would snap it into a row
	_main._undo.clear()
	await _press(Vector2.ZERO)
	await _move(Vector2(4, 3))  # a shaky click
	await _release(Vector2(4, 3))
	_check(_at(Vector2.ZERO) == "3" and _main._undo.is_empty(), "a shaky click moves nothing, no undo step",
		"%d steps, %s" % [_main._undo.size(), _dump()])
	await _double_click(Vector2.ZERO)
	_check(_texts() == ["3", "3", "5"] and _at(Vector2.ZERO) == "3" and _apart() and _main._undo.size() == 1,
		"double-click adds one clear copy in one step", "%d steps, %s" % [_main._undo.size(), _dump()])
	await _double_click(Vector2.ZERO)
	_check(_texts() == ["3", "3", "3", "5"] and _apart(), "a second copy takes a free spot", _dump())
	await _undo()
	await _undo()
	_check(_texts() == ["3", "5"] and _at(Vector2.ZERO) == "3", "ctrl+Z removes the copy", _dump())

	print("19. left-drag on empty space pans")
	await _scroll_to("+")
	var glyphs_before := _dump()
	steps = _main._undo.size()
	var start := Vector2(-300, 200)
	await _press(start)
	var from := _screen(start)
	for i in range(1, 9):
		_motion(root.get_canvas_transform().affine_inverse() * (from + Vector2(160, -80) * i / 8.0))
		await process_frame
	await _release(root.get_canvas_transform().affine_inverse() * (from + Vector2(160, -80)))
	var panned: Vector2 = _main.camera.position
	_check(panned.distance_to(Vector2(-160, 80)) < 1.0, "camera follows the mouse", str(panned))
	_check(_dump() == glyphs_before and _main._undo.size() == steps, "no operator, no undo step",
		"%d steps, was %d, %s" % [_main._undo.size(), steps, _dump()])
	await _move(Vector2(200, -200))
	_check(_main.camera.position == panned and not _main.is_panning, "stops on release", str(_main.camera.position))
	await _press(Vector2(-300, 200))
	await _release(Vector2(-300, 200))
	_check(_at(Vector2(-300, 200)) == "+" and _main._undo.size() == steps + 1, "a plain click still places the operator",
		_dump())

	print("20. open entry: click a number to apply the operator")
	save.set("current", {})
	_main.camera.position = Vector2.ZERO
	await _reset()
	await _type("3", Vector2.ZERO)
	_main._undo.clear()
	await _scroll_to("+")
	await _open_entry("5")
	await _move(Vector2.ZERO)
	await _frames(40)
	var preview: Label = _main.get_node("HUD/MergePreview")
	var hint: Label = _main.get_node("HUD/HintLabel")
	cue = _main.get_node("HUD/CueLabel")
	_check(preview.text == "3 + 5 = 8" and cue.text == _main.CUE_ENTRY, "hover shows the preview and the entry cue",
		"'%s' '%s'" % [preview.text, cue.text])
	await _press(Vector2.ZERO)
	await _release(Vector2.ZERO)
	_check(_texts() == ["8"] and _at(Vector2.ZERO) == "8" and not _main.entry_open and _main._undo.size() == 1
			and preview.text == "", "click turns 3 into 8 and closes the entry, one step", _dump())
	await _undo()
	_check(_texts() == ["3"] and _at(Vector2.ZERO) == "3", "ctrl+Z brings the 3 back", _dump())
	await _open_entry("5")
	await _double_click(Vector2.ZERO)
	_check(_texts() == ["8"], "a double-click applies once and copies nothing", _dump())
	await _undo()
	steps = _main._undo.size()
	for case in [["÷", "0", "divide by 0"], ["=", "5", "can't join"], ["sin", "5", "can't join"], ["+", "-", "Invalid number"],
			["+", "", "type a number"]]:
		await _scroll_to(case[0])
		await _open_entry(case[1])
		hint.text = ""
		await _double_click(Vector2.ZERO)
		_check(_texts() == ["3"] and _at(Vector2.ZERO) == "3" and _main.entry_open and _main.typing_buffer == case[1]
				and case[2] in hint.text and preview.text == "" and _main._undo.size() == steps,
			"%s '%s': hint, 3 unchanged, entry open" % [case[0], case[1]], "'%s' %s" % [hint.text, _dump()])
		await _key(KEY_ESCAPE)
	save.set("current", {"preset": "counting"})
	await _scroll_to("+")
	await _open_entry("18")
	await _press(Vector2.ZERO)
	await _release(Vector2.ZERO)
	_check(_texts() == ["3"] and _main.entry_open and "up to 20" in hint.text, "result past the preset limit is refused",
		"'%s' %s" % [hint.text, _dump()])
	await _key(KEY_ESCAPE)
	save.set("current", {})
	await _open_entry("7")
	await _drag(Vector2(-300, 200), Vector2(-200, 200))
	_check(_texts() == ["3"] and _main.entry_open and _main.camera.position != Vector2.ZERO,
		"dragging empty space pans, entry stays open", "%s %s" % [_main.camera.position, _dump()])
	await _double_click(Vector2(200, 100))
	_check(_texts() == ["3", "7"] and _at(Vector2(200, 100)) == "7" and not _main.entry_open,
		"clicking empty space adds the typed number there", _dump())
	await _undo()
	_check(_texts() == ["3"], "ctrl+Z removes it in one step", _dump())

	print("21. one-number operators work by click")
	save.set("current", {})
	_main.camera.position = Vector2.ZERO
	await _reset()
	await _type("-3", Vector2.ZERO)
	_main._undo.clear()
	await _scroll_to("abs")
	await _move(Vector2.ZERO)
	await _frames(40)
	_check(preview.text == "|−3| = 3" and cue.text == "click: apply |x|", "hover shows the preview and the cue",
		"'%s' '%s'" % [preview.text, cue.text])
	await _press(Vector2.ZERO)
	await _release(Vector2.ZERO)
	_check(_texts() == ["3"] and _at(Vector2.ZERO) == "3" and _main._undo.size() == 1,
		"click turns -3 into 3, one step", "%d steps, %s" % [_main._undo.size(), _dump()])
	await _undo()
	_check(_texts() == ["-3"] and _at(Vector2.ZERO) == "-3", "ctrl+Z brings -3 back", _dump())
	await _double_click(Vector2.ZERO)
	_check(_texts() == ["3"], "a double-click applies and copies nothing", _dump())
	for case in [["√", "9", "√9 = 3", "3"], ["!", "5", "5! = 120", "120"], ["sin", "π", "sin π = 0", "0"]]:
		await _reset()
		await _scroll_to(case[0])
		if case[1] == "π":
			await _open_entry("pi")
			await _move(Vector2(300, 150))
			await _key(KEY_ENTER)
			await _frames(2)
		else:
			await _type(case[1], Vector2(300, 150))
		await _move(Vector2(300, 150))
		var shown: String = preview.text
		await _press(Vector2(300, 150))
		await _release(Vector2(300, 150))
		_check(shown == case[2] and _texts() == [case[3]], "%s on %s gives %s" % [case[0], case[1], case[3]],
			"'%s' %s" % [shown, _dump()])
	await _reset()
	await _type("-9", Vector2.ZERO)
	await _scroll_to("!")
	_main._undo.clear()
	hint.text = ""
	await _press(Vector2.ZERO)
	await _release(Vector2.ZERO)
	_check(_texts() == ["-9"] and "!" in hint.text and _main._undo.is_empty(), "an error gives a hint, no step",
		"'%s' %s" % [hint.text, _dump()])
	await _reset()
	await _type("3", Vector2.ZERO)
	await _type("5", Vector2(300, 150))
	await _scroll_to("√")
	hint.text = ""
	await _press(Vector2.ZERO)
	await _move(Vector2(300, 150))
	await _frames(40)
	_check(preview.text == "" and cue.text == _main.CUE_DRAG_SIGN, "dragging offers no merge",
		"'%s' '%s'" % [preview.text, cue.text])
	await _release(Vector2(300, 150))
	_check(_texts() == ["3", "5"] and "√ works on one number: click it" == hint.text,
		"√: dropping 3 on 5 combines nothing", "'%s' %s" % [hint.text, _dump()])

	print("22. constant names in the entry")
	entry = _main.get_node("HUD/WheelIndicator/TypingLabel")
	for case in [["pi", "π"], ["tau", "τ"], ["phi", "φ"], ["PHI", "φ"], ["e", "e"]]:
		await _reset()
		await _move(Vector2(100, 100))
		await _key(KEY_E, "e".unicode_at(0))
		for ch in case[0]:
			await _key(OS.find_keycode_from_string(ch), ch.unicode_at(0))
		var typed: String = _main.typing_buffer
		await _frames(2)
		var entry_shows: bool = entry.text.begins_with(case[1])
		await _key(KEY_ENTER)
		await _frames(2)
		_check(typed == case[1] and entry_shows and _texts() == [case[1]] and not _main.entry_open,
			"E, %s shows and spawns %s" % [case[0], case[1]], "'%s' '%s' %s" % [typed, entry.text, _dump()])
	await _reset()
	await _type("3", Vector2.ZERO)
	cam = _main.camera.position
	for case in [["xyz", "I don't know 'xyz'"], ["2pi", "I don't know '2π'"], ["-phi", "I don't know '-φ'"],
			["wasd", "I don't know 'wasd'"], ["i", "I don't know 'i'"], ["1e5", "I don't know '1e5'"]]:
		hint.text = ""
		await _open_entry(case[0])
		await _key(KEY_ENTER)
		await _frames(2)
		_check(_texts() == ["3"] and _main.entry_open and hint.text == case[1], "%s: hint, nothing spawned" % case[0],
			"'%s' %s" % [hint.text, _dump()])
		await _key(KEY_ESCAPE)
	_check(_main.camera.position == cam, "typing letters never pans", str(_main.camera.position))
	var all_ops: Array[String] = _main.available_ops.duplicate()
	_main.available_ops.assign(["+", "="])
	_main.current_op_index = 0
	for case in [["phi", "π isn't switched on"], ["e", "e isn't switched on"]]:
		hint.text = ""
		await _open_entry(case[0])
		await _key(KEY_ENTER)
		await _double_click(Vector2.ZERO)
		_check(_texts() == ["3"] and _main.entry_open and case[1] in hint.text,
			"%s switched off: refused on Enter and on click" % case[0], "'%s' %s" % [hint.text, _dump()])
		await _key(KEY_ESCAPE)
	_main.available_ops.assign(all_ops)

	print("all good" if _fails == 0 else "check_sandbox: %d failed" % _fails)
	quit(1 if _fails > 0 else 0)

# --- setup and reading state ---

func _autoload(node_name: String, path: String) -> Node:
	var n := root.get_node_or_null(node_name)
	if n == null:
		n = load(path).new()
		n.name = node_name
		root.add_child(n)
	return n

func _check(ok: bool, msg: String, detail: String) -> void:
	if ok:
		print("  ok   ", msg)
	else:
		_fails += 1
		print("  FAIL ", msg, "  [got: ", detail, "]")

func _glyphs() -> Array:
	return _main.get_node("Glyphs").get_children().filter(func(g): return not g.is_queued_for_deletion())

func _texts() -> Array:
	var out := _glyphs().map(func(g): return g.text)
	out.sort()
	return out

## Texts from left to right.
func _row() -> Array:
	var list := _glyphs()
	list.sort_custom(func(a, b): return a.global_position.x < b.global_position.x)
	return list.map(func(g): return g.text)

func _at(pos: Vector2) -> String:
	for g in _glyphs():
		if g.global_position.distance_to(pos) < 5.0:
			return g.text
	return ""

func _pos_of(text: String) -> Vector2:
	for g in _glyphs():
		if g.text == text:
			return g.global_position
	return Vector2(9999, 9999)

func _dump() -> String:
	return ", ".join(_glyphs().map(func(g): return "%s@%s" % [g.text, Vector2i(g.global_position.round())]))

func _right_click(pos: Vector2) -> void:
	await _press(pos, MOUSE_BUTTON_RIGHT)
	await _release(pos, MOUSE_BUTTON_RIGHT)

func _reset() -> void:
	for g in _glyphs():
		g.queue_free()
	await _frames(2)

## No two glyphs' hit circles overlap.
func _apart() -> bool:
	var list := _glyphs()
	return list.all(func(a): return list.all(func(b): return a == b or a.global_position.distance_to(b.global_position) > a.radius * 2.0))

func _double_click(pos: Vector2) -> void:
	await _press(pos)
	await _release(pos)
	_held_mask = MOUSE_BUTTON_MASK_LEFT
	_button(pos, MOUSE_BUTTON_LEFT, true, false, false, true)
	await _frames(2)
	await _release(pos)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _park_cursor(pos: Vector2) -> void:
	_cursor.set_physics_process(false)
	_motion(pos)
	_cursor.global_position = pos
	_cursor.velocity = Vector2.ZERO
	_cursor.set_physics_process(true)
	for i in 10:
		await physics_frame

## The row reads `want`, and from pair `first` on, neighbours are at least 8 px apart.
func _check_spaced(want: Array, first: int, msg: String) -> void:
	await _frames(2)
	var list := _glyphs()
	list.sort_custom(func(a, b): return a.global_position.x < b.global_position.x)
	var gaps: Array = []
	for i in range(first, list.size() - 1):
		var a: Label = list[i].label
		var b: Label = list[i + 1].label
		var left_edge: float = list[i].global_position.x + a.get_minimum_size().x * a.scale.x / 2.0
		var right_edge: float = list[i + 1].global_position.x - b.get_minimum_size().x * b.scale.x / 2.0
		gaps.append(snappedf(right_edge - left_edge, 0.1))
	_check(_row() == want and gaps.all(func(g): return g >= 8.0), msg, "%s gaps %s" % [_dump(), gaps])

# --- input (all positions are world coords) ---

func _screen(world: Vector2) -> Vector2:
	return root.get_canvas_transform() * world

func _motion(world: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	var p := _screen(world)
	e.position = p
	e.global_position = p
	e.relative = p - _mouse
	e.button_mask = _held_mask
	_mouse = p
	_send(e)

func _move(world: Vector2) -> void:
	_motion(world)
	await _frames(2)

func _button(world: Vector2, button: MouseButton, pressed: bool, shift := false, ctrl := false, double := false) -> void:
	var e := InputEventMouseButton.new()
	e.position = _screen(world)
	e.global_position = e.position
	e.button_index = button
	e.pressed = pressed
	e.double_click = double
	e.shift_pressed = shift
	e.ctrl_pressed = ctrl
	e.button_mask = _held_mask
	_send(e)

func _send(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _press(world: Vector2, button := MOUSE_BUTTON_LEFT, shift := false, ctrl := false) -> void:
	await _move(world)
	_held_mask = 1 << (button - 1)
	_button(world, button, true, shift, ctrl)
	await _frames(2)

func _release(world: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	_held_mask = 0
	_button(world, button, false)
	await _frames(3)

func _drag(from: Vector2, to: Vector2, shift := false, ctrl := false) -> void:
	await _press(from, MOUSE_BUTTON_LEFT, shift, ctrl)
	for i in range(1, 9):
		_motion(from.lerp(to, i / 8.0))
		await process_frame
	await _frames(2)
	await _release(to)

func _undo(shift := false) -> void:
	await _key(KEY_Z, 0, true, shift)
	await _frames(2)

func _key(code: Key, unicode := 0, ctrl := false, shift := false) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.ctrl_pressed = ctrl
		e.shift_pressed = shift
		e.keycode = code
		e.physical_keycode = code
		e.unicode = unicode if pressed else 0
		e.pressed = pressed
		_send(e)
	await process_frame

func _open_entry(number: String) -> void:
	await _key(KEY_E, "e".unicode_at(0))
	for ch in number:
		await _key(OS.find_keycode_from_string(ch), ch.unicode_at(0))

func _type(number: String, at: Vector2) -> void:
	await _move(at)
	for ch in number:
		await _key(OS.find_keycode_from_string(ch), ch.unicode_at(0))
	await _key(KEY_ENTER)
	await _frames(2)

func _scroll_to(op: String) -> void:
	var label: Label = _main.get_node("HUD/WheelIndicator/OpLabel")
	for i in _main.available_ops.size() + 1:
		if label.text == op:
			return
		_button(_main.get_global_mouse_position(), MOUSE_BUTTON_WHEEL_DOWN, true)
		_button(_main.get_global_mouse_position(), MOUSE_BUTTON_WHEEL_DOWN, false)
		await process_frame
	_check(false, "wheel reaches " + op, label.text)

## Numbers are typed, operators are scrolled to and clicked onto empty space.
func _build_row(tokens: Array) -> void:
	for i in tokens.size():
		var pos := Vector2(-240 + 80 * i, 0)
		if tokens[i].is_valid_int():
			await _type(tokens[i], pos)
		else:
			await _scroll_to(tokens[i])
			await _press(pos)
			await _release(pos)
