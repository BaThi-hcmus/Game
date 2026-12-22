class_name PauseMenu
extends Control

signal quit_to_menu

func toggle_pause() -> void:
	var tree := get_tree()
	if tree != null:
		tree.paused = not tree.paused
		visible = tree.paused


func resume() -> void:
	var tree := get_tree()
	if tree != null:
		tree.paused = false
		visible = false


func request_quit_to_menu() -> void:
	resume()
	quit_to_menu.emit()
