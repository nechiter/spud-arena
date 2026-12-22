class_name Minimap
extends Control
## Компактный радар для бесконечной карты: показывает биом, врагов, боссов/элиту, ящики и алтари исцеления.

const RADAR_RANGE: float = 1150.0

var main_ref: Node = null

func _ready() -> void:
	custom_minimum_size = Vector2(114, 114)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_delta: float) -> void:
	if visible:
		queue_redraw()

func _draw() -> void:
	if main_ref == null or not is_instance_valid(main_ref):
		return
	var player: Node2D = main_ref.get_player()
	if not is_instance_valid(player):
		return

	var r: float = minf(size.x, size.y) * 0.5 - 3.0
	var c := size * 0.5
	var ppos: Vector2 = player.global_position
	var biome: String = GameData.get_biome_at(ppos)
	var bg_col: Color = Color(0.08, 0.14, 0.09, 0.72) if biome == "meadow" else (Color(0.18, 0.12, 0.07, 0.72) if biome == "canyon" else Color(0.10, 0.09, 0.13, 0.76))
	draw_circle(c, r, bg_col)
	draw_arc(c, r, 0.0, TAU, 32, Color(1, 1, 1, 0.25), 2.0)
	draw_arc(c, r * 0.5, 0.0, TAU, 24, Color(1, 1, 1, 0.09), 1.2)

	# Алтари
	for s in get_tree().get_nodes_in_group("world_shrines"):
		if not is_instance_valid(s):
			continue
		var rel: Vector2 = (s.global_position - ppos) / RADAR_RANGE
		if rel.length() > 0.94:
			rel = rel.normalized() * 0.94
		draw_circle(c + rel * r, 3.8, Color("#38bdf8"))

	# Ящики и магниты
	if main_ref.pickups_layer != null:
		for pk in main_ref.pickups_layer.get_children():
			if not is_instance_valid(pk):
				continue
			if pk.kind == "crate" or pk.kind == "legendary_crate" or pk.kind == "magnet":
				var rel: Vector2 = (pk.global_position - ppos) / RADAR_RANGE
				if rel.length() > 0.94:
					rel = rel.normalized() * 0.94
				var col := Color("#fde047") if pk.kind == "legendary_crate" else (Color("#f59e0b") if pk.kind == "crate" else Color("#c084fc"))
				draw_circle(c + rel * r, 3.5, col)

	# Враги
	for e in main_ref.get_enemies():
		if not is_instance_valid(e) or e.is_spawning:
			continue
		var rel: Vector2 = (e.global_position - ppos) / RADAR_RANGE
		if rel.length() > 0.96:
			if not (e.is_boss or e.is_elite):
				continue
			rel = rel.normalized() * 0.96
		if e.is_boss:
			draw_circle(c + rel * r, 5.0, Color("#ef4444"))
			draw_arc(c + rel * r, 5.8, 0.0, TAU, 10, Color("#fde047"), 1.5)
		elif e.is_elite:
			draw_circle(c + rel * r, 4.2, Color("#facc15"))
		else:
			draw_circle(c + rel * r, 2.1, Color(0.95, 0.30, 0.30, 0.80))

	# Игрок
	draw_circle(c, 3.8, Color("#4ade80"))
	draw_arc(c, 4.2, 0.0, TAU, 12, Color.WHITE, 1.2)
