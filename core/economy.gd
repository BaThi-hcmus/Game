class_name Economy
extends RefCounted

signal gold_changed(banked: int, pending: int)

var banked: int = 100
var pending: int = 0


func _init(p_banked: int = 100, p_pending: int = 0) -> void:
	banked = p_banked
	pending = p_pending


func add_pending(n: int) -> void:
	if n <= 0:
		return
	pending += n
	gold_changed.emit(banked, pending)


func bank_pending() -> void:
	if pending <= 0:
		return
	banked += pending
	pending = 0
	gold_changed.emit(banked, pending)


func lose_pending() -> void:
	if pending == 0:
		return
	pending = 0
	gold_changed.emit(banked, pending)


func spend(n: int) -> bool:
	if n < 0 or banked < n:
		return false
	banked -= n
	gold_changed.emit(banked, pending)
	return true
