extends Node2D
## Main canvas scene: camera, input, spawning, operator wheel, rows, and merging.

const Maths := preload("res://math.gd")
const GLYPH_SCENE := preload("res://glyph.tscn")
const SETTINGS_SCENE := "res://ui/settings.tscn"
const TITLE_SCENE := "res://ui/title.tscn"
## Space between two glyphs in a row, edge to edge. Single digits sit about 80 apart.
const GAP := 44.0
## Glyphs on one line with at most this much space between them are one row.
const ROW_GAP := 100.0
const UNDO_MAX := 100
## Mouse travel in screen pixels below which a press and release is a click, not a drag.
const CLICK_SLOP := 8.0
const CUE_IDLE := "scroll: sign · click: place · drag: pan · E: number · ctrl+Z: undo · esc: menu"
const CUE_HOVER := "drag: move · shift+drag: split · ctrl+drag: copy · double-click: copy · right-click: remove"
const CUE_DRAG := "drop on a number to merge · drop by a row to join"
const CUE_DRAG_SIGN := "drop by a row to join"
const CUE_ENTRY := "enter: add · click a number: apply · pi, tau, phi, e: constants · esc: cancel"
## What a typed number is made of. The entry also takes letters, for constant names.
const NUMBER_CHARS := "0123456789-./"
const LETTERS := "abcdefghijklmnopqrstuvwxyz"

@onready var background_material: ShaderMaterial = $BackgroundLayer/VoidBackground.material
@onready var camera: Camera2D = $Camera2D
@onready var glyphs_container: Node2D = $Glyphs
@onready var cursor: Node2D = $Cursor
@onready var hud: CanvasLayer = $HUD

var available_ops: Array[String] = ["+", "−", "×", "÷", "="]
var current_op_index: int = 0

var dragged_glyph: Node2D = null
var drag_start_mouse_pos: Vector2 = Vector2.ZERO
var drag_start_glyph_pos: Vector2 = Vector2.ZERO
var click_on_empty: bool = false
var _plain_grab: bool = false  # moving a glyph, not a split or a copy
var hovered_glyph: Node2D = null

var is_panning: bool = false
var pan_start_mouse: Vector2 = Vector2.ZERO
var pan_start_cam_pos: Vector2 = Vector2.ZERO

var entry_open: bool = false
var typing_buffer: String = ""
## The last left click went to the entry, so a second one right after isn't a double-click copy.
var _entry_took_click: bool = false
## This press is the second half of a double-click that started on the entry.
var _after_entry_click: bool = false
## Glyph lists from before each change. Memory only, never saved.
var _undo: Array = []
var _redo: Array = []
var _drag_before: Array = []
var autosave_timer: float = 0.0

func _ready() -> void:
	# Build canvas from Save.current or default
	var save_data: Dictionary = {}
	var save_node: Node = get_node_or_null("/root/Save")
	if save_node != null and "current" in save_node and save_node.current is Dictionary:
		save_data = save_node.current
	
	if save_data.is_empty():
		_init_default_canvas()
	else:
		_load_canvas(save_data)
	_ensure_number()
	
	_refresh_operator_wheel()

	hud.resume_requested.connect(_on_resume)
	hud.settings_requested.connect(_on_settings)
	hud.quit_requested.connect(_on_quit_to_title)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_state()

func _process(delta: float) -> void:
	autosave_timer += delta
	if autosave_timer >= 60.0:
		autosave_timer = 0.0
		save_state()

	_handle_pan_keys(delta)
	_update_background_shader()
	_update_hover()
	_update_merge_preview()
	_update_cue()

func _update_cue() -> void:
	var cue := CUE_IDLE
	if entry_open:
		cue = CUE_ENTRY
	elif dragged_glyph != null:
		var can_merge: bool = Maths.is_number(dragged_glyph.text) and not Maths.is_unary(get_current_op())
		cue = CUE_DRAG if can_merge else CUE_DRAG_SIGN
	elif is_instance_valid(hovered_glyph) and Maths.is_number(hovered_glyph.text):
		cue = CUE_HOVER
		if Maths.is_unary(get_current_op()):
			cue = "click: apply " + Maths._label(get_current_op())
	hud.set_cue(cue)

