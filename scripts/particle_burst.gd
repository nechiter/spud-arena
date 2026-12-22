class_name ParticleBurst
extends Node2D

var _particles: Array[Dictionary] = []
var _ring_radius: float = 0.0
var _ring_max: float = 0.0
var _ring_color: Color = Color.TRANSPARENT
var _age: float = 0.0
var _duration: float = 0.35

func setup(p_color: Color, p_count: int = 8, p_speed: float = 160.0, p_size: float = 4.0, p_ring_max: float = 0.0) -> void:
	var low_fx: bool = bool(SaveManager.get_setting("low_fx", false))
	var count: int = maxi(2, p_count / 2) if low_fx else p_count
	_ring_max = p_ring_max
	_ring_color = p_color
	_duration = 0.32 if p_ring_max > 0.0 else 0.28
	for i in range(count):
		var ang: float = randf() * TAU
		var spd: float = p_speed * randf_range(0.35, 1.05)
		_particles.append({
			"pos": Vector2.ZERO,
			"vel": Vector2.from_angle(ang) * spd,
			"size": p_size * randf_range(0.6, 1.25),
			"col": p_color,
		})

func _process(delta: float) -> void:
	_age += delta
	if _age >= _duration:
		queue_free()
		return
	var t: float = _age / _duration
	_ring_radius = _ring_max * (1.0 - (1.0 - t) * (1.0 - t))
	for pt in _particles:
		pt["pos"] += pt["vel"] * delta
		pt["vel"] *= 0.90
	queue_redraw()

func _draw() -> void:
	var alpha: float = clampf(1.0 - (_age / _duration), 0.0, 1.0)
	if _ring_max > 0.0:
		draw_arc(Vector2.ZERO, _ring_radius, 0.0, TAU, 28, Color(_ring_color.r, _ring_color.g, _ring_color.b, alpha * 0.85), 4.0)
		draw_circle(Vector2.ZERO, _ring_radius * 0.85, Color(_ring_color.r, _ring_color.g, _ring_color.b, alpha * 0.25))
	for pt in _particles:
		var c: Color = pt["col"]
		draw_circle(pt["pos"], float(pt["size"]) * (0.4 + 0.6 * alpha), Color(c.r, c.g, c.b, alpha))
