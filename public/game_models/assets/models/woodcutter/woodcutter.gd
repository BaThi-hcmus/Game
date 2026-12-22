extends CharacterBody3D
## Tiều phu tự động: tìm cây -> chặt -> vác về kho -> lặp lại.

enum State { SEEK, TO_TREE, CHOP, TO_STORE }

@export var speed: float = 3.5
@export var carry_max: int = 20
@export var seconds_per_wood: float = 0.5
@export var chop_range: float = 1.0

var state: State = State.SEEK
var carried: int = 0
var _tree: Node3D
var _store: Node3D
var _timer: float = 0.0
var _anim: AnimationPlayer
var _bundle: Node3D

func _ready() -> void:
	var dir: String = get_script().resource_path.get_base_dir()
	var model: Node3D = (load(dir + "/woodcutter.glb") as PackedScene).instantiate()
	add_child(model)
	_anim = model.find_child("AnimationPlayer", true, false)
	for anim_name in _anim.get_animation_list():
		_anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
	_bundle = model.find_child("carry", true, false)
	_bundle.visible = false
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	add_child(shape)

func _physics_process(delta: float) -> void:
	velocity = Vector3.ZERO
	match state:
		State.SEEK:
			_play("idle")
			_tree = _nearest("trees")
			if carried >= carry_max or (_tree == null and carried > 0):
				state = State.TO_STORE
			elif _tree != null:
				state = State.TO_TREE
		State.TO_TREE:
			if not is_instance_valid(_tree) or not _tree.is_in_group("trees"):
				state = State.SEEK
			elif _walk_to(_tree.global_position, chop_range, "walk" if carried == 0 else "carry_walk"):
				_timer = 0.0
				state = State.CHOP
		State.CHOP:
			_chop(delta)
		State.TO_STORE:
			_deliver()
	move_and_slide()

func _chop(delta: float) -> void:
	if not is_instance_valid(_tree) or not _tree.is_in_group("trees"):
		state = State.SEEK
		return
	_play("chop")
	_timer += delta
	while _timer >= seconds_per_wood and carried < carry_max:
		_timer -= seconds_per_wood
		carried += _tree.take(1)
	if carried >= carry_max:
		state = State.TO_STORE

func _deliver() -> void:
	_bundle.visible = carried > 0
	_store = _nearest("wood_storages")
	if _store == null:
		_play("idle")
		return
	# Điểm trả hàng nằm trước cửa kho (-Z của kho).
	var drop: Vector3 = _store.to_global(Vector3(0, 0, -2.0))
	if _walk_to(drop, 0.2, "carry_walk"):
		carried -= _store.deposit(carried)
		if carried == 0:
			_bundle.visible = false
			state = State.SEEK
		else:
			_play("idle")  # kho đầy, đứng chờ

## Đi thẳng tới đích; trả về true khi đã tới.
func _walk_to(target: Vector3, stop: float, anim_name: String) -> bool:
	var to: Vector3 = target - global_position
	to.y = 0.0
	if to.length() > 0.01:
		look_at(global_position + to, Vector3.UP)
	if to.length() <= stop:
		return true
	_play(anim_name)
	velocity = to.normalized() * speed
	return false

func _nearest(group: String) -> Node3D:
	var best: Node3D = null
	for node: Node3D in get_tree().get_nodes_in_group(group):
		if best == null or global_position.distance_squared_to(node.global_position) < global_position.distance_squared_to(best.global_position):
			best = node
	return best

func _play(anim_name: String) -> void:
	if _anim.current_animation != anim_name:
		_anim.play(anim_name, 0.15)
