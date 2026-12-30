class_name EnemyCitadel
extends Node3D

## Thanh Dich quy hoach chuan:
## - Ho nuoc sau 2.5m giua san (430, -242) dung shader nuoc that + da tang + lau say + bui co
## - Moi cong trinh & cay xanh duoc kiem tra khoang cach voi truc duong & tuong thanh (khong de len duong, khong xuyen tuong)
## - Khu vuc thong thoang, khong collider thua gay ket.

signal main_hall_destroyed()
signal structure_destroyed(kind: String, pos: Vector3, gold_reward: int)

const ROADS := [
	[Vector2(430.0, -166.0), Vector2(430.0, -226.0), 8.5],
	[Vector2(430.0, -258.0), Vector2(430.0, -280.0), 8.5],
	[Vector2(342.0, -242.0), Vector2(414.0, -242.0), 4.5],
	[Vector2(446.0, -242.0), Vector2(518.0, -242.0), 4.5],
	[Vector2(354.0, -202.0), Vector2(506.0, -202.0), 4.5],
	[Vector2(374.0, -196.0), Vector2(374.0, -322.0), 4.0],
	[Vector2(486.0, -196.0), Vector2(486.0, -322.0), 4.0],
]

var structures: Array[Dictionary] = []
var main_hall_hp: int = 6000
var main_hall_max_hp: int = 6000
var conquered: bool = false

var _mat_lib: MedievalMaterialLibrary = null
var _tgen: TerrainGen = null
var _night_fires: NightFireManager = null
var _next_id: int = 90000
var _beacons: Array[Node3D] = []
var _beacon_mats: Array[StandardMaterial3D] = []
var _beacon_t: float = 0.0
const LAMP_KINDS := ["outer_tower", "inner_tower", "inner_small_tower"]
const BEACON_KINDS := ["watchtower_tall", "outer_tall_tower"]


static func build(tgen: TerrainGen, mat_lib: MedievalMaterialLibrary, night_fires: NightFireManager) -> EnemyCitadel:
	var c := EnemyCitadel.new()
	c.name = "EnemyCitadel"
	c._tgen = tgen
	c._mat_lib = mat_lib
	c._night_fires = night_fires
	c._construct_citadel()
	return c


