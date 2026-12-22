class_name Enemy
extends Node2D
## Враги Spud Arena 3.0: бесконечная карта (без стен), замедление льдом, горение,
## телеграф рывка, улучшенные силуэты с бликами и тенями.

var enemy_key: String = "chaser"
var max_hp: float = 15.0
var hp: float = 15.0
var move_speed: float = 105.0
var damage: float = 4.0
var body_radius: float = 16.0
var color: Color = Color("#ef4444")
var xp_value: int = 2
var is_ranged: bool = false
var is_charger: bool = false
var is_elite: bool = false
var is_boss: bool = false
var fire_cd: float = 2.2

var is_spawning: bool = true
var _spawn_timer: float = 0.72
var _fire_timer: float = 1.4
var _dash_cd: float = 2.6
var _dash_windup: float = 0.0
var _dash_time: float = 0.0
var _dash_dir: Vector2 = Vector2.RIGHT
var _hit_flash: float = 0.0
var _knockback_vel: Vector2 = Vector2.ZERO
var _wobble: float = 0.0
var _facing: float = 1.0

var _burn_dmg: float = 0.0
var _burn_time: float = 0.0
var _burn_tick: float = 0.0
var _slow_time: float = 0.0

func setup(p_key: String, p_pos: Vector2, wave: int, danger_cfg: Dictionary) -> void:
	enemy_key = p_key
	global_position = p_pos
	var cfg: Dictionary = GameData.ENEMIES[p_key]
	var hp_mult: float = float(danger_cfg.get("hp_mult", 1.0))
	var dmg_mult: float = float(danger_cfg.get("dmg_mult", 1.0))
	var wave_hp_scale: float = 1.0 + float(wave - 1) * 0.23
	var wave_dmg_scale: float = 1.0 + float(wave - 1) * 0.09

	max_hp = roundf(float(cfg["hp"]) * wave_hp_scale * hp_mult)
	hp = max_hp
	move_speed = float(cfg["speed"]) * (1.0 + minf(0.40, float(wave - 1) * 0.02))
	damage = roundf(float(cfg["damage"]) * wave_dmg_scale * dmg_mult)
	body_radius = float(cfg["radius"])
	color = cfg["color"]
	xp_value = int(cfg["xp"])
	is_ranged = bool(cfg.get("ranged", false))
	is_charger = bool(cfg.get("charger", false))
	is_elite = bool(cfg.get("elite", false))
	is_boss = bool(cfg.get("boss", false))
	fire_cd = float(cfg.get("fire_cd", 2.2))
	_fire_timer = randf_range(0.9, fire_cd)
	_dash_cd = randf_range(2.2, 3.6)
	_wobble = randf() * TAU
	is_spawning = true
	_spawn_timer = 1.0 if (is_boss or is_elite) else 0.72
	queue_redraw()

func take_damage(amount: float, is_crit: bool, knockback: Vector2, burn: float = 0.0, slow_dur: float = 0.0) -> void:
	if is_spawning or hp <= 0.0:
		return
	var dmg: float = maxf(1.0, roundf(amount))
	hp -= dmg
	_hit_flash = 0.11
	var kb_mult: float = 0.12 if is_boss else (0.28 if is_elite else 1.0)
	_knockback_vel += knockback * kb_mult

	if burn > 0.0:
		_burn_dmg = maxf(_burn_dmg, burn)
		_burn_time = 3.0
	if slow_dur > 0.0:
		_slow_time = maxf(_slow_time, slow_dur)

	var main: Node = get_tree().current_scene
	if main:
		if is_crit:
			AudioManager.play_sfx("crit", -1.0, 0.72)
			AudioManager.vibrate(14)
		else:
			AudioManager.play_sfx("hit", -1.0, 0.42)
		if main.has_method("spawn_floating_text"):
			var col: Color = Color("#fde047") if is_crit else (Color("#67e8f9") if slow_dur > 0.0 else Color.WHITE)
			var txt: String = "%d!" % int(dmg) if is_crit else "%d" % int(dmg)
			main.spawn_floating_text(global_position + Vector2(0, -body_radius - 6.0), txt, col, 21 if is_crit else 15)

	if hp <= 0.0:
		AudioManager.play_sfx("enemy_die", randf_range(0.9, 1.15), 0.60)
		if main and main.has_method("on_enemy_killed"):
			main.on_enemy_killed(self)
		queue_free()

