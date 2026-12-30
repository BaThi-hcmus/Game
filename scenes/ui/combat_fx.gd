class_name CombatFX
extends Node


const _LOOP_ANIMS := ["idle", "idle-loop", "walk", "walk-loop", "carry_walk", "work", "sleep"]
const _NON_INTERRUPT_ANIMS := ["attack", "chop", "mine", "down"]


static func get_anim_player(node: Node) -> AnimationPlayer:
	if node == null or not is_instance_valid(node):
		return null
	if node.has_meta("_cached_ap"):
		var cached: Variant = node.get_meta("_cached_ap")
		if cached == null:
			return null
		if is_instance_valid(cached):
			return cached as AnimationPlayer
	var ap := node.find_child("AnimationPlayer", true, false) as AnimationPlayer
	node.set_meta("_cached_ap", ap)
	if ap != null:
		for lname in _LOOP_ANIMS:
			if ap.has_animation(lname):
				var anim_res := ap.get_animation(lname)
				if anim_res != null and anim_res.loop_mode == Animation.LOOP_NONE:
					anim_res.loop_mode = Animation.LOOP_LINEAR
		for nl in _NON_INTERRUPT_ANIMS:
			if ap.has_animation(nl):
				var nres := ap.get_animation(nl)
				if nres != null:
					nres.loop_mode = Animation.LOOP_NONE
	return ap


static func play_anim(node: Node3D, anim_name: String, force: bool = false) -> void:
	if node == null or not node.is_inside_tree():
		return
	var ap := get_anim_player(node)
	if ap == null:
		return
	if not force and ap.is_playing():
		if node.get_meta("_last_req_anim", "") == anim_name:
			return
		# Do not interrupt attack/chop/mine mid-swing unless forced
		if ap.current_animation in _NON_INTERRUPT_ANIMS:
			return
	var resolved := anim_name
	if not ap.has_animation(resolved):
		resolved = anim_name.replace("-loop", "")
	if not ap.has_animation(resolved) and resolved in ["walk", "carry_walk"] and ap.has_animation("idle"):
		resolved = "idle"
	if not ap.has_animation(resolved):
		return
	node.set_meta("_last_req_anim", anim_name)
	if not force and ap.current_animation == resolved and ap.is_playing():
		return
	if force:
		ap.stop()
	ap.play(resolved)


static func spawn_melee_slash(parent: Node, attacker: Node3D) -> void:
	if parent == null or attacker == null or not attacker.is_inside_tree():
		return
	var arc := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.65
	tm.outer_radius = 0.85
	tm.rings = 10
	tm.ring_segments = 6
	arc.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.92, 0.96, 1.0, 0.82)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	arc.material_override = mat
	arc.position = attacker.global_position + Vector3(0.0, 0.95, 0.0) - attacker.global_transform.basis.z * 0.45
	arc.rotation = Vector3(0.25, attacker.rotation.y - 0.55, 0.35)
	arc.scale = Vector3(0.85, 0.18, 0.55)
	parent.add_child(arc)
	var tw := parent.create_tween()
	tw.tween_property(arc, "rotation:y", attacker.rotation.y + 0.65, 0.15)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.16)
	tw.tween_callback(arc.queue_free)


const DMG_POOL_SIZE := 24
const SPARK_POOL_SIZE := 16

static var _shared_spark_mesh: BoxMesh = null


