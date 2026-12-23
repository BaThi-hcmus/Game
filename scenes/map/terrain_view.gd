class_name TerrainView
extends Node3D


func build(tgen: TerrainGen, x_min: int = -140, x_max: int = 140, z_min: int = -160, z_max: int = 60, step: int = 2) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for x in range(x_min, x_max, step):
		for z in range(z_min, z_max, step):
			var cx := float(x) + float(step) * 0.5
			var cz := float(z) + float(step) * 0.5
			var h := roundf(tgen.height_at(cx, cz))
			var col := _surface_color(tgen.surface_at(cx, cz))
			_add_block(st, float(x), float(z), float(step), h, col)

	st.generate_normals()
	var mesh := st.commit()

	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	mi.material_override = mat
	add_child(mi)

	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	var col_shape := CollisionShape3D.new()
	col_shape.shape = mesh.create_trimesh_shape()
	sb.add_child(col_shape)
	add_child(sb)

	# Water plane at y = -0.5
	var water := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(float(x_max - x_min), float(z_max - z_min))
	water.mesh = pm
	water.position = Vector3(float(x_min + x_max) * 0.5, -0.5, float(z_min + z_max) * 0.5)
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.15, 0.52, 0.78, 0.72)
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.roughness = 0.2
	water.material_override = wmat
	add_child(water)


func _add_block(st: SurfaceTool, x: float, z: float, s: float, h: float, c: Color) -> void:
	var b := h - 4.0
	var t00 := Vector3(x, h, z)
	var t10 := Vector3(x + s, h, z)
	var t01 := Vector3(x, h, z + s)
	var t11 := Vector3(x + s, h, z + s)
	var b00 := Vector3(x, b, z)
	var b10 := Vector3(x + s, b, z)
	var b01 := Vector3(x, b, z + s)
	var b11 := Vector3(x + s, b, z + s)

	# Top face
	_quad(st, t00, t10, t11, t01, c)
	# 4 side faces (slightly darker dirt/stone shade)
	var side_c := c.darkened(0.22)
	_quad(st, t01, t11, b11, b01, side_c)
	_quad(st, t10, t00, b00, b10, side_c)
	_quad(st, t00, t01, b01, b00, side_c)
	_quad(st, t11, t10, b10, b11, side_c)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	st.set_color(col)
	st.add_vertex(a)
	st.set_color(col)
	st.add_vertex(b)
	st.set_color(col)
	st.add_vertex(c)
	st.set_color(col)
	st.add_vertex(a)
	st.set_color(col)
	st.add_vertex(c)
	st.set_color(col)
	st.add_vertex(d)


func _surface_color(s: int) -> Color:
	match s:
		TerrainGen.Surface.DIRT:
			return Color(0.48, 0.36, 0.22)
		TerrainGen.Surface.SAND:
			return Color(0.76, 0.68, 0.45)
		TerrainGen.Surface.ROCK:
			return Color(0.42, 0.42, 0.45)
		TerrainGen.Surface.WATER:
			return Color(0.22, 0.35, 0.32)
	return Color(0.28, 0.55, 0.22)
