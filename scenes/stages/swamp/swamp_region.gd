class_name SwampRegion
extends Node3D

signal replay_requested

const SWAMP_MODELS := "res://public/game_models/assets/models/swamp_models/"
const CROC_MODEL := SWAMP_MODELS + "crocodile.glb"
const CROC_KING_MODEL := SWAMP_MODELS + "crocodile_king.glb"
const BLACKSMITH_MODEL := SWAMP_MODELS + "blacksmith.glb"
const DOCK_MODEL := SWAMP_MODELS + "dock_platform.glb"
const BOAT_MODEL := SWAMP_MODELS + "boat.glb"
const DAM_MODEL := SWAMP_MODELS + "dam_wood.glb"
const DAM_BROKEN_MODEL := SWAMP_MODELS + "dam_wood_broken.glb"
const BAMBOO_MODEL := SWAMP_MODELS + "bamboo_cluster.glb"
const ROCK_GROUND_MODEL := SWAMP_MODELS + "rock_ground_tile.glb"
const SMITH_MOUND_MODEL := SWAMP_MODELS + "smith_mound.glb"
const CARCASS_MODEL := SWAMP_MODELS + "carcass_pile.glb"
const REED_MODEL := SWAMP_MODELS + "reed_clump.glb"
const DEAD_TREE_MODEL := SWAMP_MODELS + "dead_tree.glb"
const VILLAGE_MODELS := "res://public/game_models/assets/models/village_mod/village_models/"
const VILLAGE_LAYOUT_PATH := VILLAGE_MODELS + "village_layout.json"
const VILLAGE_WORLD_CENTER := Vector3(180.0, 0.0, -84.0)
const FARMER_FISH_POS := Vector3(165.4, 0.0, -34.6)

enum FarmerGuideState {
	FISHING,
	GUIDING,
	WAITING,
	RETURNING,
	ARRIVED,
}

const CROC_ID_BASE := 9001
const DAM_TARGET_ID := 9100
const CARCASS_TARGET_ID := 9101
const BLACKSMITH_ID := -900
const VISION_RANGE_M := 12.0
const BOSS_CLEAVE_RADIUS := 4.2
const BOSS_KNOCKBACK_DIST := 9.5
const CROC_REINFORCE_THRESHOLD := 15
const CROC_REINFORCE_BATCH := 8
const CROC_REINFORCE_COOLDOWN_S := 4.5

var state: SwampStageState = SwampStageState.new()
var story_state: SwampStoryState = SwampStoryState.new()
var _tgen: TerrainGen = null
var _general: General = null
var _soldiers_ref: Array = []
var _stockpile: Stockpile = null
var _sfx: SoundFX = null
var _strategic_map: StrategicMap = null
var _hud_ref: HUD = null
var _cmd_ref: CommandCenter = null

var _crocs: Array[Dictionary] = []
var _next_croc_id: int = CROC_ID_BASE
var _reinforce_cd: float = 0.0
var _blacksmith_node: Node3D = null
var _dam_node: Node3D = null
var _dam_broken_node: Node3D = null
var _carcass_node: Node3D = null
var _hud_banner: PanelContainer = null
var _hud_lbl: Label = null
var _vignette_rect: TextureRect = null
var _scouting_panel: PanelContainer = null
var _scouting_shown: bool = false
var _end_panel: PanelContainer = null
var _end_title_lbl: Label = null
var _end_body_lbl: Label = null
var _end_replay_btn: Button = null
var _was_in_swamp: bool = false

var _unit_attack_ages: Dictionary = {} # unit_id -> float
var _prev_down_soldiers: Dictionary = {} # unit_id -> bool

var audio_state: SwampAudioState = SwampAudioState.new()
var _atmo_applied: bool = false
var _saved_env_props: Dictionary = {}
var _saved_sun_props: Dictionary = {}
var _swamp_time: float = 0.0
var _smith_light: OmniLight3D = null
var _fog_sheets: Array[MeshInstance3D] = []
var _mud_bubbles: Array[CPUParticles3D] = []
var _swaying_reeds: Array[Dictionary] = []
var _missing_audio_warned: Dictionary = {}
var _mat_lib: MedievalMaterialLibrary = null

var _wind_player: AudioStreamPlayer = null
var _frog_player: AudioStreamPlayer = null
var _drum_player: AudioStreamPlayer = null
var _sfx_player: AudioStreamPlayer = null

var _village_root: Node3D = null
var _elder_node: Node3D = null
var _weapon_crate_node: Node3D = null
var _farmer_node: Node3D = null
var _farmer_rod: Node3D = null
var _farmer_state: int = FarmerGuideState.FISHING
var _farmer_wp_idx: int = 0
var _farmer_wait_timer: float = 0.0
var _farmer_bubble_timer: float = 0.0
var _farmer_bubble_lbl: Label3D = null
var _farmer_prompt_btn: Button = null
var _elder_prompt_btn: Button = null
var _dialogue_panel: DialoguePanel = null
var _fang_notice_timer: float = 0.0
var _fang_notice_lbl: PanelContainer = null
var _prev_e_down: bool = false
var _village_chickens: Array[Dictionary] = []


func _exit_tree() -> void:
	for p in [_wind_player, _frog_player, _drum_player, _sfx_player]:
		if p != null and is_instance_valid(p):
			p.stop()
			p.stream = null


func mark_unit_attacked(uid: int) -> void:
	_unit_attack_ages[uid] = 0.0


func gather_map_targets() -> Array:
	var out: Array = []
	if not state.dam_broken:
		out.append({"id": DAM_TARGET_ID, "pos": SwampTerrain.world_dam_pos(), "kind": "dam"})
	if not state.carcass_used:
		out.append({"id": CARCASS_TARGET_ID, "pos": SwampTerrain.WORLD_CARCASS_POS, "kind": "carcass"})
	for c in _crocs:
		var ai: CrocodileAI = c["ai"]
		if ai.state != CrocodileAI.State.DEAD:
			out.append({
				"id": ai.id,
				"pos": ai.position,
				"last_seen_pos": ai.last_seen_pos,
				"in_vision": bool(c.get("in_vision", false)),
				"ever_seen": ai.ever_seen,
				"sleeping": ai.state == CrocodileAI.State.SLEEPING,
				"kind": "boss" if ai.is_boss else "croc",
			})
	return out


func gather_vision_points() -> Array:
	var pts: Array = []
	if _general != null and not _general.unit_state.is_down():
		pts.append(_general.global_position)
	for s in _soldiers_ref:
		if is_instance_valid(s) and s.visible and not s.unit_state.is_down():
			if SwampTerrain.is_world_in_swamp(s.global_position):
				pts.append(s.global_position)
	return pts


func setup(p_tgen: TerrainGen, p_general: General, p_soldiers: Array, p_stockpile: Stockpile, p_sfx: SoundFX, p_map: StrategicMap, p_hud: Control, p_cmd: CommandCenter = null) -> void:
	_tgen = p_tgen
	_general = p_general
	_soldiers_ref = p_soldiers
	_stockpile = p_stockpile
	_sfx = p_sfx
	_strategic_map = p_map
	_hud_ref = p_hud as HUD
	_cmd_ref = p_cmd

	_build_region_props()
	_build_village()
	_build_farmer()
	_build_story_props_and_atmosphere()
	_setup_swamp_audio_players()
	_spawn_blacksmith()
	_spawn_crocodiles()
	_build_hud_banner(p_hud)
	_build_farmer_prompt(p_hud)


static func _strip_collisions(node: Node) -> void:
	if node == null:
		return
	for ch in node.get_children():
		if ch is CollisionShape3D or ch is CollisionPolygon3D or ch is StaticBody3D:
			ch.queue_free()
		else:
			_strip_collisions(ch)


func _is_clear_of_key_points(wp: Vector3) -> bool:
	var key_pts := [SwampTerrain.WORLD_CARCASS_POS, SwampTerrain.world_dam_pos(), SwampTerrain.WORLD_MOUND_CENTER]
	for kp in key_pts:
		if Vector2(wp.x - kp.x, wp.z - kp.z).length() <= 3.0:
			return false
	return true


func _make_soft_fog_texture() -> ImageTexture:
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx := (float(x) - half) / half
			var dy := (float(y) - half) / half
			var d := sqrt(dx * dx + dy * dy)
			var falloff := clampf(1.0 - smoothstep(0.25, 1.0, d), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, falloff))
	return ImageTexture.create_from_image(img)


func _build_story_props_and_atmosphere() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261227

	# 1. Story props (no CollisionShape3D, >3m away from carcass/dam/blacksmith)
	var story_defs := [
		{"path": SWAMP_MODELS + "boat_broken.glb", "pos": SwampTerrain.local_to_world(Vector3(-8, 0, 14)), "s": 1.3},
		{"path": "res://assets/models/bone_pile.glb", "pos": SwampTerrain.WORLD_BOSS_POS + Vector3(3.2, 0, 1.5), "s": 1.2},
		{"path": "res://assets/models/bone_pile.glb", "pos": SwampTerrain.WORLD_BOSS_POS + Vector3(-3.5, 0, 2.0), "s": 1.1},
		{"path": "res://assets/models/bone_pile.glb", "pos": SwampTerrain.WORLD_BOSS_POS + Vector3(2.8, 0, -3.2), "s": 1.3},
		{"path": "res://assets/models/bone_pile.glb", "pos": SwampTerrain.WORLD_BOSS_POS + Vector3(-3.0, 0, -3.0), "s": 1.0},
		{"path": "res://assets/models/bone_pile.glb", "pos": Vector3(195.0, 0, 82.0) + Vector3(3.8, 0, 1.0), "s": 1.1},
		{"path": "res://assets/models/bone_pile.glb", "pos": Vector3(195.0, 0, 82.0) + Vector3(-3.2, 0, -2.5), "s": 1.2},
	]
	for sd in story_defs:
		if _is_clear_of_key_points(sd["pos"]) and ResourceLoader.exists(sd["path"]):
			var n := _place_world_glb(sd["path"], sd["pos"], rng.randf_range(0.0, TAU), float(sd["s"]), "StoryProp_%d" % get_child_count())
			_strip_collisions(n)

	for i in range(5):
		var sp_p := SwampTerrain.WORLD_CENTER + Vector3(rng.randf_range(-28, 28), 0.0, rng.randf_range(-28, 28))
		if _is_clear_of_key_points(sp_p) and ResourceLoader.exists(SWAMP_MODELS + "spear_broken.glb"):
			var n := _place_world_glb(SWAMP_MODELS + "spear_broken.glb", sp_p, rng.randf_range(0.0, TAU), 1.1, "StoryProp_Spear_%d" % i)
			_strip_collisions(n)

	for i in range(3):
		var hp_p := SwampTerrain.WORLD_CENTER + Vector3(rng.randf_range(-24, 24), 0.0, rng.randf_range(-24, 24))
		if _is_clear_of_key_points(hp_p) and ResourceLoader.exists(SWAMP_MODELS + "helmet.glb"):
			var n := _place_world_glb(SWAMP_MODELS + "helmet.glb", hp_p, rng.randf_range(0.0, TAU), 1.0, "StoryProp_Helmet_%d" % i)
			_strip_collisions(n)

	# 2. Swaying reeds (30-40, +/-4 deg, period 3-5s)
	for i in range(34):
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(12.0, 46.0)
		var rp := SwampTerrain.WORLD_CENTER + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		if _is_clear_of_key_points(rp):
			var rn := _place_world_glb(REED_MODEL, rp, rng.randf_range(0.0, TAU), rng.randf_range(0.95, 1.35), "StoryProp_Reed_%d" % i)
			if rn != null:
				_strip_collisions(rn)
				_swaying_reeds.append({"node": rn, "phase": rng.randf_range(0.0, TAU), "period": rng.randf_range(3.0, 5.0)})

	# 3. 8 Mud Bubble CPUParticles3D strictly inside MUD zone (outside dry mound)
	var mud_placed := 0
	var attempts := 0
	while mud_placed < 8 and attempts < 60:
		attempts += 1
		var ang_b := rng.randf_range(0.0, TAU)
		var rad_b := rng.randf_range(13.0, 40.0)
		var bp := SwampTerrain.WORLD_CENTER + Vector3(cos(ang_b) * rad_b, 0.0, sin(ang_b) * rad_b)
		if SwampTerrain.get_world_zone(bp, false) != SwampTerrain.Zone.MUD:
			continue
		var bub := CPUParticles3D.new()
		bub.name = "SwampBubbles_%d" % mud_placed
		bub.position = Vector3(bp.x, _ground_y(bp.x, bp.z) + 0.08, bp.z)
		bub.amount = 2
		bub.lifetime = rng.randf_range(2.0, 5.0)
		bub.direction = Vector3(0, 1, 0)
		bub.spread = 8.0
		bub.initial_velocity_min = 0.25
		bub.initial_velocity_max = 0.45
		bub.gravity = Vector3.ZERO
		var sm := SphereMesh.new()
		sm.radius = 0.08
		sm.height = 0.16
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color("#4a3b2a")
		sm.material = smat
		bub.mesh = sm
		add_child(bub)
		_mud_bubbles.append(bub)
		mud_placed += 1

	# 4. Bỏ lớp màn sương mù nổi (SwampFogSheet) theo yêu cầu giữ màn hình trong trẻo

	# 5. 40 Fireflies (#d8f08a) in Bamboo Forest
	var ff := CPUParticles3D.new()
	ff.name = "SwampFireflies"
	ff.position = Vector3(126.0, 1.5, 75.0)
	ff.amount = 40
	ff.lifetime = 3.5
	ff.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ff.emission_box_extents = Vector3(20.0, 1.5, 45.0)
	ff.gravity = Vector3.ZERO
	ff.initial_velocity_min = 0.2
	ff.initial_velocity_max = 0.5
	ff.spread = 180.0
	var ffm := SphereMesh.new()
	ffm.radius = 0.06
	ffm.height = 0.12
	var ffmat := StandardMaterial3D.new()
	ffmat.albedo_color = Color("#d8f08a")
	ffmat.emission_enabled = true
	ffmat.emission = Color("#d8f08a")
	ffmat.emission_energy_multiplier = 1.6
	ffm.material = ffmat
	ff.mesh = ffm
	add_child(ff)

	# 6. Blacksmith Campfire OmniLight3D (#f2a63a, range 6m)
	_smith_light = OmniLight3D.new()
	_smith_light.name = "BlacksmithFireLight"
	_smith_light.light_color = Color("#f2a63a")
	_smith_light.omni_range = 6.0
	_smith_light.light_energy = 1.0
	var mc := SwampTerrain.WORLD_MOUND_CENTER
	_smith_light.position = Vector3(mc.x + 2.4, _ground_y(mc.x, mc.z) + 1.2, mc.z - 1.2)
	add_child(_smith_light)


