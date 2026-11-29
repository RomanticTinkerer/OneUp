extends Node2D
## Soft dot cursor following the mouse on a spring.
## Bumps glyphs with physical impulse when moved quickly.

const BUMP_MIN_SPEED: float = 1200.0

var velocity: Vector2 = Vector2.ZERO
var stiffness: float = 380.0
var damping: float = 26.0
var radius: float = 6.0

var reduce_motion: bool = false
var grabbed_glyph: Node2D = null
var paused: bool = false  # a menu is open over the canvas
var _settings_node: Node = null

func _ready() -> void:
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

func _draw() -> void:
	draw_circle(Vector2.ZERO, 6.0, Color(1.0, 1.0, 1.0, 0.3))
	draw_circle(Vector2.ZERO, 3.5, Color(1.0, 1.0, 1.0, 0.95))

func _physics_process(delta: float) -> void:
	var target_pos: Vector2 = get_global_mouse_position()
	
	# Keep dot visual size consistent across camera zoom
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
			var normal: Vector2 = (g.global_position - global_position).normalized()
			if normal == Vector2.ZERO:
				normal = Vector2.RIGHT
			if g.has_method("bump"):
				g.bump(normal * speed * 0.85)
			# Knock back cursor
			velocity = -velocity * 0.45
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
