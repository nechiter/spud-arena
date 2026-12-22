class_name Player
extends CharacterBody2D

signal stats_changed
signal died
signal leveled_up(new_level: int)

const MAX_WEAPONS: int = 6

var body_radius: float = 20.0
var char_id: String = "well_rounded"
var body_color: Color = Color("#e2b879")
var hat_type: String = "bandana"

var _base: Dictionary = {}

var max_hp: float = 24.0
var hp: float = 24.0
var hp_regen: float = 0.0
var life_steal: float = 0.0
var melee_dmg: float = 0.0
var ranged_dmg: float = 0.0
var elemental_dmg: float = 0.0
var damage_pct: float = 0.0
var attack_speed_pct: float = 0.0
var crit_chance: float = 5.0
var range_stat: float = 0.0
var armor: float = 0.0
var dodge: float = 0.0
var speed: float = 250.0
var luck: float = 0.0
var harvesting: float = 0.0
var pickup_range: float = 120.0
var engineering: float = 0.0
var explosion_size_pct: float = 0.0
var xp_gain_pct: float = 0.0

var level: int = 1
var xp: float = 0.0
var xp_next: float = 16.0
var materials: int = 0
var pending_levelups: int = 0

var weapons_data: Array[Dictionary] = []
var items_data: Array[Dictionary] = []
var weapon_nodes: Array[WeaponNode] = []

var _invuln_timer: float = 0.0
var _regen_accum: float = 0.0
var _walk_phase: float = 0.0
var _facing: float = 1.0
var _last_aim: Vector2 = Vector2.ZERO
var _weapons_holder: Node2D

func _ready() -> void:
	_weapons_holder = Node2D.new()
	_weapons_holder.name = "WeaponsHolder"
	add_child(_weapons_holder)
	init_new_run("well_rounded", "pistol")

func _default_base() -> Dictionary:
	return {
		"max_hp": 22.0, "hp_regen": 0.0, "life_steal": 0.0,
		"melee_dmg": 0.0, "ranged_dmg": 0.0, "elemental_dmg": 0.0,
		"damage_pct": 0.0, "attack_speed_pct": 0.0, "crit_chance": 5.0,
		"range_stat": 0.0, "armor": 0.0, "dodge": 0.0, "speed": 250.0,
		"luck": 0.0, "harvesting": 0.0, "pickup_range": 130.0,
		"engineering": 0.0, "explosion_size_pct": 0.0, "xp_gain_pct": 0.0,
	}

func init_new_run(p_char_id: String, start_weapon_id: String) -> void:
	char_id = p_char_id
	var ccfg := GameData.get_character(char_id)
	body_color = ccfg.get("body_color", Color("#e2b879"))
	hat_type = String(ccfg.get("hat", "bandana"))
	_base = _default_base()

	var mods: Dictionary = ccfg.get("stats", {})
	for k in mods.keys():
		_base[k] = float(_base.get(k, 0.0)) + float(mods[k])

	level = 1
	xp = 0.0
	xp_next = 16.0
	materials = 12
	pending_levelups = 0
	_invuln_timer = 0.0
	_regen_accum = 0.0

	weapons_data = [{"id": start_weapon_id, "tier": 1}]
	items_data = []
	recompute_stats()
	hp = max_hp
	rebuild_weapons()
	emit_signal("stats_changed")

