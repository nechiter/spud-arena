class_name Enemy
extends Node2D

var enemy_key: String = "chaser"
var max_hp: float = 16.0
var hp: float = 16.0
var move_speed: float = 105.0
var damage: float = 4.0
var body_radius: float = 16.0
var color: Color = Color("#ef4444")
var xp_value: int = 2
var is_ranged: bool = false
var is_boss: bool = false
var fire_cd: float = 2.2

var is_spawning: bool = true
var _spawn_timer: float = 0.75
var _fire_timer: float = 1.2
var _hit_flash: float = 0.0
var _knockback_vel: Vector2 = Vector2.ZERO
var _wobble: float = 0.0

func setup(p_key: String, p_pos: Vector2, wave: int) -> void:
	enemy_key = p_key
	global_position = p_pos
	var cfg: Dictionary = GameData.ENEMIES[p_key]
	var hp_scale: float = 1.0 + (wave - 1) * 0.24
	var dmg_scale: float = 1.0 + (wave - 1) * 0.12
	max_hp = roundf(float(cfg["hp"]) * hp_scale)
	hp = max_hp
	move_speed = float(cfg["speed"]) * (1.0 + minf(0.35, (wave - 1) * 0.03))
	damage = roundf(float(cfg["damage"]) * dmg_scale)
	body_radius = float(cfg["radius"])
	color = cfg["color"]
	xp_value = int(cfg["xp"])
	is_ranged = bool(cfg["ranged"])
	is_boss = bool(cfg.get("boss", false))
	fire_cd = float(cfg.get("fire_cd", 2.2))
	_fire_timer = randf_range(0.9, fire_cd)
	_wobble = randf() * TAU
	is_spawning = true
	_spawn_timer = 1.0 if is_boss else 0.75
	queue_redraw()

func take_damage(amount: float, is_crit: bool, knockback: Vector2) -> void:
	if is_spawning or hp <= 0.0:
		return
	var dmg: float = maxf(1.0, roundf(amount))
	hp -= dmg
	_hit_flash = 0.11
	_knockback_vel += knockback * (0.25 if is_boss else 1.0)

	var main: Node = get_tree().current_scene
	if main and main.has_method("spawn_floating_text"):
		var col: Color = Color("#fde047") if is_crit else Color.WHITE
		var txt: String = "%d!" % int(dmg) if is_crit else "%d" % int(dmg)
		main.spawn_floating_text(global_position + Vector2(0, -body_radius - 6.0), txt, col, 20 if is_crit else 15)

	if hp <= 0.0:
		if main and main.has_method("on_enemy_killed"):
			main.on_enemy_killed(self)
		queue_free()

func tick_enemy(delta: float, player: Node2D, arena_rect: Rect2, main: Node) -> void:
	if is_spawning:
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			is_spawning = false
		queue_redraw()
		return

	if _hit_flash > 0.0:
		_hit_flash -= delta

	_wobble += delta * 9.0
	var to_player: Vector2 = player.global_position - global_position
	var dist: float = to_player.length()
	var dir: Vector2 = to_player / maxf(0.001, dist)

	var move_vec: Vector2 = dir * move_speed
	if is_ranged and not is_boss and dist < 210.0:
		move_vec = -dir * move_speed * 0.45

	# Мягкое расталкивание между врагами
	global_position += (move_vec + _knockback_vel) * delta
	_knockback_vel = _knockback_vel.lerp(Vector2.ZERO, clampf(delta * 10.0, 0.0, 1.0))

	global_position.x = clampf(global_position.x, arena_rect.position.x + body_radius, arena_rect.end.x - body_radius)
	global_position.y = clampf(global_position.y, arena_rect.position.y + body_radius, arena_rect.end.y - body_radius)

	# Контактный урон игроку
	if dist <= body_radius + player.body_radius - 2.0:
		player.take_damage(damage)

	# Дальняя атака стрелков и босса
	if is_ranged:
		_fire_timer -= delta
		if _fire_timer <= 0.0 and dist <= 460.0:
			_fire_timer = fire_cd
			if is_boss:
				# Веер из 6 снарядов у босса
				for i in range(6):
					var ang: float = dir.angle() + (TAU * float(i) / 6.0)
					main.spawn_projectile(global_position, Vector2.from_angle(ang), 250.0, damage, true, Color("#f43f5e"), 0, 0.0, false, 8.0, 2.2)
			else:
				main.spawn_projectile(global_position, dir, 270.0, damage, true, Color("#c084fc"), 0, 0.0, false, 6.5, 2.0)

	queue_redraw()

func _draw() -> void:
	if is_spawning:
		# Красный крестик предупреждения о появлении (как в Brotato)
		var s: float = body_radius * (0.75 + 0.25 * sin(_spawn_timer * 18.0))
		var col := Color(0.95, 0.25, 0.25, 0.9)
		draw_line(Vector2(-s, -s), Vector2(s, s), col, 3.5)
		draw_line(Vector2(-s, s), Vector2(s, -s), col, 3.5)
		return

	# Тень
	draw_circle(Vector2(0, body_radius * 0.78), body_radius * 0.8, Color(0, 0, 0, 0.32))

	var draw_col: Color = Color.WHITE if _hit_flash > 0.0 else color
	var bob: float = sin(_wobble) * 1.8
	draw_circle(Vector2(0, bob), body_radius, draw_col)
	draw_arc(Vector2(0, bob), body_radius, 0.0, TAU, 20, Color("#1f0a0a"), 2.4)

	# Злые глаза
	var ex: float = body_radius * 0.34
	var ey: float = -body_radius * 0.15 + bob
	draw_circle(Vector2(-ex, ey), body_radius * 0.18, Color("#0f172a"))
	draw_circle(Vector2(ex, ey), body_radius * 0.18, Color("#0f172a"))

	# Полоска здоровья (если ранен или босс)
	if hp < max_hp or is_boss:
		var bw: float = body_radius * 2.1
		var by: float = -body_radius - 10.0
		draw_rect(Rect2(-bw * 0.5, by, bw, 5.0), Color(0, 0, 0, 0.75))
		draw_rect(Rect2(-bw * 0.5, by, bw * clampf(hp / max_hp, 0.0, 1.0), 5.0), Color("#ef4444"))
