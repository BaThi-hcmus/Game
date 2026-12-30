class_name MedievalMaterialLibrary
extends RefCounted

const TRIPLANAR_SHADER_PATH := "res://assets/shaders/triplanar_medieval.gdshader"
const NIGHT_WINDOW_SHADER_PATH := "res://assets/shaders/night_window_medieval.gdshader"

const CHARACTER_MODEL_PREFIXES := [
	"general",
	"soldier_",
	"enemy_melee",
	"enemy_ranged",
	"enemy_boss",
	"woodcutter",
	"miner",
	"builder.",
	"carpenter",
	"stonemason",
	"smelter_worker",
	"garrison_commander",
	"crocodile",
	"farmer",
	"village_elder",
	"chicken",
]

var theme: ArtThemeResource = null
var _shader: Shader = null
var _tex_stone: Texture2D = null
var _tex_wood: Texture2D = null
var _tex_rock: Texture2D = null
var _tex_noise: Texture2D = null
var _tex_grass_card: Texture2D = null
var _tex_reeds_card: Texture2D = null
var _tex_pine_branch: Texture2D = null
var _tex_foliage_oak: Texture2D = null
var _tex_foliage_birch: Texture2D = null
var _tex_foliage_spruce: Texture2D = null
var _tex_foliage_olive_pine: Texture2D = null
var _tex_roof_tile: Texture2D = null
var _tex_plaster: Texture2D = null
var _tex_cloth: Texture2D = null
var _tex_rice_paddy: Texture2D = null
var _night_window_mat: Material = null
var _cache: Dictionary = {}


func _init(p_theme: ArtThemeResource = null) -> void:
	theme = p_theme if p_theme != null else ArtThemeResource.new()
	if ResourceLoader.exists(TRIPLANAR_SHADER_PATH):
		_shader = ResourceLoader.load(TRIPLANAR_SHADER_PATH) as Shader
	if ResourceLoader.exists("res://assets/textures/medieval_stone.png"):
		_tex_stone = load("res://assets/textures/medieval_stone.png") as Texture2D
	if ResourceLoader.exists("res://assets/textures/medieval_wood.png"):
		_tex_wood = load("res://assets/textures/medieval_wood.png") as Texture2D
	if ResourceLoader.exists("res://assets/textures/medieval_rock.png"):
		_tex_rock = load("res://assets/textures/medieval_rock.png") as Texture2D
	if ResourceLoader.exists("res://assets/textures/medieval_noise.png"):
		_tex_noise = load("res://assets/textures/medieval_noise.png") as Texture2D
	if ResourceLoader.exists("res://assets/textures/medieval_grass_card.png"):
		_tex_grass_card = load("res://assets/textures/medieval_grass_card.png") as Texture2D
	if ResourceLoader.exists("res://assets/textures/medieval_reeds_card.png"):
		_tex_reeds_card = load("res://assets/textures/medieval_reeds_card.png") as Texture2D
	if ResourceLoader.exists("res://assets/textures/medieval_pine_branch.png"):
		_tex_pine_branch = load("res://assets/textures/medieval_pine_branch.png") as Texture2D
	if ResourceLoader.exists("res://assets/textures/foliage_oak.png"):
		_tex_foliage_oak = load("res://assets/textures/foliage_oak.png") as Texture2D
	if ResourceLoader.exists("res://assets/textures/foliage_birch.png"):
		_tex_foliage_birch = load("res://assets/textures/foliage_birch.png") as Texture2D
	if ResourceLoader.exists("res://assets/textures/foliage_spruce.png"):
		_tex_foliage_spruce = load("res://assets/textures/foliage_spruce.png") as Texture2D
	if ResourceLoader.exists("res://assets/textures/foliage_olive_pine.png"):
		_tex_foliage_olive_pine = load("res://assets/textures/foliage_olive_pine.png") as Texture2D
	if ResourceLoader.exists("res://assets/textures/medieval_roof_tile.png"):
		_tex_roof_tile = load("res://assets/textures/medieval_roof_tile.png") as Texture2D
	if ResourceLoader.exists("res://assets/textures/medieval_plaster.png"):
		_tex_plaster = load("res://assets/textures/medieval_plaster.png") as Texture2D
	if ResourceLoader.exists("res://assets/textures/medieval_cloth.png"):
		_tex_cloth = load("res://assets/textures/medieval_cloth.png") as Texture2D
	if ResourceLoader.exists("res://assets/textures/medieval_rice_paddy.png"):
		_tex_rice_paddy = load("res://assets/textures/medieval_rice_paddy.png") as Texture2D