func _setup_swamp_audio_players() -> void:
	_wind_player = AudioStreamPlayer.new()
	_wind_player.bus = SoundFX.BUS_AMBIENT
	_wind_player.volume_db = -80.0
	_wind_player.stream = _load_swamp_stream_or_fallback("wind_low.ogg", "", true, _synth_wind_loop())
	add_child(_wind_player)

	_frog_player = AudioStreamPlayer.new()
	_frog_player.bus = SoundFX.BUS_AMBIENT
	_frog_player.volume_db = -80.0
	_frog_player.stream = _load_swamp_stream_or_fallback("ambience_frogs.ogg", "", true, _synth_frog_loop())
	add_child(_frog_player)

	_drum_player = AudioStreamPlayer.new()
	_drum_player.bus = SoundFX.BUS_BGM
	_drum_player.volume_db = -80.0
	_drum_player.stream = _load_swamp_stream_or_fallback("tension_drum.ogg", "res://public/sounds/stereo_color-war-drum-484498.mp3", true, _synth_drum_loop())
	add_child(_drum_player)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = SoundFX.BUS_TACTICAL
	_sfx_player.volume_db = -4.0
	add_child(_sfx_player)


func _load_swamp_stream_or_fallback(file_name: String, alt_path: String, want_loop: bool, synth_fallback: AudioStream) -> AudioStream:
	var candidates := [
		"res://assets/audio/swamp/" + file_name,
		"res://assets/audio/ambient/" + file_name,
		"res://assets/audio/sfx/" + file_name,
	]
	for p in candidates:
		if ResourceLoader.exists(p):
			var st := load(p) as AudioStream
			if st != null:
				_enable_stream_loop(st, want_loop)
				return st
	if not _missing_audio_warned.has(file_name):
		_missing_audio_warned[file_name] = true
		push_warning("SwampRegion: Missing audio file '%s' (using safe fallback)" % file_name)
	if alt_path != "" and ResourceLoader.exists(alt_path):
		var alt := load(alt_path) as AudioStream
		if alt != null:
			_enable_stream_loop(alt, want_loop)
			return alt
	if synth_fallback != null:
		_enable_stream_loop(synth_fallback, want_loop)
	return synth_fallback


static func _enable_stream_loop(st: AudioStream, want_loop: bool) -> void:
	if not want_loop:
		return
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	elif st is AudioStreamMP3:
		(st as AudioStreamMP3).loop = true
	elif st is AudioStreamWAV:
		(st as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD


func _synth_wind_loop() -> AudioStreamWAV:
	var sr := 11025
	var n := sr * 2
	var data := PackedByteArray()
	data.resize(n * 2)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(sr)
		var gust := 0.55 + 0.45 * sin(t * PI)
		var noise := randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise, 0.04)
		var val := clampf((lp * 0.8 + sin(t * TAU * 58.0) * 0.12) * gust, -1.0, 1.0)
		var s := int(val * 6500.0)
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = n
	wav.data = data
	return wav


func _synth_frog_loop() -> AudioStreamWAV:
	var sr := 11025
	var n := sr * 2
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(sr)
		var val := 0.0
		# Two low frog ribbit pulses per 2s cycle
		if (t >= 0.20 and t <= 0.36) or (t >= 0.42 and t <= 0.56) or (t >= 1.35 and t <= 1.50):
			var env := sin(fmod(t, 0.16) / 0.16 * PI)
			val = sin(t * TAU * 135.0) * 0.65 * env + sin(t * TAU * 205.0) * 0.35 * env
		var s := clampi(int(val * 9000.0), -32767, 32767)
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = n
	wav.data = data
	return wav


func _synth_drum_loop() -> AudioStreamWAV:
	var sr := 11025
	var n := sr
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(sr)
		var beat := fmod(t, 0.5)
		var env := exp(-beat * 10.0)
		var freq := lerpf(92.0, 46.0, minf(1.0, beat * 4.0))
		var val := sin(t * TAU * freq) * env
		var s := clampi(int(val * 14000.0), -32767, 32767)
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = n
	wav.data = data
	return wav


