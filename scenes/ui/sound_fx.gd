class_name SoundFX
extends Node

var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _march_timer: float = 0.0


func _ready() -> void:
	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)

	_streams["sword"] = _make_tone(520.0, 220.0, 0.11, true)
	_streams["bow"] = _make_tone(780.0, 340.0, 0.13, false)
	_streams["hit"] = _make_tone(170.0, 75.0, 0.10, true)
	_streams["march"] = _make_tone(110.0, 65.0, 0.07, false)
	_streams["advance"] = _make_tone(330.0, 520.0, 0.20, false)
	_streams["hold"] = _make_tone(280.0, 280.0, 0.16, false)
	_streams["retreat"] = _make_tone(480.0, 240.0, 0.22, false)
	_streams["gold"] = _make_tone(880.0, 1320.0, 0.18, false)


func _exit_tree() -> void:
	for p in _players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	_players.clear()
	_streams.clear()


func play(key: String) -> void:
	if not _streams.has(key):
		return
	for p in _players:
		if not p.playing:
			p.stream = _streams[key]
			p.play()
			return
	_players[0].stream = _streams[key]
	_players[0].play()


func step_march(delta: float, is_moving: bool) -> void:
	if not is_moving:
		_march_timer = 0.0
		return
	_march_timer += delta
	if _march_timer >= 0.32:
		_march_timer = 0.0
		play("march")


func _make_tone(freq_start: float, freq_end: float, duration: float, noisy: bool) -> AudioStreamWAV:
	var sample_rate := 22050
	var count := int(float(sample_rate) * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(freq_start, freq_end, t)
		phase += TAU * freq / float(sample_rate)
		var env := (1.0 - t)
		var val := sin(phase) * env
		if noisy:
			val = (val * 0.6 + randf_range(-0.4, 0.4) * env)
		var s := clampi(int(val * 18000.0), -32767, 32767)
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.data = data
	return wav
