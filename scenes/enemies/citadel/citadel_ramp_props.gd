class_name CitadelRampProps
extends Node3D

## Dat coc go phong thu va duoc doc hai ben duong doc rong 24m cua Thanh Dich (dung MultiMesh).

static func build(tgen: TerrainGen, mat_lib: MedievalMaterialLibrary, night_fires: NightFireManager) -> CitadelRampProps:
	var root := CitadelRampProps.new()
	root.name = "CitadelRampProps"
	if tgen == null:
		return root

	var stake_xfs: Array[Transform3D] = []
	var torch_xfs: Array[Transform3D] = []
	var flame_xfs: Array[Transform3D] = []

	var pts: Array = CitadelTerrain.RAMP_POINTS
	var edge_off := CitadelTerrain.RAMP_HALF_W - 0.8
	var torch_idx := 0

	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var seg := b - a
		var seg_len := seg.length()
		var dir := seg / maxf(0.001, seg_len)
		var perp := Vector2(-dir.y, dir.x)
		var n_steps := maxi(1, int(floor(seg_len / 3.2)))
		for s in range(n_steps):
			var p := a.lerp(b, float(s) / float(n_steps))
			for side_v in [-1.0, 1.0]:
				var side := float(side_v)
				var ep: Vector2 = p + perp * (side * edge_off)
				var ey := tgen.quantized_height_at(ep.x, ep.y)
				# Angled wooden stake leaning slightly outward
				var yaw := atan2(dir.x, dir.y) + (0.25 if side > 0.0 else -0.25)
				var tilt := Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, side * 0.28)
				stake_xfs.append(Transform3D(tilt, Vector3(ep.x, ey + 0.55, ep.y)))
				# Every ~9.6m place a tall ramp torch
				if s % 3 == 0:
					var tp: Vector2 = p + perp * (side * (edge_off - 0.9))
					var ty := tgen.quantized_height_at(tp.x, tp.y)
					torch_xfs.append(Transform3D(Basis.IDENTITY, Vector3(tp.x, ty + 1.05, tp.y)))
					flame_xfs.append(Transform3D(Basis.IDENTITY, Vector3(tp.x, ty + 2.25, tp.y)))
					if night_fires != null:
						night_fires.register_fire_source(
							"citadel_ramp_%d" % torch_idx,
							Vector3(tp.x, ty + 2.25, tp.y),
							ty, 6.4, 1.05, (torch_idx % 4 == 0)
						)
						torch_idx += 1

	root._add_mm("RampStakes", _make_stake_mesh(), mat_lib.timber_material(false) if mat_lib != null else null, stake_xfs)
	root._add_mm("RampTorches", _make_pole_mesh(), mat_lib.timber_material(true) if mat_lib != null else null, torch_xfs)
	var f_mat := StandardMaterial3D.new()
	f_mat.albedo_color = Color(1.0, 0.58, 0.16)
	f_mat.emission_enabled = true
	f_mat.emission = Color(1.0, 0.48, 0.12)
	f_mat.emission_energy_multiplier = 2.6
	root._add_mm("RampFlames", _make_flame_mesh(), f_mat, flame_xfs)
	return root


func _add_mm(node_name: String, mesh: Mesh, mat: Material, xfs: Array[Transform3D]) -> void:
	if xfs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in range(xfs.size()):
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


static func _make_stake_mesh() -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = 0.04
	m.bottom_radius = 0.14
	m.height = 1.45
	m.radial_segments = 6
	return m


static func _make_pole_mesh() -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = 0.09
	m.bottom_radius = 0.12
	m.height = 2.2
	m.radial_segments = 6
	return m


static func _make_flame_mesh() -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = 0.24
	m.height = 0.52
	m.radial_segments = 6
	m.rings = 4
	return m
