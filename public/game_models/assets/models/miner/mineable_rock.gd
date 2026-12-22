extends Node3D
## Mỏ đá hoặc mỏ sắt có trữ lượng.

@export_enum("stone", "iron_ore") var kind: String = "stone"
@export var amount: int = 40
var _full: Node3D
var _empty: Node3D

func _ready() -> void:
	add_to_group("ore_nodes")
	var dir: String = get_script().resource_path.get_base_dir()
	var base: String = dir + ("/resource_rock" if kind == "stone" else "/resource_iron")
	_full = (load(base + ".glb") as PackedScene).instantiate()
	_empty = (load(base + "_depleted.glb") as PackedScene).instantiate()
	add_child(_full)
	add_child(_empty)
	_empty.visible = false

func take(n: int) -> int:
	var got: int = mini(n, amount)
	amount -= got
	if amount <= 0:
		_full.visible = false
		_empty.visible = true
		remove_from_group("ore_nodes")
	return got
