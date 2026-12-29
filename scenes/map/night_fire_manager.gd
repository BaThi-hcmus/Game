class_name NightFireManager
extends Node3D

const FIRE_DECAL_SHADER_PATH := "res://assets/shaders/fire_glow_decal.gdshader"

var theme: ArtThemeResource = null
var _decal_shader: Shader = null
var _core_mat: StandardMaterial3D = null
var _halo_mat: StandardMaterial3D = null
var _ember_mat: StandardMaterial3D = null
var _smoke_mat: StandardMaterial3D = null
var _arrow_fire_mat: StandardMaterial3D = null

# Anchor entry: {"id": String, "pos": Vector3, "ground_pos": Vector3, "radius": float, "scale": float, "node": Node3D, "decal_mat": ShaderMaterial, "core": MeshInstance3D, "halo": MeshInstance3D, "particles": CPUParticles3D, "phase": float}
var _anchors: Array[Dictionary] = []
var _omni_pool: Array[OmniLight3D] = []
var _arrow_tips: Array[MeshInstance3D] = []

var _pool_reassign_timer: float = 0.0
var _anim_time: float = 0.0
var _current_preset: String = "medium"
var current_fire_intensity: float = 0.0


func setup(p_theme: ArtThemeResource) -> void:
	theme = p_theme if p_theme != null else ArtThemeResource.new()
	if ResourceLoader.exists(FIRE_DECAL_SHADER_PATH):
		_decal_shader = ResourceLoader.load(FIRE_DECAL_SHADER_PATH) as Shader
	_init_shared_materials()
	_rebuild_omni_pool()


func _init_shared_materials() -> void:
	_core_mat = StandardMaterial3D.new()
	_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_core_mat.albedo_color = theme.fire_core_color

	_halo_mat = StandardMaterial3D.new()
	_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_halo_mat.billboard_keep_scale = true
	_halo_mat.no_depth_test = false
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for py in range(32):
		for px in range(32):
			var u := (float(px) + 0.5) / 16.0 - 1.0
			var v := (float(py) + 0.5) / 16.0 - 1.0
			var a := pow(maxf(0.0, 1.0 - sqrt(u * u + v * v)), 2.4)
			img.set_pixel(px, py, Color(theme.fire_core_color.r, theme.fire_core_color.g, theme.fire_core_color.b, a * 0.82))
	_halo_mat.albedo_texture = ImageTexture.create_from_image(img)

	_ember_mat = StandardMaterial3D.new()
	_ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ember_mat.albedo_color = theme.fire_core_color.lightened(0.15)
	_ember_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES

	_smoke_mat = StandardMaterial3D.new()
	_smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var simg := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	for py in range(24):
		for px in range(24):
			var u := (float(px) + 0.5) / 12.0 - 1.0
			var v := (float(py) + 0.5) / 12.0 - 1.0
			var sa := pow(maxf(0.0, 1.0 - sqrt(u * u + v * v)), 1.8) * 0.36
			simg.set_pixel(px, py, Color(0.62, 0.56, 0.50, sa))
	_smoke_mat.albedo_texture = ImageTexture.create_from_image(simg)

	_arrow_fire_mat = StandardMaterial3D.new()
	_arrow_fire_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_arrow_fire_mat.albedo_color = theme.fire_core_color


func _rebuild_omni_pool() -> void:
	for l in _omni_pool:
		if is_instance_valid(l):
			l.queue_free()
	_omni_pool.clear()
	var cap := clampi(theme.max_active_omni_lights if theme != null else 5, 1, 8)
	for i in range(cap):
		var ol := OmniLight3D.new()
		ol.name = "PooledFireOmni_%d" % i
		ol.shadow_enabled = false
		ol.omni_range = theme.omni_light_range
		ol.omni_attenuation = theme.omni_light_attenuation
		ol.light_color = theme.fire_omni_color
		ol.light_energy = 0.0
		ol.visible = false
		add_child(ol)
		_omni_pool.append(ol)


func active_omni_light_count() -> int:
	var n := 0
	for ol in _omni_pool:
		if is_instance_valid(ol) and ol.visible and ol.light_energy > 0.01:
			n += 1
	return n


func clear_anchors() -> void:
	for a in _anchors:
		var n: Node3D = a.get("node")
		if is_instance_valid(n):
			n.queue_free()
	_anchors.clear()


