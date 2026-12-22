class_name TreeProp
extends Node2D
## Разрушаемое дерево / кактус / обелиск с реальным PNG-спрайтом и тряской при ударах.

static var _tex_cache: Dictionary = {}

var prop_id: String = ""
var prop_kind: String = "tree"
var biome: String = "meadow"
var max_hp: float = 22.0
var hp: float = 22.0
var body_radius: float = 24.0
var is_spawning: bool = false
var _hit_flash: float = 0.0
var _shake: float = 0.0
var _sway: float = 0.0
var _tex: Texture2D

static func _get_tex(p_biome: String) -> Texture2D:
	if _tex_cache.has(p_biome):
		return _tex_cache[p_biome]
	var path: String = "res://assets/textures/tree_%s.png" % p_biome
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_tex_cache[p_biome] = t
	return t

func setup(p_pos: Vector2, wave: int, p_biome: String = "meadow", p_prop_id: String = "") -> void:
	global_position = p_pos
	biome = p_biome
	prop_id = p_prop_id
	max_hp = 18.0 + float(wave) * 3.5
	hp = max_hp
	_sway = randf() * TAU
	_tex = _get_tex(biome)
	add_to_group("world_trees")
	queue_redraw()

func take_damage(amount: float, _is_crit: bool = false, _knockback: Vector2 = Vector2.ZERO, _burn: float = 0.0) -> void:
	if hp <= 0.0:
		return
	hp -= maxf(1.0, roundf(amount))
	_hit_flash = 0.10
	_shake = 5.5
	var main: Node = get_tree().current_scene
	if main and main.has_method("spawn_particles"):
		var pcol: Color = Color("#4ade80") if biome != "ash" else Color("#fb923c")
		main.spawn_particles(global_position + Vector2(0, -16), pcol, 5, 115.0, 3.8)
	if hp <= 0.0:
		if main and main.has_method("on_tree_destroyed"):
			main.on_tree_destroyed(self)
		queue_free()

func tick_prop(delta: float) -> void:
	_sway += delta * 2.0
	if _hit_flash > 0.0:
		_hit_flash -= delta
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 28.0)
	queue_redraw()

func _draw() -> void:
	var ox: float = randf_range(-_shake, _shake) if _shake > 0.0 else 0.0
	var tilt: float = sin(_sway) * 0.035 if biome != "ash" else 0.0
	if _tex != null:
		draw_set_transform(Vector2(ox, 10), tilt, Vector2.ONE)
		var mod := Color(2.2, 2.2, 2.2, 1.0) if _hit_flash > 0.0 else Color.WHITE
		draw_texture_rect(_tex, Rect2(-44, -76, 88, 88), false, mod)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_circle(Vector2(ox, -10), 22.0, Color("#22c55e"))
	if hp < max_hp:
		draw_rect(Rect2(-18, -70, 36, 5), Color(0, 0, 0, 0.72))
		draw_rect(Rect2(-18, -70, 36 * clampf(hp / max_hp, 0.0, 1.0), 5), Color("#4ade80"))
