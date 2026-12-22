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

	var store: Node3D = load(dir + "/ore_storage.gd").new()
	add_child(store)
	var label := Label.new()
	label.text = "Đá: 0   Quặng sắt: 0"
	add_child(label)
	store.changed.connect(func(_k: String, _n: int) -> void:
		label.text = "Đá: %d   Quặng sắt: %d" % [store.stored["stone"], store.stored["iron_ore"]])

	for data in [["stone", 40, Vector3(-7, 0, 1)], ["stone", 40, Vector3(-6, 0, 6)],
			["iron_ore", 30, Vector3(7, 0, 2)], ["iron_ore", 30, Vector3(5, 0, 7)]]:
		var rock: Node3D = load(dir + "/mineable_rock.gd").new()
		rock.kind = data[0]
		rock.amount = data[1]
		rock.position = data[2]
		add_child(rock)

	var man: CharacterBody3D = load(dir + "/miner.gd").new()
	man.position = Vector3(2, 0, -3)
	add_child(man)
