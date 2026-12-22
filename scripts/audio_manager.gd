extends Node
## Процедурный звуковой движок (WAV-синтез без внешних файлов) + музыкальный луп + вибрация.

const SAMPLE_RATE: int = 22050
const SFX_POOL_SIZE: int = 10

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0
var _music_player: AudioStreamPlayer
var _pickup_combo: int = 0
var _last_pickup_ms: int = 0
var _last_shot_ms: int = 0

func _ready() -> void:
	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)

	_music_player = AudioStreamPlayer.new()
	add_child(_music_player)

	_generate_all_sfx()
	_generate_music_loop()
	update_volumes()

func update_volumes() -> void:
	var mv: float = float(SaveManager.get_setting("music_volume", 0.35))
	if mv <= 0.01:
		if _music_player.playing:
			_music_player.stop()
	else:
		_music_player.volume_db = linear_to_db(mv * 0.42)
		if not _music_player.playing:
			_music_player.play()

func play_sfx(name: String, pitch_override: float = -1.0, vol_scale: float = 1.0) -> void:
	var sv: float = float(SaveManager.get_setting("sfx_volume", 0.75))
	if sv <= 0.01 or not _streams.has(name):
		return

	# Антиспам для выстрелов на высокой скорострельности
	var now: int = Time.get_ticks_msec()
	if name.begins_with("shot_") and now - _last_shot_ms < 45:
		return
	if name.begins_with("shot_"):
		_last_shot_ms = now

	var pitch: float = pitch_override
	if pitch <= 0.0:
		if name == "pickup":
			if now - _last_pickup_ms < 420:
				_pickup_combo = mini(_pickup_combo + 1, 10)
			else:
				_pickup_combo = 0
			_last_pickup_ms = now
			pitch = 1.0 + _pickup_combo * 0.06
		else:
			pitch = randf_range(0.95, 1.05) if name.begins_with("shot_") or name == "hit" else 1.0

	var p: AudioStreamPlayer = _players[_pool_idx]
	_pool_idx = (_pool_idx + 1) % SFX_POOL_SIZE
	p.stream = _streams[name]
	p.pitch_scale = pitch
	p.volume_db = linear_to_db(clampf(sv * vol_scale, 0.01, 1.5))
	p.play()

func vibrate(duration_ms: int = 25) -> void:
	if not bool(SaveManager.get_setting("haptics", true)):
		return
	if OS.get_name() == "Android" or OS.get_name() == "iOS":
		Input.vibrate_handheld(duration_ms)

func _build_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var s: float = clampf(samples[i], -1.0, 1.0)
		var iv: int = int(s * 32767.0)
		bytes.encode_s16(i * 2, iv)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav

