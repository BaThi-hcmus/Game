extends Node3D
## Kho gỗ: nhận gỗ, hiện đống củi theo mức đầy.

signal changed(stored: int, capacity: int)

@export var capacity: int = 200
var stored: int = 0
var _stacks: Array[Node3D] = []

func _ready() -> void:
	add_to_group("wood_storages")
	var dir: String = get_script().resource_path.get_base_dir()
	var model: Node3D = (load(dir + "/wood_storage.glb") as PackedScene).instantiate()
	add_child(model)
	for i in range(1, 6):
		_stacks.append(model.find_child("stack_%d" % i, true, false))
	_refresh()

## Trả về số gỗ thực sự nhận được.
func deposit(amount: int) -> int:
	var got: int = clampi(amount, 0, capacity - stored)
	stored += got
	_refresh()
	changed.emit(stored, capacity)
	return got

func _refresh() -> void:
	var levels: int = ceili(5.0 * stored / maxi(capacity, 1))
	for i in _stacks.size():
		_stacks[i].visible = i < levels