func _make_triplanar(
	key: String,
	kind: int,
	p_col: Color,
	s_col: Color,
	m_col: Color,
	scale_val: float,
	use_world_y: bool = false,
	rough: float = 0.90
) -> Material:
	if _cache.has(key):
		return _cache[key] as Material
	if _shader == null:
		var fallback := StandardMaterial3D.new()
		fallback.albedo_color = p_col
		fallback.roughness = rough
		_cache[key] = fallback
		return fallback
	var sm := ShaderMaterial.new()
	sm.shader = _shader
	sm.set_shader_parameter("mat_kind", kind)
	sm.set_shader_parameter("primary_color", p_col)
	sm.set_shader_parameter("secondary_color", s_col)
	sm.set_shader_parameter("moss_color", m_col)
	sm.set_shader_parameter("uv_scale", scale_val)
	sm.set_shader_parameter("moss_height", theme.wall_moss_height_meters)
	sm.set_shader_parameter("ao_strength", theme.wall_ao_strength)
	sm.set_shader_parameter("base_roughness", rough)
	sm.set_shader_parameter("detail_fade_start", theme.detail_fade_start_dist)
	sm.set_shader_parameter("detail_fade_end", theme.detail_fade_end_dist)
	sm.set_shader_parameter("use_world_y_for_moss", use_world_y)
	sm.set_shader_parameter("ground_ref_y", 0.0)
	if _tex_stone != null:
		sm.set_shader_parameter("tex_stone", _tex_stone)
	if _tex_wood != null:
		sm.set_shader_parameter("tex_wood", _tex_wood)
	if _tex_rock != null:
		sm.set_shader_parameter("tex_rock", _tex_rock)
	if _tex_noise != null:
		sm.set_shader_parameter("tex_noise", _tex_noise)
	_cache[key] = sm
	return sm


func _make_standard(key: String, col: Color, rough: float = 0.88, metal: float = 0.0, emissive: bool = false) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emissive:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 1.8
	_cache[key] = m
	return m


func _make_triplanar_tex(key: String, tex: Texture2D, tint: Color, triplanar_scale: float = 0.55, rough: float = 0.88) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	if tex != null:
		m.albedo_texture = tex
	m.uv1_triplanar = true
	m.uv1_world_triplanar = false
	m.uv1_scale = Vector3.ONE * triplanar_scale
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	m.roughness = rough
	m.metallic = 0.0
	_cache[key] = m
	return m


func _make_alpha_card(key: String, tex: Texture2D, tint: Color, use_vcol: bool = false) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	if tex != null:
		m.albedo_texture = tex
	m.vertex_color_use_as_albedo = use_vcol
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.40
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	m.roughness = 0.92
	m.metallic = 0.0
	_cache[key] = m
	return m


func stone_wall_material(world_merged: bool = false) -> Material:
	var key := "stone_wall_world" if world_merged else "stone_wall_local"
	return _make_triplanar(
		key, 0,
		theme.stone_wall_color, theme.stone_mortar_color, theme.wall_moss_color,
		theme.triplanar_stone_scale, world_merged, 0.91
	)


func stone_walkway_material(world_merged: bool = false) -> Material:
	var key := "stone_walkway_world" if world_merged else "stone_walkway_local"
	return _make_triplanar(
		key, 0,
		theme.stone_wall_color.darkened(0.14), theme.stone_mortar_color.darkened(0.16), theme.wall_moss_color,
		theme.triplanar_stone_scale * 1.15, world_merged, 0.93
	)


func timber_material(is_cut_tip: bool = false) -> Material:
	if is_cut_tip:
		return _make_triplanar(
			"timber_cut", 1,
			theme.wood_color.lightened(0.18), theme.wood_color, theme.wall_moss_color,
			theme.triplanar_wood_scale, false, 0.90
		)
	return _make_triplanar(
		"timber_dark", 1,
		theme.wood_color, theme.wood_dark_color, theme.wall_moss_color,
		theme.triplanar_wood_scale, false, 0.93
	)


