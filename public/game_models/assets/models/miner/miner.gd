extends CharacterBody3D
## Thợ mỏ tự động: tìm mỏ -> đào -> vác về kho -> lặp lại.
## Mỗi chuyến chỉ chở một loại.

enum State { SEEK, TO_ROCK, MINE, TO_STORE }

@export var speed: float = 3.2
@export var carry_max: int = 20
@export var seconds_per_ore: float = 0.5
@export var mine_range: float = 1.5

var state: State = State.SEEK
var carried: int = 0
var carried_kind: String = ""
var _rock: Node3D
var _store: Node3D
var _timer: float = 0.0
var _anim: AnimationPlayer
var _model: Node3D

func _ready() -> void:
	var dir: String = get_script().resource_path.get_base_dir()
	_model = (load(dir + "/miner.glb") as PackedScene).instantiate()
	add_child(_model)
	_anim = _model.find_child("AnimationPlayer", true, false)
	for anim_name in _anim.get_animation_list():
		_anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
	_show_load(false)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	add_child(shape)

func _physics_process(delta: float) -> void:
	velocity = Vector3.ZERO
	_store = get_tree().get_first_node_in_group("ore_storages")
	if _store == null:
		_play("idle")
		return
	match state:
		State.SEEK:
			_play("idle")
			_rock = _find_rock()
			if carried >= carry_max or (_rock == null and carried > 0):
				state = State.TO_STORE
			elif _rock != null:
				state = State.TO_ROCK
		State.TO_ROCK:
			if not _rock.is_in_group("ore_nodes"):
				state = State.SEEK
			elif _walk_to(_rock.global_position, mine_range, "walk" if carried == 0 else "carry_walk"):
				_timer = 0.0
				state = State.MINE
		State.MINE:
			_mine(delta)
		State.TO_STORE:
			_deliver()
	move_and_slide()

## Mỏ gần nhất mà kho còn chỗ; đang vác dở thì chỉ tìm cùng loại.
func _find_rock() -> Node3D:
	var best: Node3D = null
	var best_d: float = INF
	for node: Node3D in get_tree().get_nodes_in_group("ore_nodes"):
		var kind: String = node.kind
		if carried > 0 and kind != carried_kind:
			continue
		if _store.space(kind) <= 0:
			continue
		var d: float = global_position.distance_squared_to(node.global_position)
		if d < best_d:
			best = node
			best_d = d
	return best

func _mine(delta: float) -> void:
	if not _rock.is_in_group("ore_nodes"):
		state = State.SEEK
		return
	_play("mine")
	_timer += delta
	carried_kind = _rock.kind
	while _timer >= seconds_per_ore and carried < carry_max:
		_timer -= seconds_per_ore
		carried += _rock.take(1)
	if carried >= carry_max:
		state = State.TO_STORE

func _deliver() -> void:
	_show_load(true)
	var drop: Vector3 = _store.to_global(Vector3(0, 0, -2.0))
	if _walk_to(drop, 0.2, "carry_walk"):
		carried -= _store.deposit(carried_kind, carried)
		if carried == 0:
			_show_load(false)
			state = State.SEEK
		else:
			_play("idle")  # ngăn đầy, đứng chờ

func _show_load(on: bool) -> void:
	(_model.find_child("carry", true, false) as Node3D).visible = on
	(_model.find_child("carry_stone", true, false) as Node3D).visible = carried_kind == "stone"
	(_model.find_child("carry_iron", true, false) as Node3D).visible = carried_kind == "iron_ore"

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

func _play(anim_name: String) -> void:
	if _anim.current_animation != anim_name:
		_anim.play(anim_name, 0.15)
