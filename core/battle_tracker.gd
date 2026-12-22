class_name BattleTracker
extends RefCounted

signal battle_ended

const END_DELAY := 3.0

var _in_battle: bool = false
var _calm_timer: float = 0.0


func update(delta: float, enemy_within_20m: bool) -> void:
	if enemy_within_20m:
		_in_battle = true
		_calm_timer = 0.0
		return

	if _in_battle:
		_calm_timer += delta
		if _calm_timer >= END_DELAY:
			_in_battle = false
			_calm_timer = 0.0
			battle_ended.emit()


func in_battle() -> bool:
	return _in_battle


func reset() -> void:
	_in_battle = false
	_calm_timer = 0.0
