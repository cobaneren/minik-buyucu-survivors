extends Node

const SAMPLE_RATE := 22050
const POOL_SIZE := 14

var _players: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer
var _next_idx: int = 0
var _streams: Dictionary = {}
var _xp_combo: int = 0
var _xp_combo_timer: float = 0.0
var _hit_throttle: float = 0.0
var _muted: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_muted = not GameData.sound_enabled
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_players.append(p)
	_build_sfx_bank()
	_build_ambient_loop()

func _process(delta: float) -> void:
	if _xp_combo_timer > 0.0:
		_xp_combo_timer -= delta
		if _xp_combo_timer <= 0.0:
			_xp_combo = 0
	if _hit_throttle > 0.0:
		_hit_throttle -= delta

func set_muted(mute: bool) -> void:
	_muted = mute
	GameData.sound_enabled = not mute
	GameData.save_data()
	if _music_player:
		_music_player.volume_db = -80.0 if _muted else -18.5

func toggle_mute() -> bool:
	set_muted(not _muted)
	return not _muted

func is_enabled() -> bool:
	return not _muted

func _play_stream(key: String, vol_db: float = -6.0, pitch: float = 1.0) -> void:
	if _muted or not _streams.has(key) or _players.is_empty():
		return
	var p: AudioStreamPlayer = _players[_next_idx]
	_next_idx = (_next_idx + 1) % _players.size()
	p.stream = _streams[key]
	p.volume_db = vol_db
	p.pitch_scale = clampf(pitch, 0.5, 2.5)
	p.play()

func play_bolt() -> void:
	_play_stream("bolt", -13.0, randf_range(0.94, 1.12))

func play_fireball() -> void:
	_play_stream("fireball", -7.0, randf_range(0.88, 1.06))

func play_frost() -> void:
	_play_stream("frost", -12.0, randf_range(0.95, 1.18))

func play_lightning() -> void:
	_play_stream("lightning", -9.5, randf_range(0.9, 1.15))

func play_tornado() -> void:
	_play_stream("tornado", -12.0, randf_range(0.88, 1.08))

func play_aura() -> void:
	_play_stream("aura", -14.0, randf_range(0.96, 1.08))

func play_hit() -> void:
	if _hit_throttle > 0.0:
		return
	_hit_throttle = 0.045
	_play_stream("hit", -14.0, randf_range(0.86, 1.24))

func play_monster_pop() -> void:
	_play_stream("pop", -11.5, randf_range(0.9, 1.32))

func play_xp() -> void:
	_xp_combo = mini(_xp_combo + 1, 14)
	_xp_combo_timer = 0.45
	var pitch := 1.0 + float(_xp_combo) * 0.048
	_play_stream("xp", -12.5, pitch)

func play_player_hurt() -> void:
	_play_stream("hurt", -5.0, randf_range(0.88, 1.0))

func play_shield_block() -> void:
	_play_stream("shield", -6.0, 1.1)

func play_level_up() -> void:
	_play_stream("level_up", -5.5, 1.0)

func play_chest() -> void:
	_play_stream("chest", -4.5, 1.0)

func play_boss_warning() -> void:
	_play_stream("boss", -5.0, 0.92)

func play_ui_click() -> void:
	_play_stream("click", -10.0, randf_range(0.98, 1.06))

func start_music() -> void:
	if _music_player == null:
		return
	_music_player.volume_db = -80.0 if _muted else -18.5
	if not _music_player.playing:
		_music_player.play()

func _make_wav(samples: PackedFloat32Array, looping: bool = false) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := clampf(samples[i], -1.0, 1.0)
		var s := int(v * 32767.0)
		if s < 0:
			s += 65536
		bytes[i * 2] = s & 0xFF
		bytes[i * 2 + 1] = (s >> 8) & 0xFF
	wav.data = bytes
	if looping and samples.size() > 1:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size() - 1
	return wav