func _handle_pan_keys(delta: float) -> void:
	if hud.is_pause_menu_open() or entry_open:
		return
	
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_action_pressed("pan_left"):
		dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_action_pressed("pan_right"):
		dir.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_action_pressed("pan_up"):
		dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_action_pressed("pan_down"):
		dir.y += 1.0
	
	if dir != Vector2.ZERO:
		var speed: float = 550.0 / camera.zoom.x
		camera.position += dir.normalized() * speed * delta

func _update_background_shader() -> void:
	if background_material != null:
		background_material.set_shader_parameter("cam_pos", camera.position)
		background_material.set_shader_parameter("cam_zoom", camera.zoom.x)
		background_material.set_shader_parameter("screen_size", get_viewport_rect().size)

func _update_hover() -> void:
	var mpos: Vector2 = get_global_mouse_position()
	var prev_hover: Node2D = hovered_glyph
	var found: Node2D = null

	if dragged_glyph == null:
		for g in glyphs_container.get_children():
			if not is_instance_valid(g):
				continue
			var r: float = g.radius if "radius" in g else 36.0
			if g.global_position.distance_to(mpos) <= r:
				found = g
				break

	hovered_glyph = found
	if prev_hover != hovered_glyph:
		if is_instance_valid(prev_hover) and "is_hovered" in prev_hover:
			prev_hover.is_hovered = false
		if is_instance_valid(hovered_glyph) and "is_hovered" in hovered_glyph:
			hovered_glyph.is_hovered = true

func _update_merge_preview() -> void:
	# Hovering a number shows what clicking it would make: with the entry open,
	# or with a one-number operator picked.
	var op := get_current_op()
	if (entry_open or Maths.is_unary(op)) and dragged_glyph == null and is_instance_valid(hovered_glyph) \
			and Maths.is_number(hovered_glyph.text):
		var number: String = hovered_glyph.text
		var applied := _apply_result(number) if entry_open else _unary_result(number)
		if applied.ok:
			var shown := "%s %s %s" % [number, op, typing_buffer] if entry_open else _unary_text(op, number)
			hud.show_merge_preview("%s = %s" % [shown, applied.text])
		else:
			hud.clear_merge_preview()
		return
	
	if dragged_glyph == null or not Maths.is_number(dragged_glyph.text):
		hud.clear_merge_preview()
		return
	
	var target: Node2D = _get_merge_target(dragged_glyph)
	if target == null:
		hud.clear_merge_preview()
		return
	
	var m: Array = _resolve_merge(dragged_glyph, target)
	var res: Dictionary = _merge_result(m, _get_intermediate_glyph(dragged_glyph, target))
	if res.get("ok", false):
		hud.show_merge_preview("%s %s %s = %s" % [m[0], m[1], m[2], res.get("text", "")])
	else:
		hud.clear_merge_preview()

func _unhandled_input(event: InputEvent) -> void:
	if hud.is_pause_menu_open():
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			_on_resume()
			get_viewport().set_input_as_handled()
		return

	# Typing digits
	if event is InputEventKey and event.pressed and not event.echo:
		if _handle_typing_key(event):
			get_viewport().set_input_as_handled()
			return

	# Mouse buttons
	if event is InputEventMouseButton:
		_handle_mouse_button(event)
	elif event is InputEventMouseMotion:
		_handle_mouse_motion(event)

