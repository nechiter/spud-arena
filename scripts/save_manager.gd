extends Node
## Сохранение настроек, рекордов, достижений и незавершённого забега в user://spud_arena_save.json.

const SAVE_PATH: String = "user://spud_arena_save.json"

var data: Dictionary = {}

func _ready() -> void:
	load_save()
	Loc.set_language(String(data["settings"].get("language", "ru")))
	_apply_fps_limit()

func _default_data() -> Dictionary:
	return {
		"version": 3,
		"settings": {
			"language": "ru",
			"sfx_volume": 0.78,
			"music_volume": 0.36,
			"haptics": true,
			"joystick_mode": "floating",
			"manual_aim": false,
			"low_fx": false,
			"fps_limit": 60,
			"damage_numbers": true,
			"screen_shake": true,
			"minimap": true,
		},
		"stats": {
			"runs": 0,
			"wins": 0,
			"total_kills": 0,
			"total_materials": 0,
			"total_trees": 0,
			"total_crates": 0,
			"total_dodges": 0,
			"total_merges": 0,
			"total_fusions": 0,
			"best_wave": 0,
			"max_danger_cleared": -1,
		},
		"char_records": {},
		"unlocked_chars": ["well_rounded", "brawler", "crazy", "ranger", "lucky", "mage"],
		"achievements": {},
		"saved_run": null,
	}

func load_save() -> void:
	var def := _default_data()
	if not FileAccess.file_exists(SAVE_PATH):
		data = def
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		data = def
		return
	var text: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		data = def
		return
	data = _merge_dicts(def, parsed)

func _merge_dicts(base: Dictionary, overlay: Dictionary) -> Dictionary:
	var out: Dictionary = base.duplicate(true)
	for k in overlay.keys():
		if out.has(k) and typeof(out[k]) == TYPE_DICTIONARY and typeof(overlay[k]) == TYPE_DICTIONARY:
			out[k] = _merge_dicts(out[k], overlay[k])
		else:
			out[k] = overlay[k]
	return out

func save_to_disk() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()

func reset_all() -> void:
	data = _default_data()
	Loc.set_language("ru")
	_apply_fps_limit()
	save_to_disk()

func get_setting(key: String, fallback: Variant = null) -> Variant:
	return data["settings"].get(key, fallback)

func set_setting(key: String, value: Variant) -> void:
	data["settings"][key] = value
	if key == "language":
		Loc.set_language(String(value))
	elif key == "fps_limit":
		_apply_fps_limit()
	save_to_disk()

func _apply_fps_limit() -> void:
	Engine.max_fps = int(data["settings"].get("fps_limit", 60))

func add_stat(key: String, delta_val: int = 1) -> void:
	data["stats"][key] = int(data["stats"].get(key, 0)) + delta_val

func set_max_stat(key: String, val: int) -> void:
	if val > int(data["stats"].get(key, -1)):
		data["stats"][key] = val

func record_character_run(char_id: String, wave: int, danger: int, won: bool) -> void:
	if not data["char_records"].has(char_id):
		data["char_records"][char_id] = {"best_wave": 0, "max_danger": -1}
	var rec: Dictionary = data["char_records"][char_id]
	if wave > int(rec.get("best_wave", 0)):
		rec["best_wave"] = wave
	if won and danger > int(rec.get("max_danger", -1)):
		rec["max_danger"] = danger
	set_max_stat("best_wave", wave)
	if won:
		set_max_stat("max_danger_cleared", danger)
	save_to_disk()

func is_char_unlocked(char_id: String) -> bool:
	return data["unlocked_chars"].has(char_id)

func unlock_char(char_id: String) -> bool:
	if not data["unlocked_chars"].has(char_id):
		data["unlocked_chars"].append(char_id)
		save_to_disk()
		return true
	return false

func check_achievements() -> Array[String]:
	var newly_unlocked: Array[String] = []
	var st: Dictionary = data["stats"]
	var unlocked_map: Dictionary = data["achievements"]

	var rules: Array[Dictionary] = [
		{"id": "first_blood", "ok": int(st["total_kills"]) >= 1},
		{"id": "slayer_250", "ok": int(st["total_kills"]) >= 250, "char": "vampire"},
		{"id": "slayer_1000", "ok": int(st["total_kills"]) >= 1000},
		{"id": "wave_5", "ok": int(st["best_wave"]) >= 5},
		{"id": "wave_10", "ok": int(st["best_wave"]) >= 10, "char": "knight"},
		{"id": "wave_20", "ok": int(st["wins"]) >= 1},
		{"id": "danger_3", "ok": int(st["max_danger_cleared"]) >= 3},
		{"id": "danger_5", "ok": int(st["max_danger_cleared"]) >= 5},
		{"id": "lumberjack", "ok": int(st["total_trees"]) >= 15},
		{"id": "collector_500", "ok": int(st["total_materials"]) >= 500, "char": "engineer"},
		{"id": "dodger_15", "ok": int(st["total_dodges"]) >= 15, "char": "speedy"},
		{"id": "merger_5", "ok": int(st["total_merges"]) >= 5},
		{"id": "fusion_1", "ok": int(st["total_fusions"]) >= 1},
		{"id": "fusion_5", "ok": int(st["total_fusions"]) >= 5},
	]

	for r in rules:
		var aid: String = String(r["id"])
		if r["ok"] and not unlocked_map.has(aid):
			unlocked_map[aid] = true
			newly_unlocked.append(aid)
			if r.has("char"):
				unlock_char(String(r["char"]))

	if not newly_unlocked.is_empty():
		save_to_disk()
	return newly_unlocked

func has_saved_run() -> bool:
	return typeof(data.get("saved_run", null)) == TYPE_DICTIONARY and not data["saved_run"].is_empty()

func save_run(snapshot: Dictionary) -> void:
	data["saved_run"] = snapshot
	save_to_disk()

func clear_saved_run() -> void:
	data["saved_run"] = null
	save_to_disk()

func get_saved_run() -> Dictionary:
	if has_saved_run():
		return data["saved_run"]
	return {}