func _load_and_reskin(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	if inst != null and _mat_lib != null:
		_mat_lib.reskin_node_tree(inst, path)
	return inst


static func _dist_to_roads(p: Vector2) -> float:
	var best := INF
	for r in ROADS:
		var closest := Geometry2D.get_closest_point_to_segment(p, r[0], r[1])
		var d := p.distance_to(closest) - float(r[2])
		if d < best:
			best = d
	return best


static func _is_inside_clear(x: float, z: float, margin_from_road: float = 2.0, margin_from_wall: float = 11.0) -> bool:
	var p := Vector2(x, z)
	# Strictly inside outer wall ellipse with safe margin
	var rx_in := 108.0 - margin_from_wall
	var rz_in := 92.0 - margin_from_wall
	if Vector2((x - 430.0) / rx_in, (z + 260.0) / rz_in).length() > 1.0:
		return false
	# Strictly clear of all roads
	if _dist_to_roads(p) < margin_from_road:
		return false
	# Strictly clear of Center Lake basin (430, -242)
	if Vector2((x - 430.0) / 16.5, (z + 242.0) / 13.5).length() < 1.0:
		return false
	# Strictly clear of Inner Keep dais (430, -304)
	if absf(x - 430.0) < 36.0 and z > -331.0 and z < -275.0:
		return false
	return true


func _construct_citadel() -> void:
	var center := CitadelTerrain.CENTER
	var rx := 108.0
	var rz := 92.0
	var n_sides := 18
	var base_y := CitadelTerrain.PLATEAU_H

	# 1. 18-sided outer wall + round towers + South Gatehouse (12m open passage)
	var verts: Array[Vector2] = []
	for i in range(n_sides):
		var ang := PI * 0.5 + (float(i) - 0.5) * (TAU / float(n_sides))
		verts.append(Vector2(center.x + cos(ang) * rx, center.y + sin(ang) * rz))

	var v_gate_l: Vector2 = verts[1]
	var v_gate_r: Vector2 = verts[0]
	var gate_mid := (v_gate_l + v_gate_r) * 0.5
	var gate_dir := (v_gate_r - v_gate_l).normalized()
	var gate_yaw := atan2(-gate_dir.y, gate_dir.x)
	_spawn_structure("gatehouse", "res://assets/models/citadel/citadel_gatehouse.glb",
		Vector3(gate_mid.x, base_y, gate_mid.y), gate_yaw, Vector3(1.45, 1.25, 1.25), Vector3(30.0, 12.0, 5.5), 2200, 200)

	if _night_fires != null:
		_night_fires.register_fire_source("citadel_gate_l", Vector3(gate_mid.x - 7.0, base_y + 4.2, gate_mid.y + 2.6), base_y, 9.0, 1.3, true)
		_night_fires.register_fire_source("citadel_gate_r", Vector3(gate_mid.x + 7.0, base_y + 4.2, gate_mid.y + 2.6), base_y, 9.0, 1.3, true)

	for i in range(n_sides):
		var p_a: Vector2 = verts[i]
		var p_b: Vector2 = verts[(i + 1) % n_sides]
		if i > 1:
			_spawn_structure("outer_tower", "res://assets/models/citadel/citadel_tower_round.glb",
				Vector3(p_a.x, base_y, p_a.y), 0.0, Vector3(1.15, 1.15, 1.15), Vector3(4.5, 12.0, 4.5), 750, 50)
		if i == 0:
			var flank_r := gate_mid + gate_dir * 13.0
			var flank_l := gate_mid - gate_dir * 13.0
			_spawn_wall_between(p_a, flank_r, base_y, 1.08, 800)
			_spawn_wall_between(flank_l, p_b, base_y, 1.08, 800)
		else:
			_spawn_wall_between(p_a, p_b, base_y, 1.08, 900)

	# 2. Inner Keep (+2.5m dais, 64x46m): 16m walkable stair, Main Hall (6000 HP)
	var kc := CitadelTerrain.KEEP_CENTER
	var khw := CitadelTerrain.KEEP_HW
	var khd := CitadelTerrain.KEEP_HD
	var keep_y := base_y + CitadelTerrain.KEEP_EXTRA_H

	var stair := _load_and_reskin("res://assets/models/citadel/citadel_inner_stair.glb")
	if stair != null:
		stair.position = Vector3(kc.x, base_y, kc.y + khd + 6.5)
		stair.scale = Vector3(1.45, 1.0, 1.45)
		add_child(stair)

	var nw := Vector2(kc.x - khw, kc.y - khd)
	var ne := Vector2(kc.x + khw, kc.y - khd)
	var se := Vector2(kc.x + khw, kc.y + khd)
	var sw := Vector2(kc.x - khw, kc.y + khd)
	_spawn_wall_between(nw, ne, keep_y, 0.80, 1000)
	_spawn_wall_between(ne, se, keep_y, 0.80, 1000)
	_spawn_wall_between(sw, nw, keep_y, 0.80, 1000)
	_spawn_wall_between(sw, Vector2(kc.x - 8.5, kc.y + khd), keep_y, 0.80, 850)
	_spawn_wall_between(Vector2(kc.x + 8.5, kc.y + khd), se, keep_y, 0.80, 850)

	for cp in [nw, ne, se, sw]:
		_spawn_structure("inner_tower", "res://assets/models/citadel/citadel_tower_round.glb",
			Vector3(cp.x, keep_y, cp.y), 0.0, Vector3(0.95, 1.0, 0.95), Vector3(4.0, 10.5, 4.0), 850, 70)
	for mp in [
		Vector2(kc.x - 11.0, kc.y + khd), Vector2(kc.x + 11.0, kc.y + khd),
		Vector2(kc.x - khw, kc.y), Vector2(kc.x + khw, kc.y),
	]:
		_spawn_structure("inner_small_tower", "res://assets/models/citadel/citadel_tower_round.glb",
			Vector3(mp.x, keep_y, mp.y), 0.0, Vector3(0.72, 0.82, 0.72), Vector3(3.0, 8.5, 3.0), 650, 50)

	_spawn_structure("main_hall", "res://assets/models/citadel/citadel_main_hall.glb",
		Vector3(kc.x, keep_y, kc.y - 6.0), 0.0, Vector3(1.28, 1.28, 1.28), Vector3(15.0, 18.0, 11.0), main_hall_max_hp, 800)
	if _night_fires != null:
		_night_fires.register_fire_source("citadel_hall_front", Vector3(kc.x, keep_y + 4.0, kc.y + 3.0), keep_y, 11.0, 1.4, true)

	# 3. NATURAL DEEP CENTER LAKE (2.5m deep basin + water_medieval shader + real boulders, reeds, bushes)
	_build_deep_center_lake(base_y)

	# 4. NEATLY ZONED CITY BLOCKS (strictly off roads & strictly inside walls!)
	var jp_path := "res://assets/models/citadel/citadel_house_japanese.glb"
	var th_path := "res://assets/models/citadel/citadel_house_thai.glb"
	var hl_path := "res://assets/models/citadel/citadel_house_l.glb"
	var shelter_path := "res://assets/models/shelter.glb"

	# South-West Block (between z = -196 and outer wall, x = 384..414) -> facing North toward Cross Street z = -202
	for hx in [386.0, 399.0, 412.0]:
		var m := jp_path if int(hx) % 2 == 0 else th_path
		_spawn_structure("house", m, Vector3(hx, base_y, -187.0), PI, Vector3(1.1, 1.1, 1.1), Vector3.ZERO, 500, 30)

	# South-East Block (x = 448..474, z = -187) -> facing North toward Cross Street z = -202
	for hx in [448.0, 461.0, 474.0]:
		var m := th_path if int(hx) % 2 == 0 else jp_path
		_spawn_structure("house", m, Vector3(hx, base_y, -187.0), PI, Vector3(1.1, 1.1, 1.1), Vector3.ZERO, 500, 30)

	# Mid-West Block (z = -216..-226, between x = 384..414) -> clear of x=374 road and x=430 boulevard!
	_spawn_structure("shelter", shelter_path, Vector3(408.0, base_y, -216.0), 0.0, Vector3(1.25, 1.25, 1.25), Vector3.ZERO, 1600, 120)
	_spawn_structure("house", hl_path, Vector3(392.0, base_y, -216.0), 0.0, Vector3(1.1, 1.1, 1.1), Vector3.ZERO, 500, 30)
	_spawn_structure("house", jp_path, Vector3(392.0, base_y, -228.0), 0.0, Vector3(1.1, 1.1, 1.1), Vector3.ZERO, 500, 30)
	_spawn_structure("house", th_path, Vector3(408.0, base_y, -228.0), 0.0, Vector3(1.1, 1.1, 1.1), Vector3.ZERO, 500, 30)

	# Mid-East Block (z = -216..-226, between x = 448..474) -> clear of x=486 road and x=430 boulevard!
	_spawn_structure("shelter", shelter_path, Vector3(452.0, base_y, -216.0), 0.0, Vector3(1.25, 1.25, 1.25), Vector3.ZERO, 1600, 120)
	_spawn_structure("house", hl_path, Vector3(468.0, base_y, -216.0), 0.0, Vector3(1.1, 1.1, 1.1), Vector3.ZERO, 500, 30)
	_spawn_structure("house", th_path, Vector3(468.0, base_y, -228.0), 0.0, Vector3(1.1, 1.1, 1.1), Vector3.ZERO, 500, 30)
	_spawn_structure("house", jp_path, Vector3(452.0, base_y, -228.0), 0.0, Vector3(1.1, 1.1, 1.1), Vector3.ZERO, 500, 30)

	# West-Outer Residential & Rice Paddies (strictly inside wall, x = 352..362, clear of x=374 road)
	_spawn_structure("house", jp_path, Vector3(356.0, base_y, -215.0), PI * 0.5, Vector3(1.08, 1.08, 1.08), Vector3.ZERO, 500, 30)
	_spawn_structure("house", th_path, Vector3(356.0, base_y, -229.0), PI * 0.5, Vector3(1.08, 1.08, 1.08), Vector3.ZERO, 500, 30)

	# East-Outer Residential (x = 504, clear of x=486 road)
	_spawn_structure("house", th_path, Vector3(504.0, base_y, -215.0), -PI * 0.5, Vector3(1.08, 1.08, 1.08), Vector3.ZERO, 500, 30)
	_spawn_structure("house", hl_path, Vector3(504.0, base_y, -229.0), -PI * 0.5, Vector3(1.08, 1.08, 1.08), Vector3.ZERO, 500, 30)

	# North-Behind-Keep Residential Village (z = -336, well clear of Inner Keep z = -327 and Outer Wall z = -352)
	for hx in [394.0, 412.0, 430.0, 448.0, 466.0]:
		var m := jp_path if int(hx) % 3 == 0 else (th_path if int(hx) % 3 == 1 else hl_path)
		_spawn_structure("house", m, Vector3(hx, base_y, -338.0), 0.0, Vector3(1.08, 1.08, 1.08), Vector3.ZERO, 500, 30)

	# Agricultural Rice Paddies (placed cleanly at x = 350 & 510, z = -256..-282)
	var rice_path := "res://assets/models/citadel/citadel_rice_field.glb"
	for rz_off in [-256.0, -270.0, -284.0]:
		_spawn_structure("rice_field", rice_path, Vector3(352.0, base_y, rz_off), 0.0, Vector3(1.0, 1.0, 1.0), Vector3.ZERO, 300, 15)
		_spawn_structure("rice_field", rice_path, Vector3(508.0, base_y, rz_off), 0.0, Vector3(1.0, 1.0, 1.0), Vector3.ZERO, 300, 15)

	# West Craft & Cavalry (x = 386, strictly clear of x=374 road and Inner Keep x=398)
	var forge_path := "res://assets/models/citadel/citadel_forge_l.glb"
	_spawn_structure("forge_l", forge_path, Vector3(386.0, base_y, -264.0), 0.0, Vector3(1.12, 1.12, 1.12), Vector3(5.0, 5.0, 4.5), 900, 75)
	_spawn_structure("forge_l", forge_path, Vector3(386.0, base_y, -282.0), 0.0, Vector3(1.12, 1.12, 1.12), Vector3(5.0, 5.0, 4.5), 900, 75)
	if _night_fires != null:
		_night_fires.register_fire_source("citadel_forge", Vector3(386.0, base_y + 2.5, -266.0), base_y, 8.0, 1.1, true)

	var stable_path := "res://assets/models/citadel/citadel_stable_l.glb"
	_spawn_structure("stable_l", stable_path, Vector3(386.0, base_y, -302.0), 0.0, Vector3(1.15, 1.15, 1.15), Vector3(5.0, 4.5, 4.5), 850, 65)
	_spawn_structure("stable_l", stable_path, Vector3(386.0, base_y, -318.0), 0.0, Vector3(1.15, 1.15, 1.15), Vector3(5.0, 4.5, 4.5), 850, 65)

	# East Military & Sacred (x = 474 & x = 502, clear of x=486 road)
	var b_path := "res://assets/models/citadel/citadel_barracks_u.glb"
	for bz in [-264.0, -282.0, -300.0]:
		_spawn_structure("barracks_u", b_path, Vector3(502.0, base_y, bz), -PI * 0.5, Vector3(1.12, 1.12, 1.12), Vector3(5.5, 5.0, 5.0), 950, 70)

	_spawn_structure("altar", "res://assets/models/citadel/citadel_altar.glb",
		Vector3(474.0, base_y, -316.0), 0.0, Vector3(1.2, 1.2, 1.2), Vector3(6.0, 8.0, 6.0), 1400, 180)
	if _night_fires != null:
		_night_fires.register_fire_source("citadel_altar", Vector3(474.0, base_y + 5.0, -316.0), base_y, 11.0, 1.35, true)

	var tall_path := "res://assets/models/citadel/citadel_watchtower_tall.glb"
	for tp in [Vector3(474.0, base_y, -254.0), Vector3(410.0, base_y, -264.0), Vector3(450.0, base_y, -264.0)]:
		_spawn_structure("watchtower_tall", tall_path, tp, 0.0, Vector3(1.12, 1.12, 1.12), Vector3(3.2, 15.0, 3.2), 800, 75)

	var cat_path := "res://assets/models/citadel/citadel_catapult.glb"
	for cp in [Vector3(452.0, base_y, -194.0), Vector3(408.0, base_y, -194.0)]:
		_spawn_structure("catapult", cat_path, cp, 0.0, Vector3(1.15, 1.15, 1.15), Vector3.ZERO, 450, 45)

	var well_path := "res://assets/models/citadel/citadel_well.glb"
	for wp in [Vector3(414.0, base_y, -210.0), Vector3(446.0, base_y, -210.0)]:
		_spawn_structure("well", well_path, wp, 0.0, Vector3(1.1, 1.1, 1.1), Vector3.ZERO, 300, 10)

	var tent_red_path := "res://assets/models/citadel/citadel_tent_red.glb"
	for trp in [Vector3(474.0, base_y, -270.0), Vector3(474.0, base_y, -286.0)]:
		_spawn_structure("tent", tent_red_path, trp, 0.0, Vector3(1.15, 1.15, 1.15), Vector3.ZERO, 350, 20)

	# 5. OUTER PLATEAU OUTPOSTS (white tents, 2 tall towers, lush trees)
	var tent_white_path := "res://assets/models/citadel/citadel_tent_white.glb"
	for twp in [
		Vector3(368.0, base_y, -152.0), Vector3(356.0, base_y, -148.0), Vector3(376.0, base_y, -142.0),
		Vector3(496.0, base_y, -158.0), Vector3(510.0, base_y, -154.0), Vector3(488.0, base_y, -148.0),
		Vector3(308.0, base_y, -236.0), Vector3(308.0, base_y, -252.0),
		Vector3(552.0, base_y, -236.0), Vector3(552.0, base_y, -252.0),
	]:
		_spawn_structure("tent_white", tent_white_path, twp, 0.0, Vector3(1.25, 1.25, 1.25), Vector3.ZERO, 350, 20)

	_spawn_structure("outer_tall_tower", tall_path, Vector3(360.0, base_y, -138.0), 0.0, Vector3(1.15, 1.15, 1.15), Vector3(3.2, 15.0, 3.2), 800, 75)
	_spawn_structure("outer_tall_tower", tall_path, Vector3(516.0, base_y, -148.0), 0.0, Vector3(1.15, 1.15, 1.15), Vector3(3.2, 15.0, 3.2), 800, 75)

	# 6. LUSH TREES & BUSHES (strictly off roads & walls via _is_inside_clear!)
	_scatter_citadel_greenery(base_y)


func _build_deep_center_lake(base_y: float) -> void:
	# Water plane at y = 18.45m (0.55m below courtyard 19m) spanning the 2.5m-deep carved basin
	var water_mesh := PlaneMesh.new()
	water_mesh.size = Vector2(25.0, 19.5)
	water_mesh.subdivide_width = 8
	water_mesh.subdivide_depth = 8

	var wmat: Material = null
	var sh := load("res://assets/shaders/water_medieval.gdshader") as Shader
	if sh != null:
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter("deep_color", Color(0.08, 0.24, 0.30))
		sm.set_shader_parameter("shallow_color", Color(0.24, 0.44, 0.38))
		sm.set_shader_parameter("water_alpha", 0.90)
		wmat = sm
	else:
		var fallback := StandardMaterial3D.new()
		fallback.albedo_color = Color(0.14, 0.38, 0.42, 0.88)
		fallback.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fallback.roughness = 0.15
		wmat = fallback

	var water_mi := MeshInstance3D.new()
	water_mi.name = "CitadelCenterWater"
	water_mi.mesh = water_mesh
	water_mi.material_override = wmat
	water_mi.position = Vector3(430.0, base_y - 0.55, -242.0)
	water_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water_mi)

	# Natural boulders, river rocks, reeds & grass tufts ringing the recessed shoreline
	var rng := RandomNumberGenerator.new()
	rng.seed = 430242
	var shore_buckets: Dictionary = {}
	var boulders := ["res://assets/models/rock_boulder_v1.glb", "res://assets/models/rock_boulder_v2.glb", "res://assets/models/rock_boulder_v3.glb", "res://assets/models/river_rock.glb"]
	for i in range(28):
		var a := float(i) * TAU / 28.0 + rng.randf_range(-0.08, 0.08)
		var rx := 12.6 + rng.randf_range(-0.7, 0.8)
		var rz := 9.8 + rng.randf_range(-0.6, 0.7)
		var px := 430.0 + cos(a) * rx
		var pz := -242.0 + sin(a) * rz
		var py := _tgen.cached_height_at(px, pz) if _tgen != null else base_y - 0.3
		var bpath: String = boulders[i % boulders.size()]
		var sc := rng.randf_range(0.55, 1.05)
		shore_buckets.get_or_add(bpath, []).append(Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3(sc, sc * 0.8, sc)), Vector3(px, py - 0.15, pz)))
		if i % 2 == 0:
			var rpx := 430.0 + cos(a) * (rx - 0.9)
			var rpz := -242.0 + sin(a) * (rz - 0.8)
			var rpy := _tgen.cached_height_at(rpx, rpz) if _tgen != null else base_y - 0.5
			shore_buckets.get_or_add("res://assets/models/reeds.glb", []).append(Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * rng.randf_range(1.0, 1.4)), Vector3(rpx, rpy, rpz)))
		if i % 3 == 0:
			var bpx := 430.0 + cos(a) * (rx + 1.4)
			var bpz := -242.0 + sin(a) * (rz + 1.2)
			shore_buckets.get_or_add("res://assets/models/deco_bush.glb", []).append(Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.85, 1.2)), Vector3(bpx, base_y, bpz)))

	_spawn_multimesh_buckets(shore_buckets, "LakeShore")


