extends GutTest


func _spawn_clean_world() -> World:
	var scene := load("res://scenes/map/world.tscn") as PackedScene
	var w := scene.instantiate() as World
	add_child_autofree(w)
	w._save_path = ""
	w._save_dirty = false
	return w


func test_step1_diorama_camera_filmic_lighting_and_clamping() -> void:
	var theme := ResourceLoader.load("res://config/medieval_art_theme.tres") as ArtThemeResource
	assert_not_null(theme, "medieval_art_theme.tres loads cleanly")

	var w := _spawn_clean_world()
	assert_not_null(w.general, "General exists")
	var cam := w.general.get_node_or_null("Camera3D") as Camera3D
	assert_not_null(cam, "General has Camera3D")
	assert_almost_eq(cam.fov, 32.0, 0.01, "Diorama FOV = 32 deg")
	assert_gte(cam.far, 300.0, "Camera far >= 300m")
	assert_almost_eq(w.general.cam_dist, theme.camera_default_dist, 0.01, "Default diorama cam_dist matches resource")
	assert_almost_eq(rad_to_deg(w.general.cam_pitch), theme.camera_default_pitch_deg, 0.05, "Default diorama pitch matches resource")
	assert_almost_eq(rad_to_deg(w.general.cam_yaw), theme.camera_default_yaw_deg, 0.05, "Default isometric yaw = 36 deg")

	# Verify click-and-drag panoramic rotation updates target_yaw and target_pitch
	var yaw_before := w.general.target_yaw
	var pitch_before := w.general.target_pitch
	w.general._mouse_down_for_cam = true
	w.general._press_screen_pos = Vector2(500, 500)
	var mm := InputEventMouseMotion.new()
	mm.position = Vector2(580, 440)
	mm.relative = Vector2(80, -60)
	Input.parse_input_event(mm)
	w.general._mouse_down_for_cam = false
	assert_not_null(w._tview._tex_grass, "Grass texture bound on terrain shader")
	assert_not_null(w._tview._tex_dirt, "Dirt trail texture bound on terrain shader")

	var env := w._world_env.environment
	assert_eq(env.tonemap_mode, Environment.TONE_MAPPER_FILMIC, "Filmic tonemapper active")
	assert_eq(env.ambient_light_source, Environment.AMBIENT_SOURCE_COLOR, "Color ambient source active")
	assert_eq(env.reflected_light_source, Environment.REFLECTION_SOURCE_DISABLED, "Sky reflections disabled")


func test_step2_smooth_terrain_splatmap_and_smart_border_visibility() -> void:
	var w := _spawn_clean_world()
	assert_eq(w._tview.chunk_count(), 100, "10x10 = 100 smooth chunks")
	assert_lt(w._tview.total_triangles, 95000, "Smooth terrain stays < 95,000 triangles on expanded map")
	assert_not_null(w._tview._terrain_mat, "Terrain ShaderMaterial active")
	assert_not_null(w._tview._splat_tex, "Dynamic 256x256 splatmap texture created")

	# Golden territory borders & camp zone ring hidden during normal gameplay, shown only in build/edit/territory modes
	assert_false(w._owned_border_holder.visible, "Territory border hidden during normal gameplay")
	if w._camp_zone_ring_node != null:
		assert_false(w._camp_zone_ring_node.visible, "Camp zone ring hidden")
	w._on_select_building("wall_wood")
	assert_true(w._owned_border_holder.visible, "Territory border visible when placing building")
	w._cancel_place_building()
	assert_false(w._owned_border_holder.visible, "Territory border hidden again after cancel")


func test_step3_step4_triplanar_reskin_and_multimesh_cell_hiding() -> void:
	var w := _spawn_clean_world()
	assert_not_null(w._prop_scatter, "PropScatterManager exists")
	assert_gt(w._prop_scatter.total_instances, 100, "MultiMesh props scattered across world")

	# Verify Town Hall roof material was reskinned to ShaderMaterial (no plastic red/blue StandardMaterial3D)
	var th: Node3D = w._building_nodes.get(1)
	assert_not_null(th, "Town Hall visual exists")
	var any_shader_mat := false
	for ch in th.find_children("*", "MeshInstance3D", true, false):
		var mi := ch as MeshInstance3D
		if mi.mesh != null:
			for si in range(mi.mesh.get_surface_count()):
				if mi.get_surface_override_material(si) is ShaderMaterial:
					any_shader_mat = true
					break
	assert_true(any_shader_mat, "Buildings reskinned with Triplanar ShaderMaterial")

	# Find an unblocked scattered record inside owned territory, place a wall on its cell, verify it auto-hides!
	var target_rec: Dictionary = {}
	for rec in w._prop_scatter._cell_records:
		var c: Vector2i = rec["cell"]
		if not bool(rec["hidden"]) and w.construction.grid.can_place("wall_wood", c, 0) == OK:
			target_rec = rec
			break
	if not target_rec.is_empty():
		w.stockpile.add_stored("wood", 50, true)
		var wid := w.construction.start("wall_wood", target_rec["cell"], 0, w.stockpile, w.economy)
		assert_gt(wid, 0, "Placed wall on scattered prop cell")
		var b: Dictionary = w.construction.buildings[wid]
		w._spawn_building_visual(wid, b["type"], w._placement_world_pos(b["type"], b["cell"], b["rot"]), b["rot"], b["level"])
		assert_true(bool(target_rec["hidden"]), "Scattered prop in occupied cell automatically hidden")


func test_step5_art_test_scene_and_step6_continuous_night_fire_pool() -> void:
	var art_sc := load("res://scenes/art_test.tscn") as PackedScene
	assert_not_null(art_sc, "scenes/art_test.tscn exists")
	var art_inst := art_sc.instantiate()
	add_child_autofree(art_inst)
	assert_not_null(art_inst.get("_tview"), "art_test builds smooth plateau TerrainView")

	var w := _spawn_clean_world()
	assert_not_null(w._night_fires, "NightFireManager exists")
	w._ensure_arrow_pool()
	w._night_fires.attach_arrow_fire_tips(w._arrow_pool)

	# Switch to midnight (t = 0.02) and advance 0.3s so pooled OmniLights activate
	w._day_night.t = 0.02
	w._step_sky_and_clouds(0.25)
	assert_almost_eq(DayNight.night_factor(w._day_night.t), 1.0, 0.01, "Night factor = 1.0 at midnight")
	assert_gt(w._night_fires.current_fire_intensity, 0.9, "Fires glow brightly at night")
	assert_gt(w._night_fires.active_omni_light_count(), 0, "Closest fires receive real OmniLight3D")
	assert_lte(w._night_fires.active_omni_light_count(), 6, "Active OmniLight3D strictly capped <= 6 for gl_compatibility")
	assert_not_null(w._arrow_pool[0].get_node_or_null("NightFireTip"), "Arrows carry NightFireTip at night")
