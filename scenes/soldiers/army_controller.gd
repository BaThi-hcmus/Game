class_name ArmyController
extends Node

signal command_changed(command: int)

var current_command: int = CombatRules.Command.HOLD


func set_command(cmd: int) -> void:
	if current_command != cmd:
		current_command = cmd
		command_changed.emit(current_command)


static func formation_slot(type: int, index: int, general_pos: Vector3, heading: Vector3) -> Vector3:
	var fwd := Vector3(heading.x, 0.0, heading.z)
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.FORWARD
	else:
		fwd = fwd.normalized()
	var right := Vector3(-fwd.z, 0.0, fwd.x)

	var local_x := 0.0
	var local_z := 0.0

	match type:
		CombatRules.UnitType.INFANTRY:
			var col := index % 5
			var row := index / 5
			local_x = (float(col) - 2.0) * 1.1
			local_z = -2.0 - float(row) * 1.1
		CombatRules.UnitType.ARCHER:
			var col := index % 5
			var row := index / 5
			local_x = (float(col) - 2.0) * 1.1
			local_z = 2.0 + float(row) * 1.1
		CombatRules.UnitType.CAVALRY:
			var side := -1.0 if (index % 2 == 0) else 1.0
			var row := index / 2
			local_x = side * (3.2 + float(row % 2) * 1.1)
			local_z = -1.0 + float(row / 2) * 1.2

	# fwd is -local_z in Godot forward convention
	return general_pos + right * local_x + fwd * (-local_z)
