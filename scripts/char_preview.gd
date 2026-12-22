class_name CharPreview
extends Control

var body_color: Color = Color("#e2b879")
var hat_type: String = "bandana"
var locked: bool = false
var avatar_scale: float = 0.92

func setup(p_color: Color, p_hat: String, p_locked: bool = false, p_scale: float = 0.92) -> void:
	body_color = p_color
	hat_type = p_hat
	locked = p_locked
	avatar_scale = p_scale
	custom_minimum_size = Vector2(56 * (p_scale / 0.92), 60 * (p_scale / 0.92))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func _draw() -> void:
	var c := Vector2(size.x * 0.5, size.y * 0.62)
	var col := Color(0.35, 0.38, 0.45) if locked else body_color
	Player.draw_potato_avatar(self, c, avatar_scale, col, hat_type, 1.0, 0.0)
