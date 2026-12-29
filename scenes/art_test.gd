extends Node3D


class PlateauTerrainGen extends TerrainGen:
	var _rim_noise: FastNoiseLite

	func _init(cfg: Dictionary = {}, seed_val: int = 20261229) -> void:
		super._init(cfg, seed_val)
		_rim_noise = FastNoiseLite.new()
		_rim_noise.seed = seed_val + 99
		_rim_noise.frequency = 0.028

	func height_at(x: float, z: float) -> float:
		var warp := _rim_noise.get_noise_2d(x, z) * 6.5
		# Castle plateau centered at (12, -10), radius ~40m, height +10.0m
		var p_center := Vector2(12.0, -10.0)
		var dp := Vector2(x, z).distance_to(p_center) + warp * 0.65
		var plateau_t := smoothstep(46.0, 35.0, dp)

		# Single sloped ramp road climbing from (-48, 38) at Y=0 up to gate at (-14, 12) at Y=10
		var ramp_a := Vector2(-48.0, 38.0)
		var ramp_b := Vector2(-13.0, 11.0)
		var ab := ramp_b - ramp_a
		var ab_len2 := maxf(1.0, ab.length_squared())
		var proj := clampf((Vector2(x, z) - ramp_a).dot(ab) / ab_len2, 0.0, 1.0)
		var closest := ramp_a + ab * proj
		var d_ramp := Vector2(x, z).distance_to(closest)
		var ramp_mask := smoothstep(10.5, 4.2, d_ramp)

		var base_valley := maxf(0.0, _noise.get_noise_2d(x * 0.8, z * 0.8) * 1.8)
		var h := lerpf(base_valley, 10.0, plateau_t)
		if ramp_mask > 0.001:
			var ramp_h := lerpf(base_valley, 10.0, smoothstep(0.0, 1.0, proj))
			h = lerpf(h, ramp_h, ramp_mask)

		# Organic curved valley lake below cliff at (-38, -22)
		var lake_c := Vector2(-38.0, -22.0)
		var dl := Vector2(x, z).distance_to(lake_c) + _rim_noise.get_noise_2d(x * 1.7 + 40.0, z * 1.7) * 4.4
		if dl < 22.0:
			var depth_t := 1.0 - dl / 22.0
			h = minf(h, -0.35 - 2.4 * depth_t)

		# Small upper tarn pond at (44, 34)
		var pond_c := Vector2(44.0, 34.0)
		var dp2 := Vector2(x, z).distance_to(pond_c) + warp * 0.35
		if dp2 < 11.5:
			h = minf(h, -0.35 - 1.6 * (1.0 - dp2 / 11.5))

		return h


var art_theme: ArtThemeResource = null
var _tgen: PlateauTerrainGen = null
var _tview: TerrainView = null
var _atmo: AtmosphereController = null
var _mat_lib: MedievalMaterialLibrary = null
var _fires: NightFireManager = null
var _day_night: DayNight = DayNight.new()
var _sky_mat: ProceduralSkyMaterial = null
var _world_env: WorldEnvironment = null

@onready var _sun: DirectionalLight3D = get_node_or_null("DirectionalLight3D")
@onready var _general: General = get_node_or_null("General")


