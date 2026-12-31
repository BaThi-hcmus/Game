class_name SquadFormationGhost
extends Node3D

## Hien thi bong mo doi hinh 30 linh + khung vien & mui ten huong mat khi nguoi choi
## chon vi tri bay tran cho 1 Doi Vien Chinh quanh Tuong.

const MAX_GHOST_UNITS := 30

var _mmi: MultiMeshInstance3D
var _mm: MultiMesh
var _buf := PackedFloat32Array()
var _mat: ShaderMaterial
var _box_mi: MeshInstance3D
var _imm: ImmediateMesh
var _line_mat: StandardMaterial3D


func _init() -> void:
	name = "SquadFormationGhost"
	visible = false
	_setup_nodes()


func _setup_nodes() -> void:
	var sh_code := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;
uniform vec4 ghost_color = vec4(0.28, 0.88, 1.0, 0.45);
void fragment() {
	ALBEDO = ghost_color.rgb;
	ALPHA = ghost_color.a;
}
"""
	var sh := Shader.new()
	sh.code = sh_code
	_mat = ShaderMaterial.new()
	_mat.shader = sh

	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = false
	_mm.use_custom_data = false
	_mm.mesh = UnitMeshBaker.get_baked_mesh(UnitMeshBaker.VisualKind.SOLDIER_INFANTRY)
	_mm.instance_count = MAX_GHOST_UNITS
	_mm.visible_instance_count = 0
	_buf.resize(MAX_GHOST_UNITS * 12)

	_mmi = MultiMeshInstance3D.new()
	_mmi.multimesh = _mm
	_mmi.material_override = _mat
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mmi)

	_imm = ImmediateMesh.new()
	_line_mat = StandardMaterial3D.new()
	_line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line_mat.vertex_color_use_as_albedo = true
	_line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_line_mat.no_depth_test = true
	_box_mi = MeshInstance3D.new()
	_box_mi.mesh = _imm
	_box_mi.material_override = _line_mat
	_box_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_box_mi)


func show_ghost(
	unit_count: int,
	visual_kind: int,
	cols: int,
	center: Vector3,
	yaw: float,
	valid: bool,
	tgen: TerrainGen,
	other_anchors: Array = []
) -> void:
	visible = true
	var cnt := clampi(unit_count, 1, MAX_GHOST_UNITS)
	var baked := UnitMeshBaker.get_baked_mesh(visual_kind)
	if _mm.mesh != baked:
		_mm.mesh = baked

	_mat.set_shader_parameter("ghost_color", Color(0.28, 0.90, 1.0, 0.48) if valid else Color(1.0, 0.45, 0.22, 0.48))

	var spacing := 1.75 if (visual_kind == UnitMeshBaker.VisualKind.SOLDIER_CAVALRY or visual_kind == UnitMeshBaker.VisualKind.ENEMY_CAVALRY) else 1.25
	var c := cos(yaw)
	var s := sin(yaw)
	var half_cols := float(cols - 1) * 0.5
	var rows := int(ceil(float(cnt) / float(cols)))

	for i in range(cnt):
		var lx := (float(i % cols) - half_cols) * spacing
		var lz := -float(i / cols) * spacing
		var wx := center.x + lx * c + lz * s
		var wz := center.z + lx * s - lz * c
		var wy := tgen.walkable_height_at(wx, wz) if tgen != null else center.y
		var off := i * 12
		_buf[off + 0] = c; _buf[off + 1] = 0.0; _buf[off + 2] = -s; _buf[off + 3] = wx
		_buf[off + 4] = 0.0; _buf[off + 5] = 1.0; _buf[off + 6] = 0.0; _buf[off + 7] = wy
		_buf[off + 8] = s; _buf[off + 9] = 0.0; _buf[off + 10] = c; _buf[off + 11] = wz

	_mm.visible_instance_count = cnt
	_mm.buffer = _buf

	_imm.clear_surfaces()
	_imm.surface_begin(Mesh.PRIMITIVE_LINES)
	var col_line := Color(0.35, 0.95, 1.0, 0.9) if valid else Color(1.0, 0.42, 0.22, 0.9)
	_draw_rect_box(center, c, s, float(cols) * spacing * 0.52, float(rows) * spacing, tgen, col_line)
	# Mui ten chi huong mat
	var tip_z := 2.4
	var p_base := _xform_ground(center, c, s, 0.0, 0.4, tgen)
	var p_tip := _xform_ground(center, c, s, 0.0, tip_z, tgen)
	var p_l := _xform_ground(center, c, s, -0.7, tip_z - 0.8, tgen)
	var p_r := _xform_ground(center, c, s, 0.7, tip_z - 0.8, tgen)
	_add_line(p_base, p_tip, col_line)
	_add_line(p_tip, p_l, col_line)
	_add_line(p_tip, p_r, col_line)

	for oa in other_anchors:
		if oa is Vector3:
			_draw_rect_box(oa as Vector3, c, s, 3.2, 4.2, tgen, Color(0.45, 0.95, 0.52, 0.45))

	_imm.surface_end()


func hide_ghost() -> void:
	visible = false
	_mm.visible_instance_count = 0
	_imm.clear_surfaces()


func _xform_ground(center: Vector3, c: float, s: float, lx: float, lz: float, tgen: TerrainGen) -> Vector3:
	var wx := center.x + lx * c + lz * s
	var wz := center.z + lx * s - lz * c
	var wy := (tgen.walkable_height_at(wx, wz) if tgen != null else center.y) + 0.14
	return Vector3(wx, wy, wz)


func _draw_rect_box(center: Vector3, c: float, s: float, hw: float, depth: float, tgen: TerrainGen, col: Color) -> void:
	var p0 := _xform_ground(center, c, s, -hw, 0.6, tgen)
	var p1 := _xform_ground(center, c, s, hw, 0.6, tgen)
	var p2 := _xform_ground(center, c, s, hw, -depth, tgen)
	var p3 := _xform_ground(center, c, s, -hw, -depth, tgen)
	_add_line(p0, p1, col)
	_add_line(p1, p2, col)
	_add_line(p2, p3, col)
	_add_line(p3, p0, col)


func _add_line(a: Vector3, b: Vector3, col: Color) -> void:
	_imm.surface_set_color(col)
	_imm.surface_add_vertex(a)
	_imm.surface_set_color(col)
	_imm.surface_add_vertex(b)