func _synth_sfx_clip(is_splash: bool) -> AudioStreamWAV:
	var sr := 11025
	var dur := 0.45 if is_splash else 0.65
	var n := int(float(sr) * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(sr)
		var env := 1.0 - (t / dur)
		var val := 0.0
		if is_splash:
			val = randf_range(-1.0, 1.0) * env * env
		else:
			val = (sin(t * TAU * lerpf(180.0, 75.0, t / dur)) * 0.6 + randf_range(-0.4, 0.4)) * env
		var s := clampi(int(val * 15000.0), -32767, 32767)
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.data = data
	return wav


func _find_world_environment() -> WorldEnvironment:
	var root := get_parent()
	if root == null:
		return null
	var we := root.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we != null:
		return we
	for ch in root.get_children():
		if ch is WorldEnvironment:
			return ch as WorldEnvironment
	return null


func _set_swamp_atmosphere(active: bool) -> void:
	if _atmo_applied == active:
		return
	var root := get_parent()
	if root == null:
		return
	var we := _find_world_environment()
	if active:
		if we != null and we.environment != null:
			var e := we.environment
			_saved_env_props = {
				"fog_en": e.fog_enabled,
				"fog_col": e.fog_light_color,
				"fog_den": e.fog_density,
			}
			e.fog_enabled = true
			e.fog_light_color = Color("#56695f")
			e.fog_density = 0.0045
		if _sfx != null:
			_sfx.set_swamp_ambient_suppressed(true)
		_atmo_applied = true
	else:
		if we != null and we.environment != null and not _saved_env_props.is_empty():
			var e := we.environment
			e.fog_enabled = bool(_saved_env_props["fog_en"])
			e.fog_light_color = _saved_env_props["fog_col"]
			e.fog_density = float(_saved_env_props["fog_den"])
		if _sfx != null:
			_sfx.set_swamp_ambient_suppressed(false)
		_atmo_applied = false


func _play_swamp_audio_safe(file_name: String) -> void:
	var st := _load_swamp_stream_or_fallback(file_name, "", false, _synth_sfx_clip(file_name == "splash.ogg"))
	if st != null and _sfx_player != null and is_instance_valid(_sfx_player) and DisplayServer.get_name() != "headless":
		_sfx_player.stream = st
		_sfx_player.play()


func _spawn_water_splash(world_pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.position = world_pos + Vector3(0.0, 0.2, 0.0)
	p.amount = 16
	p.lifetime = 0.6
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3(0, 1, 0)
	p.spread = 45.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.0
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.14
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#2f4438")
	sm.material = mat
	p.mesh = sm
	add_child(p)
	var self_ref: WeakRef = weakref(self)
	var p_ref: WeakRef = weakref(p)
	get_tree().create_timer(0.8).timeout.connect(func():
		var sr_obj: Variant = self_ref.get_ref()
		var p_obj: Variant = p_ref.get_ref()
		if sr_obj != null and p_obj != null and is_instance_valid(p_obj):
			(p_obj as Node).queue_free()
	)
	_play_swamp_audio_safe("splash.ogg")


func _ground_y(wx: float, wz: float) -> float:
	if _tgen != null:
		return _tgen.cached_height_at(wx, wz)
	return 0.0


func _place_world_glb(glb_path: String, wp: Vector3, yaw: float = 0.0, scale_f: float = 1.0, custom_name: String = "", y_offset: float = 0.0) -> Node3D:
	if not ResourceLoader.exists(glb_path):
		return null
	var packed := load(glb_path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return null
	if custom_name != "":
		inst.name = custom_name
	if glb_path.begins_with("res://assets/models/"):
		if _mat_lib == null:
			var th: ArtThemeResource = ResourceLoader.load("res://config/medieval_art_theme.tres") as ArtThemeResource
			_mat_lib = MedievalMaterialLibrary.new(th)
		_mat_lib.reskin_node_tree(inst, glb_path)
	inst.position = Vector3(wp.x, _ground_y(wp.x, wp.z) + y_offset, wp.z)
	inst.rotation.y = yaw
	inst.scale = Vector3.ONE * scale_f
	add_child(inst)
	return inst


func _build_region_props() -> void:
	# 1. Cầu gỗ bắc qua sông chính tại (170, -41.1) (tránh ngã 3 sông ở x=180) + Bến thuyền trên bờ Nam
	var bp := SwampTerrain.WORLD_BRIDGE_POS
	var bridge_packed := load("res://assets/models/bridge_wood.glb") as PackedScene
	if bridge_packed != null:
		var bridge_node := bridge_packed.instantiate() as Node3D
		if bridge_node != null:
			bridge_node.name = "SwampRiverDockBridge"
			if _mat_lib == null:
				var th: ArtThemeResource = ResourceLoader.load("res://config/medieval_art_theme.tres") as ArtThemeResource
				_mat_lib = MedievalMaterialLibrary.new(th)
			_mat_lib.reskin_node_tree(bridge_node, "res://assets/models/bridge_wood.glb")
			bridge_node.position = Vector3(bp.x, -0.22, bp.z)
			bridge_node.rotation.y = PI * 0.5
			bridge_node.scale = Vector3(2.6, 1.55, 2.0)
			var deck_sb := StaticBody3D.new()
			deck_sb.collision_layer = 1
			var deck_col := CollisionShape3D.new()
			var deck_box := BoxShape3D.new()
			deck_box.size = Vector3(5.6, 0.3, 2.0)
			deck_col.shape = deck_box
			deck_col.position = Vector3(-0.15, 0.18, 0.0)
			deck_sb.add_child(deck_col)
			bridge_node.add_child(deck_sb)
			add_child(bridge_node)
	var boat_node := _place_world_glb(BOAT_MODEL, Vector3(176.5, 0.0, -40.2), 0.45, 1.15, "SwampRiverBoat", 0.0)
	if boat_node != null:
		boat_node.position.y = -0.58
	_place_world_glb("res://assets/models/lantern_post.glb", bp + Vector3(-2.6, 0.0, -7.2), 0.0, 1.2)
	_place_world_glb("res://assets/models/lantern_post.glb", bp + Vector3(2.6, 0.0, 7.2), 0.0, 1.2)

	var dp := SwampTerrain.WORLD_DOCK_POS + Vector3(0.0, 0.0, 1.5)
	_place_world_glb("res://assets/models/camp_banner.glb", dp + Vector3(-3.2, 0.0, 0.5), 0.2, 1.15)
	_place_world_glb("res://assets/models/barrel.glb", dp + Vector3(2.6, 0.0, 0.8), 0.4, 1.05)
	_place_world_glb("res://assets/models/crate.glb", dp + Vector3(3.4, 0.0, -0.2), -0.3, 1.05)
	_place_world_glb("res://assets/models/signpost.glb", dp + Vector3(3.2, 0.0, 1.8), PI, 1.15)

	# 1b. Cầu gỗ nhỏ bắc qua con suối nhánh tại (189, -20) nối Bến thuyền vào Đầm Lầy
	var sb_pack := load("res://assets/models/bridge_wood.glb") as PackedScene
	if sb_pack != null:
		var sb_node := sb_pack.instantiate() as Node3D
		if sb_node != null:
			sb_node.name = "SwampStreamFootbridge"
			_mat_lib.reskin_node_tree(sb_node, "res://assets/models/bridge_wood.glb")
			sb_node.position = Vector3(189.0, -0.22, -20.0)
			sb_node.scale = Vector3(2.2, 1.35, 1.8)
			add_child(sb_node)

	# 2. Đập gỗ mục dùng dam_wood.glb (và dam_wood_broken.glb khi vỡ) chắn ngang dòng sông nhỏ
	var dam_wp := SwampTerrain.world_dam_pos()
	_dam_node = _place_world_glb(DAM_MODEL, dam_wp, 0.0, 1.8, "SwampRottenDam", 0.35)
	_dam_broken_node = _place_world_glb(DAM_BROKEN_MODEL, dam_wp, 0.0, 1.8, "SwampRottenDamBroken", 0.35)
	if _dam_broken_node != null:
		_dam_broken_node.visible = false
	if _dam_node != null:
		CombatFX.update_overhead_hp(_dam_node, state.dam_hp, SwampStageState.DAM_MAX_HP)

	# 3. Gò thợ rèn ngay chính giữa đầm lầy (nền đảo mượt của TerrainGen, không đặt khối vuông smith_mound.glb)
	var mc := SwampTerrain.WORLD_MOUND_CENTER
	_place_world_glb("res://assets/models/camp_fire.glb", mc + Vector3(2.4, 0.0, -1.2), 0.0, 1.1)
	_place_world_glb("res://assets/models/torch_post.glb", mc + Vector3(-2.8, 0.0, 1.2), 0.0, 1.1)
	for i in range(6):
		var a := float(i) * TAU / 6.0 + 0.3
		var rim_p := mc + Vector3(cos(a) * 8.5, 0.0, sin(a) * 8.5)
		_place_world_glb("res://assets/models/deco_bush.glb" if i % 2 == 0 else REED_MODEL, rim_p, a, 1.15)

	# 4. Bỏ xác thú & rừng tre theo yêu cầu tinh gọn cảnh quan đầm lầy
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261226

	# 5. Bãi đá bờ Đông đầm lầy (khớp Zone.ROCKS: x 318..362, z 45..165)
	for i in range(28):
		var rx := rng.randf_range(322.0, 366.0)
		var rz := rng.randf_range(45.0, 165.0)
		var m := "res://assets/models/rock_cluster.glb" if i % 3 == 0 else ("res://assets/models/rock_big.glb" if i % 2 == 0 else "res://assets/models/rock.glb")
		_place_world_glb(m, Vector3(rx, 0.0, rz), rng.randf_range(0.0, TAU), rng.randf_range(0.9, 1.4))

	# 6. Phủ rừng cây mềm mại (giống cây gần thành: tree_pine_v1..v3) mật độ cao lên các đảo & ven bờ đầm
	var lush_islands := [
		{"c": Vector3(192.0, 0.0, 62.0), "r": 15.0, "trees": 30, "bushes": 24, "reeds": 22},
		{"c": Vector3(292.0, 0.0, 52.0), "r": 17.5, "trees": 38, "bushes": 28, "reeds": 26},
		{"c": Vector3(332.0, 0.0, 118.0), "r": 19.5, "trees": 42, "bushes": 30, "reeds": 28},
		{"c": Vector3(288.0, 0.0, 162.0), "r": 16.0, "trees": 34, "bushes": 24, "reeds": 24},
		{"c": Vector3(198.0, 0.0, 152.0), "r": 14.5, "trees": 28, "bushes": 22, "reeds": 22},
		{"c": Vector3(238.0, 0.0, 48.0), "r": 8.5, "trees": 10, "bushes": 14, "reeds": 16},
		{"c": Vector3(244.0, 0.0, 158.0), "r": 9.5, "trees": 12, "bushes": 16, "reeds": 18},
	]
	var tree_pool := [
		"res://assets/models/tree_pine_v1.glb",
		"res://assets/models/tree_pine_v2.glb",
		"res://assets/models/tree_pine_v3.glb",
	]
	for isl in lush_islands:
		var ic: Vector3 = isl["c"]
		var ir: float = isl["r"]
		for t_i in range(int(isl["trees"])):
			var ta := rng.randf_range(0.0, TAU)
			var tr := rng.randf_range(0.0, ir * 0.68)
			var tp := ic + Vector3(cos(ta) * tr, 0.0, sin(ta) * tr)
			var tm: String = tree_pool[(t_i + int(ic.x)) % tree_pool.size()]
			_place_world_glb(tm, tp, rng.randf_range(0.0, TAU), rng.randf_range(1.15, 1.75))
		for b_i in range(int(isl["bushes"])):
			var ba := rng.randf_range(0.0, TAU)
			var br := rng.randf_range(ir * 0.20, ir * 0.88)
			var bp2 := ic + Vector3(cos(ba) * br, 0.0, sin(ba) * br)
			_place_world_glb("res://assets/models/deco_bush.glb", bp2, rng.randf_range(0.0, TAU), rng.randf_range(0.95, 1.45))
		for r_i in range(int(isl["reeds"])):
			var ra := float(r_i) * TAU / float(isl["reeds"]) + rng.randf_range(-0.15, 0.15)
			var rr := rng.randf_range(ir * 0.78, ir * 1.05)
			var rp2 := ic + Vector3(cos(ra) * rr, 0.0, sin(ra) * rr)
			_place_world_glb(REED_MODEL, rp2, rng.randf_range(0.0, TAU), rng.randf_range(1.0, 1.45))

	# 7. Rừng cây dày bao quanh vành đai đầm lầy (Tây, Bắc, Đông, Nam) tạo cảm giác rừng rậm
	for p_i in range(130):
		var pang := rng.randf_range(0.0, TAU)
		var prad := rng.randf_range(102.0, 138.0)
		var px := mc.x + cos(pang) * prad * 1.12
		var pz := mc.z + sin(pang) * prad
		if absf(px - 180.0) < 18.0 and pz < 20.0:
			continue # Chừa lối cầu & bến thuyền
		if _ground_y(px, pz) < -0.3:
			continue
		var ptm: String = tree_pool[p_i % tree_pool.size()]
		_place_world_glb(ptm, Vector3(px, 0.0, pz), rng.randf_range(0.0, TAU), rng.randf_range(1.2, 1.85))
		if p_i % 2 == 0:
			_place_world_glb("res://assets/models/deco_bush.glb", Vector3(px + rng.randf_range(-2.5, 2.5), 0.0, pz + rng.randf_range(-2.5, 2.5)), rng.randf_range(0.0, TAU), rng.randf_range(1.0, 1.5))

	# 8. Điểm nhấn lau sậy, cây khô & khúc gỗ rải quanh lòng đầm mở rộng
	for i in range(60):
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(16.0, 88.0)
		var mx := mc.x + cos(ang) * rad
		var mz := mc.z + sin(ang) * rad
		var m := REED_MODEL
		if i % 15 == 0:
			m = DEAD_TREE_MODEL
		elif i % 7 == 0:
			m = "res://assets/models/deco_log.glb"
		elif i % 5 == 0:
			m = "res://assets/models/river_rock.glb"
		_place_world_glb(m, Vector3(mx, 0.0, mz), rng.randf_range(0.0, TAU), rng.randf_range(0.95, 1.45))


func _spawn_blacksmith() -> void:
	_blacksmith_node = _place_world_glb(BLACKSMITH_MODEL, SwampTerrain.WORLD_MOUND_CENTER, 0.0, 1.15, "SwampBlacksmith")
	state.blacksmith_pos = SwampTerrain.WORLD_MOUND_CENTER
	if _blacksmith_node != null:
		CombatFX.play_anim(_blacksmith_node, "idle", true)
		CombatFX.update_overhead_hp(_blacksmith_node, state.blacksmith_hp, 60)


func _spawn_crocodiles() -> void:
	var cid := CROC_ID_BASE
	var ga := SwampTerrain.WORLD_CENTER + Vector3(-24.0, 0.0, -10.0)
	var gb := SwampTerrain.WORLD_CENTER + Vector3(24.0, 0.0, 12.0)
	var gc := SwampTerrain.WORLD_CENTER + Vector3(45.0, 0.0, 38.0)
	var gd := SwampTerrain.WORLD_CENTER + Vector3(42.0, 0.0, -40.0)
	var ge := SwampTerrain.WORLD_CENTER + Vector3(-32.0, 0.0, -56.0)
	var gf := SwampTerrain.WORLD_CENTER + Vector3(12.0, 0.0, -52.0)
	for offset in [Vector3(-4.0, 0, -4.0), Vector3(4.0, 0, -4.0), Vector3(-4.0, 0, 4.0), Vector3(4.0, 0, 4.0)]:
		_spawn_one_croc(cid, 0, ga + (offset as Vector3), false)
		cid += 1
		_spawn_one_croc(cid, 1, gb + (offset as Vector3), false)
		cid += 1
		_spawn_one_croc(cid, 3, gc + (offset as Vector3), false)
		cid += 1
		_spawn_one_croc(cid, 4, gd + (offset as Vector3), false)
		cid += 1
		_spawn_one_croc(cid, 6, ge + (offset as Vector3), false)
		cid += 1
		_spawn_one_croc(cid, 7, gf + (offset as Vector3), false)
		cid += 1
	# Cá sấu nằm phơi nắng trên bờ & phục kích quanh các đảo + lối rút
	var shore_crocs := [
		Vector3(198.0, 0.0, 72.0),
		Vector3(282.0, 0.0, 62.0),
		Vector3(318.0, 0.0, 114.0),
		Vector3(280.0, 0.0, 152.0),
		Vector3(206.0, 0.0, 144.0),
		Vector3(236.0, 0.0, 52.0),
		Vector3(222.0, 0.0, 76.0),
		Vector3(256.0, 0.0, 122.0),
		Vector3(210.0, 0.0, 38.0),
		Vector3(196.0, 0.0, 24.0),
	]
	for sp in shore_crocs:
		_spawn_one_croc(cid, 5, sp, false)
		cid += 1
	# Boss Cá sấu chúa luôn đặt cuối cùng để giữ hợp đồng _crocs.back()
	_spawn_one_croc(cid, 2, SwampTerrain.WORLD_BOSS_POS, true)
	_next_croc_id = cid + 1


func _spawn_one_croc(cid: int, gid: int, world_pos: Vector3, is_boss: bool, is_reinforcement: bool = false) -> Dictionary:
	var ai := CrocodileAI.new(cid, gid, world_pos, is_boss, true)
	var path := CROC_KING_MODEL if is_boss else CROC_MODEL
	var node := _place_world_glb(path, world_pos, 0.0, 1.35 if is_boss else 1.05, "SwampCroc_%d" % cid)
	if node != null:
		CombatFX.play_anim(node, "sleep" if is_boss else "idle", true)
		CombatFX.update_overhead_hp(node, ai.hp, ai.max_hp)
	var entry := {"ai": ai, "node": node, "atk_cd": 0.0, "die_played": false, "in_vision": false, "is_reinforcement": is_reinforcement}
	if is_reinforcement and not _crocs.is_empty():
		_crocs.insert(maxi(0, _crocs.size() - 1), entry)
	else:
		_crocs.append(entry)
	return entry


func _make_vignette_texture() -> ImageTexture:
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx := (float(x) - half) / half
			var dy := (float(y) - half) / half
			var d := sqrt(dx * dx + dy * dy)
			var a := clampf(smoothstep(0.45, 1.35, d) * 0.72, 0.0, 0.72)
			img.set_pixel(x, y, Color(0.06, 0.10, 0.08, a))
	return ImageTexture.create_from_image(img)


func _build_hud_banner(p_hud: Control) -> void:
	if p_hud == null:
		return
	# 1. Creepy Edge Vignette Overlay (mouse pass-through)
	_vignette_rect = TextureRect.new()
	_vignette_rect.name = "SwampVignette"
	_vignette_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_rect.texture = _make_vignette_texture()
	_vignette_rect.visible = false
	p_hud.add_child(_vignette_rect)
	p_hud.move_child(_vignette_rect, 0)

	# 2. Top-Center Swamp Status Banner (no overlap with top-left HUD quick bar!)
	_hud_banner = PanelContainer.new()
	_hud_banner.name = "SwampHudBanner"
	_hud_banner.visible = false
	_hud_banner.anchor_left = 0.5
	_hud_banner.anchor_right = 0.5
	_hud_banner.offset_left = -310
	_hud_banner.offset_right = 310
	_hud_banner.offset_top = 48
	_hud_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_banner.add_theme_stylebox_override("panel", UITheme.make_hud_style(Color(0.05, 0.08, 0.07, 0.94), Color(0.44, 0.58, 0.42, 0.92)))
	_hud_lbl = Label.new()
	_hud_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_lbl.add_theme_font_size_override("font_size", 14)
	_hud_lbl.add_theme_color_override("font_color", Color(0.86, 0.93, 0.78))
	_hud_banner.add_child(_hud_lbl)
	p_hud.add_child(_hud_banner)

	# 3. Scouting Briefing / Clues Modal
	_scouting_panel = PanelContainer.new()
	_scouting_panel.name = "SwampScoutingPanel"
	_scouting_panel.visible = false
	_scouting_panel.anchor_left = 0.5
	_scouting_panel.anchor_right = 0.5
	_scouting_panel.anchor_top = 0.5
	_scouting_panel.anchor_bottom = 0.5
	_scouting_panel.offset_left = -310
	_scouting_panel.offset_right = 310
	_scouting_panel.offset_top = -175
	_scouting_panel.offset_bottom = 175
	_scouting_panel.add_theme_stylebox_override("panel", UITheme.make_modal_style(Color(0.05, 0.08, 0.07, 0.98), Color(0.48, 0.62, 0.44, 0.96), 22, 18))
	var sc_vb := VBoxContainer.new()
	sc_vb.add_theme_constant_override("separation", 10)
	var sc_ttl := Label.new()
	sc_ttl.text = "ĐẦM LẦY CÁ SẤU — TRINH SÁT THỰC ĐỊA"
	sc_ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sc_ttl.add_theme_font_size_override("font_size", 18)
	sc_ttl.add_theme_color_override("font_color", Color(0.86, 0.94, 0.62))
	var sc_body := Label.new()
	sc_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sc_body.add_theme_font_size_override("font_size", 14)
	sc_body.add_theme_color_override("font_color", Color(0.88, 0.92, 0.86))
	sc_body.text = "Thợ rèn của làng đang kẹt trên gò đất giữa đầm. Hãy đưa ông ấy về Bến thuyền an toàn.\n\nManh mối trinh sát thu được:\n• “Da đầu chúng chém mẻ cả rìu.”\n• “Con đập kia mục lắm rồi.”"
	var sc_btns := HBoxContainer.new()
	sc_btns.add_theme_constant_override("separation", 10)
	var btn_map := Button.new()
	btn_map.text = "Xem Bản đồ [M]"
	btn_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(btn_map, Color(0.16, 0.28, 0.22), Color(0.56, 0.78, 0.54), 14, 38.0)
	btn_map.pressed.connect(func():
		_scouting_panel.visible = false
		if _strategic_map != null:
			_strategic_map.open_map()
	)
	var btn_go := Button.new()
	btn_go.text = "⚔️ Tiếp tục"
	btn_go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(btn_go, Color(0.38, 0.20, 0.16), Color(0.92, 0.58, 0.42), 14, 38.0)
	btn_go.pressed.connect(func():
		_scouting_panel.visible = false
		state.phase = SwampStageState.Phase.BATTLE
	)
	sc_btns.add_child(btn_map)
	sc_btns.add_child(btn_go)
	sc_vb.add_child(sc_ttl)
	sc_vb.add_child(sc_body)
	sc_vb.add_child(sc_btns)
	_scouting_panel.add_child(sc_vb)
	p_hud.add_child(_scouting_panel)

	# 5. Victory / Defeat Result Modal with Replay Support (UC46)
	_end_panel = PanelContainer.new()
	_end_panel.name = "SwampEndPanel"
	_end_panel.visible = false
	_end_panel.anchor_left = 0.5
	_end_panel.anchor_right = 0.5
	_end_panel.anchor_top = 0.5
	_end_panel.anchor_bottom = 0.5
	_end_panel.offset_left = -280
	_end_panel.offset_right = 280
	_end_panel.offset_top = -150
	_end_panel.offset_bottom = 150
	_end_panel.add_theme_stylebox_override("panel", UITheme.make_modal_style(Color(0.06, 0.09, 0.08, 0.98), Color(0.68, 0.62, 0.36, 0.96), 24, 20))
	var end_vb := VBoxContainer.new()
	end_vb.add_theme_constant_override("separation", 12)
	_end_title_lbl = Label.new()
	_end_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title_lbl.add_theme_font_size_override("font_size", 20)
	_end_body_lbl = Label.new()
	_end_body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_end_body_lbl.add_theme_font_size_override("font_size", 14)
	var end_btns := HBoxContainer.new()
	end_btns.add_theme_constant_override("separation", 10)
	_end_replay_btn = Button.new()
	_end_replay_btn.text = "🔄 Chơi lại ngay"
	_end_replay_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(_end_replay_btn, Color(0.20, 0.36, 0.24), Color(0.54, 0.88, 0.56), 14, 40.0)
	_end_replay_btn.pressed.connect(func():
		if reset_stage_for_replay():
			replay_requested.emit()
	)
	var btn_close_end := Button.new()
	btn_close_end.text = "✖ Đóng"
	UITheme.style_button(btn_close_end, Color(0.28, 0.24, 0.24), Color(0.65, 0.65, 0.65), 14, 40.0)
	btn_close_end.pressed.connect(func(): _end_panel.visible = false)
	end_btns.add_child(_end_replay_btn)
	end_btns.add_child(btn_close_end)
	end_vb.add_child(_end_title_lbl)
	end_vb.add_child(_end_body_lbl)
	end_vb.add_child(end_btns)
	_end_panel.add_child(end_vb)
	p_hud.add_child(_end_panel)


func reset_stage_for_replay(force_allow: bool = false) -> bool:
	if not state.reset_for_replay(force_allow):
		return false
	state.blacksmith_pos = SwampTerrain.WORLD_MOUND_CENTER
	if _blacksmith_node != null:
		_blacksmith_node.global_position = Vector3(state.blacksmith_pos.x, _ground_y(state.blacksmith_pos.x, state.blacksmith_pos.z), state.blacksmith_pos.z)
		CombatFX.update_overhead_hp(_blacksmith_node, state.blacksmith_hp, 60)
	if _dam_node != null:
		_dam_node.visible = true
		CombatFX.update_overhead_hp(_dam_node, state.dam_hp, SwampStageState.DAM_MAX_HP)
	if _dam_broken_node != null:
		_dam_broken_node.visible = false
	for bub in _mud_bubbles:
		if is_instance_valid(bub):
			bub.emitting = true
	_reinforce_cd = 0.0
	for idx in range(_crocs.size() - 1, -1, -1):
		if bool(_crocs[idx].get("is_reinforcement", false)):
			var rnode := _crocs[idx].get("node") as Node3D
			if rnode != null and is_instance_valid(rnode):
				rnode.queue_free()
			_crocs.remove_at(idx)
	for c in _crocs:
		var ai: CrocodileAI = c["ai"]
		ai.hp = ai.max_hp
		ai.enraged = false
		ai.position = ai.home_pos
		ai.last_seen_pos = ai.home_pos
		ai.ever_seen = false
		ai.state = CrocodileAI.State.SLEEPING if ai.is_boss else CrocodileAI.State.IDLE
		ai.target_id = -1
		ai.target_lock_timer = 0.0
		ai.eat_timer = 0.0
		ai.sink_offset_y = 0.0
		c["atk_cd"] = 0.0
		c["die_played"] = false
		c["in_vision"] = false
		var cnode := c["node"] as Node3D
		if cnode != null:
			cnode.global_position = Vector3(ai.position.x, _ground_y(ai.position.x, ai.position.z), ai.position.z)
			CombatFX.play_anim(cnode, "sleep" if ai.is_boss else "idle", true)
			CombatFX.update_overhead_hp(cnode, ai.hp, ai.max_hp)
	_unit_attack_ages.clear()
	_prev_down_soldiers.clear()
	audio_state = SwampAudioState.new()
	if _end_panel != null:
		_end_panel.visible = false
	return true


func open_scouting_briefing() -> void:
	if _scouting_panel != null:
		_scouting_panel.visible = true
		state.phase = SwampStageState.Phase.SCOUTING


func has_target(tid: int, allow_dam: bool = true) -> bool:
	if tid == DAM_TARGET_ID:
		return allow_dam and not state.dam_broken
	for c in _crocs:
		var ai: CrocodileAI = c["ai"]
		if ai.id == tid and ai.state != CrocodileAI.State.DEAD:
			return true
	return false


func gather_enemy_dicts(allow_dam: bool = true) -> Array:
	var arr: Array = []
	for c in _crocs:
		var ai: CrocodileAI = c["ai"]
		if ai.state == CrocodileAI.State.DEAD:
			continue
		var wp := Vector3(ai.position.x, _ground_y(ai.position.x, ai.position.z), ai.position.z)
		arr.append({
			"id": ai.id,
			"position": wp,
			"radius": ai.body_radius,
			"hp": ai.hp,
			"type": CombatRules.UnitType.NONE,
			"returning": ai.state == CrocodileAI.State.RETURNING,
			"is_raider": false,
			"power": 40 if ai.is_boss else 12,
		})
	if allow_dam and not state.dam_broken:
		var dwp := SwampTerrain.world_dam_pos()
		dwp.y = _ground_y(dwp.x, dwp.z)
		arr.append({
			"id": DAM_TARGET_ID,
			"position": dwp,
			"radius": 2.2,
			"hp": state.dam_hp,
			"type": CombatRules.UnitType.NONE,
			"returning": false,
			"is_raider": false,
			"power": 5,
		})
	return arr


func apply_hit(target_id: int, base_dmg: int, attacker_world_pos: Vector3, attacker_id: int = 0) -> void:
	mark_unit_attacked(attacker_id)
	if target_id == DAM_TARGET_ID and not state.dam_broken:
		var broke := state.damage_dam(base_dmg)
		if _dam_node != null:
			CombatFX.spawn_damage_number(self, _dam_node.global_position, base_dmg, Color(1.0, 0.85, 0.2))
			CombatFX.spawn_hit_sparks(self, _dam_node.global_position, Color(0.9, 0.7, 0.3))
			CombatFX.update_overhead_hp(_dam_node, state.dam_hp, SwampStageState.DAM_MAX_HP)
			if broke:
				_dam_node.visible = false
				if _dam_broken_node != null:
					_dam_broken_node.visible = true
				for c in _crocs:
					var ai: CrocodileAI = c["ai"]
					if ai.state != CrocodileAI.State.DEAD:
						ai.enraged = true
					if ai.is_boss:
						ai.wake_boss()
						ai.state = CrocodileAI.State.CHASE
						ai.target_id = attacker_id
		return

	for c in _crocs:
		var ai: CrocodileAI = c["ai"]
		if ai.id != target_id or ai.state == CrocodileAI.State.DEAD:
			continue
		var dir_mult := CombatRules.directional_armor_multiplier(attacker_world_pos, ai.position, ai.facing, story_state.fang_weapon_owned)
		state.record_hit_direction(dir_mult)
		var final_dmg := maxi(1, int(floor(float(base_dmg) * dir_mult + 0.5)))
		ai.on_damaged(final_dmg, attacker_id)
		CrocodileAI.sync_group_alert(_crocs)
		var cnode := c["node"] as Node3D
		if cnode != null:
			var col := Color(0.7, 0.7, 0.7) if dir_mult < 0.5 else (Color(1.0, 0.35, 0.2) if dir_mult > 1.1 else Color(1.0, 0.85, 0.2))
			CombatFX.spawn_damage_number(self, cnode.global_position, final_dmg, col)
			CombatFX.spawn_hit_sparks(self, cnode.global_position, col)
			CombatFX.update_overhead_hp(cnode, ai.hp, ai.max_hp)
			if ai.state == CrocodileAI.State.DEAD and not bool(c["die_played"]):
				c["die_played"] = true
				CombatFX.play_anim(cnode, "die", true)
				if ai.is_boss:
					state.boss_killed = true
		return


func _update_audio_players(gen_in_swamp: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not gen_in_swamp:
		for p in [_wind_player, _frog_player, _drum_player]:
			if p != null and p.playing:
				p.stop()
		return
	if _wind_player != null and _wind_player.stream != null:
		if not _wind_player.playing:
			_wind_player.play()
		_wind_player.volume_db = -14.0
	if _frog_player != null and _frog_player.stream != null:
		if not _frog_player.playing:
			_frog_player.play()
		_frog_player.volume_db = linear_to_db(maxf(0.0001, audio_state.frog_volume)) - 12.0 if audio_state.frog_volume > 0.01 else -80.0
	if _drum_player != null and _drum_player.stream != null:
		if not _drum_player.playing:
			_drum_player.play()
		_drum_player.volume_db = linear_to_db(maxf(0.0001, audio_state.drum_volume)) - 10.0 if audio_state.drum_volume > 0.01 else -80.0


func _process(delta: float) -> void:
	if _general == null:
		return

	state.step_cooldown(delta)
	_swamp_time += delta
	for uid_k in _unit_attack_ages.keys():
		_unit_attack_ages[uid_k] = float(_unit_attack_ages[uid_k]) + delta

	var gen_in_swamp := SwampTerrain.is_world_in_swamp(_general.global_position)
	_set_swamp_atmosphere(gen_in_swamp)
	if gen_in_swamp and not _was_in_swamp and not _scouting_shown and state.result == SwampStageState.Result.ONGOING:
		_scouting_shown = true
		open_scouting_briefing()
	_was_in_swamp = gen_in_swamp

	if _fang_notice_timer > 0.0:
		_fang_notice_timer -= delta
		if _fang_notice_timer <= 0.0 and _fang_notice_lbl != null:
			_fang_notice_lbl.visible = false

	_update_farmer(delta)
	_update_chickens(delta)

	if is_dialogue_open() and _general != null:
		_general.velocity = Vector3.ZERO
		for s in _soldiers_ref:
			if is_instance_valid(s):
				s.velocity = Vector3.ZERO

	if _vignette_rect != null:
		_vignette_rect.visible = false

	if _smith_light != null:
		_smith_light.light_energy = 1.0 + 0.2 * sin(_swamp_time * 9.5)
	for sr in _swaying_reeds:
		var rn: Node3D = sr["node"]
		if is_instance_valid(rn):
			var per := float(sr["period"])
			var ph := float(sr["phase"])
			rn.rotation.z = deg_to_rad(4.0) * sin((_swamp_time / per) * TAU + ph)
	for fs in _fog_sheets:
		if is_instance_valid(fs):
			fs.position.x += 0.3 * delta
			if fs.position.x > SwampTerrain.WORLD_CENTER.x + 36.0:
				fs.position.x = SwampTerrain.WORLD_CENTER.x - 36.0
	for bub in _mud_bubbles:
		if is_instance_valid(bub):
			bub.emitting = not state.mud_drained

	# Mud slow-down on General & Soldiers
	if not state.mud_drained and gen_in_swamp:
		var m := SwampTerrain.world_speed_multiplier(CombatRules.UnitType.NONE, _general.global_position, false)
		_general.velocity.x *= m
		_general.velocity.z *= m
	for s in _soldiers_ref:
		if not is_instance_valid(s):
			continue
		var uid_s: int = int(s.unit_state.id)
		if s.unit_state.is_down() and not bool(_prev_down_soldiers.get(uid_s, false)):
			_prev_down_soldiers[uid_s] = true
			if SwampTerrain.is_world_in_swamp(s.global_position):
				state.record_soldier_lost()
		elif not s.unit_state.is_down():
			_prev_down_soldiers[uid_s] = false
		if s.visible and not state.mud_drained and SwampTerrain.is_world_in_swamp(s.global_position):
			var sm := SwampTerrain.world_speed_multiplier(s.unit_state.type, s.global_position, false)
			s.velocity.x *= sm
			s.velocity.z *= sm

	if state.result != SwampStageState.Result.ONGOING:
		_update_audio_players(false)
		_refresh_end_modal()
		_refresh_hud_banner(gen_in_swamp)
		return

	state.step_dam(delta)

	var candidates: Array = []
	var gpos := _general.global_position
	state.general_hp = _general.unit_state.hp
	candidates.append({"id": 0, "hp": state.general_hp, "position": gpos, "last_attack_age_s": float(_unit_attack_ages.get(0, 99.0))})
	if state.blacksmith_hp > 0 and state.escort_squad_id >= 0:
		candidates.append({"id": BLACKSMITH_ID, "hp": state.blacksmith_hp, "position": state.blacksmith_pos, "last_attack_age_s": 99.0})
	var carcass_wp := SwampTerrain.WORLD_CARCASS_POS
	var nearest_carcass_dist := Vector2(gpos.x - carcass_wp.x, gpos.z - carcass_wp.z).length()
	var escort_allies: Array = [ {"id": 0, "alive_count": 1 if state.general_hp > 0 else 0, "position": gpos}]

	for s in _soldiers_ref:
		if not is_instance_valid(s) or not s.visible or s.unit_state.is_down():
			continue
		var spos: Vector3 = s.global_position
		candidates.append({"id": s.unit_state.id, "hp": s.unit_state.hp, "position": spos, "last_attack_age_s": float(_unit_attack_ages.get(s.unit_state.id, 99.0))})
		nearest_carcass_dist = minf(nearest_carcass_dist, Vector2(spos.x - carcass_wp.x, spos.z - carcass_wp.z).length())
		escort_allies.append({"id": s.unit_state.id, "alive_count": 1, "position": spos})

	if state.step_carcass(delta, nearest_carcass_dist):
		for c in _crocs:
			var ai: CrocodileAI = c["ai"]
			if ai.is_boss or ai.state == CrocodileAI.State.DEAD or ai.state == CrocodileAI.State.CHASE:
				continue
			if Vector2(ai.position.x - carcass_wp.x, ai.position.z - carcass_wp.z).length() <= SwampStageState.CARCASS_ATTRACT_RANGE:
				ai.bait_pos = SwampTerrain.WORLD_BAIT_POS
				ai.state = CrocodileAI.State.EATING
				ai.eat_timer = SwampStageState.CARCASS_EAT_DURATION_S

	# Blacksmith escort
	state.update_escort(escort_allies)
	if _blacksmith_node != null:
		if state.escort_squad_id >= 0:
			var leader_wp := gpos
			for ea in escort_allies:
				if int(ea["id"]) == state.escort_squad_id:
					leader_wp = ea["position"]
					break
			var to_leader := leader_wp - state.blacksmith_pos
			to_leader.y = 0.0
			if to_leader.length() > 2.2:
				var b_spd := 4.8 * SwampTerrain.world_speed_multiplier(CombatRules.UnitType.NONE, state.blacksmith_pos, state.mud_drained)
				state.blacksmith_pos += to_leader.normalized() * b_spd * delta
				var bwp := Vector3(state.blacksmith_pos.x, _ground_y(state.blacksmith_pos.x, state.blacksmith_pos.z), state.blacksmith_pos.z)
				_blacksmith_node.global_position = bwp
				var lwp := Vector3(leader_wp.x, bwp.y, leader_wp.z)
				if bwp.distance_to(lwp) > 0.1:
					_blacksmith_node.look_at(lwp, Vector3.UP)
				CombatFX.play_anim(_blacksmith_node, "walk")
			else:
				CombatFX.play_anim(_blacksmith_node, "idle")
		else:
			CombatFX.play_anim(_blacksmith_node, "idle")

	# Step crocodiles with pack alert sync, reinforcement waves & real animations
	check_and_spawn_reinforcements(delta, gen_in_swamp and gpos.z >= 12.0)
	for c in _crocs:
		var ai: CrocodileAI = c["ai"]
		if ai.state == CrocodileAI.State.DEAD:
			continue
		c["atk_cd"] = maxf(0.0, float(c["atk_cd"]) - delta)
		ai.step_ai(delta, candidates)
	CrocodileAI.sync_group_alert(_crocs)

	for c in _crocs:
		var ai: CrocodileAI = c["ai"]
		var cnode := c["node"] as Node3D
		if ai.state == CrocodileAI.State.DEAD:
			c["in_vision"] = false
			continue
		var moving := false
		var move_target := ai.position
		var c_spd := ai.current_speed(state.mud_drained)
		if ai.state == CrocodileAI.State.CHASE and ai.target_id != -1:
			for cand in candidates:
				if int(cand["id"]) == ai.target_id:
					move_target = cand["position"]
					break
			var diff := move_target - ai.position
			diff.y = 0.0
			var dist := diff.length()
			if dist > ai.attack_range:
				moving = true
				ai.turn_towards(diff, delta)
				var next_p := ai.position + ai.facing * c_spd * delta
				if SwampTerrain.get_world_zone(next_p, state.mud_drained) != SwampTerrain.Zone.DOCK and SwampTerrain.is_world_in_swamp(next_p) and next_p.z >= 8.0:
					ai.position = next_p
			elif float(c["atk_cd"]) <= 0.0:
				ai.turn_towards(diff, delta)
				c["atk_cd"] = ai.cooldown_s
				if cnode != null:
					CombatFX.play_anim(cnode, "attack", true)
				if ai.is_boss:
					_execute_boss_slam_attack(ai)
				else:
					_deal_croc_damage(ai.target_id, ai.damage)
		elif ai.state == CrocodileAI.State.RETURNING:
			var to_home := ai.home_pos - ai.position
			to_home.y = 0.0
			if to_home.length() > 0.5:
				moving = true
				ai.turn_towards(to_home, delta)
				ai.position += ai.facing * c_spd * delta
			else:
				ai.state = CrocodileAI.State.IDLE
		elif ai.state == CrocodileAI.State.EATING:
			var to_bait := ai.bait_pos - ai.position
			to_bait.y = 0.0
			if to_bait.length() > 1.5:
				moving = true
				ai.turn_towards(to_bait, delta)
				ai.position += ai.facing * c_spd * delta
			else:
				ai.eat_timer -= delta
				if ai.eat_timer <= 0.0:
					ai.state = CrocodileAI.State.RETURNING

		if cnode != null:
			var in_mud_zone := SwampTerrain.get_world_zone(ai.position, state.mud_drained) == SwampTerrain.Zone.MUD
			ai.update_submersion(delta, state.mud_drained, in_mud_zone)
			var cwp := Vector3(ai.position.x, _ground_y(ai.position.x, ai.position.z) + ai.sink_offset_y, ai.position.z)
			cnode.global_position = cwp
			if ai.emerged_just_now:
				_spawn_water_splash(Vector3(ai.position.x, _ground_y(ai.position.x, ai.position.z), ai.position.z))
			var look_wp := Vector3(ai.position.x + ai.facing.x, cwp.y, ai.position.z + ai.facing.z)
			if cwp.distance_to(look_wp) > 0.05:
				cnode.look_at(look_wp, Vector3.UP)
			var unit_in_12m := false
			for cand in candidates:
				if int(cand["id"]) == BLACKSMITH_ID:
					continue
				var cp: Vector3 = cand["position"]
				if Vector2(cp.x - ai.position.x, cp.z - ai.position.z).length() <= VISION_RANGE_M:
					unit_in_12m = true
					break
			c["in_vision"] = unit_in_12m
			if unit_in_12m:
				ai.ever_seen = true
				ai.last_seen_pos = ai.position
			cnode.visible = true
			if ai.state == CrocodileAI.State.SLEEPING:
				CombatFX.play_anim(cnode, "sleep")
			else:
				CombatFX.play_anim(cnode, "walk" if moving else "idle")

	# Update swamp audio state machine & live audio players
	var any_chasing := false
	for c in _crocs:
		if (c["ai"] as CrocodileAI).state == CrocodileAI.State.CHASE:
			any_chasing = true
			break
	audio_state.step(delta, any_chasing)
	if audio_state.consume_alert_sfx():
		_play_swamp_audio_safe("croc_alert.ogg")
	_update_audio_players(gen_in_swamp)

	# Win/Loss evaluation in world coords (Defeat takes precedence on same frame)
	if state.blacksmith_hp <= 0 or state.general_hp <= 0:
		state.result = SwampStageState.Result.DEFEAT
		state.phase = SwampStageState.Phase.ENDED
		_show_end_modal()
	elif SwampTerrain.get_world_zone(state.blacksmith_pos, state.mud_drained) == SwampTerrain.Zone.DOCK:
		state.result = SwampStageState.Result.VICTORY
		state.phase = SwampStageState.Phase.ENDED
		if state.cooldown_remaining_s <= 0.0:
			state.reward_iron_granted = SwampStageState.IRON_REWARD
			state.cooldown_remaining_s = SwampStageState.REPLAY_COOLDOWN_S
			if _stockpile != null:
				_stockpile.add_stored("iron_ingot", state.reward_iron_granted)
		else:
			state.reward_iron_granted = 0
		_show_end_modal()

	_refresh_hud_banner(gen_in_swamp)


func _show_end_modal() -> void:
	if _end_panel == null:
		return
	_end_panel.visible = true
	_refresh_end_modal()


func _refresh_end_modal() -> void:
	if _end_panel == null or not _end_panel.visible:
		return
	if state.result == SwampStageState.Result.VICTORY:
		_end_title_lbl.text = "🎉 CHIẾN THẮNG ĐẦM LẦY!"
		_end_title_lbl.add_theme_color_override("font_color", Color(0.98, 0.88, 0.36))
		_end_body_lbl.text = "Đạt: %d / 3 ⭐  •  Mất lính: %d  •  Cá chúa: %s\nThưởng: +%d Thỏi sắt vào kho\nHồi ải: %ds%s" % [
			state.compute_stars(),
			state.soldiers_lost,
			"Đã hạ" if state.boss_killed else "Chưa hạ",
			state.reward_iron_granted,
			int(ceil(state.cooldown_remaining_s)),
			"\n“Các cậu làm được rồi. Cả làng cảm ơn.”" if story_state.fang_weapon_owned else "",
		]
		_end_replay_btn.disabled = not state.can_replay()
		_end_replay_btn.text = "🔄 Chơi lại" if state.can_replay() else ("⏳ Hồi ải (%ds)" % int(ceil(state.cooldown_remaining_s)))
	elif state.result == SwampStageState.Result.DEFEAT:
		var r := state.hit_direction_ratios()
		_end_title_lbl.text = "THẤT BẠI TRONG ĐẦM LẦY"
		_end_title_lbl.add_theme_color_override("font_color", Color(0.95, 0.36, 0.32))
		_end_body_lbl.text = "Thợ rèn hoặc Tướng đã gục.\nTỷ lệ đòn đánh: Đầu %.0f%%  •  Hông %.0f%%  •  Đuôi %.0f%%\n(Mẹo: Đầu cá sấu rất cứng, chỉ chịu 20%% sát thương!)" % [
			r["head_pct"], r["flank_pct"], r["tail_pct"]
		]
		_end_replay_btn.disabled = false
		_end_replay_btn.text = "🔄 Chơi lại ngay"


func _refresh_hud_banner(gen_in_swamp: bool) -> void:
	if _hud_banner == null or _hud_lbl == null:
		return
	_hud_banner.visible = gen_in_swamp or state.result != SwampStageState.Result.ONGOING
	if not _hud_banner.visible:
		return
	if state.result == SwampStageState.Result.VICTORY:
		_hud_lbl.text = " 🎉 ĐẦM LẦY: CHIẾN THẮNG! (%d/3 ⭐) +%d Thỏi sắt " % [state.compute_stars(), state.reward_iron_granted]
	elif state.result == SwampStageState.Result.DEFEAT:
		var r := state.hit_direction_ratios()
		_hud_lbl.text = " THẤT BẠI! Đầu %.0f%% • Hông %.0f%% • Đuôi %.0f%% " % [r["head_pct"], r["flank_pct"], r["tail_pct"]]
	else:
		var alert_txt := ""
		if audio_state.mode == SwampAudioState.Mode.SILENCE:
			alert_txt = " | Im lặng chết chóc..."
		elif audio_state.mode == SwampAudioState.Mode.ALERT:
			alert_txt = " | ⚠️ BỊ TRUY ĐUỔI!"
		var dam_txt := "Đã cạn (CÁ SẤU NỔI ĐIÊN!)" if state.mud_drained else ("Đang rút %.0fs — CÁ SẤU NỔI ĐIÊN!" % state.dam_drain_timer if state.dam_broken else "Đập %d HP" % state.dam_hp)
		_hud_lbl.text = " Đầm Lầy | Thợ rèn: %d HP | Cá sấu: %d | %s | Bùn: %s%s " % [
			state.blacksmith_hp,
			living_regular_croc_count(),
			dam_txt,
			"Khô" if state.mud_drained else "Lầy",
			alert_txt,
		]


func living_regular_croc_count() -> int:
	var cnt := 0
	for c in _crocs:
		var ai: CrocodileAI = c["ai"]
		if not ai.is_boss and ai.state != CrocodileAI.State.DEAD:
			cnt += 1
	return cnt


func check_and_spawn_reinforcements(delta: float, active_in_swamp: bool) -> int:
	if _reinforce_cd > 0.0:
		_reinforce_cd = maxf(0.0, _reinforce_cd - delta)
	if not active_in_swamp or state.result != SwampStageState.Result.ONGOING or _reinforce_cd > 0.0:
		return 0
	if living_regular_croc_count() >= CROC_REINFORCE_THRESHOLD:
		return 0
	_reinforce_cd = CROC_REINFORCE_COOLDOWN_S
	var spawn_spots := [
		Vector3(186.0, 0.0, 48.0),
		Vector3(212.0, 0.0, 168.0),
		Vector3(276.0, 0.0, 174.0),
		Vector3(316.0, 0.0, 92.0),
		Vector3(294.0, 0.0, 36.0),
		Vector3(244.0, 0.0, 28.0),
		Vector3(178.0, 0.0, 118.0),
		Vector3(308.0, 0.0, 148.0),
	]
	var gpos := _general.global_position if _general != null else SwampTerrain.WORLD_CENTER
	var spawned := 0
	for i in range(CROC_REINFORCE_BATCH):
		var sp: Vector3 = spawn_spots[i % spawn_spots.size()]
		if Vector2(sp.x - gpos.x, sp.z - gpos.z).length() < 18.0:
			sp = spawn_spots[(i + 4) % spawn_spots.size()]
		var jitter := Vector3(float((i % 3) - 1) * 2.8, 0.0, float((i / 3) - 1) * 2.8)
		var wp := sp + jitter
		var entry := _spawn_one_croc(_next_croc_id, 90 + (i % 2), wp, false, true)
		_next_croc_id += 1
		var ai: CrocodileAI = entry["ai"]
		ai.enraged = state.dam_broken
		ai.state = CrocodileAI.State.CHASE
		ai.target_id = 0
		ai.target_lock_timer = CrocodileAI.TARGET_LOCK_S
		if is_inside_tree():
			_spawn_water_splash(Vector3(wp.x, _ground_y(wp.x, wp.z), wp.z))
		spawned += 1
	return spawned


func _execute_boss_slam_attack(boss_ai: CrocodileAI) -> void:
	_deal_croc_damage(boss_ai.target_id, boss_ai.damage)
	var bpos := boss_ai.position
	if is_inside_tree():
		_spawn_water_splash(Vector3(bpos.x, _ground_y(bpos.x, bpos.z), bpos.z))
	var splash_dmg := maxi(1, int(round(float(boss_ai.damage) * 0.45)))
	if _general != null and not _general.unit_state.is_down():
		var gp := _general.global_position
		var dg := Vector2(gp.x - bpos.x, gp.z - bpos.z).length()
		if dg <= BOSS_CLEAVE_RADIUS or boss_ai.target_id == 0:
			if boss_ai.target_id != 0:
				_deal_croc_damage(0, splash_dmg)
			var kdir_g := Vector3(gp.x - bpos.x, 0.0, gp.z - bpos.z)
			if kdir_g.length_squared() < 0.001:
				kdir_g = boss_ai.facing
			_general.apply_knockback(kdir_g, 7.5, 0.36)
	for s in _soldiers_ref:
		if not is_instance_valid(s) or not s.visible or s.unit_state.is_down():
			continue
		var sp: Vector3 = s.global_position
		var ds := Vector2(sp.x - bpos.x, sp.z - bpos.z).length()
		if ds <= BOSS_CLEAVE_RADIUS or int(s.unit_state.id) == boss_ai.target_id:
			if int(s.unit_state.id) != boss_ai.target_id:
				_deal_croc_damage(int(s.unit_state.id), splash_dmg)
			if not s.unit_state.is_down():
				var kdir := Vector3(sp.x - bpos.x, 0.0, sp.z - bpos.z)
				if kdir.length_squared() < 0.001:
					kdir = boss_ai.facing
				(s as Soldier).apply_knockback(kdir, BOSS_KNOCKBACK_DIST, 0.38)


func _deal_croc_damage(target_id: int, dmg: int) -> void:
	if target_id == BLACKSMITH_ID:
		state.blacksmith_hp = maxi(0, state.blacksmith_hp - dmg)
		if _blacksmith_node != null:
			CombatFX.spawn_damage_number(self, _blacksmith_node.global_position, dmg, Color(1.0, 0.25, 0.25))
			CombatFX.update_overhead_hp(_blacksmith_node, state.blacksmith_hp, 60)
		return
	if target_id == 0 and _general != null:
		_general.unit_state.take_damage(dmg)
		CombatFX.spawn_damage_number(self, _general.global_position, dmg, Color(1.0, 0.25, 0.25))
		return
	for s in _soldiers_ref:
		if is_instance_valid(s) and s.unit_state.id == target_id and not s.unit_state.is_down():
			s.unit_state.take_damage(dmg)
			CombatFX.spawn_damage_number(self, s.global_position, dmg, Color(1.0, 0.25, 0.25))
			CombatFX.update_overhead_hp(s, s.unit_state.hp, s.unit_state.max_hp)
			if s.unit_state.is_down():
				s.play_death_and_hide()
			return


func _build_village() -> void:
	_village_root = Node3D.new()
	_village_root.name = "Village"
	_village_root.position = VILLAGE_WORLD_CENTER
	add_child(_village_root)

	var f := FileAccess.open(VILLAGE_LAYOUT_PATH, FileAccess.READ)
	if f == null:
		push_warning("SwampRegion: missing village_layout.json at %s" % VILLAGE_LAYOUT_PATH)
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return
	var objects: Array = (parsed as Dictionary).get("objects", [])
	for item in objects:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item
		var model_name := str(d.get("model", ""))
		if model_name == "":
			continue
		var lx := float(d.get("x", 0.0))
		var lz := float(d.get("z", 0.0))
		var rot_y := float(d.get("rot_y", 0.0))
		var wx := VILLAGE_WORLD_CENTER.x + lx
		var wz := VILLAGE_WORLD_CENTER.z + lz
		var wy := _ground_y(wx, wz) - VILLAGE_WORLD_CENTER.y

		if model_name == "big_tree":
			var tree_node := _build_realistic_ancient_tree()
			tree_node.position = Vector3(lx, wy, lz)
			tree_node.rotation_degrees.y = rot_y
			_village_root.add_child(tree_node)
			_add_village_collision(tree_node, model_name)
			continue

		var path := VILLAGE_MODELS + model_name + ".glb"
		if not ResourceLoader.exists(path):
			continue
		var packed := load(path) as PackedScene
		if packed == null:
			continue
		var inst := packed.instantiate() as Node3D
		if inst == null:
			continue
		if model_name == "path_tile":
			wy -= 0.02
			inst.rotation_degrees.x = -2.0
		inst.position = Vector3(lx, wy, lz)
		inst.rotation_degrees.y = rot_y
		_apply_village_textures(inst, path, model_name)
		_village_root.add_child(inst)
		_add_village_collision(inst, model_name)
		if model_name == "village_elder":
			_elder_node = inst
			CombatFX.play_anim(inst, "sit_idle", true)
		elif model_name == "weapon_crate":
			_weapon_crate_node = inst
		elif model_name == "chicken":
			CombatFX.play_anim(inst, "peck", true)
			_village_chickens.append({
				"node": inst,
				"home": Vector3(wx, 0.0, wz),
				"target": Vector3(wx, 0.0, wz),
				"state": "peck",
				"timer": randf_range(0.8, 2.6),
			})

	# Lush framing trees, rounded leafy trees & flowering bushes matching village.jpg
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261230
	var tree_pool := [
		"res://assets/models/tree_pine_v1.glb",
		"res://assets/models/tree_pine_v2.glb",
		"res://assets/models/tree_pine_v3.glb",
	]
	# Left, back, and right forest perimeter around the village
	for i in range(44):
		var lx := 0.0
		var lz := 0.0
		if i < 16:
			lx = rng.randf_range(-25.0, -15.5)
			lz = rng.randf_range(-22.0, 18.0)
		elif i < 30:
			lx = rng.randf_range(-18.0, 18.0)
			lz = rng.randf_range(-25.5, -18.5)
		else:
			lx = rng.randf_range(16.5, 25.0)
			lz = rng.randf_range(-20.0, 16.0)
		var wp := VILLAGE_WORLD_CENTER + Vector3(lx, 0.0, lz)
		if i % 3 == 0:
			_spawn_village_leafy_tree(wp, rng.randf_range(0.9, 1.35), rng)
		else:
			_place_world_glb(tree_pool[i % tree_pool.size()], wp, rng.randf_range(0.0, TAU), rng.randf_range(1.0, 1.45))

	# Rounded leafy deciduous trees in the right-hand grassy meadow & behind houses (as in village.jpg)
	var leafy_spots := [
		[Vector3(8.5, 0.0, 2.0), 0.95],
		[Vector3(12.5, 0.0, -2.5), 1.05],
		[Vector3(-4.0, 0.0, -14.0), 1.0],
	]
	for ls in leafy_spots:
		var wp: Vector3 = VILLAGE_WORLD_CENTER + (ls[0] as Vector3)
		_spawn_village_leafy_tree(wp, float(ls[1]), rng)

	# Purple & white flowering bushes along the entrance path and left houses (matching village.jpg)
	var flower_spots := [
		[Vector3(2.8, 0.0, 15.0), Color(0.58, 0.28, 0.72), 1.15],
		[Vector3(4.2, 0.0, 14.2), Color(0.64, 0.34, 0.78), 0.95],
		[Vector3(-3.8, 0.0, 11.8), Color(0.94, 0.93, 0.88), 1.0],
		[Vector3(-4.6, 0.0, 7.2), Color(0.92, 0.90, 0.84), 0.9],
		[Vector3(-5.2, 0.0, 1.2), Color(0.58, 0.28, 0.72), 0.85],
	]
	for fs in flower_spots:
		_spawn_flowering_bush(VILLAGE_WORLD_CENTER + (fs[0] as Vector3), fs[1] as Color, float(fs[2]), rng)

	# Extra villagers standing & chatting in the village
	var villager_spots := [
		[Vector3(2.8, 0.0, 3.8), -110.0, Color(0.68, 0.52, 0.36), "talk"],
		[Vector3(6.2, 0.0, -7.2), 35.0, Color(0.45, 0.56, 0.62), "idle"],
		[Vector3(-5.0, 0.0, 3.6), -75.0, Color(0.62, 0.44, 0.36), "idle"],
	]
	var farmer_path := VILLAGE_MODELS + "farmer.glb"
	if ResourceLoader.exists(farmer_path):
		var fpack := load(farmer_path) as PackedScene
		if fpack != null:
			for vinfo in villager_spots:
				var vnode := fpack.instantiate() as Node3D
				if vnode == null:
					continue
				var vp: Vector3 = VILLAGE_WORLD_CENTER + (vinfo[0] as Vector3)
				vnode.position = Vector3(vp.x, _ground_y(vp.x, vp.z), vp.z)
				vnode.rotation_degrees.y = float(vinfo[1])
				_tint_villager_shirt(vnode, vinfo[2] as Color)
				add_child(vnode)
				CombatFX.play_anim(vnode, str(vinfo[3]), true)

	# Village torches & campfires registered with NightFireManager for night illumination
	var night_fires: Variant = get_parent().get("_night_fires") if get_parent() != null else null
	var torch_spots := [
		Vector3(-4.2, 0.0, 16.8),
		Vector3(4.2, 0.0, 16.8),
		Vector3(-3.2, 0.0, 8.5),
		Vector3(2.6, 0.0, 2.5),
		Vector3(-2.5, 0.0, -5.5),
		Vector3(5.2, 0.0, -9.0),
	]
	for ti in range(torch_spots.size()):
		var tp: Vector3 = VILLAGE_WORLD_CENTER + (torch_spots[ti] as Vector3)
		_place_world_glb("res://assets/models/torch_post.glb", tp, 0.0, 1.05)
		if night_fires != null and night_fires.has_method("register_fire_source"):
			var gy := _ground_y(tp.x, tp.z)
			night_fires.register_fire_source("v_torch_%d" % ti, Vector3(tp.x, gy + 1.55, tp.z), gy, 6.0, 0.9, false)
	var fire_wp := VILLAGE_WORLD_CENTER + Vector3(2.2, 0.0, 6.2)
	_place_world_glb("res://assets/models/camp_fire.glb", fire_wp, 0.0, 1.1)
	if night_fires != null and night_fires.has_method("register_fire_source"):
		var fgy := _ground_y(fire_wp.x, fire_wp.z)
		night_fires.register_fire_source("v_campfire", Vector3(fire_wp.x, fgy + 0.4, fire_wp.z), fgy, 9.0, 1.35, false)

	for j in range(16):
		var bx := rng.randf_range(-15.0, 16.0)
		var bz := rng.randf_range(-19.0, 17.5)
		if absf(bx) < 3.5 and bz > 10.0:
			continue
		if absf(bx) < 2.2 and absf(bz) < 12.0:
			continue
		_place_world_glb("res://assets/models/deco_bush.glb", VILLAGE_WORLD_CENTER + Vector3(bx, 0.0, bz), rng.randf_range(0.0, TAU), rng.randf_range(0.8, 1.25))


var _village_tex_cache: Dictionary = {}


func _make_noise_texture(key: String, base_col: Color, contrast: float, freq: float, seed_val: int) -> ImageTexture:
	if _village_tex_cache.has(key):
		return _village_tex_cache[key] as ImageTexture
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var fn := FastNoiseLite.new()
	fn.seed = seed_val
	fn.frequency = freq
	for y in range(sz):
		for x in range(sz):
			var n := fn.get_noise_2d(float(x), float(y)) * contrast
			var c := Color(
				clampf(base_col.r + n, 0.0, 1.0),
				clampf(base_col.g + n, 0.0, 1.0),
				clampf(base_col.b + n * 0.9, 0.0, 1.0),
				1.0
			)
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	_village_tex_cache[key] = tex
	return tex


func _apply_village_textures(node: Node, model_path: String, model_name: String) -> void:
	if _mat_lib == null:
		var th: ArtThemeResource = ResourceLoader.load("res://config/medieval_art_theme.tres") as ArtThemeResource
		_mat_lib = MedievalMaterialLibrary.new(th)
	_mat_lib.reskin_node_tree(node, model_path)
	if model_name in ["village_elder", "farmer", "chicken"]:
		return
	_texture_village_recursive(node, model_name)


func _texture_village_recursive(node: Node, model_name: String) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in range(mi.mesh.get_surface_count()):
				var cur := mi.get_surface_override_material(si)
				if cur == null:
					cur = mi.mesh.surface_get_material(si)
				if cur is StandardMaterial3D:
					var sm := cur as StandardMaterial3D
					if sm.albedo_texture != null:
						continue
					var dup := sm.duplicate() as StandardMaterial3D
					var c := dup.albedo_color
					var key := "vtex_%s_%s" % [model_name, c.to_html(false)]
					dup.albedo_texture = _make_noise_texture(key, c, 0.09, 0.22, model_name.hash() + si)
					dup.albedo_color = Color.WHITE
					dup.roughness = maxf(0.84, dup.roughness)
					dup.uv1_triplanar = true
					dup.uv1_scale = Vector3(0.45, 0.45, 0.45)
					mi.set_surface_override_material(si, dup)
	for ch in node.get_children():
		_texture_village_recursive(ch, model_name)


func _make_leaf_cluster_texture() -> ImageTexture:
	if _village_tex_cache.has("leaf_cluster_rgba"):
		return _village_tex_cache["leaf_cluster_rgba"] as ImageTexture
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261232
	# Draw ~75 individual pointed/oval leaves forming a feathery botanical cluster
	for _i in range(75):
		var ang := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(0.0, 44.0)
		var cx := 64.0 + cos(ang) * dist
		var cy := 64.0 + sin(ang) * dist
		var la := ang + rng.randf_range(-0.55, 0.55)
		var rx := rng.randf_range(8.0, 14.5)
		var ry := rng.randf_range(4.2, 7.2)
		var ca := cos(la)
		var sa := sin(la)
		var shade := rng.randf_range(0.76, 1.12)
		var edge_col := Color(0.22 * shade, 0.31 * shade, 0.16 * shade, 1.0)
		var min_x := maxi(0, int(floor(cx - rx - 2)))
		var max_x := mini(sz - 1, int(ceil(cx + rx + 2)))
		var min_y := maxi(0, int(floor(cy - rx - 2)))
		var max_y := mini(sz - 1, int(ceil(cy + rx + 2)))
		for py in range(min_y, max_y + 1):
			for px in range(min_x, max_x + 1):
				var dx := float(px) - cx
				var dy := float(py) - cy
				var u := (dx * ca + dy * sa) / rx
				var v := (-dx * sa + dy * ca) / ry
				# Pointed leaf silhouette
				var pinch := 1.0 - 0.35 * absf(u)
				if u * u + (v / maxf(0.25, pinch)) * (v / maxf(0.25, pinch)) <= 1.0:
					var vein := 1.0 + (0.12 if absf(v) < 0.18 else 0.0)
					img.set_pixel(px, py, Color(clampf(edge_col.r * vein, 0.0, 1.0), clampf(edge_col.g * vein, 0.0, 1.0), clampf(edge_col.b * vein, 0.0, 1.0), 1.0))
	var tex := ImageTexture.create_from_image(img)
	_village_tex_cache["leaf_cluster_rgba"] = tex
	return tex


func _make_leaf_card_material(key: String, tint: Color) -> StandardMaterial3D:
	if _village_tex_cache.has(key):
		return _village_tex_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_leaf_cluster_texture()
	m.albedo_color = tint
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.36
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	m.roughness = 0.90
	m.metallic = 0.0
	_village_tex_cache[key] = m
	return m


func _add_leaf_card_cluster(parent: Node3D, center: Vector3, card_size: float, count: int, mat: StandardMaterial3D, rng: RandomNumberGenerator) -> void:
	var qm := QuadMesh.new()
	qm.size = Vector2(card_size, card_size)
	for _i in range(count):
		var mi := MeshInstance3D.new()
		mi.mesh = qm
		mi.position = center + Vector3(
			rng.randf_range(-card_size * 0.35, card_size * 0.35),
			rng.randf_range(-card_size * 0.22, card_size * 0.25),
			rng.randf_range(-card_size * 0.35, card_size * 0.35)
		)
		mi.rotation = Vector3(
			rng.randf_range(-0.95, 0.95),
			rng.randf_range(0.0, TAU),
			rng.randf_range(-0.75, 0.75)
		)
		mi.material_override = mat
		parent.add_child(mi)


func _build_realistic_ancient_tree() -> Node3D:
	var root := Node3D.new()
	root.name = "big_tree"
	var bark_mat := StandardMaterial3D.new()
	bark_mat.albedo_texture = _make_noise_texture("ancient_bark", Color(0.36, 0.24, 0.14), 0.11, 0.30, 701)
	bark_mat.roughness = 0.94
	bark_mat.uv1_triplanar = true
	bark_mat.uv1_scale = Vector3(0.7, 0.7, 0.7)

	# Curved gnarled trunk (2 segments like old-tree.jpeg)
	var trunk_low := MeshInstance3D.new()
	var tm1 := CylinderMesh.new()
	tm1.top_radius = 0.68
	tm1.bottom_radius = 1.18
	tm1.height = 2.6
	tm1.radial_segments = 10
	trunk_low.mesh = tm1
	trunk_low.position = Vector3(0.0, 1.25, 0.0)
	trunk_low.rotation = Vector3(0.04, 0.0, -0.06)
	trunk_low.material_override = bark_mat
	root.add_child(trunk_low)

	var trunk_up := MeshInstance3D.new()
	var tm2 := CylinderMesh.new()
	tm2.top_radius = 0.48
	tm2.bottom_radius = 0.70
	tm2.height = 2.2
	tm2.radial_segments = 9
	trunk_up.mesh = tm2
	trunk_up.position = Vector3(0.18, 3.3, -0.08)
	trunk_up.rotation = Vector3(-0.06, 0.0, 0.08)
	trunk_up.material_override = bark_mat
	root.add_child(trunk_up)

	# Spreading surface roots at base
	for i in range(6):
		var a := float(i) * TAU / 6.0 + 0.25
		var r_mi := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = 0.12
		rm.bottom_radius = 0.34
		rm.height = 2.2
		rm.radial_segments = 7
		r_mi.mesh = rm
		r_mi.position = Vector3(cos(a) * 1.25, 0.28, sin(a) * 1.25)
		r_mi.rotation = Vector3(0.0, -a, deg_to_rad(72.0))
		r_mi.material_override = bark_mat
		root.add_child(r_mi)

	# Visible spreading branches & sub-twigs reaching into the canopy (as in old-tree.jpeg)
	var branch_tips: Array[Vector3] = []
	for i in range(6):
		var a := float(i) * TAU / 6.0 + 0.35
		var b_len := 3.0 + (0.5 if i % 2 == 0 else 0.0)
		var b_mi := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.15
		bm.bottom_radius = 0.34
		bm.height = b_len
		bm.radial_segments = 7
		b_mi.mesh = bm
		b_mi.position = Vector3(0.12 + cos(a) * 1.25, 4.75, -0.05 + sin(a) * 1.25)
		b_mi.rotation = Vector3(0.0, -a, deg_to_rad(-52.0))
		b_mi.material_override = bark_mat
		root.add_child(b_mi)
		var tip := Vector3(0.12 + cos(a) * 2.75, 5.75 + (0.45 if i % 2 == 0 else -0.15), -0.05 + sin(a) * 2.75)
		branch_tips.append(tip)
		# Sub-branch fork
		var sub_a := a + 0.42
		var sb := MeshInstance3D.new()
		var sbm := CylinderMesh.new()
		sbm.top_radius = 0.07
		sbm.bottom_radius = 0.16
		sbm.height = 1.9
		sbm.radial_segments = 6
		sb.mesh = sbm
		sb.position = tip * 0.85 + Vector3(cos(sub_a) * 0.65, 0.45, sin(sub_a) * 0.65)
		sb.rotation = Vector3(0.0, -sub_a, deg_to_rad(-38.0))
		sb.material_override = bark_mat
		root.add_child(sb)
		branch_tips.append(tip + Vector3(cos(sub_a) * 1.15, 0.95, sin(sub_a) * 1.15))

	# Top crown hubs
	branch_tips.append(Vector3(0.0, 7.6, 0.0))
	branch_tips.append(Vector3(1.2, 7.2, 0.9))
	branch_tips.append(Vector3(-1.3, 7.1, -0.8))

	# Fine alpha-cutout leaf cards (airy, organic, individual leaves visible like old-tree.jpeg!)
	var trng := RandomNumberGenerator.new()
	trng.seed = 20261231
	var leaf_mats := [
		_make_leaf_card_material("anc_card_light", Color(1.02, 1.04, 0.88)),
		_make_leaf_card_material("anc_card_mid", Color(0.86, 0.90, 0.78)),
		_make_leaf_card_material("anc_card_dark", Color(0.68, 0.74, 0.62)),
	]
	for idx in range(branch_tips.size()):
		var hub: Vector3 = branch_tips[idx]
		var mat: StandardMaterial3D = leaf_mats[idx % leaf_mats.size()] as StandardMaterial3D
		_add_leaf_card_cluster(root, hub, 2.35, 8, mat, trng)
	return root


func _spawn_village_leafy_tree(wp: Vector3, scale_f: float, rng: RandomNumberGenerator) -> void:
	var root := Node3D.new()
	root.position = Vector3(wp.x, _ground_y(wp.x, wp.z), wp.z)
	root.rotation.y = rng.randf_range(0.0, TAU)
	root.scale = Vector3.ONE * scale_f
	var bark_mat := StandardMaterial3D.new()
	bark_mat.albedo_texture = _make_noise_texture("leafy_bark", Color(0.35, 0.25, 0.17), 0.08, 0.25, 712)
	bark_mat.roughness = 0.92
	var t_mi := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.14
	tm.bottom_radius = 0.26
	tm.height = 2.8
	tm.radial_segments = 7
	t_mi.mesh = tm
	t_mi.position.y = 1.35
	t_mi.material_override = bark_mat
	root.add_child(t_mi)

	var lmat := _make_leaf_card_material("leafy_card_mid", Color(0.92, 0.96, 0.82))
	var lmat_dark := _make_leaf_card_material("leafy_card_dark", Color(0.72, 0.78, 0.66))
	for bi in range(4):
		var a := float(bi) * TAU / 4.0 + 0.3
		var bm := CylinderMesh.new()
		bm.top_radius = 0.06
		bm.bottom_radius = 0.12
		bm.height = 1.5
		bm.radial_segments = 6
		var bmi := MeshInstance3D.new()
		bmi.mesh = bm
		bmi.position = Vector3(cos(a) * 0.55, 2.7, sin(a) * 0.55)
		bmi.rotation = Vector3(0.0, -a, deg_to_rad(-44.0))
		bmi.material_override = bark_mat
		root.add_child(bmi)
		_add_leaf_card_cluster(root, Vector3(cos(a) * 1.1, 3.25, sin(a) * 1.1), 1.85, 6, lmat if bi % 2 == 0 else lmat_dark, rng)
	_add_leaf_card_cluster(root, Vector3(0.0, 4.15, 0.0), 2.0, 7, lmat, rng)
	add_child(root)


func _spawn_flowering_bush(wp: Vector3, flower_col: Color, scale_f: float, rng: RandomNumberGenerator) -> void:
	var root := Node3D.new()
	root.position = Vector3(wp.x, _ground_y(wp.x, wp.z), wp.z)
	root.rotation.y = rng.randf_range(0.0, TAU)
	root.scale = Vector3.ONE * scale_f
	var bmat := _make_leaf_card_material("bush_leaf_card", Color(0.82, 0.88, 0.72))
	_add_leaf_card_cluster(root, Vector3(0.0, 0.55, 0.0), 1.15, 7, bmat, rng)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = flower_col
	fmat.roughness = 0.78
	for _j in range(12):
		var fm := SphereMesh.new()
		fm.radius = 0.13
		fm.height = 0.24
		fm.radial_segments = 5
		fm.rings = 3
		var fmi := MeshInstance3D.new()
		fmi.mesh = fm
		fmi.position = Vector3(rng.randf_range(-0.55, 0.55), rng.randf_range(0.40, 0.92), rng.randf_range(-0.55, 0.55))
		fmi.material_override = fmat
		root.add_child(fmi)
	add_child(root)


func _tint_villager_shirt(vnode: Node3D, col: Color) -> void:
	var body := vnode.find_child("body", true, false)
	if body == null:
		return
	for ch in body.get_children():
		if ch is MeshInstance3D:
			var mi := ch as MeshInstance3D
			var mat := StandardMaterial3D.new()
			mat.albedo_color = col
			mat.roughness = 0.88
			mi.material_override = mat
			break


func _update_chickens(delta: float) -> void:
	for c in _village_chickens:
		var node: Node3D = c["node"] as Node3D
		if not is_instance_valid(node):
			continue
		c["timer"] = float(c["timer"]) - delta
		if str(c["state"]) == "peck":
			if float(c["timer"]) <= 0.0:
				var home: Vector3 = c["home"] as Vector3
				var ang := randf_range(0.0, TAU)
				var dist := randf_range(1.2, 3.6)
				c["target"] = Vector3(home.x + cos(ang) * dist, 0.0, home.z + sin(ang) * dist)
				c["state"] = "walk"
				c["timer"] = randf_range(1.8, 3.2)
		else:
			var wp := node.global_position
			var tgt: Vector3 = c["target"] as Vector3
			var to_t := Vector2(tgt.x - wp.x, tgt.z - wp.z)
			if to_t.length() <= 0.25 or float(c["timer"]) <= 0.0:
				c["state"] = "peck"
				c["timer"] = randf_range(1.5, 3.5)
				CombatFX.play_anim(node, "peck", true)
				continue
			var dir := to_t.normalized()
			var nx := wp.x + dir.x * 1.35 * delta
			var nz := wp.z + dir.y * 1.35 * delta
			var wy := _ground_y(nx, nz) - VILLAGE_WORLD_CENTER.y
			node.position = Vector3(nx - VILLAGE_WORLD_CENTER.x, wy, nz - VILLAGE_WORLD_CENTER.z)
			node.rotation.y = atan2(-dir.x, -dir.y)


func _add_village_collision(inst: Node3D, model_name: String) -> void:
	if model_name in ["path_tile", "vegetable_patch", "chicken", "village_elder", "elder_seat", "lantern_post", "firewood_pile", "weapon_crate", "cart", "net_rack"]:
		return
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	if model_name in ["house_a", "house_b", "house_small", "storehouse"]:
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(5.6, 2.8, 4.2) if model_name == "storehouse" else (Vector3(5.2, 2.6, 3.8) if model_name == "house_b" else (Vector3(4.4, 2.6, 3.6) if model_name == "house_a" else Vector3(3.4, 2.4, 3.0)))
		col.shape = box
		col.position = Vector3(0.0, box.size.y * 0.5, 0.0)
		sb.add_child(col)
	elif model_name in ["well", "big_tree", "hay_stack", "water_jar"]:
		var col := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 1.05 if model_name == "big_tree" else (0.95 if model_name in ["well", "hay_stack"] else 0.55)
		cyl.height = 2.6
		col.shape = cyl
		col.position = Vector3(0.0, 1.3, 0.0)
		sb.add_child(col)
	elif model_name == "village_gate":
		for sx in [-2.8, 2.8]:
			var col := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = 0.4
			cyl.height = 3.2
			col.shape = cyl
			col.position = Vector3(sx, 1.6, 0.0)
			sb.add_child(col)
	elif model_name == "fence_bamboo":
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.0, 1.2, 0.28)
		col.shape = box
		col.position = Vector3(0.0, 0.6, 0.0)
		sb.add_child(col)
	else:
		sb.queue_free()
		return
	inst.add_child(sb)


func _build_farmer() -> void:
	var path := VILLAGE_MODELS + "farmer.glb"
	if not ResourceLoader.exists(path):
		return
	var packed := load(path) as PackedScene
	if packed == null:
		return
	_farmer_node = packed.instantiate() as Node3D
	if _farmer_node == null:
		return
	_farmer_node.name = "SwampFarmer"
	add_child(_farmer_node)

	# Wooden chair for the farmer on the riverbank
	var chair_path := VILLAGE_MODELS + "elder_seat.glb"
	if ResourceLoader.exists(chair_path):
		var cpack := load(chair_path) as PackedScene
		if cpack != null:
			var chair := cpack.instantiate() as Node3D
			if chair != null:
				chair.name = "SwampFarmerChair"
				chair.position = Vector3(FARMER_FISH_POS.x, _ground_y(FARMER_FISH_POS.x, FARMER_FISH_POS.z), FARMER_FISH_POS.z)
				chair.rotation.y = 0.0
				_apply_village_textures(chair, chair_path, "elder_seat")
				add_child(chair)

	# Fishing rod attached to arm_r (visible only while sitting & fishing)
	var arm_r := _farmer_node.find_child("arm_r", true, false) as Node3D
	if arm_r != null:
		_farmer_rod = Node3D.new()
		_farmer_rod.name = "FishingRod"
		_farmer_rod.position = Vector3(0.0, -0.52, 0.0)
		var pole_mi := MeshInstance3D.new()
		var pole_mesh := CylinderMesh.new()
		pole_mesh.top_radius = 0.02
		pole_mesh.bottom_radius = 0.035
		pole_mesh.height = 2.2
		pole_mi.mesh = pole_mesh
		pole_mi.position = Vector3(0.0, 0.35, -0.95)
		pole_mi.rotation_degrees.x = -68.0
		var pole_mat := StandardMaterial3D.new()
		pole_mat.albedo_color = Color(0.42, 0.28, 0.14)
		pole_mi.material_override = pole_mat
		_farmer_rod.add_child(pole_mi)

		var line_mi := MeshInstance3D.new()
		var line_mesh := CylinderMesh.new()
		line_mesh.top_radius = 0.008
		line_mesh.bottom_radius = 0.008
		line_mesh.height = 1.6
		line_mi.mesh = line_mesh
		line_mi.position = Vector3(0.0, -0.05, -1.96)
		var line_mat := StandardMaterial3D.new()
		line_mat.albedo_color = Color(0.85, 0.85, 0.82)
		line_mi.material_override = line_mat
		_farmer_rod.add_child(line_mi)
		arm_r.add_child(_farmer_rod)

	_farmer_bubble_lbl = Label3D.new()
	_farmer_bubble_lbl.position = Vector3(0.0, 2.35, 0.0)
	_farmer_bubble_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_farmer_bubble_lbl.font_size = 24
	_farmer_bubble_lbl.outline_size = 6
	_farmer_bubble_lbl.modulate = Color(1.0, 0.96, 0.82)
	_farmer_bubble_lbl.visible = false
	_farmer_node.add_child(_farmer_bubble_lbl)

	_pose_farmer_fishing(true)


func _pose_farmer_fishing(enable: bool) -> void:
	if _farmer_node == null:
		return
	var ap := _farmer_node.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if enable:
		if ap != null and ap.is_playing():
			ap.stop()
		_farmer_node.position = Vector3(FARMER_FISH_POS.x, _ground_y(FARMER_FISH_POS.x, FARMER_FISH_POS.z) - 0.14, FARMER_FISH_POS.z)
		_farmer_node.rotation.y = 0.0
		for bone_rot in [
			["leg_l", Vector3(82.0, 0.0, 0.0)],
			["leg_r", Vector3(82.0, 0.0, 0.0)],
			["body", Vector3(8.0, 0.0, 0.0)],
			["arm_l", Vector3(32.0, 0.0, 0.0)],
			["arm_r", Vector3(58.0, 0.0, 0.0)],
		]:
			var bn := _farmer_node.find_child(str(bone_rot[0]), true, false) as Node3D
			if bn != null:
				bn.rotation_degrees = bone_rot[1] as Vector3
		if _farmer_rod != null:
			_farmer_rod.visible = true
	else:
		for bname in ["leg_l", "leg_r", "body", "arm_l", "arm_r"]:
			var bn := _farmer_node.find_child(bname, true, false) as Node3D
			if bn != null:
				bn.rotation_degrees = Vector3.ZERO
		if _farmer_rod != null:
			_farmer_rod.visible = false
		_farmer_node.position.y = _walkable_y(_farmer_node.position.x, _farmer_node.position.z)


func _walkable_y(x: float, z: float) -> float:
	if _tgen != null:
		return _tgen.walkable_height_at(x, z)
	return 0.0


func is_dialogue_open() -> bool:
	return _dialogue_panel != null and _dialogue_panel.visible


func _build_farmer_prompt(p_hud: Control) -> void:
	if p_hud == null:
		return
	_farmer_prompt_btn = Button.new()
	_farmer_prompt_btn.name = "SwampFarmerPrompt"
	_farmer_prompt_btn.text = "🎣 Hỏi người nông dân [E]"
	_farmer_prompt_btn.visible = false
	_farmer_prompt_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_farmer_prompt_btn.offset_left = -135.0
	_farmer_prompt_btn.offset_right = 135.0
	_farmer_prompt_btn.offset_top = -145.0
	_farmer_prompt_btn.offset_bottom = -105.0
	_farmer_prompt_btn.pressed.connect(_on_farmer_prompt_pressed)
	p_hud.add_child(_farmer_prompt_btn)

	_elder_prompt_btn = Button.new()
	_elder_prompt_btn.name = "SwampElderPrompt"
	_elder_prompt_btn.text = "👴 Hỏi Lão làng [E]"
	_elder_prompt_btn.visible = false
	_elder_prompt_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_elder_prompt_btn.offset_left = -125.0
	_elder_prompt_btn.offset_right = 125.0
	_elder_prompt_btn.offset_top = -145.0
	_elder_prompt_btn.offset_bottom = -105.0
	_elder_prompt_btn.pressed.connect(_on_elder_prompt_pressed)
	p_hud.add_child(_elder_prompt_btn)

	_dialogue_panel = DialoguePanel.new()
	_dialogue_panel.quest_accepted.connect(_on_quest_accepted)
	_dialogue_panel.quest_declined.connect(_on_quest_declined)
	p_hud.add_child(_dialogue_panel)

	_fang_notice_lbl = PanelContainer.new()
	_fang_notice_lbl.name = "FangWeaponNotice"
	_fang_notice_lbl.visible = false
	_fang_notice_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_fang_notice_lbl.offset_left = -290.0
	_fang_notice_lbl.offset_right = 290.0
	_fang_notice_lbl.offset_top = 86.0
	_fang_notice_lbl.offset_bottom = 142.0
	_fang_notice_lbl.add_theme_stylebox_override("panel", UITheme.make_modal_style(Color(0.08, 0.14, 0.09, 0.96), Color(0.92, 0.78, 0.34, 0.96), 14, 10))
	var nl := Label.new()
	nl.text = "🗡️ Bạn đã sở hữu Nanh Phá Giáp: đòn đánh vào đầu cá sấu gây 70% sát thương thay vì 20%."
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nl.add_theme_font_size_override("font_size", 14)
	nl.add_theme_color_override("font_color", Color(0.98, 0.92, 0.62))
	_fang_notice_lbl.add_child(nl)
	p_hud.add_child(_fang_notice_lbl)


func _on_farmer_prompt_pressed() -> void:
	if _farmer_state != FarmerGuideState.FISHING or is_dialogue_open():
		return
	if _dialogue_panel != null:
		_dialogue_panel.open_custom(
			"farmer",
			"🎣 Người Nông Dân",
			VILLAGE_MODELS + "farmer.glb",
			["Bạn muốn giải cứu ông thợ rèn trong đầm cá sấu sao? Tôi biết một người có kinh nghiệm. Hãy đi theo tôi."],
			"🚶 Đi theo người nông dân",
			"Để sau"
		)


func _start_farmer_guiding() -> void:
	if _farmer_state != FarmerGuideState.FISHING:
		return
	if not story_state.start_guiding():
		return
	_pose_farmer_fishing(false)
	_farmer_state = FarmerGuideState.GUIDING
	_farmer_wp_idx = 0
	_farmer_wait_timer = 0.0
	CombatFX.play_anim(_farmer_node, "walk", true)


func _on_elder_prompt_pressed() -> void:
	if story_state.state != SwampStoryState.State.DECLINED:
		return
	story_state.arrive_at_elder()
	if _dialogue_panel != null:
		_dialogue_panel.open(true)


func _on_quest_accepted() -> void:
	if _dialogue_panel != null and _dialogue_panel.current_mode() == "farmer":
		_start_farmer_guiding()
		return
	story_state.accept_quest()
	if _weapon_crate_node != null:
		CombatFX.play_anim(_weapon_crate_node, "open", true)
	equip_all_fang_weapons()
	_spawn_fang_summon_fx()
	if _fang_notice_lbl != null:
		_fang_notice_lbl.visible = true
		_fang_notice_timer = 6.0


func _spawn_fang_summon_fx() -> void:
	if _general == null:
		return
	var targets: Array[Node3D] = [_general]
	for s in _soldiers_ref:
		if is_instance_valid(s) and s.visible and not s.unit_state.is_down():
			targets.append(s)
	for t in targets:
		var fx := Node3D.new()
		fx.position = t.global_position + Vector3(0.0, 0.15, 0.0)
		add_child(fx)
		var ring := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = 0.85
		rm.bottom_radius = 0.85
		rm.height = 0.06
		ring.mesh = rm
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(0.70, 0.92, 1.0, 0.78)
		rmat.emission_enabled = true
		rmat.emission = Color(0.55, 0.88, 1.0)
		rmat.emission_energy_multiplier = 2.4
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring.material_override = rmat
		fx.add_child(ring)

		var p := CPUParticles3D.new()
		p.amount = 18
		p.lifetime = 1.1
		p.one_shot = true
		p.explosiveness = 0.9
		p.direction = Vector3(0, 1, 0)
		p.spread = 28.0
		p.initial_velocity_min = 2.2
		p.initial_velocity_max = 4.2
		p.gravity = Vector3.ZERO
		var pm := BoxMesh.new()
		pm.size = Vector3(0.11, 0.22, 0.11)
		p.mesh = pm
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(0.78, 0.95, 1.0)
		pmat.emission_enabled = true
		pmat.emission = Color(0.60, 0.90, 1.0)
		pmat.emission_energy_multiplier = 2.5
		p.material_override = pmat
		p.emitting = true
		fx.add_child(p)

		var tw := create_tween()
		tw.tween_property(ring, "scale", Vector3(2.2, 1.0, 2.2), 0.75)
		tw.parallel().tween_property(rmat, "albedo_color:a", 0.0, 0.75)
		tw.tween_interval(0.5)
		tw.tween_callback(fx.queue_free)


func _on_quest_declined() -> void:
	if _dialogue_panel != null and _dialogue_panel.current_mode() == "farmer":
		return
	story_state.decline_quest()


func equip_all_fang_weapons() -> void:
	if _general != null:
		equip_fang_weapon_on_unit(_general)
	for s in _soldiers_ref:
		if is_instance_valid(s):
			equip_fang_weapon_on_unit(s)


func equip_fang_weapon_on_unit(unit: Node3D) -> void:
	if unit == null or unit.find_child("FangWeaponMesh", true, false) != null:
		return
	var arm_r := unit.find_child("arm_r", true, false) as Node3D
	if arm_r == null:
		return
	var w_name := "fang_spear.glb"
	if unit is Soldier and (unit as Soldier).unit_state != null:
		var ut := (unit as Soldier).unit_state.type
		if ut == CombatRules.UnitType.CAVALRY:
			w_name = "fang_lance.glb"
		elif ut == CombatRules.UnitType.ARCHER:
			w_name = "fang_arrow.glb"
	var path := VILLAGE_MODELS + w_name
	if not ResourceLoader.exists(path):
		return
	var packed := load(path) as PackedScene
	if packed == null:
		return
	var w_inst := packed.instantiate() as Node3D
	if w_inst == null:
		return
	w_inst.name = "FangWeaponMesh"
	w_inst.position = Vector3(0.0, -0.45, -0.18)
	_apply_fang_glow(w_inst)
	var aura := CPUParticles3D.new()
	aura.name = "FangAuraSmoke"
	aura.position = Vector3(0.0, 0.0, -0.65)
	aura.amount = 10
	aura.lifetime = 0.9
	aura.direction = Vector3(0, 1, 0)
	aura.spread = 35.0
	aura.initial_velocity_min = 0.35
	aura.initial_velocity_max = 0.75
	aura.gravity = Vector3.ZERO
	var sm := SphereMesh.new()
	sm.radius = 0.075
	sm.height = 0.15
	sm.radial_segments = 5
	sm.rings = 3
	aura.mesh = sm
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.75, 0.94, 1.0, 0.55)
	smat.emission_enabled = true
	smat.emission = Color(0.55, 0.88, 1.0)
	smat.emission_energy_multiplier = 1.8
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aura.material_override = smat
	aura.emitting = true
	w_inst.add_child(aura)
	arm_r.add_child(w_inst)


func _apply_fang_glow(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in range(mi.mesh.get_surface_count()):
				var cur := mi.get_surface_override_material(si)
				if cur == null:
					cur = mi.mesh.surface_get_material(si)
				if cur is StandardMaterial3D:
					var dup := (cur as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.emission_enabled = true
					dup.emission = Color(0.55, 0.86, 1.0)
					dup.emission_energy_multiplier = 1.45
					mi.set_surface_override_material(si, dup)
	for ch in node.get_children():
		_apply_fang_glow(ch)


func _show_farmer_bubble(msg: String, duration: float) -> void:
	if _farmer_bubble_lbl == null:
		return
	_farmer_bubble_lbl.text = msg
	_farmer_bubble_lbl.visible = true
	_farmer_bubble_timer = duration


func _update_farmer(delta: float) -> void:
	if _farmer_node == null or _general == null:
		return
	if _farmer_bubble_timer > 0.0:
		_farmer_bubble_timer -= delta
		if _farmer_bubble_timer <= 0.0 and _farmer_bubble_lbl != null:
			_farmer_bubble_lbl.visible = false

	var e_down := Input.is_key_pressed(KEY_E) and get_viewport().gui_get_focus_owner() == null
	var e_just := e_down and not _prev_e_down
	_prev_e_down = e_down

	var gpos := _general.global_position
	var fpos := _farmer_node.global_position
	var dist_to_gen := Vector2(gpos.x - fpos.x, gpos.z - fpos.z).length()
	var dist_to_elder := INF
	if _elder_node != null:
		dist_to_elder = Vector2(gpos.x - _elder_node.global_position.x, gpos.z - _elder_node.global_position.z).length()

	if _farmer_prompt_btn != null:
		_farmer_prompt_btn.visible = (_farmer_state == FarmerGuideState.FISHING and story_state.can_ask_farmer(dist_to_gen) and not is_dialogue_open())
	if _elder_prompt_btn != null:
		_elder_prompt_btn.visible = (story_state.can_ask_elder_again(dist_to_elder) and not is_dialogue_open())

	if story_state.can_ask_elder_again(dist_to_elder) and e_just and not is_dialogue_open():
		_on_elder_prompt_pressed()
		return

	if _farmer_state == FarmerGuideState.FISHING:
		if story_state.can_ask_farmer(dist_to_gen) and e_just and not is_dialogue_open():
			_on_farmer_prompt_pressed()
		return

	var waypoints := [
		Vector3(167.5, 0.0, -34.2),
		Vector3(170.0, 0.0, -34.5),
		Vector3(170.0, 0.0, -41.1),
		Vector3(170.0, 0.0, -48.5),
		Vector3(174.5, 0.0, -57.5),
		Vector3(180.0, 0.0, -68.0),
		Vector3(177.2, 0.0, -67.5),
	]

	if _farmer_state == FarmerGuideState.GUIDING:
		var act := story_state.step_guiding(delta, dist_to_gen)
		if act == "wait":
			_farmer_state = FarmerGuideState.WAITING
			_farmer_wait_timer = 0.0
			CombatFX.play_anim(_farmer_node, "wave", true)
			_show_farmer_bubble("Lối này!", 2.5)
			return
		var wp: Vector3 = waypoints[mini(_farmer_wp_idx, waypoints.size() - 1)]
		var to_wp := Vector2(wp.x - fpos.x, wp.z - fpos.z)
		if to_wp.length() <= 0.45:
			_farmer_wp_idx += 1
			if _farmer_wp_idx >= waypoints.size():
				_farmer_state = FarmerGuideState.ARRIVED
				CombatFX.play_anim(_farmer_node, "talk", true)
				if _elder_node != null:
					var to_e := Vector2(_elder_node.global_position.x - fpos.x, _elder_node.global_position.z - fpos.z)
					if to_e.length() > 0.05:
						_farmer_node.rotation.y = atan2(-to_e.x, -to_e.y)
				_show_farmer_bubble("Thưa cụ, những người này muốn vào cứu ông thợ rèn ạ.", 3.5)
				story_state.arrive_at_elder()
				if _dialogue_panel != null:
					_dialogue_panel.open(false)
			return
		var dir := to_wp.normalized()
		var nx := fpos.x + dir.x * 4.0 * delta
		var nz := fpos.z + dir.y * 4.0 * delta
		_farmer_node.position = Vector3(nx, _walkable_y(nx, nz), nz)
		_farmer_node.rotation.y = atan2(-dir.x, -dir.y)
		CombatFX.play_anim(_farmer_node, "walk", false)
	elif _farmer_state == FarmerGuideState.WAITING:
		var to_g := Vector2(gpos.x - fpos.x, gpos.z - fpos.z)
		if to_g.length() > 0.05:
			_farmer_node.rotation.y = atan2(-to_g.x, -to_g.y)
		var act := story_state.step_guiding(delta, dist_to_gen)
		if act == "walk":
			_farmer_state = FarmerGuideState.GUIDING
			CombatFX.play_anim(_farmer_node, "walk", true)
			return
		if act == "return_home":
			_farmer_state = FarmerGuideState.RETURNING
			CombatFX.play_anim(_farmer_node, "walk", true)
	elif _farmer_state == FarmerGuideState.RETURNING:
		var target := FARMER_FISH_POS
		var to_home := Vector2(target.x - fpos.x, target.z - fpos.z)
		if to_home.length() <= 0.5:
			_farmer_state = FarmerGuideState.FISHING
			_pose_farmer_fishing(true)
			return
		var dir := to_home.normalized()
		var nx := fpos.x + dir.x * 4.0 * delta
		var nz := fpos.z + dir.y * 4.0 * delta
		_farmer_node.position = Vector3(nx, _walkable_y(nx, nz), nz)
		_farmer_node.rotation.y = atan2(-dir.x, -dir.y)
		CombatFX.play_anim(_farmer_node, "walk", false)
	elif _farmer_state == FarmerGuideState.ARRIVED:
		if _farmer_bubble_timer <= 0.0:
			CombatFX.play_anim(_farmer_node, "idle", false)
