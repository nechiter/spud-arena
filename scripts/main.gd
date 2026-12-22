extends Node2D
## Главный контроллер Spud Arena: волны, спавн врагов, камера, мобильный HUD, прокачка и магазин в стиле Brotato.

enum Phase { PLAYING, LEVEL_UP, SHOP, PAUSED, GAME_OVER, VICTORY }

const MAX_WAVES: int = 10
const ARENA_RECT: Rect2 = Rect2(-540.0, -540.0, 1080.0, 1080.0)

var phase: Phase = Phase.PLAYING
var wave: int = 1
var wave_timer: float = 22.0
var _spawn_timer: float = 0.0
var _shake: float = 0.0
var _kills: int = 0
var _reroll_cost: int = 2
var _shop_offers: Array[Dictionary] = [] # [{kind: "weapon"|"item", data: {}, locked: bool, bought: bool}]

# Игровые слои
var arena_floor: ArenaFloor
var pickups_layer: Node2D
var enemies_layer: Node2D
var projectiles_layer: Node2D
var fx_layer: Node2D
var player: Player
var camera: Camera2D

# UI
var ui_layer: CanvasLayer
var joystick: VirtualJoystick
var hud_root: Control
var hp_bar: ProgressBar
var hp_label: Label
var xp_bar: ProgressBar
var lv_label: Label
var wave_label: Label
var timer_label: Label
var mat_label: Label
var weapons_hud_label: Label

var overlay_panel: PanelContainer
var overlay_vbox: VBoxContainer

func _ready() -> void:
	randomize()
	_build_world()
	_build_ui()
	_start_new_run()

func _build_world() -> void:
	arena_floor = ArenaFloor.new()
	arena_floor.arena_rect = ARENA_RECT
	add_child(arena_floor)

	pickups_layer = Node2D.new()
	add_child(pickups_layer)

	enemies_layer = Node2D.new()
	add_child(enemies_layer)

	player = Player.new()
	add_child(player)
	player.stats_changed.connect(_update_hud)
	player.died.connect(_on_player_died)

	projectiles_layer = Node2D.new()
	add_child(projectiles_layer)

	fx_layer = Node2D.new()
	add_child(fx_layer)

	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 9.0
	player.add_child(camera)
	camera.make_current()

func _make_box_style(bg: Color, border: Color = Color(1, 1, 1, 0.14), radius: int = 14) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb

func _style_button(btn: Button, bg: Color, border: Color = Color(1, 1, 1, 0.2), font_size: int = 20) -> void:
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_stylebox_override("normal", _make_box_style(bg, border, 12))
	btn.add_theme_stylebox_override("hover", _make_box_style(bg.lightened(0.08), border.lightened(0.2), 12))
	btn.add_theme_stylebox_override("pressed", _make_box_style(bg.darkened(0.1), border, 12))
	btn.add_theme_stylebox_override("disabled", _make_box_style(Color(0.15, 0.17, 0.22, 0.6), Color(1, 1, 1, 0.08), 12))

