extends Node

const SAMPLE_RATE := 22050
const SFX_POOL_SIZE := 8
var music_player: AudioStreamPlayer
var music_enabled := true
var sfx_players: Array[AudioStreamPlayer] = []
var sfx_streams: Dictionary = {}
var sfx_pool_index := 1

func _ready() -> void:
	music_player = AudioStreamPlayer.new()
	music_player.volume_db = -9.0
	add_child(music_player)
	sfx_streams = {
		"shot": _make_shot(),
		"jump": _make_tone(430.0, 0.16, 0),
		"hit": _make_tone(160.0, 0.12, 2),
		"explosion": _make_tone(84.0, 0.30, 2),
		"pickup": _make_tone(780.0, 0.18, 0),
		"boss": _make_tone(112.0, 0.42, 1),
		"menu": _make_tone(520.0, 0.075, 0)
	}
	for i in range(SFX_POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.volume_db = -7.0
		if i == 0:
			player.stream = sfx_streams["shot"]
		add_child(player)
		sfx_players.append(player)
	var startup_timer := get_tree().create_timer(0.35)
	startup_timer.timeout.connect(_start_music)

func _start_music() -> void:
	if not is_instance_valid(music_player):
		return
	music_player.stream = _make_music()
	if music_enabled and not music_player.stream_paused:
		music_player.play()

func set_paused(paused: bool) -> void:
	if paused:
		music_player.stream_paused = true
	else:
		music_player.stream_paused = false
		if music_player.stream != null and not music_player.playing and music_enabled:
			music_player.play()

func set_music_enabled(enabled: bool) -> void:
	music_enabled = enabled
	if enabled and music_player.stream != null and not music_player.playing:
		music_player.play()
	elif not enabled:
		music_player.stop()

func play_sfx(kind: String) -> void:
	if sfx_players.is_empty():
		return
	if kind == "shot":
		var shot_player := sfx_players[0]
		if not shot_player.playing:
			shot_player.play()
		return
	if sfx_players.size() < 2:
		return
	var stream: AudioStream = sfx_streams.get(kind) as AudioStream
	if stream == null:
		return
	var pool_size := sfx_players.size() - 1
	var player := sfx_players[sfx_pool_index]
	sfx_pool_index = 1 + posmod(sfx_pool_index, pool_size)
	if player.playing:
		player.stop()
	player.stream = stream
	player.volume_db = -7.0
	player.play()

func play_voice_cue(cue: String) -> void:
	# Synthesized radio chirps give the cast a small, original comms vocabulary.
	var notes: Array[float] = [440.0, 660.0, 880.0]
	if cue == "boss":
		notes = [220.0, 174.0, 130.0]
	elif cue == "clear":
		notes = [523.0, 659.0, 784.0]
	elif cue == "danger":
		notes = [392.0, 294.0, 196.0]
	var pcm := PackedByteArray()
	var note_samples := int(SAMPLE_RATE * 0.075)
	pcm.resize(note_samples * notes.size() * 2)
	for note_index in range(notes.size()):
		for i in range(note_samples):
			var t := float(i) / float(SAMPLE_RATE)
			var envelope := minf(1.0, float(i) / 160.0) * (1.0 - float(i) / float(note_samples))
			var tone := sin(TAU * notes[note_index] * t) * 0.22 + sin(TAU * notes[note_index] * 2.01 * t) * 0.06
			pcm.encode_s16((note_index * note_samples + i) * 2, int(clampf(tone * envelope, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.data = pcm
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	var player := AudioStreamPlayer.new()
	player.volume_db = -10.0
	player.stream = stream
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

func _make_music() -> AudioStreamWAV:
	var bpm := 116.0
	var step_samples := int(float(SAMPLE_RATE) * 60.0 / bpm / 2.0)
	var melody: Array[int] = [0, 7, 10, 7, 3, 7, 12, 10, 0, 7, 14, 12, 3, 10, 7, 5, 0, 7, 10, 15, 12, 10, 7, 3, 0, 7, 10, 7, 3, 5, 7, -2]
	var sample_count := step_samples * melody.size()
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	for i in range(sample_count):
		var step := int(i / step_samples)
		var local_sample := i % step_samples
		var t := float(local_sample) / float(SAMPLE_RATE)
		var note_hz := 146.83 * pow(2.0, float(melody[step]) / 12.0)
		var bass_hz := note_hz * 0.5
		var envelope := 0.26 + 0.74 * maxf(0.0, 1.0 - float(local_sample) / float(step_samples))
		var lead := sin(TAU * note_hz * t) * 0.21 + sin(TAU * note_hz * 2.0 * t) * 0.055
		var bass := sin(TAU * bass_hz * float(i) / float(SAMPLE_RATE)) * 0.15
		var pad := sin(TAU * note_hz * 0.5 * float(i) / float(SAMPLE_RATE)) * 0.065
		var beat_phase := float(local_sample) / float(step_samples)
		var kick := 0.0
		var snare := 0.0
		var hat := 0.0
		if step % 8 == 0:
			var kick_hz := lerpf(92.0, 43.0, minf(1.0, beat_phase))
			kick = sin(TAU * kick_hz * t) * 0.34 * exp(-t * 17.0)
		elif step % 8 == 4:
			snare = randf_range(-1.0, 1.0) * 0.11 * exp(-t * 30.0)
		if step % 2 == 1:
			hat = randf_range(-1.0, 1.0) * 0.035 * exp(-t * 34.0)
		var pulse := 0.035 if step % 4 == 0 else 0.0
		pcm.encode_s16(i * 2, int(clampf((lead + bass + pad + kick + snare + hat + pulse) * envelope, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.data = pcm
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = sample_count
	return stream

func _make_shot() -> AudioStreamWAV:
	var duration := 0.095
	var sample_count := int(float(SAMPLE_RATE) * duration)
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	var phase := 0.0
	for i in range(sample_count):
		var t := float(i) / float(SAMPLE_RATE)
		var progress := t / duration
		var frequency := lerpf(560.0, 115.0, progress)
		phase += TAU * frequency / float(SAMPLE_RATE)
		var envelope := exp(-t * 23.0) * minf(1.0, t * 260.0)
		var crack := randf_range(-1.0, 1.0) * exp(-t * 82.0) * 0.42
		var body := sin(phase) * 0.48 + sin(phase * 0.5) * 0.18
		var value := (body + crack) * envelope
		pcm.encode_s16(i * 2, int(clampf(value, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.data = pcm
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	return stream

func _make_tone(frequency: float, duration: float, wave: int) -> AudioStreamWAV:
	var sample_count := int(SAMPLE_RATE * duration)
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	for i in range(sample_count):
		var t := float(i) / float(SAMPLE_RATE)
		var phase := TAU * frequency * t
		var value := sin(phase)
		if wave == 1:
			value = 1.0 if sin(phase) >= 0.0 else -1.0
		elif wave == 2:
			value = sin(phase) * (0.7 + 0.3 * sin(TAU * 23.0 * t))
		var envelope := (1.0 - float(i) / float(sample_count)) * minf(1.0, float(i) / 48.0)
		pcm.encode_s16(i * 2, int(clampf(value * envelope * 0.48, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.data = pcm
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	return stream
