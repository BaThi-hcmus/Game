class_name ArmyRenderer
extends Node3D

## Ve toan bo linh Thuong (Ta + Dich) bang 6 MultiMeshInstance3D + 1 MultiMesh bong tron.
## Cap nhat nhanh qua MultiMesh.buffer (PackedFloat32Array) de giam toi da overhead GDScript->C++.

const MAX_PER_KIND := 600
const MAX_SHADOWS := 1200
const FLOATS_PER_INSTANCE := 20 # 12 (Transform3D 3x4) + 4 (Color) + 4 (CustomData)
const UNIT_SHADER_PATH := "res://assets/shaders/unit_multimesh.gdshader"
const MAX_RENDER_DIST_SQ := 260.0 * 260.0

var _cam: Camera3D = null
var _cam_pos: Vector3 = Vector3.ZERO
var _cam_fwd: Vector3 = Vector3.FORWARD
var _has_cam: bool = false

var _mmis: Array[MultiMeshInstance3D] = []
var _mms: Array[MultiMesh] = []
var _buffers: Array[PackedFloat32Array] = []
var _counts: PackedInt32Array = PackedInt32Array()

var _shadow_mmi: MultiMeshInstance3D
var _shadow_mm: MultiMesh
var _shadow_buf: PackedFloat32Array = PackedFloat32Array()
var _shadow_count: int = 0

var _unit_mat: ShaderMaterial
var _shadow_mat: ShaderMaterial
var _world_aabb := AABB(Vector3(-250.0, -25.0, -480.0), Vector3(950.0, 100.0, 800.0))


func _init() -> void:
	name = "ArmyRenderer"
	_setup_materials()
	_setup_unit_multimeshes()
	_setup_shadow_multimesh()


func _setup_materials() -> void:
	_unit_mat = ShaderMaterial.new()
	_unit_mat.shader = load(UNIT_SHADER_PATH) as Shader

	var sh_code := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