func _scatter_citadel_greenery(base_y: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261230
	var tree_buckets: Dictionary = {}
	var big_trees := [
		"res://assets/models/tree_oak_v1.glb",
		"res://assets/models/tree_oak_v2.glb",
		"res://assets/models/tree_birch_v1.glb",
		"res://assets/models/tree_birch_v2.glb",
		"res://assets/models/tree_spruce_v1.glb",
		"res://assets/models/tree_spruce_v2.glb",
	]

	# A. Park trees & grass tufts surrounding the Center Lake (strictly off road!)
	for i in range(18):
		var a := float(i) * TAU / 18.0
		var lx := 430.0 + cos(a) * 17.5
		var lz := -242.0 + sin(a) * 14.5
		if _dist_to_roads(Vector2(lx, lz)) < 1.8:
			continue
		var tm: String = big_trees[i % 4]
		tree_buckets.get_or_add(tm, []).append(Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * rng.randf_range(1.0, 1.28)), Vector3(lx, base_y - 0.05, lz)))
		tree_buckets.get_or_add("res://assets/models/deco_grass.glb", []).append(Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * rng.randf_range(1.1, 1.5)), Vector3(lx + 1.2, base_y, lz + 1.0)))

	# B. Neat avenue shade trees strictly outside the road shoulder (road half-width 8.5 -> place at +-11.2m)
	for tz in [-176.0, -190.0, -212.0, -224.0, -260.0, -272.0]:
		for tx in [418.8, 441.2]:
			if _dist_to_roads(Vector2(tx, tz)) < 1.5:
				continue
			var m: String = big_trees[int(absf(tz)) % 4]
			tree_buckets.get_or_add(m, []).append(Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * rng.randf_range(1.0, 1.26)), Vector3(tx, base_y - 0.05, tz)))
			tree_buckets.get_or_add("res://assets/models/deco_bush.glb", []).append(Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.85, 1.15)), Vector3(tx + (1.2 if tx < 430.0 else -1.2), base_y, tz)))

	# C. Dense trees, bushes & grass clumps across all open lawn zones (strictly checked against roads, houses, lake & walls)
	for _k in range(140):
		var gx := rng.randf_range(330.0, 530.0)
		var gz := rng.randf_range(-348.0, -172.0)
		if not _is_inside_clear(gx, gz, 2.8, 12.0):
			continue
		# Avoid overlapping placed buildings
		var near_b := false
		for s in structures:
			var sp: Vector3 = s["pos"]
			if Vector2(gx - sp.x, gz - sp.z).length() < 6.8:
				near_b = true
				break
		if near_b:
			continue
		var tm2: String = big_trees[rng.randi() % big_trees.size()]
		tree_buckets.get_or_add(tm2, []).append(Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.95, 1.32)), Vector3(gx, base_y - 0.05, gz)))
		tree_buckets.get_or_add("res://assets/models/deco_bush.glb", []).append(Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.85, 1.25)), Vector3(gx + rng.randf_range(-1.8, 1.8), base_y, gz + rng.randf_range(-1.8, 1.8))))
		for _gi in range(3):
			tree_buckets.get_or_add("res://assets/models/deco_grass.glb", []).append(Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * rng.randf_range(1.0, 1.45)), Vector3(gx + rng.randf_range(-2.6, 2.6), base_y, gz + rng.randf_range(-2.6, 2.6))))

	# D. Outer plateau forest outside the curtain walls
	for _i in range(160):
		var ang := rng.randf_range(0.0, TAU)
		var rad_scale := rng.randf_range(0.74, 0.96)
		var ox := CitadelTerrain.CENTER.x + cos(ang) * CitadelTerrain.RX * rad_scale
		var oz := CitadelTerrain.CENTER.y + sin(ang) * CitadelTerrain.RZ * rad_scale
		if Vector2((ox - CitadelTerrain.CENTER.x) / 115.0, (oz - CitadelTerrain.CENTER.y) / 99.0).length() < 1.0:
			continue
		if CitadelTerrain.ramp_closest(Vector2(ox, oz)).x < 24.0:
			continue
		if absf(oz - (-148.0)) < 16.0 and (absf(ox - 368.0) < 20.0 or absf(ox - 492.0) < 20.0):
			continue
		var mpath: String = big_trees[rng.randi() % big_trees.size()]
		var sc := rng.randf_range(1.0, 1.42)
		tree_buckets.get_or_add(mpath, []).append(Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * sc), Vector3(ox, base_y - 0.05, oz)))
		if rng.randf() < 0.75:
			tree_buckets.get_or_add("res://assets/models/deco_bush.glb", []).append(Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.9, 1.3)), Vector3(ox + rng.randf_range(-2.4, 2.4), base_y, oz + rng.randf_range(-2.4, 2.4))))

	_spawn_multimesh_buckets(tree_buckets, "CitadelGreen")


