class_name DualControls
extends Control
## Двухзонное мобильное управление для Landscape:
## Левая зона — плавающий или фиксированный джойстик движения.
## Правая зона (при включении «Ручного прицела») — стик ручного наведения.

@export var max_radius: float = 78.0
@export var deadzone: float = 0.14

var move_vector: Vector2 = Vector2.ZERO
var aim_vector: Vector2 = Vector2.ZERO

var _move_touch: int = -1
var _move_origin: Vector2 = Vector2.ZERO
var _move_knob: Vector2 = Vector2.ZERO

var _aim_touch: int = -1
var _aim_origin: Vector2 = Vector2.ZERO
var _aim_knob: Vector2 = Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func reset_all() -> void:
	_move_touch = -1
	_aim_touch = -1
	move_vector = Vector2.ZERO
	aim_vector = Vector2.ZERO
	queue_redraw()

func get_move_vector() -> Vector2:
	if _move_touch != -1 and move_vector.length() > deadzone:
		return move_vector
	var kb := Vector2.ZERO
	if Input.is_key_pressed(KEY_D) or Input.is_action_pressed("ui_right"): kb.x += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_action_pressed("ui_left"): kb.x -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_action_pressed("ui_down"): kb.y += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_action_pressed("ui_up"): kb.y -= 1.0
	if kb.length() > 1.0:
		kb = kb.normalized()
	return kb

func get_aim_vector() -> Vector2:
	if not bool(SaveManager.get_setting("manual_aim", false)):
		return Vector2.ZERO
	if _aim_touch != -1 and aim_vector.length() > 0.20:
		return aim_vector
	return Vector2.ZERO

func _get_fixed_left_origin() -> Vector2:
	var m := UITheme.get_safe_margins(get_viewport())
	return Vector2(float(m["left"]) + 130.0, size.y - float(m["bottom"]) - 125.0)

func _get_fixed_right_origin() -> Vector2:
	var m := UITheme.get_safe_margins(get_viewport())
	return Vector2(size.x - float(m["right"]) - 130.0, size.y - float(m["bottom"]) - 125.0)

func _input(event: InputEvent) -> void:
	if not visible:
		return

	var manual_aim: bool = bool(SaveManager.get_setting("manual_aim", false))
	var is_fixed: bool = String(SaveManager.get_setting("joystick_mode", "floating")) == "fixed"
	var mid_x: float = size.x * 0.52

	if event is InputEventScreenTouch:
		if event.pressed:
			# Пропускаем верхнюю зону HUD (пауза / звук / таймер)
			if event.position.y < 92.0:
				return
			if manual_aim and event.position.x >= mid_x and _aim_touch == -1:
				_aim_touch = event.index
				_aim_origin = _get_fixed_right_origin() if is_fixed else event.position
				_aim_knob = event.position
				_update_aim_vec()
			elif _move_touch == -1 and (not manual_aim or event.position.x < mid_x):
				_move_touch = event.index
				_move_origin = _get_fixed_left_origin() if is_fixed else event.position
				_move_knob = event.position
				_update_move_vec()
			queue_redraw()
		else:
			if event.index == _move_touch:
				_move_touch = -1
				move_vector = Vector2.ZERO
				queue_redraw()
			elif event.index == _aim_touch:
				_aim_touch = -1
				aim_vector = Vector2.ZERO
				queue_redraw()

	elif event is InputEventScreenDrag:
		if event.index == _move_touch:
			_move_knob = event.position
			_update_move_vec()
			queue_redraw()
		elif event.index == _aim_touch:
			_aim_knob = event.position
			_update_aim_vec()
			queue_redraw()

func _update_move_vec() -> void:
	var dv: Vector2 = _move_knob - _move_origin
	if dv.length() > max_radius:
		dv = dv.normalized() * max_radius
	_move_knob = _move_origin + dv
	move_vector = dv / max_radius
	if move_vector.length() < deadzone:
		move_vector = Vector2.ZERO

func _update_aim_vec() -> void:
	var dv: Vector2 = _aim_knob - _aim_origin
	if dv.length() > max_radius:
		dv = dv.normalized() * max_radius
	_aim_knob = _aim_origin + dv
	aim_vector = dv / max_radius
	if aim_vector.length() < 0.20:
		aim_vector = Vector2.ZERO

func _draw() -> void:
	var is_fixed: bool = String(SaveManager.get_setting("joystick_mode", "floating")) == "fixed"
	var manual_aim: bool = bool(SaveManager.get_setting("manual_aim", false))

	# Левый джойстик
	if _move_touch != -1:
		draw_circle(_move_origin, max_radius, Color(0.08, 0.10, 0.16, 0.34))
		draw_arc(_move_origin, max_radius, 0.0, TAU, 36, Color(1, 1, 1, 0.38), 3.0)
		draw_circle(_move_knob, 30.0, Color(0.95, 0.78, 0.32, 0.80))
		draw_arc(_move_knob, 30.0, 0.0, TAU, 24, Color(1, 1, 1, 0.88), 2.5)
	else:
		var lo := _get_fixed_left_origin()
		var a: float = 0.28 if is_fixed else 0.12
		draw_arc(lo, 58.0, 0.0, TAU, 32, Color(1, 1, 1, a), 2.5)
		draw_circle(lo, 22.0, Color(1, 1, 1, a * 0.75))

	# Правый стик прицела (только если включён ручной прицел)
	if manual_aim:
		if _aim_touch != -1:
			draw_circle(_aim_origin, max_radius, Color(0.16, 0.06, 0.08, 0.34))
			draw_arc(_aim_origin, max_radius, 0.0, TAU, 36, Color(0.98, 0.45, 0.45, 0.48), 3.0)
			draw_circle(_aim_knob, 28.0, Color(0.98, 0.35, 0.35, 0.80))
			draw_arc(_aim_knob, 28.0, 0.0, TAU, 24, Color(1, 1, 1, 0.85), 2.5)
		else:
			var ro := _get_fixed_right_origin()
			var ra: float = 0.30 if is_fixed else 0.14
			draw_arc(ro, 56.0, 0.0, TAU, 32, Color(0.98, 0.45, 0.45, ra), 2.5)
			draw_line(ro + Vector2(-14, 0), ro + Vector2(14, 0), Color(0.98, 0.45, 0.45, ra), 2.0)
			draw_line(ro + Vector2(0, -14), ro + Vector2(0, 14), Color(0.98, 0.45, 0.45, ra), 2.0)
