class_name WeaponNode
extends Node2D
## Оружие на орбите игрока: 34 пушки (24 базовых + 10 гибридных), Тесла-молнии, ледяное замедление,
## бумеранги, огненные волны, взрывы, вампиризм и общая функция рисования для UI-иконок!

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
	tier = clampi(p_tier, 1, 5)
	base_offset = p_offset
	stats = GameData.get_weapon_stats(weapon_id, tier)
	position = base_offset
	_cooldown_timer = randf_range(0.05, 0.25)
	queue_redraw()

func get_effective_range(player: Node2D) -> float:
	var r: float = float(stats["range"])
	if stats["type"] == "melee":
		return maxf(75.0, r + player.range_stat * 0.45)
	return maxf(130.0, r + player.range_stat)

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
	if String(stats.get("melee_style", "thrust")) == "sweep" and _lunge_progress > 0.0:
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
		for t in main.get_trees():
			if not is_instance_valid(t) or t.hp <= 0.0:
				continue
			var d: float = global_position.distance_to(t.global_position)
			if d <= best_dist:
				best_dist = d
				best = t
	return best

func _fire_chain_lightning(start_pos: Vector2, chain_count: int, dmg: float, is_crit: bool, slow_dur: float, main: Node) -> void:
	var hit: Dictionary = {}
	var pts: Array = [start_pos]
	var cur_pos: Vector2 = start_pos
	for _c in range(chain_count):
		var next_e: Node2D = null
		var best_d: float = 340.0 if _c == 0 else 250.0
		for e in main.get_enemies():
			if not is_instance_valid(e) or e.is_spawning or e.hp <= 0.0:
				continue
			var eid: int = e.get_instance_id()
			if hit.has(eid):
				continue
			var d: float = cur_pos.distance_to(e.global_position)
			if d < best_d:
				best_d = d
				next_e = e
		if next_e == null:
			break
		hit[next_e.get_instance_id()] = true
		pts.append(next_e.global_position)
		cur_pos = next_e.global_position
		next_e.take_damage(dmg, is_crit, Vector2.ZERO, 0.0, slow_dur)
	if pts.size() >= 2 and main.has_method("spawn_lightning"):
		main.spawn_lightning(pts, Color("#67e8f9") if slow_dur > 0.0 else Color("#7dd3fc"))

func _fire_dir(dir: Vector2, player: Node2D, main: Node, eff_range: float) -> void:
	var atk_spd_mult: float = maxf(0.25, 1.0 + player.attack_speed_pct / 100.0)
	_cooldown_timer = maxf(0.075, float(stats["cooldown"]) / atk_spd_mult)

	var base_dmg: float = get_effective_damage(player)
	var crit_chance: float = clampf(player.crit_chance + float(stats.get("crit_bonus", 0.0)), 0.0, 92.0)
	var is_crit: bool = randf() * 100.0 < crit_chance
	var final_dmg: float = base_dmg * (float(stats.get("crit_mult", 1.75)) if is_crit else 1.0)
	var burn_dmg: float = float(stats.get("burn", 0.0))
	if burn_dmg > 0.0:
		burn_dmg += maxf(0.0, player.elemental_dmg) * 0.65
	var slow_dur: float = float(stats.get("slow_dur", 0.0))
	var ls_chance: float = player.life_steal + float(stats.get("life_steal", 0.0))
	var chain_cnt: int = int(stats.get("chain_count", 0))

	AudioManager.play_sfx(String(stats.get("sfx", "shot_pistol")), -1.0, 0.56)

	if stats["type"] == "tesla":
		_muzzle_flash = 0.08
		_fire_chain_lightning(global_position, maxi(2, chain_cnt), final_dmg, is_crit, slow_dur, main)
		return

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
				e.take_damage(final_dmg, is_crit, dir * float(stats["knockback"]), burn_dmg, slow_dur)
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
		# Особые эффекты гибридного ближнего оружия!
		if bool(stats.get("fire_wave", false)):
			main.spawn_projectile(
				global_position + dir * 24.0, dir, 520.0, final_dmg * 0.72, false,
				Color("#fb923c"), 8, 120.0, is_crit, 16.0, 0.72, burn_dmg, 0.0, ls_chance, 0.0, false, false, true
			)
		if chain_cnt > 0:
			_fire_chain_lightning(global_position + dir * 26.0, chain_cnt, final_dmg * 0.55, is_crit, 0.0, main)
	else:
		_recoil_offset = 10.0
		_muzzle_flash = 0.06
		var count: int = int(stats["proj_count"])
		var spread: float = float(stats["spread"])
		var exp_r: float = float(stats.get("explode_radius", 0.0))
		if exp_r > 0.0:
			exp_r *= maxf(0.5, 1.0 + player.explosion_size_pct / 100.0)
		var is_boom: bool = bool(stats.get("boomerang", false))
		var is_spin: bool = bool(stats.get("spin", false))
		for i in range(count):
			var ang_off: float = lerpf(-spread * 0.5, spread * 0.5, float(i) / float(count - 1)) if count > 1 else randf_range(-spread * 0.5, spread * 0.5)
			var shot_dir := Vector2.from_angle(dir.angle() + ang_off)
			var rad: float = 8.0 if (weapon_id == "laser" or weapon_id == "rocket" or weapon_id == "hellfire_launcher" or weapon_id == "railgun") else 5.5
			var col: Color = Color("#fde047") if is_crit else stats["color"]
			var life: float = (eff_range / maxf(100.0, float(stats["proj_speed"]))) * (2.0 if is_boom else 1.0) + 0.16
			main.spawn_projectile(
				global_position + shot_dir * 18.0, shot_dir,
				float(stats["proj_speed"]), final_dmg, false, col,
				int(stats["pierce"]), float(stats["knockback"]), is_crit, rad,
				life, burn_dmg, exp_r, ls_chance, slow_dur, is_boom, is_spin, false
			)

