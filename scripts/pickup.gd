class_name Pickup
extends Node2D
## Материалы, лечебные фрукты, ящики (PNG-спрайты), легендарные ящики и магниты со всей карты!

static var _tex_crate: Texture2D
static var _tex_leg_crate: Texture2D

# kind: "material" | "heal" | "crate" | "legendary_crate" | "magnet"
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
	if _tex_crate == null and ResourceLoader.exists("res://assets/textures/crate_normal.png"):
		_tex_crate = load("res://assets/textures/crate_normal.png")
	if _tex_leg_crate == null and ResourceLoader.exists("res://assets/textures/crate_legendary.png"):
		_tex_leg_crate = load("res://assets/textures/crate_legendary.png")

func tick_pickup(delta: float, player: Node2D, main: Node) -> bool:
	_pulse += delta * 6.0
	var to_p: Vector2 = player.global_position - global_position
	var dist: float = to_p.length()

	var pull_range: float = player.pickup_range * (1.35 if kind.ends_with("crate") else 1.0)
	if force_magnet or dist <= pull_range:
		_speed = minf(900.0, maxf(310.0, _speed + 1250.0 * delta))
		global_position += (to_p / maxf(0.001, dist)) * _speed * delta

	if dist <= player.body_radius + 18.0:
		if kind == "heal":
			player.heal(float(value))
			AudioManager.play_sfx("heal")
		elif kind == "magnet":
			AudioManager.play_sfx("magnet_whoosh")
			AudioManager.vibrate(35)
			if main and main.has_method("trigger_world_magnet"):
				main.trigger_world_magnet()
		elif kind == "crate":
			player.heal(4.0)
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
	var s: float = 1.0 + sin(_pulse) * 0.10
	match kind:
		"heal":
			draw_circle(Vector2.ZERO, 12.0 * s, Color(0.13, 0.77, 0.37, 0.25))
			draw_circle(Vector2.ZERO, 9.0 * s, Color("#22c55e"))
			draw_rect(Rect2(-5.5, -2.0, 11.0, 4.0), Color.WHITE)
			draw_rect(Rect2(-2.0, -5.5, 4.0, 11.0), Color.WHITE)
		"magnet":
			draw_circle(Vector2.ZERO, 15.0 * s, Color(0.75, 0.52, 0.99, 0.30))
			draw_arc(Vector2(0, -1), 8.0 * s, 0.0, PI, 14, Color("#c084fc"), 5.0)
			draw_rect(Rect2(-10.5 * s, -9 * s, 5 * s, 9 * s), Color("#ef4444"))
			draw_rect(Rect2(5.5 * s, -9 * s, 5 * s, 9 * s), Color("#38bdf8"))
		"crate":
			if _tex_crate != null:
				var sz: float = 38.0 * s
				draw_texture_rect(_tex_crate, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false)
			else:
				draw_rect(Rect2(-11 * s, -9 * s, 22 * s, 18 * s), Color("#f59e0b"))
		"legendary_crate":
			draw_circle(Vector2.ZERO, 22.0 * s, Color(0.96, 0.62, 0.04, 0.32))
			if _tex_leg_crate != null:
				var lsz: float = 46.0 * s
				draw_texture_rect(_tex_leg_crate, Rect2(-lsz * 0.5, -lsz * 0.5, lsz, lsz), false)
			else:
				draw_rect(Rect2(-13 * s, -11 * s, 26 * s, 22 * s), Color("#ef4444"))
		_:
			var pts := PackedVector2Array([
				Vector2(0, -8.5 * s),
				Vector2(6.5 * s, 0),
				Vector2(0, 8.5 * s),
				Vector2(-6.5 * s, 0)
			])
			draw_circle(Vector2.ZERO, 10.0 * s, Color(0.29, 0.87, 0.50, 0.16))
			draw_colored_polygon(pts, Color("#4ade80"))
			draw_colored_polygon(PackedVector2Array([pts[0], pts[1], Vector2(0, 0), pts[3]]), Color("#bbf7d0"))
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color("#14532d"), 1.6)