static func _get_pools_container(parent: Node) -> Node3D:
	var pools := parent.get_node_or_null("CombatFXPools") as Node3D
	if pools != null and is_instance_valid(pools):
		return pools
	pools = Node3D.new()
	pools.name = "CombatFXPools"
	parent.add_child(pools)

	var dmg_pool: Array[Label3D] = []
	var dmg_tweens: Array = []
	for i in range(DMG_POOL_SIZE):
		var lbl := Label3D.new()
		lbl.font_size = 44
		lbl.outline_size = 8
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.visible = false
		pools.add_child(lbl)
		dmg_pool.append(lbl)
		dmg_tweens.append(null)
	pools.set_meta("dmg_pool", dmg_pool)
	pools.set_meta("dmg_tweens", dmg_tweens)
	pools.set_meta("dmg_idx", 0)

	if _shared_spark_mesh == null:
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.12, 0.12, 0.12)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mesh.material = mat
		_shared_spark_mesh = mesh

	var spark_pool: Array[CPUParticles3D] = []
	var spark_tweens: Array = []
	for i in range(SPARK_POOL_SIZE):
		var p := CPUParticles3D.new()
		p.amount = 8
		p.lifetime = 0.25
		p.one_shot = true
		p.explosiveness = 1.0
		p.direction = Vector3(0, 1, 0)
		p.spread = 180.0
		p.initial_velocity_min = 2.5
		p.initial_velocity_max = 5.0
		p.mesh = _shared_spark_mesh
		p.emitting = false
		p.visible = false
		pools.add_child(p)
		spark_pool.append(p)
		spark_tweens.append(null)
	pools.set_meta("spark_pool", spark_pool)
	pools.set_meta("spark_tweens", spark_tweens)
	pools.set_meta("spark_idx", 0)
	return pools


static func get_pool_counts(parent: Node) -> Dictionary:
	if parent == null or not is_instance_valid(parent):
		return {"dmg": 0, "sparks": 0}
	var pools := parent.get_node_or_null("CombatFXPools") as Node3D
	if pools == null:
		return {"dmg": 0, "sparks": 0}
	return {
		"dmg": (pools.get_meta("dmg_pool", []) as Array).size(),
		"sparks": (pools.get_meta("spark_pool", []) as Array).size(),
	}


static func spawn_damage_number(parent: Node3D, pos: Vector3, amount: int, col: Color = Color(1.0, 0.3, 0.2)) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var pools := _get_pools_container(parent)
	var dmg_pool: Array = pools.get_meta("dmg_pool")
	var dmg_tweens: Array = pools.get_meta("dmg_tweens")
	var idx := int(pools.get_meta("dmg_idx", 0))
	pools.set_meta("dmg_idx", (idx + 1) % DMG_POOL_SIZE)

	var lbl: Label3D = dmg_pool[idx]
	var prev_tw = dmg_tweens[idx]
	if prev_tw is Tween and (prev_tw as Tween).is_valid():
		(prev_tw as Tween).kill()

	lbl.text = "-%d" % amount
	lbl.modulate = col
	lbl.position = pos + Vector3(randf_range(-0.3, 0.3), 1.8, randf_range(-0.3, 0.3))
	lbl.visible = true
	var tw := pools.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y + 1.1, 0.6)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.6)
	tw.chain().tween_callback(func():
		if is_instance_valid(lbl):
			lbl.visible = false
	)
	dmg_tweens[idx] = tw


static func spawn_hit_sparks(parent: Node3D, pos: Vector3, col: Color = Color(1.0, 0.85, 0.3)) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var pools := _get_pools_container(parent)
	var spark_pool: Array = pools.get_meta("spark_pool")
	var spark_tweens: Array = pools.get_meta("spark_tweens")
	var idx := int(pools.get_meta("spark_idx", 0))
	pools.set_meta("spark_idx", (idx + 1) % SPARK_POOL_SIZE)

	var p: CPUParticles3D = spark_pool[idx]
	var prev_tw = spark_tweens[idx]
	if prev_tw is Tween and (prev_tw as Tween).is_valid():
		(prev_tw as Tween).kill()

	p.position = pos + Vector3(0, 1.0, 0)
	p.color = col
	p.visible = true
	p.restart()
	p.emitting = true
	var tw := pools.create_tween()
	tw.tween_interval(0.4)
	tw.tween_callback(func():
		if is_instance_valid(p):
			p.visible = false
	)
	spark_tweens[idx] = tw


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
