shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 grass_moss_color : source_color = vec4(0.333, 0.376, 0.208, 1.0);
uniform vec4 grass_dry_color : source_color = vec4(0.478, 0.416, 0.196, 1.0);
uniform vec4 grass_ochre_color : source_color = vec4(0.525, 0.376, 0.188, 1.0);
uniform vec4 dirt_color : source_color = vec4(0.290, 0.235, 0.180, 1.0);
uniform vec4 dirt_wet_color : source_color = vec4(0.220, 0.180, 0.141, 1.0);
uniform vec4 cliff_rock_color : source_color = vec4(0.369, 0.353, 0.322, 1.0);
uniform vec4 cliff_dark_color : source_color = vec4(0.247, 0.235, 0.227, 1.0);

uniform float macro_scale = 22.0;
uniform float mid_scale = 3.5;
uniform float detail_scale = 0.45;
uniform float slope_rock_threshold = 0.20;
uniform float terrain_roughness = 0.92;
uniform float detail_fade_start = 55.0;
uniform float detail_fade_end = 125.0;

uniform sampler2D splat_map : filter_linear, repeat_disable;
uniform sampler2D tex_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_grass : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_dry_grass : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_dirt : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_rock : filter_linear_mipmap, repeat_enable;
uniform vec4 map_bounds = vec4(-200.0, -220.0, 480.0, 440.0);

varying vec3 v_world_pos;
varying vec3 v_world_normal;

