extends Node2D
## Spud Arena 2.0 — Главный контроллер для Landscape Mobile (Godot 4.3).
## Включает: меню, выбор персонажа/опасности/оружия, 20 волн + бесконечный режим, деревья, турели,
## элитных врагов, боссов, ящики с переработкой, магазин со слиянием и синергиями, настройки, рекорды и достижения.

enum Screen {
	MAIN_MENU,
	CHAR_SELECT,
	WEAPON_SELECT,
	PLAYING,
	LEVEL_UP,
	CRATE_OPEN,
	SHOP,
	PAUSED,
	SETTINGS,
	RECORDS,
	ACHIEVEMENTS,
	VICTORY,
	GAME_OVER,
}

const ARENA_RECT: Rect2 = Rect2(-680.0, -440.0, 1360.0, 880.0)

var screen: Screen = Screen.MAIN_MENU
var _prev_screen: Screen = Screen.MAIN_MENU

# Параметры текущего забега
var selected_char_id: String = "well_rounded"
var selected_danger: int = 0
var selected_weapon_id: String = "pistol"
var wave: int = 1
var endless_mode: bool = false
var wave_timer: float = 20.0
var _spawn_timer: float = 0.0
var _elite_spawned_count: int = 0
var _elite_target_wave: int = -1
var _elite_target_wave_2: int = -1
var _kills: int = 0
var _run_mats_collected: int = 0
var _shake: float = 0.0
var _pending_crates: Array[bool] = [] # true = legendary, false = normal
var _current_crate_item: Dictionary = {}
var _current_crate_leg: bool = false
var _reroll_cost: int = 2
var _lvl_reroll_cost: int = 4
var _shop_offers: Array[Dictionary] = []
var _shop_tab: String = "primary"
var _inspect_slot: int = -1
var _toast_text: String = ""
var _toast_timer: float = 0.0
var _confirm_exit: bool = false
var _confirm_reset: bool = false
var _last_unlocks: Array[String] = []
var _hud_tick_accum: float = 0.0

# Слои мира
var arena_floor: ArenaFloor
var trees_layer: Node2D
var turrets_layer: Node2D
var pickups_layer: Node2D
var enemies_layer: Node2D
var projectiles_layer: Node2D
var fx_layer: Node2D
var player: Player
var camera: Camera2D

# UI узлы
var ui_layer: CanvasLayer
var controls: DualControls
var hud_margin: MarginContainer
var hp_bar: ProgressBar
var hp_label: Label
var xp_bar: ProgressBar
var lv_label: Label
var mat_label: Label
var crate_label: Label
var wave_label: Label
var timer_label: Label
var boss_bar_wrap: VBoxContainer
var boss_bar: ProgressBar
var boss_name_label: Label
var mute_btn: Button
var pause_btn: Button

var modal_backdrop: ColorRect
var modal_safe: MarginContainer
var modal_root: VBoxContainer
var toast_label: Label

func _ready() -> void:
	randomize()
	get_tree().set_quit_on_go_back(false)
	Loc.language_changed.connect(_on_language_changed)
	get_viewport().size_changed.connect(_refresh_safe_areas)
	_build_world()
	_build_ui()
	_refresh_safe_areas()
	_show_main_menu()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_back_button()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if screen == Screen.PLAYING:
			_save_current_run("wave_start")
			_open_pause()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_refresh_safe_areas()

func _handle_back_button() -> void:
	if _confirm_exit:
		_confirm_exit = false
		_show_main_menu()
		return
	if _confirm_reset:
		_confirm_reset = false
		_show_settings()
		return
	if _inspect_slot != -1:
		_inspect_slot = -1
		_render_shop()
		return
	match screen:
		Screen.PLAYING:
			_open_pause()
		Screen.PAUSED:
			_resume_playing()
		Screen.CHAR_SELECT:
			_show_main_menu()
		Screen.WEAPON_SELECT:
			_show_char_select()
		Screen.SETTINGS:
			if _prev_screen == Screen.PAUSED:
				_open_pause()
			else:
				_show_main_menu()
		Screen.RECORDS, Screen.ACHIEVEMENTS:
			_show_main_menu()
		Screen.MAIN_MENU:
			_confirm_exit = true
			_show_main_menu()

func _on_language_changed(_new_lang: String) -> void:
	match screen:
		Screen.MAIN_MENU: _show_main_menu()
		Screen.CHAR_SELECT: _show_char_select()
		Screen.WEAPON_SELECT: _show_weapon_select()
		Screen.SHOP: _render_shop()
		Screen.LEVEL_UP: _show_level_up()
		Screen.CRATE_OPEN: _render_crate_modal()
		Screen.PAUSED: _open_pause()
		Screen.SETTINGS: _show_settings()
		Screen.RECORDS: _show_records()
		Screen.ACHIEVEMENTS: _show_achievements()
		Screen.VICTORY: _show_end_screen(true)
		Screen.GAME_OVER: _show_end_screen(false)
		Screen.PLAYING: _update_hud()

# ===== ПОСТРОЕНИЕ МИРА И UI =====
func _build_world() -> void:
	arena_floor = ArenaFloor.new()
	arena_floor.arena_rect = ARENA_RECT
	arena_floor.generate_decor()
	add_child(arena_floor)

	trees_layer = Node2D.new()
	add_child(trees_layer)

	turrets_layer = Node2D.new()
	add_child(turrets_layer)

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

func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)

	controls = DualControls.new()
	controls.set_anchors_preset(Control.PRESET_FULL_RECT)
	controls.visible = false
	ui_layer.add_child(controls)

	# Игровой HUD (с safe-area отступами)
	hud_margin = MarginContainer.new()
	hud_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_margin.visible = false
	ui_layer.add_child(hud_margin)

	var hud_v := VBoxContainer.new()
	hud_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_v.add_theme_constant_override("separation", 6)
	hud_margin.add_child(hud_v)

	var top_bar := HBoxContainer.new()
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_theme_constant_override("separation", 12)
	hud_v.add_child(top_bar)

	# Слева: HP, XP, материалы, ящики
	var left_box := VBoxContainer.new()
	left_box.custom_minimum_size = Vector2(280, 0)
	left_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_box.add_theme_constant_override("separation", 4)
	top_bar.add_child(left_box)

	var hp_wrap := Control.new()
	hp_wrap.custom_minimum_size = Vector2(270, 26)
	hp_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_box.add_child(hp_wrap)

	hp_bar = ProgressBar.new()
	hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_bar.show_percentage = false
	hp_bar.add_theme_stylebox_override("background", UITheme.make_box(Color("#1b202d"), Color("#334155"), 8, 0, 0))
	hp_bar.add_theme_stylebox_override("fill", UITheme.make_box(Color("#ef4444"), Color.TRANSPARENT, 8, 0, 0))
	hp_wrap.add_child(hp_bar)

	hp_label = Label.new()
	hp_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_label.add_theme_font_size_override("font_size", 15)
	hp_wrap.add_child(hp_label)

	var xp_row := HBoxContainer.new()
	xp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_row.add_theme_constant_override("separation", 8)
	left_box.add_child(xp_row)

	lv_label = Label.new()
	lv_label.add_theme_font_size_override("font_size", 15)
	lv_label.add_theme_color_override("font_color", Color("#38bdf8"))
	xp_row.add_child(lv_label)

	xp_bar = ProgressBar.new()
	xp_bar.custom_minimum_size = Vector2(130, 12)
	xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	xp_bar.show_percentage = false
	xp_bar.add_theme_stylebox_override("background", UITheme.make_box(Color("#1b202d"), Color("#334155"), 6, 0, 0))
	xp_bar.add_theme_stylebox_override("fill", UITheme.make_box(Color("#38bdf8"), Color.TRANSPARENT, 6, 0, 0))
	xp_row.add_child(xp_bar)

	var res_row := HBoxContainer.new()
	res_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	res_row.add_theme_constant_override("separation", 14)
	left_box.add_child(res_row)

	mat_label = Label.new()
	mat_label.add_theme_font_size_override("font_size", 19)
	mat_label.add_theme_color_override("font_color", Color("#4ade80"))
	res_row.add_child(mat_label)

	crate_label = Label.new()
	crate_label.add_theme_font_size_override("font_size", 17)
	crate_label.add_theme_color_override("font_color", Color("#fbbf24"))
	res_row.add_child(crate_label)

	# Центр: Волна и Таймер
	var center_box := VBoxContainer.new()
	center_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_box.alignment = BoxContainer.ALIGNMENT_CENTER
	center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(center_box)

	wave_label = Label.new()
	wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wave_label.add_theme_font_size_override("font_size", 18)
	center_box.add_child(wave_label)

	timer_label = Label.new()
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_label.add_theme_font_size_override("font_size", 32)
	timer_label.add_theme_color_override("font_color", Color("#fde047"))
	center_box.add_child(timer_label)

	# Справа: Звук и Пауза
	var right_box := HBoxContainer.new()
	right_box.add_theme_constant_override("separation", 8)
	right_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top_bar.add_child(right_box)

	mute_btn = Button.new()
	mute_btn.custom_minimum_size = Vector2(54, 48)
	mute_btn.pressed.connect(_quick_toggle_mute)
	right_box.add_child(mute_btn)

	pause_btn = Button.new()
	pause_btn.text = "II"
	pause_btn.custom_minimum_size = Vector2(58, 48)
	UITheme.style_btn(pause_btn, Color("#1e293b"), Color("#475569"), 20)
	pause_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_open_pause()
	)
	right_box.add_child(pause_btn)

	# Полоска HP босса / элиты (по центру снизу)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_v.add_child(spacer)

	boss_bar_wrap = VBoxContainer.new()
	boss_bar_wrap.visible = false
	boss_bar_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_bar_wrap.add_theme_constant_override("separation", 2)
	hud_v.add_child(boss_bar_wrap)

	boss_name_label = Label.new()
	boss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_name_label.add_theme_font_size_override("font_size", 15)
	boss_name_label.add_theme_color_override("font_color", Color("#fca5a5"))
	boss_bar_wrap.add_child(boss_name_label)

	var boss_center := CenterContainer.new()
	boss_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_bar_wrap.add_child(boss_center)

	boss_bar = ProgressBar.new()
	boss_bar.custom_minimum_size = Vector2(420, 18)
	boss_bar.show_percentage = false
	boss_bar.add_theme_stylebox_override("background", UITheme.make_box(Color("#1b202d"), Color("#7f1d1d"), 8, 0, 0))
	boss_bar.add_theme_stylebox_override("fill", UITheme.make_box(Color("#ef4444"), Color.TRANSPARENT, 8, 0, 0))
	boss_center.add_child(boss_bar)

	# Полноэкранный контейнер меню и модальных окон
	modal_backdrop = ColorRect.new()
	modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_backdrop.color = Color(0.05, 0.06, 0.10, 0.94)
	ui_layer.add_child(modal_backdrop)

	modal_safe = MarginContainer.new()
	modal_safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_backdrop.add_child(modal_safe)

	modal_root = VBoxContainer.new()
	modal_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	modal_root.add_theme_constant_override("separation", 10)
	modal_safe.add_child(modal_root)

	# Всплывающее уведомление (достижение / открытие персонажа)
	toast_label = Label.new()
	toast_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	toast_label.offset_top = 18
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_size_override("font_size", 18)
	toast_label.add_theme_color_override("font_color", Color("#fde047"))
	toast_label.visible = false
	ui_layer.add_child(toast_label)

