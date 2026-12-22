extends Node
## Полный справочник контента Spud Arena: классы оружия, персонажи, Опасность 0–5, 14 видов оружия, 22 предмета, враги, достижения.

const MAX_WAVES: int = 20

const TIER_COLORS: Array[Color] = [
	Color("#94a3b8"), # Tier I
	Color("#38bdf8"), # Tier II
	Color("#c084fc"), # Tier III
	Color("#f59e0b"), # Tier IV
]

const TIER_NAMES: Array[String] = ["I", "II", "III", "IV"]

# 9 классов оружия (синергии за 2..6 предметов этого класса)
const WEAPON_CLASSES: Dictionary = {
	"gun": {
		"name_ru": "Огнестрел", "name_en": "Gun",
		"per_stack": {"range_stat": 10.0},
	},
	"blade": {
		"name_ru": "Клинок", "name_en": "Blade",
		"per_stack": {"melee_dmg": 1.0, "life_steal": 1.0},
	},
	"blunt": {
		"name_ru": "Дробящее", "name_en": "Blunt",
		"per_stack": {"armor": 1.0, "max_hp": 2.0, "speed": -5.0},
	},
	"elemental": {
		"name_ru": "Стихия", "name_en": "Elemental",
		"per_stack": {"elemental_dmg": 2.0},
	},
	"explosive": {
		"name_ru": "Взрывное", "name_en": "Explosive",
		"per_stack": {"explosion_size_pct": 10.0},
	},
	"heavy": {
		"name_ru": "Тяжёлое", "name_en": "Heavy",
		"per_stack": {"damage_pct": 5.0},
	},
	"medical": {
		"name_ru": "Медицина", "name_en": "Medical",
		"per_stack": {"hp_regen": 1.0},
	},
	"precise": {
		"name_ru": "Точное", "name_en": "Precise",
		"per_stack": {"crit_chance": 4.0},
	},
	"ethereal": {
		"name_ru": "Эфирное", "name_en": "Ethereal",
		"per_stack": {"dodge": 5.0, "armor": -1.0},
	},
}

const DANGER_LEVELS: Array[Dictionary] = [
	{"level": 0, "hp_mult": 1.00, "dmg_mult": 1.00, "spawn_mult": 1.00, "elites": 0, "double_boss": false, "desc_ru": "Стандарт · Босс на волне 20", "desc_en": "Standard · Boss on wave 20"},
	{"level": 1, "hp_mult": 1.15, "dmg_mult": 1.08, "spawn_mult": 1.10, "elites": 0, "double_boss": false, "desc_ru": "+15% ОЗ врагов, +10% численность", "desc_en": "+15% enemy HP, +10% spawn rate"},
	{"level": 2, "hp_mult": 1.28, "dmg_mult": 1.15, "spawn_mult": 1.18, "elites": 1, "double_boss": false, "desc_ru": "Появляется Элита (Лег. ящик!)", "desc_en": "Elites spawn (Legendary Crate!)"},
	{"level": 3, "hp_mult": 1.42, "dmg_mult": 1.22, "spawn_mult": 1.25, "elites": 1, "double_boss": false, "desc_ru": "+42% ОЗ, сильнее волны и элита", "desc_en": "+42% HP, stronger elites"},
	{"level": 4, "hp_mult": 1.58, "dmg_mult": 1.32, "spawn_mult": 1.32, "elites": 2, "double_boss": false, "desc_ru": "2 Элитных врага за забег", "desc_en": "2 Elites per run"},
	{"level": 5, "hp_mult": 1.75, "dmg_mult": 1.45, "spawn_mult": 1.40, "elites": 2, "double_boss": true, "desc_ru": "2 Босса на волне 20!", "desc_en": "Double Bosses on wave 20!"},
]

