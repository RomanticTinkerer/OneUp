extends Node2D
## The current operator sign is the cursor. It follows the mouse on a spring
## and bounces off glyphs when moved quickly. The glyphs stay put.

const Maths := preload("res://math.gd")
const GLYPH_SCENE := preload("res://glyph.tscn")
const Glyph := preload("res://glyph.gd")
const BOLD := preload("res://fonts/LiberationSerif-Bold.ttf")
const BUMP_MIN_SPEED: float = 1200.0
## Size next to a glyph. Small enough to read as a cursor.
const SIGN_SCALE: float = 0.6

var velocity: Vector2 = Vector2.ZERO
var stiffness: float = 380.0
var damping: float = 26.0
var radius: float = 6.0

var reduce_motion: bool = false
var grabbed_glyph: Node2D = null
var paused: bool = false  # a menu is open over the canvas
var _settings_node: Node = null
var sign_label: Label
var _sign: Node2D
var _tween: Tween

func _ready() -> void:
	# Borrow a glyph's visuals (aura and label) so the sign glows the same way.
	var glyph: Node = GLYPH_SCENE.instantiate()
	_sign = glyph.get_node("Visual")
	glyph.remove_child(_sign)
	glyph.free()
	_sign.scale = Vector2.ONE * SIGN_SCALE
	sign_label = _sign.get_node("Label")
	# A dark rim instead of the glyph's white one, so the sign stands out over a white digit.
	sign_label.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.06, 0.95))
	sign_label.add_theme_constant_override("outline_size", 12)
	sign_label.add_theme_font_override("font", Glyph.msdf_bold)  # gives back the weight the white rim added
	_sign.get_node("Halo").add_theme_font_override("font", BOLD)
	add_child(_sign)
	if is_inside_tree():
		_settings_node = get_node_or_null("/root/Settings")
		if _settings_node != null and _settings_node.has_signal("changed"):
			_settings_node.changed.connect(_on_settings_changed)
	_update_settings()
	global_position = get_global_mouse_position()

func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if is_instance_valid(_settings_node) and _settings_node.has_signal("changed"):
		if _settings_node.changed.is_connected(_on_settings_changed):
			_settings_node.changed.disconnect(_on_settings_changed)

func set_op(op: String) -> void:
	var text: String = op
	for o in Maths.OPERATORS:
		if o.id == op:
			text = o.label
	if sign_label.text != text:
		sign_label.text = text
		_sign.get_node("Halo").text = text
		_bounce(Vector2(0.6, 0.6))

## Starts the sign off stretched by `from` and springs it back to rest.
func _bounce(from: Vector2) -> void:
	if reduce_motion:
		return
	if _tween != null:
		_tween.kill()
	_sign.scale = from * SIGN_SCALE
	_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_sign, "scale", Vector2.ONE * SIGN_SCALE, 0.2)

func _physics_process(delta: float) -> void:
	var target_pos: Vector2 = get_global_mouse_position()
	
	# Keep the sign's on-screen size consistent across camera zoom
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam != null and cam.zoom.x > 0.0:
		scale = Vector2.ONE / cam.zoom.x

	if reduce_motion:
		global_position = target_pos
		velocity = Vector2.ZERO
		return

	var disp: Vector2 = target_pos - global_position
	var force: Vector2 = disp * stiffness - velocity * damping
	velocity += force * delta
	var prev_pos: Vector2 = global_position
	global_position += velocity * delta

	# Check bumping into glyphs
	if grabbed_glyph == null and visible and not paused:
		_check_bumps(prev_pos)

func _check_bumps(prev_pos: Vector2) -> void:
	var speed: float = velocity.length()
	if speed < BUMP_MIN_SPEED:
		return
	
	var glyphs: Array[Node] = get_tree().get_nodes_in_group("glyphs")
	for g in glyphs:
		if not is_instance_valid(g) or g == grabbed_glyph:
			continue
		var g_radius: float = g.radius if "radius" in g else 36.0
		var r_sum: float = radius + g_radius
		var dist: float = global_position.distance_to(g.global_position)
		if dist < r_sum and prev_pos.distance_to(g.global_position) >= r_sum:
			if g.has_method("squash"):
				g.squash()
			# Knock back cursor
			velocity = -velocity * 0.45
			_bounce(Vector2(1.35, 0.7))
			break

func _update_settings() -> void:
	var sys_cursor: bool = false
	if is_instance_valid(_settings_node):
		sys_cursor = bool(_settings_node.get_value("system_cursor", false))
		reduce_motion = bool(_settings_node.get_value("reduce_motion", false))
	
	if sys_cursor:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		visible = false
	else:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		visible = true

func _on_settings_changed(key: String) -> void:
	if key == "system_cursor" or key == "reduce_motion":
		_update_settings()