func _refresh_safe_areas() -> void:
	if hud_margin:
		UITheme.apply_safe_area(hud_margin, get_viewport(), 8, 6)
	if modal_safe:
		UITheme.apply_safe_area(modal_safe, get_viewport(), 14, 8)
	if controls:
		controls.queue_redraw()

func _clear_modal() -> void:
	for c in modal_root.get_children():
		c.queue_free()

func _show_modal_mode() -> void:
	controls.reset_all()
	controls.visible = false
	hud_margin.visible = false
	modal_backdrop.visible = true
	DisplayServer.screen_set_keep_on(false)

func _show_playing_mode() -> void:
	modal_backdrop.visible = false
	hud_margin.visible = true
	controls.visible = true
	controls.reset_all()
	DisplayServer.screen_set_keep_on(true)
	_update_mute_btn()
	_update_hud()

func _update_mute_btn() -> void:
	var muted: bool = float(SaveManager.get_setting("sfx_volume", 0.75)) <= 0.01 and float(SaveManager.get_setting("music_volume", 0.35)) <= 0.01
	mute_btn.text = "✕♪" if muted else "♪"
	UITheme.style_btn(mute_btn, Color("#1e293b") if not muted else Color("#7f1d1d"), Color("#475569"), 20)

func _quick_toggle_mute() -> void:
	var muted: bool = float(SaveManager.get_setting("sfx_volume", 0.75)) <= 0.01
	SaveManager.set_setting("sfx_volume", 0.75 if muted else 0.0)
	SaveManager.set_setting("music_volume", 0.35 if muted else 0.0)
	AudioManager.update_volumes()
	_update_mute_btn()

func _show_toast(msg: String) -> void:
	_toast_text = msg
	_toast_timer = 3.2
	toast_label.text = msg
	toast_label.visible = true

# ===== ЗАПУСК И ИГРОВОЙ ЦИКЛ =====
func _clear_entities() -> void:
	for layer in [trees_layer, turrets_layer, enemies_layer, projectiles_layer, pickups_layer, fx_layer]:
		for c in layer.get_children():
			c.queue_free()

func _start_new_run() -> void:
	SaveManager.clear_saved_run()
	SaveManager.add_stat("runs", 1)
	wave = 1
	endless_mode = false
	_kills = 0
	_run_mats_collected = 0
	_pending_crates.clear()
	_shop_offers.clear()
	_last_unlocks.clear()
	_elite_spawned_count = 0

	var dcfg: Dictionary = GameData.DANGER_LEVELS[clampi(selected_danger, 0, 5)]
	var ec: int = int(dcfg.get("elites", 0))
	_elite_target_wave = randi_range(11, 14) if ec >= 1 else -1
	_elite_target_wave_2 = randi_range(15, 18) if ec >= 2 else -1

	player.init_new_run(selected_char_id, selected_weapon_id)
	_start_wave(1)

func _continue_saved_run() -> void:
	var snap: Dictionary = SaveManager.get_saved_run()
	if snap.is_empty():
		return
	selected_char_id = String(snap.get("char_id", "well_rounded"))
	selected_danger = int(snap.get("danger", 0))
	wave = int(snap.get("wave", 1))
	endless_mode = bool(snap.get("endless_mode", false))
	_kills = int(snap.get("kills", 0))
	_run_mats_collected = int(snap.get("run_mats", 0))
	_elite_spawned_count = int(snap.get("elite_spawned", 0))
	_elite_target_wave = int(snap.get("elite_w1", -1))
	_elite_target_wave_2 = int(snap.get("elite_w2", -1))
	_shop_offers.clear()
	for o in snap.get("shop_offers", []):
		_shop_offers.append(o)
	_reroll_cost = int(snap.get("reroll_cost", 2 + wave))
	_pending_crates.clear()
	player.from_dict(snap.get("player", {}))

	if String(snap.get("resume_phase", "wave_start")) == "shop" and not _shop_offers.is_empty():
		screen = Screen.SHOP
		_render_shop()
	else:
		_start_wave(wave)

func _save_current_run(resume_phase: String) -> void:
	SaveManager.save_run({
		"char_id": selected_char_id,
		"danger": selected_danger,
		"wave": wave,
		"endless_mode": endless_mode,
		"kills": _kills,
		"run_mats": _run_mats_collected,
		"elite_spawned": _elite_spawned_count,
		"elite_w1": _elite_target_wave,
		"elite_w2": _elite_target_wave_2,
		"shop_offers": _shop_offers,
		"reroll_cost": _reroll_cost,
		"resume_phase": resume_phase,
		"player": player.to_dict(),
	})

func _start_wave(wave_num: int) -> void:
	_clear_entities()
	wave = wave_num
	wave_timer = GameData.get_wave_duration(wave)
	_spawn_timer = 0.55
	_pending_crates.clear()
	player.global_position = Vector2.ZERO
	player.hp = player.max_hp

	# Спавн разрушаемых деревьев (3–6 шт.)
	var tree_cnt: int = randi_range(3, 5)
	for _i in range(tree_cnt):
		var tp := _random_arena_pos(165.0)
		var tr := TreeProp.new()
		trees_layer.add_child(tr)
		tr.setup(tp, wave)

	# Спавн турелей (персонаж Инженер + каждый Гаечный ключ)
	var ccfg := GameData.get_character(player.char_id)
	var turret_tiers: Array[int] = []
	for _ft in range(int(ccfg.get("free_turrets", 0))):
		turret_tiers.append(1)
	for w in player.weapons_data:
		if String(w["id"]) == "wrench":
			turret_tiers.append(int(w["tier"]))
	for ti in range(turret_tiers.size()):
		var ang: float = TAU * float(ti) / maxf(1.0, float(turret_tiers.size()))
		var pos := Vector2(cos(ang), sin(ang)) * 115.0
		var tur := Turret.new()
		turrets_layer.add_child(tur)
		tur.setup(pos, turret_tiers[ti])

	# Босс на 20-й волне (и двойной босс на Danger 5!)
	var dcfg: Dictionary = GameData.DANGER_LEVELS[clampi(selected_danger, 0, 5)]
	if wave == GameData.MAX_WAVES:
		_spawn_enemy("boss")
		if bool(dcfg.get("double_boss", false)):
			_spawn_enemy("boss")
		AudioManager.play_sfx("boss_warn")
		AudioManager.vibrate(90)
	elif wave == _elite_target_wave or wave == _elite_target_wave_2:
		_spawn_enemy("elite")
		_elite_spawned_count += 1
		AudioManager.play_sfx("boss_warn", 1.15)
		AudioManager.vibrate(60)
	elif endless_mode and wave % 5 == 0:
		_spawn_enemy("boss")
		AudioManager.play_sfx("boss_warn")

	screen = Screen.PLAYING
	_show_playing_mode()
	_save_current_run("wave_start")

func _random_arena_pos(min_dist_player: float = 190.0) -> Vector2:
	var pos := Vector2.ZERO
	for _t in range(14):
		pos = Vector2(
			randf_range(ARENA_RECT.position.x + 56.0, ARENA_RECT.end.x - 56.0),
			randf_range(ARENA_RECT.position.y + 56.0, ARENA_RECT.end.y - 56.0)
		)
		if pos.distance_to(player.global_position) >= min_dist_player:
			return pos
	return pos