func plaster_material() -> Material:
	return _make_triplanar(
		"plaster", 2,
		theme.plaster_wall_color, theme.plaster_wall_color.darkened(0.22), theme.wall_moss_color,
		0.75, false, 0.94
	)


func half_timber_material() -> Material:
	return _make_triplanar(
		"half_timber", 5,
		theme.plaster_wall_color, theme.wood_dark_color, theme.wall_moss_color,
		0.80, false, 0.93
	)


func night_window_material() -> Material:
	if _night_window_mat != null:
		return _night_window_mat
	if ResourceLoader.exists(NIGHT_WINDOW_SHADER_PATH):
		var sh := ResourceLoader.load(NIGHT_WINDOW_SHADER_PATH) as Shader
		if sh != null:
			var sm := ShaderMaterial.new()
			sm.shader = sh
			sm.set_shader_parameter("night_emission", 0.0)
			_night_window_mat = sm
			return sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#1a1613")
	m.roughness = 0.85
	_night_window_mat = m
	return m


func set_night_factor(nf: float) -> void:
	if _night_window_mat is ShaderMaterial:
		var k := smoothstep(0.16, 0.72, clampf(nf, 0.0, 1.0))
		(_night_window_mat as ShaderMaterial).set_shader_parameter("night_emission", k * 1.45)


func roof_material() -> Material:
	return _make_triplanar(
		"roof_slate", 3,
		theme.roof_slate_color, theme.roof_moss_color.darkened(0.18), theme.wall_moss_color,
		0.85, false, 0.87
	)


func cliff_material() -> Material:
	return _make_triplanar(
		"cliff_layered", 4,
		theme.cliff_rock_color, theme.cliff_dark_color, theme.grass_moss_color.darkened(0.12),
		theme.triplanar_cliff_scale, true, 0.94
	)


static func is_character_model(model_path: String) -> bool:
	var fname := model_path.get_file().to_lower()
	for pref in CHARACTER_MODEL_PREFIXES:
		if fname.begins_with(pref):
			return true
	return false