func _ready() -> void:
	if ResourceLoader.exists("res://config/medieval_art_theme.tres"):
		art_theme = ResourceLoader.load("res://config/medieval_art_theme.tres") as ArtThemeResource
	if art_theme == null:
		art_theme = ArtThemeResource.new()
	_mat_lib = MedievalMaterialLibrary.new(art_theme)

	var cfg := {
		"seed": 20261229,
		"lakes": [
			{"center": [-38, -22], "radius": 21, "depth": 2.4},
			{"center": [44, 34], "radius": 11, "depth": 1.6},
		],
		"paths": [
			[[-52, 42], [-14, 12], [2, 0], [16, -12]],
			[[-14, 12], [6, 14], [22, 8]],
		],
	}
	_tgen = PlateauTerrainGen.new(cfg, 20261229)
	_tgen.refresh_cache_rect(-144.0, 144.0, -144.0, 144.0)
	_tgen._cache_ready = true

	# Atmosphere
	_world_env = WorldEnvironment.new()
	_world_env.name = "WorldEnvironment"
	var env := Environment.new()
	var sky := Sky.new()
	_sky_mat = ProceduralSkyMaterial.new()
	sky.sky_material = _sky_mat
	env.sky = sky
	_world_env.environment = env
	add_child(_world_env)

	_atmo = AtmosphereController.new()
	add_child(_atmo)
	_atmo.setup(art_theme, _sun, _world_env, _sky_mat)
	if _sun != null:
		_sun.directional_shadow_max_distance = art_theme.shadow_max_dist_high
	_day_night.t = 0.36
	_atmo.apply_cycle(_day_night.t, true, true)

	# Smooth Terrain & Splatmap
	_tview = TerrainView.new()
	_tview.apply_art_theme(art_theme)
	add_child(_tview)
	_tview.build(_tgen, -140, 140, -140, 140, 2)

	if _general != null:
		_general.terrain_ref = _tgen
		_general.apply_art_theme(art_theme)
		_general.position = Vector3(-6.0, _tgen.walkable_height_at(-6.0, 4.0) + 0.2, 4.0)
		var gm := _spawn_model("res://assets/models/general.glb", Vector3.ZERO, 0.0, 1.0, false)
		if gm != null:
			gm.reparent(_general, false)

	_fires = NightFireManager.new()
	add_child(_fires)
	_fires.setup(art_theme)

	_populate_plateau_castle_and_cliffs(cfg)


