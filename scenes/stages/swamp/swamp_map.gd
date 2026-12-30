extends Node3D

@export var mud_drained: bool = false

var _mud_mesh: MeshInstance3D = null


func _ready() -> void:
	_build_ground_and_collision()
	_build_zones()
	_build_environment_scatter()
	_build_perimeter_cliffs()


func _build_ground_and_collision() -> void:
	# Large outer terrain base (300x300m) so no grey void is visible
	var outer := MeshInstance3D.new()
	outer.name = "OuterGround"
	var outer_plane := PlaneMesh.new()
	outer_plane.size = Vector2(300.0, 300.0)
	var outer_mat := StandardMaterial3D.new()
	outer_mat.albedo_color = Color(0.18, 0.24, 0.16)
	outer_mat.roughness = 0.95
	outer_plane.material = outer_mat
	outer.mesh = outer_plane
	outer.position = Vector3(0.0, -0.05, 0.0)
	add_child(outer)

	# Playable 80x80m ground + StaticBody3D floor collider
	var ground := MeshInstance3D.new()
	ground.name = "DryGround"
	var plane := PlaneMesh.new()
	plane.size = Vector2(80.0, 80.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.36, 0.20)
	mat.roughness = 0.92
	plane.material = mat
	ground.mesh = plane
	add_child(ground)

	var body := StaticBody3D.new()
	body.name = "GroundCollider"
	body.collision_layer = 1
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(300.0, 1.0, 300.0)
	col.shape = box
	col.position = Vector3(0.0, -0.5, 0.0)
	body.add_child(col)
	add_child(body)


func _build_zones() -> void:
	# Bến thuyền: x -10..10, z 30..40
	_add_zone_box("DockZone", Vector3(0.0, 0.04, 35.0), Vector3(20.0, 0.08, 10.0), Color(0.38, 0.27, 0.16), 0.85)
	_place_glb("res://assets/models/bridge_wood.glb", Vector3(0.0, 0.05, 37.5), 0.0, 1.6)
	_place_glb("res://assets/models/camp_banner.glb", Vector3(-6.0, 0.0, 33.0), 0.2, 1.2)
	_place_glb("res://assets/models/lantern_post.glb", Vector3(6.0, 0.0, 33.0), 0.0, 1.1)
	_place_glb("res://assets/models/barrel.glb", Vector3(-4.5, 0.0, 36.5), 0.4, 1.0)
	_place_glb("res://assets/models/crate.glb", Vector3(4.5, 0.0, 36.5), -0.3, 1.0)

	# Đầm bùn: x -20..15, z -20..20
	_mud_mesh = _add_zone_box("MudZone", Vector3(-2.5, 0.015, 0.0), Vector3(35.0, 0.03, 40.0), Color(0.18, 0.14, 0.10), 0.28)

	# Rừng tre: x -40..-22, z -30..30
	_add_zone_box("BambooZone", Vector3(-31.0, 0.01, 0.0), Vector3(18.0, 0.02, 60.0), Color(0.16, 0.30, 0.14), 0.95)

	# Bãi đá: x 18..34, z -8..16
	_add_zone_box("RocksZone", Vector3(26.0, 0.01, 4.0), Vector3(16.0, 0.02, 24.0), Color(0.38, 0.38, 0.36), 0.9)

	# Gò thợ rèn: tâm (0, -32), bán kính 6
	var mound := MeshInstance3D.new()
	mound.name = "BlacksmithMound"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 5.5
	cyl.bottom_radius = 6.5
	cyl.height = 0.45
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.34, 0.31, 0.22)
	mat.roughness = 0.9
	cyl.material = mat
	mound.mesh = cyl
	mound.position = Vector3(0.0, 0.2, -32.0)
	add_child(mound)
	_place_glb("res://assets/models/camp_fire.glb", Vector3(1.8, 0.35, -33.0), 0.0, 1.0)
	_place_glb("res://assets/models/torch_post.glb", Vector3(-2.5, 0.35, -30.5), 0.0, 1.0)

	# Đập gỗ mục: (30, -28)
	_place_glb("res://assets/models/bridge_wood.glb", Vector3(30.0, 0.1, -28.0), 0.6, 1.5, "RottenDam")
	_place_glb("res://assets/models/fallen_log_bridge.glb", Vector3(28.0, 0.0, -26.5), -0.4, 1.2)

	# Đống xác thú: (-21, 0)
	_place_glb("res://assets/models/bone_pile.glb", Vector3(-21.0, 0.0, 0.0), 0.3, 1.6, "CarcassPile")
	_place_glb("res://assets/models/skull_pole.glb", Vector3(-21.8, 0.0, -1.0), 0.5, 1.2)


