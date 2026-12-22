class_name WeaponNode
extends Node2D
## Оружие на орбите игрока: автоприцел + ручной прицел с правого стика, 14 видов, скейл от статов, взрывы, горение и вампиризм.

var weapon_id: String = "pistol"
var tier: int = 1
var stats: Dictionary = {}
var base_offset: Vector2 = Vector2.ZERO
var _cooldown_timer: float = 0.0
var _recoil_offset: float = 0.0
var _lunge_progress: float = 0.0
var _lunge_dir: Vector2 = Vector2.RIGHT
var _sweep_dir: float = 1.0
var _aim_angle: float = 0.0
var _muzzle_flash: float = 0.0

func setup(p_weapon_id: String, p_tier: int, p_offset: Vector2) -> void:
	weapon_id = p_weapon_id
	tier = clampi(p_tier, 1, 4)
	base_offset = p_offset
	stats = GameData.get_weapon_stats(weapon_id, tier)
	position = base_offset
	_cooldown_timer = randf_range(0.05, 0.28)
	queue_redraw()

func get_effective_range(player: Node2D) -> float:
	var r: float = float(stats["range"])
	if stats["type"] == "melee":
		return maxf(70.0, r + player.range_stat * 0.45)
	return maxf(120.0, r + player.range_stat)

func get_effective_damage(player: Node2D) -> float:
	var base: float = float(stats["damage"])
	var scale_key: String = String(stats.get("scale_stat", "ranged_dmg"))
	var bonus_flat: float = 0.0
	match scale_key:
		"melee_dmg": bonus_flat = player.melee_dmg
		"ranged_dmg": bonus_flat = player.ranged_dmg
		"elemental_dmg": bonus_flat = player.elemental_dmg
	var dmg_mult: float = maxf(0.20, 1.0 + player.damage_pct / 100.0)
	return maxf(1.0, (base + bonus_flat) * dmg_mult)

func tick(delta: float, player: Node2D, main: Node, manual_aim_vec: Vector2) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer -= delta
	if _muzzle_flash > 0.0:
		_muzzle_flash -= delta

	_recoil_offset = lerpf(_recoil_offset, 0.0, clampf(delta * 15.0, 0.0, 1.0))
	if _lunge_progress > 0.0:
		_lunge_progress = maxf(0.0, _lunge_progress - delta * 6.0)

	var eff_range: float = get_effective_range(player)
	var has_manual: bool = manual_aim_vec.length() > 0.20

	if has_manual:
		_aim_angle = manual_aim_vec.angle()
		if _cooldown_timer <= 0.0:
			_fire_dir(manual_aim_vec.normalized(), player, main, eff_range)
	else:
		var target: Node2D = _find_nearest_target(main, eff_range)
		if is_instance_valid(target):
			var dvec: Vector2 = target.global_position - global_position
			_aim_angle = dvec.angle()
			if _cooldown_timer <= 0.0:
				_fire_dir(dvec.normalized(), player, main, eff_range)
		elif player.velocity.length() > 10.0:
			_aim_angle = lerp_angle(_aim_angle, player.velocity.angle(), delta * 8.0)

	var recoil_vec := Vector2.from_angle(_aim_angle) * (-_recoil_offset)
	var lunge_vec := Vector2.ZERO
	var draw_rot: float = _aim_angle
	if stats.get("melee_style", "thrust") == "sweep" and _lunge_progress > 0.0:
		draw_rot += sin(_lunge_progress * PI) * 1.15 * _sweep_dir
		lunge_vec = _lunge_dir * (sin(_lunge_progress * PI) * 34.0)
	else:
		lunge_vec = _lunge_dir * (sin(_lunge_progress * PI) * 58.0)

	position = base_offset + recoil_vec + lunge_vec
	rotation = draw_rot
	queue_redraw()

func _find_nearest_target(main: Node, max_range: float) -> Node2D:
	var best: Node2D = null
	var best_dist: float = max_range
	for e in main.get_enemies():
		if not is_instance_valid(e) or e.is_spawning or e.hp <= 0.0:
			continue
		var d: float = global_position.distance_to(e.global_position)
		if d <= best_dist:
			best_dist = d
			best = e
	if best == null:
		# Если врагов рядом нет, бьём деревья в радиусе!
		for t in main.get_trees():
			if not is_instance_valid(t) or t.hp <= 0.0:
				continue
			var d: float = global_position.distance_to(t.global_position)
			if d <= best_dist:
				best_dist = d
				best = t
	return best

