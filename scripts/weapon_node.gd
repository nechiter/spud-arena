class_name WeaponNode
extends Node2D
## Отдельное оружие на орбите игрока: само целится и стреляет/бьёт по ближайшему врагу.

var weapon_id: String = "pistol"
var tier: int = 1
var stats: Dictionary = {}
var base_offset: Vector2 = Vector2.ZERO
var _cooldown_timer: float = 0.0
var _recoil_offset: float = 0.0
var _lunge_progress: float = 0.0
var _lunge_dir: Vector2 = Vector2.RIGHT
var _aim_angle: float = 0.0

func setup(p_weapon_id: String, p_tier: int, p_offset: Vector2) -> void:
	weapon_id = p_weapon_id
	tier = p_tier
	base_offset = p_offset
	stats = GameData.get_weapon_stats(weapon_id, tier)
	position = base_offset
	_cooldown_timer = randf_range(0.05, 0.25)
	queue_redraw()

func tick(delta: float, player: Node2D, main: Node) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer -= delta

	# Плавный возврат после отдачи/выпада
	_recoil_offset = lerpf(_recoil_offset, 0.0, clampf(delta * 14.0, 0.0, 1.0))
	if _lunge_progress > 0.0:
		_lunge_progress = maxf(0.0, _lunge_progress - delta * 6.5)

	var target: Node2D = _find_nearest_enemy(main, stats["range"])
	if is_instance_valid(target):
		_aim_angle = (target.global_position - global_position).angle()
		if _cooldown_timer <= 0.0:
			_fire(target, player, main)
	else:
		# Плавный поворот в сторону движения игрока
		if player.velocity.length() > 10.0:
			_aim_angle = lerp_angle(_aim_angle, player.velocity.angle(), delta * 8.0)

	var recoil_vec := Vector2.from_angle(_aim_angle) * (-_recoil_offset)
	var lunge_vec := _lunge_dir * (sin(_lunge_progress * PI) * 58.0)
	position = base_offset + recoil_vec + lunge_vec
	rotation = _aim_angle
	queue_redraw()

func _find_nearest_enemy(main: Node, max_range: float) -> Node2D:
	var best: Node2D = null
	var best_dist: float = max_range
	for e in main.get_enemies():
		if not is_instance_valid(e) or e.is_spawning or e.hp <= 0.0:
			continue
		var d: float = global_position.distance_to(e.global_position)
		if d <= best_dist:
			best_dist = d
			best = e
	return best

func _fire(target: Node2D, player: Node2D, main: Node) -> void:
	var atk_spd_mult: float = maxf(0.25, 1.0 + player.attack_speed_pct / 100.0)
	_cooldown_timer = maxf(0.09, stats["cooldown"] / atk_spd_mult)

	var dmg_mult: float = maxf(0.2, 1.0 + player.damage_pct / 100.0)
	var base_dmg: float = stats["damage"] * dmg_mult
	var crit_bonus: float = 10.0 if stats["type"] == "melee" else 0.0
	var is_crit: bool = randf() * 100.0 < clampf(player.crit_chance + crit_bonus, 0.0, 85.0)
	var final_dmg: float = base_dmg * (1.75 if is_crit else 1.0)

	var dir: Vector2 = (target.global_position - global_position).normalized()
	_aim_angle = dir.angle()

	if stats["type"] == "melee":
		_lunge_dir = dir
		_lunge_progress = 1.0
		var hit_count: int = 0
		var max_hits: int = int(stats["pierce"]) + 1
		for e in main.get_enemies():
			if not is_instance_valid(e) or e.is_spawning or e.hp <= 0.0:
				continue
			var to_e: Vector2 = e.global_position - global_position
			if to_e.length() <= stats["range"] + e.body_radius and to_e.normalized().dot(dir) > 0.35:
				e.take_damage(final_dmg, is_crit, dir * stats["knockback"])
				hit_count += 1
				if hit_count >= max_hits:
					break
	else:
		_recoil_offset = 10.0
		var count: int = int(stats["proj_count"])
		var spread: float = float(stats["spread"])
		for i in range(count):
			var angle_offset: float = 0.0
			if count > 1:
				angle_offset = lerpf(-spread * 0.5, spread * 0.5, float(i) / float(count - 1))
			else:
				angle_offset = randf_range(-spread * 0.5, spread * 0.5)
			var shot_dir := Vector2.from_angle(_aim_angle + angle_offset)
			var rad: float = 5.5 if weapon_id != "laser" else 7.0
			var col: Color = Color("#fde047") if is_crit else stats["color"]
			main.spawn_projectile(
				global_position + shot_dir * 14.0,
				shot_dir,
				stats["proj_speed"],
				final_dmg,
				false,
				col,
				int(stats["pierce"]),
				stats["knockback"],
				is_crit,
				rad,
				stats["range"] / maxf(100.0, stats["proj_speed"]) + 0.15
			)

func _draw() -> void:
	var tier_col: Color = GameData.TIER_COLORS[clampi(tier - 1, 0, GameData.TIER_COLORS.size() - 1)]
	var body_col: Color = stats.get("color", Color.WHITE)
	if stats.get("type", "ranged") == "melee":
		# Рукоять и лезвие ножа
		draw_rect(Rect2(-10, -3, 8, 6), Color("#78350f"))
		var blade := PackedVector2Array([Vector2(-2, -4), Vector2(18, 0), Vector2(-2, 4)])
		draw_colored_polygon(blade, body_col)
		draw_polyline(PackedVector2Array([Vector2(-2, -4), Vector2(18, 0), Vector2(-2, 4), Vector2(-2, -4)]), tier_col, 1.8)
	else:
		# Корпус и ствол оружия
		draw_rect(Rect2(-9, -5, 22, 10), body_col)
		draw_rect(Rect2(-9, -5, 22, 10), tier_col, false, 1.8)
		draw_rect(Rect2(11, -2.5, 7, 5), Color("#1e293b"))