func _handle_typing_key(event: InputEventKey) -> bool:
	if event.is_command_or_control_pressed() and (event.keycode == KEY_Z or event.keycode == KEY_Y):
		if not entry_open:
			if event.keycode == KEY_Y or event.shift_pressed:
				_step_history(_redo, _undo)
			else:
				_step_history(_undo, _redo)
		return true

	# Digits, -, . and /
	var u: int = event.unicode
	var typed := char(u) if u != 0 and NUMBER_CHARS.contains(char(u)) else ""

	if entry_open:
		# The open entry takes every key, so nothing pans, zooms or deletes.
		if event.keycode == KEY_ESCAPE:
			_close_entry()
		elif event.keycode == KEY_BACKSPACE:
			_set_entry(typing_buffer.left(-1))
		elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			# Not mid-drag: it would end up in the wrong order in the undo stack.
			if dragged_glyph == null:
				_submit_typing(get_global_mouse_position())
		elif typed != "":
			_set_entry(typing_buffer + typed)
		elif u != 0 and LETTERS.contains(char(u).to_lower()) and not event.is_command_or_control_pressed():
			_set_entry(_with_symbol(typing_buffer + char(u).to_lower()))
		return true

	# E or typing a number straight away opens the entry.
	if dragged_glyph == null:
		if event.keycode == KEY_E and not event.is_command_or_control_pressed():
			_set_entry("")
			return true
		if typed != "":
			_set_entry(typed)
			return true

	if event.keycode == KEY_ESCAPE:
		_open_pause_menu()
		return true

	if event.keycode == KEY_DELETE:
		if hovered_glyph != null:
			_delete_hovered()
			return true

	# Zoom with + and - keys
	if event.keycode == KEY_PLUS or event.keycode == KEY_EQUAL or event.keycode == KEY_KP_ADD:
		_zoom_at(get_global_mouse_position(), 1.15)
		return true
	if event.keycode == KEY_MINUS or event.keycode == KEY_KP_SUBTRACT:
		_zoom_at(get_global_mouse_position(), 1.0 / 1.15)
		return true

	return false

## Opens the number entry at the cursor, or changes what's in it.
func _set_entry(text: String) -> void:
	entry_open = true
	typing_buffer = text
	hud.set_entry(true, text)

## Swaps a constant's name at the end for its symbol: "phi" becomes "φ".
func _with_symbol(text: String) -> String:
	for word: String in Maths.CONSTANT_NAMES:
		if text.ends_with(word):
			return text.trim_suffix(word) + Maths.CONSTANT_NAMES[word]
	return text

## Why the entry can't be used as it is, or "" if it can.
func _entry_error() -> String:
	if typing_buffer.is_empty():
		return "type a number first"
	if typing_buffer in Maths.CONSTANT_NAMES.values():
		var switch := "e" if typing_buffer == "e" else "π"  # τ and φ share π's switch
		return "" if available_ops.has(switch) else "%s isn't switched on in this preset" % switch
	# Only a bare constant or a bare number. This also keeps out i and 1e5.
	if not typing_buffer.lstrip(NUMBER_CHARS).is_empty():
		return "I don't know '%s'" % typing_buffer
	return "" if Maths.is_number(typing_buffer) else "Invalid number: " + typing_buffer

func _close_entry() -> void:
	entry_open = false
	typing_buffer = ""
	hud.set_entry(false)

## Adds the typed number at `at`: Enter, or a click on empty space.
func _submit_typing(at: Vector2) -> void:
	var val: String = typing_buffer
	if val.is_empty():
		_close_entry()
		return
	var error := _entry_error()
	if error.begins_with("Invalid number"):
		_close_entry()
		hud.show_hint(error, true)
		return
	if error.is_empty() and _over_limit(val):
		error = _limit_hint()
	if not error.is_empty():
		# Stays open so it can be fixed with Backspace.
		hud.shake_entry()
		hud.show_hint(error, true)
		return
	_close_entry()
	var before := _glyph_list()
	spawn_glyph(val, at)
	_record(before)

## True if the number is past the preset's biggest one (0 means no limit).
func _over_limit(number: String) -> bool:
	var limit := _max_number()
	var parts := number.trim_prefix("≈").split("/")
	var magnitude: float = absf(parts[0].to_float() / (parts[1].to_float() if parts.size() > 1 else 1.0))
	return limit > 0 and magnitude > limit

func _limit_hint() -> String:
	return "numbers go up to %d here" % _max_number()

## What clicking this number makes while the entry is open: {ok, text} or {ok, error}.
func _apply_result(number: String) -> Dictionary:
	var op := get_current_op()
	var error := _entry_error()
	if not error.is_empty():
		return {"ok": false, "error": error}
	# merge() would read "3 sin 5" as 3 × sin 5, so only two-number operators get through.
	if not Maths._is_binary_op(op):
		return {"ok": false, "error": "%s can't join two numbers" % Maths._label(op)}
	var res: Dictionary = Maths.merge(number, op, typing_buffer)
	if _over_limit(typing_buffer) or (res.ok and _over_limit(res.text)):
		return {"ok": false, "error": _limit_hint()}
	return res