func recompute_stats() -> void:
	var old_max: float = max_hp
	var syn: Dictionary = GameData.compute_class_bonuses(weapons_data)

	max_hp = maxf(8.0, float(_base["max_hp"]) + float(syn.get("max_hp", 0.0)))
	hp_regen = float(_base["hp_regen"]) + float(syn.get("hp_regen", 0.0))
	life_steal = clampf(float(_base["life_steal"]) + float(syn.get("life_steal", 0.0)), 0.0, 90.0)
	melee_dmg = float(_base["melee_dmg"]) + float(syn.get("melee_dmg", 0.0))
	ranged_dmg = float(_base["ranged_dmg"]) + float(syn.get("ranged_dmg", 0.0))
	elemental_dmg = float(_base["elemental_dmg"]) + float(syn.get("elemental_dmg", 0.0))
	damage_pct = float(_base["damage_pct"]) + float(syn.get("damage_pct", 0.0))
	attack_speed_pct = float(_base["attack_speed_pct"]) + float(syn.get("attack_speed_pct", 0.0))
	crit_chance = clampf(float(_base["crit_chance"]) + float(syn.get("crit_chance", 0.0)), 0.0, 92.0)
	range_stat = float(_base["range_stat"]) + float(syn.get("range_stat", 0.0))
	armor = float(_base["armor"]) + float(syn.get("armor", 0.0))
	dodge = clampf(float(_base["dodge"]) + float(syn.get("dodge", 0.0)), 0.0, 65.0)
	speed = clampf(float(_base["speed"]) + float(syn.get("speed", 0.0)), 120.0, 520.0)
	luck = float(_base["luck"]) + float(syn.get("luck", 0.0))
	harvesting = maxf(0.0, float(_base["harvesting"]) + float(syn.get("harvesting", 0.0)))
	pickup_range = clampf(float(_base["pickup_range"]) + float(syn.get("pickup_range", 0.0)), 75.0, 420.0)
	engineering = maxf(0.0, float(_base["engineering"]) + float(syn.get("engineering", 0.0)))
	explosion_size_pct = maxf(-40.0, float(_base["explosion_size_pct"]) + float(syn.get("explosion_size_pct", 0.0)))
	xp_gain_pct = maxf(-50.0, float(_base["xp_gain_pct"]) + float(syn.get("xp_gain_pct", 0.0)))

	if max_hp > old_max:
		hp += (max_hp - old_max)
	hp = minf(hp, max_hp)

func rebuild_weapons() -> void:
	for w in weapon_nodes:
		if is_instance_valid(w):
			w.queue_free()
	weapon_nodes.clear()

	var count: int = weapons_data.size()
	var orbit_r: float = 46.0
	for i in range(count):
		var angle: float = (TAU * float(i) / maxf(1.0, float(count))) - PI * 0.5
		var offset := Vector2(cos(angle), sin(angle)) * orbit_r
		var wn := WeaponNode.new()
		_weapons_holder.add_child(wn)
		wn.setup(String(weapons_data[i]["id"]), int(weapons_data[i]["tier"]), offset)
		weapon_nodes.append(wn)

func add_or_merge_weapon(weapon_id: String, tier: int) -> Dictionary:
	if tier < 4 and not GameData.is_fused_weapon(weapon_id):
		for i in range(weapons_data.size()):
			if String(weapons_data[i]["id"]) == weapon_id and int(weapons_data[i]["tier"]) == tier:
				weapons_data[i]["tier"] = tier + 1
				SaveManager.add_stat("total_merges", 1)
				recompute_stats()
				rebuild_weapons()
				AudioManager.play_sfx("merge")
				AudioManager.vibrate(28)
				emit_signal("stats_changed")
				return {"ok": true, "merged": true}

	if weapons_data.size() < MAX_WEAPONS:
		weapons_data.append({"id": weapon_id, "tier": tier})
		recompute_stats()
		rebuild_weapons()
		emit_signal("stats_changed")
		return {"ok": true, "merged": false}
	return {"ok": false, "merged": false}

func can_buy_weapon(weapon_id: String, tier: int) -> Dictionary:
	if tier < 4 and not GameData.is_fused_weapon(weapon_id):
		for w in weapons_data:
			if String(w["id"]) == weapon_id and int(w["tier"]) == tier:
				return {"can": true, "will_merge": true}
	if weapons_data.size() < MAX_WEAPONS:
		return {"can": true, "will_merge": false}
	return {"can": false, "will_merge": false}

func find_merge_partner(slot_idx: int) -> int:
	if slot_idx < 0 or slot_idx >= weapons_data.size():
		return -1
	var wid: String = String(weapons_data[slot_idx]["id"])
	var tier: int = int(weapons_data[slot_idx]["tier"])
	if tier >= 4 or GameData.is_fused_weapon(wid):
		return -1
	for i in range(weapons_data.size()):
		if i != slot_idx and String(weapons_data[i]["id"]) == wid and int(weapons_data[i]["tier"]) == tier:
			return i
	return -1

