extends GutTest


func test_audio_assets_imported_and_trimmed_cleanly() -> void:
	var required_bgm := [
		"res://assets/audio/bgm/bgm_peace.ogg",
		"res://assets/audio/bgm/bgm_raid_tension.ogg",
		"res://assets/audio/bgm/bgm_siege_battle.ogg",
		"res://assets/audio/bgm/bgm_boss_fight.ogg",
	]
	for p in required_bgm:
		assert_true(ResourceLoader.exists(p), "BGM exists: %s" % p)
		var st := load(p) as AudioStream
		assert_not_null(st, "BGM loads: %s" % p)

	var required_amb := [
		"res://assets/audio/ambient/amb_battle_clamor.ogg",
		"res://assets/audio/ambient/amb_nature_day.ogg",
		"res://assets/audio/ambient/amb_river_flow.ogg",
	]
	for p in required_amb:
		assert_true(ResourceLoader.exists(p), "Ambient exists: %s" % p)
		var st := load(p) as AudioStream
		assert_not_null(st, "Ambient loads: %s" % p)

	var required_sfx := [
		"res://assets/audio/sfx/horn_monster_raid.wav",
		"res://assets/audio/sfx/monster_charge_roar.wav",
		"res://assets/audio/sfx/bell_shelter_alarm.wav",
		"res://assets/audio/sfx/horn_ally_command.wav",
		"res://assets/audio/sfx/sos_flare_whistle.wav",
		"res://assets/audio/sfx/fanfare_victory.wav",
		"res://assets/audio/sfx/monster_die.wav",
	]
	for p in required_sfx:
		assert_true(ResourceLoader.exists(p), "SFX exists: %s" % p)
		var wav := load(p) as AudioStreamWAV
		assert_not_null(wav, "SFX loads as WAV: %s" % p)
		assert_true(wav.get_length() <= 5.0, "Trimmed SFX %s length %.2fs <= 5.0s" % [p, wav.get_length()])


func test_4_layer_battlefield_audio_buses_bgm_clamor_and_3d_antispam() -> void:
	var sfx := SoundFX.new()
	add_child_autofree(sfx)

	# 1. All 4 dedicated Audio Buses created under Master
	for bname in [SoundFX.BUS_BGM, SoundFX.BUS_AMBIENT, SoundFX.BUS_SFX_3D, SoundFX.BUS_TACTICAL]:
		assert_true(AudioServer.get_bus_index(bname) >= 0, "Audio bus %s registered" % bname)

	# 2. Adaptive BGM state transitions & battle clamor swelling with >= 6 combatants
	assert_eq(sfx._bgm_state, SoundFX.BgmState.PEACE, "Starts in PEACE BGM")
	sfx.update_battlefield_mix(0.5, 0, SoundFX.BgmState.TENSION)
	assert_eq(sfx._bgm_state, SoundFX.BgmState.TENSION, "Transitions to TENSION on warning")
	sfx.update_battlefield_mix(0.5, 16, SoundFX.BgmState.SIEGE)
	assert_eq(sfx._bgm_state, SoundFX.BgmState.SIEGE, "Transitions to SIEGE on active raid")
	assert_gt(sfx._target_clamor_gain, 0.5, "Battle clamor target swells when 16 combatants fight")
	assert_gt(sfx._clamor_gain, 0.0, "Battle clamor fades in")

	# Returning to PEACE after raid clears clamor & transitions smoothly back to PEACE BGM
	sfx.update_battlefield_mix(2.5, 0, SoundFX.BgmState.PEACE)
	assert_eq(sfx._bgm_state, SoundFX.BgmState.PEACE, "Returns to PEACE BGM immediately after raid ends")
	assert_almost_eq(sfx._target_clamor_gain, 0.0, 0.001, "Battle clamor target drops to 0 after battle")

	# 3. Tactical horn ducks BGM for 2.5s
	assert_true(sfx.play_tactical("horn_monster_raid", 2.5, 0), "Plays real monster raid horn")
	assert_almost_eq(sfx._duck_timer, 2.5, 0.05, "Tactical horn activates BGM ducking")

	# 4. 3D Pool & Anti-spam cooldown/polyphony
	assert_eq(sfx._players_3d.size(), SoundFX.POOL_3D_SIZE, "24 pooled 3D audio players")
	assert_true(sfx.play_3d("sword", Vector3(10, 0, -5), 80), "First 3D sword clash plays")
	assert_false(sfx.play_3d("sword", Vector3(12, 0, -5), 80), "Immediate duplicate 3D sword within 80ms blocked by anti-spam")

	# 5. Volume controls update AudioServer buses
	sfx.set_volumes(0.5, 0.25)
	assert_almost_eq(sfx.get_volumes()["bgm"], 0.5, 0.001)
	assert_almost_eq(sfx.get_volumes()["sfx"], 0.25, 0.001)
