extends Node
## Локализация Русский / English (Spud Arena 3.0).

signal language_changed(new_lang: String)

var lang: String = "ru"

const TEXTS: Dictionary = {
	"game_title": {"ru": "SPUD ARENA", "en": "SPUD ARENA"},
	"game_subtitle": {"ru": "Бесконечный мир · Скрещивание пушек · 34 оружия", "en": "Infinite World · Weapon Fusion · 34 Weapons"},
	"btn_play": {"ru": "ИГРАТЬ", "en": "PLAY"},
	"btn_continue": {"ru": "ПРОДОЛЖИТЬ (Волна %d)", "en": "CONTINUE (Wave %d)"},
	"btn_achievements": {"ru": "Достижения", "en": "Achievements"},
	"btn_records": {"ru": "Рекорды", "en": "Records"},
	"btn_codex": {"ru": "Рецепты", "en": "Fusions"},
	"btn_settings": {"ru": "Настройки", "en": "Settings"},
	"btn_back": {"ru": "Назад", "en": "Back"},
	"btn_cancel": {"ru": "Отмена", "en": "Cancel"},
	"btn_exit": {"ru": "Выход", "en": "Exit"},
	"confirm_exit_title": {"ru": "Выйти из игры?", "en": "Exit Game?"},
	"confirm_exit_desc": {"ru": "Прогресс и настройки сохранены.", "en": "Your progress and settings are saved."},
	"btn_start_run": {"ru": "В БОЙ →", "en": "START RUN →"},
	"btn_next": {"ru": "ДАЛЕЕ →", "en": "NEXT →"},

	"select_character": {"ru": "ВЫБЕРИ ПЕРСОНАЖА", "en": "SELECT CHARACTER"},
	"select_weapon": {"ru": "СТАРТОВОЕ ОРУЖИЕ", "en": "STARTING WEAPON"},
	"danger_label": {"ru": "Опасность %d", "en": "Danger %d"},
	"cleared_d": {"ru": "Пройден D%d", "en": "Cleared D%d"},

	# Biomes
	"biome_meadow": {"ru": "Зелёные луга", "en": "Green Meadows"},
	"biome_canyon": {"ru": "Янтарный каньон", "en": "Amber Canyon"},
	"biome_ash": {"ru": "Пепельные земли", "en": "Ash Wasteland"},

	# HUD
	"wave_hud": {"ru": "ВОЛНА %d/%d", "en": "WAVE %d/%d"},
	"wave_endless": {"ru": "ВОЛНА %d ∞", "en": "WAVE %d ∞"},
	"lv_hud": {"ru": "Ур.%d", "en": "Lv.%d"},
	"boss_title": {"ru": "БОСС", "en": "BOSS"},
	"elite_title": {"ru": "ЭЛИТА", "en": "ELITE"},
	"dodge_popup": {"ru": "Уклон!", "en": "Dodge!"},
	"crate_popup": {"ru": "ЯЩИК!", "en": "CRATE!"},
	"legendary_crate_popup": {"ru": "ЛЕГ. ЯЩИК!", "en": "LEG. CRATE!"},
	"magnet_popup": {"ru": "МАГНИТ!", "en": "MAGNET!"},
	"shrine_popup": {"ru": "АЛТАРЬ +%d", "en": "SHRINE +%d"},
	"slow_tag": {"ru": "ЗАМЕДЛ.", "en": "SLOW"},
	"fusion_popup": {"ru": "СКРЕЩИВАНИЕ!", "en": "FUSED!"},

	# Level up & Crates
	"level_up_title": {"ru": "ПОВЫШЕНИЕ УРОВНЯ!", "en": "LEVEL UP!"},
	"level_up_left": {"ru": "Осталось выборов: %d", "en": "Choices left: %d"},
	"btn_reroll": {"ru": "Обновить (%d)", "en": "Reroll (%d)"},
	"crate_title": {"ru": "ЯЩИК С НАГРАДОЙ", "en": "LOOT CRATE"},
	"leg_crate_title": {"ru": "ЛЕГЕНДАРНЫЙ ЯЩИК", "en": "LEGENDARY CRATE"},
	"crate_left": {"ru": "Осталось ящиков: %d", "en": "Crates left: %d"},
	"btn_take": {"ru": "ЗАБРАТЬ", "en": "TAKE"},
	"btn_recycle": {"ru": "ПЕРЕРАБОТАТЬ (+%d)", "en": "RECYCLE (+%d)"},

	# Shop & Fusion
	"shop_title": {"ru": "МАГАЗИН · ВОЛНА %d", "en": "SHOP · WAVE %d"},
	"tab_primary": {"ru": "Статы", "en": "Stats"},
	"tab_classes": {"ru": "Классы", "en": "Classes"},
	"tab_fusions": {"ru": "Скрещ.", "en": "Fusions"},
	"btn_lock": {"ru": "Закреп.", "en": "Lock"},
	"btn_locked": {"ru": "Закреп. ✓", "en": "Locked ✓"},
	"btn_bought": {"ru": "Куплено", "en": "Bought"},
	"btn_no_slot": {"ru": "Нет мест", "en": "Full"},
	"btn_next_wave": {"ru": "ВОЛНА %d →", "en": "WAVE %d →"},
	"weapons_label": {"ru": "Оружие %d/6", "en": "Weapons %d/6"},
	"items_label": {"ru": "Предметы: %d", "en": "Items: %d"},
	"btn_combine": {"ru": "УЛУЧШИТЬ → Тир %s", "en": "MERGE → Tier %s"},
	"btn_fuse_now": {"ru": "СКРЕСТИТЬ → %s", "en": "FUSE → %s"},
	"btn_fuse_ready": {"ru": "СКРЕСТИТЬ (%d)", "en": "FUSE READY (%d)"},
	"btn_sell": {"ru": "ПРОДАТЬ (+%d)", "en": "SELL (+%d)"},
	"weapon_info_dmg": {"ru": "Урон %.0f · КД %.2fс · Дальн. %.0f", "en": "Dmg %.0f · CD %.2fs · Rng %.0f"},
	"no_synergies": {"ru": "Соберите 2+ оружия одного класса для бонуса.", "en": "Equip 2+ weapons of the same class for a bonus."},
	"tag_weapon": {"ru": "ОРУЖИЕ", "en": "WEAPON"},
	"tag_item": {"ru": "ПРЕДМЕТ", "en": "ITEM"},
	"tag_fused": {"ru": "ГИБРИД", "en": "FUSED"},
	"auto_merge_hint": {"ru": "⇄ АП", "en": "⇄ UP"},
	"fuse_hint": {"ru": "✦ РЕЦЕПТ", "en": "✦ FUSE"},
	"codex_title": {"ru": "РЕЦЕПТЫ СКРЕЩИВАНИЯ (10)", "en": "FUSION RECIPES (10)"},
	"codex_hint": {"ru": "Соберите обе пушки в инвентаре и нажмите «Скрестить» в магазине!", "en": "Equip both weapons and tap Fuse in the Shop to forge a hybrid!"},
	"tier_star": {"ru": "ГИБРИД", "en": "HYBRID"},

	# Pause & End
	"pause_title": {"ru": "ПАУЗА", "en": "PAUSED"},
	"btn_resume": {"ru": "Продолжить", "en": "Resume"},
	"btn_save_menu": {"ru": "Сохранить и в меню", "en": "Save & Menu"},
	"btn_restart": {"ru": "Начать заново", "en": "Restart"},
	"victory_title": {"ru": "ПОБЕДА!", "en": "VICTORY!"},
	"defeat_title": {"ru": "ПОРАЖЕНИЕ", "en": "GAME OVER"},
	"btn_endless": {"ru": "БЕСКОНЕЧНЫЙ РЕЖИМ ∞", "en": "ENDLESS MODE ∞"},
	"btn_play_again": {"ru": "Сыграть снова", "en": "Play Again"},
	"btn_main_menu": {"ru": "Главное меню", "en": "Main Menu"},
	"run_summary": {
		"ru": "Персонаж: %s  |  Опасность %d\nВолна: %d  |  Уровень: %d\nУбито врагов: %d  |  Материалы: %d\nСкрещиваний: %d  |  Дистанция: %dм",
		"en": "Character: %s  |  Danger %d\nWave: %d  |  Level: %d\nEnemies killed: %d  |  Materials: %d\nFusions: %d  |  Distance: %dm"
	},
	"unlocked_banner": {"ru": "Открыто: %s", "en": "Unlocked: %s"},

	# Settings
	"settings_title": {"ru": "НАСТРОЙКИ", "en": "SETTINGS"},
	"set_language": {"ru": "Язык / Language", "en": "Language / Язык"},
	"set_sfx": {"ru": "Эффекты (SFX)", "en": "SFX Volume"},
	"set_music": {"ru": "Музыка", "en": "Music Volume"},
	"set_haptics": {"ru": "Вибрация (Haptics)", "en": "Vibration (Haptics)"},
	"set_joystick": {"ru": "Джойстик", "en": "Joystick Mode"},
	"joy_floating": {"ru": "Плавающий", "en": "Floating"},
	"joy_fixed": {"ru": "Фиксированный", "en": "Fixed"},
	"set_manual_aim": {"ru": "Ручной прицел (правый стик)", "en": "Manual Aim (Right Stick)"},
	"set_low_fx": {"ru": "Экономия батареи (Low FX)", "en": "Battery Saver (Low FX)"},
	"set_fps": {"ru": "Лимит FPS", "en": "FPS Limit"},
	"set_dmg_nums": {"ru": "Цифры урона", "en": "Damage Numbers"},
	"set_shake": {"ru": "Тряска экрана", "en": "Screen Shake"},
	"set_minimap": {"ru": "Мини-карта (радар)", "en": "Minimap Radar"},
	"set_on": {"ru": "ВКЛ", "en": "ON"},
	"set_off": {"ru": "ВЫКЛ", "en": "OFF"},
	"set_fps_max": {"ru": "Макс.", "en": "Max"},
	"set_reset_save": {"ru": "Сбросить сохранения", "en": "Reset Save Data"},
	"confirm_reset": {"ru": "Точно сбросить весь прогресс?", "en": "Reset all saved progress?"},
	"btn_confirm": {"ru": "Да, сбросить", "en": "Yes, Reset"},

	# Records & Achievements
	"records_title": {"ru": "РЕКОРДЫ И СТАТИСТИКА", "en": "RECORDS & STATS"},
	"rec_runs": {"ru": "Забегов: %d  |  Побед: %d", "en": "Runs: %d  |  Wins: %d"},
	"rec_kills": {"ru": "Убито: %d  |  Деревьев: %d", "en": "Kills: %d  |  Trees: %d"},
	"rec_mats": {"ru": "Материалы: %d  |  Ящиков: %d", "en": "Materials: %d  |  Crates: %d"},
	"rec_best": {"ru": "Лучшая волна: %d  |  Макс. опасн.: D%d", "en": "Best wave: %d  |  Max danger: D%d"},
	"rec_misc": {"ru": "Уклонений: %d  |  Слияний: %d  |  Скрещиваний: %d", "en": "Dodges: %d  |  Merges: %d  |  Fusions: %d"},
	"ach_title": {"ru": "ДОСТИЖЕНИЯ (%d/%d)", "en": "ACHIEVEMENTS (%d/%d)"},

	# Stat names
	"stat_max_hp": {"ru": "Макс. ОЗ", "en": "Max HP"},
	"stat_hp_regen": {"ru": "Реген ОЗ", "en": "HP Regen"},
	"stat_life_steal": {"ru": "Вампиризм", "en": "Life Steal"},
	"stat_melee_dmg": {"ru": "Ближний урон", "en": "Melee Dmg"},
	"stat_ranged_dmg": {"ru": "Дальний урон", "en": "Ranged Dmg"},
	"stat_elemental_dmg": {"ru": "Стихийный урон", "en": "Elem. Dmg"},
	"stat_damage_pct": {"ru": "Урон %", "en": "Damage %"},
	"stat_attack_speed_pct": {"ru": "Скор. атаки %", "en": "Atk Speed %"},
	"stat_crit_chance": {"ru": "Крит %", "en": "Crit %"},
	"stat_range_stat": {"ru": "Дальность", "en": "Range"},
	"stat_armor": {"ru": "Броня", "en": "Armor"},
	"stat_dodge": {"ru": "Уклонение %", "en": "Dodge %"},
	"stat_speed": {"ru": "Скорость", "en": "Speed"},
	"stat_luck": {"ru": "Удача", "en": "Luck"},
	"stat_harvesting": {"ru": "Урожай", "en": "Harvesting"},
	"stat_pickup_range": {"ru": "Радиус сбора", "en": "Pickup Range"},
	"stat_engineering": {"ru": "Инженерия", "en": "Engineering"},
	"stat_explosion_size_pct": {"ru": "Взрыв %", "en": "Explosion %"},
	"stat_xp_gain_pct": {"ru": "Опыт %", "en": "XP Gain %"},
}

func set_language(new_lang: String) -> void:
	if new_lang != "ru" and new_lang != "en":
		return
	if lang != new_lang:
		lang = new_lang
		emit_signal("language_changed", lang)

func tr_key(key: String) -> String:
	if TEXTS.has(key):
		var entry: Dictionary = TEXTS[key]
		if entry.has(lang):
			return String(entry[lang])
		if entry.has("en"):
			return String(entry["en"])
	return key

func tr_dict(entry: Dictionary, field_base: String = "name") -> String:
	var key_lang: String = "%s_%s" % [field_base, lang]
	if entry.has(key_lang):
		return String(entry[key_lang])
	var key_en: String = "%s_en" % field_base
	if entry.has(key_en):
		return String(entry[key_en])
	if entry.has(field_base):
		return String(entry[field_base])
	return ""

func stat_label(stat_key: String) -> String:
	return tr_key("stat_" + stat_key)
