extends Node3D
## Cây có trữ lượng gỗ. Cạn thì đổi sang gốc cây.

@export var wood: int = 40
var _alive: Node3D
var _stump: Node3D

func _ready() -> void:
	add_to_group("trees")
	var dir: String = get_script().resource_path.get_base_dir()
	_alive = (load(dir + "/resource_tree.glb") as PackedScene).instantiate()
	_stump = (load(dir + "/resource_tree_depleted.glb") as PackedScene).instantiate()
	add_child(_alive)
	add_child(_stump)
	_stump.visible = false

func take(amount: int) -> int:
	var got: int = mini(amount, wood)
	wood -= got
	if wood <= 0:
		_alive.visible = false
		_stump.visible = true
		remove_from_group("trees")
	return got
