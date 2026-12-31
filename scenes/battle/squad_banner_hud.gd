class_name SquadBannerHud
extends Node3D

## Co hieu thanh mau cap Doi ve bang dung 2 MultiMeshInstance3D (nen + thanh mau).
## Khong dung Label3D hay 108 node con -> giu 60 FPS tren Intel UHD 620.

const MAX_BANNERS := 36

var _bg_mmi: MultiMeshInstance3D
var _bg_mm: MultiMesh
var _bg_buf := PackedFloat32Array()

var _fg_mmi: MultiMeshInstance3D
var _fg_mm: MultiMesh
var _fg_buf := PackedFloat32Array()

var _world_aabb := AABB(Vector3(-250.0, -25.0, -480.0), Vector3(950.0, 120.0, 800.0))


func _init() -> void:
	name = "SquadBannerHud"
	_setup_multimeshes()


func _setup_multimeshes() -> void:
	var sh_code := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, unshaded;
void vertex() {
	vec3 center = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 cam_r = normalize(vec3(INV_VIEW_MATRIX[0].x, INV_VIEW_MATRIX[0].y, INV_VIEW_MATRIX[0].z));
	vec3 cam_u = normalize(vec3(INV_VIEW_MATRIX[1].x, INV_VIEW_MATRIX[1].y, INV_VIEW_MATRIX[1].z));
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	vec3 world_pos = center + cam_r * (VERTEX.x * sx) + cam_u * (VERTEX.y * sy);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a;
}
"""
	var sh := Shader.new()
	sh.code = sh_code
	var mat := ShaderMaterial.new()
	mat.shader = sh

	var q := QuadMesh.new()
	q.size = Vector2(2.2, 0.24)

	_bg_mm = MultiMesh.new()
	_bg_mm.transform_format = MultiMesh.TRANSFORM_3D
	_bg_mm.use_colors = true
	_bg_mm.use_custom_data = false
	_bg_mm.mesh = q
	_bg_mm.instance_count = MAX_BANNERS
	_bg_mm.visible_instance_count = 0
	_bg_buf.resize(MAX_BANNERS * 16)

	_bg_mmi = MultiMeshInstance3D.new()
	_bg_mmi.name = "BannerBG"
	_bg_mmi.multimesh = _bg_mm
	_bg_mmi.material_override = mat
	_bg_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bg_mmi.custom_aabb = _world_aabb
	add_child(_bg_mmi)

	var q_fg := QuadMesh.new()
	q_fg.size = Vector2(2.08, 0.16)

	_fg_mm = MultiMesh.new()
	_fg_mm.transform_format = MultiMesh.TRANSFORM_3D
	_fg_mm.use_colors = true
	_fg_mm.use_custom_data = false
	_fg_mm.mesh = q_fg
	_fg_mm.instance_count = MAX_BANNERS
	_fg_mm.visible_instance_count = 0
	_fg_buf.resize(MAX_BANNERS * 16)

	_fg_mmi = MultiMeshInstance3D.new()
	_fg_mmi.name = "BannerFG"
	_fg_mmi.multimesh = _fg_mm
	_fg_mmi.material_override = mat
	_fg_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fg_mmi.custom_aabb = _world_aabb
	add_child(_fg_mmi)


func sync_from_brain(brain: SquadBrain, cam_pos: Vector3 = Vector3.ZERO, has_cam: bool = false) -> void:
	if brain == null:
		_bg_mm.visible_instance_count = 0
		_fg_mm.visible_instance_count = 0
		return

	var used := 0
	for sid in brain.squads.keys():
		if used >= MAX_BANNERS:
			break
		var sq: Dictionary = brain.squads[sid]
		var alive_cnt := int(sq.get("alive_count", 0))
		if alive_cnt <= 0:
			continue
		var c: Vector3 = sq.get("centroid", sq.get("anchor", Vector3.ZERO))
		if has_cam and c.distance_squared_to(cam_pos) > 175.0 * 175.0:
			continue

		var px := c.x
		var py := c.y + 3.4
		var pz := c.z

		var boff := used * 16
		_bg_buf[boff + 0] = 1.0; _bg_buf[boff + 1] = 0.0; _bg_buf[boff + 2] = 0.0; _bg_buf[boff + 3] = px
		_bg_buf[boff + 4] = 0.0; _bg_buf[boff + 5] = 1.0; _bg_buf[boff + 6] = 0.0; _bg_buf[boff + 7] = py
		_bg_buf[boff + 8] = 0.0; _bg_buf[boff + 9] = 0.0; _bg_buf[boff + 10] = 1.0; _bg_buf[boff + 11] = pz
		_bg_buf[boff + 12] = 0.08; _bg_buf[boff + 13] = 0.08; _bg_buf[boff + 14] = 0.10; _bg_buf[boff + 15] = 0.85

		var hp_sum := float(sq.get("hp_sum", 1))
		var max_hp_sum := maxf(1.0, float(sq.get("max_hp_sum", 1)))
		var ratio := maxf(0.03, clampf(hp_sum / max_hp_sum, 0.0, 1.0))
		var fac := int(sq.get("faction", 0))

		_fg_buf[boff + 0] = ratio; _fg_buf[boff + 1] = 0.0; _fg_buf[boff + 2] = 0.0; _fg_buf[boff + 3] = px
		_fg_buf[boff + 4] = 0.0; _fg_buf[boff + 5] = 1.0; _fg_buf[boff + 6] = 0.0; _fg_buf[boff + 7] = py
		_fg_buf[boff + 8] = 0.0; _fg_buf[boff + 9] = 0.0; _fg_buf[boff + 10] = 1.0; _fg_buf[boff + 11] = pz + 0.02
		if fac == 0:
			_fg_buf[boff + 12] = 0.22; _fg_buf[boff + 13] = 0.72; _fg_buf[boff + 14] = 0.98; _fg_buf[boff + 15] = 0.95
		else:
			_fg_buf[boff + 12] = 0.94; _fg_buf[boff + 13] = 0.24; _fg_buf[boff + 14] = 0.22; _fg_buf[boff + 15] = 0.95
		used += 1

	_bg_mm.visible_instance_count = used
	_fg_mm.visible_instance_count = used
	if used > 0:
		_bg_mm.buffer = _bg_buf
		_fg_mm.buffer = _fg_buf
