class_name CombatFX
extends Node


static func play_anim(node: Node3D, anim_name: String, force: bool = false) -> void:
	if node == null or not node.is_inside_tree():
		return
	var ap := node.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null:
		return
	var resolved := anim_name
	if not ap.has_animation(resolved):
		resolved = anim_name.replace("-loop", "")
	if not ap.has_animation(resolved) and resolved in ["walk", "carry_walk"] and ap.has_animation("idle"):
		resolved = "idle"
	if not ap.has_animation(resolved):
		return
	if resolved in ["idle", "idle-loop", "walk", "walk-loop", "carry_walk", "work"]:
		var anim_res := ap.get_animation(resolved)
		if anim_res != null and anim_res.loop_mode == Animation.LOOP_NONE:
			anim_res.loop_mode = Animation.LOOP_LINEAR
	if not force and ap.current_animation == resolved and ap.is_playing():
		return
	# Do not interrupt attack/chop/mine mid-swing unless forced
	if not force and ap.is_playing() and ap.current_animation in ["attack", "chop", "mine", "down"]:
		return
	ap.play(resolved)


static func spawn_damage_number(parent: Node3D, pos: Vector3, amount: int, col: Color = Color(1.0, 0.3, 0.2)) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var lbl := Label3D.new()
	lbl.text = "-%d" % amount
	lbl.font_size = 44
	lbl.modulate = col
	lbl.outline_size = 8
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.position = pos + Vector3(randf_range(-0.3, 0.3), 1.8, randf_range(-0.3, 0.3))
	parent.add_child(lbl)
	var tw := parent.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y + 1.1, 0.6)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.6)
	tw.chain().tween_callback(lbl.queue_free)


static func spawn_hit_sparks(parent: Node3D, pos: Vector3, col: Color = Color(1.0, 0.85, 0.3)) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var p := CPUParticles3D.new()
	p.position = pos + Vector3(0, 1.0, 0)
	p.amount = 8
	p.lifetime = 0.25
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.initial_velocity_min = 2.5
	p.initial_velocity_max = 5.0
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.12, 0.12, 0.12)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat
	p.mesh = mesh
	parent.add_child(p)
	p.emitting = true
	parent.get_tree().create_timer(0.4).timeout.connect(func():
		if is_instance_valid(p):
			p.queue_free()
	)


static func update_overhead_hp(node: Node3D, hp: int, max_hp: int) -> void:
	if node == null or not node.is_inside_tree():
		return
	var lbl := node.get_node_or_null("OverheadHP") as Label3D
	if hp <= 0 or hp >= max_hp:
		if lbl != null:
			lbl.visible = false
		return
	if lbl == null:
		lbl = Label3D.new()
		lbl.name = "OverheadHP"
		lbl.font_size = 28
		lbl.outline_size = 6
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.position = Vector3(0, 2.2, 0)
		node.add_child(lbl)
	lbl.visible = true
	lbl.text = "%d/%d" % [hp, max_hp]
	var ratio := float(hp) / float(maxi(1, max_hp))
	lbl.modulate = Color(0.2, 0.95, 0.2) if ratio > 0.5 else (Color(0.95, 0.8, 0.2) if ratio > 0.25 else Color(0.95, 0.2, 0.2))
