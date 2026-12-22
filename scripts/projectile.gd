class_name Projectile
extends Node2D
## Снаряды Spud Arena 3.0: трассеры, бумеранги (возвращаются!), вращающиеся сюрикены,
## ракеты со взрывом, заморозка, горение, вампиризм и работа на бесконечной карте.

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
var max_lifetime: float = 1.4
var burn_dmg: float = 0.0
var explode_radius: float = 0.0
var life_steal_chance: float = 0.0
var slow_dur: float = 0.0
var is_boomerang: bool = false
var is_spin: bool = false
var is_fire_wave: bool = false
var _returning: bool = false
var _spin_angle: float = 0.0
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
	p_life_steal_chance: float = 0.0,
	p_slow_dur: float = 0.0,
	p_boomerang: bool = false,
	p_spin: bool = false,
	p_fire_wave: bool = false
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
	max_lifetime = p_lifetime
	burn_dmg = p_burn_dmg
	explode_radius = p_explode_radius
	life_steal_chance = p_life_steal_chance
	slow_dur = p_slow_dur
	is_boomerang = p_boomerang
	is_spin = p_spin
	is_fire_wave = p_fire_wave
	rotation = direction.angle()

func _physics_process(delta: float) -> void:
	var main: Node = get_tree().current_scene
	if main == null or not main.has_method("is_playing") or not main.is_playing():
		return

	var player: Node2D = main.get_player()
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return

	if is_boomerang and is_instance_valid(player):
		if not _returning and lifetime <= max_lifetime * 0.48:
			_returning = true
			_hit_ids.clear() # На обратном пути бьём врагов СНОВА!
		if _returning:
			var back_vec: Vector2 = player.global_position - global_position
			if back_vec.length() < 26.0:
				queue_free()
				return
			direction = back_vec.normalized()
			rotation = direction.angle()

	if is_spin:
		_spin_angle += delta * 22.0

	global_position += direction * speed * delta

	# На бесконечной карте удаляем только сильно улетевшие от игрока снаряды
	if is_instance_valid(player) and global_position.distance_to(player.global_position) > 1250.0:
		queue_free()
		return

	if is_enemy:
		if is_instance_valid(player) and player.hp > 0.0:
			if global_position.distance_to(player.global_position) <= radius + player.body_radius - 2.0:
				player.take_damage(damage)
				queue_free()
	else:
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

	if is_spin or is_fire_wave:
		queue_redraw()

func _on_hit_target(main: Node, enemy: Node2D) -> void:
	var player: Node2D = main.get_player()
	if life_steal_chance > 0.0 and is_instance_valid(player) and randf() * 100.0 < life_steal_chance:
		player.heal(1.0)

	if explode_radius > 0.0:
		AudioManager.play_sfx("explosion", randf_range(0.92, 1.08), 0.78)
		AudioManager.vibrate(24)
		main.spawn_particles(global_position, Color("#f97316"), 16, 260.0, 6.0, explode_radius)
		main.add_screen_shake(6.5)
		for other in main.get_enemies():
			if not is_instance_valid(other) or other.is_spawning or other.hp <= 0.0:
				continue
			if global_position.distance_to(other.global_position) <= explode_radius + other.body_radius:
				var push: Vector2 = (other.global_position - global_position).normalized() * knockback
				other.take_damage(damage, is_crit, push, burn_dmg, slow_dur)
		for t in main.get_trees():
			if is_instance_valid(t) and t.hp > 0.0 and global_position.distance_to(t.global_position) <= explode_radius + t.body_radius:
				t.take_damage(damage)
	else:
		enemy.take_damage(damage, is_crit, direction * knockback, burn_dmg, slow_dur)
		if main.has_method("spawn_particles"):
			main.spawn_particles(global_position, color, 4, 125.0, 3.2)

func _draw() -> void:
	if is_enemy:
		draw_circle(Vector2.ZERO, radius + 3.0, Color(color.r, color.g, color.b, 0.35))
		draw_circle(Vector2.ZERO, radius, color)
		draw_circle(Vector2.ZERO, radius * 0.44, Color.WHITE)
	elif is_fire_wave:
		draw_arc(Vector2.ZERO, 22.0, -0.95, 0.95, 14, Color("#f97316"), 9.0)
		draw_arc(Vector2.ZERO, 24.0, -0.80, 0.80, 12, Color("#fde047"), 4.0)
	elif is_spin:
		draw_set_transform(Vector2.ZERO, _spin_angle, Vector2.ONE)
		for i in range(4):
			var a: float = float(i) * PI * 0.5
			draw_colored_polygon(PackedVector2Array([
				Vector2.from_angle(a) * 11.0,
				Vector2.from_angle(a + 0.5) * 4.0,
				Vector2.from_angle(a - 0.5) * 4.0,
			]), color)
		draw_circle(Vector2.ZERO, 3.2, Color("#0f172a"))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif explode_radius > 55.0:
		# Ракета с дымным шлейфом
		draw_circle(Vector2(-18, 0), 5.0, Color(1, 0.75, 0.2, 0.42))
		draw_rect(Rect2(-11, -4.5, 19, 9), Color("#e2e8f0"))
		draw_colored_polygon(PackedVector2Array([Vector2(8, -5.5), Vector2(16, 0), Vector2(8, 5.5)]), Color("#ef4444"))
		draw_circle(Vector2(-12, 0), 4.2, Color("#fde047"))
	else:
		# Трассер + светящееся ядро
		draw_line(Vector2(-radius * 2.8, 0), Vector2(0, 0), Color(color.r, color.g, color.b, 0.40), radius * 1.1)
		draw_rect(Rect2(-radius * 1.3, -radius * 0.65, radius * 2.7, radius * 1.3), color)
		draw_circle(Vector2(radius * 0.85, 0.0), radius * 0.6, Color.WHITE)
