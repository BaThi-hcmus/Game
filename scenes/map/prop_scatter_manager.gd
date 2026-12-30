class_name PropScatterManager
extends Node3D

var theme: ArtThemeResource = null
var mat_lib: MedievalMaterialLibrary = null

var _mesh_cache: Dictionary = {}
var _small_multimesh_nodes: Array[MultiMeshInstance3D] = []
var _shadow_multimesh_nodes: Array[MultiMeshInstance3D] = []

# Dynamic cell hiding records: Array of {"mm": MultiMesh, "idx": int, "xf": Transform3D, "cell": Vector2i, "pad": int}
var _cell_records: Array[Dictionary] = []
var _records_by_cell: Dictionary = {} # Vector2i -> Array[int] (indices into _cell_records)

var total_instances: int = 0


func setup(
	p_theme: ArtThemeResource,
	p_mat_lib: MedievalMaterialLibrary,
	tgen: TerrainGen,
	world_cfg: Dictionary,
	grid: BaseGrid,
	buildings: Dictionary,
	include_plan_a_cliffs: bool = false
) -> void:
	theme = p_theme if p_theme != null else ArtThemeResource.new()
	mat_lib = p_mat_lib if p_mat_lib != null else MedievalMaterialLibrary.new(theme)
	_clear_all()
	if tgen == null:
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = int(world_cfg.get("seed", 20261223)) + 7719

	# Buckets: plot_key (Vector2i) -> { model_path -> Array[Dictionary{xf, cell, pad}] }
	var buckets: Dictionary = {}
	var small_models := {
		"res://assets/models/deco_grass.glb": true,
		"res://assets/models/deco_bush.glb": true,
		"res://assets/models/pebbles.glb": true,
		"res://assets/models/rock_cluster.glb": true,
		"res://assets/models/deco_log.glb": true,
		"res://assets/models/deco_stump.glb": true,
		"res://assets/models/reeds.glb": true,
		"res://assets/models/river_rock.glb": true,
		"res://assets/models/rock_boulder_v1.glb": true,
		"res://assets/models/rock_boulder_v2.glb": true,
		"res://assets/models/rock_boulder_v3.glb": true,
	}

	var cluster_noise := FastNoiseLite.new()
	cluster_noise.seed = rng.seed + 31
	cluster_noise.frequency = 0.022

	# 1. Clustered 3-variant Pine Forests around plateau flanks & outer northern/western/eastern belts
	var pine_models := [
		"res://assets/models/tree_spruce_v1.glb",
		"res://assets/models/tree_spruce_v2.glb",
		"res://assets/models/tree_pine_v1.glb",
	]
	for _i in range(190):
		var wx := rng.randf_range(-165.0, 165.0)
		var wz := rng.randf_range(-185.0, 95.0)
		# Leave central castle core & main roads & swamp basin clear
		if absf(wx) < 34.0 and wz > -36.0 and wz < 34.0:
			continue
		if Vector2(wx - 180.0, wz - 75.0).length() < 62.0:
			continue
		if _is_near_world_path(wx, wz, world_cfg, 5.5) or _is_near_camp(wx, wz, world_cfg, 18.0):
			continue
		if tgen.cached_surface_at(wx, wz) == TerrainGen.Surface.WATER or tgen.slope_deg_at(wx, wz) > 28.0:
			continue
		var fn := cluster_noise.get_noise_2d(wx, wz)
		if fn < 0.06:
			continue
		var wy := tgen.cached_height_at(wx, wz)
		var sc := rng.randf_range(theme.pine_scale_min, theme.pine_scale_max)
		var yaw := rng.randf_range(0.0, TAU)
		var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(wx, wy - 0.05, wz))
		var mpath: String = pine_models[rng.randi() % pine_models.size()]
		_add_to_bucket(buckets, mpath, xf, BaseGrid.world_to_cell(Vector3(wx, 0.0, wz)), 1)

	# 1b. Mixed broadleaf / birch / spruce groves (varied species like refs/anh_thanh_dich/new.png)
	var mixed_models := [
		["res://assets/models/tree_oak_v1.glb", 0.9, 1.3],
		["res://assets/models/tree_oak_v2.glb", 0.9, 1.3],
		["res://assets/models/tree_birch_v1.glb", 0.9, 1.25],
		["res://assets/models/tree_birch_v2.glb", 0.9, 1.25],
		["res://assets/models/tree_spruce_v1.glb", 0.85, 1.2],
		["res://assets/models/tree_spruce_v2.glb", 0.85, 1.2],
	]
	var grove_noise := FastNoiseLite.new()
	grove_noise.seed = rng.seed + 97
	grove_noise.frequency = 0.03
	for _i in range(260):
		var gx := rng.randf_range(-165.0, 165.0)
		var gz := rng.randf_range(-185.0, 95.0)
		if absf(gx) < 30.0 and gz > -36.0 and gz < 34.0:
			continue
		if Vector2(gx - 180.0, gz - 75.0).length() < 62.0:
			continue
		if _is_near_world_path(gx, gz, world_cfg, 5.5) or _is_near_camp(gx, gz, world_cfg, 18.0):
			continue
		if tgen.cached_surface_at(gx, gz) == TerrainGen.Surface.WATER or tgen.slope_deg_at(gx, gz) > 26.0:
			continue
		if grove_noise.get_noise_2d(gx, gz) < -0.18:
			continue
		var spec: Array = mixed_models[rng.randi() % mixed_models.size()]
		var gsc := rng.randf_range(float(spec[1]), float(spec[2]))
		var gxf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * gsc), Vector3(gx, tgen.cached_height_at(gx, gz) - 0.05, gz))
		_add_to_bucket(buckets, str(spec[0]), gxf, BaseGrid.world_to_cell(Vector3(gx, 0.0, gz)), 1)

	# 1c. Boulders scattered in the meadows and beside trails
	var boulder_models := [
		"res://assets/models/rock_boulder_v1.glb",
		"res://assets/models/rock_boulder_v2.glb",
		"res://assets/models/rock_boulder_v3.glb",
	]
	for _b in range(70):
		var bx := rng.randf_range(-160.0, 160.0)
		var bz := rng.randf_range(-180.0, 90.0)
		if Vector2(bx, bz).length() < 24.0 or Vector2(bx - 180.0, bz - 75.0).length() < 58.0:
			continue
		if _is_near_world_path(bx, bz, world_cfg, 3.0) or _is_near_camp(bx, bz, world_cfg, 14.0):
			continue
		if tgen.cached_surface_at(bx, bz) == TerrainGen.Surface.WATER or tgen.slope_deg_at(bx, bz) > 24.0:
			continue
		var bsc := rng.randf_range(0.7, 1.5)
		var bxf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(bsc, bsc * rng.randf_range(0.75, 1.05), bsc)), Vector3(bx, tgen.cached_height_at(bx, bz) - 0.1, bz))
		_add_to_bucket(buckets, boulder_models[rng.randi() % 3], bxf, BaseGrid.world_to_cell(Vector3(bx, 0.0, bz)), 1)

	# 2. Natural Botanical Meadow Clumps (1-2 wild bushes surrounded by 6-11 fanned grass tufts, leaving calm open grass between patches!)
	for _clump in range(74):
		var cx := rng.randf_range(-138.0, 138.0)
		var cz := rng.randf_range(-155.0, 92.0)
		if Vector2(cx - 180.0, cz - 75.0).length() < 55.0:
			continue
		if Vector2(cx, cz).length() < 9.5:
			continue
		if _is_near_world_path(cx, cz, world_cfg, 3.4):
			continue
		if tgen.cached_surface_at(cx, cz) == TerrainGen.Surface.WATER or tgen.slope_deg_at(cx, cz) > 28.0:
			continue

		# Anchor shrub(s) at clump core (72% of clumps have a wild bush or boulder anchor)
		var anchor_roll := rng.randf()
		if anchor_roll < 0.62:
			var n_bush := 1 + (1 if rng.randf() < 0.35 else 0)
			for _bi in range(n_bush):
				var bx := cx + rng.randf_range(-0.85, 0.85)
				var bz := cz + rng.randf_range(-0.85, 0.85)
				if tgen.cached_surface_at(bx, bz) == TerrainGen.Surface.WATER:
					continue
				var by := tgen.cached_height_at(bx, bz)
				var bsc := rng.randf_range(0.72, 1.25)
				var bxf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * bsc), Vector3(bx, by, bz))
				_add_to_bucket(buckets, "res://assets/models/deco_bush.glb", bxf, BaseGrid.world_to_cell(Vector3(bx, 0.0, bz)), 0)
		elif anchor_roll < 0.78:
			var ry := tgen.cached_height_at(cx, cz)
			var rpath := "res://assets/models/rock_cluster.glb" if rng.randf() < 0.65 else ("res://assets/models/deco_log.glb" if rng.randf() < 0.5 else "res://assets/models/deco_stump.glb")
			var rsc := rng.randf_range(0.75, 1.18)
			var rxf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * rsc), Vector3(cx, ry, cz))
			_add_to_bucket(buckets, rpath, rxf, BaseGrid.world_to_cell(Vector3(cx, 0.0, cz)), 1 if rpath.ends_with("log.glb") else 0)

		# 8 to 14 clustered grass tufts tapering outward from clump center
		var n_tufts := rng.randi_range(8, 14)
		for _gi in range(n_tufts):
			var gang := rng.randf_range(0.0, TAU)
			var gdist := rng.randf_range(0.35, 3.3) * rng.randf_range(0.55, 1.0)
			var gx := cx + cos(gang) * gdist
			var gz := cz + sin(gang) * gdist
			if _is_near_world_path(gx, gz, world_cfg, 2.5) or Vector2(gx, gz).length() < 8.0:
				continue
			if tgen.cached_surface_at(gx, gz) == TerrainGen.Surface.WATER or tgen.slope_deg_at(gx, gz) > 30.0:
				continue
			var gy := tgen.cached_height_at(gx, gz)
			var gsc := lerpf(1.42, 0.82, clampf(gdist / 3.3, 0.0, 1.0)) * rng.randf_range(0.88, 1.22)
			var gxf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * gsc), Vector3(gx, gy, gz))
			_add_to_bucket(buckets, "res://assets/models/deco_grass.glb", gxf, BaseGrid.world_to_cell(Vector3(gx, 0.0, gz)), 0)

	# Castle-fringe & meadow patches near player view (r = 18..58m) so natural grass/bush clumps are visible around the stronghold
	for _near_c in range(32):
		var nang := rng.randf_range(0.0, TAU)
		var nrad := rng.randf_range(18.0, 56.0)
		var ncx := cos(nang) * nrad
		var ncz := sin(nang) * nrad
		if _is_near_world_path(ncx, ncz, world_cfg, 3.2) or tgen.cached_surface_at(ncx, ncz) == TerrainGen.Surface.WATER:
			continue
		if rng.randf() < 0.55:
			var nby := tgen.cached_height_at(ncx, ncz)
			var nbxf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.75, 1.18)), Vector3(ncx, nby, ncz))
			_add_to_bucket(buckets, "res://assets/models/deco_bush.glb", nbxf, BaseGrid.world_to_cell(Vector3(ncx, 0.0, ncz)), 0)
		for _ngi in range(rng.randi_range(6, 10)):
			var nga := rng.randf_range(0.0, TAU)
			var ngd := rng.randf_range(0.3, 2.5)
			var ngx := ncx + cos(nga) * ngd
			var ngz := ncz + sin(nga) * ngd
			if _is_near_world_path(ngx, ngz, world_cfg, 2.4) or tgen.cached_surface_at(ngx, ngz) == TerrainGen.Surface.WATER:
				continue
			var ngy := tgen.cached_height_at(ngx, ngz)
			var ngxf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.92, 1.38)), Vector3(ngx, ngy, ngz))
			_add_to_bucket(buckets, "res://assets/models/deco_grass.glb", ngxf, BaseGrid.world_to_cell(Vector3(ngx, 0.0, ngz)), 0)

	# Road-shoulder & castle-fringe wild grass clusters (like the grass tufts bordering dirt trails in refs/cong_go.png)
	for path_arr in world_cfg.get("paths", []):
		if path_arr is Array:
			for pi in range(path_arr.size() - 1):
				var pa := Vector2(float(path_arr[pi][0]), float(path_arr[pi][1]))
				var pb := Vector2(float(path_arr[pi + 1][0]), float(path_arr[pi + 1][1]))
				var seg_len := pa.distance_to(pb)
				var n_stops := int(seg_len / 11.0)
				var dir_2d := (pb - pa).normalized()
				var perp_2d := Vector2(-dir_2d.y, dir_2d.x)
				for si in range(n_stops):
					if rng.randf() < 0.35:
						continue
					var base_pt := pa.lerp(pb, (float(si) + rng.randf_range(0.2, 0.8)) / maxf(1.0, float(n_stops)))
					var side := -1.0 if rng.randf() < 0.5 else 1.0
					var shoulder_pt := base_pt + perp_2d * (side * rng.randf_range(3.1, 4.8))
					if shoulder_pt.length() < 10.5 or Vector2(shoulder_pt.x - 180.0, shoulder_pt.y - 75.0).length() < 52.0:
						continue
					if tgen.cached_surface_at(shoulder_pt.x, shoulder_pt.y) == TerrainGen.Surface.WATER:
						continue
					for ti in range(rng.randi_range(2, 4)):
						var gx := shoulder_pt.x + rng.randf_range(-1.1, 1.1)
						var gz := shoulder_pt.y + rng.randf_range(-1.1, 1.1)
						var gy := tgen.cached_height_at(gx, gz)
						var mpath := "res://assets/models/deco_bush.glb" if (ti == 0 and rng.randf() < 0.28) else "res://assets/models/deco_grass.glb"
						var gsc := rng.randf_range(0.80, 1.25)
						var gxf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * gsc), Vector3(gx, gy, gz))
						_add_to_bucket(buckets, mpath, gxf, BaseGrid.world_to_cell(Vector3(gx, 0.0, gz)), 0)

	# 3. Organized medieval supply clusters tucked along outer castle perimeter & camp fringes (never littering open courtyard or gate roads!)
	var cluster_specs := [
		["res://assets/models/barrel.glb", 0.88, 1.04],
		["res://assets/models/crate.glb", 0.86, 1.02],
		["res://assets/models/hay_bale.glb", 0.88, 1.12],
		["res://assets/models/deco_log.glb", 0.88, 1.06],
	]
	for _ci in range(12):
		var ring_ang := rng.randf_range(0.0, TAU)
		var ring_r := rng.randf_range(33.5, 38.5)
		var cx := cos(ring_ang) * ring_r
		var cz := sin(ring_ang) * ring_r
		if absf(cx) < 6.5 and cz < 12.0:
			continue # Keep north gate & road corridor completely clear
		if absf(cz) < 6.5:
			continue # Keep east/west gate corridors clear
		if _is_near_world_path(cx, cz, world_cfg, 4.5):
			continue
		if tgen.cached_surface_at(cx, cz) == TerrainGen.Surface.WATER or tgen.slope_deg_at(cx, cz) > 10.0:
			continue
		# Cluster 2-3 cohesive props tightly together
		var n_items := rng.randi_range(2, 3)
		for _pi in range(n_items):
			var spec: Array = cluster_specs[rng.randi() % cluster_specs.size()]
			var px := cx + rng.randf_range(-1.15, 1.15)
			var pz := cz + rng.randf_range(-1.15, 1.15)
			var sc := rng.randf_range(float(spec[1]), float(spec[2]))
			var py := tgen.cached_height_at(px, pz)
			var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc), Vector3(px, py, pz))
			_add_to_bucket(buckets, str(spec[0]), xf, BaseGrid.world_to_cell(Vector3(px, 0.0, pz)), 1)
		if rng.randf() < 0.35:
			var tx := cx + rng.randf_range(-2.2, 2.2)
			var tz := cz + rng.randf_range(-2.2, 2.2)
			var ty := tgen.cached_height_at(tx, tz)
			var m_extra := "res://assets/models/cart.glb" if rng.randf() < 0.5 else "res://assets/models/camp_tent.glb"
			var xfe := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * 0.92), Vector3(tx, ty, tz))
			_add_to_bucket(buckets, m_extra, xfe, BaseGrid.world_to_cell(Vector3(tx, 0.0, tz)), 1)

	# 4. Lush Lake & River Shoreline Belts: Reeds in shallow water + dense Grass Tufts & Bushes along damp banks!
	for lake in world_cfg.get("lakes", []):
		var lc: Array = lake.get("center", [-115, -35])
		var lr := float(lake.get("radius", 18.0))
		# Inner water-edge reeds & river stones
		for _k in range(95):
			var ang := rng.randf_range(0.0, TAU)
			var rad := lr + rng.randf_range(-1.6, 1.4)
			var wx := float(lc[0]) + cos(ang) * rad
			var wz := float(lc[1]) + sin(ang) * rad
			var wy := tgen.cached_height_at(wx, wz)
			if wy < -0.92 or wy > 0.25:
				continue
			var is_reed := rng.randf() < 0.84
			var mpath := "res://assets/models/reeds.glb" if is_reed else "res://assets/models/river_rock.glb"
			var sc := rng.randf_range(0.9, 1.45) if is_reed else rng.randf_range(0.75, 1.25)
			var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc), Vector3(wx, wy, wz))
			_add_to_bucket(buckets, mpath, xf, BaseGrid.world_to_cell(Vector3(wx, 0.0, wz)), 0)
		# Damp bank grass belt & shoreline shrubs right above water line
		for _k in range(210):
			var ang := rng.randf_range(0.0, TAU)
			var rad := lr + rng.randf_range(-0.3, 5.2)
			var wx := float(lc[0]) + cos(ang) * rad
			var wz := float(lc[1]) + sin(ang) * rad
			var wy := tgen.cached_height_at(wx, wz)
			if wy < -0.58 or wy > 1.6:
				continue
			var is_bush := rng.randf() < 0.16
			var mpath := "res://assets/models/deco_bush.glb" if is_bush else "res://assets/models/deco_grass.glb"
			var sc := rng.randf_range(0.82, 1.24) if is_bush else rng.randf_range(1.02, 1.56)
			var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc), Vector3(wx, wy, wz))
			_add_to_bucket(buckets, mpath, xf, BaseGrid.world_to_cell(Vector3(wx, 0.0, wz)), 0)

	# Dense reeds & lush grass along both banks of the main river
	for rx_i in range(-155, 156, 3):
		var wx := float(rx_i) + rng.randf_range(-1.1, 1.1)
		if absf(wx) < 9.5 or absf(wx - 180.0) < 12.0:
			continue # Keep main stone bridge & swamp dock clear
		var rz_center := -30.0 + 12.0 * sin(wx * 0.03)
		for side in [-1.0, 1.0]:
			# Waterline reeds
			if rng.randf() < 0.72:
				var wz_reed: float = rz_center + float(side) * rng.randf_range(4.1, 5.5)
				if CityZone.distance_to_edge(Vector3(wx, 0.0, wz_reed)) >= 3.5:
					var wy_r := tgen.cached_height_at(wx, wz_reed)
					var mpath_r := "res://assets/models/reeds.glb" if rng.randf() < 0.82 else "res://assets/models/river_rock.glb"
					var sc_r := rng.randf_range(0.88, 1.40)
					var xf_r := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc_r), Vector3(wx, wy_r, wz_reed))
					_add_to_bucket(buckets, mpath_r, xf_r, BaseGrid.world_to_cell(Vector3(wx, 0.0, wz_reed)), 0)
			# Riverbank grass & bushes
			for _gb in range(2):
				if rng.randf() < 0.25:
					continue
				var wz_bank: float = rz_center + float(side) * rng.randf_range(5.2, 8.4)
				var wx_bank: float = wx + rng.randf_range(-1.2, 1.2)
				if _is_near_world_path(wx_bank, wz_bank, world_cfg, 2.6):
					continue
				var wy_b := tgen.cached_height_at(wx_bank, wz_bank)
				if wy_b < -0.45:
					continue
				var is_bush_b := rng.randf() < 0.16
				var mpath_b := "res://assets/models/deco_bush.glb" if is_bush_b else "res://assets/models/deco_grass.glb"
				var sc_b := rng.randf_range(0.78, 1.18) if is_bush_b else rng.randf_range(0.90, 1.42)
				var xf_b := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc_b), Vector3(wx_bank, wy_b, wz_bank))
				_add_to_bucket(buckets, mpath_b, xf_b, BaseGrid.world_to_cell(Vector3(wx_bank, 0.0, wz_bank)), 0)

	# 5. Step 5 Plan A: Stratified Cliff Rock Escarpments along Boss Plateau & Outer Canyon Ridges
	#    (Leaves all 4 N/E/S/W Raid corridors, bridges, owned territory plots, and Swamp 100% open!)
	if include_plan_a_cliffs:
		var cliff_models := [
			"res://assets/models/cliff_layered_v1.glb",
			"res://assets/models/cliff_layered_v2.glb",
			"res://assets/models/cliff_layered_v3.glb",
			"res://assets/models/cliff_layered_v4.glb",
		]
		# Boss plateau craggy cliff rim around (0, -170), leaving south entrance ramp open
		var boss_c: Array = world_cfg.get("camps", {}).get("boss_lair", {}).get("center", [0, -170])
		for ci in range(14):
			var ang := lerpf(-PI * 1.15, PI * 0.15, float(ci) / 13.0) # Wrap W -> N -> E behind boss lair
			var rad := 21.0 + rng.randf_range(-1.5, 1.5)
			var wx := float(boss_c[0]) + cos(ang) * rad
			var wz := float(boss_c[1]) + sin(ang) * rad
			var wy := tgen.cached_height_at(wx, wz) - 1.2
			var yaw := atan2(-cos(ang), -sin(ang)) + rng.randf_range(-0.2, 0.2)
			var sc := Vector3(rng.randf_range(0.85, 1.25), rng.randf_range(0.55, 0.80), rng.randf_range(0.80, 1.10))
			var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(sc), Vector3(wx, wy, wz))
			_add_to_bucket(buckets, cliff_models[ci % cliff_models.size()], xf, Vector2i(-9999, -9999), 0)

		# Scenic rocky gorge bluffs framing far West/North/Northwest edges (skipping raid spawn corridors at x=0 and z=0)
		for bx in range(-185, 186, 14):
			if absf(float(bx)) < 26.0:
				continue # Keep North Raid corridor (x ~ 0) completely open
			var wz := -196.0 + rng.randf_range(-3.0, 3.0)
			var wy := tgen.cached_height_at(float(bx), wz) - 0.8
			var sc := Vector3(rng.randf_range(1.1, 1.45), rng.randf_range(0.85, 1.25), rng.randf_range(0.9, 1.2))
			var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(-0.18, 0.18)).scaled(sc), Vector3(float(bx), wy, wz))
			_add_to_bucket(buckets, cliff_models[absi(bx) % cliff_models.size()], xf, Vector2i(-9999, -9999), 0)

		for bz in range(-180, 120, 15):
			if absf(float(bz)) < 28.0 or absf(float(bz) + 30.0) < 14.0:
				continue # Keep West Raid corridor (z ~ 0) & River channel (z ~ -30) open
			var wx := -184.0 + rng.randf_range(-3.0, 3.0)
			var wy := tgen.cached_height_at(wx, float(bz)) - 0.8
			var sc := Vector3(rng.randf_range(1.05, 1.40), rng.randf_range(0.80, 1.20), rng.randf_range(0.9, 1.2))
			var xf := Transform3D(Basis(Vector3.UP, PI * 0.5 + rng.randf_range(-0.2, 0.2)).scaled(sc), Vector3(wx, wy, float(bz)))
			_add_to_bucket(buckets, cliff_models[absi(bz) % cliff_models.size()], xf, Vector2i(-9999, -9999), 0)

	# Build chunked MultiMeshInstance3D nodes from buckets
	for plot_key in buckets.keys():
		var by_model: Dictionary = buckets[plot_key]
		for mpath in by_model.keys():
			var items: Array = by_model[mpath]
			if items.is_empty():
				continue
			var mesh := _get_merged_model_mesh(str(mpath))
			if mesh == null:
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = items.size()

			var is_small := small_models.has(str(mpath))
			var is_cliff := str(mpath).find("cliff_") >= 0
			var is_pine := str(mpath).find("tree_") >= 0

			var mmi := MultiMeshInstance3D.new()
			mmi.name = "MM_%s_%d_%d" % [str(mpath).get_file().get_basename(), plot_key.x, plot_key.y]
			mmi.multimesh = mm
			if is_small:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mmi.visibility_range_end = theme.small_deco_vis_medium
				mmi.visibility_range_end_margin = 5.0
				_small_multimesh_nodes.append(mmi)
			elif is_cliff:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mmi.visibility_range_end = theme.cliff_vis_dist
				mmi.visibility_range_end_margin = 8.0
				_shadow_multimesh_nodes.append(mmi)
			else:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mmi.visibility_range_end = theme.large_prop_vis_dist
				mmi.visibility_range_end_margin = 6.0
				if is_pine:
					_shadow_multimesh_nodes.append(mmi)

			add_child(mmi)
			total_instances += items.size()

			for i in range(items.size()):
				var entry: Dictionary = items[i]
				var xf: Transform3D = entry["xf"]
				var cell: Vector2i = entry["cell"]
				var pad: int = int(entry["pad"])
				mm.set_instance_transform(i, xf)
				if cell.x > -9000:
					var rec_idx := _cell_records.size()
					_cell_records.append({
						"mm": mm,
						"idx": i,
						"xf": xf,
						"cell": cell,
						"pad": pad,
						"hidden": false,
					})
					for dx in range(-pad, pad + 1):
						for dy in range(-pad, pad + 1):
							var c_key := Vector2i(cell.x + dx, cell.y + dy)
							if not _records_by_cell.has(c_key):
								_records_by_cell[c_key] = []
							(_records_by_cell[c_key] as Array).append(rec_idx)

	if grid != null:
		refresh_occupied_cells(grid)


