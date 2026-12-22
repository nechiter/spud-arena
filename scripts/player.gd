class_name Player
extends CharacterBody2D

signal stats_changed
signal died
signal leveled_up(new_level: int)

const MAX_WEAPONS: int = 6

var body_radius: float = 20.0

# Характеристики в стиле Brotato
var max_hp: float = 24.0
var hp: float = 24.0
var hp_regen: float = 0.0
var speed: float = 250.0
var damage_pct: float = 0.0
var attack_speed_pct: float = 0.0
var crit_chance: float = 5.0
var armor: float = 0.0
var pickup_range: float = 115.0
var harvesting: float = 0.0
var dodge: float = 0.0

# Прогресс
var level: int = 1
var xp: float = 0.0
var xp_next: float = 16.0
var materials: int = 0
var pending_levelups: int = 0

# Список оружия: [{"id": "pistol", "tier": 1}, ...]
var weapons_data: Array[Dictionary] = []
var weapon_nodes: Array[WeaponNode] = []

var _invuln_timer: float = 0.0
var _regen_accum: float = 0.0
var _walk_phase: float = 0.0
var _facing: float = 1.0
var _weapons_holder: Node2D

func _ready() -> void:
	_weapons_holder = Node2D.new()
	_weapons_holder.name = "WeaponsHolder"
	add_child(_weapons_holder)
	reset_for_new_run()

func reset_for_new_run() -> void:
	max_hp = 24.0
	hp = 24.0
	hp_regen = 0.0
	speed = 250.0
	damage_pct = 0.0
	attack_speed_pct = 0.0
	crit_chance = 5.0
	armor = 0.0
	pickup_range = 115.0
	harvesting = 0.0
	dodge = 0.0

	level = 1
	xp = 0.0
	xp_next = 16.0
	materials = 0
	pending_levelups = 0
	_invuln_timer = 0.0
	_regen_accum = 0.0

	weapons_data = [
		{"id": "pistol", "tier": 1},
		{"id": "knife", "tier": 1},
	]
	rebuild_weapons()
	emit_signal("stats_changed")

func rebuild_weapons() -> void:
	for w in weapon_nodes:
		if is_instance_valid(w):
			w.queue_free()
	weapon_nodes.clear()

	var count: int = weapons_data.size()
	var orbit_r: float = 42.0
	for i in range(count):
		var angle: float = (TAU * float(i) / maxf(1.0, float(count))) - PI * 0.5
		var offset := Vector2(cos(angle), sin(angle)) * orbit_r
		var wn := WeaponNode.new()
		_weapons_holder.add_child(wn)
		wn.setup(weapons_data[i]["id"], int(weapons_data[i]["tier"]), offset)
		weapon_nodes.append(wn)

func add_or_merge_weapon(weapon_id: String, tier: int) -> bool:
	# Сначала проверяем, можно ли объединить два одинаковых оружия этого же уровня
	if tier < 4:
		for i in range(weapons_data.size()):
			if weapons_data[i]["id"] == weapon_id and int(weapons_data[i]["tier"]) == tier:
				weapons_data[i]["tier"] = tier + 1
				rebuild_weapons()
				emit_signal("stats_changed")
				return true

	if weapons_data.size() < MAX_WEAPONS:
		weapons_data.append({"id": weapon_id, "tier": tier})
		rebuild_weapons()
		emit_signal("stats_changed")
		return true
	return false

func can_buy_weapon(weapon_id: String, tier: int) -> bool:
	if weapons_data.size() < MAX_WEAPONS:
		return true
	if tier < 4:
		for w in weapons_data:
			if w["id"] == weapon_id and int(w["tier"]) == tier:
				return true
	return false

func apply_stat_dict(stats: Dictionary) -> void:
	for k in stats.keys():
		apply_stat(k, float(stats[k]))

func apply_stat(stat_name: String, value: float) -> void:
	match stat_name:
		"max_hp":
			max_hp = maxf(10.0, max_hp + value)
			if value > 0.0:
				hp = minf(max_hp, hp + value)
			else:
				hp = minf(max_hp, hp)
		"hp_regen":
			hp_regen = maxf(0.0, hp_regen + value)
		"speed":
			speed = clampf(speed + value, 120.0, 520.0)
		"damage_pct":
			damage_pct += value
		"attack_speed_pct":
			attack_speed_pct += value
		"crit_chance":
			crit_chance = clampf(crit_chance + value, 0.0, 80.0)
		"armor":
			armor += value
		"pickup_range":
			pickup_range = clampf(pickup_range + value, 60.0, 360.0)
		"harvesting":
			harvesting = maxf(0.0, harvesting + value)
		"dodge":
			dodge = clampf(dodge + value, 0.0, 60.0)
	emit_signal("stats_changed")

