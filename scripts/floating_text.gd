class_name FloatingText
extends Node2D

var text: String = ""
var color: Color = Color.WHITE
var velocity: Vector2 = Vector2(0.0, -52.0)
var lifetime: float = 0.65
var _age: float = 0.0
var _font: Font = ThemeDB.fallback_font
var _font_size: int = 18

func setup(p_text: String, p_color: Color = Color.WHITE, p_size: int = 18) -> void:
	text = p_text
	color = p_color
	_font_size = p_size
	velocity = Vector2(randf_range(-18.0, 18.0), -58.0)

func _process(delta: float) -> void:
	_age += delta
	position += velocity * delta
	velocity.y *= 0.94
	if _age >= lifetime:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var alpha: float = clampf(1.0 - (_age / lifetime), 0.0, 1.0)
	var draw_col := Color(color.r, color.g, color.b, alpha)
	var shadow_col := Color(0.0, 0.0, 0.0, alpha * 0.85)
	var size_vec: Vector2 = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, _font_size)
	var pos := Vector2(-size_vec.x * 0.5, 0.0)
	draw_string(_font, pos + Vector2(1.5, 1.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size, shadow_col)
	draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size, draw_col)