func _physics_process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			toast_label.visible = false

	if _shake > 0.0 and bool(SaveManager.get_setting("screen_shake", true)):
		_shake = maxf(0.0, _shake - delta * 28.0)
		camera.offset = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake))
	else:
		camera.offset = Vector2.ZERO

	if screen != Screen.PLAYING:
		return

	var move_vec: Vector2 = controls.get_move_vector()
	var aim_vec: Vector2 = controls.get_aim_vector()
	player.tick_player(delta, move_vec, aim_vec, ARENA_RECT, self)

	# Деревья и турели
	for t in trees_layer.get_children():
		if is_instance_valid(t):
			t.tick_tree(delta)
	for tur in turrets_layer.get_children():
		if is_instance_valid(tur):
			tur.tick_turret(delta, player, self)

	# Таймер волны
	wave_timer -= delta
	if wave_timer <= 0.0:
		_finish_wave()
		return

	# Спавн врагов
	var dcfg: Dictionary = GameData.DANGER_LEVELS[clampi(selected_danger, 0, 5)]
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		var spawn_mult: float = float(dcfg.get("spawn_mult", 1.0))
		var base_iv: float = maxf(0.32, 1.38 - float(wave) * 0.065)
		_spawn_timer = maxf(0.24, base_iv / spawn_mult)
		var batch: int = 1 + int(wave / 4)
		var pool: Array[String] = GameData.get_wave_pool(wave)
		var cap: int = 42 if bool(SaveManager.get_setting("low_fx", false)) else 64
		for _i in range(batch):
			if enemies_layer.get_child_count() < cap:
				_spawn_enemy(pool[randi() % pool.size()])

	# Враги
	for e in enemies_layer.get_children():
		if is_instance_valid(e):
			e.tick_enemy(delta, player, ARENA_RECT, self)

	# Подбираемые предметы
	for pk in pickups_layer.get_children():
		if is_instance_valid(pk):
			pk.tick_pickup(delta, player, self)

	# Обновляем HUD ~15 раз в секунду для экономии батареи
	_hud_tick_accum += delta
	if _hud_tick_accum >= 0.065:
		_hud_tick_accum = 0.0
		_update_hud()

func _spawn_enemy(key: String) -> void:
	var dcfg: Dictionary = GameData.DANGER_LEVELS[clampi(selected_danger, 0, 5)]
	var pos := _random_arena_pos(220.0)
	var e := Enemy.new()
	enemies_layer.add_child(e)
	e.setup(key, pos, wave, dcfg)

func _finish_wave() -> void:
	# Собираем оставшиеся материалы + бонус Урожая (Harvesting)
	var leftover: int = int(roundf(player.harvesting))
	for pk in pickups_layer.get_children():
		if is_instance_valid(pk):
			if pk.kind == "material":
				leftover += pk.value
			elif pk.kind == "crate":
				_pending_crates.append(false)
			elif pk.kind == "legendary_crate":
				_pending_crates.append(true)
	if leftover > 0:
		player.add_materials(leftover)
		SaveManager.add_stat("total_materials", leftover)
		_run_mats_collected += leftover

	_clear_entities()
	AudioManager.play_sfx("wave_clear")
	_check_and_toast_achievements()

	# Проверка победы на волне 20
	if wave == GameData.MAX_WAVES and not endless_mode:
		SaveManager.add_stat("wins", 1)
		SaveManager.record_character_run(selected_char_id, wave, selected_danger, true)
		_last_unlocks = SaveManager.check_achievements()
		SaveManager.clear_saved_run()
		AudioManager.play_sfx("victory")
		AudioManager.vibrate(100)
		screen = Screen.VICTORY
		_show_end_screen(true)
		return

	SaveManager.record_character_run(selected_char_id, wave, selected_danger, false)
	_proceed_after_wave()

func _proceed_after_wave() -> void:
	if player.pending_levelups > 0:
		_lvl_reroll_cost = 2 + wave
		screen = Screen.LEVEL_UP
		_show_level_up()
	elif not _pending_crates.is_empty():
		_open_next_crate()
	else:
		_open_shop()

func _check_and_toast_achievements() -> void:
	var new_achs := SaveManager.check_achievements()
	if not new_achs.is_empty():
		for aid in new_achs:
			for a in GameData.ACHIEVEMENTS:
				if a["id"] == aid:
					_show_toast("🏆 %s" % Loc.tr_dict(a, "name"))
					break

# ===== ПУБЛИЧНЫЕ МЕТОДЫ ДЛЯ СУЩНОСТЕЙ =====
func is_playing() -> bool:
	return screen == Screen.PLAYING

func get_arena_rect() -> Rect2:
	return ARENA_RECT

func get_player() -> Node2D:
	return player

func get_enemies() -> Array:
	return enemies_layer.get_children()

func get_trees() -> Array:
	return trees_layer.get_children()

func add_screen_shake(amount: float) -> void:
	if bool(SaveManager.get_setting("screen_shake", true)):
		_shake = maxf(_shake, amount)

func spawn_floating_text(pos: Vector2, text: String, color: Color = Color.WHITE, font_size: int = 18) -> void:
	if not bool(SaveManager.get_setting("damage_numbers", true)):
		return
	if bool(SaveManager.get_setting("low_fx", false)) and fx_layer.get_child_count() > 14:
		return
	var ft := FloatingText.new()
	ft.global_position = pos
	fx_layer.add_child(ft)
	ft.setup(text, color, font_size)

func spawn_particles(pos: Vector2, col: Color, count: int = 8, spd: float = 160.0, size_f: float = 4.0, ring_max: float = 0.0) -> void:
	if fx_layer.get_child_count() > 28:
		return
	var pb := ParticleBurst.new()
	pb.global_position = pos
	fx_layer.add_child(pb)
	pb.setup(col, count, spd, size_f, ring_max)

func spawn_projectile(
	pos: Vector2, dir: Vector2, spd: float, dmg: float, is_enemy: bool,
	col: Color, pierce: int = 0, knockback: float = 100.0, is_crit: bool = false,
	radius: float = 6.0, lifetime: float = 1.4, burn_dmg: float = 0.0,
	explode_radius: float = 0.0, life_steal_chance: float = 0.0
) -> void:
	if projectiles_layer.get_child_count() > 110:
		return
	var p := Projectile.new()
	projectiles_layer.add_child(p)
	p.setup(pos, dir, spd, dmg, is_enemy, col, pierce, knockback, is_crit, radius, lifetime, burn_dmg, explode_radius, life_steal_chance)

func on_enemy_killed(enemy: Enemy) -> void:
	_kills += 1
	SaveManager.add_stat("total_kills", 1)
	spawn_particles(enemy.global_position, enemy.color, 7, 170.0, 4.5)

	var pk := Pickup.new()
	pickups_layer.add_child(pk)
	pk.setup(enemy.global_position, enemy.xp_value, "material")

	var luck_f: float = clampf(player.luck / 100.0, 0.0, 1.5)
	if enemy.is_boss or enemy.is_elite:
		var lc := Pickup.new()
		pickups_layer.add_child(lc)
		lc.setup(enemy.global_position + Vector2(12, 0), 1, "legendary_crate")
	else:
		var r: float = randf()
		if r < 0.02 + luck_f * 0.035:
			var cp := Pickup.new()
			pickups_layer.add_child(cp)
			cp.setup(enemy.global_position + Vector2(randf_range(-12, 12), randf_range(-12, 12)), 1, "crate")
		elif r < 0.08 + luck_f * 0.07:
			var hp_pk := Pickup.new()
			pickups_layer.add_child(hp_pk)
			hp_pk.setup(enemy.global_position + Vector2(randf_range(-12, 12), randf_range(-12, 12)), 6, "heal")

	# На волне 20 убийство всех боссов мгновенно завершает волну!
	if enemy.is_boss and wave == GameData.MAX_WAVES and not endless_mode:
		call_deferred("_check_boss_clear")

func _check_boss_clear() -> void:
	for e in enemies_layer.get_children():
		if is_instance_valid(e) and e.is_boss and e.hp > 0.0:
			return
	if screen == Screen.PLAYING:
		wave_timer = 0.0

func on_tree_destroyed(tree: TreeProp) -> void:
	SaveManager.add_stat("total_trees", 1)
	spawn_particles(tree.global_position, Color("#4ade80"), 10, 180.0, 5.0)
	var m := Pickup.new()
	pickups_layer.add_child(m)
	m.setup(tree.global_position, 4 + int(wave / 2), "material")

	var luck_f: float = clampf(player.luck / 100.0, 0.0, 1.5)
	if randf() < 0.25 + luck_f * 0.22:
		var cp := Pickup.new()
		pickups_layer.add_child(cp)
		cp.setup(tree.global_position + Vector2(14, 0), 1, "crate")
	else:
		var hp_pk := Pickup.new()
		pickups_layer.add_child(hp_pk)
		hp_pk.setup(tree.global_position + Vector2(-12, 6), 8, "heal")

func on_crate_collected(is_legendary: bool) -> void:
	SaveManager.add_stat("total_crates", 1)
	_pending_crates.append(is_legendary)
	spawn_floating_text(
		player.global_position + Vector2(0, -34),
		Loc.tr_key("legendary_crate_popup" if is_legendary else "crate_popup"),
		Color("#fde047") if is_legendary else Color("#fb923c"),
		20
	)

func _on_player_died() -> void:
	SaveManager.record_character_run(selected_char_id, wave, selected_danger, false)
	_last_unlocks = SaveManager.check_achievements()
	SaveManager.clear_saved_run()
	AudioManager.play_sfx("game_over")
	screen = Screen.GAME_OVER
	_show_end_screen(false)

func _update_hud() -> void:
	wave_label.text = (Loc.tr_key("wave_endless") % wave) if endless_mode else (Loc.tr_key("wave_hud") % [wave, GameData.MAX_WAVES])
	timer_label.text = "%d" % ceili(maxf(0.0, wave_timer))
	hp_bar.max_value = player.max_hp
	hp_bar.value = player.hp
	hp_label.text = "%d / %d" % [ceili(player.hp), int(player.max_hp)]
	xp_bar.max_value = player.xp_next
	xp_bar.value = player.xp
	lv_label.text = Loc.tr_key("lv_hud") % player.level
	mat_label.text = "◆ %d" % player.materials
	crate_label.text = ("▣ %d" % _pending_crates.size()) if not _pending_crates.is_empty() else ""

	# Полоска босса или элиты
	var big: Node2D = null
	for e in enemies_layer.get_children():
		if is_instance_valid(e) and (e.is_boss or e.is_elite) and e.hp > 0.0:
			big = e
			break
	if is_instance_valid(big):
		boss_bar_wrap.visible = true
		boss_name_label.text = Loc.tr_key("boss_title" if big.is_boss else "elite_title")
		boss_bar.max_value = big.max_hp
		boss_bar.value = big.hp
	else:
		boss_bar_wrap.visible = false