func _tone_sweep(dur: float, f0: float, f1: float, wave: String = "square", vol: float = 0.28, noise_mix: float = 0.0) -> AudioStreamWAV:
	var n: int = int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		var freq: float = lerpf(f0, f1, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = (1.0 - t) * (1.0 - t * 0.4)
		if i < 60:
			env *= float(i) / 60.0
		var v: float = 0.0
		match wave:
			"square":
				v = 1.0 if sin(phase) >= 0.0 else -1.0
			"saw":
				v = fmod(phase / PI, 2.0) - 1.0
			"triangle":
				v = (2.0 / PI) * asin(sin(phase))
			_:
				v = sin(phase)
		if noise_mix > 0.0:
			v = lerpf(v, randf_range(-1.0, 1.0), noise_mix)
		out[i] = v * env * vol
	return _build_wav(out, false)

func _arpeggio(freqs: Array, step_dur: float, wave: String = "triangle", vol: float = 0.28) -> AudioStreamWAV:
	var step_n: int = int(SAMPLE_RATE * step_dur)
	var total: int = step_n * freqs.size()
	var out := PackedFloat32Array()
	out.resize(total)
	var phase: float = 0.0
	for idx in range(freqs.size()):
		var f: float = float(freqs[idx])
		for j in range(step_n):
			var t: float = float(j) / float(step_n)
			phase += TAU * f / float(SAMPLE_RATE)
			var env: float = (1.0 - t * 0.65)
			if j < 40:
				env *= float(j) / 40.0
			var v: float = sin(phase) if wave == "sine" else (2.0 / PI) * asin(sin(phase))
			out[idx * step_n + j] = v * env * vol
	return _build_wav(out, false)

func _generate_all_sfx() -> void:
	_streams["shot_pistol"] = _tone_sweep(0.08, 480, 140, "saw", 0.20, 0.25)
	_streams["shot_smg"] = _tone_sweep(0.05, 620, 210, "square", 0.14, 0.2)
	_streams["shot_shotgun"] = _tone_sweep(0.16, 240, 55, "saw", 0.30, 0.65)
	_streams["shot_laser"] = _tone_sweep(0.14, 980, 220, "saw", 0.20, 0.05)
	_streams["shot_flame"] = _tone_sweep(0.10, 320, 160, "sine", 0.14, 0.85)
	_streams["shot_melee"] = _tone_sweep(0.09, 360, 120, "triangle", 0.20, 0.35)
	_streams["explosion"] = _tone_sweep(0.28, 170, 32, "saw", 0.35, 0.82)
	_streams["hit"] = _tone_sweep(0.05, 220, 100, "triangle", 0.16, 0.15)
	_streams["crit"] = _tone_sweep(0.11, 720, 340, "square", 0.22, 0.1)
	_streams["enemy_die"] = _tone_sweep(0.09, 280, 70, "saw", 0.16, 0.4)
	_streams["hurt"] = _tone_sweep(0.18, 190, 55, "saw", 0.34, 0.25)
	_streams["pickup"] = _tone_sweep(0.07, 560, 880, "sine", 0.18)
	_streams["heal"] = _arpeggio([523.0, 659.0, 784.0], 0.06, "sine", 0.22)
	_streams["crate"] = _arpeggio([440.0, 554.0, 659.0, 880.0], 0.065, "triangle", 0.26)
	_streams["level_up"] = _arpeggio([392.0, 523.0, 659.0, 784.0, 1046.0], 0.07, "triangle", 0.28)
	_streams["buy"] = _arpeggio([620.0, 880.0], 0.045, "sine", 0.20)
	_streams["sell"] = _arpeggio([520.0, 420.0], 0.05, "sine", 0.18)
	_streams["merge"] = _arpeggio([440.0, 659.0, 880.0, 1174.0], 0.06, "triangle", 0.26)
	_streams["reroll"] = _tone_sweep(0.10, 360, 640, "triangle", 0.16)
	_streams["ui_click"] = _tone_sweep(0.04, 520, 420, "sine", 0.15)
	_streams["wave_clear"] = _arpeggio([392.0, 494.0, 587.0, 784.0], 0.09, "triangle", 0.26)
	_streams["boss_warn"] = _arpeggio([165.0, 155.0, 165.0, 123.0], 0.14, "triangle", 0.30)
	_streams["victory"] = _arpeggio([523.0, 659.0, 784.0, 1046.0, 784.0, 1046.0], 0.10, "triangle", 0.30)
	_streams["game_over"] = _arpeggio([330.0, 294.0, 247.0, 196.0], 0.14, "triangle", 0.28)

func _generate_music_loop() -> void:
	# Энергичный минималистичный синт-луп 120 BPM (8 секунд = 16 битов)
	var bpm: float = 120.0
	var step_sec: float = 60.0 / bpm / 2.0 # 8th note = 0.25s
	var bass_notes: Array[float] = [
		110.0, 110.0, 130.8, 110.0, 146.8, 146.8, 130.8, 123.5,
		98.0, 98.0, 110.0, 98.0, 130.8, 123.5, 110.0, 82.4,
		110.0, 110.0, 130.8, 146.8, 164.8, 146.8, 130.8, 110.0,
		123.5, 123.5, 146.8, 164.8, 130.8, 123.5, 98.0, 110.0
	]
	var arp_notes: Array[float] = [
		440.0, 0.0, 523.2, 659.2, 587.3, 0.0, 523.2, 493.9,
		392.0, 0.0, 440.0, 523.2, 493.9, 0.0, 440.0, 392.0,
		440.0, 523.2, 659.2, 0.0, 784.0, 659.2, 587.3, 523.2,
		493.9, 0.0, 587.3, 659.2, 523.2, 440.0, 392.0, 440.0
	]
	var step_n: int = int(SAMPLE_RATE * step_sec)
	var total: int = step_n * bass_notes.size()
	var out := PackedFloat32Array()
	out.resize(total)
	var bp: float = 0.0
	var ap: float = 0.0
	for s in range(bass_notes.size()):
		var bf: float = bass_notes[s]
		var af: float = arp_notes[s]
		for j in range(step_n):
			var t: float = float(j) / float(step_n)
			bp += TAU * bf / float(SAMPLE_RATE)
			var bv: float = ((2.0 / PI) * asin(sin(bp))) * (0.85 - t * 0.55) * 0.28
			# Мягкий кик на каждую четвертную долю
			var kick: float = 0.0
			if s % 2 == 0 and t < 0.35:
				var kt: float = t / 0.35
				kick = sin(TAU * lerpf(130.0, 42.0, kt) * (float(j) / float(SAMPLE_RATE))) * (1.0 - kt) * 0.26
			var av: float = 0.0
			if af > 0.0:
				ap += TAU * af / float(SAMPLE_RATE)
				av = sin(ap) * (1.0 - t) * 0.14
			out[s * step_n + j] = clampf(bv + kick + av, -1.0, 1.0)
	_music_player.stream = _build_wav(out, true)
