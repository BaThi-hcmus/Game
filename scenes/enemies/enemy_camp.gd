class_name EnemyCamp
extends Node3D

signal enemy_down(id: int, gold: int)
signal boss_down(id: int)

const AGGRO_RADIUS := 10.0
const DORMANT_RADIUS := 52.0
const DORMANT_RADIUS_SQ := DORMANT_RADIUS * DORMANT_RADIUS
const DORMANT_CHECK_INTERVAL := 0.35

var enemies: Array[Enemy] = []
var is_boss_camp: bool = false
var camp_center: Vector3 = Vector3.ZERO
var is_dormant: bool = false
var _dormant_timer: float = 0.0


func add_enemy(e: Enemy) -> void:
	enemies.append(e)
	add_child(e)
	e.hit_received.connect(_on_enemy_hit)
	e.downed.connect(_on_enemy_down)


func _get_effective_center() -> Vector3:
	if camp_center != Vector3.ZERO or enemies.is_empty():
		return camp_center
	var sum := Vector3.ZERO
	for e in enemies:
		sum += e.home_pos if e.home_pos != Vector3.ZERO else e.position
	camp_center = sum / float(enemies.size())
	return camp_center


func _set_dormant(dormant: bool) -> void:
	if is_dormant == dormant:
		return
	is_dormant = dormant
	for e in enemies:
		if not is_instance_valid(e) or e.unit_state.is_down():
			continue
		var ap := CombatFX.get_anim_player(e)
		if ap != null:
			if dormant:
				ap.pause()
			else:
				CombatFX.play_anim(e, "idle-loop", true)


func _can_sleep(player_units: Array) -> bool:
	for e in enemies:
		if not e.unit_state.is_down() and e.state != Enemy.State.GUARD:
			return false
	var center := _get_effective_center()
	for u in player_units:
		if int(u.get("hp", 0)) <= 0:
			continue
		var upos: Vector3 = u.get("position", Vector3.ZERO)
		if center.distance_squared_to(upos) <= DORMANT_RADIUS_SQ:
			return false
	return true


func _on_enemy_hit(_enemy_id: int) -> void:
	alert_all()


func _on_enemy_down(id: int, gold: int, is_boss_enemy: bool) -> void:
	if is_boss_enemy:
		boss_down.emit(id)
	else:
		enemy_down.emit(id, gold)


func alert_all() -> void:
	_set_dormant(false)
	for e in enemies:
		if not e.unit_state.is_down() and e.state == Enemy.State.GUARD:
			e.state = Enemy.State.CHASE


func step(delta: float, player_units: Array, camp_center_arg: Vector3 = Vector3.ZERO, camp_radius: float = 8.0) -> void:
	if is_dormant:
		_dormant_timer -= delta
		if _dormant_timer > 0.0:
			return
		_dormant_timer = DORMANT_CHECK_INTERVAL
		if _can_sleep(player_units):
			return
		_set_dormant(false)
	elif _can_sleep(player_units):
		_set_dormant(true)
		_dormant_timer = DORMANT_CHECK_INTERVAL
		return

	var triggered := false
	for e in enemies:
		if e.unit_state.is_down() or e.state != Enemy.State.GUARD:
			continue
		var ep := e.global_position if e.is_inside_tree() else e.position
		var aggro_r := e.attack_range if e.is_perched else AGGRO_RADIUS
		for u in player_units:
			if u.get("hp", 0) <= 0:
				continue
			if ep.distance_to(u.get("position", Vector3.ZERO)) <= aggro_r:
				triggered = true
				break
		if triggered:
			break

	if triggered:
		alert_all()

	for e in enemies:
		e.step(delta, player_units, camp_center_arg, camp_radius)


func on_battle_ended() -> void:
	for e in enemies:
		if not e.unit_state.is_down():
			e.unit_state.restore()
			e.start_return()


func respawn_all() -> void:
	for e in enemies:
		e.reset_to_home()