// Dual-scale anti-tiling texture sampler (eliminates grid repetition at panorama zoom!)
vec4 sample_detiled(sampler2D tex, vec2 wp, float tile_m) {
	vec2 uv_fine = wp / tile_m;
	vec2 uv_wide = (vec2(wp.x * 0.866 - wp.y * 0.5, wp.x * 0.5 + wp.y * 0.866) + vec2(17.3, -29.1)) / (tile_m * 3.37);
	vec4 a = texture(tex, uv_fine);
	vec4 b = texture(tex, uv_wide);
	return mix(a, b, 0.36);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float detail_fade = 1.0 - smoothstep(detail_fade_start, detail_fade_end, cam_dist);

	vec3 n_macro_pack = texture(tex_noise, wp / max(4.0, macro_scale * 2.2)).rgb;
	vec3 n_mid_pack = texture(tex_noise, (wp + vec2(37.2, -19.4)) / max(2.0, mid_scale * 3.6)).rgb;
	float n_macro = n_macro_pack.r;
	float n_macro2 = n_macro_pack.g;
	float n_mid = n_mid_pack.g;
	float n_fine = n_mid_pack.b;

	// 1 & 2: Multi-frequency Textured Moss Grass & Dry Straw Grass (natural blade clusters, zero black speckles!)
	vec4 g_moss_s = sample_detiled(tex_grass, wp, 2.15);
	vec4 g_dry_s = sample_detiled(tex_dry_grass, wp, 2.45);
	vec3 n_tuft_pack = texture(tex_noise, wp / 2.2).rgb;
	vec3 n_blade_pack = texture(tex_noise, (wp + vec2(11.7, -8.3)) / 0.58).rgb;
	vec3 n_clover_pack = texture(tex_noise, (wp + vec2(-23.4, 15.1)) / 6.5).rgb;
	float tuft_var = mix(0.80, 1.22, n_tuft_pack.r * 0.52 + n_blade_pack.g * 0.48);
	float fleck = smoothstep(0.76, 0.94, n_blade_pack.b) * 0.08 * detail_fade;

	// Rich organic albedo variation with safe olive floor (0.70 -> soft dark moss, NEVER pitch-black speckles!)
	vec3 moss_raw = clamp((g_moss_s.rgb / vec3(0.37, 0.42, 0.23)) * tuft_var, vec3(0.70), vec3(1.28));
	vec3 dry_raw = clamp((g_dry_s.rgb / vec3(0.51, 0.44, 0.22)) * tuft_var, vec3(0.72), vec3(1.26));
	vec3 moss_mod = mix(vec3(0.90 + 0.18 * n_tuft_pack.r), moss_raw, 0.42 + 0.58 * detail_fade);
	vec3 dry_mod = mix(vec3(0.90 + 0.18 * n_tuft_pack.g), dry_raw, 0.42 + 0.58 * detail_fade);
	vec3 moss_tex_col = grass_moss_color.rgb * moss_mod * (1.0 - fleck);
	vec3 dry_tex_col = grass_dry_color.rgb * dry_mod * (1.0 - fleck * 0.8);

	float dry_mask = smoothstep(0.36, 0.66, n_macro * 0.60 + n_clover_pack.g * 0.24 + n_tuft_pack.b * 0.16);
	float ochre_mask = smoothstep(0.54, 0.80, n_macro2 * 0.68 + n_clover_pack.r * 0.32);
	vec3 grass_col = mix(moss_tex_col, dry_tex_col, dry_mask);
	grass_col = mix(grass_col, grass_ochre_color.rgb * (0.82 + 0.34 * g_dry_s.a), ochre_mask * 0.46);
	float h_surf = mix(g_moss_s.a, g_dry_s.a, dry_mask);

	// Sample dynamic splatmap: R = dirt trails/courtyards, G = outer farmland furrows, B = wet shore/mud
	vec2 splat_uv = clamp((wp - map_bounds.xy) / map_bounds.zw, vec2(0.001), vec2(0.999));
	vec3 splat = texture(splat_map, splat_uv).rgb;

	// 3: Textured Dirt Trail & Courtyard (gravel pebbles, wheel ruts, soil clods without black dots)
	vec4 dirt_s = sample_detiled(tex_dirt, wp, 1.95);
	float soil_clod = mix(0.80, 1.20, n_tuft_pack.g * 0.52 + n_blade_pack.b * 0.48);
	float pebble = smoothstep(0.74, 0.92, n_blade_pack.r) * 0.12 * detail_fade;
	vec3 dirt_raw = clamp((dirt_s.rgb / vec3(0.50, 0.43, 0.35)) * soil_clod + vec3(pebble), vec3(0.72), vec3(1.26));
	vec3 dirt_norm_rgb = mix(vec3(0.92 + 0.16 * n_tuft_pack.g), dirt_raw, 0.45 + 0.55 * detail_fade);

	// Outer ploughed farmland furrows with organic clods & sprouting weeds
	if (splat.g > 0.05) {
		float furrow_mask = smoothstep(0.22, 0.56, splat.g + (n_mid - 0.5) * 0.24);
		float stripe_phase = dot(wp, vec2(0.866, 0.5)) * 4.4 + n_mid * 1.3;
		float ridge = 0.5 + 0.5 * sin(stripe_phase);
		vec3 furrow_soil = mix(dirt_wet_color.rgb, dirt_color.rgb, ridge) * dirt_norm_rgb;
		float sprout = smoothstep(0.58, 0.90, ridge) * smoothstep(0.32, 0.72, n_tuft_pack.r);
		vec3 farm_col = mix(furrow_soil, moss_tex_col * 0.94, sprout * 0.58);
		grass_col = mix(grass_col, farm_col, furrow_mask);
		h_surf = mix(h_surf, ridge * 0.65 + dirt_s.a * 0.35, furrow_mask);
	}

	// Strong ragged trail & courtyard dirt mask broken up by grass tufts & soil clumps
	float edge_erode = (n_mid - 0.5) * 0.34 + (n_tuft_pack.r - 0.5) * 0.26 + (g_moss_s.a - 0.5) * 0.22 * detail_fade + (n_fine - 0.5) * 0.14;
	float ragged_dirt = smoothstep(0.28, 0.62, splat.r + edge_erode);
	float shore_wet = clamp(smoothstep(-0.02, -0.58, v_world_pos.y) + splat.b * 0.78, 0.0, 1.0);

	// Darken center of trampled trail slightly for wheel-rut depth
	float rut_center = smoothstep(0.55, 0.92, splat.r) * (0.88 + 0.18 * n_tuft_pack.b);
	vec3 earth_base = mix(dirt_color.rgb, dirt_wet_color.rgb, clamp(n_mid * 0.35 + shore_wet * 0.72, 0.0, 1.0));
	vec3 earth_col = earth_base * dirt_norm_rgb * mix(1.0, 0.90, rut_center);

	float total_dirt = clamp(max(ragged_dirt, smoothstep(0.14, 0.64, shore_wet)), 0.0, 1.0);
	vec3 surface_col = mix(grass_col, earth_col, total_dirt);
	h_surf = mix(h_surf, dirt_s.a, total_dirt);

	// 4: Textured Stratified Slope Rock
	float slope = 1.0 - clamp(v_world_normal.y, 0.0, 1.0);
	float rock_mask = smoothstep(slope_rock_threshold, slope_rock_threshold + 0.15, slope + (n_mid - 0.5) * 0.08);
	if (rock_mask > 0.005) {
		vec2 rock_uv = vec2(wp.x + wp.y * 0.35, v_world_pos.y * 1.65) / 4.4;
		vec4 rock_s = texture(tex_rock, rock_uv);
		vec3 rock_mod = clamp(rock_s.rgb / vec3(0.49, 0.47, 0.44), vec3(0.80), vec3(1.20));
		vec3 rock_col = mix(cliff_dark_color.rgb, cliff_rock_color.rgb, rock_s.a) * rock_mod;
		surface_col = mix(surface_col, rock_col, rock_mask);
		h_surf = mix(h_surf, rock_s.a, rock_mask);
	}

	// Soft micro-AO from height channel (no dFdx/dFdy screen-space normal spikes -> zero black dots at close zoom!)
	surface_col *= mix(0.93, 1.06, h_surf);

	ALBEDO = clamp(surface_col, vec3(0.03), vec3(0.92));
	ROUGHNESS = clamp(terrain_roughness - shore_wet * 0.22 - (h_surf - 0.5) * 0.06, 0.55, 0.98);
	METALLIC = 0.0;
}