# ===== ЭКРАНЫ UI =====
func _make_header(title: String, back_cb: Callable = Callable(), right_widget: Control = null) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	if back_cb.is_valid():
		var b := Button.new()
		b.text = Loc.tr_key("btn_back")
		b.custom_minimum_size = Vector2(120, 44)
		UITheme.style_btn(b, Color("#1e293b"), Color("#475569"), 16)
		b.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click")
			back_cb.call()
		)
		row.add_child(b)
	var lbl := Label.new()
	lbl.text = title
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 26)
	lbl.add_theme_color_override("font_color", Color("#fde047"))
	row.add_child(lbl)
	if right_widget != null:
		row.add_child(right_widget)
	elif back_cb.is_valid():
		var sp := Control.new()
		sp.custom_minimum_size = Vector2(120, 1)
		row.add_child(sp)
	return row

func _show_main_menu() -> void:
	screen = Screen.MAIN_MENU
	_show_modal_mode()
	_clear_modal()

	# Верхняя панель с переключателем языка
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_END
	modal_root.add_child(top)
	var lang_btn := Button.new()
	lang_btn.text = "RU" if Loc.lang == "ru" else "EN"
	lang_btn.custom_minimum_size = Vector2(72, 40)
	UITheme.style_btn(lang_btn, Color("#1e293b"), Color("#64748b"), 16)
	lang_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		SaveManager.set_setting("language", "en" if Loc.lang == "ru" else "ru")
	)
	top.add_child(lang_btn)

	if _confirm_exit:
		var spacer := Control.new()
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		modal_root.add_child(spacer)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.make_box(Color("#131722"), Color("#f59e0b"), 16, 28, 22))
		var center := CenterContainer.new()
		center.add_child(card)
		modal_root.add_child(center)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 14)
		card.add_child(cv)
		var t := Label.new()
		t.text = Loc.tr_key("confirm_exit_title")
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.add_theme_font_size_override("font_size", 26)
		cv.add_child(t)
		var d := Label.new()
		d.text = Loc.tr_key("confirm_exit_desc")
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		d.add_theme_color_override("font_color", Color("#94a3b8"))
		cv.add_child(d)
		var br := HBoxContainer.new()
		br.add_theme_constant_override("separation", 12)
		cv.add_child(br)
		var no_b := Button.new()
		no_b.text = Loc.tr_key("btn_cancel")
		no_b.custom_minimum_size = Vector2(160, 48)
		UITheme.style_btn(no_b, Color("#334155"), Color("#64748b"), 18)
		no_b.pressed.connect(func() -> void:
			_confirm_exit = false
			_show_main_menu()
		)
		br.add_child(no_b)
		var yes_b := Button.new()
		yes_b.text = Loc.tr_key("btn_exit")
		yes_b.custom_minimum_size = Vector2(160, 48)
		UITheme.style_btn(yes_b, Color("#991b1b"), Color("#f87171"), 18)
		yes_b.pressed.connect(func() -> void: get_tree().quit())
		br.add_child(yes_b)
		var sp2 := Control.new()
		sp2.size_flags_vertical = Control.SIZE_EXPAND_FILL
		modal_root.add_child(sp2)
		return

	# Центр меню (горизонтальный 2-колоночный макет под телефон)
	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 36)
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	modal_root.add_child(mid)

	# Левая колонка: аватар и логотип
	var brand := VBoxContainer.new()
	brand.alignment = BoxContainer.ALIGNMENT_CENTER
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand.add_theme_constant_override("separation", 10)
	mid.add_child(brand)

	var pv_wrap := CenterContainer.new()
	brand.add_child(pv_wrap)
	var pv := CharPreview.new()
	var ccfg := GameData.get_character(selected_char_id)
	pv.setup(ccfg["body_color"], String(ccfg["hat"]), false, 2.35)
	pv_wrap.add_child(pv)

	var title := Label.new()
	title.text = Loc.tr_key("game_title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color("#fde047"))
	brand.add_child(title)

	var sub := Label.new()
	sub.text = Loc.tr_key("game_subtitle")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", Color("#94a3b8"))
	brand.add_child(sub)

	# Правая колонка: кнопки
	var btns := VBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.custom_minimum_size = Vector2(360, 0)
	btns.add_theme_constant_override("separation", 12)
	mid.add_child(btns)

	if SaveManager.has_saved_run():
		var sr := SaveManager.get_saved_run()
		var cont_btn := Button.new()
		cont_btn.text = Loc.tr_key("btn_continue") % int(sr.get("wave", 1))
		cont_btn.custom_minimum_size = Vector2(0, 60)
		UITheme.style_btn(cont_btn, Color("#15803d"), Color("#4ade80"), 22)
		cont_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click")
			_continue_saved_run()
		)
		btns.add_child(cont_btn)

	var play_btn := Button.new()
	play_btn.text = Loc.tr_key("btn_play")
	play_btn.custom_minimum_size = Vector2(0, 62)
	UITheme.style_btn(play_btn, Color("#d97706"), Color("#fde047"), 24)
	play_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_show_char_select()
	)
	btns.add_child(play_btn)

	var row_sub := HBoxContainer.new()
	row_sub.add_theme_constant_override("separation", 10)
	btns.add_child(row_sub)

	var rec_btn := Button.new()
	rec_btn.text = Loc.tr_key("btn_records")
	rec_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rec_btn.custom_minimum_size = Vector2(0, 50)
	UITheme.style_btn(rec_btn, Color("#1e293b"), Color("#475569"), 17)
	rec_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_show_records()
	)
	row_sub.add_child(rec_btn)

	var ach_btn := Button.new()
	ach_btn.text = Loc.tr_key("btn_achievements")
	ach_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ach_btn.custom_minimum_size = Vector2(0, 50)
	UITheme.style_btn(ach_btn, Color("#1e293b"), Color("#475569"), 17)
	ach_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_show_achievements()
	)
	row_sub.add_child(ach_btn)

	var set_btn := Button.new()
	set_btn.text = Loc.tr_key("btn_settings")
	set_btn.custom_minimum_size = Vector2(0, 50)
	UITheme.style_btn(set_btn, Color("#1e293b"), Color("#475569"), 18)
	set_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_prev_screen = Screen.MAIN_MENU
		_show_settings()
	)
	btns.add_child(set_btn)

func _show_char_select() -> void:
	screen = Screen.CHAR_SELECT
	_show_modal_mode()
	_clear_modal()
	modal_root.add_child(_make_header(Loc.tr_key("select_character"), _show_main_menu))

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	modal_root.add_child(body)

	# Сетка персонажей (слева, прокрутка)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 5
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)

	for c in GameData.CHARACTERS:
		var cid: String = String(c["id"])
		var unlocked: bool = SaveManager.is_char_unlocked(cid)
		var is_sel: bool = (cid == selected_char_id)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(124, 118)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b_col := Color("#fde047") if is_sel else (Color("#334155") if not unlocked else Color("#475569"))
		var bg_col := Color("#232c42") if is_sel else Color("#121722")
		UITheme.style_btn(btn, bg_col, b_col, 13, 12)
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click")
			if unlocked:
				selected_char_id = cid
				selected_weapon_id = String(c["weapons"][0])
			else:
				_show_toast("🔒 %s" % Loc.tr_dict(c, "unlock"))
			_show_char_select()
		)
		grid.add_child(btn)

		var vb := VBoxContainer.new()
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(vb)

		var cp := CharPreview.new()
		cp.setup(c["body_color"], String(c["hat"]), not unlocked)
		cp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		vb.add_child(cp)

		var nl := Label.new()
		nl.text = ("🔒 " if not unlocked else "") + Loc.tr_dict(c, "name")
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.add_theme_font_size_override("font_size", 14)
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(nl)

	# Правая панель: описание + выбор Опасности 0–5
	var side := PanelContainer.new()
	side.custom_minimum_size = Vector2(360, 0)
	side.add_theme_stylebox_override("panel", UITheme.make_box(Color("#121722"), Color("#334155"), 14, 14, 12))
	body.add_child(side)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 10)
	side.add_child(sv)

	var cur := GameData.get_character(selected_char_id)
	var cname := Label.new()
	cname.text = Loc.tr_dict(cur, "name")
	cname.add_theme_font_size_override("font_size", 24)
	cname.add_theme_color_override("font_color", Color("#fde047"))
	sv.add_child(cname)

	var cdesc := Label.new()
	cdesc.text = Loc.tr_dict(cur, "desc")
	cdesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cdesc.add_theme_font_size_override("font_size", 15)
	cdesc.add_theme_color_override("font_color", Color("#cbd5e1"))
	sv.add_child(cdesc)

	var rec_map: Dictionary = SaveManager.data["char_records"].get(selected_char_id, {})
	if int(rec_map.get("best_wave", 0)) > 0:
		var rl := Label.new()
		var md: int = int(rec_map.get("max_danger", -1))
		rl.text = (Loc.tr_key("cleared_d") % md) if md >= 0 else ("%s: %d" % [Loc.tr_key("btn_records"), int(rec_map["best_wave"])])
		rl.add_theme_font_size_override("font_size", 14)
		rl.add_theme_color_override("font_color", Color("#4ade80"))
		sv.add_child(rl)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sv.add_child(sp)

	var dtitle := Label.new()
	dtitle.text = Loc.tr_key("danger_label") % selected_danger
	dtitle.add_theme_font_size_override("font_size", 18)
	dtitle.add_theme_color_override("font_color", Color("#fb923c"))
	sv.add_child(dtitle)

	var drow := HBoxContainer.new()
	drow.add_theme_constant_override("separation", 6)
	sv.add_child(drow)
	for di in range(6):
		var db := Button.new()
		db.text = "D%d" % di
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		db.custom_minimum_size = Vector2(0, 44)
		UITheme.style_btn(db, Color("#b45309") if selected_danger == di else Color("#1e293b"), Color("#fde047") if selected_danger == di else Color("#475569"), 15)
		db.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click")
			selected_danger = di
			_show_char_select()
		)
		drow.add_child(db)

	var ddesc := Label.new()
	ddesc.text = Loc.tr_dict(GameData.DANGER_LEVELS[selected_danger], "desc")
	ddesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ddesc.add_theme_font_size_override("font_size", 14)
	ddesc.add_theme_color_override("font_color", Color("#94a3b8"))
	sv.add_child(ddesc)

	var next_b := Button.new()
	next_b.text = Loc.tr_key("btn_next")
	next_b.custom_minimum_size = Vector2(0, 54)
	UITheme.style_btn(next_b, Color("#d97706"), Color("#fde047"), 20)
	next_b.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		selected_weapon_id = String(cur["weapons"][0])
		_show_weapon_select()
	)
	sv.add_child(next_b)

