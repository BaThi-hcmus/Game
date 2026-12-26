extends GutTest


func test_ac02_1_diagonal_move_6m_in_1s() -> void:
	var vel := General.move_vector(Vector2(1.0, -1.0))
	assert_almost_eq(vel.length(), 6.0, 0.01, "AC02.1: Diagonal speed is 6 m/s")
	var pos := Vector3.ZERO
	var dt := 1.0 / 60.0
	for i in range(60):
		pos += vel * dt
	assert_almost_eq(pos.length(), 6.0, 0.1, "AC02.1: Moves 6m in 1s within 0.1m tolerance")


func test_ac02_2_wall_blocks_movement() -> void:
	var root := Node3D.new()
	add_child_autofree(root)

	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	var floor_shape := CollisionShape3D.new()
	var fbox := BoxShape3D.new()
	fbox.size = Vector3(50.0, 1.0, 50.0)
	floor_shape.shape = fbox
	floor_body.add_child(floor_shape)
	floor_body.position = Vector3(0, -0.5, 0)
	root.add_child(floor_body)

	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var wall_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10.0, 4.0, 1.0)
	wall_shape.shape = box
	wall.add_child(wall_shape)
	wall.position = Vector3(0, 2, -2.0)
	root.add_child(wall)

	var gen_scene := load("res://scenes/general/general.tscn") as PackedScene
	var gen := gen_scene.instantiate() as General
	gen.position = Vector3(0, 0, -1.0)
	root.add_child(gen)

	var dt := 1.0 / 60.0
	for i in range(180):
		gen.step_move(Vector2(0, -1), dt)

	assert_gt(gen.global_position.z, -1.6, "AC02.2: General does not pass through wall at z=-2.0")


func test_ac03_3_attack_cooldown_ignores_early_press() -> void:
	var gen := General.new()
	add_child_autofree(gen)
	var candidates := [{"id": 1, "position": Vector3(0, 0, -1.5), "radius": 0.4, "hp": 80, "type": CombatRules.UnitType.INFANTRY}]

	var first := gen.try_attack(Vector3.FORWARD, candidates)
	assert_eq(first, 1, "First attack hits target 1")

	gen._physics_process(0.5)
	gen.global_position = Vector3.ZERO
	gen.velocity = Vector3.ZERO
	var second := gen.try_attack(Vector3.FORWARD, candidates)
	assert_eq(second, -1, "AC03.3: Attack at 0.5s is ignored due to 0.8s cooldown")

	gen._physics_process(0.31)
	gen.global_position = Vector3.ZERO
	gen.velocity = Vector3.ZERO
	var third := gen.try_attack(Vector3.FORWARD, candidates)
	assert_eq(third, 1, "Attack after 0.8s cooldown succeeds")
