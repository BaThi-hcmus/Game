class_name UnitStore
extends RefCounted

## Kho du lieu SoA (Structure of Arrays) cho toi da 1.200 linh thuong.
## Khong dung Node cho tung linh -> zero node overhead, cache-friendly.

const MAX_CAPACITY := 1200

enum AnimState { IDLE = 0, RUN = 1, ATTACK = 2, DIE = 3 }

var capacity: int = MAX_CAPACITY
var high_water: int = 0
var active_count: int = 0

var free_list: PackedInt32Array = PackedInt32Array()
var free_top: int = 0

# Vi tri & noi suy
var pos_x := PackedFloat32Array()
var pos_y := PackedFloat32Array()
var pos_z := PackedFloat32Array()
var prev_x := PackedFloat32Array()
var prev_y := PackedFloat32Array()
var prev_z := PackedFloat32Array()
var vel_x := PackedFloat32Array()
var vel_z := PackedFloat32Array()
var yaw := PackedFloat32Array()

# Chi so chien dau & trang thai
var hp := PackedInt32Array()
var max_hp := PackedInt32Array()
var base_dmg := PackedInt32Array()
var atk_range := PackedFloat32Array()
var move_speed := PackedFloat32Array()
var cooldown := PackedFloat32Array()
var cd_rem := PackedFloat32Array()
var hit_flash := PackedFloat32Array()
var death_timer := PackedFloat32Array()
var seed_var := PackedFloat32Array()
var anim_phase := PackedFloat32Array()

var alive := PackedByteArray()
var faction := PackedByteArray()       # 0 = PLAYER, 1 = ENEMY
var unit_type := PackedByteArray()     # CombatRules.UnitType
var visual_kind := PackedByteArray()   # UnitMeshBaker.VisualKind (0..5)
var anim_state := PackedByteArray()    # AnimState (0..3)

var squad_id := PackedInt32Array()
var slot_idx := PackedInt32Array()
var target_unit := PackedInt32Array()
var target_struct := PackedInt32Array()
var attacker_count := PackedInt32Array()
var unit_level := PackedByteArray()
var engaging_node := PackedByteArray()


func _init(p_cap: int = MAX_CAPACITY) -> void:
	capacity = maxi(64, p_cap)
	_alloc_arrays()
	clear()


func _alloc_arrays() -> void:
	free_list.resize(capacity)
	pos_x.resize(capacity)
	pos_y.resize(capacity)
	pos_z.resize(capacity)
	prev_x.resize(capacity)
	prev_y.resize(capacity)
	prev_z.resize(capacity)
	vel_x.resize(capacity)
	vel_z.resize(capacity)
	yaw.resize(capacity)

	hp.resize(capacity)
	max_hp.resize(capacity)
	base_dmg.resize(capacity)
	atk_range.resize(capacity)
	move_speed.resize(capacity)
	cooldown.resize(capacity)
	cd_rem.resize(capacity)
	hit_flash.resize(capacity)
	death_timer.resize(capacity)
	seed_var.resize(capacity)
	anim_phase.resize(capacity)

	alive.resize(capacity)
	faction.resize(capacity)
	unit_type.resize(capacity)
	visual_kind.resize(capacity)
	anim_state.resize(capacity)

	squad_id.resize(capacity)
	slot_idx.resize(capacity)
	target_unit.resize(capacity)
	target_struct.resize(capacity)
	attacker_count.resize(capacity)
	unit_level.resize(capacity)
	engaging_node.resize(capacity)


func clear() -> void:
	high_water = 0
	active_count = 0
	free_top = 0
	alive.fill(0)
	death_timer.fill(0.0)
	target_unit.fill(-1)
	target_struct.fill(-1)
	attacker_count.fill(0)
	engaging_node.fill(0)


func spawn_unit(
	p_faction: int,
	p_type: int,
	p_squad_id: int,
	p_slot_idx: int,
	px: float,
	py: float,
	pz: float,
	p_yaw: float = 0.0,
	p_level: int = 1,
	p_hp: int = 100,
	p_dmg: int = 10,
	p_range: float = 1.5,
	p_speed: float = 5.5,
	p_cd: float = 1.0
) -> int:
	var idx := -1
	if free_top > 0:
		free_top -= 1
		idx = free_list[free_top]
	elif high_water < capacity:
		idx = high_water
		high_water += 1
	else:
		return -1

	active_count += 1
	alive[idx] = 1
	faction[idx] = p_faction
	unit_type[idx] = p_type
	visual_kind[idx] = _resolve_visual_kind(p_faction, p_type)
	anim_state[idx] = AnimState.IDLE

	pos_x[idx] = px
	pos_y[idx] = py
	pos_z[idx] = pz
	prev_x[idx] = px
	prev_y[idx] = py
	prev_z[idx] = pz
	vel_x[idx] = 0.0
	vel_z[idx] = 0.0
	yaw[idx] = p_yaw

	hp[idx] = p_hp
	max_hp[idx] = p_hp
	base_dmg[idx] = p_dmg
	atk_range[idx] = p_range
	move_speed[idx] = p_speed
	cooldown[idx] = p_cd
	cd_rem[idx] = 0.0
	hit_flash[idx] = 0.0
	death_timer[idx] = 0.0
	seed_var[idx] = float((idx * 37) % 101) / 100.0
	anim_phase[idx] = float((idx * 17) % 62) * 0.1

	squad_id[idx] = p_squad_id
	slot_idx[idx] = p_slot_idx
	target_unit[idx] = -1
	target_struct[idx] = -1
	engaging_node[idx] = 0
	attacker_count[idx] = 0
	unit_level[idx] = clampi(p_level, 1, 3)
	engaging_node[idx] = 0
	return idx


func kill_unit(idx: int) -> void:
	if idx < 0 or idx >= high_water or alive[idx] == 0:
		return
	alive[idx] = 0
	hp[idx] = 0
	anim_state[idx] = AnimState.DIE
	death_timer[idx] = 1.6
	anim_phase[idx] = 0.0
	target_unit[idx] = -1
	target_struct[idx] = -1
	engaging_node[idx] = 0
	active_count = maxi(0, active_count - 1)


func recycle_dead_unit(idx: int) -> void:
	if idx < 0 or idx >= high_water:
		return
	death_timer[idx] = 0.0
	if free_top < capacity:
		free_list[free_top] = idx
		free_top += 1


func save_prev_positions() -> void:
	for i in range(high_water):
		if alive[i] == 1:
			prev_x[i] = pos_x[i]
			prev_y[i] = pos_y[i]
			prev_z[i] = pos_z[i]


static func _resolve_visual_kind(p_faction: int, p_type: int) -> int:
	if p_faction == 0:
		if p_type == CombatRules.UnitType.ARCHER:
			return 1
		if p_type == CombatRules.UnitType.CAVALRY:
			return 2
		return 0
	else:
		if p_type == CombatRules.UnitType.ARCHER:
			return 4
		if p_type == CombatRules.UnitType.CAVALRY:
			return 5
		return 3