func tick_enemy(delta: float, player: Node2D, main: Node) -> void:
	if is_spawning:
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			is_spawning = false
		queue_redraw()
		return

	if _hit_flash > 0.0:
		_hit_flash -= delta

	# Тик горения
	if _burn_time > 0.0:
		_burn_time -= delta
		_burn_tick += delta
		if _burn_tick >= 0.5:
			_burn_tick = 0.0
			var bd: float = maxf(1.0, roundf(_burn_dmg * 0.5))
			hp -= bd
			if main.has_method("spawn_floating_text"):
				main.spawn_floating_text(global_position + Vector2(0, -body_radius - 8), "%d" % int(bd), Color("#fb923c"), 14)
			if hp <= 0.0:
				main.on_enemy_killed(self)
				queue_free()
				return

	var spd_mult: float = 1.0
	if _slow_time > 0.0:
		_slow_time -= delta
		spd_mult = 0.55

	_wobble += delta * (6.0 if _slow_time > 0.0 else 9.5)
	var to_player: Vector2 = player.global_position - global_position
	var dist: float = to_player.length()
	var dir: Vector2 = to_player / maxf(0.001, dist)
	if absf(dir.x) > 0.08:
		_facing = signf(dir.x)

	# На бесконечной карте далёкие обычные враги телепортируются ближе по кругу (не теряем темп!)
	if dist > 1350.0 and not is_boss and not is_elite:
		var ang := randf() * TAU
		global_position = player.global_position + Vector2.from_angle(ang) * randf_range(640.0, 820.0)
		return

	var move_vec: Vector2 = Vector2.ZERO
	if _dash_windup > 0.0:
		_dash_windup -= delta
		if _dash_windup <= 0.0:
			_dash_time = 0.36
			_dash_cd = 3.2 if not is_boss else 3.8
	elif _dash_time > 0.0:
		_dash_time -= delta
		move_vec = _dash_dir * (move_speed * (3.1 if is_boss else 3.4) * spd_mult)
	else:
		move_vec = dir * move_speed * spd_mult
		if is_ranged and not is_boss and not is_elite and dist < 215.0:
			move_vec = -dir * move_speed * 0.45 * spd_mult
		if is_charger:
			_dash_cd -= delta
			if _dash_cd <= 0.0 and dist < 410.0:
				_dash_windup = 0.55
				_dash_dir = dir

	global_position += (move_vec + _knockback_vel) * delta
	_knockback_vel = _knockback_vel.lerp(Vector2.ZERO, clampf(delta * 10.0, 0.0, 1.0))

	if dist <= body_radius + player.body_radius - 3.0:
		player.take_damage(damage)

	if is_ranged and _dash_windup <= 0.0:
		_fire_timer -= delta
		if _fire_timer <= 0.0 and dist <= 580.0:
			_fire_timer = fire_cd * (1.25 if _slow_time > 0.0 else 1.0)
			if is_boss:
				var count: int = 10 if hp < max_hp * 0.5 else 7
				var spin: float = randf() * 0.45
				for i in range(count):
					var ang: float = dir.angle() + spin + (TAU * float(i) / float(count))
					main.spawn_projectile(global_position, Vector2.from_angle(ang), 260.0, damage, true, Color("#f43f5e"), 0, 0.0, false, 8.5, 2.5)
			elif is_elite:
				for i in range(5):
					var ang: float = dir.angle() + lerpf(-0.55, 0.55, float(i) / 4.0)
					main.spawn_projectile(global_position, Vector2.from_angle(ang), 280.0, damage, true, Color("#facc15"), 0, 0.0, false, 7.0, 2.2)
			else:
				main.spawn_projectile(global_position, dir, 275.0, damage, true, Color("#c084fc"), 0, 0.0, false, 6.5, 2.2)

	queue_redraw()

