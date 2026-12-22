class_name Projectile
extends Node2D

var direction: Vector2 = Vector2.RIGHT
var speed: float = 600.0
var damage: float = 10.0
var is_crit: bool = false
var is_enemy: bool = false
var pierce: int = 0
var knockback: float = 100.0
var radius: float = 6.0
var color: Color = Color.YELLOW
var lifetime: float = 1.4
var _hit_ids: Dictionary = {}

func setup(
	p_pos: Vector2,
	p_dir: Vector2,
	p_speed: float,
	p_damage: float,
	p_is_enemy: bool,
	p_color: Color,
	p_pierce: int = 0,
	p_knockback: float = 100.0,
	p_is_crit: bool = false,
	p_radius: float = 6.0,
	p_lifetime: float = 1.4
) -> void:
	global_position = p_pos
	direction = p_dir.normalized()
	speed = p_speed
	damage = p_damage
	is_enemy = p_is_enemy
	color = p_color
	pierce = p_pierce
	knockback = p_knockback
	is_crit = p_is_crit
	radius = p_radius
	lifetime = p_lifetime
	rotation = direction.angle()

func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return

	var main: Node = get_tree().current_scene
	if main == null or not main.has_method("get_arena_rect"):
		return

	var arena_rect: Rect2 = main.get_arena_rect()
	if not arena_rect.grow(24.0).has_point(global_position):
		queue_free()
		return

	if is_enemy:
		var player: Node2D = main.get_player()
		if is_instance_valid(player) and player.hp > 0.0:
			if global_position.distance_to(player.global_position) <= radius + player.body_radius:
				player.take_damage(damage)
				queue_free()
	else:
		var enemies: Array = main.get_enemies()
		for e in enemies:
			if not is_instance_valid(e) or e.is_spawning or e.hp <= 0.0:
				continue
			var eid: int = e.get_instance_id()
			if _hit_ids.has(eid):
				continue
			if global_position.distance_to(e.global_position) <= radius + e.body_radius:
				_hit_ids[eid] = true
				e.take_damage(damage, is_crit, direction * knockback)
				if pierce > 0:
					pierce -= 1
				else:
					queue_free()
					return

func _draw() -> void:
	if is_enemy:
		draw_circle(Vector2.ZERO, radius + 2.0, Color(color.r, color.g, color.b, 0.35))
		draw_circle(Vector2.ZERO, radius, color)
		draw_circle(Vector2.ZERO, radius * 0.45, Color.WHITE)
	else:
		draw_rect(Rect2(-radius * 1.4, -radius * 0.65, radius * 2.8, radius * 1.3), color)
		draw_circle(Vector2(radius * 0.8, 0.0), radius * 0.6, Color.WHITE)
