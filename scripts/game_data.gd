extends Node
## Центральный справочник оружия, предметов магазина, врагов и волн.

const TIER_COLORS: Array[Color] = [
	Color("#94a3b8"), # Tier 1 - Обычное
	Color("#38bdf8"), # Tier 2 - Редкое
	Color("#c084fc"), # Tier 3 - Эпическое
	Color("#f59e0b"), # Tier 4 - Легендарное
]

const TIER_NAMES: Array[String] = ["I", "II", "III", "IV"]

const WEAPONS: Dictionary = {
	"pistol": {
		"id": "pistol",
		"name": "Пистолет",
		"type": "ranged",
		"damage": 12.0,
		"cooldown": 0.85,
		"range": 330.0,
		"proj_speed": 640.0,
		"proj_count": 1,
		"spread": 0.06,
		"pierce": 1,
		"knockback": 110.0,
		"price": 15,
		"color": Color("#cbd5e1"),
		"desc": "Надёжный одиночный выстрел с пробитием."
	},
	"smg": {
		"id": "smg",
		"name": "ПП-Стрелок",
		"type": "ranged",
		"damage": 5.5,
		"cooldown": 0.24,
		"range": 290.0,
		"proj_speed": 680.0,
		"proj_count": 1,
		"spread": 0.22,
		"pierce": 0,
		"knockback": 55.0,
		"price": 20,
		"color": Color("#38bdf8"),
		"desc": "Очень высокая скорострельность."
	},
	"shotgun": {
		"id": "shotgun",
		"name": "Дробовик",
		"type": "ranged",
		"damage": 7.0,
		"cooldown": 1.15,
		"range": 250.0,
		"proj_speed": 580.0,
		"proj_count": 5,
		"spread": 0.45,
		"pierce": 1,
		"knockback": 160.0,
		"price": 24,
		"color": Color("#fb923c"),
		"desc": "Веер из 5 дробин с сильным отбрасыванием."
	},
	"knife": {
		"id": "knife",
		"name": "Боевой нож",
		"type": "melee",
		"damage": 14.0,
		"cooldown": 0.62,
		"range": 135.0,
		"proj_speed": 0.0,
		"proj_count": 1,
		"spread": 0.0,
		"pierce": 3,
		"knockback": 130.0,
		"price": 16,
		"color": Color("#e2e8f0"),
		"desc": "Быстрый выпад ближнего боя с бонусом к криту."
	},
	"laser": {
		"id": "laser",
		"name": "Лазер-пушка",
		"type": "ranged",
		"damage": 28.0,
		"cooldown": 1.55,
		"range": 410.0,
		"proj_speed": 900.0,
		"proj_count": 1,
		"spread": 0.02,
		"pierce": 3,
		"knockback": 140.0,
		"price": 28,
		"color": Color("#c084fc"),
		"desc": "Мощный луч, прошивающий толпу врагов."
	},
	"flame": {
		"id": "flame",
		"name": "Огнемёт",
		"type": "ranged",
		"damage": 6.5,
		"cooldown": 0.30,
		"range": 220.0,
		"proj_speed": 430.0,
		"proj_count": 2,
		"spread": 0.35,
		"pierce": 2,
		"knockback": 40.0,
		"price": 26,
		"color": Color("#f97316"),
		"desc": "Поток искр на средней дистанции."
	},
}

const ITEMS: Array[Dictionary] = [
	{
		"id": "coffee",
		"name": "Двойной эспрессо",
		"price": 18,
		"stats": {"attack_speed_pct": 12.0, "damage_pct": -3.0},
		"desc": "+12% Скорость атаки, -3% Урон"
	},
	{
		"id": "helmet",
		"name": "Железный шлем",
		"price": 20,
		"stats": {"armor": 2.0, "max_hp": 4.0, "speed": -10.0},
		"desc": "+2 Броня, +4 Макс. ОЗ, -10 Скорость"
	},
	{
		"id": "sneakers",
		"name": "Кроссовки бегуна",
		"price": 18,
		"stats": {"speed": 26.0, "dodge": 4.0},
		"desc": "+26 Скорость, +4% Уклонение"
	},
	{
		"id": "bandage",
		"name": "Аптечка",
		"price": 19,
		"stats": {"hp_regen": 1.5, "max_hp": 5.0},
		"desc": "+1.5 Реген ОЗ/с, +5 Макс. ОЗ"
	},
	{
		"id": "glasses",
		"name": "Очки снайпера",
		"price": 22,
		"stats": {"crit_chance": 8.0, "damage_pct": 6.0},
		"desc": "+8% Крит, +6% Урон"
	},
	{
		"id": "magnet",
		"name": "Неодимовый магнит",
		"price": 16,
		"stats": {"pickup_range": 45.0, "harvesting": 4.0},
		"desc": "+45 Радиус сбора, +4 Сбор урожая"
	},
	{
		"id": "steroid",
		"name": "Тяжёлая гиря",
		"price": 24,
		"stats": {"damage_pct": 14.0, "max_hp": 3.0, "dodge": -3.0},
		"desc": "+14% Урон, +3 Макс. ОЗ, -3% Уклонение"
	},
	{
		"id": "clover",
		"name": "Клевер удачи",
		"price": 20,
		"stats": {"dodge": 7.0, "harvesting": 5.0},
		"desc": "+7% Уклонение, +5 Сбор урожая"
	},
	{
		"id": "vest",
		"name": "Бронежилет",
		"price": 25,
		"stats": {"armor": 3.0, "max_hp": 8.0},
		"desc": "+3 Броня, +8 Макс. ОЗ"
	},
	{
		"id": "energy_drink",
		"name": "Энергетик",
		"price": 21,
		"stats": {"attack_speed_pct": 10.0, "speed": 18.0},
		"desc": "+10% Скорость атаки, +18 Скорость"
	},
]

