extends Node3D
## Kho chung cho đá và quặng sắt, mỗi loại có sức chứa riêng.

signal changed(kind: String, stored: int)

@export var capacity: int = 200
var stored: Dictionary = {"stone": 0, "iron_ore": 0}
var _model: Node3D

func _ready() -> void:
	add_to_group("ore_storages")
	var dir: String = get_script().resource_path.get_base_dir()
	_model = (load(dir + "/ore_storage.glb") as PackedScene).instantiate()
	add_child(_model)
	_refresh("stone")
	_refresh("iron_ore")

func space(kind: String) -> int:
	return capacity - int(stored[kind])

## Trả về số lượng thực sự nhận được.
func deposit(kind: String, n: int) -> int:
	var got: int = clampi(n, 0, space(kind))
	stored[kind] += got
	_refresh(kind)
	changed.emit(kind, stored[kind])
	return got

func _refresh(kind: String) -> void:
	var prefix: String = "stone" if kind == "stone" else "iron"
	var levels: int = ceili(5.0 * int(stored[kind]) / maxi(capacity, 1))
	for i in 5:
		(_model.find_child("%s_%d" % [prefix, i + 1], true, false) as Node3D).visible = i < levels