func _spawn_multimesh_buckets(buckets: Dictionary, prefix: String) -> void:
	for mpath in buckets.keys():
		var xfs: Array = buckets[mpath]
		if xfs.is_empty():
			continue
		var inst := _load_and_reskin(str(mpath))
		if inst == null:
			continue
		var mesh := _extract_merged_mesh(inst)
		inst.queue_free()
		if mesh == null:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = xfs.size()
		for idx in range(xfs.size()):
			mm.set_instance_transform(idx, xfs[idx])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_%s" % [prefix, str(mpath).get_file().get_basename()]
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


static func _extract_merged_mesh(root: Node) -> ArrayMesh:
	var st_list: Array[MeshInstance3D] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and (cur as MeshInstance3D).mesh != null:
			st_list.append(cur as MeshInstance3D)
		for ch in cur.get_children():
			stack.append(ch)
	if st_list.is_empty():
		return null
	var am := ArrayMesh.new()
	for mi in st_list:
		var m := mi.mesh
		for s_idx in range(m.get_surface_count()):
			var arrs := m.surface_get_arrays(s_idx)
			var mat := mi.get_active_material(s_idx)
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
			if mat != null:
				am.surface_set_material(am.get_surface_count() - 1, mat)
	return am


func _spawn_wall_between(a: Vector2, b: Vector2, y: float, h_scale: float, hp: int) -> void:
	var seg := b - a
	var seg_len := seg.length()
	if seg_len < 1.5:
		return
	var mid := (a + b) * 0.5
	var yaw := atan2(-seg.y, seg.x)
	_spawn_structure("wall", "res://assets/models/citadel/citadel_wall_segment.glb",
		Vector3(mid.x, y, mid.y), yaw, Vector3(seg_len, h_scale, 1.0), Vector3(seg_len, 5.5 * h_scale, 2.1), hp, 20)