func _fire_dir(dir: Vector2, player: Node2D, main: Node, eff_range: float) -> void:
	var atk_spd_mult: float = maxf(0.25, 1.0 + player.attack_speed_pct / 100.0)
	_cooldown_timer = maxf(0.08, float(stats["cooldown"]) / atk_spd_mult)

	var base_dmg: float = get_effective_damage(player)
	var crit_chance: float = clampf(player.crit_chance + float(stats.get("crit_bonus", 0.0)), 0.0, 90.0)
	var is_crit: bool = randf() * 100.0 < crit_chance
	var final_dmg: float = base_dmg * (float(stats.get("crit_mult", 1.75)) if is_crit else 1.0)
	var burn_dmg: float = float(stats.get("burn", 0.0))
	if burn_dmg > 0.0:
		burn_dmg += maxf(0.0, player.elemental_dmg) * 0.65
	var ls_chance: float = player.life_steal + float(stats.get("life_steal", 0.0))

	AudioManager.play_sfx(String(stats.get("sfx", "shot_pistol")), -1.0, 0.55)

	if stats["type"] == "melee":
		_lunge_dir = dir
		_lunge_progress = 1.0
		_sweep_dir = -_sweep_dir
		var is_sweep: bool = String(stats.get("melee_style", "thrust")) == "sweep"
		var dot_min: float = -0.15 if is_sweep else 0.35
		var max_hits: int = int(stats["pierce"]) + 1
		var hit_count: int = 0
		for e in main.get_enemies():
			if not is_instance_valid(e) or e.is_spawning or e.hp <= 0.0:
				continue
			var to_e: Vector2 = e.global_position - global_position
			if to_e.length() <= eff_range + e.body_radius and to_e.normalized().dot(dir) > dot_min:
				e.take_damage(final_dmg, is_crit, dir * float(stats["knockback"]), burn_dmg)
				if ls_chance > 0.0 and randf() * 100.0 < ls_chance:
					player.heal(1.0)
				hit_count += 1
				if hit_count >= max_hits:
					break
		for t in main.get_trees():
			if not is_instance_valid(t) or t.hp <= 0.0:
				continue
			var to_t: Vector2 = t.global_position - global_position
			if to_t.length() <= eff_range + t.body_radius and to_t.normalized().dot(dir) > dot_min:
				t.take_damage(final_dmg)
	else:
		_recoil_offset = 10.0
		_muzzle_flash = 0.06
		var count: int = int(stats["proj_count"])
		var spread: float = float(stats["spread"])
		var exp_r: float = float(stats.get("explode_radius", 0.0))
		if exp_r > 0.0:
			exp_r *= maxf(0.5, 1.0 + player.explosion_size_pct / 100.0)
		for i in range(count):
			var ang_off: float = lerpf(-spread * 0.5, spread * 0.5, float(i) / float(count - 1)) if count > 1 else randf_range(-spread * 0.5, spread * 0.5)
			var shot_dir := Vector2.from_angle(dir.angle() + ang_off)
			var rad: float = 7.0 if weapon_id == "laser" or weapon_id == "rocket" else 5.5
			var col: Color = Color("#fde047") if is_crit else stats["color"]
			main.spawn_projectile(
				global_position + shot_dir * 16.0, shot_dir,
				float(stats["proj_speed"]), final_dmg, false, col,
				int(stats["pierce"]), float(stats["knockback"]), is_crit, rad,
				(eff_range / maxf(100.0, float(stats["proj_speed"]))) + 0.16,
				burn_dmg, exp_r, ls_chance
			)

func _draw() -> void:
	var tier_col: Color = GameData.TIER_COLORS[clampi(tier - 1, 0, 3)]
	var body_col: Color = stats.get("color", Color.WHITE)

	if weapon_id == "knife":
		draw_rect(Rect2(-10, -3, 8, 6), Color("#78350f"))
		draw_colored_polygon(PackedVector2Array([Vector2(-2, -4), Vector2(18, 0), Vector2(-2, 4)]), body_col)
		draw_polyline(PackedVector2Array([Vector2(-2, -4), Vector2(18, 0), Vector2(-2, 4), Vector2(-2, -4)]), tier_col, 1.8)
	elif weapon_id == "sword":
		draw_rect(Rect2(-12, -3, 10, 6), Color("#451a03"))
		draw_rect(Rect2(-3, -7, 4, 14), tier_col)
		draw_colored_polygon(PackedVector2Array([Vector2(1, -4), Vector2(28, 0), Vector2(1, 4)]), body_col)
		draw_polyline(PackedVector2Array([Vector2(1, -4), Vector2(28, 0), Vector2(1, 4), Vector2(1, -4)]), tier_col, 1.6)
	elif weapon_id == "hammer":
		draw_rect(Rect2(-10, -2.5, 22, 5), Color("#78350f"))
		draw_rect(Rect2(10, -10, 12, 20), body_col)
		draw_rect(Rect2(10, -10, 12, 20), tier_col, false, 2.0)
	elif weapon_id == "ghost_axe":
		draw_rect(Rect2(-10, -2.5, 22, 5), Color("#0f766e"))
		draw_colored_polygon(PackedVector2Array([Vector2(8, -12), Vector2(20, -6), Vector2(20, 6), Vector2(8, 12), Vector2(12, 0)]), body_col)
		draw_arc(Vector2(12, 0), 11.0, -1.0, 1.0, 10, tier_col, 2.0)
	elif weapon_id == "wrench":
		draw_rect(Rect2(-10, -3.5, 22, 7), body_col)
		draw_circle(Vector2(14, 0), 7.5, body_col)
		draw_circle(Vector2(18, 0), 4.0, Color("#1f242c"))
		draw_rect(Rect2(-10, -3.5, 22, 7), tier_col, false, 1.6)
	elif weapon_id == "wand":
		draw_rect(Rect2(-10, -2.5, 22, 5), Color("#78350f"))
		draw_circle(Vector2(15, 0), 6.0, Color("#fb7185"))
		draw_arc(Vector2(15, 0), 6.5, 0.0, TAU, 12, tier_col, 1.8)
	elif weapon_id == "rocket":
		draw_rect(Rect2(-13, -6.5, 28, 13), body_col)
		draw_rect(Rect2(-13, -6.5, 28, 13), tier_col, false, 2.0)
		draw_rect(Rect2(15, -5, 6, 10), Color("#1e293b"))
	else:
		draw_rect(Rect2(-10, -5, 23, 10), body_col)
		draw_rect(Rect2(-10, -5, 23, 10), tier_col, false, 1.8)
		draw_rect(Rect2(12, -2.5, 7, 5), Color("#1e293b"))

	if _muzzle_flash > 0.0 and not bool(SaveManager.get_setting("low_fx", false)):
		draw_circle(Vector2(21, 0), 6.5, Color("#fde047"))
