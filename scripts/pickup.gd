class_name Pickup
extends Node2D

# kind: "material" | "heal" | "crate" | "legendary_crate"
var kind: String = "material"
var value: int = 1
var force_magnet: bool = false
var _speed: float = 0.0
var _pulse: float = 0.0

func setup(p_pos: Vector2, p_value: int, p_kind: String = "material") -> void:
	global_position = p_pos
	value = p_value
	kind = p_kind
	_pulse = randf() * TAU

func tick_pickup(delta: float, player: Node2D, main: Node) -> bool:
	_pulse += delta * 6.0
	var to_p: Vector2 = player.global_position - global_position
	var dist: float = to_p.length()

	var pull_range: float = player.pickup_range * (1.35 if kind.ends_with("crate") else 1.0)
	if force_magnet or dist <= pull_range:
		_speed = minf(760.0, maxf(290.0, _speed + 1050.0 * delta))
		global_position += (to_p / maxf(0.001, dist)) * _speed * delta

	if dist <= player.body_radius + 16.0:
		if kind == "heal":
			player.heal(float(value))
			AudioManager.play_sfx("heal")
		elif kind == "crate":
			player.heal(3.0)
			if main and main.has_method("on_crate_collected"):
				main.on_crate_collected(false)
			AudioManager.play_sfx("crate")
			AudioManager.vibrate(35)
		elif kind == "legendary_crate":
			player.heal(100.0)
			if main and main.has_method("on_crate_collected"):
				main.on_crate_collected(true)
			AudioManager.play_sfx("crate", 1.15)
			AudioManager.vibrate(55)
		else:
			player.add_materials(value)
			SaveManager.add_stat("total_materials", value)
			AudioManager.play_sfx("pickup")
		queue_free()
		return true

	queue_redraw()
	return false

func _draw() -> void:
	var s: float = 1.0 + sin(_pulse) * 0.12
	match kind:
		"heal":
			draw_circle(Vector2.ZERO, 9.0 * s, Color("#22c55e"))
			draw_rect(Rect2(-5.5, -2.0, 11.0, 4.0), Color.WHITE)
			draw_rect(Rect2(-2.0, -5.5, 4.0, 11.0), Color.WHITE)
		"crate":
			draw_rect(Rect2(-11 * s, -9 * s, 22 * s, 18 * s), Color("#b45309"))
			draw_rect(Rect2(-11 * s, -9 * s, 22 * s, 18 * s), Color("#facc15"), false, 2.2)
			draw_rect(Rect2(-11 * s, -2 * s, 22 * s, 4 * s), Color("#fde047"))
			draw_rect(Rect2(-3 * s, -4 * s, 6 * s, 8 * s), Color("#fef08a"))
		"legendary_crate":
			draw_circle(Vector2.ZERO, 18.0 * s, Color(0.96, 0.62, 0.04, 0.25))
			draw_rect(Rect2(-13 * s, -11 * s, 26 * s, 22 * s), Color("#991b1b"))
			draw_rect(Rect2(-13 * s, -11 * s, 26 * s, 22 * s), Color("#fbbf24"), false, 3.0)
			draw_rect(Rect2(-13 * s, -2.5 * s, 26 * s, 5 * s), Color("#fde047"))
			draw_circle(Vector2.ZERO, 4.5 * s, Color.WHITE)
		_:
			var pts := PackedVector2Array([
				Vector2(0, -7.5 * s),
				Vector2(6.0 * s, 0),
				Vector2(0, 7.5 * s),
				Vector2(-6.0 * s, 0)
			])
			draw_colored_polygon(pts, Color("#4ade80"))
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color("#14532d"), 1.6)