func _spawn_structure(kind: String, model_path: String, pos: Vector3, yaw: float, sc: Vector3, col_box: Vector3, hp: int, gold: int) -> void:
	var node := _load_and_reskin(model_path)
	if node == null:
		return
	node.position = pos
	node.rotation.y = yaw
	node.scale = sc

	if kind == "gatehouse":
		for sx in [-6.8, 6.8]:
			var sb := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var bx := BoxShape3D.new()
			bx.size = Vector3(5.0, 10.0, 5.0)
			cs.shape = bx
			sb.position = Vector3(sx, 5.0, 0.0)
			sb.add_child(cs)
			node.add_child(sb)
	elif col_box != Vector3.ZERO:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(col_box.x / maxf(0.01, sc.x), col_box.y / maxf(0.01, sc.y), col_box.z / maxf(0.01, sc.z))
		cs.shape = bx
		sb.position = Vector3(0.0, bx.size.y * 0.5, 0.0)
		sb.add_child(cs)
		node.add_child(sb)

	add_child(node)
	_add_tower_lights(kind, pos, sc)
	var sid := _next_id
	_next_id += 1
	structures.append({
		"id": sid,
		"kind": kind,
		"hp": hp,
		"max_hp": hp,
		"gold": gold,
		"pos": pos,
		"radius": maxf(col_box.x, col_box.z) * 0.5,
		"node": node,
		"alive": true,
	})


