extends Node3D
## Cảnh chạy thử: mở demo.tscn rồi nhấn F6.

func _ready() -> void:
	var dir: String = get_script().resource_path.get_base_dir()
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 12, -13)
	cam.look_at(Vector3(0, 0, 1))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 150, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.36, 0.52, 0.28)
	plane.material = mat
	ground.mesh = plane
	add_child(ground)

	var store: Node3D = load(dir + "/wood_storage.gd").new()
	add_child(store)
	var label := Label.new()
	label.text = "Gỗ: 0 / %d" % store.capacity
	add_child(label)
	store.changed.connect(func(s: int, c: int) -> void: label.text = "Gỗ: %d / %d" % [s, c])

	for pos in [Vector3(-7, 0, 1), Vector3(-6, 0, 6), Vector3(7, 0, 3), Vector3(5, 0, 7), Vector3(0, 0, 8)]:
		var t: Node3D = load(dir + "/choppable_tree.gd").new()
		t.position = pos
		add_child(t)

	var man: CharacterBody3D = load(dir + "/woodcutter.gd").new()
	man.position = Vector3(2, 0, -3)
	add_child(man)