## What clicking this number makes with a one-number operator: {ok, text} or {ok, error}.
func _unary_result(number: String) -> Dictionary:
	var res: Dictionary = Maths.apply_unary(get_current_op(), number)
	if res.ok and _over_limit(res.text):
		return {"ok": false, "error": _limit_hint()}
	return res

## How a one-number operator reads on a number: |−3|, √9, 5!, sin π.
func _unary_text(op: String, number: String) -> String:
	var n := number.replace("-", "−")
	if op == "abs":
		return "|%s|" % n
	if op == "!" or op == "%":
		return n + op
	return ("√%s" if op == "√" else op + " %s") % n

## A clicked number takes the current operator and the typed number: 3, +, 5 gives 8.
func _apply_entry(target: Node2D) -> void:
	_entry_took_click = true
	if _apply_to(target, _apply_result(target.text)):
		_close_entry()

## Puts a click's result on the clicked number. False if there isn't one: it shakes.
func _apply_to(target: Node2D, res: Dictionary) -> bool:
	if not res.ok:
		target.shake()
		hud.show_hint(str(res.error), true)
		return false
	hud.clear_merge_preview()
	target.text = str(res.text)
	target.squash(0.13)
	_record(_drag_before)
	return true

func _delete_hovered() -> void:
	var before := _glyph_list()
	hovered_glyph.queue_free()
	hovered_glyph = null
	_record(before)

## Call after a change with the glyph list from before it. Does nothing if nothing changed.
func _record(before: Array) -> void:
	_ensure_number()  # first, so the new 1 is part of this change's undo step
	if _same_glyphs(before, _glyph_list()):
		return
	_undo.append(before)
	if _undo.size() > UNDO_MAX:
		_undo.pop_front()
	_redo.clear()