func remove_anchors_with_prefix(prefix: String) -> void:
	for i in range(_anchors.size() - 1, -1, -1):
		if str(_anchors[i]["id"]).begins_with(prefix):
			var n: Node3D = _anchors[i].get("node")
			if is_instance_valid(n):
				n.queue_free()
			_anchors.remove_at(i)


func register_fire_source(id: String, flame_pos: Vector3, ground_y: float, glow_radius: float = 6.5, flame_scale: float = 1.0, with_particles: bool = true) -> void:
	if theme == null:
		setup(ArtThemeResource.new())
	var holder := Node3D.new()
	holder.name = "Fire_" + id
	holder.position = Vector3(flame_pos.x, ground_y, flame_pos.z)
	holder.visible = false
	add_child(holder)

	var rel_y := maxf(0.15, flame_pos.y - ground_y)

	# 1. Emissive flame core
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.14 * flame_scale
	sm.height = 0.34 * flame_scale
	sm.radial_segments = 6
	sm.rings = 3
	core.mesh = sm
	core.material_override = _core_mat
	core.position = Vector3(0.0, rel_y, 0.0)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(core)

	# 2. Soft additive billboard halo (replaces expensive full-screen HDR Glow on gl_compatibility)
	var halo := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.15 * flame_scale, 1.15 * flame_scale)
	halo.mesh = qm
	halo.material_override = _halo_mat
	halo.position = Vector3(0.0, rel_y + 0.06, 0.0)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(halo)

	# 3. Fake ground glow decal quad (0 dynamic light cost!)
	var dmat: ShaderMaterial = null
	if _decal_shader != null:
		var decal := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(glow_radius * 2.0, glow_radius * 2.0)
		decal.mesh = pm
		dmat = ShaderMaterial.new()
		dmat.shader = _decal_shader
		dmat.set_shader_parameter("glow_color", theme.fire_ground_glow_color)
		dmat.set_shader_parameter("intensity", 0.0)
		decal.material_override = dmat
		decal.position = Vector3(0.0, 0.07, 0.0)
		decal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(decal)

	# 4. Lightweight ember & smoke CPUParticles3D
	var pts: CPUParticles3D = null
	if with_particles:
		pts = CPUParticles3D.new()
		pts.position = Vector3(0.0, rel_y + 0.1, 0.0)
		pts.amount = 7
		pts.lifetime = 1.1
		pts.emitting = false
		var eq := QuadMesh.new()
		eq.size = Vector2(0.07 * flame_scale, 0.07 * flame_scale)
		eq.material = _ember_mat
		pts.mesh = eq
		pts.direction = Vector3.UP
		pts.spread = 22.0
		pts.gravity = Vector3(0.0, 0.6, 0.0)
		pts.initial_velocity_min = 0.45
		pts.initial_velocity_max = 1.15
		pts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(pts)

	# 5. Soft rising campfire smoke on hearth fires (flame_scale >= 1.0)
	var smoke: CPUParticles3D = null
	if with_particles and flame_scale >= 1.0:
		smoke = CPUParticles3D.new()
		smoke.position = Vector3(0.0, rel_y + 0.35, 0.0)
		smoke.amount = 7
		smoke.lifetime = 2.6
		smoke.emitting = false
		var sq := QuadMesh.new()
		sq.size = Vector2(1.25 * flame_scale, 1.25 * flame_scale)
		sq.material = _smoke_mat
		smoke.mesh = sq
		smoke.direction = Vector3(0.08, 1.0, 0.05)
		smoke.spread = 14.0
		smoke.gravity = Vector3(0.0, 0.12, 0.0)
		smoke.initial_velocity_min = 0.50
		smoke.initial_velocity_max = 0.82
		smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(smoke)

	_anchors.append({
		"id": id,
		"pos": flame_pos,
		"ground_pos": Vector3(flame_pos.x, ground_y, flame_pos.z),
		"radius": glow_radius,
		"scale": flame_scale,
		"node": holder,
		"decal_mat": dmat,
		"core": core,
		"halo": halo,
		"particles": pts,
		"smoke": smoke,
		"phase": float(_anchors.size()) * 1.73,
	})


func attach_arrow_fire_tips(arrow_pool: Array[Node3D]) -> void:
	_arrow_tips.clear()
	if theme == null:
		setup(ArtThemeResource.new())
	for arrow in arrow_pool:
		if not is_instance_valid(arrow):
			continue
		var tip := arrow.get_node_or_null("NightFireTip") as MeshInstance3D
		if tip == null:
			tip = MeshInstance3D.new()
			tip.name = "NightFireTip"
			var sm := SphereMesh.new()
			sm.radius = 0.09
			sm.height = 0.22
			sm.radial_segments = 5
			sm.rings = 2
			tip.mesh = sm
			tip.material_override = _arrow_fire_mat
			tip.position = Vector3(0.0, 0.0, -0.38)
			tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			arrow.add_child(tip)
		tip.visible = current_fire_intensity > 0.2
		_arrow_tips.append(tip)


