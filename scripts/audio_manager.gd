extends Node
## Менеджер звука Spud Arena 3.0: загружает 36 многослойных WAV-ассетов (выстрелы, взрывы, фоли, музыка),
## антиспам для высокой скорострельности, пентатоническая комбо-гамма подбора материалов и вибрация.

const SFX_POOL_SIZE: int = 12
const SFX_NAMES: Array[String] = [
	"shot_pistol", "shot_smg", "shot_shotgun", "shot_revolver", "shot_sniper",
	"shot_laser", "shot_flame", "shot_rocket", "shot_melee", "shot_heavy",
	"shot_tesla", "shot_frost", "shot_throw",
	"explosion", "hit", "crit", "enemy_die", "hurt", "dodge",
	"pickup", "magnet_whoosh", "heal", "shrine_heal", "crate", "level_up",
	"buy", "sell", "merge", "fusion", "reroll", "ui_click",
	"wave_clear", "boss_warn", "victory", "game_over",
]
const PENTATONIC: Array[float] = [1.0, 1.122, 1.260, 1.498, 1.682, 2.0, 2.245, 2.520]

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0
var _music_player: AudioStreamPlayer
var _pickup_combo: int = 0
var _last_pickup_ms: int = 0
var _last_shot_ms: int = 0
var _last_hit_ms: int = 0

func _ready() -> void:
	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)

	_music_player = AudioStreamPlayer.new()
	add_child(_music_player)

	for sname in SFX_NAMES:
		var path: String = "res://assets/audio/%s.wav" % sname
		if ResourceLoader.exists(path):
			var stream: AudioStream = load(path)
			if stream != null:
				_streams[sname] = stream

	var music_path: String = "res://assets/audio/music_loop.wav"
	if ResourceLoader.exists(music_path):
		var ms: AudioStream = load(music_path)
		if ms is AudioStreamWAV:
			var wav: AudioStreamWAV = ms.duplicate()
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			# 8 секунд при 22050 Гц (16-bit mono = 2 байта/сэмпл)
			wav.loop_end = wav.data.size() / 2
			_music_player.stream = wav
		elif ms != null:
			_music_player.stream = ms

	update_volumes()

func update_volumes() -> void:
	var mv: float = float(SaveManager.get_setting("music_volume", 0.35))
	if mv <= 0.01:
		if _music_player.playing:
			_music_player.stop()
	else:
		_music_player.volume_db = linear_to_db(mv * 0.45)
		if _music_player.stream != null and not _music_player.playing:
			_music_player.play()

func play_sfx(name: String, pitch_override: float = -1.0, vol_scale: float = 1.0) -> void:
	var sv: float = float(SaveManager.get_setting("sfx_volume", 0.75))
	if sv <= 0.01 or not _streams.has(name):
		return

	var now: int = Time.get_ticks_msec()
	if name.begins_with("shot_"):
		if now - _last_shot_ms < 52:
			return
		_last_shot_ms = now
	elif name == "hit":
		if now - _last_hit_ms < 45:
			return
		_last_hit_ms = now

	var pitch: float = pitch_override
	if pitch <= 0.0:
		if name == "pickup":
			if now - _last_pickup_ms < 520:
				_pickup_combo = mini(_pickup_combo + 1, PENTATONIC.size() - 1)
			else:
				_pickup_combo = 0
			_last_pickup_ms = now
			pitch = PENTATONIC[_pickup_combo]
		elif name.begins_with("shot_") or name == "hit" or name == "enemy_die":
			pitch = randf_range(0.92, 1.08)
		else:
			pitch = 1.0

	var p: AudioStreamPlayer = _players[_pool_idx]
	_pool_idx = (_pool_idx + 1) % SFX_POOL_SIZE
	p.stream = _streams[name]
	p.pitch_scale = pitch
	p.volume_db = linear_to_db(clampf(sv * vol_scale, 0.01, 1.4))
	p.play()

func vibrate(duration_ms: int = 25) -> void:
	if not bool(SaveManager.get_setting("haptics", true)):
		return
	if OS.get_name() == "Android" or OS.get_name() == "iOS":
		Input.vibrate_handheld(duration_ms)