func _show_weapon_select() -> void:
	screen = Screen.WEAPON_SELECT
	_show_modal_mode()
	_clear_modal()
	modal_root.add_child(_make_header(Loc.tr_key("select_weapon"), _show_char_select))

	var cur := GameData.get_character(selected_char_id)
	var grid := HBoxContainer.new()
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("separation", 12)
	grid.alignment = BoxContainer.ALIGNMENT_CENTER
	modal_root.add_child(grid)

	for wid_v in cur["weapons"]:
		var wid: String = String(wid_v)
		var ws := GameData.get_weapon_stats(wid, 1)
		var is_sel: bool = (wid == selected_weapon_id)
		var card := Button.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 210)
		UITheme.style_btn(card, Color("#232c42") if is_sel else Color("#121722"), Color("#fde047") if is_sel else Color("#475569"), 16, 14)
		card.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click")
			selected_weapon_id = wid
			_show_weapon_select()
		)
		grid.add_child(card)

		var vb := VBoxContainer.new()
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 8)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(vb)

		var nl := Label.new()
		nl.text = Loc.tr_dict(ws, "name")
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.add_theme_font_size_override("font_size", 22)
		nl.add_theme_color_override("font_color", Color("#fde047") if is_sel else Color.WHITE)
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(nl)

		var cls_names: PackedStringArray = []
		for cl in ws["classes"]:
			cls_names.append(Loc.tr_dict(GameData.WEAPON_CLASSES[cl], "name"))
		var cl_l := Label.new()
		cl_l.text = " · ".join(cls_names)
		cl_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cl_l.add_theme_font_size_override("font_size", 14)
		cl_l.add_theme_color_override("font_color", Color("#38bdf8"))
		cl_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(cl_l)

		var stat_l := Label.new()
		stat_l.text = Loc.tr_key("weapon_info_dmg") % [float(ws["damage"]), float(ws["cooldown"]), float(ws["range"])]
		stat_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stat_l.add_theme_font_size_override("font_size", 14)
		stat_l.add_theme_color_override("font_color", Color("#cbd5e1"))
		stat_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		stat_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(stat_l)

		var dl := Label.new()
		dl.text = Loc.tr_dict(ws, "desc")
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dl.add_theme_font_size_override("font_size", 14)
		dl.add_theme_color_override("font_color", Color("#94a3b8"))
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(dl)

	var go_row := CenterContainer.new()
	modal_root.add_child(go_row)
	var go_btn := Button.new()
	go_btn.text = Loc.tr_key("btn_start_run")
	go_btn.custom_minimum_size = Vector2(360, 62)
	UITheme.style_btn(go_btn, Color("#15803d"), Color("#4ade80"), 24)
	go_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_start_new_run()
	)
	go_row.add_child(go_btn)

# ===== LEVEL UP =====
func _show_level_up() -> void:
	_show_modal_mode()
	_clear_modal()
	modal_root.add_child(_make_header(Loc.tr_key("level_up_title")))

	var sub := Label.new()
	sub.text = "%s   |   ◆ %d" % [Loc.tr_key("level_up_left") % player.pending_levelups, player.materials]
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", Color("#38bdf8"))
	modal_root.add_child(sub)

	var pool: Array[Dictionary] = GameData.LEVEL_UPGRADES.duplicate()
	pool.shuffle()
	var choices := pool.slice(0, 4)

	var grid := HBoxContainer.new()
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("separation", 12)
	modal_root.add_child(grid)

	for upg in choices:
		var tier: int = GameData.roll_tier(wave, player.luck)
		var mult: float = 1.0 + float(tier - 1) * 0.5
		var val: float = snappedf(float(upg["base"]) * mult, 0.1)
		var col: Color = GameData.TIER_COLORS[clampi(tier - 1, 0, 3)]
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 175)
		UITheme.style_btn(btn, Color("#121722"), col, 18, 14)
		var sk: String = String(upg["stat"])
		btn.text = "[%s]\n\n%s\n\n+%s" % [
			GameData.TIER_NAMES[tier - 1],
			Loc.stat_label(sk),
			("%d" % int(roundf(val))) if absf(val - roundf(val)) < 0.05 else ("%.1f" % val)
		]
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("buy")
			AudioManager.vibrate(20)
			player.apply_stat(sk, val)
			player.pending_levelups -= 1
			_proceed_after_wave()
		)
		grid.add_child(btn)

	var ft := CenterContainer.new()
	modal_root.add_child(ft)
	var rr := Button.new()
	rr.text = Loc.tr_key("btn_reroll") % _lvl_reroll_cost
	rr.custom_minimum_size = Vector2(260, 52)
	rr.disabled = player.materials < _lvl_reroll_cost
	UITheme.style_btn(rr, Color("#1e293b"), Color("#64748b"), 18)
	rr.pressed.connect(func() -> void:
		if player.materials >= _lvl_reroll_cost:
			player.materials -= _lvl_reroll_cost
			_lvl_reroll_cost += 2
			AudioManager.play_sfx("reroll")
			_show_level_up()
	)
	ft.add_child(rr)

# ===== ЯЩИКИ (CRATE OPEN / RECYCLE) =====
func _open_next_crate() -> void:
	if _pending_crates.is_empty():
		_open_shop()
		return
	_current_crate_leg = _pending_crates.pop_front()
	var pool: Array[Dictionary] = []
	for it in GameData.ITEMS:
		if _current_crate_leg:
			if int(it["tier"]) >= 4:
				pool.append(it)
		else:
			if int(it["tier"]) <= GameData.roll_tier(wave, player.luck):
				pool.append(it)
	if pool.is_empty():
		pool = GameData.ITEMS
	_current_crate_item = pool[randi() % pool.size()].duplicate(true)
	screen = Screen.CRATE_OPEN
	_render_crate_modal()

func _render_crate_modal() -> void:
	_show_modal_mode()
	_clear_modal()
	var title_key := "leg_crate_title" if _current_crate_leg else "crate_title"
	modal_root.add_child(_make_header(Loc.tr_key(title_key)))

	var sub := Label.new()
	sub.text = Loc.tr_key("crate_left") % _pending_crates.size()
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color("#94a3b8"))
	modal_root.add_child(sub)

	var t_idx: int = clampi(int(_current_crate_item.get("tier", 1)) - 1, 0, 3)
	var bcol: Color = GameData.TIER_COLORS[t_idx]
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	modal_root.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(540, 220)
	card.add_theme_stylebox_override("panel", UITheme.make_box(Color("#121722"), bcol, 16, 24, 20))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var nm := Label.new()
	nm.text = "%s  [Тир %s]" % [Loc.tr_dict(_current_crate_item, "name"), GameData.TIER_NAMES[t_idx]]
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.add_theme_font_size_override("font_size", 26)
	nm.add_theme_color_override("font_color", bcol)
	vb.add_child(nm)

	var st := Label.new()
	st.text = UITheme.format_stats_dict(_current_crate_item.get("stats", {}))
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	st.add_theme_font_size_override("font_size", 19)
	vb.add_child(st)

	var recycle_val: int = maxi(5, int(roundf(float(_current_crate_item.get("price", 20)) * (1.0 + wave * 0.06) * 0.35)))
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 16)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	modal_root.add_child(btn_row)

	var rec_b := Button.new()
	rec_b.text = Loc.tr_key("btn_recycle") % recycle_val
	rec_b.custom_minimum_size = Vector2(260, 58)
	UITheme.style_btn(rec_b, Color("#78350f"), Color("#fbbf24"), 19)
	rec_b.pressed.connect(func() -> void:
		player.materials += recycle_val
		AudioManager.play_sfx("sell")
		_open_next_crate()
	)
	btn_row.add_child(rec_b)

	var take_b := Button.new()
	take_b.text = Loc.tr_key("btn_take")
	take_b.custom_minimum_size = Vector2(260, 58)
	UITheme.style_btn(take_b, Color("#15803d"), Color("#4ade80"), 20)
	take_b.pressed.connect(func() -> void:
		player.apply_item(_current_crate_item)
		AudioManager.play_sfx("buy")
		_open_next_crate()
	)
	btn_row.add_child(take_b)

# ===== МАГАЗИН (LANDSCAPE BROTATO SHOP) =====
func _open_shop() -> void:
	screen = Screen.SHOP
	_reroll_cost = 2 + wave
	_inspect_slot = -1
	_roll_shop_offers(true)
	_save_current_run("shop")
	_render_shop()

