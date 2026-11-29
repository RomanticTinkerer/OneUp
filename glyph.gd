extends Node2D
## One number or operator glyph.
## Handles pulse, hover, lean, squash, shake, and display formatting.

const Maths := preload("res://math.gd")

## MSDF copies for the text the camera zooms. Menus and halos keep the imported fonts.
static var msdf_regular := _msdf(preload("res://fonts/LiberationSerif-Regular.ttf"))
static var msdf_bold := _msdf(preload("res://fonts/LiberationSerif-Bold.ttf"))

static func _msdf(font: FontFile) -> FontFile:
	var copy: FontFile = font.duplicate()
	copy.multichannel_signed_distance_field = true
	copy.msdf_pixel_range = 64  # at least twice the widest outline drawn with it (the cursor's 12)
	copy.msdf_size = 128
	# Godot 4.7.2 draws MSDF shapes 16/15 too big (advances are right). Shrink them to fit the halo.
	copy.set_transform(0, Transform2D().scaled(Vector2.ONE * 15.0 / 16.0))
	return copy

@export var text: String = "1":
	set(val):
		text = val
		_update_display()

var is_hovered: bool = false
var is_grabbed: bool = false
var radius: float = 36.0
## Width of the text as drawn at rest (no pulse or hover), in world units.
var width: float:
	get:
		return label.get_minimum_size().x * label.scale.x

var _phase_offset: float = 0.0
var _time_accum: float = 0.0
var _hover_scale: float = 1.0
var _squash_scale: Vector2 = Vector2.ONE
var _reduce_motion: bool = false
var _settings_node: Node = null

@onready var visual: Node2D = $Visual
@onready var label: Label = $Visual/Label
@onready var halo: Label = $Visual/Halo  # soft glow behind the label, on the normal font

func _ready() -> void:
	_phase_offset = randf() * 10.0
	label.add_theme_font_override("font", msdf_regular)
	if is_inside_tree():
		_settings_node = get_node_or_null("/root/Settings")
		if _settings_node != null and _settings_node.has_signal("changed"):
			_settings_node.changed.connect(_on_settings_changed)
	_update_settings()
	_update_display()
	
	if not _reduce_motion:
		visual.scale = Vector2.ZERO
		var tw: Tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(visual, "scale", Vector2.ONE, 0.28)

func _exit_tree() -> void:
	if is_instance_valid(_settings_node) and _settings_node.has_signal("changed"):
		if _settings_node.changed.is_connected(_on_settings_changed):
			_settings_node.changed.disconnect(_on_settings_changed)

func _process(delta: float) -> void:
	_time_accum += delta
	_update_motion(delta)

## Squashes in place. The glyph never moves.
func squash(amount: float = 0.35) -> void:
	if _reduce_motion or is_grabbed:
		return
	_squash_scale = Vector2(1.0 + amount, 1.0 - amount)
	var tw: Tween = create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_squash_scale", Vector2.ONE, 0.35)

func shake() -> void:
	var tw: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	var orig_x: float = visual.position.x
	for i in range(3):
		tw.tween_property(visual, "position:x", orig_x - 12.0, 0.04)
		tw.tween_property(visual, "position:x", orig_x + 12.0, 0.04)
	tw.tween_property(visual, "position:x", orig_x, 0.04)

func _update_motion(delta: float) -> void:
	if visual == null:
		return
	
	if _reduce_motion:
		visual.position = Vector2.ZERO
		visual.rotation = 0.0
		visual.scale = Vector2.ONE
		visual.modulate = Color.WHITE
		return

	# Pulse logic
	var pulse_scale: float = 1.0
	var pulse_glow: float = 1.0
	var val_int: int = -1
	if text.is_valid_int():
		val_int = text.to_int()

	if val_int >= 1 and val_int <= 10:
		var beat_dur: float = 0.35
		var rest_dur: float = 1.0
		var cycle_dur: float = float(val_int) * beat_dur + rest_dur
		var t: float = fmod(_time_accum + _phase_offset, cycle_dur)
		if t < float(val_int) * beat_dur:
			var beat_t: float = fmod(t, beat_dur) / beat_dur
			var p: float = sin(beat_t * PI)
			pulse_scale = 1.0 + 0.16 * p
			pulse_glow = 1.0 + 0.45 * p
	else:
		# Slow breathing for other numbers and operators
		var b: float = sin((_time_accum + _phase_offset) * (2.0 * PI / 2.8)) * 0.5 + 0.5
		pulse_scale = 1.0 + 0.04 * b
		pulse_glow = 1.0 + 0.22 * b

	# React to cursor: lean & brighten when close
	var target_lean_pos: Vector2 = Vector2.ZERO
	var target_lean_rot: float = 0.0
	var lean_glow: float = 1.0

	var mouse_world: Vector2 = get_global_mouse_position()
	var to_mouse: Vector2 = mouse_world - global_position
	var dist: float = to_mouse.length()
	var lean_range: float = 180.0

	if dist < lean_range and not is_grabbed:
		var t: float = (1.0 - dist / lean_range)
		t = t * t
		var dir: Vector2 = to_mouse.normalized()
		target_lean_pos = dir * (7.0 * t)
		target_lean_rot = dir.x * 0.12 * t
		lean_glow = 1.0 + 0.4 * t

	visual.position = visual.position.lerp(target_lean_pos, delta * 12.0)
	visual.rotation = lerpf(visual.rotation, target_lean_rot, delta * 12.0)

	# Hover scale
	var target_hover: float = 1.15 if is_hovered else 1.0
	_hover_scale = lerpf(_hover_scale, target_hover, delta * 14.0)

	visual.scale = _squash_scale * (pulse_scale * _hover_scale)
	var glow: float = pulse_glow * lean_glow
	visual.modulate = Color(glow, glow, glow, 1.0)

func _update_display() -> void:
	if label == null:
		return
	var decimals: bool = is_instance_valid(_settings_node) and bool(_settings_node.get_value("show_decimals", false))
	label.text = Maths.display(text, decimals)
	halo.text = label.text
	_update_glyph_size()

func _update_glyph_size() -> void:
	if label == null:
		return
	var sz: float = 1.0
	if is_instance_valid(_settings_node):
		sz = float(_settings_node.get_value("glyph_size", 1.0))
	var font_sz: int = int(52.0 * sz)
	label.add_theme_font_size_override("font_size", font_sz)
	halo.add_theme_font_size_override("font_size", font_sz)
	radius = clampf(36.0 * sz, 24.0, 72.0)

func _update_settings() -> void:
	if is_instance_valid(_settings_node):
		_reduce_motion = bool(_settings_node.get_value("reduce_motion", false))
	_update_glyph_size()

func _on_settings_changed(key: String) -> void:
	if key == "show_decimals":
		_update_display()
	elif key == "glyph_size":
		_update_glyph_size()
	elif key == "reduce_motion":
		if is_instance_valid(_settings_node):
			_reduce_motion = bool(_settings_node.get_value("reduce_motion", false))