const CHARACTERS: Array[Dictionary] = [
	{
		"id": "well_rounded",
		"name_ru": "Универсал", "name_en": "Well-Rounded",
		"body_color": Color("#e2b879"), "hat": "bandana",
		"stats": {"max_hp": 5.0, "speed": 15.0, "harvesting": 8.0},
		"weapons": ["pistol", "knife", "shotgun", "wrench"],
		"desc_ru": "+5 Макс. ОЗ, +15 Скорость, +8 Урожай",
		"desc_en": "+5 Max HP, +15 Speed, +8 Harvesting",
	},
	{
		"id": "brawler",
		"name_ru": "Драчун", "name_en": "Brawler",
		"body_color": Color("#d99b66"), "hat": "headband_blue",
		"stats": {"melee_dmg": 3.0, "attack_speed_pct": 15.0, "dodge": 12.0, "range_stat": -40.0},
		"weapons": ["knife", "sword", "hammer", "ghost_axe"],
		"desc_ru": "+3 Ближ. урон, +15% Скор.атк, +12% Уклон, -40 Дальность",
		"desc_en": "+3 Melee, +15% Atk Spd, +12% Dodge, -40 Range",
	},
	{
		"id": "crazy",
		"name_ru": "Безумец", "name_en": "Crazy",
		"body_color": Color("#f59e0b"), "hat": "mohawk",
		"stats": {"attack_speed_pct": 25.0, "range_stat": 75.0, "dodge": -20.0, "max_hp": -4.0},
		"weapons": ["smg", "pistol", "revolver", "knife"],
		"desc_ru": "+25% Скор.атк, +75 Дальность, -20% Уклон, -4 ОЗ",
		"desc_en": "+25% Atk Spd, +75 Range, -20% Dodge, -4 HP",
	},
	{
		"id": "ranger",
		"name_ru": "Рейнджер", "name_en": "Ranger",
		"body_color": Color("#b4c99a"), "hat": "cap",
		"stats": {"ranged_dmg": 3.0, "range_stat": 50.0, "crit_chance": 8.0, "max_hp": -5.0},
		"weapons": ["shotgun", "revolver", "pistol", "laser"],
		"desc_ru": "+3 Дальн. урон, +50 Дальность, +8% Крит, -5 ОЗ",
		"desc_en": "+3 Ranged, +50 Range, +8% Crit, -5 HP",
	},
	{
		"id": "lucky",
		"name_ru": "Счастливчик", "name_en": "Lucky",
		"body_color": Color("#86efac"), "hat": "clover",
		"stats": {"luck": 45.0, "pickup_range": 45.0, "damage_pct": -10.0, "attack_speed_pct": -10.0},
		"weapons": ["pistol", "medical_gun", "knife", "wrench"],
		"desc_ru": "+45 Удача (ящики и лут!), +45 Сбор, -10% Урон/Скор.атк",
		"desc_en": "+45 Luck (crates & drops!), +45 Pickup, -10% Dmg/Spd",
	},
	{
		"id": "mage",
		"name_ru": "Маг", "name_en": "Mage",
		"body_color": Color("#c4b5fd"), "hat": "wizard",
		"stats": {"elemental_dmg": 5.0, "harvesting": 8.0, "damage_pct": 15.0, "armor": -3.0},
		"weapons": ["wand", "flame", "laser", "rocket"],
		"desc_ru": "+5 Стих. урон, +15% Урон, +8 Урожай, -3 Броня",
		"desc_en": "+5 Elem. Dmg, +15% Dmg, +8 Harvesting, -3 Armor",
	},
	{
		"id": "knight",
		"name_ru": "Рыцарь", "name_en": "Knight",
		"body_color": Color("#cbd5e1"), "hat": "helmet",
		"stats": {"armor": 6.0, "max_hp": 14.0, "melee_dmg": 4.0, "speed": -30.0, "attack_speed_pct": -12.0},
		"weapons": ["sword", "hammer", "knife", "ghost_axe"],
		"desc_ru": "+6 Броня, +14 ОЗ, +4 Ближ. урон, -30 Скорость",
		"desc_en": "+6 Armor, +14 HP, +4 Melee, -30 Speed",
		"unlock_ru": "Достигните волны 10", "unlock_en": "Reach wave 10",
	},
	{
		"id": "vampire",
		"name_ru": "Вампир", "name_en": "Vampire",
		"body_color": Color("#fca5a5"), "hat": "horns",
		"stats": {"life_steal": 14.0, "damage_pct": 15.0, "hp_regen": -4.0, "max_hp": -6.0},
		"weapons": ["ghost_axe", "sword", "medical_gun", "knife"],
		"desc_ru": "+14% Вампиризм, +15% Урон, -4 Реген, -6 ОЗ",
		"desc_en": "+14% Life Steal, +15% Dmg, -4 Regen, -6 HP",
		"unlock_ru": "Убейте 250 врагов", "unlock_en": "Kill 250 enemies",
	},
	{
		"id": "engineer",
		"name_ru": "Инженер", "name_en": "Engineer",
		"body_color": Color("#fde047"), "hat": "goggles",
		"stats": {"engineering": 10.0, "armor": 2.0, "damage_pct": -18.0},
		"weapons": ["wrench", "rocket", "pistol", "flame"],
		"desc_ru": "+10 Инженерия, бесплатная турель, -18% Урон",
		"desc_en": "+10 Engineering, free turret, -18% Dmg",
		"unlock_ru": "Соберите 500 материалов", "unlock_en": "Collect 500 materials",
		"free_turrets": 1,
	},
	{
		"id": "speedy",
		"name_ru": "Спринтер", "name_en": "Speedy",
		"body_color": Color("#7dd3fc"), "hat": "visor",
		"stats": {"speed": 65.0, "dodge": 12.0, "attack_speed_pct": 10.0, "armor": -4.0},
		"weapons": ["smg", "knife", "revolver", "ghost_axe"],
		"desc_ru": "+65 Скорость, +12% Уклон, +10% Скор.атк, -4 Броня",
		"desc_en": "+65 Speed, +12% Dodge, +10% Atk Spd, -4 Armor",
		"unlock_ru": "Уклонитесь 15 раз", "unlock_en": "Dodge 15 attacks",
	},
]