func _roll_shop_offers(keep_locked: bool) -> void:
	var next: Array[Dictionary] = []
	if keep_locked:
		for o in _shop_offers:
			if bool(o.get("locked", false)) and not bool(o.get("bought", false)):
				next.append(o)

	var wids: Array = GameData.WEAPONS.keys()
	var infl: float = 1.0 + float(wave - 1) * 0.08
	while next.size() < 4:
		if randf() < 0.56:
			var wid: String = String(wids[randi() % wids.size()])
			var tier: int = GameData.roll_tier(wave, player.luck)
			var ws := GameData.get_weapon_stats(wid, tier)
			ws["price"] = int(roundf(float(ws["price"]) * infl))
			next.append({"kind": "weapon", "data": ws, "locked": false, "bought": false})
		else:
			var it: Dictionary = GameData.ITEMS[randi() % GameData.ITEMS.size()].duplicate(true)
			it["price"] = int(roundf(float(it["price"]) * infl))
			next.append({"kind": "item", "data": it, "locked": false, "bought": false})
	_shop_offers = next

func _render_shop() -> void:
	_show_modal_mode()
	_clear_modal()

	# Верхняя панель магазина
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	modal_root.add_child(top)

	var title := Label.new()
	title.text = Loc.tr_key("shop_title") % wave
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("#fde047"))
	top.add_child(title)

	var mats := Label.new()
	mats.text = "◆ %d" % player.materials
	mats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mats.add_theme_font_size_override("font_size", 24)
	mats.add_theme_color_override("font_color", Color("#4ade80"))
	top.add_child(mats)

	var rr_btn := Button.new()
	rr_btn.text = Loc.tr_key("btn_reroll") % _reroll_cost
	rr_btn.custom_minimum_size = Vector2(180, 48)
	rr_btn.disabled = player.materials < _reroll_cost
	UITheme.style_btn(rr_btn, Color("#1e293b"), Color("#64748b"), 17)
	rr_btn.pressed.connect(func() -> void:
		if player.materials >= _reroll_cost:
			player.materials -= _reroll_cost
			_reroll_cost += maxi(2, int(wave / 2))
			_roll_shop_offers(true)
			AudioManager.play_sfx("reroll")
			_save_current_run("shop")
			_render_shop()
	)
	top.add_child(rr_btn)

	var go_btn := Button.new()
	go_btn.text = Loc.tr_key("btn_next_wave") % (wave + 1)
	go_btn.custom_minimum_size = Vector2(170, 48)
	UITheme.style_btn(go_btn, Color("#d97706"), Color("#fde047"), 19)
	go_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_start_wave(wave + 1)
	)
	top.add_child(go_btn)

	# Центр: 4 товара (сетка 2x2) + справа панель статов/классов
	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 12)
	modal_root.add_child(mid)

	var offers_grid := GridContainer.new()
	offers_grid.columns = 2
	offers_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	offers_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	offers_grid.add_theme_constant_override("h_separation", 10)
	offers_grid.add_theme_constant_override("v_separation", 10)
	mid.add_child(offers_grid)

	for i in range(_shop_offers.size()):
		offers_grid.add_child(_build_shop_card(i))

	mid.add_child(_build_stats_panel())

	# Нижняя полоса: 6 слотов оружия + предметы
	var bot := HBoxContainer.new()
	bot.add_theme_constant_override("separation", 8)
	modal_root.add_child(bot)

	var w_lbl := Label.new()
	w_lbl.text = "%s:" % (Loc.tr_key("weapons_label") % player.weapons_data.size())
	w_lbl.add_theme_font_size_override("font_size", 15)
	w_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
	bot.add_child(w_lbl)

	for si in range(Player.MAX_WEAPONS):
		var sb := Button.new()
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.custom_minimum_size = Vector2(0, 56)
		if si < player.weapons_data.size():
			var wd: Dictionary = player.weapons_data[si]
			var ws: Dictionary = GameData.WEAPONS[wd["id"]]
			var tier: int = int(wd["tier"])
			var tcol: Color = GameData.TIER_COLORS[clampi(tier - 1, 0, 3)]
			var can_m: bool = player.find_merge_partner(si) != -1
			sb.text = "%s %s%s" % [Loc.tr_dict(ws, "name"), GameData.TIER_NAMES[tier - 1], " ⇄" if can_m else ""]
			UITheme.style_btn(sb, Color("#151c2c"), Color("#fde047") if can_m else tcol, 13, 10)
			var idx_cap: int = si
			sb.pressed.connect(func() -> void:
				AudioManager.play_sfx("ui_click")
				_inspect_slot = idx_cap
				_render_shop()
			)
		else:
			sb.text = "—"
			sb.disabled = true
			UITheme.style_btn(sb, Color("#0f131d"), Color("#1e293b"), 14, 10)
		bot.add_child(sb)

	var it_chip := Label.new()
	it_chip.text = Loc.tr_key("items_label") % player.items_data.size()
	it_chip.add_theme_font_size_override("font_size", 15)
	it_chip.add_theme_color_override("font_color", Color("#94a3b8"))
	bot.add_child(it_chip)

	# Окно осмотра/продажи/объединения выбранного слота оружия
	if _inspect_slot >= 0 and _inspect_slot < player.weapons_data.size():
		_add_weapon_inspect_bar()

func _build_shop_card(index: int) -> PanelContainer:
	var offer: Dictionary = _shop_offers[index]
	var d: Dictionary = offer["data"]
	var is_w: bool = String(offer["kind"]) == "weapon"
	var t_idx: int = clampi(int(d.get("tier", 1)) - 1, 0, 3)
	var bcol: Color = GameData.TIER_COLORS[t_idx]
	if bool(offer.get("locked", false)):
		bcol = Color("#f59e0b")

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UITheme.make_box(Color("#121722"), bcol, 12, 12, 10))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	card.add_child(vb)

	var head := HBoxContainer.new()
	vb.add_child(head)
	var tag := Label.new()
	tag.text = "%s · %s" % [Loc.tr_key("tag_weapon" if is_w else "tag_item"), GameData.TIER_NAMES[t_idx]]
	tag.add_theme_font_size_override("font_size", 12)
	tag.add_theme_color_override("font_color", bcol)
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tag)

	var nm := Label.new()
	nm.text = Loc.tr_dict(d, "name")
	nm.add_theme_font_size_override("font_size", 17)
	nm.add_theme_color_override("font_color", Color.WHITE if not bool(offer["bought"]) else Color("#64748b"))
	vb.add_child(nm)

	if is_w:
		var cls_arr: PackedStringArray = []
		for cl in d["classes"]:
			cls_arr.append(Loc.tr_dict(GameData.WEAPON_CLASSES[cl], "name"))
		var cl_l := Label.new()
		cl_l.text = " · ".join(cls_arr)
		cl_l.add_theme_font_size_override("font_size", 12)
		cl_l.add_theme_color_override("font_color", Color("#38bdf8"))
		vb.add_child(cl_l)

	var desc := Label.new()
	if is_w:
		desc.text = (Loc.tr_key("weapon_info_dmg") % [float(d["damage"]), float(d["cooldown"]), float(d["range"])]) + "\n" + Loc.tr_dict(d, "desc")
	else:
		desc.text = UITheme.format_stats_dict(d.get("stats", {}))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc.add_theme_font_size_override("font_size", 13)
	desc.add_theme_color_override("font_color", Color("#cbd5e1"))
	vb.add_child(desc)

	var br := HBoxContainer.new()
	br.add_theme_constant_override("separation", 8)
	vb.add_child(br)

	var price: int = int(d["price"])
	var buy_b := Button.new()
	buy_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_b.custom_minimum_size = Vector2(0, 42)
	if bool(offer["bought"]):
		buy_b.text = Loc.tr_key("btn_bought")
		buy_b.disabled = true
	else:
		var can_fit := true
		var will_merge := false
		if is_w:
			var chk := player.can_buy_weapon(String(d["id"]), int(d["tier"]))
			can_fit = bool(chk["can"])
			will_merge = bool(chk["will_merge"])
		if not can_fit:
			buy_b.text = Loc.tr_key("btn_no_slot")
			buy_b.disabled = true
		else:
			buy_b.text = ("◆ %d " % price) + (Loc.tr_key("auto_merge_hint") if will_merge else "")
			buy_b.disabled = player.materials < price
	UITheme.style_btn(buy_b, Color("#15803d"), Color("#4ade80"), 15)
	buy_b.pressed.connect(func() -> void: _buy_shop_offer(index))
	br.add_child(buy_b)

	if not bool(offer["bought"]):
		var lk := Button.new()
		lk.text = Loc.tr_key("btn_locked" if bool(offer["locked"]) else "btn_lock")
		lk.custom_minimum_size = Vector2(104, 42)
		UITheme.style_btn(lk, Color("#b45309") if bool(offer["locked"]) else Color("#1e293b"), Color("#fbbf24") if bool(offer["locked"]) else Color("#475569"), 13)
		lk.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click")
			_shop_offers[index]["locked"] = not bool(_shop_offers[index]["locked"])
			_save_current_run("shop")
			_render_shop()
		)
		br.add_child(lk)

	return card

func _buy_shop_offer(idx: int) -> void:
	var offer: Dictionary = _shop_offers[idx]
	if bool(offer["bought"]):
		return
	var d: Dictionary = offer["data"]
	var price: int = int(d["price"])
	if player.materials < price:
		return
	if String(offer["kind"]) == "weapon":
		var res := player.add_or_merge_weapon(String(d["id"]), int(d["tier"]))
		if not bool(res["ok"]):
			return
		if not bool(res["merged"]):
			AudioManager.play_sfx("buy")
	else:
		player.apply_item(d)
		AudioManager.play_sfx("buy")
	player.materials -= price
	offer["bought"] = true
	offer["locked"] = false
	_save_current_run("shop")
	_render_shop()

