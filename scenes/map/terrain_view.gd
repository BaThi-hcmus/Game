class_name TerrainView
extends Node3D

const TILE_NAMES := ["dirt", "grass_top", "grass_side", "sand", "stone"]


var _atlas_cache: ImageTexture = null


func rebuild(tgen: TerrainGen, x_min: int = -200, x_max: int = 200, z_min: int = -220, z_max: int = 80, step: int = 2) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	build(tgen, x_min, x_max, z_min, z_max, step)


func build(tgen: TerrainGen, x_min: int = -200, x_max: int = 200, z_min: int = -220, z_max: int = 80, step: int = 2) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for x in range(x_min, x_max, step):
		for z in range(z_min, z_max, step):
			var cx := float(x) + float(step) * 0.5
			var cz := float(z) + float(step) * 0.5
			var h := roundf(tgen.height_at(cx, cz) * 2.0) * 0.5
			var surf := tgen.surface_at(cx, cz)
			var h_n := roundf(tgen.height_at(cx, cz - step) * 2.0) * 0.5
			var h_s := roundf(tgen.height_at(cx, cz + step) * 2.0) * 0.5
			var h_w := roundf(tgen.height_at(cx - step, cz) * 2.0) * 0.5
			var h_e := roundf(tgen.height_at(cx + step, cz) * 2.0) * 0.5
			_add_block(st, float(x), float(z), float(step), h, surf, h_n, h_s, h_w, h_e)

	st.generate_normals()
	var mesh := st.commit()

	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	if _atlas_cache == null:
		_atlas_cache = _build_atlas()
	mat.albedo_texture = _atlas_cache
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	mat.roughness = 0.95
	mi.material_override = mat
	add_child(mi)

	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	var col_shape := CollisionShape3D.new()
	col_shape.shape = mesh.create_trimesh_shape()
	sb.add_child(col_shape)
	add_child(sb)

	# Water plane at y = -0.62 (avoids Z-fighting with 0.5m terrain steps)
	var water := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(float(x_max - x_min), float(z_max - z_min))
	water.mesh = pm
	water.position = Vector3(float(x_min + x_max) * 0.5, -0.62, float(z_min + z_max) * 0.5)
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.15, 0.52, 0.78, 0.72)
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.roughness = 0.2
	water.material_override = wmat
	add_child(water)


func _build_atlas() -> ImageTexture:
	var imgs: Array[Image] = []
	var tw := 16
	var th := 16
	for tname in TILE_NAMES:
		var path := "res://assets/textures/%s.png" % tname
		var tex := load(path) as Texture2D
		var img := tex.get_image() if tex != null else Image.create(tw, th, false, Image.FORMAT_RGBA8)
		img.convert(Image.FORMAT_RGBA8)
		tw = img.get_width()
		th = img.get_height()
		imgs.append(img)

	var atlas := Image.create(tw * imgs.size(), th, false, Image.FORMAT_RGBA8)
	for i in range(imgs.size()):
		atlas.blit_rect(imgs[i], Rect2i(0, 0, tw, th), Vector2i(i * tw, 0))
	return ImageTexture.create_from_image(atlas)


func _tile_indices(surf: int) -> Vector2i:
	match surf:
		TerrainGen.Surface.DIRT:
			return Vector2i(0, 0)
		TerrainGen.Surface.SAND:
			return Vector2i(3, 3)
		TerrainGen.Surface.ROCK, TerrainGen.Surface.WATER:
			return Vector2i(4, 4)
	return Vector2i(1, 2) # GRASS: top=grass_top(1), side=grass_side(2)


func _add_block(st: SurfaceTool, x: float, z: float, s: float, h: float, surf: int, h_n: float, h_s: float, h_w: float, h_e: float) -> void:
	var idx := _tile_indices(surf)
	var t00 := Vector3(x, h, z)
	var t10 := Vector3(x + s, h, z)
	var t01 := Vector3(x, h, z + s)
	var t11 := Vector3(x + s, h, z + s)
	_quad(st, t00, t10, t11, t01, idx.x)

	if h > h_s:
		_quad(st, t01, t11, Vector3(x + s, h_s, z + s), Vector3(x, h_s, z + s), idx.y)
	if h > h_n:
		_quad(st, t10, t00, Vector3(x, h_n, z), Vector3(x + s, h_n, z), idx.y)
	if h > h_w:
		_quad(st, t00, t01, Vector3(x, h_w, z + s), Vector3(x, h_w, z), idx.y)
	if h > h_e:
		_quad(st, t11, t10, Vector3(x + s, h_e, z), Vector3(x + s, h_e, z + s), idx.y)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tile_idx: int) -> void:
	var u0 := float(tile_idx) / float(TILE_NAMES.size()) + 0.002
	var u1 := float(tile_idx + 1) / float(TILE_NAMES.size()) - 0.002
	st.set_uv(Vector2(u0, 0.002))
	st.add_vertex(a)
	st.set_uv(Vector2(u1, 0.002))
	st.add_vertex(b)
	st.set_uv(Vector2(u1, 0.998))
	st.add_vertex(c)
	st.set_uv(Vector2(u0, 0.002))
	st.add_vertex(a)
	st.set_uv(Vector2(u1, 0.998))
	st.add_vertex(c)
	st.set_uv(Vector2(u0, 0.998))
	st.add_vertex(d)