func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)

	# Сенсорный джойстик на весь экран под HUD
	joystick = VirtualJoystick.new()
	joystick.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(joystick)

	# Верхний мобильный HUD
	hud_root = Control.new()
	hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(hud_root)

	var top_margin := MarginContainer.new()
	top_margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_margin.add_theme_constant_override("margin_left", 16)
	top_margin.add_theme_constant_override("margin_right", 16)
	top_margin.add_theme_constant_override("margin_top", 24)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(top_margin)

	var top_vbox := VBoxContainer.new()
	top_vbox.add_theme_constant_override("separation", 8)
	top_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_margin.add_child(top_vbox)

	# Строка 1: Волна, Таймер, Кнопка паузы
	var row1 := HBoxContainer.new()
	row1.alignment = BoxContainer.ALIGNMENT_CENTER
	row1.add_theme_constant_override("separation", 12)
	top_vbox.add_child(row1)

	wave_label = Label.new()
	wave_label.add_theme_font_size_override("font_size", 22)
	wave_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_child(wave_label)

	timer_label = Label.new()
	timer_label.add_theme_font_size_override("font_size", 32)
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_label.add_theme_color_override("font_color", Color("#fde047"))
	timer_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_child(timer_label)

	var pause_btn := Button.new()
	pause_btn.text = "II"
	pause_btn.custom_minimum_size = Vector2(56, 48)
	_style_button(pause_btn, Color("#1e293b"), Color("#475569"), 20)
	pause_btn.pressed.connect(_toggle_pause)
	row1.add_child(pause_btn)

	# Строка 2: Полоса здоровья + материалы
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	row2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_vbox.add_child(row2)

	var hp_wrap := Control.new()
	hp_wrap.custom_minimum_size = Vector2(0, 30)
	hp_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row2.add_child(hp_wrap)

	hp_bar = ProgressBar.new()
	hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_bar.show_percentage = false
	var hp_bg := StyleBoxFlat.new()
	hp_bg.bg_color = Color("#1f2433")
	hp_bg.set_corner_radius_all(8)
	var hp_fill := StyleBoxFlat.new()
	hp_fill.bg_color = Color("#ef4444")
	hp_fill.set_corner_radius_all(8)
	hp_bar.add_theme_stylebox_override("background", hp_bg)
	hp_bar.add_theme_stylebox_override("fill", hp_fill)
	hp_wrap.add_child(hp_bar)

	hp_label = Label.new()
	hp_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_label.add_theme_font_size_override("font_size", 17)
	hp_wrap.add_child(hp_label)

	mat_label = Label.new()
	mat_label.add_theme_font_size_override("font_size", 22)
	mat_label.add_theme_color_override("font_color", Color("#4ade80"))
	row2.add_child(mat_label)

	# Строка 3: XP + Уровень + слоты оружия
	var row3 := HBoxContainer.new()
	row3.add_theme_constant_override("separation", 10)
	row3.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_vbox.add_child(row3)

	lv_label = Label.new()
	lv_label.add_theme_font_size_override("font_size", 17)
	lv_label.add_theme_color_override("font_color", Color("#38bdf8"))
	row3.add_child(lv_label)

	xp_bar = ProgressBar.new()
	xp_bar.custom_minimum_size = Vector2(0, 14)
	xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	xp_bar.show_percentage = false
	var xp_fill := StyleBoxFlat.new()
	xp_fill.bg_color = Color("#38bdf8")
	xp_fill.set_corner_radius_all(6)
	xp_bar.add_theme_stylebox_override("background", hp_bg)
	xp_bar.add_theme_stylebox_override("fill", xp_fill)
	row3.add_child(xp_bar)

	weapons_hud_label = Label.new()
	weapons_hud_label.add_theme_font_size_override("font_size", 16)
	weapons_hud_label.add_theme_color_override("font_color", Color("#cbd5e1"))
	row3.add_child(weapons_hud_label)

	# Модальный оверлей (Прокачка, Магазин, Пауза, Конец игры)
	overlay_panel = PanelContainer.new()
	overlay_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.06, 0.07, 0.10, 0.94), Color.TRANSPARENT, 0))
	overlay_panel.visible = false
	ui_layer.add_child(overlay_panel)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	overlay_panel.add_child(scroll)

	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 20)
	pad.add_theme_constant_override("margin_right", 20)
	pad.add_theme_constant_override("margin_top", 28)
	pad.add_theme_constant_override("margin_bottom", 28)
	scroll.add_child(pad)

	overlay_vbox = VBoxContainer.new()
	overlay_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overlay_vbox.add_theme_constant_override("separation", 14)
	pad.add_child(overlay_vbox)

func _start_new_run() -> void:
	_clear_entities()
	wave = 1
	_kills = 0
	_shop_offers.clear()
	player.reset_for_new_run()
	_start_wave(1)

func _clear_entities() -> void:
	for layer in [enemies_layer, projectiles_layer, pickups_layer, fx_layer]:
		for c in layer.get_children():
			c.queue_free()