# 14 видов оружия
const WEAPONS: Dictionary = {
	"pistol": {
		"id": "pistol", "name_ru": "Пистолет", "name_en": "Pistol",
		"type": "ranged", "scale_stat": "ranged_dmg", "classes": ["gun"],
		"damage": 12.0, "cooldown": 0.85, "range": 340.0,
		"proj_speed": 660.0, "proj_count": 1, "spread": 0.05,
		"pierce": 1, "knockback": 110.0, "crit_mult": 1.8, "crit_bonus": 0.0,
		"life_steal": 0.0, "burn": 0.0, "explode_radius": 0.0,
		"price": 15, "color": Color("#cbd5e1"), "sfx": "shot_pistol",
		"desc_ru": "Надёжный выстрел с пробитием.", "desc_en": "Reliable piercing shot.",
	},
	"smg": {
		"id": "smg", "name_ru": "ПП-Стрелок", "name_en": "SMG",
		"type": "ranged", "scale_stat": "ranged_dmg", "classes": ["gun"],
		"damage": 5.5, "cooldown": 0.22, "range": 300.0,
		"proj_speed": 700.0, "proj_count": 1, "spread": 0.22,
		"pierce": 0, "knockback": 55.0, "crit_mult": 1.6, "crit_bonus": 0.0,
		"life_steal": 0.0, "burn": 0.0, "explode_radius": 0.0,
		"price": 20, "color": Color("#38bdf8"), "sfx": "shot_smg",
		"desc_ru": "Бешеная скорострельность.", "desc_en": "Blazing fire rate.",
	},
	"shotgun": {
		"id": "shotgun", "name_ru": "Дробовик", "name_en": "Shotgun",
		"type": "ranged", "scale_stat": "ranged_dmg", "classes": ["gun", "heavy"],
		"damage": 6.8, "cooldown": 1.15, "range": 260.0,
		"proj_speed": 600.0, "proj_count": 5, "spread": 0.48,
		"pierce": 1, "knockback": 165.0, "crit_mult": 1.75, "crit_bonus": 0.0,
		"life_steal": 0.0, "burn": 0.0, "explode_radius": 0.0,
		"price": 24, "color": Color("#fb923c"), "sfx": "shot_shotgun",
		"desc_ru": "Веер из 5 дробин с отбрасыванием.", "desc_en": "5-pellet blast with heavy knockback.",
	},
	"revolver": {
		"id": "revolver", "name_ru": "Револьвер", "name_en": "Revolver",
		"type": "ranged", "scale_stat": "ranged_dmg", "classes": ["gun", "precise"],
		"damage": 22.0, "cooldown": 1.05, "range": 380.0,
		"proj_speed": 800.0, "proj_count": 1, "spread": 0.03,
		"pierce": 0, "knockback": 150.0, "crit_mult": 2.2, "crit_bonus": 10.0,
		"life_steal": 0.0, "burn": 0.0, "explode_radius": 0.0,
		"price": 22, "color": Color("#fde047"), "sfx": "shot_pistol",
		"desc_ru": "Мощный выстрел с +10% критом.", "desc_en": "High-impact shot with +10% crit.",
	},
	"laser": {
		"id": "laser", "name_ru": "Лазер-пушка", "name_en": "Laser Gun",
		"type": "ranged", "scale_stat": "ranged_dmg", "classes": ["gun", "elemental"],
		"damage": 28.0, "cooldown": 1.48, "range": 440.0,
		"proj_speed": 940.0, "proj_count": 1, "spread": 0.01,
		"pierce": 4, "knockback": 135.0, "crit_mult": 2.0, "crit_bonus": 5.0,
		"life_steal": 0.0, "burn": 0.0, "explode_radius": 0.0,
		"price": 28, "color": Color("#c084fc"), "sfx": "shot_laser",
		"desc_ru": "Пробивает до 5 врагов насквозь.", "desc_en": "Pierces up to 5 enemies.",
	},
	"rocket": {
		"id": "rocket", "name_ru": "Ракетница", "name_en": "Rocket Launcher",
		"type": "ranged", "scale_stat": "ranged_dmg", "classes": ["gun", "explosive", "heavy"],
		"damage": 30.0, "cooldown": 1.75, "range": 420.0,
		"proj_speed": 500.0, "proj_count": 1, "spread": 0.04,
		"pierce": 0, "knockback": 220.0, "crit_mult": 1.75, "crit_bonus": 0.0,
		"life_steal": 0.0, "burn": 0.0, "explode_radius": 92.0,
		"price": 32, "color": Color("#f43f5e"), "sfx": "shot_shotgun",
		"desc_ru": "Взрыв по области при попадании.", "desc_en": "Explodes in an area on hit.",
	},
	"flame": {
		"id": "flame", "name_ru": "Огнемёт", "name_en": "Flamethrower",
		"type": "ranged", "scale_stat": "elemental_dmg", "classes": ["elemental", "heavy"],
		"damage": 6.0, "cooldown": 0.25, "range": 240.0,
		"proj_speed": 420.0, "proj_count": 2, "spread": 0.36,
		"pierce": 3, "knockback": 35.0, "crit_mult": 1.5, "crit_bonus": 0.0,
		"life_steal": 0.0, "burn": 4.0, "explode_radius": 0.0,
		"price": 26, "color": Color("#f97316"), "sfx": "shot_flame",
		"desc_ru": "Поджигает врагов на 3 секунды.", "desc_en": "Burns enemies over 3 seconds.",
	},
	"wand": {
		"id": "wand", "name_ru": "Жезл огня", "name_en": "Fire Wand",
		"type": "ranged", "scale_stat": "elemental_dmg", "classes": ["elemental"],
		"damage": 14.0, "cooldown": 0.85, "range": 350.0,
		"proj_speed": 580.0, "proj_count": 1, "spread": 0.06,
		"pierce": 1, "knockback": 80.0, "crit_mult": 1.8, "crit_bonus": 4.0,
		"life_steal": 0.0, "burn": 6.0, "explode_radius": 45.0,
		"price": 20, "color": Color("#fb7185"), "sfx": "shot_flame",
		"desc_ru": "Огненная сфера с поджогом.", "desc_en": "Fireball bolt with burn.",
	},
	"medical_gun": {
		"id": "medical_gun", "name_ru": "Мед-пушка", "name_en": "Medical Gun",
		"type": "ranged", "scale_stat": "ranged_dmg", "classes": ["gun", "medical"],
		"damage": 9.5, "cooldown": 0.65, "range": 340.0,
		"proj_speed": 680.0, "proj_count": 1, "spread": 0.05,
		"pierce": 0, "knockback": 80.0, "crit_mult": 1.7, "crit_bonus": 0.0,
		"life_steal": 12.0, "burn": 0.0, "explode_radius": 0.0,
		"price": 22, "color": Color("#4ade80"), "sfx": "shot_pistol",
		"desc_ru": "+12% шанс лечения при попадании.", "desc_en": "+12% heal chance on hit.",
	},
	"knife": {
		"id": "knife", "name_ru": "Боевой нож", "name_en": "Combat Knife",
		"type": "melee", "melee_style": "thrust", "scale_stat": "melee_dmg", "classes": ["blade", "precise"],
		"damage": 14.0, "cooldown": 0.58, "range": 145.0,
		"proj_speed": 0.0, "proj_count": 1, "spread": 0.0,
		"pierce": 3, "knockback": 125.0, "crit_mult": 2.3, "crit_bonus": 15.0,
		"life_steal": 0.0, "burn": 0.0, "explode_radius": 0.0,
		"price": 16, "color": Color("#e2e8f0"), "sfx": "shot_melee",
		"desc_ru": "Быстрый выпад, +15% крит (x2.3).", "desc_en": "Fast thrust, +15% crit (x2.3).",
	},
	"sword": {
		"id": "sword", "name_ru": "Меч", "name_en": "Sword",
		"type": "melee", "melee_style": "sweep", "scale_stat": "melee_dmg", "classes": ["blade", "heavy"],
		"damage": 24.0, "cooldown": 0.92, "range": 175.0,
		"proj_speed": 0.0, "proj_count": 1, "spread": 0.0,
		"pierce": 8, "knockback": 160.0, "crit_mult": 1.9, "crit_bonus": 5.0,
		"life_steal": 0.0, "burn": 0.0, "explode_radius": 0.0,
		"price": 24, "color": Color("#93c5fd"), "sfx": "shot_melee",
		"desc_ru": "Широкий рубящий взмах по толпе.", "desc_en": "Wide cleave sweep through hordes.",
	},
	"hammer": {
		"id": "hammer", "name_ru": "Молот", "name_en": "Hammer",
		"type": "melee", "melee_style": "sweep", "scale_stat": "melee_dmg", "classes": ["blunt", "heavy"],
		"damage": 32.0, "cooldown": 1.25, "range": 165.0,
		"proj_speed": 0.0, "proj_count": 1, "spread": 0.0,
		"pierce": 10, "knockback": 290.0, "crit_mult": 1.8, "crit_bonus": 0.0,
		"life_steal": 0.0, "burn": 0.0, "explode_radius": 0.0,
		"price": 25, "color": Color("#94a3b8"), "sfx": "explosion",
		"desc_ru": "Огромный урон и отбрасывание.", "desc_en": "Massive damage and knockback.",
	},
	"ghost_axe": {
		"id": "ghost_axe", "name_ru": "Призр. топор", "name_en": "Ghost Axe",
		"type": "melee", "melee_style": "sweep", "scale_stat": "melee_dmg", "classes": ["blade", "ethereal"],
		"damage": 20.0, "cooldown": 0.85, "range": 160.0,
		"proj_speed": 0.0, "proj_count": 1, "spread": 0.0,
		"pierce": 6, "knockback": 150.0, "crit_mult": 2.0, "crit_bonus": 8.0,
		"life_steal": 5.0, "burn": 0.0, "explode_radius": 0.0,
		"price": 23, "color": Color("#5eead4"), "sfx": "shot_melee",
		"desc_ru": "Эфирный класс (+уклонение) и вампиризм.", "desc_en": "Ethereal (+dodge) with life steal.",
	},
	"wrench": {
		"id": "wrench", "name_ru": "Гаечный ключ", "name_en": "Wrench",
		"type": "melee", "melee_style": "thrust", "scale_stat": "melee_dmg", "classes": ["blunt"],
		"damage": 13.0, "cooldown": 0.88, "range": 135.0,
		"proj_speed": 0.0, "proj_count": 1, "spread": 0.0,
		"pierce": 3, "knockback": 150.0, "crit_mult": 1.6, "crit_bonus": 0.0,
		"life_steal": 0.0, "burn": 0.0, "explode_radius": 0.0,
		"spawns_turret": true,
		"price": 21, "color": Color("#facc15"), "sfx": "shot_melee",
		"desc_ru": "Ставит авто-турель (скейл от Инженерии).", "desc_en": "Spawns an auto-turret (Engineering scaling).",
	},
}

