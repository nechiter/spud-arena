class_name WeaponPreview
extends Control
## Живая иконка оружия для карточек магазина, выбора стартовой пушки, слотов и книги рецептов.

var weapon_id: String = "pistol"
var tier: int = 1

func setup(p_weapon_id: String, p_tier: int = 1, p_min_size: Vector2 = Vector2(56, 44)) -> void:
	weapon_id = p_weapon_id
	tier = clampi(p_tier, 1, 5)
	custom_minimum_size = p_min_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func _draw() -> void:
	if not GameData.WEAPONS.has(weapon_id):
		return
	var c := size * 0.5
	var tcol: Color = GameData.TIER_COLORS[clampi(tier - 1, 0, 4)]
	var bg_alpha: float = 0.24 if tier >= 5 else 0.14
	draw_circle(c, minf(size.x, size.y) * 0.42, Color(tcol.r, tcol.g, tcol.b, bg_alpha))
	WeaponNode.draw_weapon_shape(self, weapon_id, tier, c, -0.32, 1.05)