func _start_wave(wave_num: int) -> void:
	_clear_entities()
	wave = wave_num
	wave_timer = GameData.get_wave_duration(wave)
	_spawn_timer = 0.6
	player.global_position = Vector2.ZERO
	player.hp = player.max_hp
	phase = Phase.PLAYING
	overlay_panel.visible = false
	joystick.visible = true
	joystick.reset_stick()

	if wave == MAX_WAVES:
		_spawn_enemy("boss")

	_update_hud()

func _physics_process(delta: float) -> void:
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 28.0)
		camera.offset = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake))
	else:
		camera.offset = Vector2.ZERO

	if phase != Phase.PLAYING:
		return

	# Игрок
	var move_vec: Vector2 = joystick.get_move_vector()
	player.tick_player(delta, move_vec, ARENA_RECT, self)

	# Таймер волны
	wave_timer -= delta
	if wave_timer <= 0.0:
		_finish_wave()
		return

	# Спавн врагов
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		var interval: float = maxf(0.35, 1.35 - wave * 0.09)
		_spawn_timer = interval
		var batch: int = 1 + int(wave / 3)
		var pool: Array[String] = GameData.get_wave_pool(wave)
		for _i in range(batch):
			if enemies_layer.get_child_count() < 55:
				_spawn_enemy(pool[randi() % pool.size()])

	# Враги
	for e in enemies_layer.get_children():
		if is_instance_valid(e):
			e.tick_enemy(delta, player, ARENA_RECT, self)

	# Материалы / аптечки
	for pk in pickups_layer.get_children():
		if is_instance_valid(pk):
			pk.tick_pickup(delta, player)

	_update_hud()

func _spawn_enemy(key: String) -> void:
	var pos := Vector2.ZERO
	for _t in range(12):
		pos = Vector2(
			randf_range(ARENA_RECT.position.x + 48.0, ARENA_RECT.end.x - 48.0),
			randf_range(ARENA_RECT.position.y + 48.0, ARENA_RECT.end.y - 48.0)
		)
		if pos.distance_to(player.global_position) > 190.0:
			break
	var e := Enemy.new()
	enemies_layer.add_child(e)
	e.setup(key, pos, wave)

func _finish_wave() -> void:
	# Собираем оставшиеся на земле материалы + бонус Harvesting
	var leftover: int = int(roundf(player.harvesting))
	for pk in pickups_layer.get_children():
		if is_instance_valid(pk) and not pk.is_heal:
			leftover += pk.value
	if leftover > 0:
		player.add_materials(leftover)

	_clear_entities()
	joystick.reset_stick()
	joystick.visible = false

	if wave >= MAX_WAVES:
		phase = Phase.VICTORY
		_show_end_screen(true)
		return

	if player.pending_levelups > 0:
		phase = Phase.LEVEL_UP
		_show_levelup_ui()
	else:
		_open_shop()

# ===== PUBLIC HELPERS FOR ENTITIES =====
func get_arena_rect() -> Rect2:
	return ARENA_RECT

func get_player() -> Node2D:
	return player

func get_enemies() -> Array:
	return enemies_layer.get_children()

func add_screen_shake(amount: float) -> void:
	_shake = maxf(_shake, amount)

func spawn_floating_text(pos: Vector2, text: String, color: Color = Color.WHITE, font_size: int = 18) -> void:
	var ft := FloatingText.new()
	ft.global_position = pos
	fx_layer.add_child(ft)
	ft.setup(text, color, font_size)

func spawn_projectile(
	pos: Vector2, dir: Vector2, spd: float, dmg: float, is_enemy: bool,
	col: Color, pierce: int = 0, knockback: float = 100.0, is_crit: bool = false,
	radius: float = 6.0, lifetime: float = 1.4
) -> void:
	var p := Projectile.new()
	projectiles_layer.add_child(p)
	p.setup(pos, dir, spd, dmg, is_enemy, col, pierce, knockback, is_crit, radius, lifetime)