# 22 предмета магазина и ящиков
const ITEMS: Array[Dictionary] = [
	{"id": "coffee", "tier": 1, "name_ru": "Двойной эспрессо", "name_en": "Double Espresso", "price": 18, "stats": {"attack_speed_pct": 12.0, "damage_pct": -3.0}},
	{"id": "helmet", "tier": 1, "name_ru": "Железный шлем", "name_en": "Iron Helmet", "price": 20, "stats": {"armor": 2.0, "max_hp": 4.0, "speed": -10.0}},
	{"id": "sneakers", "tier": 1, "name_ru": "Кроссовки бегуна", "name_en": "Runner Shoes", "price": 18, "stats": {"speed": 26.0, "dodge": 4.0}},
	{"id": "bandage", "tier": 1, "name_ru": "Аптечка", "name_en": "Medkit", "price": 19, "stats": {"hp_regen": 1.8, "max_hp": 4.0}},
	{"id": "glasses", "tier": 2, "name_ru": "Очки снайпера", "name_en": "Sniper Glasses", "price": 24, "stats": {"crit_chance": 8.0, "range_stat": 30.0}},
	{"id": "magnet", "tier": 1, "name_ru": "Неод. магнит", "name_en": "Neo Magnet", "price": 16, "stats": {"pickup_range": 50.0, "harvesting": 5.0}},
	{"id": "dumbbell", "tier": 2, "name_ru": "Тяжёлая гиря", "name_en": "Heavy Dumbbell", "price": 26, "stats": {"damage_pct": 14.0, "melee_dmg": 2.0, "dodge": -3.0}},
	{"id": "clover", "tier": 2, "name_ru": "Клевер удачи", "name_en": "Lucky Clover", "price": 22, "stats": {"luck": 20.0, "dodge": 5.0, "harvesting": 4.0}},
	{"id": "vest", "tier": 2, "name_ru": "Бронежилет", "name_en": "Flak Vest", "price": 26, "stats": {"armor": 3.0, "max_hp": 8.0}},
	{"id": "energy", "tier": 1, "name_ru": "Энергетик", "name_en": "Energy Drink", "price": 20, "stats": {"attack_speed_pct": 10.0, "speed": 18.0}},
	{"id": "fang", "tier": 2, "name_ru": "Клык вампира", "name_en": "Vampire Fang", "price": 25, "stats": {"life_steal": 6.0, "damage_pct": 5.0, "hp_regen": -1.0}},
	{"id": "scope", "tier": 2, "name_ru": "Коллиматор", "name_en": "Red Dot Scope", "price": 24, "stats": {"ranged_dmg": 3.0, "crit_chance": 5.0}},
	{"id": "torch", "tier": 2, "name_ru": "Огненное ядро", "name_en": "Ember Core", "price": 25, "stats": {"elemental_dmg": 4.0, "explosion_size_pct": 12.0}},
	{"id": "dynamite", "tier": 3, "name_ru": "Динамит", "name_en": "Dynamite", "price": 32, "stats": {"explosion_size_pct": 25.0, "damage_pct": 10.0}},
	{"id": "gearbox", "tier": 2, "name_ru": "Шестерёнки", "name_en": "Gearbox", "price": 23, "stats": {"engineering": 6.0, "armor": 1.0}},
	{"id": "xp_book", "tier": 2, "name_ru": "Книга знаний", "name_en": "Tome of Wisdom", "price": 22, "stats": {"xp_gain_pct": 20.0, "harvesting": 4.0}},
	{"id": "fertilizer", "tier": 1, "name_ru": "Удобрение", "name_en": "Fertilizer", "price": 17, "stats": {"harvesting": 10.0, "max_hp": -2.0}},
	{"id": "wings", "tier": 3, "name_ru": "Крылья ветра", "name_en": "Wind Wings", "price": 34, "stats": {"dodge": 10.0, "speed": 35.0, "armor": -1.0}},
	{"id": "crown", "tier": 4, "name_ru": "Золотая корона", "name_en": "Golden Crown", "price": 52, "stats": {"damage_pct": 20.0, "luck": 30.0, "harvesting": 14.0, "max_hp": 10.0}},
	{"id": "titan_plate", "tier": 4, "name_ru": "Титановые латы", "name_en": "Titan Plate", "price": 50, "stats": {"armor": 6.0, "max_hp": 22.0, "hp_regen": 2.5}},
	{"id": "focus_lens", "tier": 3, "name_ru": "Кристалл фокуса", "name_en": "Focus Crystal", "price": 36, "stats": {"crit_chance": 14.0, "attack_speed_pct": 14.0}},
	{"id": "blood_chalice", "tier": 4, "name_ru": "Чаша крови", "name_en": "Blood Chalice", "price": 54, "stats": {"life_steal": 12.0, "melee_dmg": 5.0, "ranged_dmg": 4.0, "max_hp": 8.0}},
]