func take_damage(sid: int, dmg: int) -> bool:
	for s in structures:
		if int(s["id"]) == sid and bool(s["alive"]):
			s["hp"] = maxi(0, int(s["hp"]) - dmg)
			if str(s["kind"]) == "main_hall":
				main_hall_hp = int(s["hp"])
			if int(s["hp"]) <= 0:
				s["alive"] = false
				var n: Node3D = s["node"]
				if n != null and is_instance_valid(n):
					n.visible = false
					for ch in n.get_children():
						if ch is StaticBody3D:
							ch.set_deferred("collision_layer", 0)
							ch.set_deferred("collision_mask", 0)
				structure_destroyed.emit(str(s["kind"]), s["pos"], int(s["gold"]))
				if str(s["kind"]) == "main_hall" and not conquered:
					conquered = true
					main_hall_destroyed.emit()
				return true
			return false
	return false


func _add_tower_lights(kind: String, pos: Vector3, sc: Vector3) -> void:
	if kind in LAMP_KINDS:
		# Den ben trong moi thap canh (ngang cua so khe ten)
		if _night_fires != null:
			_night_fires.register_fire_source("cit_lamp_%d" % _next_id, pos + Vector3(0.0, 4.6 * sc.y, 0.0), pos.y, 7.0, 1.0, false)
	elif kind in BEACON_KINDS:
		var top := pos + Vector3(0.0, 12.0 * sc.y, 0.0)
		if _night_fires != null:
			_night_fires.register_fire_source("cit_beacon_%d" % _next_id, top, pos.y, 13.0, 1.6, true)
		# Chum tia sang hai hai dang xoay quanh dinh thap
		var pivot := Node3D.new()
		pivot.position = top
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = Color(1.0, 0.82, 0.45, 0.0)
		for sgn in [1.0, -1.0]:
			var cone := CylinderMesh.new()
			cone.top_radius = 0.15
			cone.bottom_radius = 3.6
			cone.height = 34.0
			cone.radial_segments = 12
			var mi := MeshInstance3D.new()
			mi.mesh = cone
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.rotation_degrees = Vector3(0.0, 0.0, 90.0 * sgn)
			mi.position = Vector3(17.0 * sgn, 0.0, 0.0)
			pivot.add_child(mi)
		pivot.visible = false
		add_child(pivot)
		_beacons.append(pivot)
		_beacon_mats.append(mat)
		set_process(true)


func _process(delta: float) -> void:
	if _beacons.is_empty():
		return
	_beacon_t += delta
	var dn := 0.0
	var par := get_parent()
	if par != null and par.get("_day_night") != null:
		dn = DayNight.night_factor(fposmod(float(par._day_night.t), 1.0))
	for i in range(_beacons.size()):
		var b := _beacons[i]
		b.visible = dn > 0.05
		b.rotation.y = _beacon_t * 0.8 + float(i) * 1.7
		_beacon_mats[i].albedo_color.a = 0.11 * dn