func on_enemy_killed(enemy: Enemy) -> void:
	_kills += 1
	var pk := Pickup.new()
	pickups_layer.add_child(pk)
	pk.setup(enemy.global_position, enemy.xp_value, false)

	# Шанс выпадения хилки (фрукта)
	if randf() < (0.5 if enemy.is_boss else 0.08):
		var heal_pk := Pickup.new()
		pickups_layer.add_child(heal_pk)
		heal_pk.setup(enemy.global_position + Vector2(randf_range(-16, 16), randf_range(-16, 16)), 6, true)

func _on_player_died() -> void:
	phase = Phase.GAME_OVER
	joystick.reset_stick()
	joystick.visible = false
	_show_end_screen(false)

func _update_hud() -> void:
	wave_label.text = "ВОЛНА %d/%d" % [wave, MAX_WAVES]
	timer_label.text = "%d" % ceili(maxf(0.0, wave_timer))
	hp_bar.max_value = player.max_hp
	hp_bar.value = player.hp
	hp_label.text = "%d / %d" % [ceili(player.hp), int(player.max_hp)]
	mat_label.text = "◆ %d" % player.materials
	lv_label.text = "Ур.%d" % player.level
	xp_bar.max_value = player.xp_next
	xp_bar.value = player.xp
	weapons_hud_label.text = "Оружие %d/6" % player.weapons_data.size()

# ===== OVERLAYS (LEVEL UP, SHOP, PAUSE, END) =====
func _clear_overlay() -> void:
	for c in overlay_vbox.get_children():
		c.queue_free()

func _add_title(txt: String, col: Color = Color.WHITE) -> void:
	var lbl := Label.new()
	lbl.text = txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 30)
	lbl.add_theme_color_override("font_color", col)
	overlay_vbox.add_child(lbl)

func _show_levelup_ui() -> void:
	overlay_panel.visible = true
	_clear_overlay()

	_add_title("ПОВЫШЕНИЕ УРОВНЯ!", Color("#38bdf8"))
	var sub := Label.new()
	sub.text = "Осталось улучшений: %d · Выберите характеристику" % player.pending_levelups
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", Color("#94a3b8"))
	overlay_vbox.add_child(sub)

	var pool: Array[Dictionary] = GameData.LEVEL_UPGRADES.duplicate()
	pool.shuffle()
	var choices := pool.slice(0, 4)

	for upg in choices:
		var btn := Button.new()
		btn.text = "%s\n%s" % [upg["name"], upg["desc"]]
		btn.custom_minimum_size = Vector2(0, 86)
		_style_button(btn, Color("#161b26"), Color("#38bdf8"), 20)
		btn.pressed.connect(func() -> void:
			player.apply_stat(upg["stat"], float(upg["value"]))
			player.pending_levelups -= 1
			if player.pending_levelups > 0:
				_show_levelup_ui()
			else:
				_open_shop()
		)
		overlay_vbox.add_child(btn)

func _open_shop() -> void:
	phase = Phase.SHOP
	_reroll_cost = 2 + wave
	_roll_shop_offers(true)
	_render_shop_ui()

func _roll_shop_offers(keep_locked: bool) -> void:
	var next_offers: Array[Dictionary] = []
	if keep_locked:
		for o in _shop_offers:
			if o["locked"] and not o["bought"]:
				next_offers.append(o)

	var weapon_ids: Array = GameData.WEAPONS.keys()
	while next_offers.size() < 4:
		var is_weapon: bool = randf() < 0.55
		if is_weapon:
			var wid: String = weapon_ids[randi() % weapon_ids.size()]
			var tier: int = 1
			if wave >= 3 and randf() < 0.35:
				tier = 2
			if wave >= 6 and randf() < 0.20:
				tier = 3
			next_offers.append({
				"kind": "weapon",
				"data": GameData.get_weapon_stats(wid, tier),
				"locked": false,
				"bought": false
			})
		else:
			var item: Dictionary = GameData.ITEMS[randi() % GameData.ITEMS.size()].duplicate(true)
			item["price"] = int(roundf(float(item["price"]) * (1.0 + (wave - 1) * 0.12)))
			next_offers.append({
				"kind": "item",
				"data": item,
				"locked": false,
				"bought": false
			})
	_shop_offers = next_offers