void fragment() {
	vec2 d = UV * 2.0 - vec2(1.0);
	float r2 = dot(d, d);
	if (r2 > 1.0) discard;
	float alpha = (1.0 - r2) * 0.36;
	ALBEDO = vec3(0.04, 0.05, 0.04);
	ALPHA = alpha;
}
"""
	var sh := Shader.new()
	sh.code = sh_code
	_shadow_mat = ShaderMaterial.new()
	_shadow_mat.shader = sh


func _setup_unit_multimeshes() -> void:
	_counts.resize(6)
	_counts.fill(0)

	for k in range(6):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = UnitMeshBaker.get_baked_mesh(k)
		mm.instance_count = MAX_PER_KIND
		mm.visible_instance_count = 0

		var buf := PackedFloat32Array()
		buf.resize(MAX_PER_KIND * FLOATS_PER_INSTANCE)
		_buffers.append(buf)
		_mms.append(mm)

		var mmi := MultiMeshInstance3D.new()
		mmi.name = "KindMM_%d" % k
		mmi.multimesh = mm
		mmi.material_override = _unit_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.custom_aabb = _world_aabb
		add_child(mmi)
		_mmis.append(mmi)


func _setup_shadow_multimesh() -> void:
	var q := PlaneMesh.new()
	q.size = Vector2(1.15, 1.15)
	_shadow_mm = MultiMesh.new()
	_shadow_mm.transform_format = MultiMesh.TRANSFORM_3D
	_shadow_mm.use_colors = false
	_shadow_mm.use_custom_data = false
	_shadow_mm.mesh = q
	_shadow_mm.instance_count = MAX_SHADOWS
	_shadow_mm.visible_instance_count = 0

	_shadow_buf.resize(MAX_SHADOWS * 12)

	_shadow_mmi = MultiMeshInstance3D.new()
	_shadow_mmi.name = "BlobShadows"
	_shadow_mmi.multimesh = _shadow_mm
	_shadow_mmi.material_override = _shadow_mat
	_shadow_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow_mmi.custom_aabb = _world_aabb
	add_child(_shadow_mmi)


func set_camera(cam: Camera3D) -> void:
	_cam = cam
	_has_cam = (cam != null and is_instance_valid(cam))
	if _has_cam:
		_cam_pos = cam.global_position
		_cam_fwd = -cam.global_transform.basis.z


func begin_frame() -> void:
	_counts.fill(0)
	_shadow_count = 0
	if _cam != null and is_instance_valid(_cam):
		_has_cam = true
		_cam_pos = _cam.global_position
		_cam_fwd = -_cam.global_transform.basis.z
	else:
		_has_cam = false


func push_unit(
	kind: int,
	px: float,
	py: float,
	pz: float,
	yaw: float,
	anim_state: float,
	phase: float,
	hit_flash: float,
	seed: float,
	tint: Color = Color.WHITE
) -> void:
	if kind < 0 or kind >= 6:
		return
	if _has_cam:
		var dx := px - _cam_pos.x
		var dy := py - _cam_pos.y
		var dz := pz - _cam_pos.z
		var d2 := dx * dx + dy * dy + dz * dz
		if d2 > MAX_RENDER_DIST_SQ:
			return
		# Cat don vi nam sau lung camera (tru vong an toan 16m quanh tam camera)
		if d2 > 256.0 and (dx * _cam_fwd.x + dy * _cam_fwd.y + dz * _cam_fwd.z) < -12.0:
			return
	var idx := _counts[kind]
	if idx >= MAX_PER_KIND:
		return
	_counts[kind] = idx + 1

	var c := cos(yaw)
	var s := sin(yaw)
	var off := idx * FLOATS_PER_INSTANCE
	var buf := _buffers[kind]
	# Transform3D 3x4 row-major: basis_x=(c,0,s), basis_y=(0,1,0), basis_z=(-s,0,c)
	buf[off + 0] = c
	buf[off + 1] = 0.0
	buf[off + 2] = -s
	buf[off + 3] = px
	buf[off + 4] = 0.0
	buf[off + 5] = 1.0
	buf[off + 6] = 0.0
	buf[off + 7] = py
	buf[off + 8] = s
	buf[off + 9] = 0.0
	buf[off + 10] = c
	buf[off + 11] = pz
	# Color
	buf[off + 12] = tint.r
	buf[off + 13] = tint.g
	buf[off + 14] = tint.b
	buf[off + 15] = tint.a
	# CustomData
	buf[off + 16] = anim_state
	buf[off + 17] = phase
	buf[off + 18] = hit_flash
	buf[off + 19] = seed

	if _shadow_count < MAX_SHADOWS and anim_state < 2.5:
		var soff := _shadow_count * 12
		var sc := 1.45 if (kind == UnitMeshBaker.VisualKind.SOLDIER_CAVALRY or kind == UnitMeshBaker.VisualKind.ENEMY_CAVALRY) else 1.0
		_shadow_buf[soff + 0] = sc
		_shadow_buf[soff + 1] = 0.0
		_shadow_buf[soff + 2] = 0.0
		_shadow_buf[soff + 3] = px
		_shadow_buf[soff + 4] = 0.0
		_shadow_buf[soff + 5] = 1.0
		_shadow_buf[soff + 6] = 0.0
		_shadow_buf[soff + 7] = py + 0.04
		_shadow_buf[soff + 8] = 0.0
		_shadow_buf[soff + 9] = 0.0
		_shadow_buf[soff + 10] = sc
		_shadow_buf[soff + 11] = pz
		_shadow_count += 1


func commit_frame() -> void:
	for k in range(6):
		var cnt := _counts[k]
		var mm := _mms[k]
		mm.visible_instance_count = cnt
		if cnt > 0:
			mm.buffer = _buffers[k]
	_shadow_mm.visible_instance_count = _shadow_count
	if _shadow_count > 0:
		_shadow_mm.buffer = _shadow_buf


func get_total_visible() -> int:
	var tot := 0
	for k in range(6):
		tot += _counts[k]
	return tot