func merge_slots(slot_a: int, slot_b: int) -> bool:
	if slot_a == slot_b or slot_a < 0 or slot_b < 0:
		return false
	var keep := mini(slot_a, slot_b)
	var drop := maxi(slot_a, slot_b)
	var tier: int = int(weapons_data[keep]["tier"])
	if tier >= 4:
		return false
	weapons_data[keep]["tier"] = tier + 1
	weapons_data.remove_at(drop)
	SaveManager.add_stat("total_merges", 1)
	recompute_stats()
	rebuild_weapons()
	AudioManager.play_sfx("merge")
	AudioManager.vibrate(28)
	emit_signal("stats_changed")
	return true

func fuse_weapons(slot_a: int, slot_b: int, result_id: String) -> bool:
	if slot_a == slot_b or slot_a < 0 or slot_b < 0 or not GameData.WEAPONS.has(result_id):
		return false
	var keep := mini(slot_a, slot_b)
	var drop := maxi(slot_a, slot_b)
	weapons_data[keep] = {"id": result_id, "tier": 5}
	weapons_data.remove_at(drop)
	SaveManager.add_stat("total_fusions", 1)
	recompute_stats()
	rebuild_weapons()
	AudioManager.play_sfx("fusion")
	AudioManager.vibrate(65)
	emit_signal("stats_changed")
	return true

func sell_weapon(slot_idx: int, wave: int) -> int:
	if slot_idx < 0 or slot_idx >= weapons_data.size() or weapons_data.size() <= 1:
		return 0
	var w: Dictionary = weapons_data[slot_idx]
	var gain: int = GameData.get_weapon_sell_price(String(w["id"]), int(w["tier"]), wave)
	weapons_data.remove_at(slot_idx)
	materials += gain
	recompute_stats()
	rebuild_weapons()
	AudioManager.play_sfx("sell")
	emit_signal("stats_changed")
	return gain

func apply_item(item: Dictionary) -> void:
	items_data.append(item)
	apply_stat_dict(item.get("stats", {}))

func apply_stat_dict(stats: Dictionary) -> void:
	for k in stats.keys():
		var sk: String = String(k)
		_base[sk] = float(_base.get(sk, 0.0)) + float(stats[k])
	recompute_stats()
	emit_signal("stats_changed")

func apply_stat(stat_name: String, value: float) -> void:
	_base[stat_name] = float(_base.get(stat_name, 0.0)) + value
	recompute_stats()
	emit_signal("stats_changed")

func add_materials(amount: int) -> void:
	materials += amount
	var xp_mult: float = maxf(0.5, 1.0 + xp_gain_pct / 100.0)
	xp += float(amount) * xp_mult
	while xp >= xp_next:
		xp -= xp_next
		level += 1
		xp_next = roundf(xp_next * 1.34 + 9.0)
		pending_levelups += 1
		AudioManager.play_sfx("level_up")
		AudioManager.vibrate(35)
		emit_signal("leveled_up", level)
	emit_signal("stats_changed")

func heal(amount: float) -> void:
	var old_hp: float = hp
	hp = minf(max_hp, hp + amount)
	var gained: int = int(roundf(hp - old_hp))
	if gained > 0:
		var main: Node = get_tree().current_scene
		if main and main.has_method("spawn_floating_text"):
			main.spawn_floating_text(global_position + Vector2(0, -28), "+%d" % gained, Color("#4ade80"), 17)
	emit_signal("stats_changed")

func take_damage(raw_damage: float) -> void:
	if _invuln_timer > 0.0 or hp <= 0.0:
		return

	var main: Node = get_tree().current_scene
	if randf() * 100.0 < dodge:
		_invuln_timer = 0.25
		SaveManager.add_stat("total_dodges", 1)
		AudioManager.play_sfx("dodge")
		if main and main.has_method("spawn_floating_text"):
			main.spawn_floating_text(global_position + Vector2(0, -28), Loc.tr_key("dodge_popup"), Color("#38bdf8"), 16)
		return

	var dmg: float = raw_damage
	if armor >= 0.0:
		dmg = raw_damage * (1.0 - (armor / (armor + 15.0)))
	else:
		dmg = raw_damage * (1.0 + (absf(armor) / (absf(armor) + 15.0)) * 0.65)
	dmg = maxf(1.0, roundf(dmg))
	hp = maxf(0.0, hp - dmg)
	_invuln_timer = 0.45

	AudioManager.play_sfx("hurt")
	AudioManager.vibrate(55)
	if main:
		if main.has_method("spawn_floating_text"):
			main.spawn_floating_text(global_position + Vector2(0, -26), "-%d" % int(dmg), Color("#f43f5e"), 20)
		if main.has_method("add_screen_shake"):
			main.add_screen_shake(8.5)

	emit_signal("stats_changed")
	if hp <= 0.0:
		emit_signal("died")