func _populate_plateau_castle_and_cliffs(cfg: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261229

	# 1. Stratified cliff modules auto-fitted along steep plateau slopes (leaving ramp open!)
	var cliff_paths := [
		"res://assets/models/cliff_layered_v1.glb",
		"res://assets/models/cliff_layered_v2.glb",
		"res://assets/models/cliff_layered_v3.glb",
		"res://assets/models/cliff_layered_v4.glb",
	]
	var ramp_a := Vector2(-48.0, 38.0)
	var ramp_b := Vector2(-13.0, 11.0)
	for gz in range(-64, 46, 6):
		for gx in range(-44, 68, 6):
			var wx := float(gx) + rng.randf_range(-1.4, 1.4)
			var wz := float(gz) + rng.randf_range(-1.4, 1.4)
			if Vector2(wx, wz).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(wx, wz), ramp_a, ramp_b)) < 9.5:
				continue
			var h := _tgen.cached_height_at(wx, wz)
			var sl := _tgen.slope_deg_at(wx, wz)
			if sl > 28.0 and h > 1.2 and h < 9.2:
				var nrm := _tview._sample_smooth_normal(_tgen, wx, wz)
				var yaw := rad_to_deg(atan2(nrm.x, nrm.z)) + rng.randf_range(-14.0, 14.0)
				var cm := _spawn_model(cliff_paths[rng.randi() % cliff_paths.size()], Vector3(wx, 0.0, wz), yaw, 1.0, true)
				if cm != null:
					cm.scale = Vector3(rng.randf_range(0.85, 1.25), rng.randf_range(1.05, 1.22), rng.randf_range(0.85, 1.20))

	# 2. Outer Wooden Gatehouse (with 2 watchtowers) at top of ramp & curving wooden palisade
	var gate_pos := Vector3(-13.0, _tgen.cached_height_at(-13.0, 11.0), 11.0)
	_spawn_model("res://assets/models/gate_wood.glb", gate_pos, -38.0, 1.05, true)
	_fires.register_fire_source("gate_l", gate_pos + Vector3(-1.8, 2.2, 1.2), gate_pos.y, 6.5, 0.95)
	_fires.register_fire_source("gate_r", gate_pos + Vector3(1.5, 2.2, -1.0), gate_pos.y, 6.5, 0.95)

	# Continuous wooden palisade flanking the gatehouse along plateau rim (0.5m tight spacing)
	var pal_segments := [
		[Vector2(-15.5, 9.0), Vector2(-24.0, 1.0)],
		[Vector2(-24.0, 1.0), Vector2(-25.0, -14.0)],
		[Vector2(-10.2, 13.2), Vector2(2.0, 21.0)],
		[Vector2(2.0, 21.0), Vector2(22.0, 19.5)],
	]
	for seg in pal_segments:
		var pa: Vector2 = seg[0]
		var pb: Vector2 = seg[1]
		var s_len := pa.distance_to(pb)
		var steps := maxi(1, int(round(s_len / 0.50)))
		var dir_v := (pb - pa).normalized()
		var yaw := rad_to_deg(atan2(-dir_v.y, dir_v.x))
		for si in range(steps + 1):
			var pt := pa.lerp(pb, float(si) / float(steps))
			_spawn_model("res://assets/models/wall_wood_post.glb", Vector3(pt.x, _tgen.cached_height_at(pt.x, pt.y), pt.y), yaw, rng.randf_range(0.95, 1.07), true)

	# 3. Inner Stone Keep & Medieval Buildings on Plateau
	for bx in range(4, 34, 2):
		for bz in [-26, -4]:
			if bx == 16 and bz == -4:
				_spawn_model("res://assets/models/gate_stone.glb", Vector3(float(bx), _tgen.cached_height_at(float(bx), float(bz)), float(bz)), 0.0, 1.0, true)
			else:
				_spawn_model("res://assets/models/wall_lv3_segment.glb", Vector3(float(bx), _tgen.cached_height_at(float(bx), float(bz)), float(bz)), 90.0, 1.0, true)
	for bz in range(-24, -4, 2):
		for bx in [4, 32]:
			_spawn_model("res://assets/models/wall_lv3_segment.glb", Vector3(float(bx), _tgen.cached_height_at(float(bx), float(bz)), float(bz)), 0.0, 1.0, true)
	for corner in [Vector2(4, -26), Vector2(32, -26), Vector2(4, -4), Vector2(32, -4)]:
		_spawn_model("res://assets/models/watchtower_lv3.glb", Vector3(corner.x, _tgen.cached_height_at(corner.x, corner.y), corner.y), 0.0, 0.9, true)

	_spawn_model("res://assets/models/town_hall_lv2.glb", Vector3(18.0, 10.0, -16.0), 0.0, 1.0, true)
	_spawn_model("res://assets/models/house_small.glb", Vector3(-3.0, 10.0, 2.0), 25.0, 1.25, true)
	_spawn_model("res://assets/models/sawmill.glb", Vector3(5.0, 10.0, 9.0), -15.0, 1.0, true)
	_spawn_model("res://assets/models/forge.glb", Vector3(15.0, 10.0, 10.0), 10.0, 1.0, true)
	_spawn_model("res://assets/models/house_small.glb", Vector3(-7.0, 10.0, -8.0), 75.0, 1.15, true)
	_spawn_model("res://assets/models/camp_fire.glb", Vector3(1.0, 10.0, 5.0), 0.0, 1.1, true)
	_fires.register_fire_source("courtyard_fire", Vector3(1.0, 10.35, 5.0), 10.0, 7.5, 1.25)

	# 4. Dense Multi-variant Pine Forest behind castle & valley fringes + Reeds around Lake
	var pines := [
		"res://assets/models/tree_pine_v1.glb",
		"res://assets/models/tree_pine_v2.glb",
		"res://assets/models/tree_pine_v3.glb",
	]
	for _i in range(115):
		var wx := rng.randf_range(-10.0, 75.0)
		var wz := rng.randf_range(-78.0, 18.0)
		if wx > -16.0 and wx < 36.0 and wz > -30.0 and wz < 18.0:
			continue
		if _tgen.slope_deg_at(wx, wz) > 26.0 or _tgen.cached_height_at(wx, wz) < -0.1:
			continue
		_spawn_model(pines[rng.randi() % 3], Vector3(wx, _tgen.cached_height_at(wx, wz), wz), rng.randf_range(0.0, 360.0), rng.randf_range(0.82, 1.36), true)

	for _k in range(110):
		var ang := rng.randf_range(0.0, TAU)
		var r := 20.5 + rng.randf_range(-2.2, 1.6)
		var wx := -38.0 + cos(ang) * r
		var wz := -22.0 + sin(ang) * r
		var wy := _tgen.cached_height_at(wx, wz)
		if wy >= -0.90 and wy <= 0.20:
			_spawn_model("res://assets/models/reeds.glb", Vector3(wx, wy, wz), rng.randf_range(0.0, 360.0), rng.randf_range(0.9, 1.45), false)

	# Dense lush shoreline grass & wild bushes wrapping the valley lake bank
	for _k in range(145):
		var ang := rng.randf_range(0.0, TAU)
		var r := 21.0 + rng.randf_range(0.5, 5.2)
		var wx := -38.0 + cos(ang) * r
		var wz := -22.0 + sin(ang) * r
		var wy := _tgen.cached_height_at(wx, wz)
		if wy >= -0.45 and wy <= 1.8 and _tgen.slope_deg_at(wx, wz) < 26.0:
			var is_bush := rng.randf() < 0.18
			var mp := "res://assets/models/deco_bush.glb" if is_bush else "res://assets/models/deco_grass.glb"
			_spawn_model(mp, Vector3(wx, wy, wz), rng.randf_range(0.0, 360.0), rng.randf_range(0.85, 1.38), false)

	# Natural meadow grass & wild bush clumps on plateau & ramp shoulders (like refs/cong_go.png)
	for _cl in range(28):
		var cx := rng.randf_range(-52.0, 36.0)
		var cz := rng.randf_range(-24.0, 42.0)
		if Vector2(cx, cz).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(cx, cz), ramp_a, ramp_b)) < 3.2:
			continue
		if Vector2(cx, cz - 4.0).length() < 6.5:
			continue
		if _tgen.cached_surface_at(cx, cz) == TerrainGen.Surface.WATER or _tgen.slope_deg_at(cx, cz) > 26.0:
			continue
		if rng.randf() < 0.65:
			_spawn_model("res://assets/models/deco_bush.glb", Vector3(cx, _tgen.cached_height_at(cx, cz), cz), rng.randf_range(0.0, 360.0), rng.randf_range(0.75, 1.20), false)
		for _gi in range(rng.randi_range(5, 9)):
			var ga := rng.randf_range(0.0, TAU)
			var gd := rng.randf_range(0.35, 2.6)
			var gx := cx + cos(ga) * gd
			var gz := cz + sin(ga) * gd
			if _tgen.cached_surface_at(gx, gz) == TerrainGen.Surface.WATER or _tgen.slope_deg_at(gx, gz) > 28.0:
				continue
			_spawn_model("res://assets/models/deco_grass.glb", Vector3(gx, _tgen.cached_height_at(gx, gz), gz), rng.randf_range(0.0, 360.0), rng.randf_range(0.82, 1.32), false)

	# Paint splatmap dirt courtyard & ramp road
	var dummy_grid := BaseGrid.new()
	var dummy_bldgs := {
		1: {"type": "town_hall", "cell": BaseGrid.world_to_cell(Vector3(18, 0, -16)), "rot": 0},
		2: {"type": "gate_wood", "cell": BaseGrid.world_to_cell(Vector3(-13, 0, 11)), "rot": 0},
		3: {"type": "sawmill", "cell": BaseGrid.world_to_cell(Vector3(5, 0, 9)), "rot": 0},
		4: {"type": "forge", "cell": BaseGrid.world_to_cell(Vector3(15, 0, 10)), "rot": 0},
	}
	_tview.update_splatmap(_tgen, cfg, dummy_bldgs, dummy_grid, Vector3(0.0, 10.0, 4.0))


