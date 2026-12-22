class_name InfiniteWorld
extends Node2D
## Бесконечный процедурный мир с чанками 512×512, 3 биомами (Луга, Каньон, Пепельные земли),
## детерминированной генерацией деревьев, взрывных бочек и алтарей исцеления.

const CHUNK_SIZE: float = 512.0
const TILE_SIZE: float = 256.0
const LOAD_RADIUS: int = 2

var run_seed: int = 1337
var _tex_meadow: Texture2D
var _tex_canyon: Texture2D
var _tex_ash: Texture2D
var _loaded_chunks: Dictionary = {} # "cx,cy" -> Array[Node2D]
var _used_props: Dictionary = {} # "cx,cy,idx" -> true
var _last_center_chunk := Vector2i(999999, 999999)

var props_parent: Node2D

func _ready() -> void:
	_tex_meadow = load("res://assets/textures/biome_meadow.png")
	_tex_canyon = load("res://assets/textures/biome_canyon.png")
	_tex_ash = load("res://assets/textures/biome_ash.png")

func reset_world(p_seed: int = -1) -> void:
	run_seed = p_seed if p_seed != -1 else randi()
	_used_props.clear()
	for k in _loaded_chunks.keys():
		for n in _loaded_chunks[k]:
			if is_instance_valid(n):
				n.queue_free()
	_loaded_chunks.clear()
	_last_center_chunk = Vector2i(999999, 999999)
	queue_redraw()

func mark_prop_used(prop_id: String) -> void:
	_used_props[prop_id] = true

func update_around(player_pos: Vector2, wave: int) -> void:
	var cx: int = int(floor(player_pos.x / CHUNK_SIZE))
	var cy: int = int(floor(player_pos.y / CHUNK_SIZE))
	var center := Vector2i(cx, cy)
	if center == _last_center_chunk:
		return
	_last_center_chunk = center

	var needed: Dictionary = {}
	for dy in range(-LOAD_RADIUS, LOAD_RADIUS + 1):
		for dx in range(-LOAD_RADIUS, LOAD_RADIUS + 1):
			var cpos := Vector2i(cx + dx, cy + dy)
			var key: String = "%d,%d" % [cpos.x, cpos.y]
			needed[key] = true
			if not _loaded_chunks.has(key):
				_spawn_chunk_props(cpos, key, wave)

	var to_drop: Array[String] = []
	for k in _loaded_chunks.keys():
		if not needed.has(k):
			to_drop.append(String(k))
	for k in to_drop:
		for n in _loaded_chunks[k]:
			if is_instance_valid(n):
				n.queue_free()
		_loaded_chunks.erase(k)

	queue_redraw()

func _spawn_chunk_props(cpos: Vector2i, key: String, wave: int) -> void:
	var list: Array = []
	if props_parent == null:
		_loaded_chunks[key] = list
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d_%d_%d" % [run_seed, cpos.x, cpos.y])

	var base_x: float = float(cpos.x) * CHUNK_SIZE
	var base_y: float = float(cpos.y) * CHUNK_SIZE
	var chunk_center := Vector2(base_x + CHUNK_SIZE * 0.5, base_y + CHUNK_SIZE * 0.5)
	var biome: String = GameData.get_biome_at(chunk_center)

	# 1–2 дерева/кактуса/обелиска на чанк
	var tree_n: int = rng.randi_range(1, 2)
	for i in range(tree_n):
		var pid: String = "%s,t%d" % [key, i]
		var px: float = base_x + rng.randf_range(58.0, CHUNK_SIZE - 58.0)
		var py: float = base_y + rng.randf_range(58.0, CHUNK_SIZE - 58.0)
		if Vector2(px, py).length() < 150.0:
			continue
		if _used_props.has(pid):
			continue
		var tr := TreeProp.new()
		props_parent.add_child(tr)
		tr.setup(Vector2(px, py), wave, biome, pid)
		list.append(tr)

	# Взрывная бочка (шанс 42% на чанк)
	if rng.randf() < 0.42:
		var bid: String = "%s,b0" % key
		var bx: float = base_x + rng.randf_range(72.0, CHUNK_SIZE - 72.0)
		var by: float = base_y + rng.randf_range(72.0, CHUNK_SIZE - 72.0)
		if Vector2(bx, by).length() >= 180.0 and not _used_props.has(bid):
			var br := BarrelProp.new()
			props_parent.add_child(br)
			br.setup(Vector2(bx, by), wave, bid)
			list.append(br)

	# Алтарь исцеления (редко — 10% на чанк, никогда в нулевом чанке)
	if (absi(cpos.x) + absi(cpos.y) >= 1) and rng.randf() < 0.10:
		var sid: String = "%s,s0" % key
		var sx: float = base_x + rng.randf_range(96.0, CHUNK_SIZE - 96.0)
		var sy: float = base_y + rng.randf_range(96.0, CHUNK_SIZE - 96.0)
		if not _used_props.has(sid):
			var sh := ShrineProp.new()
			props_parent.add_child(sh)
			sh.setup(Vector2(sx, sy), sid)
			list.append(sh)

	_loaded_chunks[key] = list

func _tex_for_biome(biome: String) -> Texture2D:
	match biome:
		"canyon": return _tex_canyon
		"ash": return _tex_ash
		_: return _tex_meadow

func _draw() -> void:
	if _last_center_chunk.x == 999999:
		return
	var cx: int = _last_center_chunk.x
	var cy: int = _last_center_chunk.y
	for dy in range(-LOAD_RADIUS, LOAD_RADIUS + 1):
		for dx in range(-LOAD_RADIUS, LOAD_RADIUS + 1):
			var bx: float = float(cx + dx) * CHUNK_SIZE
			var by: float = float(cy + dy) * CHUNK_SIZE
			var cc := Vector2(bx + CHUNK_SIZE * 0.5, by + CHUNK_SIZE * 0.5)
			var tex := _tex_for_biome(GameData.get_biome_at(cc))
			if tex == null:
				continue
			for ty in range(2):
				for tx in range(2):
					draw_texture_rect(tex, Rect2(bx + tx * TILE_SIZE, by + ty * TILE_SIZE, TILE_SIZE, TILE_SIZE), false)