func refresh_occupied_cells(grid: BaseGrid) -> void:
	if grid == null:
		return
	for rec in _cell_records:
		var c: Vector2i = rec["cell"]
		var pad: int = int(rec["pad"])
		var blocked := false
		for dx in range(-pad, pad + 1):
			for dy in range(-pad, pad + 1):
				if grid._cells.has(Vector2i(c.x + dx, c.y + dy)):
					blocked = true
					break
			if blocked:
				break
		if blocked != bool(rec["hidden"]):
			rec["hidden"] = blocked
			var mm: MultiMesh = rec["mm"]
			var idx: int = int(rec["idx"])
			if blocked:
				var orig_xf: Transform3D = rec["xf"]
				mm.set_instance_transform(idx, Transform3D(Basis.from_scale(Vector3.ZERO), orig_xf.origin))
			else:
				mm.set_instance_transform(idx, rec["xf"])


func apply_graphics_preset(preset: String) -> void:
	var vis_small := preset != "low"
	var cast_sh := preset == "high"
	var small_end := (theme.small_deco_vis_high if preset == "high" else theme.small_deco_vis_medium) if theme != null else 128.0
	for mmi in _small_multimesh_nodes:
		if is_instance_valid(mmi):
			mmi.visible = vis_small
			if vis_small:
				mmi.visibility_range_end = small_end
	for smi in _shadow_multimesh_nodes:
		if is_instance_valid(smi):
			smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _clear_all() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_small_multimesh_nodes.clear()
	_shadow_multimesh_nodes.clear()
	_cell_records.clear()
	_records_by_cell.clear()
	total_instances = 0


