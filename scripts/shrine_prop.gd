class_name ShrineProp
extends Node2D
## Алтарь исцеления на бесконечной карте: постойте рядом 1.6 секунды, чтобы восстановить 40% ОЗ!

static var _tex: Texture2D

var prop_id: String = ""
var prop_kind: String = "shrine"
var charge: float = 0.0
var used: bool = false
var _pulse: float = 0.0

const RADIUS: float = 78.0
const CHARGE_TIME: float = 1.6

func setup(p_pos: Vector2, p_prop_id: String = "") -> void:
	global_position = p_pos
	prop_id = p_prop_id
	_pulse = randf() * TAU
	if _tex == null and ResourceLoader.exists("res://assets/textures/shrine.png"):
		_tex = load("res://assets/textures/shrine.png")
	add_to_group("world_shrines")
	queue_redraw()

func tick_prop(delta: float) -> void:
	if used:
		return
	_pulse += delta * 3.0
	var main: Node = get_tree().current_scene
	if main == null or not main.has_method("get_player"):
		return
	var player: Node2D = main.get_player()
	if not is_instance_valid(player):
		return

	if global_position.distance_to(player.global_position) <= RADIUS:
		charge += delta / CHARGE_TIME
		if charge >= 1.0:
			used = true
			if main.has_method("on_shrine_activated"):
				main.on_shrine_activated(self)
			queue_free()
			return
	else:
		charge = maxf(0.0, charge - delta * 0.4)
	queue_redraw()

func _draw() -> void:
	var a: float = 0.25 + 0.12 * sin(_pulse)
	draw_circle(Vector2.ZERO, RADIUS, Color(0.22, 0.74, 0.97, a * 0.42))
	draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 36, Color(0.22, 0.74, 0.97, a + 0.15), 2.5)
	if charge > 0.0:
		draw_arc(Vector2.ZERO, RADIUS - 5.0, -PI * 0.5, -PI * 0.5 + TAU * charge, 36, Color("#4ade80"), 5.0)
	if _tex != null:
		draw_texture_rect(_tex, Rect2(-42, -52, 84, 84), false)
	else:
		draw_circle(Vector2.ZERO, 20.0, Color("#38bdf8"))
