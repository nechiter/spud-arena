class_name Pickup
extends Node2D

var is_heal: bool = false
var value: int = 1
var force_magnet: bool = false
var _speed: float = 0.0
var _pulse: float = 0.0

func setup(p_pos: Vector2, p_value: int, p_is_heal: bool = false) -> void:
	global_position = p_pos
	value = p_value
	is_heal = p_is_heal
	_pulse = randf() * TAU

func tick_pickup(delta: float, player: Node2D) -> bool:
	_pulse += delta * 6.0
	var to_p: Vector2 = player.global_position - global_position
	var dist: float = to_p.length()

	if force_magnet or dist <= player.pickup_range:
		_speed = minf(680.0, maxf(260.0, _speed + 950.0 * delta))
		global_position += (to_p / maxf(0.001, dist)) * _speed * delta

	if dist <= player.body_radius + 14.0:
		if is_heal:
			player.heal(float(value))
		else:
			player.add_materials(value)
		queue_free()
		return true

	queue_redraw()
	return false

func _draw() -> void:
	var s: float = 1.0 + sin(_pulse) * 0.1
	if is_heal:
		# Зелёный фрукт / аптечка
		draw_circle(Vector2.ZERO, 8.0 * s, Color("#22c55e"))
		draw_rect(Rect2(-5, -1.8, 10, 3.6), Color.WHITE)
		draw_rect(Rect2(-1.8, -5, 3.6, 10), Color.WHITE)
	else:
		# Кристалл материалов (как зелёные материалы в Brotato)
		var pts := PackedVector2Array([
			Vector2(0, -7.5 * s),
			Vector2(6.0 * s, 0),
			Vector2(0, 7.5 * s),
			Vector2(-6.0 * s, 0)
		])
		draw_colored_polygon(pts, Color("#4ade80"))
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color("#14532d"), 1.6)
