class_name TreeProp
extends Node2D
## Разрушаемое дерево в стиле Brotato: при уничтожении даёт материалы, хилку и шанс на Ящик с лутом!

var max_hp: float = 22.0
var hp: float = 22.0
var body_radius: float = 20.0
var is_spawning: bool = false
var _hit_flash: float = 0.0
var _shake: float = 0.0
var _sway: float = 0.0

func setup(p_pos: Vector2, wave: int) -> void:
	global_position = p_pos
	max_hp = 18.0 + float(wave) * 3.0
	hp = max_hp
	_sway = randf() * TAU
	queue_redraw()

func take_damage(amount: float, _is_crit: bool = false, _knockback: Vector2 = Vector2.ZERO) -> void:
	if hp <= 0.0:
		return
	hp -= maxf(1.0, roundf(amount))
	_hit_flash = 0.10
	_shake = 5.0
	var main: Node = get_tree().current_scene
	if main and main.has_method("spawn_particles"):
		main.spawn_particles(global_position + Vector2(0, -10), Color("#4ade80"), 5, 110.0, 3.5)
	if hp <= 0.0:
		if main and main.has_method("on_tree_destroyed"):
			main.on_tree_destroyed(self)
		queue_free()

func tick_tree(delta: float) -> void:
	_sway += delta * 2.2
	if _hit_flash > 0.0:
		_hit_flash -= delta
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 28.0)
	queue_redraw()

func _draw() -> void:
	var ox: float = randf_range(-_shake, _shake) if _shake > 0.0 else 0.0
	var sway_x: float = sin(_sway) * 2.2
	# Тень
	draw_circle(Vector2(0, 14), 19.0, Color(0, 0, 0, 0.30))
	# Ствол
	draw_rect(Rect2(-6 + ox, -4, 12, 20), Color("#78350f"))
	draw_rect(Rect2(-6 + ox, -4, 12, 20), Color("#451a03"), false, 1.8)
	# Крона
	var leaf_main: Color = Color.WHITE if _hit_flash > 0.0 else Color("#16a34a")
	var leaf_hi: Color = Color.WHITE if _hit_flash > 0.0 else Color("#4ade80")
	draw_circle(Vector2(-10 + ox + sway_x, -12), 14.0, leaf_main)
	draw_circle(Vector2(10 + ox + sway_x, -12), 14.0, leaf_main)
	draw_circle(Vector2(ox + sway_x, -22), 16.0, leaf_hi)
	draw_arc(Vector2(ox + sway_x, -15), 21.0, 0.0, TAU, 18, Color("#14532d"), 2.0)
	# Полоска HP если повреждено
	if hp < max_hp:
		draw_rect(Rect2(-16, -42, 32, 4), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-16, -42, 32 * clampf(hp / max_hp, 0.0, 1.0), 4), Color("#4ade80"))