static func draw_weapon_shape(canvas: CanvasItem, wid: String, p_tier: int, offset: Vector2, rot: float, scale_f: float) -> void:
	var tier_col: Color = GameData.TIER_COLORS[clampi(p_tier - 1, 0, 4)]
	var wcfg: Dictionary = GameData.WEAPONS.get(wid, GameData.WEAPONS["pistol"])
	var body_col: Color = wcfg.get("color", Color.WHITE)
	canvas.draw_set_transform(offset, rot, Vector2(scale_f, scale_f))

	if wid == "knife":
		canvas.draw_rect(Rect2(-10, -3, 8, 6), Color("#78350f"))
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(-2, -4), Vector2(18, 0), Vector2(-2, 4)]), body_col)
		canvas.draw_polyline(PackedVector2Array([Vector2(-2, -4), Vector2(18, 0), Vector2(-2, 4), Vector2(-2, -4)]), tier_col, 1.8)
	elif wid == "spear":
		canvas.draw_rect(Rect2(-18, -2, 30, 4), Color("#78350f"))
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(10, -5), Vector2(26, 0), Vector2(10, 5)]), body_col)
	elif wid == "sword" or wid == "solar_blade":
		canvas.draw_rect(Rect2(-12, -3, 10, 6), Color("#451a03"))
		canvas.draw_rect(Rect2(-3, -8, 4, 16), tier_col)
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(1, -4.5), Vector2(29, 0), Vector2(1, 4.5)]), body_col)
		canvas.draw_polyline(PackedVector2Array([Vector2(1, -4.5), Vector2(29, 0), Vector2(1, 4.5), Vector2(1, -4.5)]), tier_col, 1.8)
	elif wid == "hammer" or wid == "mjolnir":
		canvas.draw_rect(Rect2(-10, -2.5, 22, 5), Color("#78350f"))
		canvas.draw_rect(Rect2(9, -11, 14, 22), body_col)
		canvas.draw_rect(Rect2(9, -11, 14, 22), tier_col, false, 2.2)
	elif wid == "ghost_axe":
		canvas.draw_rect(Rect2(-10, -2.5, 22, 5), Color("#0f766e"))
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(8, -12), Vector2(20, -6), Vector2(20, 6), Vector2(8, 12), Vector2(12, 0)]), body_col)
	elif wid == "sawblade":
		canvas.draw_circle(Vector2(6, 0), 11.0, body_col)
		canvas.draw_arc(Vector2(6, 0), 11.0, 0.0, TAU, 10, Color("#0f172a"), 2.5)
		canvas.draw_circle(Vector2(6, 0), 4.0, tier_col)
	elif wid == "boomerang" or wid == "blade_storm":
		canvas.draw_arc(Vector2(0, 6), 14.0, -PI * 0.85, -PI * 0.15, 10, body_col, 6.0)
		canvas.draw_arc(Vector2(0, 6), 14.0, -PI * 0.85, -PI * 0.15, 10, tier_col, 2.0)
	elif wid == "shuriken":
		for i in range(4):
			var a: float = float(i) * PI * 0.5
			canvas.draw_colored_polygon(PackedVector2Array([
				Vector2.from_angle(a) * 12.0,
				Vector2.from_angle(a + 0.5) * 4.0,
				Vector2.from_angle(a - 0.5) * 4.0,
			]), body_col)
		canvas.draw_circle(Vector2.ZERO, 3.0, tier_col)
	elif wid == "wrench" or wid == "mech_wrench":
		canvas.draw_rect(Rect2(-10, -3.5, 22, 7), body_col)
		canvas.draw_circle(Vector2(14, 0), 7.5, body_col)
		canvas.draw_circle(Vector2(18, 0), 4.0, Color("#1f242c"))
		canvas.draw_rect(Rect2(-10, -3.5, 22, 7), tier_col, false, 1.8)
	elif wid == "wand" or wid == "frost_staff" or wid == "tesla" or wid == "storm_scepter":
		canvas.draw_rect(Rect2(-12, -2.5, 24, 5), Color("#78350f") if wid != "tesla" else Color("#475569"))
		canvas.draw_circle(Vector2(14, 0), 7.0, body_col)
		canvas.draw_arc(Vector2(14, 0), 7.8, 0.0, TAU, 12, tier_col, 2.0)
	elif wid == "crossbow":
		canvas.draw_rect(Rect2(-10, -2.5, 22, 5), Color("#78350f"))
		canvas.draw_arc(Vector2(4, 0), 12.0, -1.1, 1.1, 12, body_col, 3.5)
	elif wid == "sniper" or wid == "railgun":
		canvas.draw_rect(Rect2(-16, -4, 34, 8), body_col)
		canvas.draw_rect(Rect2(-6, -8, 12, 4), Color("#0f172a"))
		canvas.draw_rect(Rect2(-16, -4, 34, 8), tier_col, false, 1.8)
		canvas.draw_rect(Rect2(17, -2.5, 10, 5), Color("#38bdf8") if wid == "railgun" else Color("#1e293b"))
	elif wid == "minigun" or wid == "plasma_minigun":
		canvas.draw_rect(Rect2(-12, -7, 22, 14), Color("#334155"))
		for by in [-4, 0, 4]:
			canvas.draw_rect(Rect2(9, by - 1.5, 12, 3), body_col)
		canvas.draw_rect(Rect2(-12, -7, 22, 14), tier_col, false, 1.8)
	elif wid == "rocket" or wid == "hellfire_launcher" or wid == "grenade":
		canvas.draw_rect(Rect2(-14, -6.5, 28, 13), body_col)
		canvas.draw_rect(Rect2(-14, -6.5, 28, 13), tier_col, false, 2.0)
		canvas.draw_rect(Rect2(14, -5, 6, 10), Color("#1e293b"))
	else:
		canvas.draw_rect(Rect2(-10, -5, 24, 10), body_col)
		canvas.draw_rect(Rect2(-10, -5, 24, 10), tier_col, false, 1.8)
		canvas.draw_rect(Rect2(13, -2.5, 7, 5), Color("#1e293b"))

	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw() -> void:
	# Свечение гибридного оружия на орбите
	if tier >= 5 and not bool(SaveManager.get_setting("low_fx", false)):
		draw_circle(Vector2.ZERO, 20.0, Color(0.96, 0.45, 0.71, 0.16))
	draw_weapon_shape(self, weapon_id, tier, Vector2.ZERO, 0.0, 1.0)
	if _muzzle_flash > 0.0 and not bool(SaveManager.get_setting("low_fx", false)):
		draw_circle(Vector2(22, 0), 7.5, Color("#fde047"))