func tick_player(delta: float, move_input: Vector2, aim_input: Vector2, main: Node) -> void:
	if _invuln_timer > 0.0:
		_invuln_timer -= delta

	if hp_regen > 0.0 and hp < max_hp and hp > 0.0:
		_regen_accum += (hp_regen * 0.45) * delta
		if _regen_accum >= 1.0:
			var whole: float = floorf(_regen_accum)
			_regen_accum -= whole
			hp = minf(max_hp, hp + whole)
			emit_signal("stats_changed")

	velocity = move_input * speed
	global_position += velocity * delta # БЕСКОНЕЧНАЯ КАРТА — без ограничений!

	if velocity.length() > 10.0:
		_walk_phase += delta * 15.0
		if absf(velocity.x) > 5.0:
			_facing = signf(velocity.x)
	else:
		_walk_phase = lerpf(_walk_phase, 0.0, delta * 10.0)

	_last_aim = aim_input
	for wn in weapon_nodes:
		if is_instance_valid(wn):
			wn.tick(delta, self, main, aim_input)

	queue_redraw()

func get_stat_value(key: String) -> float:
	match key:
		"max_hp": return max_hp
		"hp_regen": return hp_regen
		"life_steal": return life_steal
		"melee_dmg": return melee_dmg
		"ranged_dmg": return ranged_dmg
		"elemental_dmg": return elemental_dmg
		"damage_pct": return damage_pct
		"attack_speed_pct": return attack_speed_pct
		"crit_chance": return crit_chance
		"range_stat": return range_stat
		"armor": return armor
		"dodge": return dodge
		"speed": return speed
		"luck": return luck
		"harvesting": return harvesting
		"pickup_range": return pickup_range
		"engineering": return engineering
		"explosion_size_pct": return explosion_size_pct
		"xp_gain_pct": return xp_gain_pct
	return 0.0

func to_dict() -> Dictionary:
	return {
		"char_id": char_id, "base": _base.duplicate(true),
		"level": level, "xp": xp, "xp_next": xp_next,
		"materials": materials, "pending_levelups": pending_levelups,
		"weapons_data": weapons_data.duplicate(true),
		"items_data": items_data.duplicate(true),
	}

func from_dict(snap: Dictionary) -> void:
	char_id = String(snap.get("char_id", "well_rounded"))
	var ccfg := GameData.get_character(char_id)
	body_color = ccfg.get("body_color", Color("#e2b879"))
	hat_type = String(ccfg.get("hat", "bandana"))
	_base = _default_base()
	var saved_base: Dictionary = snap.get("base", {})
	for k in saved_base.keys():
		_base[k] = float(saved_base[k])
	level = int(snap.get("level", 1))
	xp = float(snap.get("xp", 0.0))
	xp_next = float(snap.get("xp_next", 16.0))
	materials = int(snap.get("materials", 0))
	pending_levelups = int(snap.get("pending_levelups", 0))
	weapons_data.clear()
	for w in snap.get("weapons_data", []):
		weapons_data.append({"id": String(w["id"]), "tier": int(w["tier"])})
	if weapons_data.is_empty():
		weapons_data.append({"id": "pistol", "tier": 1})
	items_data.clear()
	for it in snap.get("items_data", []):
		items_data.append(it)
	recompute_stats()
	hp = max_hp
	rebuild_weapons()
	emit_signal("stats_changed")

