class_name ArenaFloor
extends Node2D

var arena_rect: Rect2 = Rect2(-680, -440, 1360, 880)
var _props: Array[Dictionary] = []

func generate_decor() -> void:
	_props.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 42077
	for _i in range(70):
		_props.append({
			"pos": Vector2(
				rng.randf_range(arena_rect.position.x + 28, arena_rect.end.x - 28),
				rng.randf_range(arena_rect.position.y + 28, arena_rect.end.y - 28)
			),
			"r": rng.randf_range(3.0, 9.0),
			"kind": rng.randi_range(0, 2),
		})
	queue_redraw()

func _draw() -> void:
	var low_fx: bool = bool(SaveManager.get_setting("low_fx", false))
	# Фон за пределами арены
	draw_rect(arena_rect.grow(640.0), Color("#0b0d14"))
	# Земля арены (тёплый серо-оливковый тон в стиле Brotato)
	draw_rect(arena_rect, Color("#1f242c"))

	if not low_fx:
		# Плиточная сетка
		var step: float = 80.0
		var grid_col := Color(1.0, 1.0, 1.0, 0.032)
		var x: float = arena_rect.position.x
		while x <= arena_rect.end.x:
			draw_line(Vector2(x, arena_rect.position.y), Vector2(x, arena_rect.end.y), grid_col, 1.5)
			x += step
		var y: float = arena_rect.position.y
		while y <= arena_rect.end.y:
			draw_line(Vector2(arena_rect.position.x, y), Vector2(arena_rect.end.x, y), grid_col, 1.5)
			y += step

		# Мелкие камешки и пятна почвы
		for pr in _props:
			var p: Vector2 = pr["pos"]
			var r: float = pr["r"]
			match int(pr["kind"]):
				0:
					draw_circle(p, r, Color("#262d36"))
				1:
					draw_circle(p, r * 0.7, Color("#2e373f"))
				_:
					draw_circle(p, r * 0.55, Color("#2d3d2f"))

		# Декоративные рамки углов и центра
		draw_arc(Vector2.ZERO, 95.0, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 0.045), 2.5)
		draw_rect(arena_rect.grow(6.0), Color(0.96, 0.62, 0.04, 0.16), false, 8.0)

	# Чёткая граница арены
	draw_rect(arena_rect, Color("#d97706"), false, 5.0)
