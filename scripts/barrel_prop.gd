class_name BarrelProp
extends Node2D
## Взрывная бочка: при разрушении взрывается, нанося AoE-урон врагам, и роняет материалы/магнит!

static var _tex: Texture2D

var prop_id: String = ""
var prop_kind: String = "barrel"
var max_hp: float = 16.0
var hp: float = 16.0
var body_radius: float = 20.0
var is_spawning: bool = false
var _hit_flash: float = 0.0
var _shake: float = 0.0
var _wave: int = 1

func setup(p_pos: Vector2, wave: int, p_prop_id: String = "") -> void:
	global_position = p_pos
	prop_id = p_prop_id
	_wave = wave
	max_hp = 14.0 + float(wave) * 2.5
	hp = max_hp
	if _tex == null and ResourceLoader.exists("res://assets/textures/barrel.png"):
		_tex = load("res://assets/textures/barrel.png")
	add_to_group("world_trees")
	queue_redraw()

func take_damage(amount: float, _is_crit: bool = false, _knockback: Vector2 = Vector2.ZERO, _burn: float = 0.0) -> void:
	if hp <= 0.0:
		return
	hp -= maxf(1.0, roundf(amount))
	_hit_flash = 0.10
	_shake = 5.0
	if hp <= 0.0:
		var main: Node = get_tree().current_scene
		if main and main.has_method("on_barrel_exploded"):
			main.on_barrel_exploded(self, _wave)
		queue_free()

func tick_prop(delta: float) -> void:
	if _hit_flash > 0.0:
		_hit_flash -= delta
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 28.0)
	queue_redraw()

func _draw() -> void:
	var ox: float = randf_range(-_shake, _shake) if _shake > 0.0 else 0.0
	if _tex != null:
		var mod := Color(2.4, 2.0, 1.5, 1.0) if _hit_flash > 0.0 else Color.WHITE
		draw_texture_rect(_tex, Rect2(-28 + ox, -42, 56, 56), false, mod)
	else:
		draw_circle(Vector2(ox, -6), 18.0, Color("#ea580c"))
	if hp < max_hp:
		draw_rect(Rect2(-15, -46, 30, 4), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-15, -46, 30 * clampf(hp / max_hp, 0.0, 1.0), 4), Color("#f97316"))
