extends Node

const SAMPLE_RATE := 22050
const POOL_SIZE := 12

var _players: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer
var _next_idx: int = 0
var _streams: Dictionary = {}
var _xp_combo: int = 0
var _xp_combo_timer: float = 0.0
var _hit_throttle: float = 0.0
var _chalk_throttle: float = 0.0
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
	_build_acoustic_bank()
	_build_kalimba_loop()

func _process(delta: float) -> void:
	if _xp_combo_timer > 0.0:
		_xp_combo_timer -= delta
		if _xp_combo_timer <= 0.0:
			_xp_combo = 0
	if _hit_throttle > 0.0:
		_hit_throttle -= delta
	if _chalk_throttle > 0.0:
		_chalk_throttle -= delta

func set_muted(mute: bool) -> void:
	_muted = mute
	GameData.sound_enabled = not mute
	GameData.save_data()
	if _music_player:
		_music_player.volume_db = -80.0 if _muted else -19.5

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
	p.pitch_scale = clampf(pitch, 0.55, 2.2)
	p.play()

func play_wand() -> void:
	_play_stream("wand_pluck", -12.0, randf_range(0.95, 1.12))

func play_chalk_tick() -> void:
	if _chalk_throttle > 0.0:
		return
	_chalk_throttle = 0.11
	_play_stream("chalk", -19.0, randf_range(0.90, 1.18))

func play_seal_snap(caught_count: int) -> void:
	var pitch := clampf(0.92 + float(mini(caught_count, 8)) * 0.045, 0.92, 1.35)
	_play_stream("seal_gong", -3.5, pitch)

func play_pendulum() -> void:
	_play_stream("wood_knock", -9.5, randf_range(0.82, 0.98))

func play_hit() -> void:
	if _hit_throttle > 0.0:
		return
	_hit_throttle = 0.045
	_play_stream("wood_knock", -12.5, randf_range(0.96, 1.24))

func play_monster_pop() -> void:
	_play_stream("ceramic_crack", -9.5, randf_range(0.92, 1.22))

func play_xp() -> void:
	_xp_combo = mini(_xp_combo + 1, 12)
	_xp_combo_timer = 0.5
	# Pentatonic marimba scale climb!
	var scale_ratios: Array[float] = [1.0, 1.125, 1.25, 1.5, 1.667, 2.0]
	var octave := 1.0 if _xp_combo < 6 else 1.5
	var ratio := scale_ratios[_xp_combo % scale_ratios.size()] * octave
	_play_stream("marimba", -11.0, minf(ratio, 2.2))

func play_player_hurt() -> void:
	_play_stream("taiko_low", -4.0, 0.85)

func play_shield_block() -> void:
	_play_stream("ceramic_bell", -5.5, 1.15)

func play_level_up() -> void:
	_play_stream("level_up", -5.0, 1.0)

func play_chest() -> void:
	_play_stream("chest", -4.5, 1.0)

func play_boss_warning() -> void:
	_play_stream("taiko_low", -3.0, 0.72)

func play_ui_click() -> void:
	_play_stream("marimba", -11.5, 1.25)

func start_music() -> void:
	if _music_player == null:
		return
	_music_player.volume_db = -80.0 if _muted else -19.5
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

func _synth_marimba(freq: float, dur: float, gain: float) -> PackedFloat32Array:
	# Warm wooden bar: fundamental + 4x harmonic that decays 4x faster
	var n := int(dur * SAMPLE_RATE)
	var arr := PackedFloat32Array()
	arr.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var atk := minf(float(i) / 45.0, 1.0)
		var env1 := exp(-t * 16.0)
		var env4 := exp(-t * 58.0)
		var s := sin(TAU * freq * t) * 0.82 * env1 + sin(TAU * freq * 3.98 * t) * 0.28 * env4
		arr[i] = s * atk * gain
	return arr

func _synth_perc(dur: float, f_start: float, f_end: float, decay: float, noise_mix: float, gain: float) -> PackedFloat32Array:
	var n := int(dur * SAMPLE_RATE)
	var arr := PackedFloat32Array()
	arr.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var sec := float(i) / float(SAMPLE_RATE)
		var atk := minf(float(i) / 32.0, 1.0)
		var env := exp(-sec * decay)
		var freq := lerpf(f_start, f_end, pow(t, 0.45))
		phase += TAU * freq / float(SAMPLE_RATE)
		var body := sin(phase)
		var raw_n := randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw_n, 0.32)
		arr[i] = lerpf(body, lp, noise_mix) * env * atk * gain
	return arr