func _build_environment_scatter() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261226

	# Rừng tre (reeds + tree + deco_bush)
	for i in range(48):
		var bx := rng.randf_range(-38.5, -23.5)
		var bz := rng.randf_range(-28.0, 28.0)
		var model := "res://assets/models/reeds.glb" if i % 2 == 0 else "res://assets/models/tree.glb"
		if i % 5 == 0:
			model = "res://assets/models/deco_bush.glb"
		_place_glb(model, Vector3(bx, 0.0, bz), rng.randf_range(0.0, TAU), rng.randf_range(0.9, 1.45))

	# Đầm bùn (reeds + dead trees + river rocks + logs)
	for i in range(28):
		var mx := rng.randf_range(-19.0, 14.0)
		var mz := rng.randf_range(-19.0, 19.0)
		var model := "res://assets/models/reeds.glb"
		if i % 6 == 0:
			model = "res://assets/models/tree_dead.glb"
		elif i % 4 == 0:
			model = "res://assets/models/deco_log.glb"
		elif i % 3 == 0:
			model = "res://assets/models/river_rock.glb"
		_place_glb(model, Vector3(mx, 0.0, mz), rng.randf_range(0.0, TAU), rng.randf_range(0.8, 1.3))

	# Bãi đá (rock_big, rock_cluster, rock)
	for i in range(18):
		var rx := rng.randf_range(19.0, 33.0)
		var rz := rng.randf_range(-7.0, 15.0)
		var model := "res://assets/models/rock_cluster.glb" if i % 3 == 0 else ("res://assets/models/rock_big.glb" if i % 2 == 0 else "res://assets/models/rock.glb")
		_place_glb(model, Vector3(rx, 0.0, rz), rng.randf_range(0.0, TAU), rng.randf_range(0.9, 1.5))


func _build_perimeter_cliffs() -> void:
	for x in range(-44, 48, 10):
		_place_glb("res://assets/models/cliff_segment.glb", Vector3(float(x), 0.0, -45.0), 0.0, 1.8)
		_place_glb("res://assets/models/tree_pine.glb", Vector3(float(x) + 3.0, 0.0, -49.0), 0.3, 1.6)
	for z in range(-40, 44, 10):
		_place_glb("res://assets/models/cliff_segment.glb", Vector3(-45.0, 0.0, float(z)), PI * 0.5, 1.8)
		_place_glb("res://assets/models/cliff_segment.glb", Vector3(45.0, 0.0, float(z)), -PI * 0.5, 1.8)
	_place_glb("res://assets/models/mountain_peak.glb", Vector3(-55.0, 0.0, -55.0), 0.2, 2.2)
	_place_glb("res://assets/models/mountain_peak.glb", Vector3(55.0, 0.0, -55.0), -0.4, 2.4)


func _add_zone_box(node_name: String, pos: Vector3, size: Vector3, color: Color, roughness: float = 0.85) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var box := BoxMesh.new()
	box.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	box.material = mat
	mi.mesh = box
	mi.position = pos
	add_child(mi)
	return mi


func _place_glb(glb_path: String, pos: Vector3, yaw: float = 0.0, scale_f: float = 1.0, custom_name: String = "") -> Node3D:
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
	inst.position = pos
	inst.rotation.y = yaw
	inst.scale = Vector3.ONE * scale_f
	add_child(inst)
	return inst


func set_mud_drained(drained: bool) -> void:
	mud_drained = drained
	if _mud_mesh != null:
		var mat := (_mud_mesh.mesh as BoxMesh).material as StandardMaterial3D
		if mat != null:
			mat.albedo_color = Color(0.32, 0.29, 0.20) if drained else Color(0.18, 0.14, 0.10)
			mat.roughness = 0.9 if drained else 0.28
