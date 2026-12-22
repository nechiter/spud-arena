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
var burn_dmg: float = 0.0
var explode_radius: float = 0.0
var life_steal_chance: float = 0.0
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
	p_lifetime: float = 1.4,
	p_burn_dmg: float = 0.0,
	p_explode_radius: float = 0.0,
	p_life_steal_chance: float = 0.0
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
	burn_dmg = p_burn_dmg
	explode_radius = p_explode_radius
	life_steal_chance = p_life_steal_chance
	rotation = direction.angle()

func _physics_process(delta: float) -> void:
	var main: Node = get_tree().current_scene
	if main == null or not main.has_method("is_playing") or not main.is_playing():
		return

	global_position += direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return

	var arena_rect: Rect2 = main.get_arena_rect()
	if not arena_rect.grow(30.0).has_point(global_position):
		queue_free()
		return

	if is_enemy:
		var player: Node2D = main.get_player()
		if is_instance_valid(player) and player.hp > 0.0:
			if global_position.distance_to(player.global_position) <= radius + player.body_radius - 2.0:
				player.take_damage(damage)
				queue_free()
	else:
		# Проверка попадания во врагов
		for e in main.get_enemies():
			if not is_instance_valid(e) or e.is_spawning or e.hp <= 0.0:
				continue
			var eid: int = e.get_instance_id()
			if _hit_ids.has(eid):
				continue
			if global_position.distance_to(e.global_position) <= radius + e.body_radius:
				_hit_ids[eid] = true
				_on_hit_target(main, e)
				if pierce > 0:
					pierce -= 1
				else:
					queue_free()
					return

		# Проверка попадания по деревьям
		for t in main.get_trees():
			if not is_instance_valid(t) or t.hp <= 0.0:
				continue
			var tid: int = t.get_instance_id()
			if _hit_ids.has(tid):
				continue
			if global_position.distance_to(t.global_position) <= radius + t.body_radius:
				_hit_ids[tid] = true
				t.take_damage(damage)
				if pierce > 0:
					pierce -= 1
				else:
					queue_free()
					return

func _on_hit_target(main: Node, enemy: Node2D) -> void:
	var player: Node2D = main.get_player()
	if life_steal_chance > 0.0 and is_instance_valid(player) and randf() * 100.0 < life_steal_chance:
		player.heal(1.0)

	if explode_radius > 0.0:
		AudioManager.play_sfx("explosion", randf_range(0.92, 1.08), 0.75)
		AudioManager.vibrate(20)
		main.spawn_particles(global_position, Color("#f97316"), 14, 240.0, 5.5, explode_radius)
		main.add_screen_shake(6.0)
		for other in main.get_enemies():
			if not is_instance_valid(other) or other.is_spawning or other.hp <= 0.0:
				continue
			if global_position.distance_to(other.global_position) <= explode_radius + other.body_radius:
				var push: Vector2 = (other.global_position - global_position).normalized() * knockback
				other.take_damage(damage, is_crit, push, burn_dmg)
		for t in main.get_trees():
			if is_instance_valid(t) and t.hp > 0.0 and global_position.distance_to(t.global_position) <= explode_radius + t.body_radius:
				t.take_damage(damage)
	else:
		enemy.take_damage(damage, is_crit, direction * knockback, burn_dmg)
		if main.has_method("spawn_particles"):
			main.spawn_particles(global_position, color, 4, 120.0, 3.0)

func _draw() -> void:
	if is_enemy:
		draw_circle(Vector2.ZERO, radius + 2.5, Color(color.r, color.g, color.b, 0.32))
		draw_circle(Vector2.ZERO, radius, color)
		draw_circle(Vector2.ZERO, radius * 0.42, Color.WHITE)
	elif explode_radius > 55.0:
		# Ракета
		draw_rect(Rect2(-10, -4.5, 18, 9), Color("#e2e8f0"))
		draw_colored_polygon(PackedVector2Array([Vector2(8, -5), Vector2(15, 0), Vector2(8, 5)]), Color("#ef4444"))
		draw_circle(Vector2(-12, 0), 4.0, Color("#facc15"))
	else:
		draw_rect(Rect2(-radius * 1.4, -radius * 0.65, radius * 2.8, radius * 1.3), color)
		draw_circle(Vector2(radius * 0.8, 0.0), radius * 0.58, Color.WHITE)
