class_name LightningArc
extends Node2D
## Зигзагообразная цепная молния для Тесла-катушки, Жезла бури и Молота Грома.

var _points: PackedVector2Array = PackedVector2Array()
var _color: Color = Color("#7dd3fc")
var _age: float = 0.0
var _duration: float = 0.16

func setup(p_points: Array, p_color: Color = Color("#7dd3fc")) -> void:
	_color = p_color
	_points = PackedVector2Array()
	for i in range(p_points.size() - 1):
		var a: Vector2 = p_points[i]
		var b: Vector2 = p_points[i + 1]
		var segs: int = 4
		for s in range(segs):
			var t: float = float(s) / float(segs)
			var p: Vector2 = a.lerp(b, t)
			if s > 0:
				p += Vector2(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))
			_points.append(p)
	if not p_points.is_empty():
		_points.append(p_points[p_points.size() - 1])
	queue_redraw()

func _process(delta: float) -> void:
	_age += delta
	if _age >= _duration:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	if _points.size() < 2:
		return
	var a: float = clampf(1.0 - (_age / _duration), 0.0, 1.0)
	draw_polyline(_points, Color(_color.r, _color.g, _color.b, a * 0.48), 9.0)
	draw_polyline(_points, Color(_color.r, _color.g, _color.b, a * 0.95), 4.0)
	draw_polyline(_points, Color(1, 1, 1, a), 1.8)