func _render_shop_ui() -> void:
	overlay_panel.visible = true
	_clear_overlay()

	_add_title("МАГАЗИН · ВОЛНА %d" % wave, Color("#fde047"))

	# Материалы + краткие статы
	var stat_lbl := Label.new()
	stat_lbl.text = "◆ %d материалов   |   ОЗ %d   Урон %+d%%   Скор.атк %+d%%   Броня %d" % [
		player.materials, int(player.max_hp), int(player.damage_pct), int(player.attack_speed_pct), int(player.armor)
	]
	stat_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stat_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stat_lbl.add_theme_font_size_override("font_size", 17)
	stat_lbl.add_theme_color_override("font_color", Color("#4ade80"))
	overlay_vbox.add_child(stat_lbl)

	# Текущие слоты оружия (6 шт.)
	var w_names: PackedStringArray = []
	for w in player.weapons_data:
		var t_str: String = GameData.TIER_NAMES[clampi(int(w["tier"]) - 1, 0, 3)]
		w_names.append("%s %s" % [GameData.WEAPONS[w["id"]]["name"], t_str])
	var slots_lbl := Label.new()
	slots_lbl.text = "Оружие (%d/6): %s" % [player.weapons_data.size(), ", ".join(w_names)]
	slots_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slots_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	slots_lbl.add_theme_font_size_override("font_size", 16)
	slots_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
	overlay_vbox.add_child(slots_lbl)

	# Карточки товаров (4 шт.)
	for i in range(_shop_offers.size()):
		var offer: Dictionary = _shop_offers[i]
		var card := PanelContainer.new()
		var border_col := Color("#334155")
		if offer["kind"] == "weapon":
			var t_idx: int = clampi(int(offer["data"]["tier"]) - 1, 0, 3)
			border_col = GameData.TIER_COLORS[t_idx]
		elif offer["locked"]:
			border_col = Color("#f59e0b")
		card.add_theme_stylebox_override("panel", _make_box_style(Color("#131722"), border_col, 14))
		overlay_vbox.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)

		var name_lbl := Label.new()
		if offer["kind"] == "weapon":
			var d: Dictionary = offer["data"]
			var t_str: String = GameData.TIER_NAMES[clampi(int(d["tier"]) - 1, 0, 3)]
			name_lbl.text = "%s %s  (Урон %.0f · КД %.2fс)" % [d["name"], t_str, d["damage"], d["cooldown"]]
			name_lbl.add_theme_color_override("font_color", border_col)
		else:
			name_lbl.text = offer["data"]["name"]
			name_lbl.add_theme_color_override("font_color", Color("#f8fafc"))
		name_lbl.add_theme_font_size_override("font_size", 18)
		info.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = offer["data"]["desc"]
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 15)
		desc_lbl.add_theme_color_override("font_color", Color("#94a3b8"))
		info.add_child(desc_lbl)

		var btns := VBoxContainer.new()
		btns.add_theme_constant_override("separation", 6)
		row.add_child(btns)

		var price: int = int(offer["data"]["price"])
		var buy_btn := Button.new()
		buy_btn.custom_minimum_size = Vector2(126, 46)
		if offer["bought"]:
			buy_btn.text = "Куплено"
			buy_btn.disabled = true
		else:
			var can_afford: bool = player.materials >= price
			var can_fit: bool = true
			if offer["kind"] == "weapon":
				can_fit = player.can_buy_weapon(offer["data"]["id"], int(offer["data"]["tier"]))
			buy_btn.text = "◆ %d" % price if can_fit else "Нет мест"
			buy_btn.disabled = (not can_afford) or (not can_fit)
		_style_button(buy_btn, Color("#15803d"), Color("#4ade80"), 18)
		var idx: int = i
		buy_btn.pressed.connect(func() -> void: _buy_offer(idx))
		btns.add_child(buy_btn)

		if not offer["bought"]:
			var lock_btn := Button.new()
			lock_btn.custom_minimum_size = Vector2(126, 36)
			lock_btn.text = "Закреп." if offer["locked"] else "Закрепить"
			_style_button(lock_btn, Color("#334155") if not offer["locked"] else Color("#b45309"), Color("#64748b"), 14)
			lock_btn.pressed.connect(func() -> void:
				_shop_offers[idx]["locked"] = not _shop_offers[idx]["locked"]
				_render_shop_ui()
			)
			btns.add_child(lock_btn)

	# Нижние кнопки магазина: Обновить + В бой
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	overlay_vbox.add_child(footer)

	var reroll_btn := Button.new()
	reroll_btn.text = "Обновить (◆ %d)" % _reroll_cost
	reroll_btn.custom_minimum_size = Vector2(0, 62)
	reroll_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reroll_btn.disabled = player.materials < _reroll_cost
	_style_button(reroll_btn, Color("#1e293b"), Color("#64748b"), 19)
	reroll_btn.pressed.connect(func() -> void:
		if player.materials >= _reroll_cost:
			player.materials -= _reroll_cost
			_reroll_cost += 2
			_roll_shop_offers(true)
			_render_shop_ui()
	)
	footer.add_child(reroll_btn)

	var go_btn := Button.new()
	go_btn.text = "Волна %d →" % (wave + 1)
	go_btn.custom_minimum_size = Vector2(0, 62)
	go_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(go_btn, Color("#d97706"), Color("#fde047"), 22)
	go_btn.pressed.connect(func() -> void: _start_wave(wave + 1))
	footer.add_child(go_btn)

