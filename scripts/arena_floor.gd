class_name ArenaFloor
extends Node2D

var arena_rect: Rect2 = Rect2(-550, -550, 1100, 1100)

func _draw() -> void:
	# Фон за пределами арены
	draw_rect(arena_rect.grow(500.0), Color("#0b0d13"))
	# Пол арены
	draw_rect(arena_rect, Color("#171b26"))

	# Сетка плиток
	var step: float = 64.0
	var grid_col := Color(1.0, 1.0, 1.0, 0.04)
	var x: float = arena_rect.position.x
	while x <= arena_rect.end.x:
		draw_line(Vector2(x, arena_rect.position.y), Vector2(x, arena_rect.end.y), grid_col, 1.5)
		x += step
	var y: float = arena_rect.position.y
	while y <= arena_rect.end.y:
		draw_line(Vector2(arena_rect.position.x, y), Vector2(arena_rect.end.x, y), grid_col, 1.5)
		y += step

	# Граница арены
	draw_rect(arena_rect, Color("#f59e0b"), false, 5.0)
	draw_rect(arena_rect.grow(6.0), Color(0.96, 0.62, 0.04, 0.22), false, 6.0)
