class_name SoundFX
extends Node

enum BgmState { PEACE, TENSION, SIEGE, BOSS }

const BUS_BGM := "BGM"
const BUS_AMBIENT := "Ambient"
const BUS_SFX_3D := "SFX_3D"
const BUS_TACTICAL := "Tactical_2D"
const POOL_3D_SIZE := 24

var _players_2d: Array[AudioStreamPlayer] = []
var _players_3d: Array[AudioStreamPlayer3D] = []
var _bgm_players: Array[AudioStreamPlayer] = []
var _bgm_active_idx: int = 0
var _bgm_state: int = BgmState.PEACE
var _bgm_streams: Dictionary = {}
var _bgm_fade_alpha: float = 1.0 # 1.0 = active idx at full volume

var _amb_clamor: AudioStreamPlayer = null
var _amb_nature: AudioStreamPlayer = null
var _amb_river_3d: AudioStreamPlayer3D = null
var _clamor_gain: float = 0.0
var _target_clamor_gain: float = 0.0

var _streams: Dictionary = {} # key -> Array[AudioStream] or AudioStream
var _last_play_ms: Dictionary = {} # key -> int
var _recent_burst_times: Dictionary = {} # key -> Array[int]
var _march_timer: float = 0.0
var _duck_timer: float = 0.0
var _bgm_volume: float = 0.85
var _sfx_volume: float = 0.90
var _swamp_suppressed: bool = false


func _ready() -> void:
	_ensure_audio_buses()

	for i in range(8):
		var p := AudioStreamPlayer.new()
		p.bus = BUS_TACTICAL
		p.volume_db = -4.0
		add_child(p)
		_players_2d.append(p)

	for i in range(POOL_3D_SIZE):
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = BUS_SFX_3D
		p3.unit_size = 14.0
		p3.max_distance = 75.0
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p3)
		_players_3d.append(p3)

	for i in range(2):
		var bp := AudioStreamPlayer.new()
		bp.bus = BUS_BGM
		bp.volume_db = -8.0 if i == 0 else -80.0
		add_child(bp)
		_bgm_players.append(bp)

	_amb_clamor = AudioStreamPlayer.new()
	_amb_clamor.bus = BUS_AMBIENT
	_amb_clamor.volume_db = -80.0
	add_child(_amb_clamor)

	_amb_nature = AudioStreamPlayer.new()
	_amb_nature.bus = BUS_AMBIENT
	_amb_nature.volume_db = -18.0
	add_child(_amb_nature)

	_amb_river_3d = AudioStreamPlayer3D.new()
	_amb_river_3d.bus = BUS_AMBIENT
	_amb_river_3d.unit_size = 12.0
	_amb_river_3d.max_distance = 45.0
	_amb_river_3d.position = Vector3(0.0, 0.0, -30.0)
	_amb_river_3d.volume_db = -8.0
	add_child(_amb_river_3d)

	_load_audio_assets()
	_apply_bus_volumes()
	_start_ambient_loops()
	set_bgm_state(BgmState.PEACE, true)


func _ensure_audio_buses() -> void:
	for bname in [BUS_BGM, BUS_AMBIENT, BUS_SFX_3D, BUS_TACTICAL]:
		if AudioServer.get_bus_index(bname) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bname)
			AudioServer.set_bus_send(idx, "Master")