func _synth_tone(dur: float, f0: float, f1: float, wave: String, gain: float, noise_amt: float = 0.0) -> PackedFloat32Array:
	var n := int(dur * SAMPLE_RATE)
	var arr := PackedFloat32Array()
	arr.resize(n)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var env := pow(1.0 - t, 1.65)
		if i < 90:
			env *= float(i) / 90.0
		var freq := lerpf(f0, f1, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var sig := 0.0
		match wave:
			"sine":
				sig = sin(phase)
			"tri":
				sig = 2.0 / PI * asin(sin(phase))
			"bell":
				sig = sin(phase) * 0.7 + sin(phase * 2.0) * 0.25 + sin(phase * 3.0) * 0.1
			"square":
				sig = 0.65 if sin(phase) >= 0.0 else -0.65
			"saw":
				sig = fmod(phase / TAU, 1.0) * 2.0 - 1.0
		if noise_amt > 0.0:
			sig = lerpf(sig, randf_range(-1.0, 1.0), noise_amt)
		arr[i] = sig * env * gain
	return arr

func _synth_chord(notes: Array[float], note_step: float, note_dur: float, gain: float) -> PackedFloat32Array:
	var total_dur := note_step * float(notes.size() - 1) + note_dur
	var n := int(total_dur * SAMPLE_RATE)
	var arr := PackedFloat32Array()
	arr.resize(n)
	for k in range(notes.size()):
		var freq := notes[k]
		var start_i := int(float(k) * note_step * SAMPLE_RATE)
		var len_i := int(note_dur * SAMPLE_RATE)
		var phase := 0.0
		for j in range(len_i):
			var idx := start_i + j
			if idx >= n:
				break
			var t := float(j) / float(len_i)
			var env := pow(1.0 - t, 1.55)
			if j < 110:
				env *= float(j) / 110.0
			phase += TAU * freq / float(SAMPLE_RATE)
			arr[idx] += (sin(phase) * 0.72 + sin(phase * 2.0) * 0.22 + sin(phase * 3.0) * 0.06) * env * gain
	return arr

func _build_sfx_bank() -> void:
	_streams["bolt"] = _make_wav(_synth_tone(0.11, 980.0, 420.0, "tri", 0.34, 0.05))
	_streams["fireball"] = _make_wav(_synth_tone(0.32, 165.0, 48.0, "saw", 0.42, 0.52))
	_streams["frost"] = _make_wav(_synth_tone(0.14, 1520.0, 1180.0, "bell", 0.28, 0.02))
	_streams["lightning"] = _make_wav(_synth_tone(0.18, 720.0, 160.0, "square", 0.26, 0.58))
	_streams["tornado"] = _make_wav(_synth_tone(0.28, 220.0, 390.0, "tri", 0.25, 0.40))
	_streams["aura"] = _make_wav(_synth_tone(0.22, 440.0, 660.0, "bell", 0.24))
	_streams["hit"] = _make_wav(_synth_tone(0.06, 260.0, 110.0, "tri", 0.32, 0.22))
	_streams["pop"] = _make_wav(_synth_tone(0.12, 340.0, 740.0, "sine", 0.34, 0.08))
	_streams["xp"] = _make_wav(_synth_tone(0.12, 740.0, 1120.0, "bell", 0.26))
	_streams["hurt"] = _make_wav(_synth_tone(0.22, 190.0, 72.0, "saw", 0.42, 0.28))
	_streams["shield"] = _make_wav(_synth_chord([523.25, 783.99, 1046.5], 0.03, 0.26, 0.24))
	_streams["level_up"] = _make_wav(_synth_chord([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.075, 0.45, 0.22))
	_streams["chest"] = _make_wav(_synth_chord([392.0, 523.25, 659.25, 783.99, 1046.5, 1567.98], 0.065, 0.55, 0.23))
	_streams["boss"] = _make_wav(_synth_chord([146.83, 138.59, 130.81, 98.0], 0.14, 0.55, 0.30))
	_streams["click"] = _make_wav(_synth_tone(0.07, 680.0, 920.0, "bell", 0.22))

func _build_ambient_loop() -> void:
	# Cozy twilight music-box arpeggio (D minor / F major fairy-tale feel)
	var melody: Array[float] = [
		293.66, 349.23, 440.00, 523.25, 440.00, 349.23,
		261.63, 329.63, 392.00, 493.88, 392.00, 329.63,
		220.00, 261.63, 349.23, 440.00, 349.23, 261.63,
		246.94, 293.66, 392.00, 440.00, 392.00, 293.66
	]
	var step := 0.28
	var total := int(float(melody.size()) * step * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(total)
	for i in range(melody.size()):
		var freq := melody[i]
		var start_i := int(float(i) * step * SAMPLE_RATE)
		var dur_i := int(0.56 * SAMPLE_RATE)
		var phase := 0.0
		var bass_phase := 0.0
		var bass_freq := freq * 0.5
		for j in range(dur_i):
			var idx := (start_i + j) % total
			var t := float(j) / float(dur_i)
			var env := pow(1.0 - t, 2.2)
			if j < 180:
				env *= float(j) / 180.0
			phase += TAU * freq / float(SAMPLE_RATE)
			bass_phase += TAU * bass_freq / float(SAMPLE_RATE)
			var s := sin(phase) * 0.16 + sin(phase * 2.0) * 0.05
			if i % 6 == 0:
				s += sin(bass_phase) * 0.14
			buf[idx] += s * env
	_music_player = AudioStreamPlayer.new()
	_music_player.stream = _make_wav(buf, true)
	_music_player.volume_db = -80.0 if _muted else -18.5
	_music_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_music_player)