func _same_glyphs(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if a[i].text != b[i].text or Vector2(a[i].x, a[i].y).distance_to(Vector2(b[i].x, b[i].y)) > 0.5:
			return false
	return true

## Undo is (_undo, _redo), redo is the other way round.
func _step_history(from: Array, to: Array) -> void:
	if dragged_glyph != null or from.is_empty():
		return
	to.append(_glyph_list())
	for g in glyphs_container.get_children():
		glyphs_container.remove_child(g)  # gone now, not at the end of the frame
		g.queue_free()
	hovered_glyph = null
	_spawn_list(from.pop_back())
	_ensure_number()

## The canvas always has a number. If none is left anywhere, a 1 pops up mid-view.
func _ensure_number() -> void:
	if not _glyph_list().any(func(g): return Maths.is_number(g.text)):
		spawn_glyph("1", camera.position)

func _handle_mouse_button(event: InputEventMouseButton) -> void:
	# Scroll wheel: operator cycling or camera zoom (with Ctrl)
	if event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if event.ctrl_pressed:
				_zoom_at(get_global_mouse_position(), 1.12)
			else:
				_cycle_operator(-1)
			return
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if event.ctrl_pressed:
				_zoom_at(get_global_mouse_position(), 1.0 / 1.12)
			else:
				_cycle_operator(1)
			return

	# Middle drag: camera pan
	if event.button_index == MOUSE_BUTTON_MIDDLE:
		if event.pressed:
			_start_pan(event.position)
		else:
			is_panning = false
		return

	# Right click: remove glyph OR right drag pan on empty space
	if event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			if hovered_glyph != null:
				_delete_hovered()
			else:
				_start_pan(event.position)
		else:
			is_panning = false
		return

	# Left button
	if event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			drag_start_mouse_pos = event.position
			var clicked_glyph: Node2D = _find_glyph_at(get_global_mouse_position())
			click_on_empty = clicked_glyph == null
			_plain_grab = false
			_after_entry_click = event.double_click and _entry_took_click
			if clicked_glyph != null:
				# One undo step per gesture, recorded when the glyph is let go.
				_drag_before = _glyph_list()
				if event.shift_pressed:
					_try_split_glyph(clicked_glyph)
				elif event.ctrl_pressed:
					# Ctrl + drag copies
					var copy_g: Node2D = spawn_glyph(clicked_glyph.text, clicked_glyph.global_position)
					_start_drag(copy_g)
				elif event.double_click and Maths.is_number(clicked_glyph.text) \
						and not entry_open and not _entry_took_click and not Maths.is_unary(get_current_op()):
					_duplicate(clicked_glyph)
				else:
					_plain_grab = true
					_start_drag(clicked_glyph)
			else:
				dragged_glyph = null
			_entry_took_click = false
		else:
			var is_click: bool = event.position.distance_to(drag_start_mouse_pos) < CLICK_SLOP
			if dragged_glyph != null:
				if is_click and _plain_grab:
					# Just a click (maybe the first of a double-click): put it back, drop nothing.
					var clicked: Node2D = dragged_glyph
					clicked.global_position = drag_start_glyph_pos
					_end_drag()
					if entry_open and Maths.is_number(clicked.text):
						_apply_entry(clicked)
					elif Maths.is_unary(get_current_op()) and Maths.is_number(clicked.text) and not _after_entry_click:
						_apply_to(clicked, _unary_result(clicked.text))
				else:
					_finish_drag()
			elif click_on_empty:
				# Click on empty space adds the typed number if the entry is open, else the operator
				if is_click and entry_open:
					_entry_took_click = true
					_submit_typing(get_global_mouse_position())
				elif is_click:
					var before := _glyph_list()
					var dropped: Node2D = spawn_glyph(get_current_op(), get_global_mouse_position())
					if dropped.text == "=":
						_eval_row_at_equal(dropped)
					_record(before)
			else:
				is_panning = false
			click_on_empty = false

func _start_pan(mouse: Vector2) -> void:
	is_panning = true
	pan_start_mouse = mouse
	pan_start_cam_pos = camera.position

func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	# A left press on empty space that moves is a pan, so it no longer places anything.
	if click_on_empty and event.button_mask & MOUSE_BUTTON_MASK_LEFT \
			and event.position.distance_to(drag_start_mouse_pos) >= CLICK_SLOP:
		click_on_empty = false
		_start_pan(drag_start_mouse_pos)
	if is_panning:
		var delta_px: Vector2 = event.position - pan_start_mouse
		camera.position = pan_start_cam_pos - (delta_px / camera.zoom.x)
	elif dragged_glyph != null:
		dragged_glyph.global_position = get_global_mouse_position()

func _zoom_at(pivot: Vector2, factor: float) -> void:
	var old_zoom: float = camera.zoom.x
	var new_zoom: float = clampf(old_zoom * factor, 0.25, 4.0)
	if is_equal_approx(old_zoom, new_zoom):
		return
	var mouse_world: Vector2 = get_global_mouse_position()
	camera.zoom = Vector2(new_zoom, new_zoom)
	var new_mouse_world: Vector2 = get_global_mouse_position()
	camera.position += (mouse_world - new_mouse_world)

func _start_drag(g: Node2D) -> void:
	dragged_glyph = g
	drag_start_glyph_pos = g.global_position
	if "is_grabbed" in g:
		g.is_grabbed = true
	if "grabbed_glyph" in cursor:
		cursor.grabbed_glyph = g

## Copies a number down and to the right: off its row, further down if that spot is taken.
func _duplicate(g: Node2D) -> void:
	var before := _glyph_list()
	var step: float = g.radius * 1.5
	var c: Node2D = spawn_glyph(g.text, g.global_position + Vector2(step, step))
	while glyphs_container.get_children().any(func(o): return o != c and not o.is_queued_for_deletion() \
			and (c.global_position.distance_to(o.global_position) <= c.radius * 2.0 \
			or (absf(c.global_position.y - o.global_position.y) < step - 1.0 and _gap_between(c, o) < 0.0))):
		c.global_position.y += step
	_record(before)

## Lets go of the held glyph where it is.
func _end_drag() -> void:
	if is_instance_valid(dragged_glyph):
		dragged_glyph.is_grabbed = false
	dragged_glyph = null
	cursor.grabbed_glyph = null
	hud.clear_merge_preview()

func _finish_drag() -> void:
	var g: Node2D = dragged_glyph
	_end_drag()
	_drop(g)
	_record(_drag_before)

## What happens where the glyph lands: merge, join a row, or answer an =.
func _drop(g: Node2D) -> void:
	# Check merge
	var target: Node2D = _get_merge_target(g)
	if target != null and Maths.is_number(g.text):
		var m: Array = _resolve_merge(g, target)
		# Look up the row operator first: the new text changes the target's width.
		var between := _get_intermediate_glyph(g, target)
		var res: Dictionary = _merge_result(m, between)
		if res.get("ok", false):
			if between != null:
				between.queue_free()
			target.text = str(res.get("text", target.text))
			target.squash(0.13)
			g.queue_free()
			return
		else:
			target.shake()
			g.shake()
			hud.show_hint(str(res.get("error", "Cannot merge")), true)

	# Row snapping
	_snap_to_row(g)

	# If dropping = at the end of a row
	if g.text == "=":
		_eval_row_at_equal(g)

## x for a glyph of this width in the slot right (dir 1) or left (dir -1) of g.
func _slot_x(g: Node2D, new_width: float, dir: float) -> float:
	return g.global_position.x + dir * ((g.width + new_width) / 2.0 + GAP)

## Empty space between two glyphs along x. Negative when they overlap.
func _gap_between(a: Node2D, b: Node2D) -> float:
	return absf(a.global_position.x - b.global_position.x) - (a.width + b.width) / 2.0

func _snap_to_row(g: Node2D) -> void:
	var closest: Node2D = null
	var min_gap: float = ROW_GAP
	for other in glyphs_container.get_children():
		if other == g or other.is_queued_for_deletion():
			continue
		if absf(g.global_position.y - other.global_position.y) < 32.0 and _gap_between(g, other) < min_gap:
			min_gap = _gap_between(g, other)
			closest = other

	if closest != null:
		g.global_position.y = closest.global_position.y
		var dir: float = 1.0 if g.global_position.x >= closest.global_position.x else -1.0
		g.global_position.x = _slot_x(closest, g.width, dir)
		# Slot taken: step past whoever is there. Each step only moves further along dir.
		var moved := true
		while moved:
			moved = false
			for other in glyphs_container.get_children():
				if other != g and not other.is_queued_for_deletion() \
						and absf(g.global_position.y - other.global_position.y) < 32.0 \
						and _gap_between(g, other) < GAP - 1.0:
					g.global_position.x = _slot_x(other, g.width, dir)
					moved = true
					break

func _eval_row_at_equal(eq_glyph: Node2D) -> void:
	var line_glyphs: Array[Node2D] = []
	for g in glyphs_container.get_children():
		if g == eq_glyph or not is_instance_valid(g):
			continue
		if absf(g.global_position.y - eq_glyph.global_position.y) < 25.0:
			if g.global_position.x < eq_glyph.global_position.x:
				line_glyphs.append(g)

	line_glyphs.sort_custom(func(a, b): return a.global_position.x < b.global_position.x)
	if line_glyphs.is_empty():
		return

	# Must form a contiguous row ending directly before eq_glyph
	var last_g: Node2D = line_glyphs[line_glyphs.size() - 1]
	if _gap_between(eq_glyph, last_g) > ROW_GAP:
		return

	var contiguous: Array[Node2D] = [last_g]
	for i in range(line_glyphs.size() - 2, -1, -1):
		var prev: Node2D = contiguous[0]
		var curr: Node2D = line_glyphs[i]
		if _gap_between(prev, curr) <= ROW_GAP:
			contiguous.push_front(curr)
		else:
			break

	var tokens: Array = []
	for node in contiguous:
		tokens.append(node.text)

	var res: Dictionary = Maths.eval_row(tokens)
	if res.get("ok", false):
		var ans: Node2D = spawn_glyph(str(res.get("text", "")), eq_glyph.global_position)
		ans.global_position.x = _slot_x(eq_glyph, ans.width, 1.0)
	else:
		eq_glyph.shake()
		hud.show_hint(str(res.get("error", "Syntax error")), true)

func _try_split_glyph(g: Node2D) -> void:
	if not Maths.is_number(g.text):
		return
	var res: Dictionary = Maths.split(g.text, get_current_op())
	if not res.get("ok", false):
		g.shake()
		hud.show_hint(str(res.get("error", "Cannot split")), true)
		return

	var tokens: Array = res.get("tokens", [])
	var pulled: int = int(res.get("pulled", 0))
	var base_pos: Vector2 = g.global_position
	var spawned: Array[Node2D] = []

	for token in tokens:
		spawned.append(spawn_glyph(str(token), base_pos))
	# The pulled piece stays where g was, the others line up on both sides of it.
	for i in range(pulled - 1, -1, -1):
		spawned[i].global_position.x = _slot_x(spawned[i + 1], spawned[i].width, -1.0)
	for i in range(pulled + 1, spawned.size()):
		spawned[i].global_position.x = _slot_x(spawned[i - 1], spawned[i].width, 1.0)

	g.queue_free()

	if pulled >= 0 and pulled < spawned.size():
		_start_drag(spawned[pulled])

func _get_merge_target(dragged: Node2D) -> Node2D:
	for other in glyphs_container.get_children():
		if other == dragged or not is_instance_valid(other):
			continue
		if Maths.is_number(other.text):
			var r: float = other.radius if "radius" in other else 36.0
			if dragged.global_position.distance_to(other.global_position) <= r * 1.1:
				return other
	return null

func _resolve_merge(dragged: Node2D, target: Node2D) -> Array:
	var between := _get_intermediate_glyph(dragged, target)
	if between == null:
		return [target.text, get_current_op(), dragged.text]
	if drag_start_glyph_pos.x < target.global_position.x:
		return [dragged.text, between.text, target.text]
	return [target.text, between.text, dragged.text]

## m is [a, op, b]. A one-number operator off the wheel never joins two numbers
## (merge() would read 5 √ 3 as 5 × √3). A row's own operator still counts.
func _merge_result(m: Array, between: Node2D) -> Dictionary:
	if between == null and Maths.is_unary(m[1]):
		return {"ok": false, "error": "%s works on one number: click it" % Maths._label(m[1])}
	return Maths.merge(m[0], m[1], m[2])

## The row operator that sat between the target and where the dragged glyph started.
func _get_intermediate_glyph(dragged: Node2D, target: Node2D) -> Node2D:
	var start := drag_start_glyph_pos
	var end: Vector2 = target.global_position
	if absf(start.y - end.y) > 25.0:
		return null
	for g in glyphs_container.get_children():
		if g == dragged or g.is_queued_for_deletion() or g.text == "=" or Maths.is_number(g.text):
			continue
		var x: float = g.global_position.x
		if absf(g.global_position.y - start.y) < 25.0 and x > minf(start.x, end.x) and x < maxf(start.x, end.x) \
				and absf(x - start.x) - (g.width + dragged.width) / 2.0 <= ROW_GAP \
				and _gap_between(g, target) <= ROW_GAP:
			return g
	return null

func _find_glyph_at(pos: Vector2) -> Node2D:
	for g in glyphs_container.get_children():
		if not is_instance_valid(g):
			continue
		var r: float = g.radius if "radius" in g else 36.0
		if g.global_position.distance_to(pos) <= r:
			return g
	return null

func spawn_glyph(token_text: String, pos: Vector2) -> Node2D:
	var g: Node2D = GLYPH_SCENE.instantiate()
	glyphs_container.add_child(g)
	g.global_position = pos
	g.text = token_text
	return g

func _cycle_operator(dir: int) -> void:
	if available_ops.is_empty():
		return
	current_op_index = (current_op_index + dir + available_ops.size()) % available_ops.size()
	_show_current_op()

func get_current_op() -> String:
	if available_ops.is_empty():
		return "+"
	return available_ops[current_op_index]

func _show_current_op() -> void:
	hud.set_current_op(get_current_op())
	cursor.set_op(get_current_op())

func _refresh_operator_wheel() -> void:
	var ops: Array = []
	var save_node: Node = get_node_or_null("/root/Save")
	if save_node != null and "current" in save_node and save_node.current is Dictionary:
		if save_node.current.has("ops") and save_node.current["ops"] is Array:
			ops = save_node.current["ops"].duplicate()
	if ops.is_empty():
		ops = Maths.preset("everything").ops

	available_ops.clear()
	for op in ops:
		available_ops.append(str(op))
	if not available_ops.has("="):
		available_ops.append("=")
	current_op_index = clampi(current_op_index, 0, available_ops.size() - 1)
	_show_current_op()

func _on_ops_changed() -> void:
	_refresh_operator_wheel()

func _init_default_canvas() -> void:
	camera.position = Vector2.ZERO
	camera.zoom = Vector2.ONE
	available_ops.clear()
	for o in Maths.preset("everything").ops:
		available_ops.append(str(o))
	if not available_ops.has("="):
		available_ops.append("=")

func _load_canvas(data: Dictionary) -> void:
	for c in glyphs_container.get_children():
		c.queue_free()
	
	var cam: Dictionary = data.get("camera", {})
	camera.position = Vector2(cam.get("x", 0.0), cam.get("y", 0.0))
	var z: float = cam.get("zoom", 1.0)
	camera.zoom = Vector2(z, z)

	_spawn_list(data.get("glyphs", []))

	var ops: Array = data.get("ops", [])
	available_ops.clear()
	for o in ops:
		available_ops.append(str(o))
	if not available_ops.has("="):
		available_ops.append("=")

func _spawn_list(list: Array) -> void:
	for item in list:
		if item is Dictionary:
			spawn_glyph(str(item.get("text", "1")), Vector2(item.get("x", 0.0), item.get("y", 0.0)))

func _glyph_list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for g in glyphs_container.get_children():
		if not g.is_queued_for_deletion():
			out.append({
				"text": g.text,
				"x": g.global_position.x,
				"y": g.global_position.y
			})
	return out

## "everything" when run directly. A save without a known preset has no limit.
func _preset_id() -> String:
	var save_node: Node = get_node_or_null("/root/Save")
	if save_node != null and "current" in save_node and save_node.current is Dictionary and not save_node.current.is_empty():
		return str(save_node.current.get("preset", ""))
	return "everything"

func _max_number() -> int:
	return int(Maths.preset(_preset_id()).get("max_number", 0))

func canvas_data() -> Dictionary:
	var cur_name: String = "Canvas"
	var ops: Array = available_ops.duplicate()
	var save_node: Node = get_node_or_null("/root/Save")
	if save_node != null and "current" in save_node and save_node.current is Dictionary:
		cur_name = str(save_node.current.get("name", "Canvas"))
		if save_node.current.get("ops") is Array:
			ops = save_node.current["ops"].duplicate()

	return {
		"name": cur_name,
		"updated": int(Time.get_unix_time_from_system()),
		"preset": _preset_id(),
		"ops": ops,
		"camera": {
			"x": camera.position.x,
			"y": camera.position.y,
			"zoom": camera.zoom.x
		},
		"glyphs": _glyph_list()
	}

func save_state() -> void:
	var save_node: Node = get_node_or_null("/root/Save")
	if save_node != null and "current_id" in save_node:
		if str(save_node.current_id) != "":
			# Same dict object: the open settings overlay is editing it.
			save_node.current.merge(canvas_data(), true)
			if save_node.has_method("write"):
				save_node.write(save_node.current_id, save_node.current)

func _open_pause_menu() -> void:
	# The release won't reach us while paused, so let go of everything now.
	if dragged_glyph != null:
		_end_drag()
		_record(_drag_before)
	click_on_empty = false
	is_panning = false
	cursor.paused = true
	save_state()
	hud.set_pause_menu_visible(true)

func _on_resume() -> void:
	cursor.paused = false
	hud.set_pause_menu_visible(false)

func _on_settings() -> void:
	var s_res = load(SETTINGS_SCENE)
	if s_res != null:
		var s: Node = s_res.instantiate()
		add_child(s)
		var current_save: Dictionary = {}
		var save_node: Node = get_node_or_null("/root/Save")
		if save_node != null and "current" in save_node and save_node.current is Dictionary and not save_node.current.is_empty():
			current_save = save_node.current
		else:
			current_save = canvas_data()
		if s.has_method("open"):
			s.open(current_save)
		if s.has_signal("ops_changed"):
			s.ops_changed.connect(_on_ops_changed)

func _on_quit_to_title() -> void:
	save_state()
	get_tree().change_scene_to_file(TITLE_SCENE)