func _buy_offer(index: int) -> void:
	var offer: Dictionary = _shop_offers[index]
	if offer["bought"]:
		return
	var price: int = int(offer["data"]["price"])
	if player.materials < price:
		return

	if offer["kind"] == "weapon":
		if not player.add_or_merge_weapon(offer["data"]["id"], int(offer["data"]["tier"])):
			return
	else:
		player.apply_stat_dict(offer["data"]["stats"])

	player.materials -= price
	offer["bought"] = true
	offer["locked"] = false
	_render_shop_ui()

func _toggle_pause() -> void:
	if phase == Phase.PLAYING:
		phase = Phase.PAUSED
		joystick.reset_stick()
		joystick.visible = false
		overlay_panel.visible = true
		_clear_overlay()
		_add_title("ПАУЗА", Color("#f8fafc"))

		var resume_btn := Button.new()
		resume_btn.text = "Продолжить"
		resume_btn.custom_minimum_size = Vector2(0, 64)
		_style_button(resume_btn, Color("#15803d"), Color("#4ade80"), 22)
		resume_btn.pressed.connect(_toggle_pause)
		overlay_vbox.add_child(resume_btn)

		var restart_btn := Button.new()
		restart_btn.text = "Начать заново"
		restart_btn.custom_minimum_size = Vector2(0, 60)
		_style_button(restart_btn, Color("#991b1b"), Color("#f87171"), 20)
		restart_btn.pressed.connect(_start_new_run)
		overlay_vbox.add_child(restart_btn)
	elif phase == Phase.PAUSED:
		phase = Phase.PLAYING
		overlay_panel.visible = false
		joystick.visible = true

func _show_end_screen(victory: bool) -> void:
	overlay_panel.visible = true
	_clear_overlay()
	_add_title("ПОБЕДА!" if victory else "ПОРАЖЕНИЕ", Color("#fde047") if victory else Color("#f43f5e"))

	var info := Label.new()
	info.text = "Волна: %d / %d\nУровень: %d\nПобеждено врагов: %d\nСобрано материалов: %d" % [
		wave, MAX_WAVES, player.level, _kills, player.materials
	]
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 22)
	overlay_vbox.add_child(info)

	var again_btn := Button.new()
	again_btn.text = "Сыграть ещё раз"
	again_btn.custom_minimum_size = Vector2(0, 68)
	_style_button(again_btn, Color("#d97706"), Color("#fde047"), 22)
	again_btn.pressed.connect(_start_new_run)
	overlay_vbox.add_child(again_btn)