const LEVEL_UPGRADES: Array[Dictionary] = [
	{"stat": "max_hp", "base": 5.0},
	{"stat": "hp_regen", "base": 1.2},
	{"stat": "life_steal", "base": 3.0},
	{"stat": "melee_dmg", "base": 2.0},
	{"stat": "ranged_dmg", "base": 1.5},
	{"stat": "elemental_dmg", "base": 2.0},
	{"stat": "damage_pct", "base": 8.0},
	{"stat": "attack_speed_pct", "base": 8.0},
	{"stat": "crit_chance", "base": 5.0},
	{"stat": "armor", "base": 1.5},
	{"stat": "dodge", "base": 4.0},
	{"stat": "speed", "base": 18.0},
	{"stat": "luck", "base": 8.0},
	{"stat": "harvesting", "base": 6.0},
	{"stat": "engineering", "base": 3.0},
	{"stat": "range_stat", "base": 25.0},
]

const ENEMIES: Dictionary = {
	"chaser": {
		"hp": 15.0, "speed": 106.0, "damage": 4.0, "radius": 16.0,
		"color": Color("#ef4444"), "xp": 2, "ranged": false,
	},
	"fast": {
		"hp": 10.0, "speed": 172.0, "damage": 4.0, "radius": 13.0,
		"color": Color("#f97316"), "xp": 2, "ranged": false,
	},
	"shooter": {
		"hp": 17.0, "speed": 84.0, "damage": 5.0, "radius": 16.0,
		"color": Color("#a855f7"), "xp": 3, "ranged": true, "fire_cd": 2.4,
	},
	"tank": {
		"hp": 52.0, "speed": 72.0, "damage": 8.0, "radius": 24.0,
		"color": Color("#dc2626"), "xp": 5, "ranged": false,
	},
	"charger": {
		"hp": 26.0, "speed": 96.0, "damage": 7.0, "radius": 18.0,
		"color": Color("#ec4899"), "xp": 4, "ranged": false, "charger": true,
	},
	"elite": {
		"hp": 230.0, "speed": 108.0, "damage": 10.0, "radius": 31.0,
		"color": Color("#eab308"), "xp": 22, "ranged": true, "fire_cd": 2.0,
		"charger": true, "elite": true,
	},
	"boss": {
		"hp": 680.0, "speed": 102.0, "damage": 13.0, "radius": 42.0,
		"color": Color("#991b1b"), "xp": 50, "ranged": true, "fire_cd": 1.6,
		"charger": true, "boss": true,
	},
}