func add_materials(amount: int) -> void:
	materials += amount
	xp += float(amount)
	while xp >= xp_next:
		xp -= xp_next
		level += 1
		xp_next = roundf(xp_next * 1.38 + 8.0)
		pending_levelups += 1
		emit_signal("leveled_up", level)
	emit_signal("stats_changed")

func heal(amount: float) -> void:
	var old_hp: float = hp
	hp = minf(max_hp, hp + amount)
	var gained: int = int(roundf(hp - old_hp))
	if gained > 0:
		var main: Node = get_tree().current_scene
		if main and main.has_method("spawn_floating_text"):
			main.spawn_floating_text(global_position + Vector2(0, -24), "+%d" % gained, Color("#4ade80"), 17)
	emit_signal("stats_changed")

func take_damage(raw_damage: float) -> void:
	if _invuln_timer > 0.0 or hp <= 0.0:
		return

	var main: Node = get_tree().current_scene
	# Проверка уклонения
	if randf() * 100.0 < dodge:
		_invuln_timer = 0.25
		if main and main.has_method("spawn_floating_text"):
			main.spawn_floating_text(global_position + Vector2(0, -26), "Уклон!", Color("#38bdf8"), 16)
		return

	# Формула брони как в Brotato
	var reduction: float = armor / (absf(armor) + 15.0)
	var dmg: float = maxf(1.0, roundf(raw_damage * (1.0 - reduction)))
	hp = maxf(0.0, hp - dmg)
	_invuln_timer = 0.45

	if main:
		if main.has_method("spawn_floating_text"):
			main.spawn_floating_text(global_position + Vector2(0, -24), "-%d" % int(dmg), Color("#f43f5e"), 19)
		if main.has_method("add_screen_shake"):
			main.add_screen_shake(7.0)

	emit_signal("stats_changed")
	if hp <= 0.0:
		emit_signal("died")

func tick_player(delta: float, move_input: Vector2, arena_rect: Rect2, main: Node) -> void:
	if _invuln_timer > 0.0:
		_invuln_timer -= delta

	# Регенерация здоровья
	if hp_regen > 0.0 and hp < max_hp and hp > 0.0:
		_regen_accum += hp_regen * delta
		if _regen_accum >= 1.0:
			var whole: float = floorf(_regen_accum)
			_regen_accum -= whole
			hp = minf(max_hp, hp + whole)
			emit_signal("stats_changed")

	velocity = move_input * speed
	global_position += velocity * delta
	global_position.x = clampf(global_position.x, arena_rect.position.x + body_radius, arena_rect.end.x - body_radius)
	global_position.y = clampf(global_position.y, arena_rect.position.y + body_radius, arena_rect.end.y - body_radius)

	if velocity.length() > 10.0:
		_walk_phase += delta * 14.0
		if absf(velocity.x) > 5.0:
			_facing = signf(velocity.x)
	else:
		_walk_phase = lerpf(_walk_phase, 0.0, delta * 10.0)

	for wn in weapon_nodes:
		if is_instance_valid(wn):
			wn.tick(delta, self, main)

	queue_redraw()

func _draw() -> void:
	var squash: float = sin(_walk_phase) * 2.2
	var flash: bool = _invuln_timer > 0.0 and int(_invuln_timer * 20.0) % 2 == 0
	var body_col: Color = Color.WHITE if flash else Color("#e2b879")

	# Тень под персонажем
	draw_circle(Vector2(0, 17), 16.0, Color(0, 0, 0, 0.35))

	# Картофельное тело
	draw_set_transform(Vector2(0, -absf(squash) * 0.6), squash * 0.03, Vector2(1.0 + squash * 0.02, 1.0 - squash * 0.02))
	draw_circle(Vector2(0, -4), 17.5, body_col)
	draw_circle(Vector2(0, 4), 18.5, body_col)
	draw_arc(Vector2(0, 0), 19.5, 0.0, TAU, 24, Color("#2c1d11"), 2.8)

	# Глаза и улыбка
	var eye_x: float = 5.5 * _facing
	draw_circle(Vector2(eye_x - 4.0, -4.0), 3.0, Color("#111827"))
	draw_circle(Vector2(eye_x + 5.0, -4.0), 3.0, Color("#111827"))
	draw_arc(Vector2(eye_x + 0.5, 3.0), 5.0, 0.2, PI - 0.2, 10, Color("#111827"), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