func _synth_seal_gong() -> PackedFloat32Array:
	# Deep taiko thud + resonant bronze temple bell chord (D4 + A4 + F#5)
	var dur := 0.58
	var n := int(dur * SAMPLE_RATE)
	var arr := PackedFloat32Array()
	arr.resize(n)
	var p_drum := 0.0
	for i in range(n):
		var sec := float(i) / float(SAMPLE_RATE)
		var atk := minf(float(i) / 40.0, 1.0)
		var f_drum := lerpf(155.0, 52.0, minf(sec * 8.0, 1.0))
		p_drum += TAU * f_drum / float(SAMPLE_RATE)
		var drum := sin(p_drum) * exp(-sec * 14.0) * 0.52
		var bell := (
			sin(TAU * 293.66 * sec) * 0.38 +
			sin(TAU * 440.00 * sec) * 0.26 +
			sin(TAU * 739.99 * sec) * 0.16 * exp(-sec * 9.0) +
			sin(TAU * 880.00 * sec) * 0.12 * exp(-sec * 12.0)
		) * exp(-sec * 5.2)
		arr[i] = (drum + bell) * atk * 0.72
	return arr

func _synth_chord(notes: Array[float], step: float, dur: float, gain: float) -> PackedFloat32Array:
	var total := int((step * float(notes.size() - 1) + dur) * SAMPLE_RATE)
	var arr := PackedFloat32Array()
	arr.resize(total)
	for k in range(notes.size()):
		var start_i := int(float(k) * step * SAMPLE_RATE)
		var note_samples := _synth_marimba(notes[k], dur, gain)
		for j in range(note_samples.size()):
			if start_i + j < total:
				arr[start_i + j] += note_samples[j]
	return arr

func _build_acoustic_bank() -> void:
	_streams["marimba"] = _make_wav(_synth_marimba(523.25, 0.18, 0.45))
	_streams["wand_pluck"] = _make_wav(_synth_perc(0.11, 420.0, 185.0, 26.0, 0.18, 0.44))
	_streams["wood_knock"] = _make_wav(_synth_perc(0.09, 280.0, 115.0, 32.0, 0.24, 0.48))
	_streams["ceramic_crack"] = _make_wav(_synth_perc(0.14, 880.0, 310.0, 24.0, 0.42, 0.45))
	_streams["chalk"] = _make_wav(_synth_perc(0.06, 1200.0, 900.0, 38.0, 0.85, 0.22))
	_streams["taiko_low"] = _make_wav(_synth_perc(0.34, 130.0, 46.0, 10.5, 0.15, 0.62))
	_streams["ceramic_bell"] = _make_wav(_synth_marimba(783.99, 0.30, 0.46))
	_streams["seal_gong"] = _make_wav(_synth_seal_gong())
	_streams["level_up"] = _make_wav(_synth_chord([392.0, 493.88, 587.33, 783.99], 0.065, 0.36, 0.34))
	_streams["chest"] = _make_wav(_synth_chord([293.66, 440.0, 587.33, 739.99, 880.0], 0.06, 0.42, 0.34))

func _build_kalimba_loop() -> void:
	# Warm acoustic pentatonic courtyard kalimba + soft wood pulse (D major pentatonic)
	var notes: Array[float] = [
		293.66, 370.00, 440.00, 587.33, 440.00, 370.00, 329.63, 440.00,
		246.94, 329.63, 370.00, 493.88, 440.00, 370.00, 293.66, 329.63
	]
	var step := 0.34
	var total := int(float(notes.size()) * step * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(total)
	for i in range(notes.size()):
		var start_i := int(float(i) * step * SAMPLE_RATE)
		var pluck := _synth_marimba(notes[i], 0.48, 0.22)
		for j in range(pluck.size()):
			buf[(start_i + j) % total] += pluck[j]
		if i % 4 == 0:
			var bass := _synth_marimba(notes[i] * 0.5, 0.62, 0.18)
			for j in range(bass.size()):
				buf[(start_i + j) % total] += bass[j]
	_music_player = AudioStreamPlayer.new()
	_music_player.stream = _make_wav(buf, true)
	_music_player.volume_db = -80.0 if _muted else -19.5
	_music_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_music_player)