func _add_to_bucket(buckets: Dictionary, mpath: String, xf: Transform3D, cell: Vector2i, pad: int) -> void:
	var chunk_sz := theme.scatter_plot_chunk_size if theme != null else 20.0
	var pk := Vector2i(int(floor(xf.origin.x / chunk_sz)), int(floor(xf.origin.z / chunk_sz)))
	if not buckets.has(pk):
		buckets[pk] = {}
	var by_m: Dictionary = buckets[pk]
	if not by_m.has(mpath):
		by_m[mpath] = []
	(by_m[mpath] as Array).append({"xf": xf, "cell": cell, "pad": pad})


func _get_merged_model_mesh(mpath: String) -> ArrayMesh:
	if _mesh_cache.has(mpath):
		return _mesh_cache[mpath] as ArrayMesh
	if not ResourceLoader.exists(mpath):
		return null
	var sc := load(mpath) as PackedScene
	if sc == null:
		return null
	var inst := sc.instantiate() as Node3D
	if inst == null:
		return null
	var entries: Array = []
	_collect_meshes_rec(inst, Transform3D.IDENTITY, entries)
	inst.free()
	if entries.is_empty():
		return null

	var st_by_mat: Dictionary = {}
	var mat_order: Array = []
	for e in entries:
		var m: Mesh = e["mesh"]
		var xf: Transform3D = e["xf"]
		for si in range(m.get_surface_count()):
			var raw_mat := m.surface_get_material(si)
			var mapped := mat_lib.map_material(raw_mat, mpath, false) if mat_lib != null else raw_mat
			if not st_by_mat.has(mapped):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				st_by_mat[mapped] = st
				mat_order.append(mapped)
			(st_by_mat[mapped] as SurfaceTool).append_from(m, si, xf)

	var out := ArrayMesh.new()
	for i in range(mat_order.size()):
		var mat = mat_order[i]
		(st_by_mat[mat] as SurfaceTool).commit(out)
		if mat != null:
			out.surface_set_material(i, mat)
	_mesh_cache[mpath] = out
	return out


func _collect_meshes_rec(node: Node, parent_xf: Transform3D, out: Array) -> void:
	var cur := parent_xf
	if node is Node3D:
		cur = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out.append({"mesh": (node as MeshInstance3D).mesh, "xf": cur})
	for c in node.get_children():
		_collect_meshes_rec(c, cur, out)


func _is_near_world_path(wx: float, wz: float, world_cfg: Dictionary, margin: float) -> bool:
	var p := Vector2(wx, wz)
	for path_arr in world_cfg.get("paths", []):
		if path_arr is Array:
			for i in range(path_arr.size() - 1):
				var a := Vector2(float(path_arr[i][0]), float(path_arr[i][1]))
				var b := Vector2(float(path_arr[i + 1][0]), float(path_arr[i + 1][1]))
				if p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) <= margin:
					return true
	return false


func _is_near_camp(wx: float, wz: float, world_cfg: Dictionary, radius: float) -> bool:
	var p := Vector2(wx, wz)
	var camps_d: Dictionary = world_cfg.get("camps", {})
	for cname in camps_d.keys():
		var cc: Array = camps_d[cname].get("center", [0, -170])
		if p.distance_to(Vector2(float(cc[0]), float(cc[1]))) < radius:
			return true
	return false
