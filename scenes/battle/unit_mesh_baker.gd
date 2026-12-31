class_name UnitMeshBaker
extends RefCounted

## Gop cac MeshInstance3D con cua model .glb linh thanh 1 ArrayMesh duy nhat (1 surface).
## Ghi part_id va toa do khop xoay (pivot trong khong gian body) vao ARRAY_TEX_UV va ARRAY_TEX_UV2
## de shader GL Compatibility xoay tay/chan/than chinh xac 32-bit.

enum VisualKind {
	SOLDIER_INFANTRY = 0,
	SOLDIER_ARCHER = 1,
	SOLDIER_CAVALRY = 2,
	ENEMY_MELEE = 3,
	ENEMY_RANGED = 4,
	ENEMY_CAVALRY = 5,
}

const MODEL_PATHS := {
	VisualKind.SOLDIER_INFANTRY: "res://assets/models/soldier_infantry.glb",
	VisualKind.SOLDIER_ARCHER: "res://assets/models/soldier_archer.glb",
	VisualKind.SOLDIER_CAVALRY: "res://assets/models/soldier_cavalry.glb",
	VisualKind.ENEMY_MELEE: "res://assets/models/enemy_melee.glb",
	VisualKind.ENEMY_RANGED: "res://assets/models/enemy_ranged.glb",
	VisualKind.ENEMY_CAVALRY: "res://assets/models/soldier_cavalry.glb",
}

static var _mesh_cache: Dictionary = {}


static func get_baked_mesh(kind: int) -> ArrayMesh:
	if _mesh_cache.has(kind):
		return _mesh_cache[kind] as ArrayMesh
	var path: String = MODEL_PATHS.get(kind, "res://assets/models/soldier_infantry.glb")
	var recolor_enemy := (kind == VisualKind.ENEMY_CAVALRY)
	var mesh := bake_from_glb(path, recolor_enemy)
	_mesh_cache[kind] = mesh
	return mesh


static func clear_cache() -> void:
	_mesh_cache.clear()


static func bake_from_glb(glb_path: String, recolor_enemy: bool = false) -> ArrayMesh:
	var packed: PackedScene = load(glb_path)
	if packed == null:
		return ArrayMesh.new()
	var inst: Node = packed.instantiate()
	var body := inst.find_child("body", true, false)
	if body == null:
		body = inst

	var out_verts := PackedVector3Array()
	var out_norms := PackedVector3Array()
	var out_cols := PackedColorArray()
	var out_uvs := PackedVector2Array()
	var out_uv2s := PackedVector2Array()
	var out_indices := PackedInt32Array()

	_collect_recursive(body, Transform3D.IDENTITY, true, recolor_enemy, out_verts, out_norms, out_cols, out_uvs, out_uv2s, out_indices)
	inst.free()

	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = out_verts
	arr[Mesh.ARRAY_NORMAL] = out_norms
	arr[Mesh.ARRAY_COLOR] = out_cols
	arr[Mesh.ARRAY_TEX_UV] = out_uvs
	arr[Mesh.ARRAY_TEX_UV2] = out_uv2s
	arr[Mesh.ARRAY_INDEX] = out_indices

	var baked := ArrayMesh.new()
	if not out_verts.is_empty() and not out_indices.is_empty():
		baked.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return baked


static func _part_id_for_name(node_name: String) -> float:
	var n := node_name.to_lower()
	if n.begins_with("head"):
		return 1.0
	if n.begins_with("arm_l"):
		return 2.0
	if n.begins_with("arm_r"):
		return 3.0
	if n.begins_with("leg_l") or n.begins_with("leg_fl") or n.begins_with("leg_br"):
		return 4.0
	if n.begins_with("leg_r") or n.begins_with("leg_fr") or n.begins_with("leg_bl"):
		return 5.0
	return 0.0


static func _collect_recursive(
	node: Node,
	parent_xf: Transform3D,
	is_root: bool,
	recolor_enemy: bool,
	out_verts: PackedVector3Array,
	out_norms: PackedVector3Array,
	out_cols: PackedColorArray,
	out_uvs: PackedVector2Array,
	out_uv2s: PackedVector2Array,
	out_indices: PackedInt32Array
) -> void:
	var cur_xf := parent_xf
	if not is_root and node is Node3D:
		cur_xf = parent_xf * (node as Node3D).transform

	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var part_id := _part_id_for_name(mi.name)
			var pivot := cur_xf.origin
			if part_id == 0.0:
				pivot = Vector3(0.0, 0.75, 0.0)
			var uv_val := Vector2(part_id, pivot.x)
			var uv2_val := Vector2(pivot.y, pivot.z)
			var basis_inv_t := cur_xf.basis.inverse().transposed()

			for si in range(mi.mesh.get_surface_count()):
				var sa := mi.mesh.surface_get_arrays(si)
				if sa.is_empty():
					continue
				var verts: PackedVector3Array = sa[Mesh.ARRAY_VERTEX]
				if verts.is_empty():
					continue
				var norms: PackedVector3Array = sa[Mesh.ARRAY_NORMAL] if sa[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
				var cols: PackedColorArray = sa[Mesh.ARRAY_COLOR] if sa[Mesh.ARRAY_COLOR] != null else PackedColorArray()
				var idxs: PackedInt32Array = sa[Mesh.ARRAY_INDEX] if sa[Mesh.ARRAY_INDEX] != null else PackedInt32Array()

				var base_v := out_verts.size()
				for vi in range(verts.size()):
					out_verts.append(cur_xf * verts[vi])
					if vi < norms.size():
						out_norms.append((basis_inv_t * norms[vi]).normalized())
					else:
						out_norms.append(Vector3.UP)
					var col := cols[vi] if vi < cols.size() else Color.WHITE
					if recolor_enemy and col.b > col.r + 0.06:
						col = Color(0.58, 0.14, 0.12, col.a)
					out_cols.append(col)
					out_uvs.append(uv_val)
					out_uv2s.append(uv2_val)

				if idxs.is_empty():
					for vi in range(verts.size()):
						out_indices.append(base_v + vi)
				else:
					for ii in range(idxs.size()):
						out_indices.append(base_v + idxs[ii])

	for ch in node.get_children():
		_collect_recursive(ch, cur_xf, false, recolor_enemy, out_verts, out_norms, out_cols, out_uvs, out_uv2s, out_indices)
