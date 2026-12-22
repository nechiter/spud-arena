class_name Turret
extends Node2D
## Авто-турель (Гаечный ключ / Инженер) и Ракетная турель (гибрид Ключ Меха).

var _tier: int = 1
var _is_rocket: bool = false
var _aim_angle: float = 0.0
var _cd: float = 0.35
var _recoil: float = 0.0

func setup(p_pos: Vector2, p_tier: int = 1, p_is_rocket: bool = false) -> void:
	global_position = p_pos
	_tier = clampi(p_tier, 1, 5)
	_is_rocket = p_is_rocket
	_cd = randf_range(0.1, 0.4)
	queue_redraw()

func tick_turret(delta: float, player: Node2D, main: Node) -> void:
	if _cd > 0.0:
		_cd -= delta
	_recoil = lerpf(_recoil, 0.0, clampf(delta * 14.0, 0.0, 1.0))

	# Если игрок далеко ушёл по бесконечной карте — телепортируем турель ближе!
	if global_position.distance_to(player.global_position) > 680.0:
		var ang := randf() * TAU
		global_position = player.global_position + Vector2.from_angle(ang) * 120.0

	var eng: float = maxf(0.0, player.engineering)
	var max_range: float = (440.0 if _is_rocket else 350.0) + float(_tier) * 22.0
	var target: Node2D = null
	var best_d: float = max_range
	for e in main.get_enemies():
		if not is_instance_valid(e) or e.is_spawning or e.hp <= 0.0:
			continue
		var d: float = global_position.distance_to(e.global_position)
		if d < best_d:
			best_d = d
			target = e

	if is_instance_valid(target):
		_aim_angle = (target.global_position - global_position).angle()
		if _cd <= 0.0:
			if _is_rocket:
				_cd = maxf(0.45, 0.95 - eng * 0.008)
				_recoil = 8.0
				var dmg: float = 24.0 + eng * 1.6
				var dir := Vector2.from_angle(_aim_angle)
				main.spawn_projectile(
					global_position + dir * 20.0, dir, 510.0, dmg, false,
					Color("#fbbf24"), 0, 190.0, false, 7.0, 1.1, 4.0, 86.0, 0.0
				)
				AudioManager.play_sfx("shot_rocket", 1.05, 0.45)
			else:
				_cd = maxf(0.16, 0.62 - float(_tier - 1) * 0.07 - eng * 0.006)
				_recoil = 6.0
				var dmg: float = (7.0 + float(_tier) * 3.5) + eng * 0.95
				var dir := Vector2.from_angle(_aim_angle)
				main.spawn_projectile(
					global_position + dir * 18.0, dir, 660.0, dmg, false,
					Color("#fde047"), 0, 75.0, false, 5.0, 0.95, 0.0, 0.0, 0.0
				)
				AudioManager.play_sfx("shot_smg", 0.94, 0.40)

	queue_redraw()

func _draw() -> void:
	var tier_col: Color = GameData.TIER_COLORS[clampi(_tier - 1, 0, 4)]
	draw_circle(Vector2(0, 12), 16.0, Color(0, 0, 0, 0.35))
	draw_circle(Vector2.ZERO, 15.0 if _is_rocket else 14.0, Color("#334155"))
	draw_arc(Vector2.ZERO, 15.0 if _is_rocket else 14.0, 0.0, TAU, 16, tier_col, 2.8)
	draw_set_transform(Vector2.ZERO, _aim_angle, Vector2.ONE)
	if _is_rocket:
		draw_rect(Rect2(-8 - _recoil, -7, 25, 14), Color("#b45309"))
		draw_rect(Rect2(14 - _recoil, -5, 8, 10), Color("#ef4444"))
	else:
		draw_rect(Rect2(-6 - _recoil, -5, 22, 10), Color("#94a3b8"))
		draw_rect(Rect2(13 - _recoil, -3, 8, 6), Color("#fde047"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_circle(Vector2.ZERO, 6.0, tier_col)