func apply_graphics_preset(preset: String) -> void:
	_current_preset = preset
	if preset == "low":
		for a in _anchors:
			var pts: CPUParticles3D = a.get("particles")
			if is_instance_valid(pts):
				pts.emitting = false
				pts.visible = false
			var smk: CPUParticles3D = a.get("smoke")
			if is_instance_valid(smk):
				smk.emitting = false
				smk.visible = false


func step_fires(delta: float, night_factor: float, focus_world_pos: Vector3) -> void:
	if theme == null:
		return
	_anim_time += delta * theme.fire_flicker_speed
	current_fire_intensity = smoothstep(0.12, 0.68, night_factor)
	var show_fires := current_fire_intensity > 0.01

	for tip in _arrow_tips:
		if is_instance_valid(tip):
			tip.visible = current_fire_intensity > 0.25

	if not show_fires:
		for a in _anchors:
			var hn: Node3D = a.get("node")
			if is_instance_valid(hn) and hn.visible:
				hn.visible = false
			var pts: CPUParticles3D = a.get("particles")
			if is_instance_valid(pts) and pts.emitting:
				pts.emitting = false
			var smk: CPUParticles3D = a.get("smoke")
			if is_instance_valid(smk) and smk.emitting:
				smk.emitting = false
		for ol in _omni_pool:
			if is_instance_valid(ol) and ol.visible:
				ol.visible = false
				ol.light_energy = 0.0
		return

	var cull_sq := theme.fire_particle_cull_dist * theme.fire_particle_cull_dist
	for a in _anchors:
		var hn: Node3D = a.get("node")
		if not is_instance_valid(hn):
			continue
		hn.visible = true
		var ph := float(a["phase"])
		var flick := 0.88 + 0.12 * (0.6 * sin(_anim_time + ph) + 0.4 * sin(_anim_time * 2.37 + ph * 1.9))
		var eff := current_fire_intensity * flick
		var sc_base := float(a["scale"])
		var halo: MeshInstance3D = a.get("halo")
		if is_instance_valid(halo):
			halo.scale = Vector3.ONE * (0.85 + 0.25 * eff)
		var dmat: ShaderMaterial = a.get("decal_mat")
		if dmat != null:
			dmat.set_shader_parameter("intensity", eff * 0.95)
		var pts: CPUParticles3D = a.get("particles")
		if is_instance_valid(pts):
			var near_cam := focus_world_pos.distance_squared_to(a["pos"]) <= cull_sq and _current_preset != "low"
			pts.visible = near_cam
			if pts.emitting != near_cam:
				pts.emitting = near_cam
		var smk: CPUParticles3D = a.get("smoke")
		if is_instance_valid(smk):
			var near_smk := focus_world_pos.distance_squared_to(a["pos"]) <= cull_sq and _current_preset != "low"
			smk.visible = near_smk
			if smk.emitting != near_smk:
				smk.emitting = near_smk
		a["last_eff"] = eff * sc_base

	# Reassign fixed OmniLight3D pool to the N closest fires around camera focus every 0.20s
	_pool_reassign_timer += delta
	if _pool_reassign_timer >= 0.20:
		_pool_reassign_timer = 0.0
		var ranked: Array[Dictionary] = []
		for a in _anchors:
			var d2 := focus_world_pos.distance_squared_to(a["pos"])
			if d2 <= 95.0 * 95.0:
				ranked.append({"a": a, "d2": d2})
		ranked.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["d2"]) < float(y["d2"]))
		for i in range(_omni_pool.size()):
			var ol := _omni_pool[i]
			if not is_instance_valid(ol):
				continue
			if i < ranked.size():
				var chosen: Dictionary = ranked[i]["a"]
				ol.global_position = (chosen["pos"] as Vector3) + Vector3(0.0, 0.35, 0.0)
				ol.light_energy = theme.omni_light_energy * clampf(float(chosen.get("last_eff", current_fire_intensity)), 0.1, 1.3)
				ol.visible = true
			else:
				ol.visible = false
				ol.light_energy = 0.0