static func draw_potato_avatar(canvas: CanvasItem, center: Vector2, scale_f: float, col: Color, hat: String, facing: float = 1.0, squash: float = 0.0, walk_bob: float = 0.0) -> void:
	canvas.draw_set_transform(center + Vector2(0, -absf(squash) * 0.6 * scale_f), squash * 0.03, Vector2(scale_f * (1.0 + squash * 0.02), scale_f * (1.0 - squash * 0.02)))
	# Анимированные ботинки
	var f1: float = sin(walk_bob) * 5.0
	var f2: float = sin(walk_bob + PI) * 5.0
	canvas.draw_circle(Vector2(-8, 17 + f1), 5.5, Color("#451a03"))
	canvas.draw_circle(Vector2(8, 17 + f2), 5.5, Color("#451a03"))
	# Тело картошки с мягким бликом и пятнышками
	canvas.draw_circle(Vector2(0, -4), 17.5, col)
	canvas.draw_circle(Vector2(0, 4), 18.5, col)
	canvas.draw_circle(Vector2(-5, -7), 9.0, col.lightened(0.20))
	canvas.draw_circle(Vector2(9, 8), 3.0, col.darkened(0.18))
	canvas.draw_circle(Vector2(-10, 7), 2.5, col.darkened(0.18))
	canvas.draw_arc(Vector2(0, 0), 19.2, 0.0, TAU, 24, Color("#2c1d11"), 2.8)

	match hat:
		"bandana":
			canvas.draw_rect(Rect2(-17, -14, 34, 6.5), Color("#dc2626"))
		"headband_blue":
			canvas.draw_rect(Rect2(-17, -14, 34, 6.5), Color("#2563eb"))
		"mohawk":
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(-6, -18), Vector2(-2, -33), Vector2(4, -22), Vector2(8, -31), Vector2(10, -16)]), Color("#ef4444"))
		"cap":
			canvas.draw_arc(Vector2(0, -11), 17.0, PI, TAU, 16, Color("#15803d"), 8.0)
			canvas.draw_rect(Rect2(2 * facing - (12 if facing < 0 else 0), -13, 18, 4), Color("#14532d"))
		"clover":
			canvas.draw_circle(Vector2(0, -24), 5.0, Color("#22c55e"))
			canvas.draw_circle(Vector2(-6, -20), 4.5, Color("#22c55e"))
			canvas.draw_circle(Vector2(6, -20), 4.5, Color("#22c55e"))
		"wizard":
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(-19, -12), Vector2(0, -37), Vector2(19, -12)]), Color("#6d28d9"))
			canvas.draw_rect(Rect2(-21, -14, 42, 4), Color("#4c1d95"))
		"helmet":
			canvas.draw_arc(Vector2(0, -8), 18.0, PI, TAU, 18, Color("#64748b"), 7.0)
			canvas.draw_rect(Rect2(-2, -24, 4, 14), Color("#94a3b8"))
		"horns":
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(-12, -16), Vector2(-18, -30), Vector2(-5, -19)]), Color("#991b1b"))
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(12, -16), Vector2(18, -30), Vector2(5, -19)]), Color("#991b1b"))
		"goggles":
			canvas.draw_rect(Rect2(-18, -15, 36, 7), Color("#334155"))
			canvas.draw_circle(Vector2(-7, -11.5), 5.0, Color("#38bdf8"))
			canvas.draw_circle(Vector2(7, -11.5), 5.0, Color("#38bdf8"))
		"visor":
			canvas.draw_rect(Rect2(-16, -9, 32, 6), Color("#0ea5e9"))

	var ex: float = 5.0 * facing
	canvas.draw_circle(Vector2(ex - 4.5, -2.5), 3.1, Color("#111827"))
	canvas.draw_circle(Vector2(ex + 5.0, -2.5), 3.1, Color("#111827"))
	canvas.draw_circle(Vector2(ex - 3.6, -3.6), 1.1, Color.WHITE)
	canvas.draw_circle(Vector2(ex + 5.9, -3.6), 1.1, Color.WHITE)
	canvas.draw_arc(Vector2(ex + 0.5, 5.0), 4.8, 0.2, PI - 0.2, 10, Color("#111827"), 2.1)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw() -> void:
	if _last_aim.length() > 0.20:
		var end_p := _last_aim.normalized() * 155.0
		draw_line(Vector2.ZERO, end_p, Color(0.98, 0.45, 0.45, 0.45), 2.6)
		draw_circle(end_p, 5.0, Color(0.98, 0.45, 0.45, 0.72))

	draw_circle(Vector2(0, 19), 18.0, Color(0, 0, 0, 0.36))
	var squash: float = sin(_walk_phase) * 2.2
	var flash: bool = _invuln_timer > 0.0 and int(_invuln_timer * 20.0) % 2 == 0
	var col: Color = Color.WHITE if flash else body_color
	draw_potato_avatar(self, Vector2.ZERO, 1.0, col, hat_type, _facing, squash, _walk_phase)