const LEVEL_UPGRADES: Array[Dictionary] = [
	{"name": "Макс. здоровье", "stat": "max_hp", "value": 6.0, "desc": "+6 к макс. ОЗ"},
	{"name": "Урон", "stat": "damage_pct", "value": 10.0, "desc": "+10% к урону"},
	{"name": "Скорость атаки", "stat": "attack_speed_pct", "value": 10.0, "desc": "+10% к скорости атаки"},
	{"name": "Регенерация", "stat": "hp_regen", "value": 1.2, "desc": "+1.2 ОЗ в секунду"},
	{"name": "Броня", "stat": "armor", "value": 2.0, "desc": "+2 к броне"},
	{"name": "Скорость бега", "stat": "speed", "value": 20.0, "desc": "+20 к скорости"},
	{"name": "Шанс крита", "stat": "crit_chance", "value": 6.0, "desc": "+6% к шансу крита"},
	{"name": "Уклонение", "stat": "dodge", "value": 5.0, "desc": "+5% к уклонению"},
	{"name": "Сбор урожая", "stat": "harvesting", "value": 6.0, "desc": "+6 материалов в конце волны"},
]

const ENEMIES: Dictionary = {
	"chaser": {
		"name": "Слизень",
		"hp": 16.0,
		"speed": 105.0,
		"damage": 4.0,
		"radius": 16.0,
		"color": Color("#ef4444"),
		"xp": 2,
		"ranged": false
	},
	"fast": {
		"name": "Бегун",
		"hp": 11.0,
		"speed": 165.0,
		"damage": 4.0,
		"radius": 13.0,
		"color": Color("#f97316"),
		"xp": 2,
		"ranged": false
	},
	"shooter": {
		"name": "Плеватель",
		"hp": 18.0,
		"speed": 85.0,
		"damage": 5.0,
		"radius": 16.0,
		"color": Color("#a855f7"),
		"xp": 3,
		"ranged": true,
		"fire_cd": 2.3
	},
	"tank": {
		"name": "Громила",
		"hp": 52.0,
		"speed": 72.0,
		"damage": 8.0,
		"radius": 24.0,
		"color": Color("#dc2626"),
		"xp": 6,
		"ranged": false
	},
	"boss": {
		"name": "Мега-Жук",
		"hp": 420.0,
		"speed": 98.0,
		"damage": 12.0,
		"radius": 38.0,
		"color": Color("#991b1b"),
		"xp": 40,
		"ranged": true,
		"fire_cd": 1.6,
		"boss": true
	},
}

static func get_weapon_stats(weapon_id: String, tier: int) -> Dictionary:
	var base: Dictionary = WEAPONS[weapon_id].duplicate(true)
	var mult: float = 1.0 + (tier - 1) * 0.42
	base["tier"] = tier
	base["damage"] = snappedf(base["damage"] * mult, 0.1)
	base["cooldown"] = snappedf(maxf(0.10, base["cooldown"] * pow(0.91, tier - 1)), 0.01)
	base["price"] = int(round(base["price"] * pow(1.75, tier - 1)))
	return base

static func get_wave_duration(wave: int) -> float:
	if wave >= 10:
		return 55.0
	return minf(22.0 + (wave - 1) * 4.0, 48.0)

static func get_wave_pool(wave: int) -> Array[String]:
	if wave == 1:
		return ["chaser", "chaser", "fast"]
	elif wave == 2:
		return ["chaser", "chaser", "fast", "shooter"]
	elif wave <= 4:
		return ["chaser", "fast", "fast", "shooter", "tank"]
	else:
		return ["chaser", "fast", "shooter", "shooter", "tank"]
