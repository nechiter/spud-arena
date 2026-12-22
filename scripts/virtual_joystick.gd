class_name VirtualJoystick
extends Control
## Плавающий сенсорный джойстик для игры одной рукой на телефоне (+ поддержка WASD/стрелок на ПК).

@export var max_radius: float = 76.0
@export var deadzone: float = 0.12

var input_vector: Vector2 = Vector2.ZERO
var _touch_index: int = -1
var _origin: Vector2 = Vector2.ZERO
var _knob_pos: Vector2 = Vector2.ZERO
var _active: bool = false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS

func reset_stick() -> void:
	_touch_index = -1
	_active = false
	input_vector = Vector2.ZERO
	queue_redraw()

func get_move_vector() -> Vector2:
	if _active and input_vector.length() > deadzone:
		return input_vector
	# Поддержка клавиатуры для удобного тестирования на ПК
	var kb := Vector2(
		Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
		Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up")
	)
	if Input.is_key_pressed(KEY_D): kb.x += 1.0
	if Input.is_key_pressed(KEY_A): kb.x -= 1.0
	if Input.is_key_pressed(KEY_S): kb.y += 1.0
	if Input.is_key_pressed(KEY_W): kb.y -= 1.0
	if kb.length() > 1.0:
		kb = kb.normalized()
	return kb

func _input(event: InputEvent) -> void:
	if not visible:
		return

	if event is InputEventScreenTouch:
		if event.pressed and _touch_index == -1:
			# Игнорируем верхнюю полосу HUD (кнопка паузы и т.д.)
			if event.position.y < 110.0:
				return
			_touch_index = event.index
			_origin = event.position
			_knob_pos = event.position
			_active = true
			input_vector = Vector2.ZERO
			queue_redraw()
		elif not event.pressed and event.index == _touch_index:
			reset_stick()

	elif event is InputEventScreenDrag:
		if _active and event.index == _touch_index:
			var delta_vec: Vector2 = event.position - _origin
			var len_val: float = delta_vec.length()
			if len_val > max_radius:
				delta_vec = delta_vec.normalized() * max_radius
			_knob_pos = _origin + delta_vec
			input_vector = delta_vec / max_radius
			if input_vector.length() < deadzone:
				input_vector = Vector2.ZERO
			queue_redraw()

func _draw() -> void:
	if not _active:
		# Лёгкая подсказка внизу экрана, когда палец не на экране
		var hint_pos := Vector2(size.x * 0.5, size.y - 130.0)
		draw_arc(hint_pos, 48.0, 0.0, TAU, 32, Color(1, 1, 1, 0.12), 2.5)
		draw_circle(hint_pos, 18.0, Color(1, 1, 1, 0.10))
		return

	draw_circle(_origin, max_radius, Color(0.1, 0.12, 0.18, 0.35))
	draw_arc(_origin, max_radius, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 0.35), 3.0)
	draw_circle(_knob_pos, 28.0, Color(0.95, 0.78, 0.35, 0.78))
	draw_arc(_knob_pos, 28.0, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.85), 2.5)