func map_material(orig: Material, model_path: String = "", world_merged: bool = false) -> Material:
	var fname := model_path.get_file().to_lower()
	if fname.begins_with("cliff") or fname.begins_with("mountain") or fname.begins_with("rock") or fname.begins_with("river_rock") or fname.begins_with("pebbles") or fname.begins_with("resource_rock"):
		if orig != null and orig.resource_name.to_lower().begins_with("grass"):
			return _make_standard("cliff_grass", theme.grass_moss_color, 0.94)
		return cliff_material()

	if fname.begins_with("camp_tent") or fname.begins_with("enemy_tent"):
		return _make_triplanar("tent_canvas", 2, Color("#8f8473"), Color("#63594c"), theme.wall_moss_color, 0.95, false, 0.93)

	var mname := orig.resource_name.to_lower() if orig != null else ""

	# Enemy Citadel bespoke materials (triplanar stone, dark red roof, red banners, bone, glowing eyes/windows)
	if fname.begins_with("citadel_"):
		match mname:
			"stone": return stone_wall_material(world_merged)
			"stone_dark": return _make_triplanar("citadel_stone_dark", 0, theme.cliff_dark_color, theme.stone_mortar_color.darkened(0.25), theme.wall_moss_color, theme.triplanar_stone_scale, false, 0.93)
			"floor": return stone_walkway_material(world_merged)
			"roof": return _make_triplanar_tex("citadel_roof_dark", _tex_roof_tile, Color("#6b322e"), 0.42, 0.88)
			"wood": return timber_material(false)
			"iron": return _make_standard("wrought_iron", Color("#222428"), 0.52, 0.45)
			"cloth": return _make_triplanar_tex("citadel_banner_red", _tex_cloth, Color("#b02420"), 0.45, 0.88)
			"cloth_white": return _make_triplanar_tex("citadel_tent_white", _tex_cloth, Color("#edeae0"), 0.45, 0.90)
			"bone": return _make_standard("citadel_bone", Color("#ded4be"), 0.86)
			"red_eye": return _make_standard("citadel_red_glow", Color(1.0, 0.24, 0.10), 0.35, 0.0, true)
			"window": return _make_standard("citadel_warm_window", Color(1.0, 0.65, 0.22), 0.35, 0.0, true)
			"plaster": return _make_triplanar_tex("citadel_plaster_tex", _tex_plaster, Color("#e8dfd0"), 0.35, 0.92)
			"roof_jp": return _make_triplanar_tex("citadel_roof_jp", _tex_roof_tile, Color("#3f5260"), 0.45, 0.86)
			"roof_thai": return _make_triplanar_tex("citadel_roof_thai", _tex_roof_tile, Color("#a8452e"), 0.45, 0.86)
			"rice_green": return _make_triplanar_tex("citadel_rice_green", _tex_rice_paddy, Color("#6da838"), 0.55, 0.94)
			"rice_gold": return _make_triplanar_tex("citadel_rice_gold", _tex_rice_paddy, Color("#d4ad3c"), 0.55, 0.92)
			"water_mud": return _make_standard("citadel_water_mud", Color("#2f3e26"), 0.55)
			"water_lake":
				var wm := StandardMaterial3D.new()
				wm.albedo_color = Color(0.14, 0.46, 0.52, 0.88)
				wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				wm.roughness = 0.14
				wm.metallic = 0.12
				return wm
			"boulder": return cliff_material()
			"thatch": return _make_triplanar_tex("citadel_thatch", _tex_cloth, Color("#b89548"), 0.55, 0.94)

	# Wall Lv3 & Stone Walls: eliminate white/grey checkerboard by unifying stone & walkway materials
	if fname.begins_with("wall_lv3") or fname.begins_with("wall_stone"):
		if mname.begins_with("floor"):
			return stone_walkway_material(world_merged)
		return stone_wall_material(world_merged)

	if fname.begins_with("wall_wood"):
		if mname == "cut":
			return timber_material(true)
		return timber_material(false)

	# Meadow grass tufts (alpha-tested crossed grass cards) & wild scrub bushes
	if fname.begins_with("deco_grass") or mname == "grass_card":
		if _tex_grass_card != null:
			return _make_alpha_card("grass_card_mat", _tex_grass_card, Color(1.06, 1.10, 0.94))
		return _make_standard("grass_tuft_moss", theme.grass_moss_color.darkened(0.06), 0.93)

	if fname.begins_with("deco_bush"):
		if mname == "foliage_bush":
			return _make_alpha_card("foliage_bush_card", _tex_foliage_oak, Color(0.92, 0.98, 0.85), true)
		if mname == "pine_d":
			return _make_standard("bush_dark", theme.grass_moss_color.darkened(0.24), 0.94)
		return _make_standard("bush_main", theme.grass_moss_color.darkened(0.10), 0.93)

	# Procedural broadleaf / birch / spruce trees (docs/scripts/gen_nature_models.py)
	if fname.begins_with("tree_oak") or fname.begins_with("tree_birch") or fname.begins_with("tree_spruce"):
		match mname:
			"bark": return timber_material(false)
			"birch_bark": return _make_standard("birch_bark", Color(0.80, 0.77, 0.70), 0.9)
			"foliage_oak": return _make_alpha_card("foliage_oak_card", _tex_foliage_oak, Color(1.0, 1.0, 1.0), true)
			"foliage_birch": return _make_alpha_card("foliage_birch_card", _tex_foliage_birch, Color(1.0, 1.0, 1.0), true)
			"foliage_spruce": return _make_alpha_card("foliage_spruce_card", _tex_foliage_spruce, Color(1.0, 1.0, 1.0), true)
			"foliage_olive_pine": return _make_alpha_card("foliage_olive_pine_card", _tex_foliage_olive_pine, Color(1.0, 1.0, 1.0), true)

	# Pine trees & forest foliage (alpha-tested 3D conifer branch cards + weathered bark)
	if mname == "pine_branch" or fname.begins_with("tree_pine") or fname.begins_with("resource_tree"):
		if mname in ["bark", "wood", "wood_d"]:
			return timber_material(false)
		if _tex_pine_branch != null:
			return _make_alpha_card("pine_branch_mat", _tex_pine_branch, Color(0.95, 0.96, 0.92))
		if mname == "pine_d":
			return _make_standard("pine_dark", theme.pine_foliage_color.darkened(0.18), 0.94)
		return _make_standard("pine_main", theme.pine_foliage_color.lightened(0.06), 0.93)

	if fname.begins_with("reeds") or mname == "reeds_card":
		if _tex_reeds_card != null:
			return _make_alpha_card("reeds_card_mat", _tex_reeds_card, Color(1.02, 1.05, 0.90))
		if mname == "seed":
			return _make_standard("reed_seed", Color("#594430"), 0.92)
		return _make_standard("reed_stalk", Color("#5c6437"), 0.90)

	# Roofs (replace bright blue/red/green roofs with dark weathered medieval shingle/slate)
	if mname.begins_with("roof") or mname.begins_with("slate") or mname == "tile":
		return roof_material()

	# Half-timbered Plaster / Daub upper walls
	if mname in ["plaster", "wall", "sand"]:
		return half_timber_material()

	# Stone masonry foundations & stonework
	if mname.begins_with("stone") or mname.begins_with("floor"):
		return stone_wall_material(world_merged)

	# Timber, planks, bark, oak
	if mname.begins_with("wood") or mname in ["bark", "plank", "oak", "thatch", "thatch_d"]:
		return timber_material(false)
	if mname == "cut":
		return timber_material(true)

	# Emissive flames / embers
	if mname in ["fire", "flame"]:
		return _make_standard("emissive_fire", theme.fire_core_color, 0.4, 0.0, true)

	# Wrought iron, bronze, dark interiors, muted heraldic cloth
	if mname in ["iron", "steel", "rust"]:
		return _make_standard("wrought_iron", Color("#2e3033"), 0.55, 0.42)
	if mname == "gold":
		return _make_standard("aged_bronze", Color("#7d6438"), 0.48, 0.35)
	if mname == "dark":
		if fname.begins_with("town_hall") or fname.begins_with("house_") or fname.begins_with("warehouse") or fname.begins_with("shelter") or fname.begins_with("builder_hut") or fname.begins_with("forge") or fname.begins_with("sawmill"):
			return night_window_material()
		return _make_standard("interior_dark", Color("#171412"), 0.96)
	if mname in ["cloth", "red"]:
		return _make_standard("heraldic_cloth", Color("#63342c"), 0.90)

	# Fallback colour desaturation for any custom prop material so nothing glows neon
	if orig is StandardMaterial3D:
		var sm := orig as StandardMaterial3D
		var c := sm.albedo_color
		if c.s > 0.48:
			var key := "desat_" + c.to_html(false)
			var muted := Color.from_hsv(c.h, c.s * 0.55, clampf(c.v * 0.78, 0.12, 0.72), c.a)
			return _make_standard(key, muted, maxf(0.82, sm.roughness))
	return orig