func _load_stream_if_exists(path: String, want_loop: bool = false) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var st := load(path) as AudioStream
	if st == null:
		return null
	if want_loop:
		if st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = true
		elif st is AudioStreamWAV:
			(st as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	return st


func _load_audio_assets() -> void:
	# BGM tracks
	_bgm_streams[BgmState.PEACE] = _load_stream_if_exists("res://assets/audio/bgm/bgm_peace.ogg", true)
	_bgm_streams[BgmState.TENSION] = _load_stream_if_exists("res://assets/audio/bgm/bgm_raid_tension.ogg", true)
	_bgm_streams[BgmState.SIEGE] = _load_stream_if_exists("res://assets/audio/bgm/bgm_siege_battle.ogg", true)
	_bgm_streams[BgmState.BOSS] = _load_stream_if_exists("res://assets/audio/bgm/bgm_boss_fight.ogg", true)

	# Ambient loops
	var clamor := _load_stream_if_exists("res://assets/audio/ambient/amb_battle_clamor.ogg", true)
	if clamor != null:
		_amb_clamor.stream = clamor
	var nature := _load_stream_if_exists("res://assets/audio/ambient/amb_nature_day.ogg", true)
	if nature != null:
		_amb_nature.stream = nature
	var river := _load_stream_if_exists("res://assets/audio/ambient/amb_river_flow.ogg", true)
	if river != null:
		_amb_river_3d.stream = river

	# Synthesized fallbacks (always available so missing optional files never fail silently)
	var syn_sword := _make_tone(520.0, 220.0, 0.11, true)
	var syn_bow := _make_tone(780.0, 340.0, 0.13, false)
	var syn_hit := _make_tone(170.0, 75.0, 0.10, true)
	var syn_march := _make_tone(110.0, 65.0, 0.07, false)
	var syn_advance := _make_tone(330.0, 520.0, 0.20, false)
	var syn_hold := _make_tone(280.0, 280.0, 0.16, false)
	var syn_retreat := _make_tone(480.0, 240.0, 0.22, false)
	var syn_gold := _make_tone(880.0, 1320.0, 0.18, false)
	var syn_wall := _make_tone(140.0, 55.0, 0.18, true)
	var syn_collapse := _make_tone(120.0, 38.0, 0.48, true)
	var syn_brute := _make_tone(105.0, 42.0, 0.24, true)
	var syn_hammer := _make_tone(420.0, 260.0, 0.10, true)

	_register_sfx("horn_monster_raid", ["res://assets/audio/sfx/horn_monster_raid.wav"], syn_retreat)
	_register_sfx("monster_charge_roar", ["res://assets/audio/sfx/monster_charge_roar.wav"], syn_brute)
	_register_sfx("bell_shelter_alarm", ["res://assets/audio/sfx/bell_shelter_alarm.wav"], syn_retreat)
	_register_sfx("horn_ally_command", ["res://assets/audio/sfx/horn_ally_command.wav"], syn_advance)
	_register_sfx("sos_flare_whistle", ["res://assets/audio/sfx/sos_flare_whistle.wav"], syn_retreat)
	_register_sfx("fanfare_victory", ["res://assets/audio/sfx/fanfare_victory.wav"], syn_gold)
	_register_sfx("horn_retreat", ["res://assets/audio/sfx/horn_retreat.wav"], syn_retreat)

	_register_sfx("sword", ["res://assets/audio/sfx/sword_clash_1.wav", "res://assets/audio/sfx/sword_clash_2.wav", "res://assets/audio/sfx/sword_swing.wav"], syn_sword)
	_register_sfx("sword_swing", ["res://assets/audio/sfx/sword_swing.wav"], syn_sword)
	_register_sfx("bow", ["res://assets/audio/sfx/bow_shoot.wav"], syn_bow)
	_register_sfx("arrow_hit", ["res://assets/audio/sfx/arrow_hit.wav"], syn_hit)
	_register_sfx("brute_smash", ["res://assets/audio/sfx/brute_heavy_smash.wav"], syn_brute)
	_register_sfx("wall_hit", ["res://assets/audio/sfx/wall_hit_heavy.wav"], syn_wall)
	_register_sfx("building_collapse", ["res://assets/audio/sfx/building_collapse.wav"], syn_collapse)
	_register_sfx("cavalry_gallop", ["res://assets/audio/sfx/cavalry_gallop.wav"], syn_march)
	_register_sfx("monster_die", ["res://assets/audio/sfx/monster_die.wav"], syn_hit)
	_register_sfx("builder_hammer", ["res://assets/audio/sfx/builder_hammer.wav"], syn_hammer)
	_register_sfx("wood_chop", ["res://assets/audio/sfx/wood_chop.wav"], syn_hammer)
	_register_sfx("pickaxe_mine", ["res://assets/audio/sfx/pickaxe_mine.wav"], syn_sword)
	_register_sfx("building_place", ["res://assets/audio/sfx/building_place.wav"], syn_hold)

	_register_sfx("hit", [], syn_hit)
	_register_sfx("march", [], syn_march)
	_register_sfx("advance", ["res://assets/audio/sfx/horn_ally_command.wav"], syn_advance)
	_register_sfx("hold", [], syn_hold)
	_register_sfx("retreat", ["res://assets/audio/sfx/horn_retreat.wav"], syn_retreat)
	_register_sfx("gold", ["res://assets/audio/sfx/gold_coin.wav"], syn_gold)


func _register_sfx(key: String, paths: Array, fallback: AudioStream) -> void:
	var loaded: Array[AudioStream] = []
	for p in paths:
		var st := _load_stream_if_exists(str(p), false)
		if st != null:
			loaded.append(st)
	if loaded.is_empty() and fallback != null:
		loaded.append(fallback)
	_streams[key] = loaded


func _start_ambient_loops() -> void:
	if _amb_clamor != null and _amb_clamor.stream != null and not _amb_clamor.playing:
		_amb_clamor.play()
	if _amb_nature != null and _amb_nature.stream != null and not _amb_nature.playing:
		_amb_nature.play()
	if _amb_river_3d != null and _amb_river_3d.stream != null and not _amb_river_3d.playing:
		_amb_river_3d.play()


func _exit_tree() -> void:
	for p in _players_2d:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	for p3 in _players_3d:
		if is_instance_valid(p3):
			p3.stop()
			p3.stream = null
	for bp in _bgm_players:
		if is_instance_valid(bp):
			bp.stop()
			bp.stream = null
	for ap in [_amb_clamor, _amb_nature]:
		if ap != null and is_instance_valid(ap):
			ap.stop()
			ap.stream = null
	if _amb_river_3d != null and is_instance_valid(_amb_river_3d):
		_amb_river_3d.stop()
		_amb_river_3d.stream = null
	_players_2d.clear()
	_players_3d.clear()
	_bgm_players.clear()
	_bgm_streams.clear()
	_streams.clear()


func set_volumes(bgm_linear: float, sfx_linear: float) -> void:
	_bgm_volume = clampf(bgm_linear, 0.0, 1.0)
	_sfx_volume = clampf(sfx_linear, 0.0, 1.0)
	_apply_bus_volumes()


func get_volumes() -> Dictionary:
	return {"bgm": _bgm_volume, "sfx": _sfx_volume}


func _apply_bus_volumes() -> void:
	var bgm_idx := AudioServer.get_bus_index(BUS_BGM)
	var amb_idx := AudioServer.get_bus_index(BUS_AMBIENT)
	var s3d_idx := AudioServer.get_bus_index(BUS_SFX_3D)
	var tac_idx := AudioServer.get_bus_index(BUS_TACTICAL)
	var bgm_db := linear_to_db(maxf(0.0001, _bgm_volume)) if _bgm_volume > 0.01 else -80.0
	var sfx_db := linear_to_db(maxf(0.0001, _sfx_volume)) if _sfx_volume > 0.01 else -80.0
	if bgm_idx >= 0: AudioServer.set_bus_volume_db(bgm_idx, bgm_db)
	if amb_idx >= 0: AudioServer.set_bus_volume_db(amb_idx, sfx_db)
	if s3d_idx >= 0: AudioServer.set_bus_volume_db(s3d_idx, sfx_db)
	if tac_idx >= 0: AudioServer.set_bus_volume_db(tac_idx, sfx_db)


func set_bgm_state(new_state: int, immediate: bool = false) -> void:
	if new_state == _bgm_state and not immediate:
		return
	_bgm_state = new_state
	var st: AudioStream = _bgm_streams.get(new_state, null)
	if st == null or _bgm_players.size() < 2:
		return
	if immediate:
		var active_p := _bgm_players[_bgm_active_idx]
		var other_p := _bgm_players[1 - _bgm_active_idx]
		other_p.stop()
		active_p.stream = st
		active_p.volume_db = -8.0
		active_p.play()
		_bgm_fade_alpha = 1.0
		return
	var next_idx := 1 - _bgm_active_idx
	var next_p := _bgm_players[next_idx]
	next_p.stream = st
	next_p.volume_db = -60.0
	next_p.play()
	_bgm_active_idx = next_idx
	_bgm_fade_alpha = 0.0


func set_swamp_ambient_suppressed(suppressed: bool) -> void:
	if _swamp_suppressed == suppressed:
		return
	_swamp_suppressed = suppressed
	if suppressed:
		for bp in _bgm_players:
			if is_instance_valid(bp):
				bp.volume_db = -80.0
		if _amb_nature != null and is_instance_valid(_amb_nature):
			_amb_nature.volume_db = -80.0
		if _amb_river_3d != null and is_instance_valid(_amb_river_3d):
			_amb_river_3d.volume_db = -80.0
	else:
		if _bgm_players.size() > _bgm_active_idx and is_instance_valid(_bgm_players[_bgm_active_idx]):
			_bgm_players[_bgm_active_idx].volume_db = -8.0
		if _amb_nature != null and is_instance_valid(_amb_nature):
			_amb_nature.volume_db = -16.0
		if _amb_river_3d != null and is_instance_valid(_amb_river_3d):
			_amb_river_3d.volume_db = -8.0


func update_battlefield_mix(delta: float, active_combatants: int, target_bgm_state: int) -> void:
	if _swamp_suppressed:
		for bp in _bgm_players:
			if is_instance_valid(bp):
				bp.volume_db = move_toward(bp.volume_db, -80.0, delta * 60.0)
		if _amb_nature != null and is_instance_valid(_amb_nature):
			_amb_nature.volume_db = -80.0
		if _amb_clamor != null and is_instance_valid(_amb_clamor):
			_amb_clamor.volume_db = -80.0
		return
	set_bgm_state(target_bgm_state, false)
	if _bgm_players.size() >= 2 and _bgm_fade_alpha < 1.0:
		_bgm_fade_alpha = minf(1.0, _bgm_fade_alpha + delta * 0.5) # 2.0s smooth equal-power crossfade
		var active_p := _bgm_players[_bgm_active_idx]
		var old_p := _bgm_players[1 - _bgm_active_idx]
		var duck_lin := 0.63 if _duck_timer > 0.0 else 1.0
		var base_lin := db_to_linear(-8.0) * duck_lin
		var in_lin := maxf(0.0001, base_lin * sin(_bgm_fade_alpha * PI * 0.5))
		var out_lin := maxf(0.0001, base_lin * cos(_bgm_fade_alpha * PI * 0.5))
		active_p.volume_db = linear_to_db(in_lin)
		old_p.volume_db = linear_to_db(out_lin)
		if _bgm_fade_alpha >= 1.0 and old_p.playing:
			old_p.stop()
	elif _bgm_players.size() >= 2:
		var active_p2 := _bgm_players[_bgm_active_idx]
		var duck_db2 := -4.0 if _duck_timer > 0.0 else 0.0
		active_p2.volume_db = move_toward(active_p2.volume_db, -8.0 + duck_db2, delta * 12.0)

	if _duck_timer > 0.0:
		_duck_timer = maxf(0.0, _duck_timer - delta)

	# Layer 2: Battle Clamor swells smoothly when >= 6 combatants fight
	if active_combatants >= 6:
		_target_clamor_gain = clampf(0.30 + float(active_combatants - 6) * 0.04, 0.30, 0.95)
	else:
		_target_clamor_gain = 0.0
	_clamor_gain = move_toward(_clamor_gain, _target_clamor_gain, delta * 0.45)
	if _amb_clamor != null and _amb_clamor.stream != null:
		if _clamor_gain > 0.01:
			if not _amb_clamor.playing:
				_amb_clamor.play()
			_amb_clamor.volume_db = linear_to_db(_clamor_gain) - 6.0
		else:
			_amb_clamor.volume_db = -80.0
	if _amb_nature != null and _amb_nature.stream != null:
		var nat_gain := clampf(1.0 - _clamor_gain, 0.15, 1.0)
		_amb_nature.volume_db = linear_to_db(nat_gain) - 16.0


func _pick_stream(key: String) -> AudioStream:
	if not _streams.has(key):
		return null
	var arr: Array = _streams[key]
	if arr.is_empty():
		return null
	return arr[randi() % arr.size()]


func _can_play_with_anti_spam(key: String, min_cooldown_ms: int, max_poly_90ms: int = 4) -> bool:
	var now_ms := Time.get_ticks_msec()
	if min_cooldown_ms > 0:
		var last := int(_last_play_ms.get(key, -999999))
		if now_ms - last < min_cooldown_ms:
			return false
	var burst: Array = _recent_burst_times.get(key, [])
	var fresh: Array = []
	for t in burst:
		if now_ms - int(t) <= 90:
			fresh.append(int(t))
	if fresh.size() >= max_poly_90ms:
		_recent_burst_times[key] = fresh
		return false
	fresh.append(now_ms)
	_recent_burst_times[key] = fresh
	_last_play_ms[key] = now_ms
	return true


func play_tactical(key: String, duck_bgm_sec: float = 2.0, min_cooldown_ms: int = 250) -> bool:
	if not _can_play_with_anti_spam("tac_" + key, min_cooldown_ms, 2):
		return false
	var st := _pick_stream(key)
	if st == null or _players_2d.is_empty():
		return false
	if duck_bgm_sec > 0.0:
		_duck_timer = maxf(_duck_timer, duck_bgm_sec)
	for p in _players_2d:
		if not p.playing:
			p.stream = st
			p.pitch_scale = 1.0
			p.play()
			return true
	_players_2d[0].stream = st
	_players_2d[0].pitch_scale = 1.0
	_players_2d[0].play()
	return true


func play(key: String) -> void:
	if key in ["horn_monster_raid", "monster_charge_roar", "bell_shelter_alarm", "horn_ally_command", "sos_flare_whistle", "fanfare_victory", "horn_retreat"]:
		play_tactical(key, 2.0, 250)
		return
	var st := _pick_stream(key)
	if st == null or _players_2d.is_empty():
		return
	var cd := 45 if key in ["sword", "bow", "hit"] else 0
	if not _can_play_with_anti_spam("2d_" + key, cd, 4):
		return
	for p in _players_2d:
		if not p.playing:
			p.stream = st
			p.pitch_scale = randf_range(0.94, 1.08) if key in ["sword", "bow", "hit"] else 1.0
			p.play()
			return
	_players_2d[0].stream = st
	_players_2d[0].play()


func play_3d(key: String, world_pos: Vector3, min_cooldown_ms: int = 75, pitch_min: float = 0.90, pitch_max: float = 1.12) -> bool:
	if not _can_play_with_anti_spam("3d_" + key, min_cooldown_ms, 4):
		return false
	var st := _pick_stream(key)
	if st == null or _players_3d.is_empty():
		return false
	for p3 in _players_3d:
		if not p3.playing:
			p3.global_position = world_pos
			p3.stream = st
			p3.pitch_scale = randf_range(pitch_min, pitch_max)
			p3.play()
			return true
	_players_3d[0].global_position = world_pos
	_players_3d[0].stream = st
	_players_3d[0].pitch_scale = randf_range(pitch_min, pitch_max)
	_players_3d[0].play()
	return true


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