const ACHIEVEMENTS: Array[Dictionary] = [
	{"id": "first_blood", "name_ru": "Первая кровь", "name_en": "First Blood", "desc_ru": "Убейте 1 врага", "desc_en": "Kill 1 enemy", "stat": "total_kills", "goal": 1},
	{"id": "slayer_250", "name_ru": "Охотник", "name_en": "Slayer", "desc_ru": "Убейте 250 врагов (откр. Вампир)", "desc_en": "Kill 250 enemies (Unlocks Vampire)", "stat": "total_kills", "goal": 250},
	{"id": "slayer_1000", "name_ru": "Истребитель", "name_en": "Exterminator", "desc_ru": "Убейте 1000 врагов", "desc_en": "Kill 1000 enemies", "stat": "total_kills", "goal": 1000},
	{"id": "wave_5", "name_ru": "Разминка", "name_en": "Warmup", "desc_ru": "Дойдите до волны 5", "desc_en": "Reach Wave 5", "stat": "best_wave", "goal": 5},
	{"id": "wave_10", "name_ru": "Ветеран", "name_en": "Veteran", "desc_ru": "Дойдите до волны 10 (откр. Рыцарь)", "desc_en": "Reach Wave 10 (Unlocks Knight)", "stat": "best_wave", "goal": 10},
	{"id": "wave_20", "name_ru": "Чемпион арены", "name_en": "Arena Champion", "desc_ru": "Выиграйте забег (Волна 20)", "desc_en": "Win a run (Wave 20)", "stat": "wins", "goal": 1},
	{"id": "danger_3", "name_ru": "Смельчак", "name_en": "Daredevil", "desc_ru": "Пройдите Опасность 3", "desc_en": "Clear Danger 3", "stat": "max_danger_cleared", "goal": 3},
	{"id": "danger_5", "name_ru": "Легенда D5", "name_en": "D5 Legend", "desc_ru": "Пройдите Опасность 5", "desc_en": "Clear Danger 5", "stat": "max_danger_cleared", "goal": 5},
	{"id": "lumberjack", "name_ru": "Лесоруб", "name_en": "Lumberjack", "desc_ru": "Срубите 15 деревьев", "desc_en": "Destroy 15 trees", "stat": "total_trees", "goal": 15},
	{"id": "collector_500", "name_ru": "Магнат", "name_en": "Tycoon", "desc_ru": "Соберите 500 материалов (откр. Инженер)", "desc_en": "Collect 500 materials (Unlocks Engineer)", "stat": "total_materials", "goal": 500},
	{"id": "dodger_15", "name_ru": "Тень", "name_en": "Shadow", "desc_ru": "Уклонитесь 15 раз (откр. Спринтер)", "desc_en": "Dodge 15 attacks (Unlocks Speedy)", "stat": "total_dodges", "goal": 15},
	{"id": "merger_5", "name_ru": "Кузнец", "name_en": "Blacksmith", "desc_ru": "Объедините оружие 5 раз", "desc_en": "Merge weapons 5 times", "stat": "total_merges", "goal": 5},
]