func _spawn_model(path: String, pos: Vector3, yaw_deg: float, sc: float, cast_sh: bool) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	inst.scale = Vector3.ONE * sc
	_mat_lib.reskin_node_tree(inst, path)
	_set_shadow_rec(inst, cast_sh)
	add_child(inst)
	return inst


func _set_shadow_rec(n: Node, cast_sh: bool) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_set_shadow_rec(c, cast_sh)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_N:
		if _day_night.t >= 0.30 and _day_night.t < 0.65:
			_day_night.t = 0.72 # Dusk
		elif _day_night.t >= 0.65 and _day_night.t < 0.80:
			_day_night.t = 0.02 # Night
		else:
			_day_night.t = 0.36 # Day


func _process(delta: float) -> void:
	if art_theme != null and art_theme.day_night_enabled:
		_day_night.advance(delta * art_theme.day_night_speed_scale)
	var nf := DayNight.night_factor(_day_night.t)
	if _atmo != null:
		_atmo.apply_cycle(_day_night.t, false, true)
	if _tview != null:
		_tview.set_night_factor(nf)
	if _mat_lib != null:
		_mat_lib.set_night_factor(nf)
	if _fires != null:
		var fp := _general.global_position if _general != null else Vector3.ZERO
		_fires.step_fires(delta, nf, fp)