func reskin_node_tree(node: Node, model_path: String = "") -> void:
	if node == null:
		return
	if is_character_model(model_path):
		_reskin_character_recursive(node)
		return
	_reskin_recursive(node, model_path)


func _reskin_character_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in range(mi.mesh.get_surface_count()):
				var cur_mat := mi.get_surface_override_material(si)
				if cur_mat == null:
					cur_mat = mi.mesh.surface_get_material(si)
				if cur_mat is StandardMaterial3D:
					var sm := cur_mat as StandardMaterial3D
					var key := "char_mat_%s_%s" % [sm.resource_name, sm.albedo_color.to_html(false)]
					if not _cache.has(key):
						var dup := sm.duplicate() as StandardMaterial3D
						dup.roughness = maxf(0.82, sm.roughness)
						dup.metallic = sm.metallic * 0.65
						if sm.vertex_color_use_as_albedo:
							dup.albedo_color = Color(0.84, 0.82, 0.78, sm.albedo_color.a)
						else:
							var c := sm.albedo_color
							dup.albedo_color = Color.from_hsv(c.h, c.s * 0.58, clampf(c.v * 0.84, 0.14, 0.78), c.a)
						_cache[key] = dup
					mi.set_surface_override_material(si, _cache[key] as Material)
	for c in node.get_children():
		_reskin_character_recursive(c)


func _reskin_recursive(node: Node, model_path: String) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in range(mi.mesh.get_surface_count()):
				var cur_mat := mi.get_surface_override_material(si)
				if cur_mat == null:
					cur_mat = mi.mesh.surface_get_material(si)
				var mapped := map_material(cur_mat, model_path, false)
				if mapped != null and mapped != cur_mat:
					mi.set_surface_override_material(si, mapped)
	for c in node.get_children():
		_reskin_recursive(c, model_path)