func _build_stats_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(315, 0)
	panel.add_theme_stylebox_override("panel", UITheme.make_box(Color("#121722"), Color("#334155"), 12, 10, 8))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	vb.add_child(tabs)
	for tk in [["primary", "tab_primary"], ["secondary", "tab_secondary"], ["classes", "tab_synergies"]]:
		var tb := Button.new()
		tb.text = Loc.tr_key(tk[1])
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 34)
		UITheme.style_btn(tb, Color("#2563eb") if _shop_tab == tk[0] else Color("#1e293b"), Color("#60a5fa") if _shop_tab == tk[0] else Color("#475569"), 13, 8)
		var tk_cap: String = tk[0]
		tb.pressed.connect(func() -> void:
			_shop_tab = tk_cap
			_render_shop()
		)
		tabs.add_child(tb)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	sc.add_child(list)

	if _shop_tab == "primary":
		var keys: Array[String] = ["max_hp", "hp_regen", "life_steal", "damage_pct", "melee_dmg", "ranged_dmg", "elemental_dmg", "attack_speed_pct", "crit_chance", "range_stat", "armor", "dodge", "speed", "luck", "harvesting"]
		for k in keys:
			list.add_child(_stat_row(Loc.stat_label(k), player.get_stat_value(k), k.ends_with("_pct") or k == "life_steal" or k == "crit_chance" or k == "dodge"))
	elif _shop_tab == "secondary":
		for k in ["engineering", "explosion_size_pct", "pickup_range", "xp_gain_pct"]:
			list.add_child(_stat_row(Loc.stat_label(k), player.get_stat_value(k), k.ends_with("_pct")))
	else:
		var counts := GameData.compute_class_counts(player.weapons_data)
		var any := false
		for cl in counts.keys():
			var cnt: int = int(counts[cl])
			any = true
			var cinfo: Dictionary = GameData.WEAPON_CLASSES[cl]
			var row := Label.new()
			var stacks: int = clampi(cnt - 1, 0, 5)
			var bonus_txt := ""
			if stacks > 0:
				var scaled: Dictionary = {}
				for sk in cinfo["per_stack"].keys():
					scaled[sk] = float(cinfo["per_stack"][sk]) * float(stacks)
				bonus_txt = "  " + UITheme.format_stats_dict(scaled)
			row.text = "%s (%d)%s" % [Loc.tr_dict(cinfo, "name"), cnt, bonus_txt]
			row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row.add_theme_font_size_override("font_size", 13)
			row.add_theme_color_override("font_color", Color("#4ade80") if stacks > 0 else Color("#94a3b8"))
			list.add_child(row)
		if not any:
			var empty_l := Label.new()
			empty_l.text = Loc.tr_key("no_synergies")
			empty_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			list.add_child(empty_l)

	return panel

func _stat_row(label: String, val: float, is_pct: bool) -> HBoxContainer:
	var r := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color("#cbd5e1"))
	r.add_child(l)
	var v := Label.new()
	var s := "%d" % int(roundf(val)) if absf(val - roundf(val)) < 0.05 else "%.1f" % val
	v.text = s + ("%" if is_pct else "")
	v.add_theme_font_size_override("font_size", 13)
	v.add_theme_color_override("font_color", Color("#4ade80") if val > 0.0 else (Color("#f43f5e") if val < 0.0 else Color("#94a3b8")))
	r.add_child(v)
	return r

func _add_weapon_inspect_bar() -> void:
	var wd := player.weapons_data[_inspect_slot]
	var wid: String = String(wd["id"])
	var tier: int = int(wd["tier"])
	var ws := GameData.get_weapon_stats(wid, tier)
	var sell_val: int = GameData.get_weapon_sell_price(wid, tier, wave)
	var partner: int = player.find_merge_partner(_inspect_slot)

	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", UITheme.make_box(Color("#1a2235"), GameData.TIER_COLORS[clampi(tier - 1, 0, 3)], 12, 12, 8))
	modal_root.add_child(bar)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bar.add_child(row)

	var info := Label.new()
	info.text = "%s %s  ·  %s" % [
		Loc.tr_dict(ws, "name"), GameData.TIER_NAMES[tier - 1],
		Loc.tr_key("weapon_info_dmg") % [float(ws["damage"]), float(ws["cooldown"]), float(ws["range"])]
	]
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_font_size_override("font_size", 15)
	row.add_child(info)

	if partner != -1:
		var m_btn := Button.new()
		m_btn.text = Loc.tr_key("btn_combine") % GameData.TIER_NAMES[tier]
		m_btn.custom_minimum_size = Vector2(210, 42)
		UITheme.style_btn(m_btn, Color("#15803d"), Color("#fde047"), 14)
		var slot_cap: int = _inspect_slot
		m_btn.pressed.connect(func() -> void:
			player.merge_slots(slot_cap, partner)
			_inspect_slot = -1
			_save_current_run("shop")
			_render_shop()
		)
		row.add_child(m_btn)

	if player.weapons_data.size() > 1:
		var s_btn := Button.new()
		s_btn.text = Loc.tr_key("btn_sell") % sell_val
		s_btn.custom_minimum_size = Vector2(180, 42)
		UITheme.style_btn(s_btn, Color("#991b1b"), Color("#f87171"), 14)
		var slot_cap2: int = _inspect_slot
		s_btn.pressed.connect(func() -> void:
			player.sell_weapon(slot_cap2, wave)
			_inspect_slot = -1
			_save_current_run("shop")
			_render_shop()
		)
		row.add_child(s_btn)

	var cls_b := Button.new()
	cls_b.text = "✕"
	cls_b.custom_minimum_size = Vector2(44, 42)
	UITheme.style_btn(cls_b, Color("#334155"), Color("#64748b"), 16)
	cls_b.pressed.connect(func() -> void:
		_inspect_slot = -1
		_render_shop()
	)
	row.add_child(cls_b)

# ===== ПАУЗА, НАСТРОЙКИ, РЕКОРДЫ, ДОСТИЖЕНИЯ, ФИНАЛ =====
func _open_pause() -> void:
	screen = Screen.PAUSED
	_show_modal_mode()
	_clear_modal()
	modal_root.add_child(_make_header(Loc.tr_key("pause_title")))

	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	modal_root.add_child(center)

	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(360, 0)
	vb.add_theme_constant_override("separation", 12)
	center.add_child(vb)

	var res_b := Button.new()
	res_b.text = Loc.tr_key("btn_resume")
	res_b.custom_minimum_size = Vector2(0, 56)
	UITheme.style_btn(res_b, Color("#15803d"), Color("#4ade80"), 20)
	res_b.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_resume_playing()
	)
	vb.add_child(res_b)

	var set_b := Button.new()
	set_b.text = Loc.tr_key("btn_settings")
	set_b.custom_minimum_size = Vector2(0, 52)
	UITheme.style_btn(set_b, Color("#1e293b"), Color("#475569"), 18)
	set_b.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_prev_screen = Screen.PAUSED
		_show_settings()
	)
	vb.add_child(set_b)

	var sm_b := Button.new()
	sm_b.text = Loc.tr_key("btn_save_menu")
	sm_b.custom_minimum_size = Vector2(0, 52)
	UITheme.style_btn(sm_b, Color("#1d4ed8"), Color("#60a5fa"), 18)
	sm_b.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_save_current_run("wave_start")
		_show_main_menu()
	)
	vb.add_child(sm_b)

	var rest_b := Button.new()
	rest_b.text = Loc.tr_key("btn_restart")
	rest_b.custom_minimum_size = Vector2(0, 50)
	UITheme.style_btn(rest_b, Color("#991b1b"), Color("#f87171"), 18)
	rest_b.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_start_new_run()
	)
	vb.add_child(rest_b)

func _resume_playing() -> void:
	screen = Screen.PLAYING
	_show_playing_mode()

func _show_settings() -> void:
	screen = Screen.SETTINGS
	_show_modal_mode()
	_clear_modal()
	var back_fn: Callable = _open_pause if _prev_screen == Screen.PAUSED else _show_main_menu
	modal_root.add_child(_make_header(Loc.tr_key("settings_title"), back_fn))

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	modal_root.add_child(sc)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 10)
	sc.add_child(grid)

	# Язык
	_add_setting_toggle(grid, Loc.tr_key("set_language"), "Русский" if Loc.lang == "ru" else "English", func() -> void:
		SaveManager.set_setting("language", "en" if Loc.lang == "ru" else "ru")
	)

	# Джойстик
	var jm: String = String(SaveManager.get_setting("joystick_mode", "floating"))
	_add_setting_toggle(grid, Loc.tr_key("set_joystick"), Loc.tr_key("joy_floating" if jm == "floating" else "joy_fixed"), func() -> void:
		SaveManager.set_setting("joystick_mode", "fixed" if jm == "floating" else "floating")
		_show_settings()
	)

	# Громкость SFX
	_add_setting_slider(grid, Loc.tr_key("set_sfx"), float(SaveManager.get_setting("sfx_volume", 0.75)), func(v: float) -> void:
		SaveManager.set_setting("sfx_volume", v)
	)
	# Громкость музыки
	_add_setting_slider(grid, Loc.tr_key("set_music"), float(SaveManager.get_setting("music_volume", 0.35)), func(v: float) -> void:
		SaveManager.set_setting("music_volume", v)
		AudioManager.update_volumes()
	)

	# Вибрация
	_add_bool_setting(grid, "set_haptics", "haptics")
	# Ручной прицел
	_add_bool_setting(grid, "set_manual_aim", "manual_aim")
	# Экономия батареи
	_add_bool_setting(grid, "set_low_fx", "low_fx")
	# Цифры урона
	_add_bool_setting(grid, "set_dmg_nums", "damage_numbers")
	# Тряска экрана
	_add_bool_setting(grid, "set_shake", "screen_shake")

	# Лимит FPS
	var fps: int = int(SaveManager.get_setting("fps_limit", 60))
	var fps_txt := "30" if fps == 30 else ("60" if fps == 60 else Loc.tr_key("set_fps_max"))
	_add_setting_toggle(grid, Loc.tr_key("set_fps"), fps_txt, func() -> void:
		var nxt: int = 30 if fps == 60 else (0 if fps == 30 else 60)
		SaveManager.set_setting("fps_limit", nxt)
		_show_settings()
	)

	# Кнопка сброса сохранений
	var foot := CenterContainer.new()
	modal_root.add_child(foot)
	if _confirm_reset:
		var cr := HBoxContainer.new()
		cr.add_theme_constant_override("separation", 10)
		foot.add_child(cr)
		var wl := Label.new()
		wl.text = Loc.tr_key("confirm_reset")
		cr.add_child(wl)
		var yb := Button.new()
		yb.text = Loc.tr_key("btn_confirm")
		UITheme.style_btn(yb, Color("#991b1b"), Color("#f87171"), 16)
		yb.pressed.connect(func() -> void:
			_confirm_reset = false
			SaveManager.reset_all()
			AudioManager.update_volumes()
			_show_settings()
		)
		cr.add_child(yb)
		var cb := Button.new()
		cb.text = Loc.tr_key("btn_cancel")
		UITheme.style_btn(cb, Color("#334155"), Color("#64748b"), 16)
		cb.pressed.connect(func() -> void:
			_confirm_reset = false
			_show_settings()
		)
		cr.add_child(cb)
	else:
		var rst := Button.new()
		rst.text = Loc.tr_key("set_reset_save")
		rst.custom_minimum_size = Vector2(260, 44)
		UITheme.style_btn(rst, Color("#450a0a"), Color("#b91c1c"), 15)
		rst.pressed.connect(func() -> void:
			_confirm_reset = true
			_show_settings()
		)
		foot.add_child(rst)