func _draw() -> void:
	if is_spawning:
		var s: float = body_radius * (0.75 + 0.25 * sin(_spawn_timer * 18.0))
		var col := Color("#facc15") if is_elite else Color(0.95, 0.25, 0.25, 0.92)
		draw_line(Vector2(-s, -s), Vector2(s, s), col, 4.0)
		draw_line(Vector2(-s, s), Vector2(s, -s), col, 4.0)
		if is_boss or is_elite:
			draw_arc(Vector2.ZERO, s * 1.35, 0.0, TAU, 24, col, 2.6)
		return

	if _dash_windup > 0.0:
		draw_line(Vector2.ZERO, _dash_dir * 220.0, Color(1.0, 0.2, 0.2, 0.52), 5.0)

	# Мягкая тень
	draw_circle(Vector2(0, body_radius * 0.80), body_radius * 0.86, Color(0, 0, 0, 0.36))

	var draw_col: Color = Color.WHITE if _hit_flash > 0.0 else (color.lerp(Color("#67e8f9"), 0.45) if _slow_time > 0.0 else color)
	var sq: float = sin(_wobble) * 0.09
	draw_set_transform(Vector2(0, absf(sin(_wobble)) * -2.2), 0.0, Vector2(1.0 + sq, 1.0 - sq))

	# Тело + верхний блик
	draw_circle(Vector2.ZERO, body_radius, draw_col)
	if _hit_flash <= 0.0:
		draw_circle(Vector2(-body_radius * 0.26, -body_radius * 0.28), body_radius * 0.42, draw_col.lightened(0.26))
	draw_arc(Vector2.ZERO, body_radius, 0.0, TAU, 22, Color("#fde047") if is_elite else Color("#1f0a0a"), 3.2 if (is_boss or is_elite) else 2.4)

	# Рожки/корона для разных типов врагов
	if is_boss or is_elite:
		draw_colored_polygon(PackedVector2Array([
			Vector2(-body_radius * 0.55, -body_radius * 0.72),
			Vector2(-body_radius * 0.25, -body_radius * 1.24),
			Vector2(0, -body_radius * 0.82),
			Vector2(body_radius * 0.25, -body_radius * 1.24),
			Vector2(body_radius * 0.55, -body_radius * 0.72),
		]), Color("#fde047"))
	elif enemy_key == "charger":
		draw_colored_polygon(PackedVector2Array([Vector2(-body_radius * 0.6, -body_radius * 0.5), Vector2(-body_radius * 0.95, -body_radius * 1.05), Vector2(-body_radius * 0.2, -body_radius * 0.8)]), Color("#f9a8d4"))
		draw_colored_polygon(PackedVector2Array([Vector2(body_radius * 0.6, -body_radius * 0.5), Vector2(body_radius * 0.95, -body_radius * 1.05), Vector2(body_radius * 0.2, -body_radius * 0.8)]), Color("#f9a8d4"))
	elif enemy_key == "tank":
		draw_rect(Rect2(-body_radius * 0.65, -body_radius * 0.95, body_radius * 1.3, body_radius * 0.36), Color("#475569"))

	# Огненное/ледяное кольцо статуса
	if _burn_time > 0.0:
		draw_arc(Vector2.ZERO, body_radius + 4.0, 0.0, TAU, 16, Color("#fb923c"), 2.4)
	if _slow_time > 0.0:
		draw_arc(Vector2.ZERO, body_radius + 7.0, 0.0, TAU, 14, Color("#67e8f9"), 1.8)

	# Злые глаза с направлением
	var ex: float = body_radius * 0.22 * _facing
	var ey: float = -body_radius * 0.14
	draw_circle(Vector2(ex - body_radius * 0.30, ey), body_radius * 0.20, Color("#0f172a"))
	draw_circle(Vector2(ex + body_radius * 0.30, ey), body_radius * 0.20, Color("#0f172a"))
	draw_circle(Vector2(ex - body_radius * 0.28, ey - 1.5), body_radius * 0.07, Color("#fef08a") if (is_boss or is_elite) else Color.WHITE)
	draw_circle(Vector2(ex + body_radius * 0.32, ey - 1.5), body_radius * 0.07, Color("#fef08a") if (is_boss or is_elite) else Color.WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if hp < max_hp and not is_boss:
		var bw: float = body_radius * 2.1
		var by: float = -body_radius - 11.0
		draw_rect(Rect2(-bw * 0.5, by, bw, 5.0), Color(0, 0, 0, 0.78))
		draw_rect(Rect2(-bw * 0.5, by, bw * clampf(hp / max_hp, 0.0, 1.0), 5.0), Color("#facc15") if is_elite else Color("#ef4444"))