static func get_character(char_id: String) -> Dictionary:
	for c in CHARACTERS:
		if c["id"] == char_id:
			return c
	return CHARACTERS[0]

static func get_weapon_stats(weapon_id: String, tier: int) -> Dictionary:
	var base: Dictionary = WEAPONS[weapon_id].duplicate(true)
	var t: int = clampi(tier, 1, 4)
	var dmg_mult: float = 1.0 + (t - 1) * 0.45
	base["tier"] = t
	base["damage"] = snappedf(float(base["damage"]) * dmg_mult, 0.1)
	base["cooldown"] = snappedf(maxf(0.09, float(base["cooldown"]) * pow(0.91, t - 1)), 0.01)
	base["burn"] = snappedf(float(base["burn"]) * (1.0 + (t - 1) * 0.35), 0.1)
	base["price"] = int(roundf(float(base["price"]) * pow(1.75, t - 1)))
	return base

static func get_weapon_sell_price(weapon_id: String, tier: int, wave: int = 1) -> int:
	var st := get_weapon_stats(weapon_id, tier)
	var infl: float = 1.0 + (wave - 1) * 0.06
	return maxi(4, int(roundf(float(st["price"]) * infl * 0.40)))

static func get_wave_duration(wave: int) -> float:
	if wave == MAX_WAVES:
		return 75.0
	if wave > MAX_WAVES:
		return 60.0
	return clampf(20.0 + float(wave - 1) * 2.2, 20.0, 58.0)

