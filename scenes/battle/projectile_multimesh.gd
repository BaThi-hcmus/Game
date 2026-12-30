class_name ProjectileMultiMesh
extends MultiMeshInstance3D

## Ve toan bo mui ten bay hinh parabol trong BattleSim bang 1 MultiMeshInstance3D duy nhat.

const MAX_ARROWS := BattleSim.MAX_ARROWS

var _mm: MultiMesh
var _buf := PackedFloat32Array()


func _init() -> void:
	name = "ProjectileMultiMesh"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.06, 0.06, 0.78)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.88, 0.78, 0.54)
	mat.roughness = 0.75

	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = false
	_mm.use_custom_data = false
	_mm.mesh = mesh
	_mm.instance_count = MAX_ARROWS
	_mm.visible_instance_count = 0

	_buf.resize(MAX_ARROWS * 12)
	multimesh = _mm
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-250.0, -25.0, -480.0), Vector3(950.0, 120.0, 800.0))


func sync_from_sim(sim: BattleSim) -> void:
	if sim == null:
		_mm.visible_instance_count = 0
		return
	var act := sim.arrow_active
	var cnt := 0
	for a in range(MAX_ARROWS):
		if act[a] == 0:
			continue
		var dur := maxf(0.05, sim.arrow_dur[a])
		var t := clampf(sim.arrow_elapsed[a] / dur, 0.0, 1.0)
		var x0 := sim.arrow_x0[a]
		var y0 := sim.arrow_y0[a]
		var z0 := sim.arrow_z0[a]
		var x1 := sim.arrow_x1[a]
		var y1 := sim.arrow_y1[a]
		var z1 := sim.arrow_z1[a]

		var dist := Vector2(x1 - x0, z1 - z0).length()
		var arc_h := clampf(dist * 0.18, 0.6, 4.2)

		var px := lerpf(x0, x1, t)
		var py := lerpf(y0, y1, t) + 4.0 * arc_h * t * (1.0 - t)
		var pz := lerpf(z0, z1, t)

		var vx := (x1 - x0) / dur
		var vy := (y1 - y0) / dur + 4.0 * arc_h * (1.0 - 2.0 * t) / dur
		var vz := (z1 - z0) / dur
		var dir := Vector3(vx, vy, vz).normalized()
		if dir.length_squared() < 0.001:
			dir = Vector3.FORWARD
		var right := Vector3.UP.cross(dir)
		if right.length_squared() < 0.001:
			right = Vector3.RIGHT
		else:
			right = right.normalized()
		var up := dir.cross(right).normalized()

		var off := cnt * 12
		_buf[off + 0] = right.x
		_buf[off + 1] = up.x
		_buf[off + 2] = dir.x
		_buf[off + 3] = px
		_buf[off + 4] = right.y
		_buf[off + 5] = up.y
		_buf[off + 6] = dir.y
		_buf[off + 7] = py
		_buf[off + 8] = right.z
		_buf[off + 9] = up.z
		_buf[off + 10] = dir.z
		_buf[off + 11] = pz
		cnt += 1

	_mm.visible_instance_count = cnt
	if cnt > 0:
		_mm.buffer = _buf
