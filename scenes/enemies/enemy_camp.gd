class_name EnemyCamp
extends Node3D

signal enemy_down(id: int, gold: int)
signal boss_down(id: int)

const AGGRO_RADIUS := 10.0

var enemies: Array[Enemy] = []
var is_boss_camp: bool = false


func add_enemy(e: Enemy) -> void:
	enemies.append(e)
	add_child(e)
	e.hit_received.connect(_on_enemy_hit)
	e.downed.connect(_on_enemy_down)


func _on_enemy_hit(_enemy_id: int) -> void:
	alert_all()


func _on_enemy_down(id: int, gold: int, is_boss_enemy: bool) -> void:
	if is_boss_enemy:
		boss_down.emit(id)
	else:
		enemy_down.emit(id, gold)


func alert_all() -> void:
	for e in enemies:
		if not e.unit_state.is_down() and e.state == Enemy.State.GUARD:
			e.state = Enemy.State.CHASE


func step(delta: float, player_units: Array, camp_center: Vector3 = Vector3.ZERO, camp_radius: float = 8.0) -> void:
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
		e.step(delta, player_units, camp_center, camp_radius)


func on_battle_ended() -> void:
	for e in enemies:
		if not e.unit_state.is_down():
			e.unit_state.restore()
			e.start_return()


func respawn_all() -> void:
	for e in enemies:
		e.reset_to_home()