func _add_bool_setting(parent: Control, label_key: String, setting_key: String) -> void:
	var cur: bool = bool(SaveManager.get_setting(setting_key, true))
	_add_setting_toggle(parent, Loc.tr_key(label_key), Loc.tr_key("set_on" if cur else "set_off"), func() -> void:
		SaveManager.set_setting(setting_key, not cur)
		if setting_key == "haptics" and not cur:
			AudioManager.vibrate(25)
		_show_settings()
	)

func _add_setting_toggle(parent: Control, title: String, btn_text: String, cb: Callable) -> void:
	var row := PanelContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_stylebox_override("panel", UITheme.make_box(Color("#121722"), Color("#334155"), 12, 12, 8))
	parent.add_child(row)
	var hb := HBoxContainer.new()
	row.add_child(hb)
	var lbl := Label.new()
	lbl.text = title
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 16)
	hb.add_child(lbl)
	var b := Button.new()
	b.text = btn_text
	b.custom_minimum_size = Vector2(132, 42)
	UITheme.style_btn(b, Color("#1e293b"), Color("#60a5fa"), 15)
	b.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		cb.call()
	)
	hb.add_child(b)

func _add_setting_slider(parent: Control, title: String, val: float, cb: Callable) -> void:
	var row := PanelContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_stylebox_override("panel", UITheme.make_box(Color("#121722"), Color("#334155"), 12, 12, 8))
	parent.add_child(row)
	var vb := VBoxContainer.new()
	row.add_child(vb)
	var lbl := Label.new()
	lbl.text = "%s: %d%%" % [title, int(roundf(val * 100.0))]
	lbl.add_theme_font_size_override("font_size", 15)
	vb.add_child(lbl)
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = val
	sl.value_changed.connect(func(nv: float) -> void:
		lbl.text = "%s: %d%%" % [title, int(roundf(nv * 100.0))]
		cb.call(nv)
	)
	vb.add_child(sl)

func _show_records() -> void:
	screen = Screen.RECORDS
	_show_modal_mode()
	_clear_modal()
	modal_root.add_child(_make_header(Loc.tr_key("records_title"), _show_main_menu))

	var st: Dictionary = SaveManager.data["stats"]
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UITheme.make_box(Color("#121722"), Color("#334155"), 14, 18, 14))
	modal_root.add_child(box)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	box.add_child(vb)

	for line in [
		Loc.tr_key("rec_runs") % [int(st["runs"]), int(st["wins"])],
		Loc.tr_key("rec_best") % [int(st["best_wave"]), maxi(0, int(st["max_danger_cleared"]))],
		Loc.tr_key("rec_kills") % [int(st["total_kills"]), int(st["total_trees"])],
		Loc.tr_key("rec_mats") % [int(st["total_materials"]), int(st["total_crates"])],
		Loc.tr_key("rec_misc") % [int(st["total_dodges"]), int(st["total_merges"])],
	]:
		var l := Label.new()
		l.text = line
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 18)
		vb.add_child(l)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	modal_root.add_child(sc)
	var cg := GridContainer.new()
	cg.columns = 2
	cg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cg.add_theme_constant_override("h_separation", 10)
	cg.add_theme_constant_override("v_separation", 8)
	sc.add_child(cg)

	for c in GameData.CHARACTERS:
		var cid: String = String(c["id"])
		var rec: Dictionary = SaveManager.data["char_records"].get(cid, {})
		var p := PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.add_theme_stylebox_override("panel", UITheme.make_box(Color("#121722"), Color("#334155"), 10, 12, 8))
		cg.add_child(p)
		var l := Label.new()
		var md: int = int(rec.get("max_danger", -1))
		l.text = "%s  —  W:%d  |  %s" % [Loc.tr_dict(c, "name"), int(rec.get("best_wave", 0)), ("D%d" % md) if md >= 0 else "—"]
		l.add_theme_font_size_override("font_size", 15)
		p.add_child(l)

func _show_achievements() -> void:
	screen = Screen.ACHIEVEMENTS
	_show_modal_mode()
	_clear_modal()
	var done_map: Dictionary = SaveManager.data["achievements"]
	modal_root.add_child(_make_header(Loc.tr_key("ach_title") % [done_map.size(), GameData.ACHIEVEMENTS.size()], _show_main_menu))

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	modal_root.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	sc.add_child(grid)

	var st: Dictionary = SaveManager.data["stats"]
	for a in GameData.ACHIEVEMENTS:
		var aid: String = String(a["id"])
		var ok: bool = done_map.has(aid)
		var goal: int = int(a["goal"])
		var cur: int = mini(goal, maxi(0, int(st.get(String(a["stat"]), 0))))
		var p := PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.add_theme_stylebox_override("panel", UITheme.make_box(Color("#121722"), Color("#4ade80") if ok else Color("#334155"), 12, 12, 10))
		grid.add_child(p)
		var vb := VBoxContainer.new()
		p.add_child(vb)
		var nl := Label.new()
		nl.text = ("🏆 " if ok else "○ ") + Loc.tr_dict(a, "name")
		nl.add_theme_font_size_override("font_size", 17)
		nl.add_theme_color_override("font_color", Color("#4ade80") if ok else Color.WHITE)
		vb.add_child(nl)
		var dl := Label.new()
		dl.text = "%s (%d/%d)" % [Loc.tr_dict(a, "desc"), cur, goal]
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.add_theme_font_size_override("font_size", 14)
		dl.add_theme_color_override("font_color", Color("#94a3b8"))
		vb.add_child(dl)

func _show_end_screen(victory: bool) -> void:
	_show_modal_mode()
	_clear_modal()
	modal_root.add_child(_make_header(Loc.tr_key("victory_title" if victory else "defeat_title")))

	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	modal_root.add_child(center)

	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(520, 0)
	vb.add_theme_constant_override("separation", 14)
	center.add_child(vb)

	var ccfg := GameData.get_character(selected_char_id)
	var sum := Label.new()
	sum.text = Loc.tr_key("run_summary") % [Loc.tr_dict(ccfg, "name"), selected_danger, wave, player.level, _kills, _run_mats_collected]
	sum.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sum.add_theme_font_size_override("font_size", 21)
	vb.add_child(sum)

	if not _last_unlocks.is_empty():
		var un_names: PackedStringArray = []
		for aid in _last_unlocks:
			for a in GameData.ACHIEVEMENTS:
				if a["id"] == aid:
					un_names.append(Loc.tr_dict(a, "name"))
		var ul := Label.new()
		ul.text = Loc.tr_key("unlocked_banner") % ", ".join(un_names)
		ul.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ul.add_theme_color_override("font_color", Color("#fde047"))
		ul.add_theme_font_size_override("font_size", 17)
		vb.add_child(ul)

	var br := HBoxContainer.new()
	br.add_theme_constant_override("separation", 12)
	vb.add_child(br)

	if victory:
		var end_b := Button.new()
		end_b.text = Loc.tr_key("btn_endless")
		end_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		end_b.custom_minimum_size = Vector2(0, 56)
		UITheme.style_btn(end_b, Color("#6d28d9"), Color("#c084fc"), 18)
		end_b.pressed.connect(func() -> void:
			endless_mode = true
			_proceed_after_wave()
		)
		br.add_child(end_b)

	var ag_b := Button.new()
	ag_b.text = Loc.tr_key("btn_play_again")
	ag_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ag_b.custom_minimum_size = Vector2(0, 56)
	UITheme.style_btn(ag_b, Color("#d97706"), Color("#fde047"), 19)
	ag_b.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_start_new_run()
	)
	br.add_child(ag_b)

	var mn_b := Button.new()
	mn_b.text = Loc.tr_key("btn_main_menu")
	mn_b.custom_minimum_size = Vector2(0, 50)
	UITheme.style_btn(mn_b, Color("#1e293b"), Color("#475569"), 18)
	mn_b.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_show_main_menu()
	)
	vb.add_child(mn_b)
