class_name FloatingJoystick
extends Control

var move_vector: Vector2 = Vector2.ZERO
var has_moved_once: bool = false
var enabled: bool = false

var _active_touch_id: int = -1
var _mouse_dragging: bool = false
var _origin: Vector2 = Vector2.ZERO
var _knob: Vector2 = Vector2.ZERO
var _max_radius: float = 72.0
var _alpha: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = true

func set_active(active: bool) -> void:
	enabled = active
	if not active:
		_active_touch_id = -1
		_mouse_dragging = false
		move_vector = Vector2.ZERO
		_alpha = 0.0
		queue_redraw()

func reset_hint() -> void:
	has_moved_once = false

func _input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and _active_touch_id == -1 and st.position.y > 120.0:
			_active_touch_id = st.index
			_mouse_dragging = false
			_origin = st.position
			_knob = st.position
			move_vector = Vector2.ZERO
			queue_redraw()
		elif not st.pressed and st.index == _active_touch_id:
			_active_touch_id = -1
			move_vector = Vector2.ZERO
			queue_redraw()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _active_touch_id:
			_update_knob(sd.position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and _active_touch_id == -1 and not _mouse_dragging and mb.position.y > 120.0:
				_mouse_dragging = true
				_origin = mb.position
				_knob = mb.position
				move_vector = Vector2.ZERO
				queue_redraw()
			elif not mb.pressed and _mouse_dragging:
				_mouse_dragging = false
				move_vector = Vector2.ZERO
				queue_redraw()
	elif event is InputEventMouseMotion:
		if _mouse_dragging and _active_touch_id == -1:
			var mm := event as InputEventMouseMotion
			_update_knob(mm.position)

func _update_knob(pos: Vector2) -> void:
	var delta := pos - _origin
	var d_len := delta.length()
	if d_len > _max_radius:
		delta = (delta / d_len) * _max_radius
	_knob = _origin + delta
	move_vector = delta / _max_radius
	if move_vector.length() > 0.12:
		has_moved_once = true
	queue_redraw()

func _process(delta: float) -> void:
	var active_now := (_active_touch_id != -1 or _mouse_dragging) and enabled
	var target_a := 1.0 if active_now else 0.0
	if absf(_alpha - target_a) > 0.01:
		_alpha = lerpf(_alpha, target_a, clampf(delta * 14.0, 0.0, 1.0))
		queue_redraw()

func get_combined_input() -> Vector2:
	if _active_touch_id != -1 or _mouse_dragging:
		return move_vector
	var kb := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		kb.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		kb.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		kb.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		kb.y += 1.0
	if kb.length_squared() > 0.0:
		has_moved_once = true
		return kb.normalized()
	return Vector2.ZERO

func _draw() -> void:
	if _alpha <= 0.02:
		return
	var outer_col := Color(0.39, 0.90, 0.95, 0.50 * _alpha)
	var fill_col := Color(0.08, 0.14, 0.28, 0.36 * _alpha)
	var inner_col := Color(1.0, 0.85, 0.38, 0.92 * _alpha)
	draw_circle(_origin, _max_radius, fill_col)
	draw_arc(_origin, _max_radius, 0.0, TAU, 40, outer_col, 3.8)
	draw_arc(_origin, _max_radius * 0.56, 0.0, TAU, 32, Color(1.0, 0.82, 0.35, 0.28 * _alpha), 2.0)
	draw_line(_origin, _knob, Color(0.45, 0.96, 1.0, 0.48 * _alpha), 4.5)
	draw_circle(_knob, 28.0, Color(0.39, 0.90, 0.95, 0.32 * _alpha))
	draw_circle(_knob, 19.0, inner_col)
	draw_arc(_knob, 22.0, 0.0, TAU, 24, Color(1.0, 0.98, 0.88, 0.94 * _alpha), 2.5)
