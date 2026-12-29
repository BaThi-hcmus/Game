shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// 0 = Stone Masonry, 1 = Timber/Bark, 2 = Plaster/Daub, 3 = Dark Slate/Shingle Roof, 4 = Layered Cliff Rock
uniform int mat_kind = 0;
uniform vec4 primary_color : source_color = vec4(0.447, 0.420, 0.388, 1.0);
uniform vec4 secondary_color : source_color = vec4(0.337, 0.318, 0.290, 1.0);
uniform vec4 moss_color : source_color = vec4(0.255, 0.298, 0.169, 1.0);

uniform float uv_scale = 0.55;
uniform float moss_height = 0.85;
uniform float ao_strength = 0.45;
uniform float base_roughness = 0.90;
uniform float detail_fade_start = 55.0;
uniform float detail_fade_end = 125.0;
uniform bool use_world_y_for_moss = false;
uniform float ground_ref_y = 0.0;

uniform sampler2D tex_stone : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_wood : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_rock : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_noise : filter_linear_mipmap, repeat_enable;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec3 v_local_pos;

vec2 triplanar_uv(vec3 wp, vec3 wn) {
	vec3 b = abs(wn);
	if (b.x >= b.y && b.x >= b.z) {
		return wp.zy;
	} else if (b.z >= b.x && b.z >= b.y) {
		return wp.xy;
	}
	return wp.xz;
}

void vertex() {
	v_local_pos = VERTEX;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float cam_d = length(CAMERA_POSITION_WORLD - v_world_pos);
	float detail_fade = 1.0 - smoothstep(detail_fade_start, detail_fade_end, cam_d);
	vec2 tuv = triplanar_uv(v_world_pos, v_world_normal) * uv_scale;
	float h_above = use_world_y_for_moss ? (v_world_pos.y - ground_ref_y) : v_local_pos.y;

	vec3 n_pack = texture(tex_noise, tuv * 0.35).rgb;
	vec3 col = primary_color.rgb;
	float rough = base_roughness;
	float h_bump = 0.5;
	float bump_str = 0.22;

	if (mat_kind == 0) {
		// Textured Stone Masonry + Mortar + Ground Moss & Contact AO
		vec4 st = texture(tex_stone, tuv * 0.52);
		h_bump = st.a;
		vec3 st_mod = mix(vec3(1.0), clamp(st.rgb / vec3(0.47, 0.45, 0.42), vec3(0.80), vec3(1.18)), 0.45 + 0.45 * detail_fade);
		col = mix(secondary_color.rgb, primary_color.rgb, st.a) * st_mod;
		float ao = mix(1.0 - ao_strength, 1.0, smoothstep(0.0, moss_height * 1.25, h_above));
		col *= ao;
		float moss_mask = (1.0 - smoothstep(0.08, moss_height, h_above)) * smoothstep(0.38, 0.68, n_pack.g);
		col = mix(col, moss_color.rgb, moss_mask * 0.80);
	} else if (mat_kind == 1) {
		// Textured Weathered Timber / Palisade Bark
		vec4 wd = texture(tex_wood, vec2(tuv.x * 0.75, tuv.y * 0.35));
		h_bump = wd.a;
		col = mix(secondary_color.rgb, primary_color.rgb, wd.a) * (0.86 + 0.26 * wd.g);
		col *= mix(1.0 - ao_strength * 0.85, 1.0, smoothstep(0.0, 0.75, h_above));
		rough = 0.92;
	} else if (mat_kind == 2) {
		// Medieval Lime Plaster / Daub / Canvas Tent Linen
		vec4 pl = texture(tex_noise, tuv * 0.85);
		h_bump = pl.b;
		col = mix(secondary_color.rgb, primary_color.rgb, 0.42 + 0.58 * (pl.g * 0.65 + pl.b * 0.35));
		col *= mix(0.78, 1.0, smoothstep(0.0, 1.05, h_above));
		rough = 0.94;
	} else if (mat_kind == 3) {
		// Dark Weathered Shingle / Slate Roof
		vec4 rf = texture(tex_stone, vec2(tuv.x * 0.95, tuv.y * 1.35));
		vec4 wd = texture(tex_wood, tuv * 0.9);
		h_bump = rf.a * 0.65 + wd.a * 0.35;
		col = mix(secondary_color.rgb * 0.84, primary_color.rgb, h_bump) * (0.88 + 0.22 * n_pack.b);
		float roof_moss = smoothstep(0.60, 0.85, n_pack.r);
		col = mix(col, moss_color.rgb * 0.85, roof_moss * 0.36);
		rough = 0.87;
	} else if (mat_kind == 5) {
		// Half-Timbered Medieval Lime Plaster & Dark Oak Framing Beams (like house in refs/cong_go.png)
		vec4 pl = texture(tex_noise, tuv * 0.85);
		vec4 wd = texture(tex_wood, vec2(tuv.x * 0.85, tuv.y * 0.45));
		h_bump = pl.b;
		vec3 plaster_col = mix(primary_color.rgb * 0.86, primary_color.rgb, 0.42 + 0.58 * pl.g);
		// Vertical framing posts every 1.45m + horizontal storey/eave beams on vertical walls
		float is_wall = 1.0 - smoothstep(0.55, 0.82, abs(v_world_normal.y));
		float post_u = abs(fract((v_local_pos.x + v_local_pos.z) / 1.45) - 0.5) * 2.0;
		float beam_v1 = abs(v_local_pos.y - 1.35);
		float beam_v2 = abs(v_local_pos.y - 2.35);
		float beam_v0 = abs(v_local_pos.y - 0.35);
		float post_m = smoothstep(0.84, 0.91, post_u);
		float horiz_m = max(1.0 - smoothstep(0.06, 0.11, beam_v1), max(1.0 - smoothstep(0.06, 0.11, beam_v2), 1.0 - smoothstep(0.05, 0.10, beam_v0)));
		float timber_m = clamp(max(post_m, horiz_m) * is_wall, 0.0, 1.0);
		vec3 beam_col = secondary_color.rgb * (0.85 + 0.25 * wd.g);
		col = mix(plaster_col, beam_col, timber_m);
		col *= mix(0.76, 1.0, smoothstep(0.0, 0.95, h_above));
		rough = mix(0.94, 0.89, timber_m);
	} else {
		// mat_kind == 4: Textured Stratified Cliff Rock (rocky ledges with patchy moss)
		vec2 cliff_uv = vec2((v_world_pos.x + v_world_pos.z * 0.62) * 0.13, v_world_pos.y * 0.22);
		vec4 rk = texture(tex_rock, cliff_uv);
		vec4 rk_det = texture(tex_rock, tuv * 0.85);
		h_bump = rk.a * 0.65 + rk_det.a * 0.35;
		vec3 rk_mod = clamp(rk.rgb / vec3(0.49, 0.47, 0.44), vec3(0.80), vec3(1.20));
		col = mix(secondary_color.rgb, primary_color.rgb, h_bump) * rk_mod;
		// Patchy lichen/moss ONLY where noise AND top ledge coincide
		float ledge = smoothstep(0.72, 0.94, v_world_normal.y) * smoothstep(0.46, 0.76, n_pack.r);
		col = mix(col, moss_color.rgb * (0.80 + 0.35 * n_pack.b), ledge * 0.65);
		rough = 0.93;
	}

	// Soft surface cavity shading from height channel (no dFdx/dFdy screen-space normal spikes!)
	col *= mix(0.92, 1.05, h_bump);

	ALBEDO = clamp(col, vec3(0.03), vec3(0.93));
	ROUGHNESS = rough;
	METALLIC = 0.0;
}