static func get_wave_pool(wave: int) -> Array[String]:
	if wave <= 1:
		return ["chaser", "chaser", "fast"]
	elif wave <= 3:
		return ["chaser", "chaser", "fast", "shooter"]
	elif wave <= 6:
		return ["chaser", "fast", "shooter", "tank"]
	elif wave <= 10:
		return ["chaser", "fast", "shooter", "tank", "charger"]
	else:
		return ["chaser", "fast", "shooter", "shooter", "tank", "charger"]

static func compute_class_counts(weapons_data: Array[Dictionary]) -> Dictionary:
	var counts: Dictionary = {}
	for w in weapons_data:
		var wid: String = String(w["id"])
		if not WEAPONS.has(wid):
			continue
		for cls in WEAPONS[wid]["classes"]:
			counts[cls] = int(counts.get(cls, 0)) + 1
	return counts

static func compute_class_bonuses(weapons_data: Array[Dictionary]) -> Dictionary:
	var counts := compute_class_counts(weapons_data)
	var bonus: Dictionary = {}
	for cls in counts.keys():
		var cnt: int = int(counts[cls])
		if cnt >= 2 and WEAPON_CLASSES.has(cls):
			var stacks: int = mini(cnt - 1, 5) # (2)=1 .. (6)=5
			var per: Dictionary = WEAPON_CLASSES[cls]["per_stack"]
			for stat_k in per.keys():
				bonus[stat_k] = float(bonus.get(stat_k, 0.0)) + float(per[stat_k]) * float(stacks)
	return bonus

static func roll_tier(wave: int, luck: float) -> int:
	var luck_factor: float = clampf(luck / 100.0, 0.0, 1.5)
	var p4: float = maxf(0.0, (wave - 6) * 0.015 + luck_factor * 0.06)
	var p3: float = maxf(0.0, (wave - 3) * 0.03 + luck_factor * 0.14)
	var p2: float = clampf(0.18 + wave * 0.025 + luck_factor * 0.22, 0.0, 0.65)
	var r: float = randf()
	if r < p4:
		return 4
	elif r < p4 + p3:
		return 3
	elif r < p4 + p3 + p2:
		return 2
	return 1
